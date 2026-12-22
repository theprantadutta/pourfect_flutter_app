/// The toy prop library: every little thing the scenery is made of.
///
/// Each prop is painted centred on a point, about 56dp across at scale 1, in
/// the Toybox manner: flat fills, a 2.5px ink outline, and a hard ink shadow
/// straight down. Nothing animates and nothing blurs. See `scenery.dart` for
/// where they go.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/ball_palette.dart';
import '../theme/toy.dart';
import 'ball.dart';
import 'toy_kit.dart' show starPath;

/// Every prop. Append only: scenery layouts are seeded by index.
enum Prop {
  // toys
  tube,
  stack,
  sparkles,
  pennant,
  gift,
  spill,
  cloud,
  // meadow
  flower,
  tulip,
  grass,
  mushroom,
  tree,
  bush,
  butterfly,
  ladybug,
  sun,
  // carnival
  note,
  balloon,
  kite,
  drum,
  bunting,
  tent,
  lollipop,
  // sea
  fish,
  whale,
  octopus,
  crab,
  starfish,
  seaweed,
  shell,
  bubbles,
  jellyfish,
  boat,
  turtle,
  // space
  star,
  moon,
  planet,
  rocket,
  comet,
  ufo,
  // winter
  snowman,
  pine,
  snowflake,
  // desert
  cactus,
  pyramid,
  // toy town
  duck,
  blocks,
  dice,
  heart,
  crown,
  cupcake,
}

/// Props that look like game balls. Kept off the playing screen, where a
/// stray ball in the background could be mistaken for part of the board.
const Set<Prop> kBallLikeProps = {Prop.tube, Prop.stack, Prop.spill};

// ---- palette ----------------------------------------------------------------

const _grass = Color(0xFF9BE15D);
const _leaf = Color(0xFF4CC06B);
const _bark = Color(0xFFB0773F);
const _sand = Color(0xFFF6D58E);
const _orange = Color(0xFFFF9A3D);
const _sea = Color(0xFF7FD8FF);
const _white = Color(0xFFFFFFFF);

const _brights = [
  Toy.tomato,
  Toy.yellow,
  Toy.blue,
  Toy.mint,
  Toy.pink,
  Toy.lilac,
  _orange,
  _sea,
];

Color _pick(int seed, [int shift = 0]) =>
    _brights[(seed * 5 + shift * 3).abs() % _brights.length];

// ---- drawing helpers --------------------------------------------------------

Paint _ink(double k, [double w = 2.5]) => Paint()
  ..color = Toy.ink
  ..style = PaintingStyle.stroke
  ..strokeWidth = w * k
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

/// A filled shape with an ink outline and a hard ink shadow under it.
void _toy(Canvas c, Path p, Color fill, double k, {double drop = 3}) {
  if (drop > 0) {
    c.drawPath(p.shift(Offset(0, drop * k)), Paint()..color = Toy.ink);
  }
  c.drawPath(p, Paint()..color = fill);
  c.drawPath(p, _ink(k));
}

/// The same, without the shadow: for parts laid over a shape that has one.
void _flat(Canvas c, Path p, Color fill, double k, [double w = 2.5]) {
  c.drawPath(p, Paint()..color = fill);
  c.drawPath(p, _ink(k, w));
}

/// A thick colored line with an ink edge: stems, tentacles, seaweed.
void _rope(Canvas c, Path p, Color color, double k, double w) {
  c.drawPath(p, _ink(k, w + 4));
  c.drawPath(
    p,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
}

Path _circle(Offset o, double r) =>
    Path()..addOval(Rect.fromCircle(center: o, radius: r));

Path _oval(Offset o, double w, double h) =>
    Path()..addOval(Rect.fromCenter(center: o, width: w, height: h));

Path _rrect(Rect r, double radius) =>
    Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)));

Path _union(List<Path> parts) =>
    parts.reduce((a, b) => Path.combine(PathOperation.union, a, b));

void _dot(Canvas c, Offset o, double r, [Color color = Toy.ink]) =>
    c.drawCircle(o, r, Paint()..color = color);

void _line(Canvas c, Offset a, Offset b, double k, [double w = 2.5]) =>
    c.drawLine(a, b, _ink(k, w));

void _smile(Canvas c, Offset o, double k, [double w = 6]) => c.drawArc(
  Rect.fromCenter(center: o, width: w * k, height: w * 0.8 * k),
  0.3,
  math.pi - 0.6,
  false,
  _ink(k, 2),
);

void _ball(Canvas c, Offset o, double r, int id) {
  final style = kBallPalette[id % 6];
  drawToyBall(
    c,
    Rect.fromCircle(center: o, radius: r),
    color: Color(0xFF000000 | style.rgb),
    glyph: style.glyph,
    glyphInk: Color(0xFF000000 | style.glyphInk),
    drop: true,
  );
}

// ---- the props --------------------------------------------------------------

