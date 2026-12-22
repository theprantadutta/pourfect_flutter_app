/// Scenery: themed sets of toy props, and the layouts that scatter them.
///
/// Two uses. The Journey path, where every world is a place (a meadow, a
/// carnival, the sea, space...) and the ground either side of the path is
/// filled with that place's things. And the background of almost every other
/// screen, where a scattered layer of props sits behind the cards so the
/// ground between them is never bare dotted cream.
///
/// Every layout is seeded, so a screen always looks the same, and painted
/// once: the painters here never animate and never repaint unless their
/// inputs change.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/toy.dart';
import 'props.dart';

export 'props.dart' show Prop, paintProp;

/// A place, and the props that live there.
enum Scenery {
  meadow(
    big: [
      Prop.tree,
      Prop.mushroom,
      Prop.sun,
      Prop.bush,
      Prop.butterfly,
      Prop.flower,
    ],
    small: [
      Prop.flower,
      Prop.tulip,
      Prop.grass,
      Prop.ladybug,
      Prop.butterfly,
      Prop.grass,
    ],
    wash: Color(0x479BE15D),
  ),
  carnival(
    big: [
      Prop.tent,
      Prop.balloon,
      Prop.kite,
      Prop.drum,
      Prop.bunting,
      Prop.lollipop,
    ],
    small: [Prop.note, Prop.balloon, Prop.sparkles, Prop.note, Prop.star],
    wash: Color(0x2EFF5F8F),
  ),
  sea(
    big: [
      Prop.whale,
      Prop.octopus,
      Prop.boat,
      Prop.turtle,
      Prop.jellyfish,
      Prop.crab,
    ],
    small: [
      Prop.fish,
      Prop.bubbles,
      Prop.starfish,
      Prop.shell,
      Prop.seaweed,
      Prop.fish,
    ],
    wash: Color(0x557FD8FF),
  ),
  space(
    big: [Prop.planet, Prop.rocket, Prop.ufo, Prop.moon, Prop.comet],
    small: [Prop.star, Prop.sparkles, Prop.comet, Prop.star],
    wash: Color(0x47A78BFA),
  ),
  winter(
    big: [Prop.snowman, Prop.pine, Prop.pine, Prop.gift],
    small: [Prop.snowflake, Prop.snowflake, Prop.sparkles, Prop.star],
    wash: Color(0x33BFE3FF),
  ),
  candy(
    big: [Prop.cupcake, Prop.lollipop, Prop.balloon, Prop.gift],
    small: [Prop.heart, Prop.lollipop, Prop.sparkles, Prop.star],
    wash: Color(0x26FFA8D2),
  ),
  desert(
    big: [Prop.cactus, Prop.pyramid, Prop.sun, Prop.cactus],
    small: [Prop.cactus, Prop.sparkles, Prop.star],
    wash: Color(0x33F6D58E),
  ),
  toytown(
    big: [
      Prop.duck,
      Prop.blocks,
      Prop.gift,
      Prop.tube,
      Prop.crown,
      Prop.pennant,
    ],
    small: [
      Prop.dice,
      Prop.heart,
      Prop.stack,
      Prop.sparkles,
      Prop.star,
      Prop.spill,
    ],
    wash: Color(0x00000000),
  );

  const Scenery({required this.big, required this.small, required this.wash});

  /// Centrepieces: a whale, a tent, a planet.
  final List<Prop> big;

  /// Filler: a fish, a flower, a star.
  final List<Prop> small;

  /// A light tint of the ground, where the place gets one (the Journey).
  final Color wash;

  /// The place for a Journey world. The four bundled worlds have their own;
  /// the server's worlds cycle through the rest and then all of them.
  static Scenery forWorld(int index) {
    const order = [
      Scenery.meadow,
      Scenery.carnival,
      Scenery.sea,
      Scenery.space,
      Scenery.winter,
      Scenery.candy,
      Scenery.desert,
      Scenery.toytown,
    ];
    return order[index % order.length];
  }
}

