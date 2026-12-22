/// Winter dressing: a snow cap for a card's top edge and a scatter of
/// flakes for a ground. Both are STATIC. A falling-snow animation would be
/// a controller repainting the hub every frame for weeks, for a garnish
/// (CLAUDE.md: every repeating animation runs only while it has something to
/// show). Flake positions come from a fixed seed, so nothing jumps between
/// rebuilds.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/toy.dart';

/// A lumpy white band of snow along the top edge, ink-outlined like every
/// other Toybox shape. Size it to the card's width; it hangs [depth] down.
class SnowCapPainter extends CustomPainter {
  final double depth;

  const SnowCapPainter({this.depth = 14});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    // The lumpy edge alone is outlined; the cap's top and ends sit on the
    // card's own stroke, and outlining them drew stray ink ticks.
    final path = Path()..moveTo(0, depth * 0.55);
    final edge = Path()..moveTo(0, depth * 0.55);
    // Lumps of uneven width, from a fixed list so the cap never changes.
    const lumps = [0.11, 0.08, 0.14, 0.09, 0.12, 0.07, 0.13, 0.1, 0.16];
    var x = 0.0;
    var i = 0;
    while (x < w) {
      final step = lumps[i % lumps.length] * w.clamp(0, 420) / 1.0;
      final next = math.min(w, x + math.max(step, 18));
      final dip = i.isEven ? depth : depth * 0.7;
      path.quadraticBezierTo((x + next) / 2, dip * 1.25, next, depth * 0.5);
      edge.quadraticBezierTo((x + next) / 2, dip * 1.25, next, depth * 0.5);
      x = next;
      i++;
    }
    path
      ..lineTo(w, 0)
      ..lineTo(0, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
    canvas.drawPath(
      edge,
      Paint()
        ..color = Toy.ink
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(SnowCapPainter old) => old.depth != depth;
}

/// Six-armed flakes scattered over the area, white at [opacity].
class SnowflakesPainter extends CustomPainter {
  final int count;
  final double opacity;
  final int seed;

  const SnowflakesPainter({
    this.count = 24,
    this.opacity = 0.55,
    this.seed = 7,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var n = 0; n < count; n++) {
      final c = Offset(
        rnd.nextDouble() * size.width,
        rnd.nextDouble() * size.height,
      );
      final r = 3.0 + rnd.nextDouble() * 4;
      for (var arm = 0; arm < 3; arm++) {
        final a = arm * math.pi / 3 + rnd.nextDouble() * 0.2;
        final d = Offset(math.cos(a) * r, math.sin(a) * r);
        canvas.drawLine(c - d, c + d, paint);
      }
    }
  }

  @override
  bool shouldRepaint(SnowflakesPainter old) =>
      old.count != count || old.opacity != opacity || old.seed != seed;
}
