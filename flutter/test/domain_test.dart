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

  test('normalizes Arabic spelling variations and Latin case in search', () {
    final food = Tx(id: 't1', income: false, amount: 100, date: '2026-02-01', category: 'أكل وبقالة', note: 'شُغل وقهوة');
    final rent = Tx(id: 't2', income: false, amount: 200, date: '2026-02-01', category: 'سكن وإيجار', note: 'مستشفى');
    final coffee = Tx(id: 't3', income: false, amount: 50, date: '2026-02-01', category: 'خروجات', note: 'Café / شاي');
    expect(normalizeSearch(' أِإآٱـةىؤئ '), 'ااااهيوي');
    expect(matchesSearch(food, 'اكل'), isTrue);
    expect(matchesSearch(food, 'بقاله'), isTrue);
    expect(matchesSearch(food, 'شغل'), isTrue);
    expect(matchesSearch(food, 'قهوه'), isTrue);
    expect(matchesSearch(rent, 'ايجار'), isTrue);
    expect(matchesSearch(rent, 'مستشفي'), isTrue);
    expect(matchesSearch(coffee, 'café'), isTrue);
    expect(matchesSearch(coffee, ''), isTrue);
    expect(matchesSearch(food, 'بنزين'), isFalse);
  });

  test('opens a legacy backup without pool and keeps it valid', () {
    final raw = jsonDecode(File('test/sample.json').readAsStringSync()) as Json;
    expect(raw.containsKey('pool'), isFalse);
    final loaded = AppData.fromJson(raw);
    expect(loaded.pool, 0);
    expect(loaded.txs, isNotEmpty);
    expect(AppData.fromJson(jsonDecode(jsonEncode(loaded.toJson()))).toJson(), loaded.toJson());
  });

  group('the plan', () {
    Tx tx(String id, int amount, String date, {bool income = false, String category = 'أكل'}) => Tx(id: id, income: income, amount: amount, date: date, category: category);
    final d = AppData(
      pool: 415000,
      recurring: [Recurring(id: 'pay', income: true, amount: 1800000, category: 'مرتب', start: '2027-01-01', done: 1)],
      txs: [tx('pay-2027-01-01', 1800000, '2027-01-01', income: true)],
      budgets: [Budget('أكل', 1240000)],
      installments: [
        Installment(id: 'a', name: 'موبايل', amount: 125000, count: 12, firstDue: '2026-06-12', paidBefore: 7), // ends in May
        Installment(id: 'b', name: 'غسالة', amount: 90000, count: 10, firstDue: '2026-11-22', paidBefore: 2), // ends in August
      ],
    );
    const today = '2027-01-10';

    test('an installment that ends becomes savings', () {
      int saving(int n) => savingIn(d, shiftMonth('2027-01', n), '2027-01') ~/ 100;
      expect([for (var n = 0; n < 12; n++) saving(n)], [2000, 2000, 2000, 2000, 2000, 3250, 3250, 3250, 4150, 4150, 4150, 4150]);
      final early = d.change(installments: d.installments.edit('a', (i) => i.withPayments([for (var n = 0; n < 5; n++) Payment(id: '$n', amount: 125000, date: today)])));
      expect(savingIn(early, '2027-02', '2027-01'), 325000);
      expect(savingIn(d.change(pool: 0), '2027-10', '2027-01'), 0);
      expect(savingIn(d.change(pool: 100000), '2027-01', '2027-01'), 0);
    });

    test("the savings are kept back from the day's limit until they are set aside", () {
      final p = planFor(d, today);
      expect((p.reserved, p.toSave, p.free, p.perDay), (215000, 200000, 1385000, 62900));
      final spent = planFor(d.change(txs: [...d.txs, tx('x', 80000, today)]), today);
      expect((spent.perDay, spent.leftToday, spent.perDayFromTomorrow), (62900, -17100, 62100));
      final saved = planFor(d.change(goals: [Goal(id: 'g', name: 'g', moves: [Payment(id: 'm', amount: 200000, date: today)])]), today);
      expect((saved.toSave, saved.free), (0, p.free));
    });

    test('a recurring entry written today is not spending', () {
      final r = d.change(recurring: [Recurring(id: 'rent', income: false, amount: 5000, category: 'x', start: today, done: 1)], txs: [tx('rent-$today', 5000, today), tx('y', 700, today)]);
      expect(spentOn(r, today), 700);
    });

    test('buying waits for an installment to end, and never takes from the savings', () {
      expect(splitFor(d, today).free, 145000);
      final yes = askInstallment(d, today, 145000), wait = askInstallment(d, today, 150000), no = askInstallment(d, today, 400000);
      expect((yes.verdict, yes.amount), (Verdict.yes, 0));
      expect((wait.verdict, wait.month, wait.amount), (Verdict.wait, '2027-06', 120000));
      expect((no.verdict, no.amount), (Verdict.no, 255000));
      final cash = askCash(d, today, 1385000 + 290000);
      expect((cash.verdict, cash.month, cash.amount), (Verdict.wait, '2027-03', 0));
      expect(askCash(d, today, 1385000).verdict, Verdict.yes);
      expect(askCash(d.change(budgets: [Budget('أكل', 9000000)]), today, 2000000).verdict, Verdict.no);
    });

    test('warns about a budget going too fast, not about one bill', () {
      AppData at(List<int> amounts) => AppData(budgets: [Budget('أكل', 10000)], txs: [for (final (i, a) in amounts.indexed) tx('$i', a, '2027-01-0${i + 1}')]);
      expect(budgetAtRisk(at([4000, 4000]), today)?.category, 'أكل');
      expect(budgetAtRisk(at([10000]), today), isNull);
      expect(budgetAtRisk(at([4000, 3000]), today), isNull);
      expect(budgetAtRisk(at([9000, 3000]), today), isNull); // already over, which has its own alert
      expect(budgetAtRisk(at([4000, 4000]), '2027-01-30'), isNull);
    });

    test('is kept, and older copies without it still open', () {
      expect(AppData.fromJson(jsonDecode(jsonEncode(d))).pool, 415000);
      expect(AppData.fromJson({...d.toJson()}..remove('pool')).pool, 0);
    });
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
