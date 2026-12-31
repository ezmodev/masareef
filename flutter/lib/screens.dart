import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'domain.dart';
import 'entry.dart';
import 'forms.dart';
import 'look.dart';
import 'plan.dart';
import 'reminders.dart';
import 'store.dart';

enum Screen { home, list, plan, budget, recurring, installments, loans, savings }

/// What the screens share: the data, the way to move around, and the two buttons at the top.
class Shell {
  Shell({required this.store, required this.reminders, required this.month, required this.setMonth, required this.go, required this.buttons, required this.banners});
  final Store store;
  final Reminders reminders;
  final String month;
  final ValueChanged<String> setMonth;
  final ValueChanged<Screen> go;
  final List<Widget> buttons;
  final List<Widget> banners;
  AppData get data => store.data;
  String get today => store.today;
}

/// Newest day first, and within a day the last one added first.
List<Tx> _newestFirst(Iterable<Tx> txs) {
  final list = txs.toList();
  final order = {for (final (i, t) in list.indexed) t: i};
  return list..sort((a, b) => a.date != b.date ? b.date.compareTo(a.date) : order[b]! - order[a]!);
}

void openPayment(BuildContext context, Store store, Due due) {
  final inst = store.data.installments.where((i) => i.id == due.id).firstOrNull;
  final loan = store.data.loans.where((l) => l.id == due.id).firstOrNull;
  if (due.kind == DueKind.installment && inst != null) {
    openSheet(context, PayForm.installment(store, inst));
  } else if (loan != null) {
    openSheet(context, PayForm.loan(store, loan));
  }
}

/// The coloured top of a screen.
class TopArea extends StatelessWidget {
  const TopArea({super.key, required this.color, this.ink = Colors.white, required this.children});
  final Color color, ink;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: color,
    child: DefaultTextStyle.merge(
      style: TextStyle(color: ink),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

Widget _inset(Widget child, {double top = 0}) => Padding(padding: EdgeInsets.fromLTRB(side, top, side, 0), child: child);

class MonthPicker extends StatelessWidget {
  const MonthPicker(this.s, {super.key});
  final Shell s;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 4,
    children: [
      Round(Pic.prev, 'الشهر اللي قبله', () => s.setMonth(shiftMonth(s.month, -1))),
      SizedBox(width: 150, child: T(monthName(s.month), weight: 600, align: TextAlign.center)),
      Round(Pic.next, 'الشهر اللي بعده', () => s.setMonth(shiftMonth(s.month, 1))),
    ],
  );
}

class TxLine extends StatelessWidget {
  const TxLine(this.store, this.tx, {super.key});
  final Store store;
  final Tx tx;
  @override
  Widget build(BuildContext context) => Line(
    disc: Disc(categoryPic(tx.category), tone: tx.income ? Tone.income : Tone.plain),
    title: tx.category,
    detail: tx.note == '' ? dayName(tx.date) : '${dayName(tx.date)}، ${tx.note}',
    end: Amount(tx.amount, sign: tx.income ? '+' : '−', color: tx.income ? context.c.teal : null),
    onTap: () => openEntry(context, store, tx: tx),
  );
}

// ---------- home ----------
class HomeScreen extends StatelessWidget {
  const HomeScreen(this.s, {super.key});
  final Shell s;

