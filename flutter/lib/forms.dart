import 'dart:math';

import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';

import 'domain.dart';
import 'look.dart';
import 'plan.dart';
import 'reminders.dart';
import 'store.dart';

const _badAmount = 'اكتب مبلغ صحيح، زي 250 أو 99.50';
const _badWeight = 'اكتب وزن صحيح، زي 5 أو 4.25';
String _amountError(int karat) => karat == 0 ? _badAmount : _badWeight;
int? _readAmount(String text, int karat) => karat == 0 ? parseAmount(text) : parseGrams(text);
String _showAmount(int n, int karat) => karat == 0 ? amountToInput(n) : gramsToInput(n);

/// An empty field means zero; null means the text is wrong.
int? _readOptional(String text) => RegExp(r'^[0٠]?$').hasMatch(text.trim()) ? 0 : parseAmount(text);
int? _readCount(String text) {
  final p = RegExp(r'^[0٠]$').hasMatch(text.trim()) ? 0 : parseAmount(text);
  return p != null && p % 100 == 0 && p ~/ 100 <= maxInstallments ? p ~/ 100 : null;
}

String _shown(int amount) => amount == 0 ? '' : amountToInput(amount);

// ---------- fields ----------
class Labeled extends StatelessWidget {
  const Labeled(this.label, this.child, {super.key, this.error = '', this.hint});
  final String label, error;
  final String? hint;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 5,
    children: [
      Soft(label),
      child,
      if (error != '') Semantics(liveRegion: true, child: T(error, size: 14, color: context.c.bad)) else if (hint case final h?) Soft(h, size: 13),
    ],
  );
}

/// A row of two fields.
class Two extends StatelessWidget {
  const Two(this.a, this.b, {super.key});
  final Widget a, b;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [Expanded(child: a), Expanded(child: b)],
  );
}

class DateButton extends StatelessWidget {
  const DateButton(this.day, this.onChange, {super.key, this.optional = false, this.first, this.outlined = false});
  final String day;
  final ValueChanged<String> onChange;
  final bool optional, outlined;
  final String? first;

  Future<void> _pick(BuildContext context) async {
    final from = first == null ? DateTime(2000) : dateOf(first!);
    final to = DateTime(2100);
    var start = day == '' ? DateTime.now() : dateOf(day);
    if (start.isBefore(from)) start = from;
    if (start.isAfter(to)) start = to;
    final picked = await showDatePicker(context: context, initialDate: start, firstDate: from, lastDate: to);
    if (picked != null) onChange(toDay(picked));
  }

  @override
  Widget build(BuildContext context) => Tap(
    onTap: () => _pick(context),
    color: outlined ? null : context.c.panel,
    border: outlined ? context.c.off : context.c.line,
    child: Container(
      height: 48,
      padding: const EdgeInsetsDirectional.only(start: 12),
      child: Row(
        children: [
          Expanded(child: T(day == '' ? 'من غير معاد' : dayFull(day), size: 14, lines: 1, color: day == '' ? context.c.soft : null)),
          if (optional && day != '') Round(Pic.close, 'شيل المعاد', () => onChange('')),
        ],
      ),
    ),
  );
}

/// What every form shares: its text fields, and showing mistakes only after the first try.
abstract class _FormState<W extends StatefulWidget> extends State<W> {
  Store get store;
  bool tried = false;
  final _texts = <String, TextEditingController>{};

  void start(String key, [String text = '']) => _texts[key] = TextEditingController(text: text)..addListener(() => setState(() {}));
  String text(String key) => _texts[key]!.text;
  void setText(String key, String value) => _texts[key]!.text = value;
  @override
  void dispose() {
    for (final t in _texts.values) {
      t.dispose();
    }
    super.dispose();
  }

