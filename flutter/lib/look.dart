// Colours, wording and the small pieces every screen is made of.
import 'package:material_ui/material_ui.dart';
import 'package:path_drawing/path_drawing.dart';

import 'domain.dart';

// ---------- colours ----------
const brand = Color(0xff14342b);
const green = Color(0xff12a36d);
const mint = Color(0xff8fcdb4);
const goldColor = Color(0xfff5b547);
const coral = Color(0xfff0603a);
const night = Color(0xff12241e);

class Palette {
  const Palette(this.bg, this.panel, this.line, this.off, this.ink, this.soft, this.blue, this.action, this.teal, this.bad, this.discIn, this.discWarn, this.spent);
  static const light = Palette(
    Color(0xffffffff), Color(0xfff1f5f3), Color(0xffe3eae6), Color(0xffd3ded8), Color(0xff12241e), Color(0xff55665f), //
    Color(0xff0c7f54), Color(0xff0c7f54), Color(0xff0c7f54), Color(0xffb3341a), Color(0xffd8f1e5), Color(0xffffe1d9), Color(0xff14342b),
  );
  static const dark = Palette(
    Color(0xff0c1512), Color(0xff17231e), Color(0xff263730), Color(0xff34493f), Color(0xffecf5f0), Color(0xffa3b5ad), //
    Color(0xff5bd3a0), Color(0xff0f7f55), Color(0xff5bd3a0), Color(0xffff9a80), Color(0xff14402f), Color(0xff57291f), Color(0xffc3d3cb),
  );
  final Color bg, panel, line, off, ink, soft, blue, action, teal, bad, discIn, discWarn, spent;
}

extension Look on BuildContext {
  Palette get c => Theme.of(this).brightness == Brightness.dark ? Palette.dark : Palette.light;
}

ThemeData themeFor(Brightness brightness) {
  final c = brightness == Brightness.dark ? Palette.dark : Palette.light;
  OutlineInputBorder edge(Color color, [double width = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color, width: width));
  final base = ThemeData(
    brightness: brightness,
    fontFamily: 'Alexandria',
    colorScheme: ColorScheme.fromSeed(seedColor: brand, brightness: brightness).copyWith(primary: c.action, onPrimary: Colors.white, surface: c.bg, onSurface: c.ink, error: c.bad),
    scaffoldBackgroundColor: c.bg,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.ink, displayColor: c.ink),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      confirmButtonStyle: TextButton.styleFrom(foregroundColor: c.blue),
      cancelButtonStyle: TextButton.styleFrom(foregroundColor: c.blue),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: c.panel,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      hintStyle: TextStyle(color: c.soft),
      border: edge(c.line),
      enabledBorder: edge(c.line),
      focusedBorder: edge(c.blue, 2),
    ),
  );
}

// ---------- wording ----------
const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const currency = 'ج.م';

String _grouped(int n) => '$n'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
String number(int piastres) {
  final rest = piastres.abs() % 100;
  return '${piastres < 0 ? '-' : ''}${_grouped(piastres.abs() ~/ 100)}${rest == 0 ? '' : '.${'$rest'.padLeft(2, '0')}'}';
}

String gramsNumber(int mg) => _grouped(mg ~/ 1000) + (mg % 1000 == 0 ? '' : '.${'${mg % 1000}'.padLeft(3, '0')}'.replaceFirst(RegExp(r'0+$'), ''));

/// Keeps a number together and left to right inside Arabic text.
String ltr(String s) => '\u2066$s\u2069';
String money(int piastres) => '${ltr(number(piastres))} $currency';
String grams(int mg) => '${ltr(gramsNumber(mg))} جم';
String amountText(int amount, int karat) => karat == 0 ? money(amount) : grams(amount);

String monthName(String month) => '${_months[int.parse(month.substring(5, 7)) - 1]} ${month.substring(0, 4)}';
String monthShort(String month) => _months[int.parse(month.substring(5, 7)) - 1];
String dayName(String day) => '${int.parse(day.substring(8))} ${_months[int.parse(day.substring(5, 7)) - 1]}';
String dayFull(String day) => '${dayName(day)} ${day.substring(0, 4)}';

