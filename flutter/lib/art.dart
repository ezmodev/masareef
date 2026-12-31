// The drawings: bars that carry data, the scale leans with it, the gold pile is a picture.
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:path_drawing/path_drawing.dart';

import 'look.dart';

/// Pieces to colour. Never none once something counts, and never all before the end.
int litPieces(int value, int max_, int n) => value <= 0 || max_ <= 0 ? 0 : (value >= max_ ? n : min(n - 1, max(1, (value / max_ * n).round())));

/// How far [value] is on the way to [max]. With [count] it is cut into that many pieces.
class Meter extends StatelessWidget {
  const Meter(this.value, this.max, {super.key, this.count = 1, this.color = green, this.tall = 6});
  final int value, max, count;
  final Color color;
  final double tall;
  @override
  Widget build(BuildContext context) {
    final off = context.c.off;
    final round = BorderRadius.circular(tall / 2);
    if (count < 2) {
      return ClipRRect(
        borderRadius: round,
        child: Container(
          height: tall,
          color: off,
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: max <= 0 ? 0 : (value / max).clamp(0.0, 1.0),
            child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: round), child: const SizedBox.expand()),
          ),
        ),
      );
    }
    final n = min(count, 24);
    final lit = litPieces(value, max, n);
    return Row(
      spacing: n > 14 ? 3 : 4,
      children: [
        for (var i = 0; i < n; i++)
          Expanded(child: Container(height: tall, decoration: BoxDecoration(color: i < lit ? color : off, borderRadius: BorderRadius.circular(min(tall / 2, 5))))),
      ],
    );
  }
}

// ---------- pictures ----------
final _paths = <String, Path>{};
void _fill(Canvas canvas, String d, int color) => canvas.drawPath(_paths[d] ??= parseSvgPathData(d), Paint()..color = Color(color));
void _box(Canvas canvas, double x, double y, double w, double h, double r, int color) => canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), Paint()..color = Color(color));

void _bangle(Canvas canvas, double x, double y, double r) {
  Paint pen(int color, double width) => Paint()
    ..color = Color(color)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width * r;
  Rect oval(double cy) => Rect.fromCenter(center: Offset(x, cy), width: 92 * r, height: 34 * r);
  canvas.drawOval(oval(y + 5 * r), pen(0xffb87410, 11));
  canvas.drawOval(oval(y), pen(0xfff7c04a, 11));
  canvas.drawArc(oval(y), pi + 0.32, 1.12, false, pen(0xfffff3c9, 3.5));
}

typedef PanLoad = ({int weight, bool cash, bool gold});

/// The right pan holds what the user owes and the left one what others owe them; the heavier side sinks.
class Scale extends StatelessWidget {
  const Scale({super.key, required this.owe, required this.owed});
  final PanLoad owe, owed;
  @override
  Widget build(BuildContext context) {
    final total = owe.weight + owed.weight;
    final tilt = total == 0 ? 0.0 : (owe.weight - owed.weight) / total * 0.2;
    return Semantics(
      image: true,
      label: tilt > 0 ? 'ميزان، اللي عليك أتقل من اللي ليك' : (tilt < 0 ? 'ميزان، اللي ليك أتقل من اللي عليك' : 'ميزان متعادل'),
      child: SizedBox(height: 212, child: CustomPaint(painter: _ScalePainter(owe, owed, tilt))),
    );
  }
}

