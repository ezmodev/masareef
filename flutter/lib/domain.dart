// The data and every calculation. Same rules and same JSON as the web app (src/domain.ts).
//
// Money is whole piastres (1 EGP = 100) and gold is whole milligrams, so sums never drift.
// Dates are local calendar days written as YYYY-MM-DD, so they compare as text.
import 'dart:math';

typedef Json = Map<String, dynamic>;

/// Anything saved in a list and found again by its id.
abstract class Entry {
  String get id;
  Json toJson();
}

class Tx implements Entry {
  Tx({required this.id, required this.income, required this.amount, required this.date, required this.category, this.note = ''});
  Tx.fromJson(Json j)
    : this(id: _id(j['id']), income: _type(j['type']), amount: _money(j['amount']), date: _day(j['date']), category: _id(j['category']), note: j['note'] as String);
  @override
  final String id;
  final bool income;
  final int amount;
  final String date, category, note;
  @override
  Json toJson() => {'id': id, 'type': income ? 'income' : 'expense', 'amount': amount, 'date': date, 'category': category, 'note': note};
}

class Payment {
  Payment({required this.id, required this.amount, required this.date, this.out = false});
  final String id;
  final int amount;
  final String date;
  final bool out; // only for goals: money taken out
  Json toJson({bool goal = false}) => {'id': id, 'amount': amount, 'date': date, if (goal) 'dir': out ? 'out' : 'in'};
}

/// Payments saved by the web app have no id, so one is made from the parent and the position.
List<Payment> _payments(String parent, Object? raw, {bool goal = false}) => [
  for (final (i, p) in (raw as List).cast<Json>().indexed)
    Payment(id: p['id'] as String? ?? '$parent-$i', amount: _money(p['amount']), date: _day(p['date']), out: goal && _oneOf(p['dir'], const ['in', 'out']) == 'out'),
];

class Installment implements Entry {
  Installment({required this.id, required this.name, required this.amount, required this.count, required this.firstDue, this.paidBefore = 0, this.payments = const []});
  factory Installment.fromJson(Json j) => Installment(
    id: _id(j['id']),
    name: _id(j['name']),
    amount: _money(j['amount']),
    count: _whole(j['count'], maxInstallments),
    firstDue: _day(j['firstDue']),
    paidBefore: _whole(j['paidBefore'], maxInstallments),
    payments: _payments(j['id'] as String, j['payments']),
  );
  @override
  final String id;
  final String name, firstDue;
  final int amount, count, paidBefore; // paidBefore: already paid before the app was used, so in no month's totals
  final List<Payment> payments;

  // Two devices can record the same payment before they sync, so the count is capped.
  int get paid => min(count, paidBefore + payments.length);
  int get left => (count - paid) * amount;
  bool get open => paid < count;
  String due(int index) => addMonths(firstDue, index);

  Installment withPayments(List<Payment> p) => Installment(id: id, name: name, amount: amount, count: count, firstDue: firstDue, paidBefore: paidBefore, payments: p);
  @override
  Json toJson() => {
    'id': id, 'name': name, 'amount': amount, 'count': count, 'firstDue': firstDue, 'paidBefore': paidBefore, //
    'payments': [for (final p in payments) p.toJson()],
  };
}

const karats = [24, 22, 21, 18];
const maxInstallments = 480;

class Loan implements Entry {
  Loan({required this.id, required this.mine, required this.person, required this.karat, required this.amount, required this.date, this.due = '', this.note = '', this.payments = const []});
  factory Loan.fromJson(Json j) => Loan(
    id: _id(j['id']),
    mine: _oneOf(j['dir'], const ['borrowed', 'lent']) == 'borrowed',
    person: _id(j['person']),
    karat: j['karat'] == 0 ? 0 : _karat(j['karat']),
    amount: _money(j['amount']),
    date: _day(j['date']),
    due: j['due'] == '' ? '' : _day(j['due']),
    note: j['note'] as String,
    payments: _payments(j['id'] as String, j['payments']),
  );
  @override
  final String id;
  final bool mine; // the user owes it; otherwise it is owed to them
  final String person, date, due, note;
  final int karat; // 0 = money; otherwise the loan and its payments are milligrams of gold
  final int amount;
  final List<Payment> payments;