/// Arabic counts change form: يوم، يومين، 3 أيام، 11 يوم.
String daysText(int n) => n == 1 ? 'يوم' : (n == 2 ? 'يومين' : '$n ${n >= 3 && n <= 10 ? 'أيام' : 'يوم'}');
String whenText(int days) => days == 0 ? 'النهارده' : (days == 1 ? 'بكرة' : (days > 0 ? 'بعد ${daysText(days)}' : 'متأخر ${daysText(-days)}'));

String dueName(Due due) => switch (due.kind) {
  DueKind.installment => 'قسط ${due.title}',
  DueKind.borrowed => 'سلفة ${due.title}',
  DueKind.lent => 'ليك عند ${due.title}',
};

(String title, String detail) alertText(AppAlert a) => switch (a.level) {
  AlertLevel.over => ('الخارج عدّى الداخل', 'بـ ${money(a.amount)} الشهر ده'),
  AlertLevel.budget => ('${a.title}: عدّيت الميزانية', 'بـ ${money(a.amount)} الشهر ده'),
  _ => ('${dueName(a.due!)} ${whenText(a.days)}', '${amountText(a.amount, a.due!.karat)}، ${dayName(a.due!.date)}'),
};

// ---------- icons ----------
enum Pic {
  home('M4 11l8-7 8 7v9h-5v-6H9v6H4z'),
  budget('M4 6h16M4 12h16M4 18h16M9 4v4M15 10v4M7 16v4'),
  debts('M12 4v16M8 20h8M5 7h14M5 7l-3 7a3.2 3.2 0 006 0zM19 7l-3 7a3.2 3.2 0 006 0z'),
  plan('M5 20V13M12 20V9M19 20V4'),
  save('M5 16l2-6h10l2 6zM2 21l1.5-5h7L12 21zM12 21l1.5-5h7L22 21z'),
  plus('M12 5v14M5 12h14'),
  bell('M6 17V11a6 6 0 1112 0v6l2 2H4zM10 21h4'),
  back('M9 5l7 7-7 7'),
  house('M4 11l8-7 8 7v9H4zM10 20v-6h4v6'),
  food('M7 3v8M4 3v5a3 3 0 006 0V3M7 11v10M17 3c-3 2-3 8 0 10v8V3'),
  bus('M5 5h14v12H5zM5 11h14M8 17v3M16 17v3'),
  bill('M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6'),
  fun('M4 8h13v6a5 5 0 01-5 5H9a5 5 0 01-5-5zM17 10h2a2 2 0 010 4h-2M8 5V3M12 5V3'),
  health('M12 20C5 15 3 12 3 8.5A4.5 4.5 0 0112 7a4.5 4.5 0 019 1.5C21 12 19 15 12 20z'),
  phone('M7 3h10v18H7zM11 18h2'),
  cash('M3 7h18v10H3zM12 14.5a2.5 2.5 0 100-5 2.5 2.5 0 000 5z'),
  person('M12 11a4 4 0 100-8 4 4 0 000 8zM4 21c0-5 4-7 8-7s8 2 8 7'),
  repeat('M4 12V9a3 3 0 013-3h12M16 3l3 3-3 3M20 12v3a3 3 0 01-3 3H5M8 21l-3-3 3-3'),
  del('M3 12l6-6h12v12H9zM12 10l5 4M17 10l-5 4'),
  wage('M4 8h16v11H4zM9 8V5h6v3M4 13h16'),
  net('M4 10c5-4.5 11-4.5 16 0M7 14c3-2.5 7-2.5 10 0M12 18h.01'),
  gear('M4 7h9M17 7h3M4 17h3M11 17h9M15 4.5v5M9 14.5v5'),
  next('M14 6l-6 6 6 6'),
  prev('M10 6l6 6-6 6'),
  close('M6 6l12 12M18 6L6 18'),
  tag('M4 12V4h8l8 8-8 8zM8 8h.01'),
  school('M2 9l10-5 10 5-10 5zM6 11v5c3 3 9 3 12 0v-5'),
  shirt('M8 4L3 8l2 4 2-1v9h10v-9l2 1 2-4-5-4c-1 3-7 3-8 0z'),
  gift('M4 9h16v4H4zM6 13v8h12v-8M12 9v12M12 9C8 9 7 4 10 4c2 0 2 5 2 5s0-5 2-5c3 0 2 5-2 5'),
  list('M4 6h16M4 12h16M4 18h10'),
  cloud('M7 18a4.5 4.5 0 01-.5-9A6 6 0 0118 10.5a3.8 3.8 0 010 7.5z');

