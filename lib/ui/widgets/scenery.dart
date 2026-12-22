/// Toy props: the scenery that dresses the empty ground of a screen.
///
/// The Journey path swings from side to side, and the side it is not on was
/// bare dotted cream for 150 levels. The same was true of every screen that
/// had nothing to say yet (no board today, no connection, nobody ranked).
/// These props fill that ground with the game's own things: tubes, balls,
/// sparkles, a pennant, a gift. All of them are static and painted, with the
/// Toybox rules: 2.5px ink stroke, a hard ink shadow straight down, no blur.
///
/// [paintProp] is cheap enough to run inside a painter that repaints every
/// frame: a handful of paths, and balls that come from the sprite cache.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/ball_palette.dart';
import '../theme/toy.dart';
import 'ball.dart';
import 'toy_kit.dart' show starPath;

/// The kinds of prop. Their order is part of [propFor]'s output, so append.
enum Prop { tube, stack, sparkles, pennant, gift, spill, cloud }

/// A deterministic prop for a seed (a level id, say), so the same spot on
/// the path always wears the same thing.
Prop propFor(int seed) {
  final h = (seed * 2654435761) & 0x7fffffff;
  return Prop.values[h % Prop.values.length];
}

/// Ball colors for a seed: three palette entries, never the same twice.
List<int> _colorsFor(int seed) {
  final a = (seed * 7) % 6;
  return [a, (a + 2) % 6, (a + 4) % 6];
}

Color _ballColor(int id) => Color(0xFF000000 | kBallPalette[id].rgb);

/// Paints [prop] centred on [c]. [scale] 1 is about 56dp across.
void paintProp(
  Canvas canvas,
  Prop prop,
  Offset c, {
  double scale = 1,
  double opacity = 1,
  int seed = 0,
}) {
  final k = scale;
  final colors = _colorsFor(seed);
  if (opacity < 1) {
    canvas.saveLayer(
      Rect.fromCircle(center: c, radius: 60 * k),
      Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
    );
  }
  switch (prop) {
    case Prop.tube:
      _tube(canvas, c, k, colors, tilt: seed.isEven ? -0.2 : 0.2);
    case Prop.stack:
      final r = 10 * k;
      _ball(canvas, c + Offset(-r, r * 0.9), r, colors[0]);
      _ball(canvas, c + Offset(r, r * 0.9), r, colors[1]);
      _ball(canvas, c + Offset(0, -r * 0.85), r, colors[2]);
    case Prop.sparkles:
      _sparkle(canvas, c + Offset(-10 * k, 6 * k), 11 * k, Toy.yellow);
      _sparkle(canvas, c + Offset(13 * k, -10 * k), 7 * k, Toy.pink);
      _sparkle(canvas, c + Offset(14 * k, 14 * k), 5 * k, Toy.mint);
    case Prop.pennant:
      _pennant(canvas, c, k, _ballColor(colors[0]));
    case Prop.gift:
      _gift(canvas, c, k, _ballColor(colors[1]));
    case Prop.spill:
      _spill(canvas, c, k, colors);
    case Prop.cloud:
      _cloud(canvas, c, k);
  }
  if (opacity < 1) canvas.restore();
}

Paint _stroke(double k, [double w = 2.5]) => Paint()
  ..color = Toy.ink
  ..style = PaintingStyle.stroke
  ..strokeWidth = w * k
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

/// A filled shape with an ink outline and a hard ink shadow under it.
void _toy(Canvas canvas, Path path, Color fill, double k, {double drop = 3}) {
  canvas.drawPath(path.shift(Offset(0, drop * k)), Paint()..color = Toy.ink);
  canvas.drawPath(path, Paint()..color = fill);
  canvas.drawPath(path, _stroke(k));
}

void _ball(Canvas canvas, Offset c, double r, int id) {
  final style = kBallPalette[id];
  drawToyBall(
    canvas,
    Rect.fromCircle(center: c, radius: r),
    color: _ballColor(id),
    glyph: style.glyph,
    glyphInk: Color(0xFF000000 | style.glyphInk),
    drop: true,
  );
}

void _tube(
  Canvas canvas,
  Offset c,
  double k,
  List<int> colors, {
  required double tilt,
}) {
  canvas.save();
  canvas.translate(c.dx, c.dy);
  canvas.rotate(tilt);
  final rect = Rect.fromCenter(
    center: Offset.zero,
    width: 22 * k,
    height: 54 * k,
  );
  final body = Path()
    ..addRRect(
      RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(6 * k),
        topRight: Radius.circular(6 * k),
        bottomLeft: Radius.circular(11 * k),
        bottomRight: Radius.circular(11 * k),
      ),
    );
  _toy(canvas, body, Toy.tubeFill, k);
  final r = 8 * k;
  for (var i = 0; i < 3; i++) {
    _ball(
      canvas,
      Offset(0, rect.bottom - r - 3 * k - i * (2 * r + 1 * k)),
      r,
      colors[i],
    );
  }
  canvas.restore();
}

void _sparkle(Canvas canvas, Offset c, double r, Color color) {
  // A four-pointed toy sparkle: pinched diamond.
  final p = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx + r * 0.18, c.dy - r * 0.18, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx + r * 0.18, c.dy + r * 0.18, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx - r * 0.18, c.dy + r * 0.18, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx - r * 0.18, c.dy - r * 0.18, c.dx, c.dy - r)
    ..close();
  canvas.drawPath(p, Paint()..color = color);
  canvas.drawPath(p, _stroke(r / 11, 2.2));
}