int _hash(int a, [int b = 0]) {
  var h = a * 73856093 ^ b * 19349663;
  h = (h ^ (h >> 13)) * 1274126177;
  return (h ^ (h >> 16)) & 0x7fffffff;
}

// ---- screen backdrops -------------------------------------------------------

/// A scattered layer of [scenery] props behind a whole screen.
///
/// A jittered grid, so props never clump, with some cells left empty so it
/// reads as scattered rather than tiled. Faded to [opacity], because the
/// cards on top are what the screen is about.
class SceneryBackdrop extends StatelessWidget {
  final Scenery scenery;
  final int seed;
  final double opacity;

  /// Fraction of the height kept clear around the middle: 0 fills it all.
  /// The playing screen keeps its middle clear for the board.
  final double clearMiddle;

  /// Leaves out props that look like game balls.
  final bool noBalls;

  /// Height kept clear at the top, in logical pixels, so no prop sits behind
  /// the screen's title. The hub keeps more, for its logo.
  final double clearTop;

  const SceneryBackdrop({
    super.key,
    required this.scenery,
    this.seed = 0,
    this.opacity = 0.5,
    this.clearMiddle = 0,
    this.noBalls = false,
    this.clearTop = 110,
  });

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        isComplex: true,
        painter: _ScatterPainter(this),
        size: Size.infinite,
      ),
    ),
  );
}

class _ScatterPainter extends CustomPainter {
  final SceneryBackdrop w;

  _ScatterPainter(this.w);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final k = (size.shortestSide / 411).clamp(0.85, 1.4);
    final cell = 92.0 * k;
    final cols = (size.width / cell).ceil();
    final rows = (size.height / cell).ceil();
    final clearTop = size.height * (0.5 - w.clearMiddle / 2);
    final clearBottom = size.height * (0.5 + w.clearMiddle / 2);

    List<Prop> usable(List<Prop> props) => w.noBalls
        ? props.where((p) => !kBallLikeProps.contains(p)).toList()
        : props;
    final big = usable(w.scenery.big);
    final small = usable([...w.scenery.small, Prop.sparkles]);

    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromRGBO(0, 0, 0, w.opacity),
    );
    for (var r = 0; r < rows; r++) {
      for (var col = 0; col < cols; col++) {
        final h = _hash(r * 31 + col, w.seed);
        if (h % 100 < 22) continue;
        final rnd = math.Random(h);
        final o = Offset(
          (col + 0.2 + rnd.nextDouble() * 0.6) * cell,
          (r + 0.2 + rnd.nextDouble() * 0.6) * cell,
        );
        if (w.clearMiddle > 0 && o.dy > clearTop && o.dy < clearBottom) {
          continue;
        }
        if (o.dy - 30 * k < w.clearTop) continue;
        final isBig = big.isNotEmpty && rnd.nextDouble() < 0.3;
        final list = isBig ? big : small;
        final prop = list[rnd.nextInt(list.length)];
        canvas.save();
        canvas.translate(o.dx, o.dy);
        canvas.rotate((rnd.nextDouble() - 0.5) * 0.5);
        paintProp(
          canvas,
          prop,
          Offset.zero,
          k:
              k *
              (isBig
                  ? 0.75 + rnd.nextDouble() * 0.2
                  : 0.5 + rnd.nextDouble() * 0.15),
          seed: h,
        );
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScatterPainter old) =>
      old.w.scenery != w.scenery ||
      old.w.seed != w.seed ||
      old.w.opacity != w.opacity ||
      old.w.clearMiddle != w.clearMiddle ||
      old.w.noBalls != w.noBalls ||
      old.w.clearTop != w.clearTop;
}

// ---- small scenes -----------------------------------------------------------

/// A small illustrated scene for an empty or failed state: a few props in a
/// row, the middle one biggest, so the screen says "nothing here yet" in the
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
      final lift = (i == 0 || i == n - 1) && n > 2 ? -size.height * 0.14 : 0.0;
      paintProp(
        canvas,
        props[i],
        Offset(x, size.height * 0.55 + lift),
        k: scale * (i == n ~/ 2 ? 1.15 : 0.9),
        seed: seed + i,
      );
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.seed != seed || old.props != props;
}