  const Pic(this.d);
  final String d;
  static final _paths = <Pic, Path>{};
  Path get path => _paths[this] ??= parseSvgPathData(d);
}

const _categoryPics = {
  'أكل وبقالة': Pic.food, 'مواصلات': Pic.bus, 'سكن وإيجار': Pic.house, 'فواتير': Pic.bill, 'موبايل ونت': Pic.net, 'صحة': Pic.health, 'تعليم': Pic.school, //
  'لبس': Pic.shirt, 'خروجات': Pic.fun, 'هدايا ومناسبات': Pic.gift, 'مرتب': Pic.wage, 'شغل حر': Pic.cash, 'إيجار': Pic.house, 'أرباح': Pic.cash,
};
Pic categoryPic(String category) => _categoryPics[category] ?? Pic.tag;

class PicIcon extends StatelessWidget {
  const PicIcon(this.pic, {super.key, this.size = 24, this.color, this.stroke = 1.8});
  final Pic pic;
  final double size, stroke;
  final Color? color;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _PicPainter(pic, color ?? DefaultTextStyle.of(context).style.color!, stroke));
}

class _PicPainter extends CustomPainter {
  _PicPainter(this.pic, this.color, this.stroke);
  final Pic pic;
  final Color color;
  final double stroke;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      pic.path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PicPainter old) => old.pic != pic || old.color != color || old.stroke != stroke;
}

// ---------- text ----------
class T extends StatelessWidget {
  const T(this.text, {super.key, this.size = 16, this.weight = 400, this.color, this.align, this.lines, this.height = 1.4});
  final String text;
  final double size, height;
  final int weight;
  final Color? color;
  final TextAlign? align;
  final int? lines;
  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    maxLines: lines,
    overflow: lines == null ? null : TextOverflow.ellipsis,
    style: TextStyle(fontSize: size, fontWeight: FontWeight(weight), color: color, height: height),
  );
}

class Soft extends StatelessWidget {
  const Soft(this.text, {super.key, this.size = 14, this.align});
  final String text;
  final double size;
  final TextAlign? align;
  @override
  Widget build(BuildContext context) => T(text, size: size, color: context.c.soft, align: align);
}

/// An amount with its small currency mark, or a weight when [karat] is set.
class Amount extends StatelessWidget {
  const Amount(this.value, {super.key, this.karat = 0, this.size = 16, this.unit, this.weight = 600, this.sign, this.color});
  final int value, karat, weight;
  final double size;
  final double? unit;
  final String? sign;
  final Color? color;
  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: ltr('${sign ?? (value < 0 ? '−' : '')}${karat == 0 ? number(value.abs()) : gramsNumber(value)}')),
        TextSpan(
          text: karat == 0 ? ' $currency' : ' جم',
          style: TextStyle(fontSize: unit ?? 13, fontWeight: FontWeight.w400, letterSpacing: 0),
        ),
      ],
    ),
    maxLines: 1,
    softWrap: false,
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight(weight),
      color: color,
      height: 1.25,
      letterSpacing: size > 30 ? -0.03 * size : null,
      fontFeatures: size > 20 ? null : const [FontFeature.tabularFigures()],
    ),
  );
}