  Widget words(String key, String label, {String error = '', String? hint, String? example, bool focus = false, int most = 60}) => Labeled(
    label,
    TextField(controller: _texts[key], autofocus: focus, inputFormatters: [LengthLimitingTextInputFormatter(most)], decoration: InputDecoration(hintText: example)),
    error: tried ? error : '',
    hint: hint,
  );
  Widget amount(String key, String label, {String error = '', String? hint, bool focus = false, bool count = false}) => Labeled(
    label,
    TextField(
      controller: _texts[key],
      autofocus: focus,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
      keyboardType: TextInputType.numberWithOptions(decimal: !count),
      style: TextStyle(fontSize: count ? 16 : 21, fontWeight: FontWeight.w600, height: 1.05),
      decoration: const InputDecoration(hintText: '0'),
    ),
    error: tried ? error : '',
    hint: hint,
  );

  /// Applies the change and closes, or shows what is missing when [ok] is false.
  void save(bool ok, AppData Function(AppData) change, String done) {
    if (!ok) return setState(() => tried = true);
    Navigator.pop(context);
    store.update(change, done);
  }

  Widget footer(VoidCallback onSave, {String text = 'حفظ', VoidCallback? onDelete}) => Row(
    spacing: 10,
    children: [
      Expanded(child: Btn(text, onSave, tall: 54, size: 17)),
      if (onDelete != null) Btn('حذف', onDelete, kind: Kind.danger),
    ],
  );
}

// ---------- installments ----------
class InstallmentForm extends StatefulWidget {
  const InstallmentForm(this.store, this.reminders, {super.key, this.item});
  final Store store;
  final Reminders reminders;
  final Installment? item;
  @override
  State<InstallmentForm> createState() => _InstallmentFormState();
}

class _InstallmentFormState extends _FormState<InstallmentForm> {
  @override
  Store get store => widget.store;
  late final item = widget.item;
  late String firstDue = item?.firstDue ?? store.today;
  @override
  void initState() {
    super.initState();
    start('name', item?.name ?? '');
    start('amount', _shown(item?.amount ?? 0));
    start('count', item == null ? '' : '${item!.count}');
    start('before', '${item?.paidBefore ?? 0}');
  }

  @override
  Widget build(BuildContext context) {
    final name = text('name').trim();
    final value = parseAmount(text('amount'));
    final n = _readCount(text('count')) ?? 0;
    final before = _readCount(text('before'));
    final paid = (before ?? 0) + (item?.payments.length ?? 0);
    final countBad = n == 0 ? 'اكتب عدد الشهور' : (paid > n ? 'المدفوع بالفعل ($paid) أكتر من عدد الأقساط' : '');
    return Sheet(item == null ? 'قسط جديد' : 'تعديل القسط', [
      words('name', 'القسط على إيه؟', example: 'موبايل، عربية، جمعية', focus: item == null, error: name == '' ? 'اكتب اسم للقسط' : ''),
      Two(amount('amount', 'قيمة القسط في الشهر', error: value == null ? _badAmount : ''), amount('count', 'عدد الأقساط كلها', count: true, error: countBad)),
      Two(
        Labeled('تاريخ أول قسط', DateButton(firstDue, (d) => setState(() => firstDue = d))),
        amount('before', 'دفعت كام قسط قبل كده؟', count: true, error: before == null ? 'اكتب رقم، أو 0' : ''),
      ),
      if (value != null && n > 0) Soft('الإجمالي ${money(value * n)}، وآخر قسط ${dayFull(addMonths(firstDue, n - 1))}'),
      footer(
        () {
          final ok = name != '' && value != null && before != null && countBad == '';
          save(ok, (d) {
            final now = d.installments.where((i) => i.id == item?.id).firstOrNull;
            return d.change(
              installments: d.installments.put(
                Installment(id: item?.id ?? newId(), name: name, amount: value!, count: n, firstDue: firstDue, paidBefore: before!, payments: (now ?? item)?.payments ?? const []),
              ),
            );
          }, 'اتحفظ القسط');
          if (ok) widget.reminders.ask();
        },
        onDelete: item == null ? null : () => save(true, (d) => d.change(installments: d.installments.drop(item!.id)), 'اتحذف القسط ودفعاته'),
      ),
    ]);
  }
}