void _pennant(Canvas canvas, Offset c, double k, Color color) {
  final base = c + Offset(-6 * k, 24 * k);
  // Mound the pole stands in.
  final mound = Path()
    ..addOval(Rect.fromCenter(center: base, width: 26 * k, height: 9 * k));
  _toy(canvas, mound, Toy.track, k, drop: 2);
  canvas.drawLine(base, base - Offset(0, 48 * k), _stroke(k, 3));
  final top = base - Offset(0, 46 * k);
  final flag = Path()
    ..moveTo(top.dx + 1.5 * k, top.dy)
    ..lineTo(top.dx + 28 * k, top.dy + 8 * k)
    ..lineTo(top.dx + 1.5 * k, top.dy + 17 * k)
    ..close();
  _toy(canvas, flag, color, k, drop: 2);
  canvas.drawCircle(top - Offset(0, 2 * k), 3 * k, Paint()..color = Toy.yellow);
  canvas.drawCircle(top - Offset(0, 2 * k), 3 * k, _stroke(k, 2));
}

void _gift(Canvas canvas, Offset c, double k, Color color) {
  final box = Rect.fromCenter(
    center: c + Offset(0, 6 * k),
    width: 34 * k,
    height: 28 * k,
  );
  _toy(
    canvas,
    Path()..addRRect(RRect.fromRectAndRadius(box, Radius.circular(5 * k))),
    color,
    k,
  );
  final lid = Rect.fromCenter(
    center: Offset(c.dx, box.top - 2 * k),
    width: 40 * k,
    height: 10 * k,
  );
  _toy(
    canvas,
    Path()..addRRect(RRect.fromRectAndRadius(lid, Radius.circular(4 * k))),
    color,
    k,
    drop: 0,
  );
  final ribbon = Paint()..color = Toy.yellow;
  canvas.drawRect(
    Rect.fromLTRB(c.dx - 3.5 * k, lid.top, c.dx + 3.5 * k, box.bottom),
    ribbon,
  );
  canvas.drawLine(
    Offset(c.dx - 3.5 * k, lid.top),
    Offset(c.dx - 3.5 * k, box.bottom),
    _stroke(k, 1.6),
  );
  canvas.drawLine(
    Offset(c.dx + 3.5 * k, lid.top),
    Offset(c.dx + 3.5 * k, box.bottom),
    _stroke(k, 1.6),
  );
  // The bow.
  for (final s in const [-1.0, 1.0]) {
    final loop = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(c.dx + s * 7 * k, lid.top - 5 * k),
          width: 13 * k,
          height: 9 * k,
        ),
      );
    canvas.drawPath(loop, ribbon);
    canvas.drawPath(loop, _stroke(k, 2));
  }
}

void _spill(Canvas canvas, Offset c, double k, List<int> colors) {
  // A tube on its side, its balls rolled out across the ground.
  _tube(
    canvas,
    c + Offset(-18 * k, 0),
    k * 0.9,
    colors,
    tilt: math.pi / 2 - 0.08,
  );
  final r = 7.5 * k;
  _ball(canvas, c + Offset(20 * k, 8 * k), r, colors[0]);
  _ball(canvas, c + Offset(36 * k, 11 * k), r * 0.9, colors[2]);
}

void _cloud(Canvas canvas, Offset c, double k) {
  final p = Path()
    ..addOval(
      Rect.fromCircle(center: c + Offset(-14 * k, 4 * k), radius: 10 * k),
    )
    ..addOval(Rect.fromCircle(center: c + Offset(0, -4 * k), radius: 14 * k))
    ..addOval(
      Rect.fromCircle(center: c + Offset(15 * k, 4 * k), radius: 11 * k),
    )
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(c.dx - 22 * k, c.dy, c.dx + 24 * k, c.dy + 14 * k),
        Radius.circular(7 * k),
      ),
    );
  final merged = Path.combine(PathOperation.union, p, Path());
  _toy(canvas, merged, Toy.card, k, drop: 2.5);
}

/// A small illustrated scene for an empty or failed screen: a spilled tube,
/// a sparkle and a cloud, so the screen says "nothing here yet" in the
/// game's own words instead of a lone sentence on blank ground.
class PropScene extends StatelessWidget {
  final double height;

  /// Which props, left to right.
  final List<Prop> props;
  final int seed;

  const PropScene({
    super.key,
    this.height = 110,
    this.props = const [Prop.cloud, Prop.spill, Prop.sparkles],
    this.seed = 3,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: _ScenePainter(props, seed)),
  );
}

class _ScenePainter extends CustomPainter {
  final List<Prop> props;
  final int seed;

  _ScenePainter(this.props, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.height / 110).clamp(0.6, 1.6);
    final n = props.length;
    for (var i = 0; i < n; i++) {
      final x = size.width * (i + 0.5) / n;
      // Outer props sit higher, the middle one on the ground.
      final lift = (i == 0 || i == n - 1) && n > 2 ? -size.height * 0.14 : 0.0;
      paintProp(
        canvas,
        props[i],
        Offset(x, size.height * 0.55 + lift),
        scale: scale * (i == n ~/ 2 ? 1.15 : 0.9),
        seed: seed + i,
      );
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.seed != seed || old.props != props;
}

/// [starPath] is re-exported for props that want the toy star.
Path propStar(Offset c, double r) => starPath(c, r);