  @override
  Widget build(BuildContext context) {
    final Shell(:data, :today, :month, :store) = s;
    final c = context.c;
    final sum = monthSummary(data, month);
    final now = month == monthOf(today);
    final plan = now ? planFor(data, today) : Plan(sum.left, 0, 1);
    final end = monthEnd(month);
    // The five biggest budgets, in the order the user added them, so a row keeps its place all month.
    final order = {for (final (i, b) in data.budgets.indexed) b.category: i};
    final top = ([...data.budgets]..sort((a, b) => a.amount != b.amount ? b.amount.compareTo(a.amount) : order[a.category]! - order[b.category]!)).take(5).map((b) => b.category).toSet();
    final budgets = budgetLines(data, month).where((b) => top.contains(b.category));
    final recent = _newestFirst(data.txs.where((t) => t.date.startsWith(month))).take(5);
    final blank = data.txs.isEmpty && data.installments.isEmpty && data.loans.isEmpty;

    final (label, figure, why) = switch (plan) {
      _ when !now => (sum.left < 0 ? 'الخارج زاد عن الداخل بـ' : 'فضل معاك من الشهر', sum.left.abs(), null),
      _ when plan.left < plan.reserved || plan.left < 0 => ('ناقصك', plan.reserved - plan.left, plan.reserved > 0 ? 'عشان تغطي اللي عليك لحد ${dayName(end)}' : 'الخارج زاد عن الداخل الشهر ده'),
      _ when plan.free < 0 => ('تقدر تصرف النهارده', 0, 'الباقي أقل من ادخار الشهر بـ ${money(-plan.free)}'),
      _ when plan.leftToday < 0 => ('عدّيت حد النهارده بـ', -plan.leftToday, plan.days < 2 ? null : 'كده الحد من بكرة ${money(plan.perDayFromTomorrow)} في اليوم'),
      _ when plan.spentToday > 0 => ('لسه تقدر تصرف النهارده', plan.leftToday ~/ 100 * 100, 'من ${money(plan.perDay)}، والباقي متقسم لحد ${dayName(end)}'),
      _ => ('تقدر تصرف النهارده', plan.perDay, plan.free == 0 ? null : 'عشان الـ ${ltr(number(plan.free))} الحرين يكفوك لحد ${dayName(end)}'),
    };
    final parts = [
      ('اتصرف', sum.cashOut - sum.saved, c.spent),
      ('ادخار', sum.saved + plan.toSave, mint),
      ('محجوز للي عليك', plan.reserved, goldColor),
      (now ? 'حر' : 'فضل', max(0, plan.free), green),
    ].where((p) => p.$2 > 0).toList();

    return Scroll(
      hero: s.banners.isEmpty ? null : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: s.banners),
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Transform.translate(offset: const Offset(12, 0), child: Round(Pic.prev, 'الشهر اللي قبله', () => s.setMonth(shiftMonth(month, -1)))),
                  Flexible(
                    child: Semantics(header: true, child: T(monthName(month), size: 19, weight: 600, lines: 1)),
                  ),
                  Round(Pic.next, 'الشهر اللي بعده', () => s.setMonth(shiftMonth(month, 1))),
                ],
              ),
            ),
            for (final b in s.buttons) Transform.translate(offset: const Offset(-10, 0), child: b),
          ],
        ),
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Soft(label, size: 16),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: ltr(number(figure))),
                      const TextSpan(text: ' جنيه', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
                    ],
                  ),
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 62, height: 1.15, fontWeight: FontWeight.w700, color: (now ? plan.left < plan.reserved || plan.leftToday < 0 : sum.left < 0) ? c.bad : null),
                ),
              ),
              if (why != null) Soft(why, size: 15),
            ],
          ),
        ),
        if (now && plan.perDay > 0 && plan.free >= 0) WeekBars(data, today, plan.perDay) else if (parts.isNotEmpty) SplitBar(parts),
        if (now && plan.toSave > 0 && sum.income > 0) SaveCard(s),
        if (now)
          if (budgetAtRisk(data, today) case final b?) _Risk(b, plan.days, () => s.go(Screen.budget)),
        if (!blank && now) AddRow('ينفع أشتري؟', () => openSheet(context, AskForm(store)), pic: Pic.tag),
        if (!blank)
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  children: [Soft(now ? 'معاك دلوقتي' : 'الداخل ناقص الخارج', size: 15), Amount(sum.left)],
                ),
              ),
              Btn('التفاصيل', () => openSheet(context, MonthDetails(data, month, parts)), kind: Kind.link),
            ],
          ),
        if (blank) Empty('ابدأ بمرتبك أو أول مصروف', 'سجّل اللي داخل واللي خارج، والتطبيق يقولك تقدر تصرف كام في اليوم.', action: 'سجّل أول حركة', onTap: () => openEntry(context, store)),
        if (!blank && now && data.pool == 0) AddRow('اعمل خطة ادخار مع الأقساط', () => s.go(Screen.plan), pic: Pic.plan),
        if (now) ..._coming(context),
        if (!blank)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading('الميزانية', end: budgets.isEmpty ? null : Btn('كل البنود', () => s.go(Screen.budget), kind: Kind.link)),
              if (budgets.isEmpty)
                AddRow('حدد ميزانية لكل بند', () => s.go(Screen.budget))
              else
                Rows([
                  for (final b in budgets)
                    Tap(
                      onTap: () => s.go(Screen.budget),
                      radius: 0,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Column(
                          spacing: 8,
                          children: [
                            Row(
                              spacing: 10,
                              children: [
                                PicIcon(categoryPic(b.category), size: 20),
                                Expanded(child: T(b.category, size: 15)),
                                T(ltr(number(b.spent)), size: 15, weight: 600, color: b.over ? c.bad : null),
                                Soft('من ${ltr(number(b.amount))}'),
                              ],
                            ),
                            Meter(b.spent, b.amount, color: b.over ? coral : green),
                          ],
                        ),
                      ),
                    ),
                ]),
            ],
          ),
        if (!blank)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading('آخر الحركات', end: Btn('كل الحركات', () => s.go(Screen.list), kind: Kind.link)),
              if (recent.isEmpty) Soft('مفيش حركات في ${monthName(month)}.', size: 16) else Rows([for (final t in recent) TxLine(store, t)]),
            ],
          ),
      ],
    );
  }

  /// What must be paid or will arrive soon, as a strip of cards.
  List<Widget> _coming(BuildContext context) {
    final Shell(:data, :today, :store) = s;
    // Late in the month the list reaches into the next one, so a payment due tomorrow is never hidden.
    final nextWeek = addDays(today, 7);
    final month = monthEnd(monthOf(today));
    final until = nextWeek.compareTo(month) > 0 ? nextWeek : month;
    final dues = duesUntil(data, until);
    final rules = comingExpenses(data, until);
    final opened = <String>{};
    final cards = <(String, Widget)>[
      for (final d in dues)
        // Installments are paid in order, so only the oldest one opens the payment form.
        (d.date, _DueCard(dueName(d), d.date, today, Amount(d.amount, karat: d.karat, size: 17), income: d.kind == DueKind.lent, onTap: opened.add(d.id) ? () => openPayment(context, store, d) : null)),
      for (final (r, date) in rules)
        (date, _DueCard(r.note == '' ? r.category : r.note, date, today, Amount(r.amount, size: 17), onTap: () => openSheet(context, RecurringForm(store, r)))),
    ];
    if (cards.isEmpty) return const [];
    final order = {for (final (i, x) in cards.indexed) x.$2: i};
    cards.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : order[a.$2]! - order[b.$2]!);
    final int total = owedTotal(dues) + rules.fold(0, (a, x) => a + x.$1.amount);
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Heading('جاي عليك', end: total > 0 ? Amount(total, size: 17) : null),
          LayoutBuilder(
            builder: (context, space) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    // With more than three, part of the next card shows that the strip scrolls.
                    for (final (_, card) in cards) SizedBox(width: cards.length > 3 ? 124 : max(108, (space.maxWidth - 10 * (cards.length - 1)) / cards.length), child: card),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ];
  }
}