// ---------- loans ----------
class LoanForm extends StatefulWidget {
  const LoanForm(this.store, this.reminders, {super.key, this.loan, this.mine = true});
  final Store store;
  final Reminders reminders;
  final Loan? loan;
  final bool mine;
  @override
  State<LoanForm> createState() => _LoanFormState();
}

class _LoanFormState extends _FormState<LoanForm> {
  @override
  Store get store => widget.store;
  late final loan = widget.loan;
  late bool mine = loan?.mine ?? widget.mine;
  late int karat = loan?.karat ?? 0;
  late String date = loan?.date ?? store.today;
  late String due = loan?.due ?? '';
  @override
  void initState() {
    super.initState();
    start('person', loan?.person ?? '');
    start('amount', loan == null ? '' : _showAmount(loan!.amount, loan!.karat));
    start('note', loan?.note ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final person = text('person').trim();
    final value = _readAmount(text('amount'), karat);
    final repaid = loan == null ? 0 : loan!.amount - loan!.left;
    final amountBad = value == null ? _amountError(karat) : (value < repaid ? 'اتسدد منها ${amountText(repaid, karat)} بالفعل' : '');
    final dueBad = due != '' && due.compareTo(date) < 0 ? 'معاد السداد قبل تاريخ السلفة' : '';
    return Sheet(loan == null ? 'سلفة جديدة' : 'تعديل السلفة', [
      Segments(value: mine, options: const [(true, 'أنا استلفت'), (false, 'أنا سلّفت')], onChange: (v) => setState(() => mine = v)),
      words('person', mine ? 'استلفت من مين؟' : 'سلّفت مين؟', focus: loan == null, error: person == '' ? 'اكتب الاسم' : ''),
      // Money and gold cannot be swapped once there are payments in one of them.
      if (loan == null || loan!.payments.isEmpty)
        Segments(
          value: karat != 0,
          options: const [(false, 'فلوس'), (true, 'دهب')],
          onChange: (gold) => setState(() {
            if (gold == (karat != 0)) return;
            karat = gold ? 21 : 0;
            setText('amount', '');
          }),
        ),
      amount('amount', karat == 0 ? 'المبلغ بالجنيه' : 'الوزن بالجرام', error: amountBad),
      if (karat != 0) KaratField(karat, (k) => setState(() => karat = k)),
      Two(
        Labeled('تاريخ السلفة', DateButton(date, (d) => setState(() => date = d))),
        Labeled('معاد السداد (اختياري)', DateButton(due, (d) => setState(() => due = d), optional: true), error: tried ? dueBad : ''),
      ),
      words('note', 'ملاحظة (اختياري)', most: 120),
      footer(
        () {
          final ok = person != '' && amountBad == '' && dueBad == '';
          save(ok, (d) {
            final now = d.loans.where((l) => l.id == loan?.id).firstOrNull;
            return d.change(
              loans: d.loans.put(
                Loan(id: loan?.id ?? newId(), mine: mine, person: person, karat: karat, amount: value!, date: date, due: due, note: text('note').trim(), payments: (now ?? loan)?.payments ?? const []),
              ),
            );
          }, 'اتحفظت السلفة');
          if (ok && due != '') widget.reminders.ask();
        },
        onDelete: loan == null ? null : () => save(true, (d) => d.change(loans: d.loans.drop(loan!.id)), 'اتحذفت السلفة ودفعاتها'),
      ),
    ]);
  }
}

class KaratField extends StatelessWidget {
  const KaratField(this.value, this.onChange, {super.key});
  final int value;
  final ValueChanged<int> onChange;
  @override
  Widget build(BuildContext context) => Labeled('العيار', Segments(value: value, options: [for (final k in karats) (k, '$k')], onChange: onChange));
}

/// Pays the next installment, or part or all of a loan.
class PayForm extends StatefulWidget {
  const PayForm.installment(this.store, Installment this.inst, {super.key}) : loan = null;
  const PayForm.loan(this.store, Loan this.loan, {super.key}) : inst = null;
  final Store store;
  final Installment? inst;
  final Loan? loan;
  @override
  State<PayForm> createState() => _PayFormState();
}

class _PayFormState extends _FormState<PayForm> {
  @override
  Store get store => widget.store;
  late String date = store.today;
  @override
  void initState() {
    super.initState();
    final loan = widget.loan;
    start('amount', loan == null ? amountToInput(widget.inst!.amount) : _showAmount(loan.left, loan.karat));
  }

