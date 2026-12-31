// The plan: the same amount every month, moving from installments to savings.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'domain.dart';
import 'forms.dart';
import 'look.dart';
import 'screens.dart';

Widget planTabs(Shell s, Screen now) =>
    Segments(value: now, options: const [(Screen.plan, 'السنة'), (Screen.budget, 'الميزانية'), (Screen.recurring, 'المتكررة')], onChange: s.go);

/// A usual month's income, cut into what each part is for.
class SplitBlocks extends StatelessWidget {
  const SplitBlocks(this.split, {super.key});
  final MonthSplit split;
  @override
  Widget build(BuildContext context) {
    final s = split;
    final parts = [
      if (s.installments > 0) ('أقساطك', 'بتتحجز أول حاجة', s.installments, goldColor, night),
      ('ادخارك', 'قبل ما تصرف، مش بعده', s.saving, green, night),
      ('بيتك', s.budgeted ? 'ميزانية البنود' : 'متوسط مصاريفك', s.home, brand, Colors.white),
      s.free < 0 ? ('ناقصك', 'التقسيمة أكبر من الدخل', s.free, coral, night) : ('ليك', 'بيفضل بعد كل ده', s.free, mint, night),
    ];
    final total = parts.fold(0, (a, p) => a + p.$3.abs());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        for (final (name, detail, value, color, ink) in parts)
          Container(
            constraints: BoxConstraints(minHeight: 58 + 70 * value.abs() / max(1, total)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
            child: MergeSemantics(
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [T(name, weight: 700, color: ink), T(detail, size: 13, color: ink)],
                    ),
                  ),
                  T(ltr(number(value.abs())), size: 21, weight: 700, color: ink),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The month's savings, as long as they are not set aside.
class SaveCard extends StatelessWidget {
  const SaveCard(this.s, {super.key});
  final Shell s;
  @override
  Widget build(BuildContext context) {
    final left = planFor(s.data, s.today).toSave;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12),
      decoration: BoxDecoration(color: context.c.discIn, borderRadius: BorderRadius.circular(20)),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [T('شيل ${money(left)} للادخار', weight: 600), const T('محجوزين من مصروفك لحد ما تشيلهم', size: 13)],
            ),
          ),
          Btn('شيلته', () => openSheet(context, SaveForm(s.store, left)), label: 'شيلت ادخار الشهر'),
        ],
      ),
    );
  }
}

class PlanScreen extends StatelessWidget {
  const PlanScreen(this.s, {super.key});
  final Shell s;
  @override
  Widget build(BuildContext context) {
    final Shell(:data, :today, :store) = s;
    final now = monthOf(today);
    final split = splitFor(data, today);
    void edit() => openSheet(context, PlanForm(store));
    final months = [for (var n = 0; n < 12; n++) shiftMonth(now, n)];
    final year = months.fold(0, (a, m) => a + savingIn(data, m, now));
    final extra = year - savingIn(data, now, now) * 12;
    final open = data.installments.where((i) => i.open).toList()..sort((a, b) => a.due(a.count - 1).compareTo(b.due(b.count - 1)));
    return Scroll(
      children: [
        ...s.banners,
        Top('الخطة', end: s.buttons),
        planTabs(s, Screen.plan),
        if (data.pool == 0)
          Empty(
            'ادخر وانت بتدفع أقساط',
            'حدد مبلغ واحد كل شهر للأقساط والادخار. كل قسط يخلص، فلوسه تتحول لادخار لوحدها.',
            action: 'اعمل خطتك',
            onTap: edit,
          )
        else ...[
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Soft('بـ ${money(data.pool)} كل شهر، هتدخر في سنة', size: 15),
                FittedBox(fit: BoxFit.scaleDown, child: Amount(year, size: 48, unit: 18, weight: 700)),
                if (extra > 0) T('${money(extra)} زيادة من الأقساط اللي هتخلص', size: 15, weight: 600, color: context.c.teal),
              ],
            ),
          ),
          _Year(data, months),
          if (planFor(data, today).toSave > 0 && monthSummary(data, now).income > 0) SaveCard(s),
          if (open.isNotEmpty)
            Rows([
              for (final i in open)
                Line(
                  disc: const Disc(Pic.phone),
                  title: 'قسط ${i.name} يخلص في ${monthName(monthOf(i.due(i.count - 1)))}',
                  detail: 'بعدها ${money(i.amount)} في الشهر تروح للادخار',
                  onTap: () => s.go(Screen.installments),
                ),
            ]),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Heading('تقسيمة الشهر', end: Btn('غيّرها', edit, kind: Kind.link)),
              if (split.income > 0) SplitBlocks(split) else const Soft('سجّل مرتبك كبند متكرر عشان نقسمه.', size: 15),
            ],
          ),
        ],
        AddRow('ينفع أشتري؟', () => openSheet(context, AskForm(store)), pic: Pic.tag),
      ],
    );
  }
}