/// A budget that will run out before the month does, said while there is still time.
class _Risk extends StatelessWidget {
  const _Risk(this.line, this.days, this.onTap);
  final BudgetLine line;
  final int days;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final left = line.amount - line.spent;
    return Tap(
      onTap: onTap,
      radius: 20,
      color: context.c.discWarn,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 3,
          children: [
            T('${line.category}: خلّصت ${ltr('${line.spent * 100 ~/ line.amount}%')} من الميزانية', weight: 600),
            T(left == 0 ? 'ولسه ${daysText(days)} على آخر الشهر.' : 'باقي ${money(left)} لـ ${daysText(days)}، يعني ${money(left ~/ days ~/ 100 * 100)} في اليوم.', size: 14),
          ],
        ),
      ),
    );
  }
}

class _DueCard extends StatelessWidget {
  const _DueCard(this.name, this.date, this.today, this.amount, {this.income = false, this.onTap});
  final String name, date, today;
  final Widget amount;
  final bool income;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final days = daysBetween(today, date);
    return Tap(
      onTap: onTap,
      radius: 18,
      color: income ? c.discIn : c.panel,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 3,
          children: [
            T(name, size: 13, lines: 2),
            FittedBox(fit: BoxFit.scaleDown, child: amount),
            T(days.abs() <= 3 || days < 0 ? whenText(days) : dayName(date), size: 13, color: days <= 2 && !income ? c.bad : c.soft),
          ],
        ),
      ),
    );
  }
}