// ---------- buttons ----------
class Tap extends StatelessWidget {
  const Tap({super.key, required this.onTap, required this.child, this.color, this.radius = 14, this.label, this.selected, this.border});
  final VoidCallback? onTap;
  final Widget child;
  final Color? color, border;
  final double radius;
  final String? label; // replaces what a screen reader would say
  final bool? selected;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: label != null,
    onTap: label == null ? null : onTap,
    child: Material(
      color: color ?? Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: border == null ? BorderSide.none : BorderSide(color: border!)),
      clipBehavior: Clip.antiAlias,
      // Material would otherwise reset the text colour of the coloured screens.
      child: DefaultTextStyle(style: DefaultTextStyle.of(context).style, child: InkWell(onTap: onTap, child: child)),
    ),
  );
}

enum Kind { primary, secondary, danger, link }

class Btn extends StatelessWidget {
  const Btn(this.text, this.onTap, {super.key, this.kind = Kind.primary, this.tall = 44, this.size = 15, this.label, this.color});
  final String text;
  final VoidCallback? onTap;
  final Kind kind;
  final double tall, size;
  final String? label;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (back, ink) = switch (kind) {
      Kind.primary => (c.action, Colors.white),
      Kind.secondary => (color ?? c.panel, c.ink),
      Kind.danger => (null, c.bad),
      Kind.link => (null, c.blue),
    };
    return Tap(
      onTap: onTap,
      color: back,
      radius: tall > 50 ? 18 : 14,
      label: label,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: tall),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: kind == Kind.link ? 4 : 18, vertical: 6),
          child: Center(widthFactor: 1, heightFactor: 1, child: T(text, size: kind == Kind.link ? 14 : size, weight: 600, color: ink, align: TextAlign.center)),
        ),
      ),
    );
  }
}

class Round extends StatelessWidget {
  const Round(this.pic, this.label, this.onTap, {super.key, this.dot = false});
  final Pic pic;
  final String label;
  final VoidCallback onTap;
  final bool dot;
  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    label: label,
    radius: 22,
    child: SizedBox.square(
      dimension: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PicIcon(pic),
          if (dot) const PositionedDirectional(top: 8, end: 9, child: CircleAvatar(radius: 5.5, backgroundColor: coral)),
        ],
      ),
    ),
  );
}

class AddRow extends StatelessWidget {
  const AddRow(this.text, this.onTap, {super.key, this.pic = Pic.plus});
  final String text;
  final Pic pic;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    color: context.c.panel,
    radius: 16,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          PicIcon(pic, color: context.c.blue),
          Flexible(child: T(text, weight: 600, color: context.c.blue)),
        ],
      ),
    ),
  );
}

class Segments<V> extends StatelessWidget {
  const Segments({super.key, required this.value, required this.options, required this.onChange, this.color});
  final V value;
  final List<(V, String)> options;
  final ValueChanged<V> onChange;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: color ?? context.c.panel, borderRadius: BorderRadius.circular(16)),
    child: Row(
      spacing: 4,
      children: [
        for (final (v, text) in options)
          Expanded(
            child: Tap(
              onTap: () => onChange(v),
              selected: v == value,
              radius: 12,
              color: v == value ? context.c.action : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Center(
                  heightFactor: 1,
                  child: T(text, size: 15, weight: v == value ? 600 : 400, color: v == value ? Colors.white : context.c.ink, align: TextAlign.center),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class Chips<V> extends StatelessWidget {
  const Chips({super.key, required this.value, required this.options, required this.onChange});
  final V value;
  final List<(V, String)> options;
  final ValueChanged<V> onChange;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (v, text) in options)
        Tap(
          onTap: () => onChange(v),
          selected: v == value,
          radius: 15,
          color: v == value ? goldColor : context.c.panel,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: T(text, size: 15, color: v == value ? night : null),
          ),
        ),
    ],
  );
}

// ---------- rows and cards ----------
enum Tone { plain, income, gold, warn }

class Disc extends StatelessWidget {
  const Disc(this.pic, {super.key, this.tone = Tone.plain, this.color});
  final Pic pic;
  final Tone tone;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (back, ink) = switch (tone) {
      Tone.plain => (color ?? c.panel, c.blue),
      Tone.income => (c.discIn, c.teal),
      Tone.gold => (goldColor, night),
      Tone.warn => (c.discWarn, c.bad),
    };
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(15)),
      child: PicIcon(pic, color: ink),
    );
  }
}