  bool get gold => karat != 0;
  int get left => max(0, amount - _sum(payments));

  Loan withPayments(List<Payment> p) => Loan(id: id, mine: mine, person: person, karat: karat, amount: amount, date: date, due: due, note: note, payments: p);
  @override
  Json toJson() => {
    'id': id, 'dir': mine ? 'borrowed' : 'lent', 'person': person, 'karat': karat, 'amount': amount, 'date': date, 'due': due, 'note': note, //
    'payments': [for (final p in payments) p.toJson()],
  };
}

/// Written into the transactions by itself every month, on the same day as [start].
class Recurring implements Entry {
  Recurring({required this.id, required this.income, required this.amount, required this.category, this.note = '', required this.start, this.done = 0});
  Recurring.fromJson(Json j)
    : this(id: _id(j['id']), income: _type(j['type']), amount: _money(j['amount']), category: _id(j['category']), note: j['note'] as String, start: _day(j['start']), done: _whole(j['done']));
  @override
  final String id;
  final bool income;
  final int amount;
  final String category, note, start;
  final int done; // how many months were already written, so a deleted entry does not come back

  String get next => addMonths(start, done);
  Recurring change({int? amount, String? start, int? done}) =>
      Recurring(id: id, income: income, amount: amount ?? this.amount, category: category, note: note, start: start ?? this.start, done: done ?? this.done);
  @override
  Json toJson() => {'id': id, 'type': income ? 'income' : 'expense', 'amount': amount, 'category': category, 'note': note, 'start': start, 'done': done};
}

class Budget implements Entry {
  Budget(this.category, this.amount);
  Budget.fromJson(Json j) : this(_id(j['category']), _money(j['amount']));
  final String category;
  final int amount;
  @override
  String get id => category;
  @override
  Json toJson() => {'category': category, 'amount': amount};
}

class Goal implements Entry {
  Goal({required this.id, required this.name, this.target = 0, this.opening = 0, this.moves = const []});
  factory Goal.fromJson(Json j) =>
      Goal(id: _id(j['id']), name: _id(j['name']), target: _whole(j['target']), opening: _whole(j['opening']), moves: _payments(j['id'] as String, j['moves'], goal: true));
  @override
  final String id;
  final String name;
  final int target; // 0 = no target
  final int opening; // saved before the app was used, so in no month's totals
  final List<Payment> moves;

  int get saved => max(0, opening + moves.fold(0, (a, m) => a + (m.out ? -m.amount : m.amount)));
  Goal withMoves(List<Payment> m) => Goal(id: id, name: name, target: target, opening: opening, moves: m);
  @override
  Json toJson() => {
    'id': id, 'name': name, 'target': target, 'opening': opening, //
    'moves': [for (final m in moves) m.toJson(goal: true)],
  };
}

class GoldItem implements Entry {
  GoldItem({required this.id, required this.name, required this.mg, required this.karat, required this.date, this.paid = 0, this.sold});
  factory GoldItem.fromJson(Json j) => GoldItem(
    id: _id(j['id']),
    name: _id(j['name']),
    mg: _money(j['mg']),
    karat: _karat(j['karat']),
    date: _day(j['date']),
    paid: _whole(j['paid']),
    sold: j['sold'] == null ? null : _payments(j['id'] as String, [j['sold']]).single,
  );
  @override
  final String id;
  final String name, date;
  final int mg, karat;
  final int paid; // 0 = already owned or a gift, so in no month's totals
  final Payment? sold;

  GoldItem withSale(Payment? p) => GoldItem(id: id, name: name, mg: mg, karat: karat, date: date, paid: paid, sold: p);
  @override
  Json toJson() => {'id': id, 'name': name, 'mg': mg, 'karat': karat, 'date': date, 'paid': paid, 'sold': sold?.toJson()};
}