/// Where the month's money is: one bar, and what each piece means.
class SplitBar extends StatelessWidget {
  const SplitBar(this.parts, {super.key});
  final List<(String, int, Color)> parts;
  @override
  Widget build(BuildContext context) {
    final total = parts.fold(0, (a, p) => a + p.$2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        ExcludeSemantics(
          child: Row(
            spacing: 4,
            children: [
              for (final (_, value, color) in parts)
                Expanded(
                  // A small part still gets a visible piece.
                  flex: max(30, value * 1000 ~/ total),
                  child: Container(
                    height: 34,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
                  ),
                ),
            ],
          ),
        ),
        Wrap(
          spacing: 20,
          runSpacing: 6,
          children: [
            for (final (name, value, color) in parts)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 7,
                children: [
                  Container(width: 11, height: 11, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
                  T(name, size: 14),
                  T(ltr(number(value)), size: 14, weight: 600),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// Where the month's "in" and "out" totals come from.
class MonthDetails extends StatelessWidget {
  const MonthDetails(this.data, this.month, this.parts, {super.key});
  final List<(String, int, Color)> parts;
  final AppData data;
  final String month;
  @override
  Widget build(BuildContext context) {
    final s = monthSummary(data, month);
    Widget lines(String title, int total, List<(String, int)> rows) => Column(
      children: [
        Heading(title, end: Amount(total, size: 17)),
        for (final (name, value) in rows)
          if (value > 0) Pair(name, Amount(value, size: 15)),
      ],
    );
    return Sheet(monthName(month), gap: 10, [
      if (parts.isNotEmpty) SplitBar(parts),
      lines('الداخل', s.cashIn, [('دخل', s.income), ('سلف استلفتها', s.borrowed), ('سلف رجعت ليك', s.repaidToMe), ('من الادخار وبيع الدهب', s.unsaved)]),
      lines('الخارج', s.cashOut, [('مصاريف', s.expenses), ('أقساط', s.installments), ('سلف سدّدتها', s.repaid), ('سلف سلّفتها', s.lent), ('ادخار وشراء دهب', s.saved)]),
      const Soft('سلف الدهب بالجرام مش داخلة في الحساب ده.'),
    ]);
  }
}

// ---------- all transactions ----------
class ListScreen extends StatefulWidget {
  const ListScreen(this.s, {super.key});
  final Shell s;
  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  bool? income; // null shows both
  final search = TextEditingController();
  int shown = 100;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Shell(:data, :month, :store) = widget.s;
    final q = search.text.trim();
    // A search looks through every month; without one the list shows the chosen month.
    final list = _newestFirst(data.txs.where((t) => (q == '' ? t.date.startsWith(month) : t.category.contains(q) || t.note.contains(q)) && (income == null || t.income == income)));
    final total = list.fold(0, (a, t) => a + (t.income ? t.amount : -t.amount));
    final cats = q != '' || income == true ? <(String, int)>[] : byCategory(data, month);
    return Scroll(
      children: [
        Top('كل الحركات', onBack: () => widget.s.go(Screen.home)),
        MonthPicker(widget.s),
        Segments(value: income, options: const [(null, 'الكل'), (true, 'الدخل'), (false, 'المصاريف')], onChange: (v) => setState(() => income = v)),
        TextField(
          controller: search,
          onChanged: (_) => setState(() => shown = 100),
          decoration: const InputDecoration(hintText: 'دوّر في كل الشهور'),
        ),
        if (list.isEmpty)
          q == ''
              ? Empty('مفيش حركات هنا', 'سجّل دخل أو مصروف في الشهر ده.', action: 'حركة جديدة', onTap: () => openEntry(context, store))
              : const Empty('مفيش نتايج', 'جرّب كلمة تانية من اسم البند أو الملاحظة.')
        else ...[
          Heading(q != '' ? 'صافي النتائج' : (income == null ? 'الدخل ناقص المصاريف' : 'الإجمالي'), end: Amount(income == false ? -total : total, size: 18)),
          Rows([for (final t in list.take(shown)) TxLine(store, t)]),
          if (list.length > shown) Btn('اعرض أكتر', () => setState(() => shown += 100), kind: Kind.secondary),
          if (cats.length > 1)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Heading('الفلوس راحت فين'),
                for (final (name, value) in cats) ...[Pair(name, Amount(value, size: 15)), Meter(value, cats.first.$2)],
              ],
            ),
        ],
      ],
    );
  }
}

class Figure extends StatelessWidget {
  const Figure(this.label, this.value, this.lines, {super.key});
  final String label;
  final int value;
  final List<String> lines;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 8,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Soft(label, size: 15),
            FittedBox(fit: BoxFit.scaleDown, child: Amount(value, size: 42, unit: 16, weight: 700)),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [for (final l in lines) Soft(l, size: 13)],
        ),
      ),
    ],
  );
}

// ---------- budget ----------
Widget _debtTabs(Shell s, Screen now, {Color? color}) => Segments(value: now, options: const [(Screen.installments, 'الأقساط'), (Screen.loans, 'السلف')], onChange: s.go, color: color);

