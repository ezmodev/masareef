// The drawings: bead strings and the collar carry data, the scale leans with it, the gold pile is a picture.
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:path_drawing/path_drawing.dart';

import 'look.dart';

/// One bead, its long side along [angle] and its wider end pointing that way.
void _bead(Path path, double x, double y, double angle, double width, double height) {
  final c = cos(angle), s = sin(angle);
  final corners = [(-height / 2, -width * 0.36), (height / 2, -width / 2), (height / 2, width / 2), (-height / 2, width * 0.36)];
  path.addPolygon([for (final (a, b) in corners) Offset(x + a * c - b * s, y + a * s + b * c)], true);
}

/// Beads to colour. Never none once something counts, and never all before the end.
int litBeads(int value, int max_, int n) => value <= 0 || max_ <= 0 ? 0 : (value >= max_ ? n : min(n - 1, max(1, (value / max_ * n).round())));

void _beads(Canvas canvas, Path path, Color color) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 3
    ..strokeJoin = StrokeJoin.round;
  canvas.drawPath(path, paint);
  canvas.drawPath(path, paint..style = PaintingStyle.stroke);
}

const _rowColors = [turq, goldColor, mist, turq, goldColor];
Color rowColor(int i, bool over) => over ? coral : _rowColors[i];

class Collar extends StatelessWidget {
  const Collar(this.rows, {super.key, required this.label});
  final List<(int value, int max)> rows;
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: label,
    child: AspectRatio(aspectRatio: 390 / 346, child: CustomPaint(painter: _CollarPainter(rows))),
  );
}

class _CollarPainter extends CustomPainter {
  _CollarPainter(this.rows);
  final List<(int, int)> rows;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 390);
    const start = -16 * pi / 180, sweep = 212 * pi / 180;
    var inner = 116.0;
    for (var k = 0; k < 5; k++) {
      final height = k == 4 ? 25.0 : 11.0;
      final width = k == 4 ? 10.5 : 7.5;
      final r = inner + height / 2;
      inner += height + 6.5;
      final (value, most) = k < rows.length ? rows[k] : (0, 0);
      final n = (r * sweep / (width + 4.6)).round();
      final lit = litBeads(value, most, n);
      final on = Path(), off = Path();
      for (var i = 0; i < n; i++) {
        final a = start + sweep * (i + 0.5) / n;
        _bead(i < lit ? on : off, 195 + r * cos(a), 134 + r * sin(a), a, width, height);
      }
      _beads(canvas, off, unlit);
      _beads(canvas, on, rowColor(k, value > most));
    }
  }

  @override
  bool shouldRepaint(_CollarPainter old) => old.rows.join() != rows.join();
}

class Strand extends StatelessWidget {
  const Strand(this.value, this.max, {super.key, this.count = 20, required this.color, this.tall = 19});
  final int value, max, count;
  final Color color;
  final double tall;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 318 / (tall + 4),
    child: CustomPaint(painter: _StrandPainter(value, max, min(count, 24), color, tall, context.c.off)),
  );
}

class _StrandPainter extends CustomPainter {
  _StrandPainter(this.value, this.max, this.n, this.color, this.tall, this.offColor);
  final int value, max, n;
  final Color color, offColor;
  final double tall;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 318);
    final y = tall / 2 + 2, step = 318 / n;
    canvas.drawLine(Offset(0, y), Offset(318, y), Paint()..color = offColor..strokeWidth = 2);
    final lit = litBeads(value, max, n);
    final on = Path(), off = Path();
    for (var i = 0; i < n; i++) {
      _bead(i < lit ? on : off, 318 - step * (i + 0.5), y, pi / 2, min(step - 5, 24), tall - 3);
    }
    _beads(canvas, off, offColor);
    _beads(canvas, on, color);
  }

  @override
  bool shouldRepaint(_StrandPainter old) => (old.value, old.max, old.n, old.color, old.offColor) != (value, max, n, color, offColor);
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
    _fill(canvas, 'M150 262L160 246H230L240 262Z', 0xff0f1965);
    _fill(canvas, 'M190 48H200V248H190Z', 0xffc9cff2);
    _fill(canvas, 'M196 48H200V248H196Z', 0xff8f99da);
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
    final rope = Paint()..color = const Color(0xffaab3ee)..strokeWidth = 2;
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
      _box(canvas, -36, 2, 68, 20, 3, 0xff7fe3dd);
      _box(canvas, -32, -8, 68, 20, 3, 0xff3fd0c9);
      canvas.drawCircle(const Offset(2, 2), 6, Paint()..color = const Color(0xff0b6f73));
      canvas.restore();
    }
    _fill(canvas, 'M-66 102H66C62 126 34 136 0 136S-62 126 -66 102Z', 0xffffffff);
    _fill(canvas, 'M66 102C62 126 34 136 0 136C24 130 40 120 44 102Z', 0xffb6bfee);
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
    _fill(canvas, 'M-400 150H800V206H-400Z', 0xff1f9e98);
    _fill(canvas, 'M34 184H380L352 196H20Z', 0xff167f7b);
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
    _box(canvas, 14, 160, 62, 28, 4, 0xffeafffd);
    _box(canvas, 20, 148, 62, 28, 4, 0xffffffff);
    canvas.drawCircle(const Offset(51, 162), 8, Paint()..color = const Color(0xff1f9e98)..style = PaintingStyle.stroke..strokeWidth = 2.5);
    _fill(canvas, 'M170 60l4 12 12 4-12 4-4 12-4-12-12-4 12-4zM282 104l3 8 8 3-8 3-3 8-3-8-8-3 8-3z', 0xffffffff);
  }

  @override
  bool shouldRepaint(_PilePainter old) => false;
}