/// Paints [prop] centred on [o]. [k] 1 is about 56dp across. [seed] varies
/// colors and facing, so two of the same prop are rarely twins.
void paintProp(Canvas c, Prop prop, Offset o, {double k = 1, int seed = 0}) {
  final flip = seed.isOdd ? -1.0 : 1.0;
  Offset p(double x, double y) => o + Offset(x * k, y * k);
  switch (prop) {
    // -- toys --
    case Prop.tube:
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(0.2 * flip);
      _tubeAt(c, k, seed);
      c.restore();
    case Prop.stack:
      final r = 10 * k;
      _ball(c, p(-10, 9), r, seed);
      _ball(c, p(10, 9), r, seed + 2);
      _ball(c, p(0, -8.5), r, seed + 4);
    case Prop.sparkles:
      _sparkle(c, p(-10, 6), 11 * k, Toy.yellow);
      _sparkle(c, p(13, -10), 7 * k, Toy.pink);
      _sparkle(c, p(14, 14), 5 * k, Toy.mint);
    case Prop.pennant:
      final base = p(-6, 24);
      _toy(c, _oval(base, 26 * k, 9 * k), Toy.track, k, drop: 2);
      _line(c, base, base - Offset(0, 48 * k), k, 3);
      final top = base - Offset(0, 46 * k);
      _toy(
        c,
        Path()
          ..moveTo(top.dx + 1.5 * k, top.dy)
          ..lineTo(top.dx + 28 * k, top.dy + 8 * k)
          ..lineTo(top.dx + 1.5 * k, top.dy + 17 * k)
          ..close(),
        _pick(seed),
        k,
        drop: 2,
      );
      _flat(c, _circle(top - Offset(0, 2 * k), 3 * k), Toy.yellow, k, 2);
    case Prop.gift:
      final color = _pick(seed, 1);
      final box = Rect.fromCenter(
        center: p(0, 6),
        width: 34 * k,
        height: 28 * k,
      );
      _toy(c, _rrect(box, 5 * k), color, k);
      final lid = Rect.fromCenter(
        center: Offset(o.dx, box.top - 2 * k),
        width: 40 * k,
        height: 10 * k,
      );
      _flat(c, _rrect(lid, 4 * k), color, k);
      final ribbon = Rect.fromLTRB(
        o.dx - 3.5 * k,
        lid.top,
        o.dx + 3.5 * k,
        box.bottom,
      );
      _flat(c, Path()..addRect(ribbon), Toy.yellow, k, 1.6);
      for (final s in const [-1.0, 1.0]) {
        _flat(
          c,
          _oval(Offset(o.dx + s * 7 * k, lid.top - 5 * k), 13 * k, 9 * k),
          Toy.yellow,
          k,
          2,
        );
      }
    case Prop.spill:
      c.save();
      c.translate(o.dx - 18 * k, o.dy);
      c.rotate(math.pi / 2 - 0.08);
      _tubeAt(c, k * 0.9, seed);
      c.restore();
      _ball(c, p(20, 8), 7.5 * k, seed);
      _ball(c, p(36, 11), 6.8 * k, seed + 2);
    case Prop.cloud:
      _toy(
        c,
        _union([
          _circle(p(-14, 4), 10 * k),
          _circle(p(0, -4), 14 * k),
          _circle(p(15, 4), 11 * k),
          _rrect(
            Rect.fromLTRB(o.dx - 22 * k, o.dy, o.dx + 24 * k, o.dy + 14 * k),
            7 * k,
          ),
        ]),
        _white,
        k,
        drop: 2.5,
      );

    // -- meadow --
    case Prop.flower:
      _rope(
        c,
        Path()
          ..moveTo(o.dx, o.dy + 24 * k)
          ..quadraticBezierTo(
            o.dx + 4 * k * flip,
            o.dy + 10 * k,
            o.dx,
            o.dy - 4 * k,
          ),
        _leaf,
        k,
        2.5,
      );
      _flat(c, _oval(p(7 * flip, 14), 12 * k, 6 * k), _leaf, k, 2);
      final petal = _pick(seed, 2);
      final centre = p(0, -8);
      final petals = <Path>[
        for (var i = 0; i < 5; i++)
          _circle(
            centre +
                Offset.fromDirection(i * math.pi * 2 / 5 - math.pi / 2, 8 * k),
            6.5 * k,
          ),
      ];
      _toy(c, _union(petals), petal, k, drop: 2);
      _flat(c, _circle(centre, 5 * k), Toy.yellow, k, 2);
    case Prop.tulip:
      _rope(
        c,
        Path()
          ..moveTo(o.dx, o.dy + 24 * k)
          ..lineTo(o.dx, o.dy - 2 * k),
        _leaf,
        k,
        2.5,
      );
      _flat(
        c,
        Path()
          ..moveTo(o.dx, o.dy + 20 * k)
          ..quadraticBezierTo(
            o.dx - 14 * k * flip,
            o.dy + 8 * k,
            o.dx - 10 * k * flip,
            o.dy - 2 * k,
          )
          ..quadraticBezierTo(
            o.dx - 6 * k * flip,
            o.dy + 10 * k,
            o.dx,
            o.dy + 20 * k,
          )
          ..close(),
        _leaf,
        k,
        2,
      );
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 10 * k, o.dy - 18 * k)
          ..lineTo(o.dx - 5 * k, o.dy - 11 * k)
          ..lineTo(o.dx, o.dy - 19 * k)
          ..lineTo(o.dx + 5 * k, o.dy - 11 * k)
          ..lineTo(o.dx + 10 * k, o.dy - 18 * k)
          ..quadraticBezierTo(o.dx + 11 * k, o.dy - 2 * k, o.dx, o.dy - 1 * k)
          ..quadraticBezierTo(
            o.dx - 11 * k,
            o.dy - 2 * k,
            o.dx - 10 * k,
            o.dy - 18 * k,
          )
          ..close(),
        _pick(seed, 4),
        k,
        drop: 2,
      );
    case Prop.grass:
      final blades = Path();
      for (final (x, h, lean) in const [
        (-10.0, 20.0, -6.0),
        (-2.0, 28.0, 2.0),
        (7.0, 22.0, 7.0),
        (14.0, 14.0, 9.0),
      ]) {
        blades
          ..moveTo(o.dx + (x - 4) * k, o.dy + 14 * k)
          ..quadraticBezierTo(
            o.dx + x * k,
            o.dy + (14 - h * 0.6) * k,
            o.dx + (x + lean) * k,
            o.dy + (14 - h) * k,
          )
          ..quadraticBezierTo(
            o.dx + (x + 2) * k,
            o.dy + (14 - h * 0.5) * k,
            o.dx + (x + 4) * k,
            o.dy + 14 * k,
          )
          ..close();
      }
      _toy(c, blades, _grass, k, drop: 2);
    case Prop.mushroom:
      _toy(
        c,
        _rrect(
          Rect.fromCenter(center: p(0, 12), width: 14 * k, height: 20 * k),
          6 * k,
        ),
        const Color(0xFFFFF3DF),
        k,
      );
      final cap = Path()
        ..moveTo(o.dx - 22 * k, o.dy + 2 * k)
        ..quadraticBezierTo(o.dx - 22 * k, o.dy - 22 * k, o.dx, o.dy - 22 * k)
        ..quadraticBezierTo(
          o.dx + 22 * k,
          o.dy - 22 * k,
          o.dx + 22 * k,
          o.dy + 2 * k,
        )
        ..close();
      _toy(c, cap, seed.isEven ? Toy.tomato : Toy.lilac, k);
      for (final (x, y, r) in const [
        (-10.0, -8.0, 3.5),
        (4.0, -14.0, 3.0),
        (12.0, -4.0, 3.2),
      ]) {
        _dot(c, p(x, y), r * k, _white);
      }
    case Prop.tree:
      _toy(
        c,
        _rrect(
          Rect.fromCenter(center: p(0, 16), width: 10 * k, height: 22 * k),
          3 * k,
        ),
        _bark,
        k,
      );
      _toy(
        c,
        _union([
          _circle(p(-10, -4), 12 * k),
          _circle(p(10, -4), 12 * k),
          _circle(p(0, -16), 14 * k),
          _circle(p(0, 2), 11 * k),
        ]),
        seed.isEven ? _leaf : _grass,
        k,
      );
      _dot(c, p(-6, -12), 2.6 * k, Toy.tomato);
      _dot(c, p(8, -2), 2.6 * k, Toy.tomato);
    case Prop.bush:
      _toy(
        c,
        _union([
          _circle(p(-12, 6), 10 * k),
          _circle(p(0, -2), 13 * k),
          _circle(p(13, 6), 10 * k),
          _rrect(
            Rect.fromLTRB(
              o.dx - 20 * k,
              o.dy + 4 * k,
              o.dx + 21 * k,
              o.dy + 16 * k,
            ),
            6 * k,
          ),
        ]),
        _leaf,
        k,
      );
      for (final (x, y) in const [(-8.0, 2.0), (4.0, -6.0), (10.0, 8.0)]) {
        _flat(c, _circle(p(x, y), 3 * k), _pick(seed, 3), k, 1.5);
      }
    case Prop.butterfly:
      final wing = _pick(seed, 5);
      for (final s in const [-1.0, 1.0]) {
        _toy(c, _oval(p(10 * s, -7), 18 * k, 20 * k), wing, k, drop: 2);
        _toy(c, _oval(p(8 * s, 8), 12 * k, 13 * k), Toy.yellow, k, drop: 2);
        _dot(c, p(10 * s, -8), 3 * k, _white);
      }
      _toy(c, _oval(p(0, 0), 6 * k, 26 * k), Toy.ink, k, drop: 0);
      _line(c, p(-1, -12), p(-6, -20), k, 1.8);
      _line(c, p(1, -12), p(6, -20), k, 1.8);
    case Prop.ladybug:
      _toy(c, _circle(p(0, -12), 7 * k), Toy.ink, k);
      _toy(c, _oval(p(0, 2), 30 * k, 28 * k), Toy.tomato, k);
      _line(c, p(0, -11), p(0, 15), k, 2);
      for (final (x, y) in const [
        (-7.0, -3.0),
        (7.0, -2.0),
        (-6.0, 8.0),
        (6.0, 9.0),
      ]) {
        _dot(c, p(x, y), 3 * k);
      }
    case Prop.sun:
      final rays = Path();
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        final tip = o + Offset.fromDirection(a, 25 * k);
        final l = o + Offset.fromDirection(a - 0.2, 15 * k);
        final r = o + Offset.fromDirection(a + 0.2, 15 * k);
        rays
          ..moveTo(l.dx, l.dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(r.dx, r.dy)
          ..close();
      }
      _toy(c, rays, _orange, k, drop: 2);
      _toy(c, _circle(o, 15 * k), Toy.yellow, k, drop: 0);
      _dot(c, p(-5, -3), 2 * k);
      _dot(c, p(5, -3), 2 * k);
      _smile(c, p(0, 3), k, 9);

    // -- carnival --
    case Prop.note:
      final head = _oval(p(-6, 14), 16 * k, 12 * k);
      _toy(c, head, _pick(seed, 1), k);
      _line(c, p(1.5, 13), p(1.5, -20), k, 3);
      _rope(
        c,
        Path()
          ..moveTo(o.dx + 1.5 * k, o.dy - 20 * k)
          ..quadraticBezierTo(
            o.dx + 14 * k,
            o.dy - 12 * k,
            o.dx + 12 * k,
            o.dy,
          ),
        Toy.ink,
        k,
        2,
      );
    case Prop.balloon:
      _rope(
        c,
        Path()
          ..moveTo(o.dx, o.dy + 10 * k)
          ..quadraticBezierTo(
            o.dx + 6 * k * flip,
            o.dy + 18 * k,
            o.dx,
            o.dy + 28 * k,
          ),
        Toy.ink,
        k,
        0.5,
      );
      _toy(c, _oval(p(0, -8), 26 * k, 32 * k), _pick(seed, 2), k, drop: 2);
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 4 * k, o.dy + 12 * k)
          ..lineTo(o.dx + 4 * k, o.dy + 12 * k)
          ..lineTo(o.dx, o.dy + 7 * k)
          ..close(),
        _pick(seed, 2),
        k,
        drop: 0,
      );
      _dot(c, p(-6, -16), 3 * k, _white);
    case Prop.kite:
      _rope(
        c,
        Path()
          ..moveTo(o.dx, o.dy + 14 * k)
          ..cubicTo(
            o.dx - 12 * k,
            o.dy + 20 * k,
            o.dx + 10 * k,
            o.dy + 22 * k,
            o.dx - 4 * k,
            o.dy + 30 * k,
          ),
        Toy.ink,
        k,
        0.5,
      );
      for (final y in const [20.0, 27.0]) {
        _flat(
          c,
          Path()
            ..moveTo(o.dx - 4 * k, o.dy + y * k)
            ..lineTo(o.dx + 3 * k, o.dy + (y - 4) * k)
            ..lineTo(o.dx + 3 * k, o.dy + (y + 4) * k)
            ..close(),
          Toy.yellow,
          k,
          1.5,
        );
      }
      final kite = Path()
        ..moveTo(o.dx, o.dy - 24 * k)
        ..lineTo(o.dx + 16 * k, o.dy - 6 * k)
        ..lineTo(o.dx, o.dy + 14 * k)
        ..lineTo(o.dx - 16 * k, o.dy - 6 * k)
        ..close();
      _toy(c, kite, _pick(seed, 3), k);
      _line(c, p(0, -24), p(0, 14), k, 1.8);
      _line(c, p(-16, -6), p(16, -6), k, 1.8);
    case Prop.drum:
      final body = Rect.fromLTRB(
        o.dx - 18 * k,
        o.dy - 8 * k,
        o.dx + 18 * k,
        o.dy + 14 * k,
      );
      _toy(
        c,
        Path()
          ..addRect(body)
          ..addOval(
            Rect.fromLTRB(
              body.left,
              body.bottom - 6 * k,
              body.right,
              body.bottom + 6 * k,
            ),
          ),
        Toy.tomato,
        k,
      );
      final zig = Path()..moveTo(body.left, body.top + 4 * k);
      for (var i = 1; i <= 6; i++) {
        zig.lineTo(
          body.left + i * 6 * k,
          i.isOdd ? body.bottom - 2 * k : body.top + 4 * k,
        );
      }
      c.drawPath(zig, _ink(k, 2));
      _flat(c, _oval(Offset(o.dx, body.top), 36 * k, 12 * k), _white, k);
      _line(c, p(-6, -26), p(4, -12), k, 3);
      _dot(c, p(-6, -26), 3 * k, Toy.yellow);
    case Prop.bunting:
      final line = Path()
        ..moveTo(o.dx - 26 * k, o.dy - 12 * k)
        ..quadraticBezierTo(o.dx, o.dy + 2 * k, o.dx + 26 * k, o.dy - 12 * k);
      c.drawPath(line, _ink(k, 2));
      for (var i = 0; i < 4; i++) {
        final t = (i + 0.5) / 4;
        final x = -26 + 52 * t;
        final y = -12 + 14 * 4 * t * (1 - t) * 1.0 - 2;
        _toy(
          c,
          Path()
            ..moveTo(o.dx + (x - 6) * k, o.dy + y * k)
            ..lineTo(o.dx + (x + 6) * k, o.dy + y * k)
            ..lineTo(o.dx + x * k, o.dy + (y + 14) * k)
            ..close(),
          _pick(seed, i),
          k,
          drop: 2,
        );
      }
    case Prop.tent:
      final body = Rect.fromLTRB(
        o.dx - 20 * k,
        o.dy,
        o.dx + 20 * k,
        o.dy + 20 * k,
      );
      _toy(c, Path()..addRect(body), _white, k);
      for (var i = 0; i < 4; i++) {
        if (i.isEven) {
          _flat(
            c,
            Path()..addRect(
              Rect.fromLTWH(
                body.left + i * 10 * k,
                body.top,
                10 * k,
                body.height,
              ),
            ),
            Toy.tomato,
            k,
            1.5,
          );
        }
      }
      _flat(
        c,
        Path()
          ..moveTo(o.dx - 5 * k, body.bottom)
          ..quadraticBezierTo(o.dx, o.dy + 6 * k, o.dx + 5 * k, body.bottom)
          ..close(),
        Toy.ink,
        k,
        1,
      );
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 24 * k, o.dy + 2 * k)
          ..lineTo(o.dx, o.dy - 20 * k)
          ..lineTo(o.dx + 24 * k, o.dy + 2 * k)
          ..close(),
        Toy.tomato,
        k,
        drop: 0,
      );
      _line(c, p(0, -20), p(0, -30), k, 2);
      _flat(
        c,
        Path()
          ..moveTo(o.dx, o.dy - 30 * k)
          ..lineTo(o.dx + 11 * k, o.dy - 27 * k)
          ..lineTo(o.dx, o.dy - 24 * k)
          ..close(),
        Toy.yellow,
        k,
        1.6,
      );
    case Prop.lollipop:
      _rope(
        c,
        Path()
          ..moveTo(o.dx, o.dy + 28 * k)
          ..lineTo(o.dx, o.dy),
        _white,
        k,
        3,
      );
      _toy(c, _circle(p(0, -8), 16 * k), _pick(seed, 4), k);
      final swirl = Path()..moveTo(o.dx, o.dy - 8 * k);
      for (var a = 0.0; a < math.pi * 4; a += 0.3) {
        final r = a / (math.pi * 4) * 13 * k;
        swirl.lineTo(o.dx + math.cos(a) * r, o.dy - 8 * k + math.sin(a) * r);
      }
      c.drawPath(
        swirl,
        Paint()
          ..color = _white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * k
          ..strokeCap = StrokeCap.round,
      );

    // -- sea --
    case Prop.fish:
      c.save();
      c.translate(o.dx, o.dy);
      c.scale(flip, 1);
      final color = _pick(seed, 1);
      _toy(
        c,
        Path()
          ..moveTo(12 * k, 0)
          ..lineTo(26 * k, -11 * k)
          ..lineTo(24 * k, 11 * k)
          ..close(),
        color,
        k,
        drop: 2,
      );
      _toy(c, _oval(Offset(-2 * k, 0), 32 * k, 22 * k), color, k, drop: 2);
      _flat(
        c,
        Path()
          ..moveTo(-4 * k, -10 * k)
          ..quadraticBezierTo(2 * k, -18 * k, 8 * k, -9 * k)
          ..close(),
        Toy.yellow,
        k,
        2,
      );
      _line(c, Offset(4 * k, -6 * k), Offset(4 * k, 6 * k), k, 1.8);
      _dot(c, Offset(-10 * k, -2 * k), 2.6 * k);
      c.restore();
    case Prop.whale:
      c.save();
      c.translate(o.dx, o.dy);
      c.scale(flip, 1);
      const blue = Color(0xFF5B8DEF);
      _toy(
        c,
        Path()
          ..moveTo(18 * k, 4 * k)
          ..quadraticBezierTo(28 * k, -2 * k, 30 * k, -12 * k)
          ..quadraticBezierTo(24 * k, -6 * k, 20 * k, -8 * k)
          ..quadraticBezierTo(16 * k, -14 * k, 12 * k, -14 * k)
          ..quadraticBezierTo(18 * k, -6 * k, 14 * k, 2 * k)
          ..close(),
        blue,
        k,
        drop: 2,
      );
      final body = Path()
        ..moveTo(-24 * k, 2 * k)
        ..quadraticBezierTo(-24 * k, -16 * k, -4 * k, -16 * k)
        ..quadraticBezierTo(18 * k, -16 * k, 20 * k, 4 * k)
        ..quadraticBezierTo(14 * k, 14 * k, -6 * k, 14 * k)
        ..quadraticBezierTo(-24 * k, 14 * k, -24 * k, 2 * k)
        ..close();
      _toy(c, body, blue, k);
      _flat(
        c,
        Path()
          ..moveTo(-22 * k, 6 * k)
          ..quadraticBezierTo(-2 * k, 18 * k, 18 * k, 6 * k)
          ..quadraticBezierTo(-4 * k, 10 * k, -22 * k, 6 * k),
        _sea,
        k,
        1.6,
      );
      _dot(c, Offset(-14 * k, -4 * k), 2.6 * k);
      for (final a in const [-0.5, 0.0, 0.5]) {
        _line(
          c,
          Offset(-6 * k, -18 * k),
          Offset(-6 * k + math.sin(a) * 12 * k, -18 * k - math.cos(a) * 10 * k),
          k,
          2,
        );
      }
      c.restore();
    case Prop.octopus:
      final color = seed.isEven ? Toy.lilac : Toy.pink;
      for (var i = 0; i < 4; i++) {
        final x = -12.0 + i * 8;
        _rope(
          c,
          Path()
            ..moveTo(o.dx + x * k, o.dy + 2 * k)
            ..cubicTo(
              o.dx + (x - 6) * k,
              o.dy + 12 * k,
              o.dx + (x + 6) * k,
              o.dy + 18 * k,
              o.dx + (x + (i < 2 ? -6 : 6)) * k,
              o.dy + 24 * k,
            ),
          color,
          k,
          4.5,
        );
      }
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 18 * k, o.dy + 6 * k)
          ..quadraticBezierTo(o.dx - 20 * k, o.dy - 24 * k, o.dx, o.dy - 24 * k)
          ..quadraticBezierTo(
            o.dx + 20 * k,
            o.dy - 24 * k,
            o.dx + 18 * k,
            o.dy + 6 * k,
          )
          ..close(),
        color,
        k,
      );
      _dot(c, p(-6, -8), 3.5 * k, _white);
      _dot(c, p(6, -8), 3.5 * k, _white);
      _dot(c, p(-6, -7), 1.8 * k);
      _dot(c, p(6, -7), 1.8 * k);
      _smile(c, p(0, -1), k, 7);
    case Prop.crab:
      const shell = Color(0xFFFF6B4A);
      for (final s in const [-1.0, 1.0]) {
        for (var i = 0; i < 3; i++) {
          _line(c, p(12 * s, 4.0 + i * 4), p(22 * s, 8.0 + i * 5), k, 2.2);
        }
        _line(c, p(10 * s, -4), p(18 * s, -14), k, 2.4);
        _toy(
          c,
          Path()
            ..addOval(Rect.fromCircle(center: p(20 * s, -18), radius: 7 * k)),
          shell,
          k,
          drop: 2,
        );
        _line(c, p(20 * s, -18), p(26 * s, -24), k, 2);
        _line(c, p(-4 * s, -8), p(-4 * s, -16), k, 2);
        _flat(c, _circle(p(-4 * s, -17), 3 * k), _white, k, 1.6);
      }
      _toy(c, _oval(p(0, 4), 32 * k, 22 * k), shell, k);
      _smile(c, p(0, 5), k, 8);
    case Prop.starfish:
      _toy(c, starPath(o, 20 * k), _orange, k, drop: 2);
      for (var i = 0; i < 5; i++) {
        _dot(
          c,
          o + Offset.fromDirection(i * math.pi * 2 / 5 - math.pi / 2, 9 * k),
          1.8 * k,
          Toy.yellow,
        );
      }
    case Prop.seaweed:
      for (final (x, h, col) in [
        (-8.0, 40.0, _leaf),
        (2.0, 48.0, _grass),
        (11.0, 32.0, _leaf),
      ]) {
        final path = Path()..moveTo(o.dx + x * k, o.dy + 22 * k);
        for (var i = 1; i <= 4; i++) {
          path.quadraticBezierTo(
            o.dx + (x + (i.isOdd ? 7 : -7)) * k,
            o.dy + (22 - h * (i - 0.5) / 4) * k,
            o.dx + x * k,
            o.dy + (22 - h * i / 4) * k,
          );
        }
        _rope(c, path, col, k, 4.5);
      }
    case Prop.shell:
      final fan = Path()
        ..moveTo(o.dx, o.dy + 16 * k)
        ..lineTo(o.dx - 20 * k, o.dy - 2 * k)
        ..quadraticBezierTo(o.dx - 18 * k, o.dy - 20 * k, o.dx, o.dy - 20 * k)
        ..quadraticBezierTo(
          o.dx + 18 * k,
          o.dy - 20 * k,
          o.dx + 20 * k,
          o.dy - 2 * k,
        )
        ..close();
      _toy(c, fan, seed.isEven ? const Color(0xFFFFC7D9) : _sand, k);
      for (final x in const [-12.0, -6.0, 0.0, 6.0, 12.0]) {
        _line(c, p(0, 14), p(x, -16), k, 1.6);
      }
    case Prop.bubbles:
      for (final (x, y, r) in const [
        (-8.0, 10.0, 9.0),
        (8.0, -4.0, 7.0),
        (-2.0, -16.0, 5.0),
        (12.0, 14.0, 4.0),
      ]) {
        _flat(c, _circle(p(x, y), r * k), const Color(0xFFE6F7FF), k, 2);
        _dot(c, p(x - r * 0.35, y - r * 0.35), r * 0.25 * k, _white);
      }
    case Prop.jellyfish:
      final color = seed.isEven ? const Color(0xFFFFA8D2) : Toy.lilac;
      for (var i = 0; i < 4; i++) {
        final x = -10.0 + i * 6.5;
        final path = Path()..moveTo(o.dx + x * k, o.dy);
        for (var j = 1; j <= 3; j++) {
          path.quadraticBezierTo(
            o.dx + (x + (j.isOdd ? 4 : -4)) * k,
            o.dy + (j * 7 - 3.5) * k,
            o.dx + x * k,
            o.dy + j * 7 * k,
          );
        }
        c.drawPath(path, _ink(k, 2.2));
      }
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 18 * k, o.dy + 2 * k)
          ..quadraticBezierTo(o.dx - 18 * k, o.dy - 22 * k, o.dx, o.dy - 22 * k)
          ..quadraticBezierTo(
            o.dx + 18 * k,
            o.dy - 22 * k,
            o.dx + 18 * k,
            o.dy + 2 * k,
          )
          ..close(),
        color,
        k,
      );
      _dot(c, p(-5, -8), 2 * k);
      _dot(c, p(5, -8), 2 * k);
    case Prop.boat:
      _line(c, p(0, 8), p(0, -26), k, 2.6);
      _toy(
        c,
        Path()
          ..moveTo(o.dx + 2 * k, o.dy - 24 * k)
          ..lineTo(o.dx + 20 * k, o.dy + 4 * k)
          ..lineTo(o.dx + 2 * k, o.dy + 4 * k)
          ..close(),
        _white,
        k,
        drop: 2,
      );
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 2 * k, o.dy - 18 * k)
          ..lineTo(o.dx - 2 * k, o.dy + 4 * k)
          ..lineTo(o.dx - 14 * k, o.dy + 4 * k)
          ..close(),
        Toy.yellow,
        k,
        drop: 2,
      );
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 24 * k, o.dy + 7 * k)
          ..lineTo(o.dx + 24 * k, o.dy + 7 * k)
          ..lineTo(o.dx + 16 * k, o.dy + 18 * k)
          ..lineTo(o.dx - 16 * k, o.dy + 18 * k)
          ..close(),
        _pick(seed),
        k,
      );
      _waves(c, p(0, 24), k);
    case Prop.turtle:
      for (final (x, y) in const [
        (-14.0, 10.0),
        (14.0, 10.0),
        (-12.0, -6.0),
        (12.0, -6.0),
      ]) {
        _toy(c, _oval(p(x, y), 11 * k, 9 * k), _grass, k, drop: 2);
      }
      _toy(c, _circle(p(22 * flip, 2), 7 * k), _grass, k, drop: 2);
      _dot(c, p(24 * flip, 0), 1.8 * k);
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 20 * k, o.dy + 8 * k)
          ..quadraticBezierTo(o.dx - 20 * k, o.dy - 16 * k, o.dx, o.dy - 16 * k)
          ..quadraticBezierTo(
            o.dx + 20 * k,
            o.dy - 16 * k,
            o.dx + 20 * k,
            o.dy + 8 * k,
          )
          ..close(),
        _leaf,
        k,
      );
      final hex = Path();
      for (var i = 0; i < 6; i++) {
        final pt = p(0, -4) + Offset.fromDirection(i * math.pi / 3, 6 * k);
        i == 0 ? hex.moveTo(pt.dx, pt.dy) : hex.lineTo(pt.dx, pt.dy);
      }
      hex.close();
      _flat(c, hex, _grass, k, 1.6);

    // -- space --
    case Prop.star:
      _toy(c, starPath(o, 18 * k), Toy.yellow, k, drop: 2);
      _dot(c, p(-4, -1), 1.6 * k);
      _dot(c, p(4, -1), 1.6 * k);
    case Prop.moon:
      final moon = Path.combine(
        PathOperation.difference,
        _circle(o, 18 * k),
        _circle(p(9 * flip, -6), 15 * k),
      );
      _toy(c, moon, const Color(0xFFFFE08A), k, drop: 2);
    case Prop.planet:
      final color = _pick(seed, 5);
      final ring = Rect.fromCenter(center: o, width: 52 * k, height: 14 * k);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(-0.3 * flip);
      c.translate(-o.dx, -o.dy);
      c.drawOval(ring, _ink(k, 6));
      c.drawOval(
        ring,
        Paint()
          ..color = Toy.yellow
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * k,
      );
      _toy(c, _circle(o, 15 * k), color, k, drop: 0);
      _dot(c, p(-5, -5), 3 * k, _white.withValues(alpha: 0.6));
      c.drawArc(ring, 0.15, math.pi - 0.3, false, _ink(k, 6));
      c.drawArc(
        ring,
        0.15,
        math.pi - 0.3,
        false,
        Paint()
          ..color = Toy.yellow
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * k,
      );
      c.restore();
    case Prop.rocket:
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(0.35 * flip);
      _toy(
        c,
        Path()
          ..moveTo(-5 * k, 18 * k)
          ..lineTo(0, 30 * k)
          ..lineTo(5 * k, 18 * k)
          ..close(),
        _orange,
        k,
        drop: 0,
      );
      for (final s in const [-1.0, 1.0]) {
        _toy(
          c,
          Path()
            ..moveTo(8 * s * k, 4 * k)
            ..lineTo(16 * s * k, 18 * k)
            ..lineTo(6 * s * k, 16 * k)
            ..close(),
          Toy.tomato,
          k,
          drop: 2,
        );
      }
      _toy(
        c,
        Path()
          ..moveTo(0, -26 * k)
          ..quadraticBezierTo(12 * k, -14 * k, 9 * k, 18 * k)
          ..lineTo(-9 * k, 18 * k)
          ..quadraticBezierTo(-12 * k, -14 * k, 0, -26 * k)
          ..close(),
        _white,
        k,
      );
      _flat(c, _circle(Offset(0, -4 * k), 5.5 * k), Toy.blue, k, 2);
      c.restore();
    case Prop.comet:
      for (var i = 0; i < 3; i++) {
        _line(
          c,
          p(4.0 - i * 4, 4.0 + i * 4),
          p(-22.0 - i * 2, 22.0 + i * 2),
          k,
          2.2,
        );
      }
      _toy(c, starPath(p(8, -8), 13 * k), Toy.yellow, k, drop: 2);
    case Prop.ufo:
      _flat(
        c,
        Path()
          ..moveTo(o.dx - 10 * k, o.dy)
          ..quadraticBezierTo(o.dx - 10 * k, o.dy - 16 * k, o.dx, o.dy - 16 * k)
          ..quadraticBezierTo(o.dx + 10 * k, o.dy - 16 * k, o.dx + 10 * k, o.dy)
          ..close(),
        const Color(0xFFBDEBFF),
        k,
      );
      _toy(c, _oval(p(0, 2), 50 * k, 14 * k), Toy.lilac, k);
      for (final x in const [-14.0, 0.0, 14.0]) {
        _flat(c, _circle(p(x, 3), 2.5 * k), Toy.yellow, k, 1.4);
      }

    // -- winter --
    case Prop.snowman:
      _toy(c, _circle(p(0, 12), 14 * k), _white, k);
      _toy(c, _circle(p(0, -8), 10 * k), _white, k, drop: 0);
      _flat(
        c,
        Path()..addRect(
          Rect.fromLTRB(
            o.dx - 7 * k,
            o.dy - 30 * k,
            o.dx + 7 * k,
            o.dy - 18 * k,
          ),
        ),
        Toy.ink,
        k,
      );
      _line(c, p(-11, -18), p(11, -18), k, 3);
      _flat(
        c,
        Path()
          ..moveTo(o.dx, o.dy - 8 * k)
          ..lineTo(o.dx + 10 * k * flip, o.dy - 6 * k)
          ..lineTo(o.dx, o.dy - 5 * k)
          ..close(),
        _orange,
        k,
        1.4,
      );
      _dot(c, p(-4, -11), 1.8 * k);
      _dot(c, p(4, -11), 1.8 * k);
      _dot(c, p(0, 8), 2 * k);
      _dot(c, p(0, 15), 2 * k);
      _rope(
        c,
        Path()
          ..moveTo(o.dx - 9 * k, o.dy + 1 * k)
          ..lineTo(o.dx + 9 * k, o.dy + 1 * k),
        Toy.tomato,
        k,
        3,
      );
    case Prop.pine:
      _toy(
        c,
        Path()..addRect(
          Rect.fromCenter(center: p(0, 22), width: 8 * k, height: 10 * k),
        ),
        _bark,
        k,
        drop: 2,
      );
      for (final (y, w) in const [(16.0, 34.0), (2.0, 28.0), (-12.0, 20.0)]) {
        _toy(
          c,
          Path()
            ..moveTo(o.dx - w / 2 * k, o.dy + y * k)
            ..lineTo(o.dx, o.dy + (y - 18) * k)
            ..lineTo(o.dx + w / 2 * k, o.dy + y * k)
            ..close(),
          _leaf,
          k,
          drop: 2,
        );
      }
      _toy(c, starPath(p(0, -30), 5 * k), Toy.yellow, k, drop: 0);
    case Prop.snowflake:
      for (var i = 0; i < 3; i++) {
        final a = i * math.pi / 3;
        final d = Offset.fromDirection(a, 16 * k);
        final arm = Path()
          ..moveTo(o.dx - d.dx, o.dy - d.dy)
          ..lineTo(o.dx + d.dx, o.dy + d.dy);
        for (final s in const [-1.0, 1.0]) {
          final m = o + d * 0.6 * s;
          final b1 = Offset.fromDirection(a + 0.7 * s, 5 * k);
          final b2 = Offset.fromDirection(a - 0.7 * s, 5 * k);
          arm
            ..moveTo(m.dx, m.dy)
            ..lineTo(m.dx + b1.dx * s, m.dy + b1.dy * s)
            ..moveTo(m.dx, m.dy)
            ..lineTo(m.dx + b2.dx * s, m.dy + b2.dy * s);
        }
        _rope(c, arm, _white, k, 2.2);
      }

    // -- desert --
    case Prop.cactus:
      _rope(
        c,
        Path()
          ..moveTo(o.dx - 7 * k, o.dy + 2 * k)
          ..lineTo(o.dx - 14 * k, o.dy + 2 * k)
          ..lineTo(o.dx - 14 * k, o.dy - 10 * k),
        _leaf,
        k,
        7,
      );
      _rope(
        c,
        Path()
          ..moveTo(o.dx + 7 * k, o.dy + 8 * k)
          ..lineTo(o.dx + 14 * k, o.dy + 8 * k)
          ..lineTo(o.dx + 14 * k, o.dy - 2 * k),
        _leaf,
        k,
        7,
      );
      _toy(
        c,
        _rrect(
          Rect.fromCenter(center: p(0, 0), width: 15 * k, height: 44 * k),
          7.5 * k,
        ),
        _leaf,
        k,
        drop: 0,
      );
      _toy(
        c,
        _rrect(
          Rect.fromCenter(center: p(0, 24), width: 24 * k, height: 10 * k),
          3 * k,
        ),
        Toy.tomato,
        k,
      );
      _flat(c, _circle(p(0, -23), 4 * k), Toy.pink, k, 1.6);
    case Prop.pyramid:
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 26 * k, o.dy + 16 * k)
          ..lineTo(o.dx, o.dy - 20 * k)
          ..lineTo(o.dx + 26 * k, o.dy + 16 * k)
          ..close(),
        _sand,
        k,
      );
      for (final y in const [-6.0, 4.0]) {
        final w = (y + 20) / 36 * 26;
        _line(c, p(-w, y), p(w, y), k, 1.6);
      }
      _flat(
        c,
        Path()
          ..moveTo(o.dx, o.dy - 20 * k)
          ..lineTo(o.dx + 26 * k, o.dy + 16 * k)
          ..lineTo(o.dx + 6 * k, o.dy + 16 * k)
          ..close(),
        const Color(0xFFE8B95C),
        k,
        2,
      );

    // -- toy town --
    case Prop.duck:
      c.save();
      c.translate(o.dx, o.dy);
      c.scale(flip, 1);
      _toy(
        c,
        Path()
          ..moveTo(-22 * k, 0)
          ..quadraticBezierTo(-24 * k, -8 * k, -16 * k, -6 * k)
          ..quadraticBezierTo(0, 2 * k, 14 * k, -2 * k)
          ..quadraticBezierTo(22 * k, 14 * k, 0, 16 * k)
          ..quadraticBezierTo(-20 * k, 16 * k, -22 * k, 0)
          ..close(),
        Toy.yellow,
        k,
      );
      _toy(c, _circle(Offset(8 * k, -12 * k), 10 * k), Toy.yellow, k, drop: 0);
      _flat(c, _oval(Offset(19 * k, -10 * k), 12 * k, 6 * k), _orange, k, 2);
      _dot(c, Offset(10 * k, -15 * k), 2 * k);
      _flat(
        c,
        _oval(Offset(-6 * k, 4 * k), 14 * k, 8 * k),
        const Color(0xFFFFD866),
        k,
        1.6,
      );
      c.restore();
    case Prop.blocks:
      _toy(
        c,
        _rrect(Rect.fromLTWH(o.dx - 22 * k, o.dy, 20 * k, 20 * k), 3 * k),
        _pick(seed),
        k,
      );
      _toy(
        c,
        _rrect(Rect.fromLTWH(o.dx + 2 * k, o.dy, 20 * k, 20 * k), 3 * k),
        _pick(seed, 1),
        k,
      );
      _toy(
        c,
        _rrect(
          Rect.fromLTWH(o.dx - 10 * k, o.dy - 20 * k, 20 * k, 20 * k),
          3 * k,
        ),
        _pick(seed, 2),
        k,
      );
      _dot(c, p(-12, 10), 3 * k, _white);
      c.drawRect(
        Rect.fromCenter(center: p(12, 10), width: 6 * k, height: 6 * k),
        Paint()..color = _white,
      );
      _flat(
        c,
        Path()
          ..moveTo(o.dx, o.dy - 14 * k)
          ..lineTo(o.dx + 4 * k, o.dy - 7 * k)
          ..lineTo(o.dx - 4 * k, o.dy - 7 * k)
          ..close(),
        _white,
        k,
        0.1,
      );
    case Prop.dice:
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(0.25 * flip);
      _toy(
        c,
        _rrect(
          Rect.fromCenter(center: Offset.zero, width: 30 * k, height: 30 * k),
          7 * k,
        ),
        _white,
        k,
      );
      final pips = (seed.abs() % 6) + 1;
      final spots = <Offset>[
        if (pips.isOdd) Offset.zero,
        if (pips >= 2) ...[const Offset(-8, -8), const Offset(8, 8)],
        if (pips >= 4) ...[const Offset(8, -8), const Offset(-8, 8)],
        if (pips == 6) ...[const Offset(-8, 0), const Offset(8, 0)],
      ];
      for (final s in spots) {
        _dot(c, s * k, 2.8 * k);
      }
      c.restore();
    case Prop.heart:
      final h = Path()
        ..moveTo(o.dx, o.dy + 16 * k)
        ..cubicTo(
          o.dx - 30 * k,
          o.dy - 4 * k,
          o.dx - 14 * k,
          o.dy - 26 * k,
          o.dx,
          o.dy - 10 * k,
        )
        ..cubicTo(
          o.dx + 14 * k,
          o.dy - 26 * k,
          o.dx + 30 * k,
          o.dy - 4 * k,
          o.dx,
          o.dy + 16 * k,
        )
        ..close();
      _toy(c, h, seed.isEven ? Toy.pink : Toy.tomato, k);
      _dot(c, p(-8, -8), 2.6 * k, _white);
    case Prop.crown:
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 22 * k, o.dy + 12 * k)
          ..lineTo(o.dx - 24 * k, o.dy - 12 * k)
          ..lineTo(o.dx - 11 * k, o.dy - 2 * k)
          ..lineTo(o.dx, o.dy - 18 * k)
          ..lineTo(o.dx + 11 * k, o.dy - 2 * k)
          ..lineTo(o.dx + 24 * k, o.dy - 12 * k)
          ..lineTo(o.dx + 22 * k, o.dy + 12 * k)
          ..close(),
        Toy.yellow,
        k,
      );
      _flat(c, _circle(p(0, 4), 4 * k), Toy.tomato, k, 1.6);
      _flat(c, _circle(p(-12, 6), 3 * k), Toy.blue, k, 1.6);
      _flat(c, _circle(p(12, 6), 3 * k), Toy.mint, k, 1.6);
    case Prop.cupcake:
      _toy(
        c,
        Path()
          ..moveTo(o.dx - 16 * k, o.dy)
          ..lineTo(o.dx + 16 * k, o.dy)
          ..lineTo(o.dx + 11 * k, o.dy + 20 * k)
          ..lineTo(o.dx - 11 * k, o.dy + 20 * k)
          ..close(),
        _pick(seed, 2),
        k,
      );
      for (final x in const [-7.0, 0.0, 7.0]) {
        _line(c, p(x * 1.1, 2), p(x * 0.8, 18), k, 1.6);
      }
      _toy(
        c,
        _union([
          _circle(p(-9, -4), 9 * k),
          _circle(p(9, -4), 9 * k),
          _circle(p(0, -12), 10 * k),
        ]),
        const Color(0xFFFFC7D9),
        k,
        drop: 0,
      );
      _flat(c, _circle(p(0, -24), 4.5 * k), Toy.tomato, k, 2);
      for (final (x, y, col) in [
        (-8.0, -6.0, Toy.blue),
        (6.0, -12.0, Toy.mint),
        (9.0, -2.0, Toy.yellow),
      ]) {
        _dot(c, p(x, y), 1.6 * k, col);
      }
  }
}