class BudgetScreen extends StatelessWidget {
  const BudgetScreen(this.s, {super.key});
  final Shell s;
  @override
  Widget build(BuildContext context) {
    final Shell(:data, :today, :store) = s;
    final c = context.c;
    final month = monthOf(today);
    final lines = budgetLines(data, month);
    final total = lines.fold(0, (a, b) => a + b.amount);
    final spent = lines.fold(0, (a, b) => a + b.spent);
    final others = monthSummary(data, month).expenses - spent;
    return Scroll(
      children: [
        ...s.banners,
        Top('الخطة', end: s.buttons),
        planTabs(s, Screen.budget),
        if (lines.isEmpty)
          Empty(
            'حدد هتصرف كام في كل بند',
            'اختار البند وأقصى مبلغ ليه في الشهر، والتطبيق يوريك وصلت لفين وينبهك لو عدّيت.',
            action: 'أول ميزانية',
            onTap: () => openSheet(context, BudgetForm(store)),
          )
        else ...[
          Figure(spent > total ? 'عدّيت الميزانية بـ' : 'لسه تقدر تصرف', (total - spent).abs(), ['من ${ltr(number(total))}', 'لحد ${dayName(monthEnd(month))}']),
          Column(
            children: [
              for (final (i, b) in lines.indexed)
                DecoratedBox(
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
                  child: Tap(
                    radius: 0,
                    onTap: () => openSheet(context, BudgetForm(store, old: data.budgets[i])),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 16),
                      child: Column(
                        spacing: 7,
                        children: [
                          Row(
                            spacing: 9,
                            children: [
                              PicIcon(categoryPic(b.category)),
                              Expanded(
                                child: Wrap(
                                  spacing: 9,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    T(b.category, weight: 600),
                                    T(
                                      b.over ? 'زيادة ${number(b.spent - b.amount)}' : (b.spent == b.amount ? 'اتصرف كله' : 'باقي ${number(b.amount - b.spent)}'),
                                      size: 13,
                                      color: b.over ? c.bad : c.soft,
                                    ),
                                  ],
                                ),
                              ),
                              T(ltr(number(b.spent)), weight: 600),
                              Soft('من ${ltr(number(b.amount))}'),
                            ],
                          ),
                          Meter(b.spent, b.amount, color: b.over ? coral : green),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (others > 0) Soft('صرفت كمان ${money(others)} في بنود ملهاش ميزانية.'),
          AddRow('ميزانية لبند جديد', () => openSheet(context, BudgetForm(store))),
        ],
      ],
    );
  }
}

class RecurringScreen extends StatelessWidget {
  const RecurringScreen(this.s, {super.key});
  final Shell s;
  @override
  Widget build(BuildContext context) {
    final Shell(:data, :today, :store) = s;
    final open = data.installments.where((i) => i.open).toList();
    final rules = [...data.recurring]..sort((a, b) => a.start.substring(8) != b.start.substring(8) ? a.start.substring(8).compareTo(b.start.substring(8)) : a.id.compareTo(b.id));
    return Scroll(
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          ...s.banners,
          _inset(Top('الخطة', end: s.buttons), top: 14),
          _inset(planTabs(s, Screen.recurring)),
          _Calendar(data, today),
        ],
      ),
      children: [
        if (rules.isEmpty && open.isEmpty)
          const Soft('المرتب والإيجار والاشتراكات: سجّلهم مرة واحدة واختار "كل شهر"، وهيتسجلوا لوحدهم.', size: 16)
        else
          Rows([
            for (final r in rules)
              Line(
                disc: Disc(categoryPic(r.category), tone: r.income ? Tone.income : Tone.plain),
                title: r.note == '' ? r.category : r.note,
                detail: 'يوم ${int.parse(r.start.substring(8))} من كل شهر، الجاية ${dayName(r.next)}',
                end: Amount(r.amount, color: r.income ? context.c.teal : null),
                onTap: () => openSheet(context, RecurringForm(store, r)),
              ),
            for (final i in open)
              Line(
                disc: const Disc(Pic.phone),
                title: 'قسط ${i.name}',
                detail: 'يوم ${int.parse(i.firstDue.substring(8))} من كل شهر',
                end: Amount(i.amount),
                onTap: () => s.go(Screen.installments),
              ),
          ]),
        AddRow('بند متكرر جديد', () => openEntry(context, store)),
      ],
    );
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar(this.data, this.today);
  final AppData data;
  final String today;
  @override
  Widget build(BuildContext context) {
    final month = monthOf(today);
    final ins = <String>{}, outs = <String>{};
    final (y, m) = (int.parse(month.substring(0, 4)), int.parse(month.substring(5)));
    int since(String start) => (y - int.parse(start.substring(0, 4))) * 12 + m - int.parse(start.substring(5, 7));
    for (final r in data.recurring) {
      if (since(r.start) >= 0) (r.income ? ins : outs).add(addMonths(r.start, since(r.start)));
    }
    for (final i in data.installments) {
      if (since(i.firstDue) >= 0 && since(i.firstDue) < i.count) outs.add(i.due(since(i.firstDue)));
    }
    final blanks = (DateTime(y, m).weekday + 1) % 7; // the week starts on Saturday
    final days = int.parse(monthEnd(month).substring(8));

    Widget day(int n) {
      final date = '$month-${'$n'.padLeft(2, '0')}';
      final (i, o) = (ins.contains(date), outs.contains(date));
      final marked = i || o;
      return Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: date == today ? Border.all(color: Colors.white, width: 2) : null,
          color: i ? mint : (o ? goldColor : null),
          gradient: i && o ? const LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft, colors: [mint, mint, goldColor, goldColor], stops: [0, .5, .5, 1]) : null,
        ),
        child: T('$n', size: 15, weight: marked ? 700 : 400, color: marked ? night : Colors.white),
      );
    }

    Widget key(Color color, String text) => Row(
      spacing: 4,
      children: [
        Container(width: 11, height: 11, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
        T(text, size: 14, color: Colors.white),
      ],
    );

    return Container(
      color: brand,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        spacing: 12,
        children: [
          Row(
            spacing: 10,
            children: [
              Expanded(child: T(monthName(month), size: 18, weight: 700, color: Colors.white)),
              key(mint, 'داخل'),
              key(goldColor, 'خارج'),
            ],
          ),
          ExcludeSemantics(
            child: Column(
              spacing: 5,
              children: [
                Row(
                  children: [
                    for (final d in const ['سبت', 'حد', 'اتنين', 'تلات', 'أربع', 'خميس', 'جمعة'])
                      Expanded(child: T(d, size: 13, color: const Color(0xffc9dbd3), align: TextAlign.center)),
                  ],
                ),
                for (var week = 0; week * 7 < blanks + days; week++)
                  Row(
                    children: [
                      for (var i = week * 7 - blanks + 1; i <= week * 7 - blanks + 7; i++) Expanded(child: Center(child: i < 1 || i > days ? const SizedBox(height: 38) : day(i))),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- installments and loans ----------
class _Card extends StatelessWidget {
  const _Card(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(color: context.c.panel, borderRadius: BorderRadius.circular(24)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: children),
  );
}

class _Fold extends StatefulWidget {
  const _Fold(this.title, this.children);
  final String title;
  final List<Widget> children;
  @override
  State<_Fold> createState() => _FoldState();
}

class _FoldState extends State<_Fold> {
  bool open = false;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Divider(height: 1, color: context.c.line),
      Tap(
        onTap: () => setState(() => open = !open),
        radius: 0,
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              Expanded(child: Soft(widget.title)),
              RotatedBox(quarterTurns: open ? 3 : 1, child: PicIcon(Pic.prev, size: 18, color: context.c.soft)),
            ],
          ),
        ),
      ),
      if (open) ...widget.children,
    ],
  );
}

Widget _history(List<Payment> payments, int karat, VoidCallback onUndo) => _Fold('الدفعات المسجلة (${payments.length})', [
  for (final p in payments) Pair(dayFull(p.date), T(amountText(p.amount, karat), size: 15)),
  Align(
    alignment: AlignmentDirectional.centerStart,
    child: Btn('إلغاء آخر دفعة', onUndo, kind: Kind.link),
  ),
]);

List<Payment> _withoutLast(List<Payment> p) => p.isEmpty ? p : p.sublist(0, p.length - 1);

class InstallmentsScreen extends StatelessWidget {
  const InstallmentsScreen(this.s, {super.key});
  final Shell s;
  @override
  Widget build(BuildContext context) {
    final Shell(:data, :today, :store, :reminders) = s;
    final open = data.installments.where((i) => i.open).toList()..sort((a, b) => a.due(a.paid) != b.due(b.paid) ? a.due(a.paid).compareTo(b.due(b.paid)) : a.id.compareTo(b.id));
    final done = data.installments.where((i) => !i.open).toList();
    final last = open.map((i) => i.due(i.count - 1)).fold('', (a, b) => b.compareTo(a) > 0 ? b : a);

    Widget card(Installment i) {
      final next = i.open ? i.due(i.paid) : today;
      final days = daysBetween(today, next);
      return _Card([
        Tap(
          radius: 12,
          label: 'تعديل قسط ${i.name}، ${money(i.amount)}',
          onTap: () => openSheet(context, InstallmentForm(store, reminders, item: i)),
          child: Row(
            spacing: 12,
            children: [
              Disc(Pic.phone, color: context.c.bg),
              Expanded(child: T(i.name, size: 17, weight: 600)),
              Amount(i.amount, size: 22, weight: 700),
            ],
          ),
        ),
        Meter(i.paid, i.count, count: i.count, tall: 14),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [Soft('اتدفع ${i.paid} من ${i.count}'), Soft(i.open ? 'باقي ${money(i.left)}' : 'خلص كله')],
        ),
        if (i.open)
          Row(
            spacing: 12,
            children: [
              Expanded(child: T('${dayName(next)}، ${whenText(days)}', size: 15, color: days <= 2 ? context.c.bad : null)),
              Btn('دفعت', () => openSheet(context, PayForm.installment(store, i)), label: 'دفعت قسط ${i.name}'),
            ],
          ),
        if (i.payments.isNotEmpty)
          _history(i.payments, 0, () => store.update((d) => d.change(installments: d.installments.edit(i.id, (x) => x.withPayments(_withoutLast(x.payments)))), 'اتلغت آخر دفعة')),
      ]);
    }

    return Scroll(
      children: [
        ...s.banners,
        Top('عليك وليك', end: s.buttons),
        _debtTabs(s, Screen.installments),
        if (data.installments.isEmpty)
          Empty(
            'تابع أقساطك من غير حساب',
            'ضيف القسط مرة واحدة، والتطبيق يحسب المواعيد والباقي وينبهك قبل كل معاد.',
            action: 'أول قسط',
            onTap: () => openSheet(context, InstallmentForm(store, reminders)),
          )
        else ...[
          if (last != '')
            Figure('باقي عليك أقساط', open.fold(0, (a, i) => a + i.left), [
              '${ltr(number(open.fold(0, (a, i) => a + i.amount)))} كل شهر',
              'آخر قسط ${monthName(monthOf(last))}',
            ]),
          for (final i in open) KeyedSubtree(key: ValueKey(i.id), child: card(i)),
          AddRow('قسط جديد', () => openSheet(context, InstallmentForm(store, reminders))),
          if (done.isNotEmpty) const Heading('أقساط خلصت'),
          for (final i in done) KeyedSubtree(key: ValueKey(i.id), child: card(i)),
        ],
      ],
    );
  }
}

class LoansScreen extends StatefulWidget {
  const LoansScreen(this.s, {super.key});
  final Shell s;
  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  bool mine = true;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final Shell(:data, :today, :store, :reminders) = s;
    final c = context.c;
    (PanLoad, String) total(bool mine) {
      var cash = 0, mg = 0, weight = 0;
      for (final l in data.loans.where((l) => l.mine == mine)) {
        l.gold ? mg += l.left : cash += l.left;
        weight += l.gold ? goldValue(data, l.left, l.karat) : l.left;
      }
      return ((weight: weight, cash: cash > 0, gold: mg > 0), [if (cash > 0 || mg == 0) money(cash), if (mg > 0) grams(mg)].join(' و'));
    }

    final (owe, oweText) = total(true);
    final (owed, owedText) = total(false);
    // Open loans first, then by due date with open-ended ones last.
    String rank(Loan l) => '${l.left > 0 ? 0 : 1}${l.due == '' ? '9' : l.due}${l.id}';
    final list = data.loans.where((l) => l.mine == mine).toList()..sort((a, b) => rank(a).compareTo(rank(b)));

    Widget half(bool v, String label, String text) => Expanded(
      child: Tap(
        onTap: () => setState(() => mine = v),
        selected: v == mine,
        radius: 16,
        color: v == mine ? goldColor : const Color(0xff27493e),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: v == mine ? night : Colors.white),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [T(label, size: 14), T(text, size: 15, weight: 600)],
            ),
          ),
        ),
      ),
    );