  @override
  Widget build(BuildContext context) {
    final PayForm(:inst, :loan) = widget;
    final karat = loan?.karat ?? 0;
    final value = _readAmount(text('amount'), karat);
    final bad = value == null ? _amountError(karat) : (loan != null && value > loan.left ? 'الباقي ${amountText(loan.left, karat)} بس' : '');
    return Sheet(inst != null ? 'دفع قسط ${inst.name}' : (loan!.mine ? 'سداد لـ ${loan.person}' : 'استلام من ${loan.person}'), [
      if (inst != null) Soft('القسط رقم ${inst.paid + 1} من ${inst.count}'),
      Two(
        amount('amount', karat == 0 ? 'المبلغ بالجنيه' : 'الوزن بالجرام', error: bad),
        Labeled('التاريخ', DateButton(date, (d) => setState(() => date = d))),
      ),
      footer(
        () => save(bad == '', (d) {
          final p = Payment(id: newId(), amount: value!, date: date);
          return inst != null
              ? d.change(installments: d.installments.edit(inst.id, (i) => i.open ? i.withPayments([...i.payments, p]) : i))
              : d.change(loans: d.loans.edit(loan!.id, (l) => value <= l.left ? l.withPayments([...l.payments, p]) : l));
        }, 'اتسجلت الدفعة'),
        text: loan?.mine == false ? 'تسجيل الاستلام' : 'تسجيل الدفع',
      ),
    ]);
  }
}

// ---------- budgets and recurring ----------
class BudgetForm extends StatefulWidget {
  const BudgetForm(this.store, {super.key, this.old});
  final Store store;
  final Budget? old;
  @override
  State<BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends _FormState<BudgetForm> {
  @override
  Store get store => widget.store;
  late final old = widget.old;
  late String category = old?.category ?? '';
  @override
  void initState() {
    super.initState();
    start('amount', _shown(old?.amount ?? 0));
    start('custom');
  }

  @override
  Widget build(BuildContext context) {
    final value = parseAmount(text('amount'));
    final chosen = category == '' ? text('custom').trim() : category;
    final budgets = store.data.budgets;
    final taken = old == null && budgets.any((b) => b.category == chosen);
    final free = categoriesFor(store.data, false).where((c) => !budgets.any((b) => b.category == c));
    return Sheet(old == null ? 'ميزانية لبند' : 'ميزانية ${old!.category}', [
      if (old == null)
        Labeled(
          'البند',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Chips(value: category, options: [for (final c in free) (c, c)], onChange: (c) => setState(() => category = c == category ? '' : c)),
              if (category == '') words('custom', 'أو اكتب بند جديد', most: 40),
            ],
          ),
          error: !tried || (chosen != '' && !taken) ? '' : (taken ? 'البند ده ليه ميزانية بالفعل' : 'اختار البند'),
        ),
      amount('amount', 'أقصى مبلغ في الشهر', focus: old != null, error: value == null ? _badAmount : ''),
      footer(
        () => save(value != null && chosen != '' && !taken, (d) => d.change(budgets: d.budgets.put(Budget(chosen, value!))), 'اتحفظت الميزانية'),
        onDelete: old == null ? null : () => save(true, (d) => d.change(budgets: d.budgets.drop(old!.id)), 'اتشالت الميزانية'),
      ),
    ]);
  }
}