class _ScalePainter extends CustomPainter {
  _ScalePainter(this.owe, this.owed, this.tilt);
  final PanLoad owe, owed;
  final double tilt;
  @override
  void paint(Canvas canvas, Size size) {
    final k = min(size.width / 390, size.height / 238);
    canvas.translate((size.width - 390 * k) / 2, 0);
    canvas.scale(k);
    canvas.translate(0, -26);
    _fill(canvas, 'M150 262L160 246H230L240 262Z', 0xff0a1f19);
    _fill(canvas, 'M190 48H200V248H190Z', 0xffc9dbd3);
    _fill(canvas, 'M196 48H200V248H196Z', 0xff8fb0a2);
    final arm = Offset(104 * cos(tilt), 104 * sin(tilt));
    const middle = Offset(195, 56);
    canvas.drawLine(middle - arm, middle + arm, Paint()..color = Colors.white..strokeWidth = 9..strokeCap = StrokeCap.round);
    canvas.drawCircle(middle, 13, Paint()..color = goldColor);
    canvas.drawCircle(const Offset(191, 52), 4, Paint()..color = const Color(0xfffff3c9));
    _pan(canvas, middle - arm, owed);
    _pan(canvas, middle + arm, owe);
  }

  void _pan(Canvas canvas, Offset at, PanLoad load) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    final rope = Paint()..color = const Color(0xffa9c4b9)..strokeWidth = 2;
    canvas.drawLine(Offset.zero, const Offset(-60, 104), rope);
    canvas.drawLine(Offset.zero, const Offset(60, 104), rope);
    if (load.gold) {
      _bangle(canvas, load.cash ? -20 : 0, 90, 0.66);
      _bangle(canvas, load.cash ? -20 : 0, 79, 0.66);
    }
    if (load.cash) {
      canvas.save();
      canvas.translate(load.gold ? 33 : 0, load.gold ? 84 : 80);
      if (load.gold) canvas.scale(0.74);
      _box(canvas, -36, 2, 68, 20, 3, 0xffa9e3cb);
      _box(canvas, -32, -8, 68, 20, 3, 0xff5cc99c);
      canvas.drawCircle(const Offset(2, 2), 6, Paint()..color = const Color(0xff0c5a3c));
      canvas.restore();
    }
    _fill(canvas, 'M-66 102H66C62 126 34 136 0 136S-62 126 -66 102Z', 0xffffffff);
    _fill(canvas, 'M66 102C62 126 34 136 0 136C24 130 40 120 44 102Z', 0xffbcd0c7);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScalePainter old) => (old.owe, old.owed) != (owe, owed);
}

class GoldPile extends StatelessWidget {
  const GoldPile({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(height: 172, width: double.infinity, child: ClipRect(child: CustomPaint(painter: _PilePainter())));
}

class _PilePainter extends CustomPainter {
  const _PilePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final k = max(size.width / 390, size.height / 156);
    canvas.translate((size.width - 390 * k) / 2, size.height - 206 * k);
    canvas.scale(k);
    _fill(canvas, 'M-400 150H800V206H-400Z', 0xff5fa98b);
    _fill(canvas, 'M34 184H380L352 196H20Z', 0xff4a9175);
    for (final at in const [Offset(66, 142), Offset(192, 142), Offset(129, 96)]) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      _fill(canvas, 'M14 0L96 0L108 14L4 14Z', 0xffffe08a);
      _fill(canvas, 'M4 14L108 14L118 46L-6 46Z', 0xfff2b233);
      _fill(canvas, 'M96 0L108 14L118 46L126 36L108 2Z', 0xffc47f14);
      _fill(canvas, 'M28 23L84 23L88 37L24 37Z', 0xffdd981f);
      _fill(canvas, 'M14 0L96 0L97.5 2L12.5 2Z', 0xfffff3c9);
      canvas.restore();
    }
    _bangle(canvas, 330, 176, 0.8);
    _bangle(canvas, 330, 163, 0.8);
    _box(canvas, 14, 160, 62, 28, 4, 0xffeefaf4);
    _box(canvas, 20, 148, 62, 28, 4, 0xffffffff);
    canvas.drawCircle(const Offset(51, 162), 8, Paint()..color = const Color(0xff5fa98b)..style = PaintingStyle.stroke..strokeWidth = 2.5);
    _fill(canvas, 'M170 60l4 12 12 4-12 4-4 12-4-12-12-4 12-4zM282 104l3 8 8 3-8 3-3 8-3-8-8-3 8-3z', 0xffffffff);
  }

  @override
  bool shouldRepaint(_PilePainter old) => false;
}
