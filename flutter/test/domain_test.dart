import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:masareef/domain.dart';

void main() {
  // parity.json holds random data and the answers the web app's own code gave for it.
  test('gives the same answers as the web app', () {
    for (final c in (jsonDecode(File('test/parity.json').readAsStringSync()) as List).cast<Json>()) {
      final today = c['today'] as String;
      final d = applyRecurring(AppData.fromJson(c['state']), today);
      final month = monthOf(today);
      final s = monthSummary(d, month);
      final why = 'case ${c['k']}';
      expect(d.txs.map((t) => t.id), c['txIds'], reason: why);
      expect(d.recurring.map((r) => r.done), c['done'], reason: why);
      expect({
        'income': s.income, 'expenses': s.expenses, 'installments': s.installments, 'borrowed': s.borrowed, 'repaidToMe': s.repaidToMe, 'lent': s.lent, //
        'repaid': s.repaid, 'saved': s.saved, 'unsaved': s.unsaved, 'cashIn': s.cashIn, 'cashOut': s.cashOut, 'left': s.left,
      }, c['summary'], reason: why);
      expect(byCategory(d, month).map((x) => x.$2), c['cats'], reason: why);
      expect([for (final x in duesUntil(d, monthEnd(month))) [x.kind.name, x.id, x.date, x.amount, x.karat]], c['dues'], reason: why);
      expect([for (final a in alerts(d, today)) [a.level.name, a.title, a.amount, a.days]], c['alerts'], reason: why);
      expect(d.gold.map((g) => goldValue(d, g.mg, g.karat)), c['gold'], reason: why);
      expect([for (final n in [1, 2, 13, -5]) addMonths(today, n)], c['months'], reason: why);
    }
  });

  test('reads typed amounts and weights', () {
    expect(parseAmount('١٢٥٠٫٥٠'), 125050);
    expect(parseAmount('1,250'), 125000);
    expect(parseGrams('4.25'), 4250);
    expect(gramsToInput(4250), '4.25');
    expect(amountToInput(1999), '19.99');
    for (final s in ['', '0', '-5', '1,5', '1.234', '5 جنيه', '1e5', '.', '99999999999999999999']) {
      expect(parseAmount(s), isNull, reason: s);
    }
  });

  test('checks days', () {
    expect(isDay('2026-02-29'), isFalse);
    expect(isDay('2028-02-29'), isTrue);
    expect(isDay('2026-00-10'), isFalse);
    expect(monthEnd('2026-02'), '2026-02-28');
  });

  test('refuses damaged data and accepts its own', () {
    final good = AppData(loans: [Loan(id: 'l', mine: true, person: 'x', karat: 21, amount: 5, date: '2026-01-01', payments: [Payment(id: 'p', amount: 1, date: '2026-01-02')])]);
    expect(AppData.fromJson(jsonDecode(jsonEncode(good))).toJson(), good.toJson());
    for (final bad in [
      null, {}, {...good.toJson(), 'version': 2}, {...good.toJson(), 'leadDays': 1.5}, {...good.toJson(), 'loans': [good.loans[0].toJson(), good.loans[0].toJson()]}, //
      {...good.toJson(), 'txs': [{'id': 'a'}]},
    ]) {
      expect(() => AppData.fromJson(jsonDecode(jsonEncode(bad))), throwsFormatException, reason: '$bad');
    }
  });

  test('a deleted recurring entry stays deleted', () {
    final d = AppData(recurring: [Recurring(id: 'r', income: true, amount: 5, category: 'x', start: '2026-01-31')]);
    expect(applyRecurring(d, '2026-03-01', gone: {'r-2026-01-31'}).txs.map((t) => t.date), ['2026-02-28']);
  });

  test('what is free to spend keeps back everything still to be paid this month', () {
    final d = AppData(
      txs: [Tx(id: 'a', income: true, amount: 1000000, date: '2026-02-01', category: 'x')],
      recurring: [
        Recurring(id: 'rent', income: false, amount: 200000, category: 'x', start: '2026-01-25', done: 1),
        Recurring(id: 'pay', income: true, amount: 900000, category: 'x', start: '2026-01-27', done: 1),
      ],
      installments: [Installment(id: 'i', name: 'i', amount: 50000, count: 5, firstDue: '2026-01-15')], // one late, one coming
      loans: [
        Loan(id: 'gold', mine: true, person: 'x', karat: 21, amount: 5000, date: '2026-01-01', due: '2026-02-20'),
        Loan(id: 'lent', mine: false, person: 'x', karat: 0, amount: 70000, date: '2026-01-01', due: '2026-02-20'),
      ],
    );
    final p = planFor(d, '2026-02-10');
    expect((p.left, p.reserved, p.free, p.days, p.perDay), (1000000, 300000, 700000, 19, 36800));
    expect(planFor(d, '2026-02-28').days, 1);
    expect(planFor(const AppData(), '2026-02-10').perDay, 0);
  });
}