class RecurringForm extends StatefulWidget {
  const RecurringForm(this.store, this.rule, {super.key});
  final Store store;
  final Recurring rule;
  @override
  State<RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends _FormState<RecurringForm> {
  @override
  Store get store => widget.store;
  late String next = widget.rule.next;
  @override
  void initState() {
    super.initState();
    start('amount', amountToInput(widget.rule.amount));
  }

  @override
  Widget build(BuildContext context) {
    final rule = widget.rule;
    final value = parseAmount(text('amount'));
    return Sheet(rule.category, [
      const Soft('التعديل بيبدأ من المرة الجاية، والحركات اللي اتسجلت قبل كده زي ما هي.'),
      Two(
        amount('amount', 'المبلغ بالجنيه', error: value == null ? _badAmount : ''),
        Labeled('المرة الجاية', DateButton(next, (d) => setState(() => next = d), first: addDays(store.today, 1))),
      ),
      footer(
        () => save(
          value != null && next.compareTo(store.today) > 0,
          (d) => d.change(recurring: d.recurring.edit(rule.id, (r) => next == r.next ? r.change(amount: value) : r.change(amount: value, start: next, done: 0))),
          'اتحفظ البند المتكرر',
        ),
        onDelete: () => save(true, (d) => d.change(recurring: d.recurring.drop(rule.id)), 'وقف التكرار'),
      ),
    ]);
  }
}

// ---------- savings ----------
class GoalForm extends StatefulWidget {
  const GoalForm(this.store, {super.key, this.goal});
  final Store store;
  final Goal? goal;
  @override
  State<GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends _FormState<GoalForm> {
  @override
  Store get store => widget.store;
  late final goal = widget.goal;
  @override
  void initState() {
    super.initState();
    start('name', goal?.name ?? '');
    start('target', _shown(goal?.target ?? 0));
    start('opening', _shown(goal?.opening ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    final name = text('name').trim();
    final target = _readOptional(text('target'));
    final opening = _readOptional(text('opening'));
    final moved = goal?.moves.fold(0, (a, m) => a + (m.out ? -m.amount : m.amount)) ?? 0;
    final openingBad = opening == null ? _badAmount : (opening + moved < 0 ? 'أقل من اللي اتسحب من الهدف' : '');
    return Sheet(goal == null ? 'ادخار فلوس' : 'تعديل الهدف', [
      words('name', 'بتحوّش لإيه؟', example: 'طوارئ، المصيف، عربية', focus: goal == null, error: name == '' ? 'اكتب اسم للهدف' : ''),
      Two(
        amount('target', 'عايز توصل لكام؟ (اختياري)', error: target == null ? _badAmount : ''),
        amount('opening', 'معاك منه كام دلوقتي؟', hint: 'مش هيتخصم من الشهر', error: openingBad),
      ),
      footer(
        () => save(name != '' && target != null && openingBad == '', (d) {
          final now = d.goals.where((g) => g.id == goal?.id).firstOrNull;
          return d.change(goals: d.goals.put(Goal(id: goal?.id ?? newId(), name: name, target: target!, opening: opening!, moves: (now ?? goal)?.moves ?? const [])));
        }, 'اتحفظ الهدف'),
        onDelete: goal == null ? null : () => save(true, (d) => d.change(goals: d.goals.drop(goal!.id)), 'اتحذف الهدف وحركاته'),
      ),
    ]);
  }
}

class MoveForm extends StatefulWidget {
  const MoveForm(this.store, this.goal, {super.key});
  final Store store;
  final Goal goal;
  @override
  State<MoveForm> createState() => _MoveFormState();
}

class _MoveFormState extends _FormState<MoveForm> {
  @override
  Store get store => widget.store;
  bool out = false;
  late String date = store.today;
  @override
  void initState() {
    super.initState();
    start('amount');
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final value = parseAmount(text('amount'));
    final bad = value == null ? _badAmount : (out && value > goal.saved ? 'فيه ${money(goal.saved)} بس' : '');
    return Sheet(goal.name, [
      Segments(value: out, options: const [(false, 'حوّشت'), (true, 'سحبت')], onChange: (v) => setState(() => out = v)),
      Two(
        amount('amount', 'المبلغ بالجنيه', focus: true, hint: out ? 'هيرجع للباقي في الشهر' : 'هيتخصم من الباقي في الشهر', error: bad),
        Labeled('التاريخ', DateButton(date, (d) => setState(() => date = d))),
      ),
      footer(
        () => save(
          bad == '',
          (d) => d.change(goals: d.goals.edit(goal.id, (g) => g.withMoves([...g.moves, Payment(id: newId(), amount: value!, date: date, out: out)]))),
          out ? 'اتسحب من الادخار' : 'اتضاف للادخار',
        ),
      ),
    ]);
  }
}

/// Sets the month's savings aside, into one of the goals.
class SaveForm extends StatefulWidget {
  const SaveForm(this.store, this.amount, {super.key});
  final Store store;
  final int amount;
  @override
  State<SaveForm> createState() => _SaveFormState();
}

class _SaveFormState extends _FormState<SaveForm> {
  @override
  Store get store => widget.store;
  late String goal = store.data.goals.firstOrNull?.id ?? '';
  @override
  void initState() {
    super.initState();
    start('amount', _shown(widget.amount));
    start('name', 'طوارئ');
  }

  @override
  Widget build(BuildContext context) {
    final value = parseAmount(text('amount'));
    final name = text('name').trim();
    final goals = store.data.goals;
    return Sheet('ادخار الشهر', [
      amount('amount', 'هتشيل كام؟', hint: 'هيتخصم من الباقي في الشهر', error: value == null ? _badAmount : ''),
      if (goals.isEmpty)
        words('name', 'بتحوّش لإيه؟', error: name == '' ? 'اكتب اسم للهدف' : '')
      else
        Labeled('هتشيله فين؟', Chips(value: goal, options: [for (final g in goals) (g.id, g.name)], onChange: (g) => setState(() => goal = g))),
      footer(
        () => save(value != null && (goals.isNotEmpty || name != ''), (d) {
          final move = Payment(id: newId(), amount: value!, date: store.today);
          return d.change(goals: goal == '' ? d.goals.put(Goal(id: newId(), name: name, moves: [move])) : d.goals.edit(goal, (g) => g.withMoves([...g.moves, move])));
        }, 'اتضاف للادخار'),
        text: 'شيلته',
      ),
    ]);
  }
}

/// How much to save each month. The installments are added to it, and the total then stays the same.
class PlanForm extends StatefulWidget {
  const PlanForm(this.store, {super.key});
  final Store store;
  @override
  State<PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends _FormState<PlanForm> {
  @override
  Store get store => widget.store;
  late final room = splitFor(store.data, store.today, saving: 0).free;
  @override
  void initState() {
    super.initState();
    final now = monthOf(store.today);
    // Half of what is left over is only a starting point to change.
    start('amount', store.data.pool > 0 ? amountToInput(savingIn(store.data, now, now)) : _shown(room > 0 ? room ~/ 2 ~/ 5000 * 5000 : 0));
  }

  @override
  Widget build(BuildContext context) {
    final blank = text('amount').trim() == ''; // zero has to be typed, so clearing the field never drops the savings
    final value = blank ? null : _readOptional(text('amount'));
    final split = splitFor(store.data, store.today, saving: value ?? 0);
    final pool = (value ?? 0) + split.installments;
    final bad = blank ? 'اكتب مبلغ الادخار، أو 0' : value == null ? _badAmount : (pool == 0 ? 'مفيش أقساط دلوقتي، اكتب مبلغ للادخار' : '');
    return Sheet('تقسيمة الشهر', [
      amount(
        'amount',
        'هتدخر كام كل شهر؟',
        error: bad,
        hint: split.income == 0
            ? null
            : room > 0
            ? 'بعد الأقساط والبيت بيفضل ${money(room)}'
            : 'الأقساط والبيت واخدين الدخل كله',
      ),
      if (split.income == 0) const Soft('سجّل مرتبك كبند متكرر عشان التقسيمة تطلع من دخلك.', size: 15) else SplitBlocks(split),
      Soft('${money(pool)} كل شهر للأقساط والادخار مع بعض. لما قسط يخلص، فلوسه تتحول للادخار.'),
      footer(
        () => save(bad == '', (d) => d.change(pool: pool), 'اتحفظت الخطة'),
        text: 'امشي على التقسيمة دي',
        onDelete: store.data.pool == 0 ? null : () => save(true, (d) => d.change(pool: 0), 'اتلغت الخطة'),
      ),
    ]);
  }
}

/// "Can I buy it?", answered from the numbers in the app.
class AskForm extends StatefulWidget {
  const AskForm(this.store, {super.key});
  final Store store;
  @override
  State<AskForm> createState() => _AskFormState();
}

class _AskFormState extends _FormState<AskForm> {
  @override
  Store get store => widget.store;
  bool monthly = true;
  @override
  void initState() {
    super.initState();
    start('amount');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final value = parseAmount(text('amount'));
    final d = store.data;
    final split = splitFor(d, store.today);
    final known = split.income > 0;
    final a = value == null || !known ? null : (monthly ? askInstallment : askCash)(d, store.today, value);
    final kept = split.saving > 0 ? '، والادخار يفضل ${money(split.saving)} في الشهر' : '';
    return Sheet('ينفع أشتري؟', [
      Segments(value: monthly, options: const [(true, 'بالقسط'), (false, 'كاش')], onChange: (v) => setState(() => monthly = v)),
      amount('amount', monthly ? 'القسط في الشهر' : 'السعر', focus: true),
      if (!known) const Soft('سجّل مرتبك أو دخلك الأول عشان نقدر نحسبها.', size: 15),
      if (a != null)
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: a.verdict == Verdict.yes ? c.discIn : (a.verdict == Verdict.no ? c.discWarn : c.panel), borderRadius: BorderRadius.circular(22)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                T(
                  switch (a.verdict) {
                    Verdict.yes => 'ينفع',
                    Verdict.wait => 'استنى ل${monthName(a.month)}',
                    Verdict.no => 'مش مناسب دلوقتي',
                  },
                  size: 26,
                  weight: 700,
                ),
                T(switch ((a.verdict, monthly)) {
                  (Verdict.yes, true) => 'يفضلك ${money(a.amount)} في الشهر$kept.',
                  (Verdict.yes, false) => 'يفضلك ${money(a.amount)} لآخر الشهر، بعد الأقساط والادخار.',
                  (Verdict.wait, true) => 'دلوقتي بيفضلك ${money(max(0, split.free))} في الشهر بس. وقتها هيكون فيه قسط خلص، ويفضلك ${money(a.amount)}$kept.',
                  (Verdict.wait, false) => 'لو شلت ${money(split.free)} اللي بيفضلوا كل شهر، تجيبه من غير ما تلمس الادخار.',
                  (Verdict.no, true) => 'ناقصك ${money(a.amount)} كل شهر، واللي هيخلص من أقساطك في سنتين مش هيغطيه.',
                  (Verdict.no, false) => 'ناقصك ${money(a.amount)}، واللي بيفضل كل شهر مش هيغطيه في سنتين.',
                }, size: 15),
              ],
            ),
          ),
        ),
      if (a != null) Soft(split.budgeted ? 'محسوبة من دخلك وميزانية البنود والأقساط والادخار.' : 'محسوبة من دخلك ومتوسط مصاريفك والأقساط والادخار. حدد ميزانية للبنود عشان تبقى أدق.', size: 13),
    ]);
  }
}

class GoldForm extends StatefulWidget {
  const GoldForm(this.store, {super.key, this.item});
  final Store store;
  final GoldItem? item;
  @override
  State<GoldForm> createState() => _GoldFormState();
}

class _GoldFormState extends _FormState<GoldForm> {
  @override
  Store get store => widget.store;
  late final item = widget.item;
  late int karat = item?.karat ?? 21;
  late String date = item?.date ?? store.today;
  @override
  void initState() {
    super.initState();
    start('name', item?.name ?? '');
    start('weight', item == null ? '' : gramsToInput(item!.mg));
    start('paid', _shown(item?.paid ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    final name = text('name').trim();
    final mg = parseGrams(text('weight'));
    final paid = _readOptional(text('paid'));
    return Sheet(item == null ? 'ادخار دهب' : 'تعديل الدهب', [
      words('name', 'إيه هو؟', example: 'سبيكة، غوايش، جنيه دهب', focus: item == null, error: name == '' ? 'اكتب اسم، زي سبيكة أو غوايش' : ''),
      amount('weight', 'الوزن بالجرام', error: mg == null ? _badWeight : ''),
      KaratField(karat, (k) => setState(() => karat = k)),
      Two(
        amount('paid', 'دفعت فيه كام؟', hint: 'سيبه فاضي لو عندك من زمان أو هدية. اللي تكتبه هيتخصم من شهر الشراء.', error: paid == null ? _badAmount : ''),
        Labeled('تاريخ الشراء', DateButton(date, (d) => setState(() => date = d))),
      ),
      footer(
        () => save(
          name != '' && mg != null && paid != null,
          (d) => d.change(gold: d.gold.put(GoldItem(id: item?.id ?? newId(), name: name, mg: mg!, karat: karat, date: date, paid: paid!, sold: item?.sold))),
          'اتحفظ الدهب',
        ),
        onDelete: item == null ? null : () => save(true, (d) => d.change(gold: d.gold.drop(item!.id)), 'اتحذف الدهب'),
      ),
    ]);
  }
}

class SellForm extends StatefulWidget {
  const SellForm(this.store, this.item, {super.key});
  final Store store;
  final GoldItem item;
  @override
  State<SellForm> createState() => _SellFormState();
}

class _SellFormState extends _FormState<SellForm> {
  @override
  Store get store => widget.store;
  late String date = store.today;
  @override
  void initState() {
    super.initState();
    start('amount');
  }

  @override
  Widget build(BuildContext context) {
    final value = parseAmount(text('amount'));
    return Sheet('بيع ${widget.item.name}', [
      Two(
        amount('amount', 'بعته بكام؟', focus: true, hint: 'هيضاف للداخل في شهر البيع', error: value == null ? _badAmount : ''),
        Labeled('التاريخ', DateButton(date, (d) => setState(() => date = d))),
      ),
      footer(
        () => save(value != null, (d) => d.change(gold: d.gold.edit(widget.item.id, (g) => g.withSale(Payment(id: newId(), amount: value!, date: date)))), 'اتسجل البيع'),
        text: 'تسجيل البيع',
      ),
    ]);
  }
}

class PriceForm extends StatefulWidget {
  const PriceForm(this.store, {super.key});
  final Store store;
  @override
  State<PriceForm> createState() => _PriceFormState();
}

class _PriceFormState extends _FormState<PriceForm> {
  @override
  Store get store => widget.store;
  @override
  void initState() {
    super.initState();
    start('amount', _shown(store.data.goldPrice));
  }

  @override
  Widget build(BuildContext context) {
    final value = parseAmount(text('amount'));
    final last = store.data.goldPriceDate;
    return Sheet('سعر الدهب', [
      amount('amount', 'سعر جرام عيار 21 بالجنيه', focus: true, hint: 'باقي العيارات بتتحسب منه. السعر مش بيتحدّث لوحده.', error: value == null ? _badAmount : ''),
      if (last != '') Soft('آخر تحديث ${dayFull(last)}'),
      footer(() => save(value != null, (d) => d.change(goldPrice: value, goldPriceDate: store.today), 'اتحدّث سعر الدهب')),
    ]);
  }
}