// ---- the Journey ------------------------------------------------------------

/// One world on the Journey path: where it runs and what place it is.
class SceneryWorld {
  final int firstLevel;
  final int lastLevel;
  final Scenery scenery;

  const SceneryWorld(this.firstLevel, this.lastLevel, this.scenery);
}

/// The scenery under the Journey path.
///
/// Each world gets its place's tint, with a wavy edge where one world gives
/// way to the next, and its props on both sides of the path: a centrepiece
/// beside most levels, and smaller things in whatever room is left. A prop
/// never comes near a tile or the trail between tiles, never sits where a
/// world's caption goes, and everything past the player's furthest level is
/// faded, like the path itself.
///
/// The canvas is the whole campaign, so this paints once (into a picture the
/// engine culls to the viewport) and repaints only when the levels, the
/// width or the player's furthest level change.
class JourneySceneryPainter extends CustomPainter {
  final int count;
  final List<SceneryWorld> worlds;
  final int reached;
  final Offset Function(int id, double width) position;
  final double step;
  final double tile;

  JourneySceneryPainter({
    required this.count,
    required this.worlds,
    required this.reached,
    required this.position,
    required this.step,
    required this.tile,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (count == 0 || size.isEmpty) return;
    Offset at(int id) => position(id.clamp(1, count), size.width);
    final k = (size.width / 411).clamp(0.85, 1.35);

    // Washes, bottom world first.
    for (var i = 0; i < worlds.length; i++) {
      final w = worlds[i];
      if (w.scenery.wash.a == 0) continue;
      final bottom = i == 0 ? size.height : at(w.firstLevel).dy + step / 2;
      final top = i == worlds.length - 1 ? 0.0 : at(w.lastLevel).dy - step / 2;
      final path = Path()
        ..moveTo(0, bottom)
        ..lineTo(0, top);
      final waves = (size.width / 46).ceil();
      for (var j = 0; j < waves; j++) {
        final x0 = j * size.width / waves;
        final x1 = (j + 1) * size.width / waves;
        path.quadraticBezierTo((x0 + x1) / 2, top - 12, x1, top);
      }
      path
        ..lineTo(size.width, bottom)
        ..close();
      canvas.drawPath(path, Paint()..color = w.scenery.wash);
      _texture(canvas, size, w.scenery, top, bottom);
    }

    // Props.
    final placed = <(Offset, double)>[];
    bool clear(Offset o, double r, int id) {
      if (o.dx - r < 4 || o.dx + r > size.width - 4) return false;
      for (var j = id - 2; j <= id + 2; j++) {
        if (j < 1 || j > count) continue;
        final a = at(j);
        if ((o - a).distance < r + tile * 0.75 + 8) return false;
        // The player's tile is bigger, with a halo and the YOU pin on top.
        if (j == reached) {
          final pin = a - Offset(0, tile * 0.9);
          if ((o - a).distance < r + tile * 1.05 + 8) return false;
          if ((o - pin).distance < r + tile * 0.7) return false;
        }
        if (j < count) {
          final b = at(j + 1);
          if (_segmentDistance(o, a, b) < r + 12) return false;
        }
      }
      for (final (p, pr) in placed) {
        if ((o - p).distance < r + pr + 4) return false;
      }
      return true;
    }

    final starts = {for (final w in worlds) w.firstLevel};
    for (final w in worlds) {
      final big = w.scenery.big;
      final small = w.scenery.small;
      for (var id = w.firstLevel; id <= w.lastLevel && id <= count; id++) {
        final c = at(id);
        final rnd = math.Random(_hash(id, 7));
        // Beside a world's first level the opposite side holds its caption.
        final captionSide = starts.contains(id) || starts.contains(id - 1)
            ? (c.dx > size.width / 2 ? -1 : 1)
            : 0;
        var tries = 0;
        var got = 0;
        final want = 2 + rnd.nextInt(2);
        while (got < want && tries < 14) {
          tries++;
          final isBig = got == 0 && rnd.nextDouble() < 0.8;
          final s = isBig
              ? 0.8 + rnd.nextDouble() * 0.25
              : 0.45 + rnd.nextDouble() * 0.2;
          final r = 27 * s * k;
          final o = Offset(
            r + rnd.nextDouble() * (size.width - 2 * r),
            c.dy + (rnd.nextDouble() - 0.5) * step,
          );
          if (captionSide != 0 &&
              (captionSide < 0 ? o.dx < c.dx + r : o.dx > c.dx - r)) {
            continue;
          }
          if (!clear(o, r, id)) continue;
          placed.add((o, r));
          final list = isBig ? big : small;
          paintProp(
            canvas,
            list[rnd.nextInt(list.length)],
            o,
            k: s * k,
            seed: _hash(id, got),
          );
          got++;
        }
        if (placed.length > 24) placed.removeRange(0, placed.length - 24);
      }
    }

    // The path ahead is unwritten: fade everything past the furthest level.
    if (reached < count) {
      final edge = at(reached + 1).dy + step / 2;
      final blend = step * 1.5;
      canvas.drawRect(
        Rect.fromLTRB(0, 0, size.width, edge - blend),
        Paint()..color = Toy.cream.withValues(alpha: 0.32),
      );
      canvas.drawRect(
        Rect.fromLTRB(0, edge - blend, size.width, edge),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Toy.cream.withValues(alpha: 0.32),
              Toy.cream.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromLTRB(0, edge - blend, size.width, edge)),
      );
    }
  }