    Widget card(Loan l) {
      final back = l.amount - l.left;
      final days = l.due == '' ? 0 : daysBetween(today, l.due);
      final open = l.left > 0;
      return _Card([
        Tap(
          radius: 12,
          label: 'تعديل سلفة ${l.person}، ${amountText(open ? l.left : l.amount, l.karat)}',
          onTap: () => openSheet(context, LoanForm(store, reminders, loan: l)),
          child: Row(
            spacing: 12,
            children: [
              Disc(l.gold ? Pic.save : Pic.cash, tone: l.gold ? Tone.gold : Tone.plain, color: c.bg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    T(l.person, size: 17, weight: 600),
                    Soft([l.gold ? 'دهب عيار ${l.karat}' : 'فلوس', if (l.note != '') l.note].join('، '), size: 13),
                  ],
                ),
              ),
              Amount(open ? l.left : l.amount, karat: l.karat, size: 22, weight: 700),
            ],
          ),
        ),
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Soft(
                    !open ? 'اتسددت كلها' : (back > 0 ? '${mine ? 'سدّدت' : 'رجع'} ${amountText(back, l.karat)} من ${amountText(l.amount, l.karat)}' : 'من ${dayFull(l.date)}'),
                  ),
                  if (open && l.gold && data.goldPrice > 0) Soft('تساوي ${money(goldValue(data, l.left, l.karat))} بسعرك المسجل'),
                  if (open && l.due != '') T('${dayName(l.due)}، ${whenText(days)}', size: 14, color: days <= 2 ? c.bad : c.soft),
                ],
              ),
            ),
            if (open) Btn(mine ? 'سدّدت' : 'استلمت', () => openSheet(context, PayForm.loan(store, l)), label: '${mine ? 'سدّدت لـ' : 'استلمت من'} ${l.person}'),
          ],
        ),
        if (l.payments.isNotEmpty)
          _history(l.payments, l.karat, () => store.update((d) => d.change(loans: d.loans.edit(l.id, (x) => x.withPayments(_withoutLast(x.payments)))), 'اتلغت آخر دفعة')),
      ]);
    }

    return Scroll(
      color: brand,
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...s.banners,
          TopArea(
            color: brand,
            children: [
              _inset(Top('عليك وليك', end: s.buttons), top: 14),
              _inset(_debtTabs(s, Screen.loans, color: c.bg), top: 12),
              const SizedBox(height: 10),
              Scale(owe: owe, owed: owed),
              Padding(
                padding: const EdgeInsets.fromLTRB(side, 10, side, 18),
                child: IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [half(true, 'عليك', oweText), half(false, 'ليك', owedText)]),
                ),
              ),
            ],
          ),
        ],
      ),
      children: [
        if (list.isEmpty) Soft(mine ? 'مفيش سلف عليك.' : 'مفيش حاجة ليك عند حد.', size: 16, align: TextAlign.center),
        for (final l in list) KeyedSubtree(key: ValueKey(l.id), child: card(l)),
        AddRow('سلفة جديدة', () => openSheet(context, LoanForm(store, reminders, mine: mine))),
      ],
    );
  }
}