void _tubeAt(Canvas c, double k, int seed) {
  final rect = Rect.fromCenter(
    center: Offset.zero,
    width: 22 * k,
    height: 54 * k,
  );
  _toy(
    c,
    Path()..addRRect(
      RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(6 * k),
        topRight: Radius.circular(6 * k),
        bottomLeft: Radius.circular(11 * k),
        bottomRight: Radius.circular(11 * k),
      ),
    ),
    Toy.tubeFill,
    k,
  );
  final r = 8 * k;
  for (var i = 0; i < 3; i++) {
    _ball(
      c,
      Offset(0, rect.bottom - r - 3 * k - i * (2 * r + k)),
      r,
      seed + i * 2,
    );
  }
}

void _sparkle(Canvas c, Offset o, double r, Color color) {
  final p = Path()
    ..moveTo(o.dx, o.dy - r)
    ..quadraticBezierTo(o.dx + r * 0.18, o.dy - r * 0.18, o.dx + r, o.dy)
    ..quadraticBezierTo(o.dx + r * 0.18, o.dy + r * 0.18, o.dx, o.dy + r)
    ..quadraticBezierTo(o.dx - r * 0.18, o.dy + r * 0.18, o.dx - r, o.dy)
    ..quadraticBezierTo(o.dx - r * 0.18, o.dy - r * 0.18, o.dx, o.dy - r)
    ..close();
  c.drawPath(p, Paint()..color = color);
  c.drawPath(p, _ink(r / 11, 2.2));
}

void _waves(Canvas c, Offset o, double k) {
  final w = Path()..moveTo(o.dx - 26 * k, o.dy);
  for (var i = 0; i < 4; i++) {
    w.quadraticBezierTo(
      o.dx + (-26 + i * 13 + 6.5) * k,
      o.dy - 5 * k,
      o.dx + (-26 + (i + 1) * 13) * k,
      o.dy,
    );
  }
  _rope(c, w, _sea, k, 2.5);
}