  /// The ground's own grain: waves through the sea, twinkles through
  /// space, confetti over the carnival. Faint, and under every prop.
  void _texture(
    Canvas canvas,
    Size size,
    Scenery scenery,
    double top,
    double bottom,
  ) {
    final rnd = math.Random(scenery.index * 101);
    switch (scenery) {
      case Scenery.sea:
        final wave = Paint()
          ..color = const Color(0x553D8BFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round;
        for (var y = top + 40; y < bottom; y += 58) {
          final x0 = rnd.nextDouble() * size.width;
          final p = Path()..moveTo(x0, y);
          for (var i = 0; i < 3; i++) {
            p.quadraticBezierTo(x0 + i * 16 + 8, y - 6, x0 + (i + 1) * 16, y);
          }
          canvas.drawPath(p, wave);
        }
      case Scenery.space:
        final twinkle = Paint()..color = const Color(0x664B50C8);
        for (var y = top + 10; y < bottom; y += 22) {
          canvas.drawCircle(
            Offset(rnd.nextDouble() * size.width, y + rnd.nextDouble() * 14),
            1.2 + rnd.nextDouble() * 1.4,
            twinkle,
          );
        }
      case Scenery.carnival || Scenery.candy:
        const colors = [Toy.tomato, Toy.yellow, Toy.blue, Toy.mint, Toy.lilac];
        for (var y = top + 14; y < bottom; y += 26) {
          canvas.save();
          canvas.translate(
            rnd.nextDouble() * size.width,
            y + rnd.nextDouble() * 12,
          );
          canvas.rotate(rnd.nextDouble() * math.pi);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-4, -1.6, 8, 3.2),
              const Radius.circular(1.6),
            ),
            Paint()
              ..color = colors[rnd.nextInt(colors.length)].withValues(
                alpha: 0.45,
              ),
          );
          canvas.restore();
        }
      case Scenery.meadow:
        final speck = Paint()..color = const Color(0x554CC06B);
        for (var y = top + 12; y < bottom; y += 24) {
          final o = Offset(rnd.nextDouble() * size.width, y);
          canvas.drawLine(o, o + const Offset(-2, -6), speck..strokeWidth = 2);
          canvas.drawLine(o, o + const Offset(2, -7), speck);
        }
      default:
        break;
    }
  }

  static double _segmentDistance(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(
      0.0,
      1.0,
    );
    return (p - (a + ab * t)).distance;
  }

  @override
  bool shouldRepaint(JourneySceneryPainter old) =>
      old.count != count ||
      old.reached != reached ||
      old.worlds.length != worlds.length;
}