// ---------- savings ----------
class SavingsScreen extends StatelessWidget {
  const SavingsScreen(this.s, {super.key});
  final Shell s;
  @override
  Widget build(BuildContext context) {
    final Shell(:data, :store) = s;
    final c = context.c;
    final owned = data.gold.where((g) => g.sold == null).toList();
    final sold = data.gold.where((g) => g.sold != null).toList();
    final mg = owned.fold(0, (a, g) => a + g.mg);
    final gold = owned.fold(0, (a, g) => a + goldValue(data, g.mg, g.karat));
    final cash = data.goals.fold(0, (a, g) => a + g.saved);
    final priced = data.goldPrice > 0;
    void price() => openSheet(context, PriceForm(store));

    Widget half(Color color, Color ink, String label, Widget value, [VoidCallback? onTap]) => Expanded(
      child: Tap(
        onTap: onTap,
        color: color,
        radius: 20,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: ink),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                T(label, size: 14),
                FittedBox(fit: BoxFit.scaleDown, child: value),
              ],
            ),
          ),
        ),
      ),
    );

    Widget goal(Goal g) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: c.panel, borderRadius: BorderRadius.circular(20)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Tap(
            radius: 10,
            label: 'تعديل ${g.name}، فيه ${money(g.saved)}',
            onTap: () => openSheet(context, GoalForm(store, goal: g)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                T(g.name, weight: 600),
                Wrap(
                  spacing: 5,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    T(ltr(number(g.saved)), size: 17, weight: 600),
                    if (g.target > 0) Soft('من ${ltr(number(g.target))}', size: 13),
                  ],
                ),
                if (g.target > 0) Meter(g.saved, g.target, tall: 8),
              ],
            ),
          ),
          Tap(
            onTap: () => openSheet(context, MoveForm(store, g)),
            color: c.bg,
            label: 'إيداع أو سحب من ${g.name}',
            child: SizedBox(
              height: 44,
              child: Center(child: T('إيداع أو سحب', size: 14, weight: 600, color: c.blue)),
            ),
          ),
        ],
      ),
    );

    return Scroll(
      color: mint,
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...s.banners,
          TopArea(
            color: mint,
            ink: night,
            children: [
              _inset(Top('الادخار', end: s.buttons), top: 14),
              _inset(T(priced || mg == 0 ? 'معاك فلوس ودهب بـ' : 'معاك فلوس بـ', size: 15), top: 10),
              _inset(
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FittedBox(fit: BoxFit.scaleDown, child: Amount(cash + gold, size: 48, unit: 18, weight: 700)),
                ),
              ),
              const GoldPile(),
            ],
          ),
          Transform.translate(
            offset: const Offset(0, -22),
            child: _inset(
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    half(goldColor, night, 'دهب، ${grams(mg)}', priced ? Amount(gold, size: 21, weight: 700) : const T('حدد سعر الجرام', size: 18, weight: 700), price),
                    half(c.action, Colors.white, 'فلوس', Amount(cash, size: 21, weight: 700)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      children: [
        Transform.translate(
          offset: const Offset(0, -22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Heading('الدهب', end: Btn(priced ? 'جرام 21 بـ ${money(data.goldPrice)}' : 'سعر الجرام', price, kind: Kind.link)),
              Rows([
                for (final g in owned)
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Line(
                          disc: const Disc(Pic.save, tone: Tone.gold),
                          title: g.name,
                          detail: '${grams(g.mg)}، عيار ${g.karat}',
                          end: priced ? Amount(goldValue(data, g.mg, g.karat)) : null,
                          onTap: () => openSheet(context, GoldForm(store, item: g)),
                        ),
                      ),
                      Btn('بعته', () => openSheet(context, SellForm(store, g)), kind: Kind.link, label: 'بيع ${g.name}'),
                    ],
                  ),
              ]),
              AddRow('ضيف دهب', () => openSheet(context, GoldForm(store))),
              const SizedBox(height: 14),
              const Heading('أهداف الفلوس'),
              for (var i = 0; i < data.goals.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 10,
                      children: [
                        Expanded(child: goal(data.goals[i])),
                        Expanded(child: i + 1 < data.goals.length ? goal(data.goals[i + 1]) : const SizedBox()),
                      ],
                    ),
                  ),
                ),
              AddRow('هدف جديد', () => openSheet(context, GoalForm(store))),
              if (sold.isNotEmpty) const SizedBox(height: 14),
              if (sold.isNotEmpty)
                _Fold('دهب اتباع (${sold.length})', [
                  for (final g in sold)
                    Pair(
                      '${g.name}، ${grams(g.mg)}، ${dayFull(g.sold!.date)}: ${money(g.sold!.amount)}',
                      Btn('إلغاء البيع', () => store.update((d) => d.change(gold: d.gold.edit(g.id, (x) => x.withSale(null))), 'اتلغى البيع'), kind: Kind.link),
                    ),
                ]),
            ],
          ),
        ),
      ],
    );
  }
}