/// Twelve months, each cut into installments and savings.
class _Year extends StatelessWidget {
  const _Year(this.data, this.months);
  final AppData data;
  final List<String> months;
  @override
  Widget build(BuildContext context) {
    final now = months.first;
    final rows = [for (final m in months) (m, installmentsIn(data, m, now), savingIn(data, m, now))];
    final top = rows.fold(1, (a, r) => max(a, r.$2 + r.$3));
    const tall = 190.0;
    Widget bar(int value, Color color) => Container(
      height: value == 0 ? 0 : max(4, tall * value / top),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
    );
    Widget key(Color color, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
        T(text, size: 14),
      ],
    );
    return Semantics(
      image: true,
      label: [for (final (m, i, v) in rows) '${monthName(m)}: أقساط ${number(i)} وادخار ${number(v)}'].join('، '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 4,
            children: [
              for (final (m, i, v) in rows)
                Expanded(
                  child: Column(
                    spacing: 3,
                    children: [
                      if (i > 0) bar(i, goldColor),
                      if (v > 0) bar(v, green),
                      MediaQuery.withNoTextScaling(child: Soft('${int.parse(m.substring(5))}', size: 12)),
                    ],
                  ),
                ),
            ],
          ),
          Wrap(spacing: 20, runSpacing: 4, children: [key(goldColor, 'أقساط'), key(green, 'ادخار')]),
        ],
      ),
    );
  }
}

/// The last seven days against today's limit.
class WeekBars extends StatelessWidget {
  const WeekBars(this.data, this.today, this.limit, {super.key});
  final AppData data;
  final String today;
  final int limit;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    const names = ['اتنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'سبت', 'حد'];
    final days = [for (var n = 6; n >= 0; n--) addDays(today, -n)];
    final spent = [for (final day in days) spentOn(data, day)];
    // One big day must not flatten the others, so bars stop at twice the limit.
    final top = min(limit * 2, max(limit, spent.reduce(max)));
    const tall = 84.0;
    double high(int v) => tall * min(v, top) / top;
    return Semantics(
      image: true,
      label: 'صرف آخر 7 أيام: ${[for (final (i, day) in days.indexed) '${dayName(day)} ${number(spent[i])}'].join('، ')}',
      excludeSemantics: true,
      child: Stack(
        children: [
          Row(
            children: [
              for (final (i, day) in days.indexed)
                Expanded(
                  child: Column(
                    children: [
                      SizedBox(
                        height: tall,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: 26,
                            height: max(4, high(spent[i])),
                            decoration: BoxDecoration(color: spent[i] == 0 ? c.off : (spent[i] > limit ? coral : (day == today ? c.spent : green)), borderRadius: BorderRadius.circular(min(8, max(2, high(spent[i]) / 2)))),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      MediaQuery.withNoTextScaling(
                        child: FittedBox(fit: BoxFit.scaleDown, child: Soft(day == today ? 'النهارده' : names[dateOf(day).weekday - 1], size: 12)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          Positioned(left: 0, right: 0, top: tall - high(limit), child: Container(height: 1.5, color: c.soft)),
        ],
      ),
    );
  }
}