class AppData {
  const AppData({
    this.txs = const [], this.recurring = const [], this.budgets = const [], this.goals = const [], this.gold = const [], //
    this.installments = const [], this.loans = const [], this.goldPrice = 0, this.goldPriceDate = '', this.leadDays = 3,
  });

  /// Throws when any record is unsound, so data is never partly read.
  factory AppData.fromJson(Object? raw) {
    try {
      final j = raw as Json;
      if (j['version'] != 1) throw const FormatException('version');
      List<T> list<T extends Entry>(String key, T Function(Json) read) {
        final out = [for (final r in j[key] as List) read(r as Json)];
        if (out.map((r) => r.id).toSet().length != out.length) throw FormatException('repeated id in $key');
        return out;
      }

      return AppData(
        txs: list('txs', Tx.fromJson),
        recurring: list('recurring', Recurring.fromJson),
        budgets: list('budgets', Budget.fromJson),
        goals: list('goals', Goal.fromJson),
        gold: list('gold', GoldItem.fromJson),
        installments: list('installments', Installment.fromJson),
        loans: list('loans', Loan.fromJson),
        goldPrice: _whole(j['goldPrice']),
        goldPriceDate: j['goldPriceDate'] == '' ? '' : _day(j['goldPriceDate']),
        leadDays: _whole(j['leadDays'], 30),
      );
    } on TypeError {
      throw const FormatException('not masareef data');
    }
  }

  final List<Tx> txs;
  final List<Recurring> recurring;
  final List<Budget> budgets;
  final List<Goal> goals;
  final List<GoldItem> gold;
  final List<Installment> installments;
  final List<Loan> loans;
  final int goldPrice; // one gram of 21 karat, 0 until the user enters it
  final String goldPriceDate;
  final int leadDays; // how early to remind

  AppData change({
    List<Tx>? txs, List<Recurring>? recurring, List<Budget>? budgets, List<Goal>? goals, List<GoldItem>? gold, //
    List<Installment>? installments, List<Loan>? loans, int? goldPrice, String? goldPriceDate, int? leadDays,
  }) => AppData(
    txs: txs ?? this.txs,
    recurring: recurring ?? this.recurring,
    budgets: budgets ?? this.budgets,
    goals: goals ?? this.goals,
    gold: gold ?? this.gold,
    installments: installments ?? this.installments,
    loans: loans ?? this.loans,
    goldPrice: goldPrice ?? this.goldPrice,
    goldPriceDate: goldPriceDate ?? this.goldPriceDate,
    leadDays: leadDays ?? this.leadDays,
  );

  bool get isEmpty => [txs, recurring, budgets, goals, gold, installments, loans].every((l) => l.isEmpty);

  Json toJson() => {
    'version': 1,
    for (final (key, list) in [
      ('txs', txs), ('recurring', recurring), ('budgets', budgets), ('goals', goals), ('gold', gold), ('installments', installments), ('loans', loans), //
    ])
      key: [for (final Entry r in list) r.toJson()],
    'goldPrice': goldPrice,
    'goldPriceDate': goldPriceDate,
    'leadDays': leadDays,
  };
}

// ---------- changing lists ----------
extension Records<T extends Entry> on List<T> {
  /// Replaces the record with the same id, or adds it at the end.
  List<T> put(T x) => any((o) => o.id == x.id) ? [for (final o in this) o.id == x.id ? x : o] : [...this, x];
  List<T> drop(String id) => [
    for (final o in this)
      if (o.id != id) o,
  ];
  List<T> edit(String id, T Function(T) change) => [for (final o in this) o.id == id ? change(o) : o];
}

final _random = Random.secure();
String newId() => [for (var i = 0; i < 12; i++) _random.nextInt(256).toRadixString(16).padLeft(2, '0')].join();

