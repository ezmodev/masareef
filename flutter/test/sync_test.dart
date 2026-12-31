import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:masareef/domain.dart';
import 'package:masareef/store.dart';
import 'package:masareef/sync.dart';

import 'support.dart';

Tx tx(String id, int amount, {String date = '2026-02-01', String category = 'أكل'}) => Tx(id: id, income: false, amount: amount, date: date, category: category);

void main() {
  late MemoryRemote drive;
  var now = DateTime(2026, 2, 10, 9);
  Future<Store> device([MemoryDisk? disk]) async {
    final s = Store(disk: disk ?? MemoryDisk(), remote: drive, clock: () => now = now.add(const Duration(seconds: 1)));
    await s.load();
    return s;
  }

  setUp(() {
    drive = MemoryRemote();
    now = DateTime(2026, 2, 10, 9);
  });

  test('two devices used offline end up with everything from both', () async {
    final phone = await device();
    final laptop = await device();
    phone.update((d) => d.change(txs: [tx('a', 1)], loans: [Loan(id: 'l', mine: true, person: 'x', karat: 0, amount: 100, date: '2026-02-01')]));
    await phone.connect();
    await laptop.connect();
    phone.update((d) => d.change(loans: d.loans.edit('l', (l) => l.withPayments([...l.payments, Payment(id: 'p1', amount: 10, date: '2026-02-02')]))));
    laptop.update((d) => d.change(txs: [...d.txs, tx('b', 2)], loans: d.loans.edit('l', (l) => l.withPayments([...l.payments, Payment(id: 'p2', amount: 20, date: '2026-02-03')]))));
    await phone.syncNow();
    await laptop.syncNow();
    await phone.syncNow();
    for (final s in [phone, laptop]) {
      expect(s.data.txs.map((t) => t.id).toSet(), {'a', 'b'});
      expect(s.data.loans.single.left, 70);
    }
    final writes = drive.writes;
    await phone.syncNow();
    await laptop.syncNow();
    expect(drive.writes, writes, reason: 'nothing to send when both are equal');
  });

  test('the later edit wins, and a deleted record stays deleted', () async {
    final phone = await device();
    phone.update((d) => d.change(txs: [tx('a', 1), tx('b', 1)]));
    await phone.connect();
    final laptop = await device();
    await laptop.connect();
    laptop.update((d) => d.change(txs: d.txs.drop('b').put(tx('a', 5))));
    phone.update((d) => d.change(txs: d.txs.put(tx('a', 9))));
    await laptop.syncNow();
    await phone.syncNow();
    await laptop.syncNow();
    expect(laptop.data.txs.map((t) => (t.id, t.amount)), [('a', 9)]);
    expect(phone.data.toJson(), laptop.data.toJson());
  });

  test('a new device takes the settings from Drive', () async {
    final phone = await device();
    phone.update((d) => d.change(leadDays: 7, goldPrice: 5, goldPriceDate: '2026-02-01'));
    await phone.connect();
    final laptop = await device();
    await laptop.connect();
    expect((laptop.data.leadDays, laptop.data.goldPrice), (7, 5));
  });

  test('a recurring entry is written once, and an edited one is not reset by the other device', () async {
    final phone = await device();
    phone.update((d) => d.change(recurring: [Recurring(id: 'r', income: true, amount: 5, category: 'x', start: '2026-02-01')]));
    expect(phone.data.txs.single.id, 'r-2026-02-01');
    await phone.connect();
    final laptop = await device();
    await laptop.connect();
    now = DateTime(2026, 3, 5);
    phone.newDay();
    phone.update((d) => d.change(txs: d.txs.edit('r-2026-03-01', (t) => tx(t.id, 99))));
    now = DateTime(2026, 3, 6);
    laptop.newDay();
    await phone.syncNow();
    await laptop.syncNow();
    await phone.syncNow();
    for (final s in [phone, laptop]) {
      expect(s.data.txs.length, 2);
      expect(s.data.txs.firstWhere((t) => t.id == 'r-2026-03-01').amount, 99);
    }
  });

  test('undo leaves what arrived from Drive meanwhile', () async {
    final phone = await device();
    await phone.connect();
    final laptop = await device();
    await laptop.connect();
    final toast = phone.toasts.first;
    phone.update((d) => d.change(txs: [tx('mine', 1)]), 'saved');
    laptop.update((d) => d.change(txs: [tx('theirs', 1)]));
    await laptop.syncNow();
    await phone.syncNow();
    (await toast).undo!();
    expect(phone.data.txs.map((t) => t.id), ['theirs']);
  });

  test('a change made while Drive is being read is kept', () async {
    final phone = await device();
    await phone.connect();
    drive.whileReading = () async {
      drive.whileReading = null;
      phone.update((d) => d.change(txs: [tx('late', 1)]));
    };
    await phone.syncNow();
    expect(phone.data.txs.single.id, 'late');
    expect(drive.files.values.single, contains('late'));
  });

  test('two files in Drive become one', () async {
    drive.files['x'] = jsonEncode(Copy(AppData(txs: [tx('a', 1)]), const {}));
    drive.files['y'] = jsonEncode(Copy(AppData(txs: [tx('b', 1)]), const {}));
    final phone = await device();
    await phone.connect();
    expect(phone.data.txs.map((t) => t.id).toSet(), {'a', 'b'});
    expect(drive.files.keys, ['x']);
    expect(drive.files['x'], contains('"b"'));
  });

  test('unreadable data is never overwritten', () async {
    drive.files['x'] = '{"format":2}';
    final disk = MemoryDisk()..map['copy'] = '{oops';
    final phone = await device(disk);
    expect(phone.damaged, isTrue);
    expect(disk.map['damaged'], '{oops');
    await phone.connect();
    expect(phone.sync, SyncState.damaged);
    expect(drive.files['x'], '{"format":2}');
  });

  test('the first start copies the old web app once', () async {
    final disk = MemoryDisk();
    Store start() => Store(disk: disk, remote: drive, clock: () => now, oldApp: webBackup);
    final first = start();
    await first.load();
    expect(first.data.loans.length, 3);
    first.update((d) => d.change(loans: []));
    await first.flush();
    final again = start();
    await again.load();
    expect(again.data.loans, isEmpty);
    expect(again.data.txs, isNotEmpty);
  });

  test('the plan reaches the other device', () {
    final a = Copy(const AppData(pool: 5), stamp({}, changes(const AppData(), const AppData(pool: 5)).keys, 10));
    expect(const Copy(AppData(), {}).merge(a).data.pool, 5);
    expect(a.merge(const Copy(AppData(), {})).data.pool, 5);
  });

  test('every AppData field and setting round-trips through split and join', () {
    final full = AppData(
      txs: [tx('t1', 500, category: 'أكل')],
      recurring: [Recurring(id: 'r1', income: true, amount: 1000, category: 'مرتب', note: 'n', start: '2026-01-01', done: 2)],
      budgets: [Budget('أكل', 3000)],
      goals: [Goal(id: 'g1', name: 'طوارئ', target: 5000, opening: 100, moves: [Payment(id: 'm1', amount: 250, date: '2026-02-01'), Payment(id: 'm2', amount: 50, date: '2026-02-02', out: true)])],
      gold: [GoldItem(id: 'o1', name: 'سبيكة', mg: 5000, karat: 24, date: '2026-01-01', paid: 1000, sold: Payment(id: 's1', amount: 1200, date: '2026-02-03'))],
      installments: [Installment(id: 'i1', name: 'موبايل', amount: 1000, count: 6, firstDue: '2026-01-10', paidBefore: 1, payments: [Payment(id: 'p1', amount: 1000, date: '2026-02-10')])],
      loans: [Loan(id: 'l1', mine: true, person: 'x', karat: 21, amount: 4000, date: '2026-01-05', due: '2026-03-05', note: 'n', payments: [Payment(id: 'lp1', amount: 1000, date: '2026-02-05')])],
      goldPrice: 600000,
      goldPriceDate: '2026-02-10',
      leadDays: 7,
      pool: 450000,
    );
    // Guards rule 5: if a new top-level field is added to AppData, update split/join and this list.
    expect(full.toJson().keys.toSet(), {
      'version', 'txs', 'recurring', 'budgets', 'goals', 'gold', 'installments', 'loans', 'goldPrice', 'goldPriceDate', 'leadDays', 'pool',
    });
    final joined = join(split(full));
    expect(joined.toJson(), full.toJson());
    final merged = const Copy(AppData(), {}).merge(Copy(full, stamp({}, changes(const AppData(), full).keys, 10)));
    expect(merged.data.toJson(), full.toJson());
  });

  test('offline changes are saved and sent later', () async {
    final disk = MemoryDisk();
    final phone = await device(disk);
    await phone.connect();
    drive.problem = Exception('no network');
    phone.update((d) => d.change(txs: [tx('a', 1)]));
    await phone.syncNow();
    expect(phone.sync, SyncState.offline);
    await phone.flush();
    drive.problem = null;
    final again = await device(disk);
    await again.syncNow();
    expect(again.sync, SyncState.done);
    expect(drive.files.values.single, contains('"a"'));
  });

  test('merging gives the same result from either side', () {
    final r = Random(3);
    Copy random() {
      final d = AppData(
        txs: [for (var i = 0; i < 6; i++) if (r.nextBool()) tx('t$i', 1 + r.nextInt(3))],
        goals: [if (r.nextBool()) Goal(id: 'g', name: 'g${r.nextInt(2)}', opening: 9, moves: [for (var i = 0; i < 3; i++) if (r.nextBool()) Payment(id: 'm$i', amount: 1 + r.nextInt(2), date: '2026-01-01')])],
        recurring: [if (r.nextBool()) Recurring(id: 'r', income: true, amount: 1 + r.nextInt(2), category: 'c', start: '2026-01-0${1 + r.nextInt(2)}', done: r.nextInt(4))],
      );
      final keys = {...split(d).keys, 'txs\u001ft1', 'txs\u001ft2', 'goals\u001fg'};
      return Copy(d, {for (final k in keys) if (r.nextBool()) k: r.nextInt(4)});
    }

    for (var i = 0; i < 500; i++) {
      final (a, b) = (random(), random());
      final ab = a.merge(b);
      expect(ab.same(b.merge(a)), isTrue, reason: 'case $i');
      expect(ab.merge(b).same(ab), isTrue, reason: 'case $i again');
    }
  });
}