class Line extends StatelessWidget {
  const Line({super.key, required this.disc, required this.title, this.detail, this.late = false, this.end, this.onTap});
  final Widget disc;
  final String title;
  final String? detail;
  final bool late;
  final Widget? end;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 66),
      child: Row(
        spacing: 13,
        children: [
          disc,
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  T(title, weight: 600),
                  if (detail case final d?) T(d, size: 13, color: late ? context.c.bad : context.c.soft),
                ],
              ),
            ),
          ),
          ?end,
        ],
      ),
    );
    return onTap == null ? MergeSemantics(child: row) : Tap(onTap: onTap, radius: 0, child: row);
  }
}

class Rows extends StatelessWidget {
  const Rows(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, child) in children.indexed)
        DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: context.c.line))),
          child: child,
        ),
    ],
  );
}

class Pair extends StatelessWidget {
  const Pair(this.left, this.right, {super.key});
  final String left;
  final Widget right;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(spacing: 12, children: [Expanded(child: T(left, size: 15)), right]),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.end});
  final String text;
  final Widget? end;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Row(
      spacing: 12,
      children: [
        Expanded(
          child: Semantics(header: true, child: T(text, size: 18, weight: 700)),
        ),
        ?end,
      ],
    ),
  );
}

class Empty extends StatelessWidget {
  const Empty(this.title, this.text, {super.key, this.action, this.onTap});
  final String title, text;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: [
        T(title, size: 19, weight: 700, align: TextAlign.center),
        const SizedBox(height: 6),
        Soft(text, size: 16, align: TextAlign.center),
        if (action case final a?) Padding(padding: const EdgeInsets.only(top: 16), child: Btn(a, onTap)),
      ],
    ),
  );
}

// ---------- screens and sheets ----------
class Top extends StatelessWidget {
  const Top(this.title, {super.key, this.onBack, this.end = const []});
  final String title;
  final VoidCallback? onBack;
  final List<Widget> end;
  @override
  Widget build(BuildContext context) {
    // The buttons are wider than their icons, so they move out to line the icons up with the edge.
    final out = Directionality.of(context) == TextDirection.rtl ? -10.0 : 10.0;
    Widget nudge(double by, Widget child) => Transform.translate(offset: Offset(by, 0), child: child);
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          if (onBack case final back?) nudge(-out, Round(Pic.back, 'رجوع', back)),
          Expanded(
            child: Semantics(header: true, child: T(title, size: 24, weight: 700, height: 1.2, lines: 1)),
          ),
          for (final e in end) nudge(out, e),
        ],
      ),
    );
  }
}

const side = 22.0;

/// A scrolling screen. The strip behind the status bar keeps the colour of the top.
class Scroll extends StatelessWidget {
  const Scroll({super.key, this.color, this.hero, required this.children});
  final Color? color;
  final Widget? hero;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Column(
      children: [
        Container(height: top, color: color ?? context.c.bg),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ?hero,
                Padding(
                  padding: EdgeInsets.fromLTRB(side, hero == null ? 14 : 16, side, 24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: children),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> openSheet(BuildContext context, Widget sheet) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.c.bg,
  barrierColor: const Color(0x99081410),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
  builder: (_) => sheet,
);

class Sheet extends StatelessWidget {
  const Sheet(this.title, this.children, {super.key, this.gap = 16});
  final String title;
  final List<Widget> children;
  final double gap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(side, 12, side, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(header: true, child: T(title, size: 20, weight: 700)),
              ),
              Round(Pic.close, 'إغلاق', () => Navigator.pop(context)),
            ],
          ),
          ...children,
        ],
      ),
    ),
  );
}