// ---------- reading ----------
Never _bad(Object? x) => throw FormatException('unexpected value: $x');
String _id(Object? x) => x is String && x.isNotEmpty ? x : _bad(x);
int _whole(Object? x, [int most = 9007199254740991]) {
  // Numbers read from JSON on the web are doubles.
  final n = x is num && x == x.roundToDouble() ? x.toInt() : _bad(x);
  return n >= 0 && n <= most ? n : _bad(x);
}

int _money(Object? x) => _whole(x) > 0 ? _whole(x) : _bad(x);
String _day(Object? x) => x is String && isDay(x) ? x : _bad(x);
String _oneOf(Object? x, List<String> options) => options.contains(x) ? x as String : _bad(x);
bool _type(Object? x) => _oneOf(x, const ['income', 'expense']) == 'income';
int _karat(Object? x) => karats.contains(_whole(x)) ? _whole(x) : _bad(x);

// ---------- categories ----------
const expenseCategories = ['أكل وبقالة', 'مواصلات', 'سكن وإيجار', 'فواتير', 'موبايل ونت', 'صحة', 'تعليم', 'لبس', 'خروجات', 'هدايا ومناسبات', 'أخرى'];
const incomeSources = ['مرتب', 'شغل حر', 'مشروع', 'إيجار', 'أرباح', 'أخرى'];

List<String> categoriesFor(AppData d, bool income) => {
  ...income ? incomeSources : expenseCategories,
  if (!income) ...d.budgets.map((b) => b.category),
  ...d.txs.where((t) => t.income == income).map((t) => t.category),
  ...d.recurring.where((t) => t.income == income).map((t) => t.category),
}.toList();

// ---------- dates ----------
String _pad(int n) => n.toString().padLeft(2, '0');
String toDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_pad(d.month)}-${_pad(d.day)}';

/// Noon, so a clock change never moves it to another day.
DateTime dateOf(String day) => DateTime(int.parse(day.substring(0, 4)), int.parse(day.substring(5, 7)), int.parse(day.substring(8, 10)), 12);
String monthOf(String day) => day.substring(0, 7);

bool isDay(String s) => RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) && s.substring(5, 7) != '00' && s.substring(8) != '00' && toDay(dateOf(s)) == s;

/// Same day [n] months later; the 31st becomes the last day of a shorter month.
String addMonths(String day, int n) {
  final d = dateOf(day);
  final last = DateTime(d.year, d.month + n + 1, 0, 12);
  return toDay(DateTime(last.year, last.month, min(d.day, last.day), 12));
}

String shiftMonth(String month, int n) => monthOf(addMonths('$month-01', n));
String monthEnd(String month) => toDay(DateTime(int.parse(month.substring(0, 4)), int.parse(month.substring(5)) + 1, 0, 12));
String addDays(String day, int n) {
  final d = dateOf(day);
  return toDay(DateTime(d.year, d.month, d.day + n, 12));
}

int daysBetween(String from, String to) {
  DateTime utc(String s) => DateTime.utc(int.parse(s.substring(0, 4)), int.parse(s.substring(5, 7)), int.parse(s.substring(8, 10)));
  return utc(to).difference(utc(from)).inDays;
}

// ---------- typed numbers ----------
/// Reads Arabic or Latin digits. Returns a whole number of the smallest unit, or null when the text is not a clear positive number.
int? _parseUnits(String text, int decimals) {
  final s = text
      .trim()
      .replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}')
      .replaceAllMapped(RegExp('[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x6f0}')
      .replaceAll('٬', ',')
      .replaceAll('٫', '.');
  // A comma is only accepted as a thousands separator, so "1,5" is refused rather than read as 15.
  final m = RegExp(r'^(\d+|\d{1,3}(?:,\d{3})+)(?:\.(\d+))?$').firstMatch(s);
  final fraction = m?[2] ?? '';
  if (m == null || fraction.length > decimals) return null;
  final digits = m[1]!.replaceAll(',', '') + fraction.padRight(decimals, '0');
  final value = digits.length > 15 ? 0 : int.parse(digits);
  return value > 0 && value <= 10000000000000 ? value : null;
}

int? parseAmount(String text) => _parseUnits(text, 2);
int? parseGrams(String text) => _parseUnits(text, 3);
String amountToInput(int p) => p % 100 == 0 ? '${p ~/ 100}' : (p / 100).toStringAsFixed(2);
String gramsToInput(int mg) => mg % 1000 == 0 ? '${mg ~/ 1000}' : (mg / 1000).toStringAsFixed(3).replaceFirst(RegExp(r'0+$'), '');

int _sum(Iterable<Payment> xs) => xs.fold(0, (a, p) => a + p.amount);

// ---------- gold ----------
/// Estimated value, to the nearest pound, from the price of a 21 karat gram.
int goldValue(AppData d, int mg, int karat) => (mg * d.goldPrice * karat / 21 / 1000 / 100).round() * 100;

// ---------- recurring ----------
/// Writes every recurring entry that has come due. Returns the same data when there is nothing to add.
/// [gone] holds the ids of deleted transactions, which stay deleted.
AppData applyRecurring(AppData d, String today, {Set<String> gone = const {}}) {
  final added = <Tx>[];
  var changed = false;
  final have = {for (final t in d.txs) t.id};
  final recurring = [
    for (final r in d.recurring)
      () {
        var done = r.done;
        for (var date = addMonths(r.start, done); date.compareTo(today) <= 0; date = addMonths(r.start, ++done)) {
          final id = '${r.id}-$date';
          if (!have.contains(id) && !gone.contains(id)) added.add(Tx(id: id, income: r.income, amount: r.amount, date: date, category: r.category, note: r.note));
        }
        if (done == r.done) return r;
        changed = true;
        return r.change(done: done);
      }(),
  ];
  return changed ? d.change(recurring: recurring, txs: [...d.txs, ...added]) : d;
}

// ---------- the month ----------
class Summary {
  int income = 0, expenses = 0, installments = 0, borrowed = 0, repaidToMe = 0, lent = 0, repaid = 0;
  int saved = 0; // put into goals or spent on gold
  int unsaved = 0; // taken out of goals or got for gold
  int get cashIn => income + borrowed + repaidToMe + unsaved;
  int get cashOut => expenses + installments + lent + repaid + saved;
  int get left => cashIn - cashOut;
}

/// Money that moved in the month. Gold loans are weights, not money, so they are left out.
Summary monthSummary(AppData d, String month) {
  final s = Summary();
  bool here(String date) => date.startsWith(month);
  int paid(List<Payment> ps) => _sum(ps.where((p) => here(p.date)));
  for (final t in d.txs.where((t) => here(t.date))) {
    t.income ? s.income += t.amount : s.expenses += t.amount;
  }
  for (final i in d.installments) {
    s.installments += paid(i.payments);
  }
  for (final l in d.loans.where((l) => !l.gold)) {
    final principal = here(l.date) ? l.amount : 0;
    if (l.mine) {
      s.borrowed += principal;
      s.repaid += paid(l.payments);
    } else {
      s.lent += principal;
      s.repaidToMe += paid(l.payments);
    }
  }
  for (final m in d.goals.expand((g) => g.moves).where((m) => here(m.date))) {
    m.out ? s.unsaved += m.amount : s.saved += m.amount;
  }
  for (final g in d.gold) {
    if (here(g.date)) s.saved += g.paid;
    if (g.sold != null && here(g.sold!.date)) s.unsaved += g.sold!.amount;
  }
  return s;
}

/// Spending per category, biggest first.
List<(String, int)> byCategory(AppData d, String month) {
  final totals = <String, int>{};
  for (final t in d.txs) {
    if (!t.income && t.date.startsWith(month)) totals[t.category] = (totals[t.category] ?? 0) + t.amount;
  }
  return [for (final e in totals.entries) (e.key, e.value)]..sort((a, b) => b.$2 - a.$2);
}

class BudgetLine {
  BudgetLine(this.category, this.amount, this.spent);
  final String category;
  final int amount, spent;
  bool get over => spent > amount;
}

List<BudgetLine> budgetLines(AppData d, String month) {
  final spent = {for (final (c, n) in byCategory(d, month)) c: n};
  return [for (final b in d.budgets) BudgetLine(b.category, b.amount, spent[b.category] ?? 0)];
}

// ---------- what is still due ----------
enum DueKind { installment, borrowed, lent }

class Due {
  Due(this.kind, this.id, this.title, this.date, this.amount, [this.karat = 0]);
  final DueKind kind;
  final String id, title, date;
  final int amount; // milligrams when karat is set
  final int karat;
}

/// Everything unpaid with a due date up to and including [until], oldest first.
List<Due> duesUntil(AppData d, String until) {
  bool by(String date) => date.compareTo(until) <= 0;
  final dues = <Due>[
    for (final i in d.installments)
      for (var n = i.paid; n < i.count && by(i.due(n)); n++) Due(DueKind.installment, i.id, i.name, i.due(n), i.amount),
    for (final l in d.loans)
      if (l.due != '' && by(l.due) && l.left > 0) Due(l.mine ? DueKind.borrowed : DueKind.lent, l.id, l.person, l.due, l.left, l.karat),
  ];
  // Dart's sort may reorder equal items, so the position breaks ties.
  final order = {for (final (i, x) in dues.indexed) x: i};
  return dues..sort((a, b) => a.date != b.date ? a.date.compareTo(b.date) : order[a]! - order[b]!);
}

int owedTotal(List<Due> dues) => dues.where((x) => x.kind != DueKind.lent && x.karat == 0).fold(0, (a, x) => a + x.amount);

// ---------- what is free to spend ----------
/// Recurring expenses that will still be written by [until], with their day.
List<(Recurring, String)> comingExpenses(AppData d, String until) => [
  for (final r in d.recurring)
    if (!r.income)
      for (var n = r.done; addMonths(r.start, n).compareTo(until) <= 0; n++) (r, addMonths(r.start, n)),
];

class Plan {
  Plan(this.left, this.reserved, this.days);
  final int left; // what remains of the month's money now
  final int reserved; // what must still be paid before the month ends
  final int days; // until the end of the month, today included
  int get free => left - reserved;

  /// Whole pounds, rounded down so it never promises more than there is.
  int get perDay => free <= 0 ? 0 : free ~/ days ~/ 100 * 100;
}

/// Money others owe the user is not counted before it arrives, and gold owed is not money.
Plan planFor(AppData d, String today) {
  final month = monthOf(today);
  final end = monthEnd(month);
  final coming = comingExpenses(d, end).fold(0, (a, x) => a + x.$1.amount);
  return Plan(monthSummary(d, month).left, owedTotal(duesUntil(d, end)) + coming, daysBetween(today, end) + 1);
}

// ---------- alerts ----------
enum AlertLevel { late, today, soon, budget, over }

class AppAlert {
  AppAlert(this.level, this.title, this.amount, {this.days = 0, this.due});
  final AlertLevel level;
  final String title;
  final int amount, days;
  final Due? due;
}

List<AppAlert> alerts(AppData d, String today) {
  final month = monthOf(today);
  final s = monthSummary(d, month);
  return [
    for (final due in duesUntil(d, addDays(today, d.leadDays)))
      () {
        final days = daysBetween(today, due.date);
        final level = days < 0 ? AlertLevel.late : (days == 0 ? AlertLevel.today : AlertLevel.soon);
        return AppAlert(level, due.title, due.amount, days: days, due: due);
      }(),
    for (final b in budgetLines(d, month))
      if (b.over) AppAlert(AlertLevel.budget, b.category, b.spent - b.amount),
    if (s.income > 0 && s.left < 0) AppAlert(AlertLevel.over, '', -s.left),
  ];
}
