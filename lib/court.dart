import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'floors.dart';
import 'model.dart';
import 'names.dart';

const surfaces = [
  [0xffe1eee5, 0xffc7dfd1, 0xff7fa18f],
  [0xfff8ead6, 0xffefd7b5, 0xffb9966d],
  [0xffe2ecf6, 0xffcadcf0, 0xff849fbb],
  [0xffeee8f5, 0xffdfd1ed, 0xffa993c3],
  [0xfff6e5e4, 0xfff0cccb, 0xffc78d8c],
  [0xffdceff0, 0xffc3e1e3, 0xff74a3a6],
];
const navy = Color(0xff192e32),
    blue = Color(0xff2059bc),
    red = Color(0xffc33e37),
    orange = Color(0xfffc8b2f),
    white = Color(0xffffffff);
const surround = Color(0xff72bde8);
const zero = Offset.zero;

class CourtView {
  final Size size;
  final bool full, preview;

  /// Meters of room around the court, for someone who throws the ball in.
  final double air;
  static const roomy = 1.1;
  CourtView(this.size, this.full, {this.preview = false, this.air = 0});
  bool get wide => full && size.width > size.height;
  double get h => full
      ? 29.4
      : preview
      ? 11.2
      : 15.4;
  double get scale => math.min(
    size.width / ((wide ? h : 16.4) + air),
    size.height / ((wide ? 16.4 : h) + air),
  );
  Offset get center => Offset(7.5, h / 2 - .7);
  void apply(Canvas c) {
    c.translate(size.width / 2, size.height / 2);
    c.scale(scale);
    if (wide) c.rotate(-math.pi / 2);
    c.translate(-center.dx, -center.dy);
  }

  Offset local(Offset p) {
    final q = (p - size.center(zero)) / scale;
    return center + (wide ? Offset(-q.dy, q.dx) : q);
  }

  /// Where a point of the court is on the picture: the reverse of [local].
  Offset screen(Offset p) {
    final d = p - center;
    return size.center(zero) + (wide ? Offset(d.dy, -d.dx) : d) * scale;
  }
}

Paint stroke(Color color, double w) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;
Paint fill(Color color) => Paint()..color = color;

/// A line drawn by hand. Its rim keeps every color readable on every floor.
void scrawl(Canvas c, List<Offset> points, Color color, double width) {
  final rim = color.computeLuminance() > .5
      ? const Color(0x99000000)
      : const Color(0xb3ffffff);
  if (points.length == 1) {
    c
      ..drawCircle(points.single, width * .9, fill(rim))
      ..drawCircle(points.single, width * .65, fill(color));
    return;
  }
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (var i = 1; i < points.length - 1; i++) {
    final mid = (points[i] + points[i + 1]) / 2;
    path.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
  }
  path.lineTo(points.last.dx, points.last.dy);
  c
    ..drawPath(path, stroke(rim, width * 1.5))
    ..drawPath(path, stroke(color, width));
}

/// A zone, an arrow or a text on the court. [show] fades it in and out. A text
/// stays upright where the court lies on its side.
void highlight(
  Canvas c,
  Highlight h, {
  double show = 1,
  bool wide = false,
  double? turn,
  bool mono = false,
}) {
  if (show <= 0) return;
  final base = mono ? const Color(0xff39453f) : Color(h.color);
  final strength = mono ? math.min(h.strength, .16) : h.strength;
  Color ink(double alpha) => base.withValues(alpha: alpha * show);
  void words(Offset at, double size, Color color, double room) {
    final rim = color.computeLuminance() > .5 ? const Color(0xff101714) : white;
    TextPainter text(Paint? line) => TextPainter(
      text: TextSpan(
        text: h.text,
        style: TextStyle(
          fontFamily: 'Figtree',
          fontSize: 60,
          height: 1.1,
          fontWeight: FontWeight.w800,
          foreground: line ?? (Paint()..color = color),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: math.max(120, room / size * 60));
    final top = text(null);
    final back = text(stroke(rim.withValues(alpha: color.a * .85), 9));
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn ?? (wide ? math.pi / 2 : 0));
    c.scale(size / 60);
    final from = Offset(-top.width / 2, -top.height / 2);
    back.paint(c, from);
    top.paint(c, from);
    c.restore();
    top.dispose();
    back.dispose();
  }

  switch (h.kind) {
    case 'Zone':
      final edge = stroke(ink(math.min(1, strength + .4)), .07);
      final r = h.area;
      if (h.oval) {
        c
          ..drawOval(r, fill(ink(strength)))
          ..drawOval(r, edge);
      } else {
        final round = RRect.fromRectAndRadius(r, const Radius.circular(.22));
        c
          ..drawRRect(round, fill(ink(strength)))
          ..drawRRect(round, edge);
      }
      if (h.text.isNotEmpty) {
        words(r.center, .52 * h.size, ink(1), (wide ? r.height : r.width) - .2);
      }
    case 'Arrow':
      final way = h.b - h.a, long = way.distance;
      if (long < .05) return;
      final w = .2 * h.size, head = math.min(long * .6, w * 3.1);
      c.save();
      c.translate(h.a.dx, h.a.dy);
      c.rotate(way.direction);
      // One shape, so that a see-through arrow has no darker seams.
      c.drawPath(
        Path()
          ..moveTo(0, -w * .32)
          ..lineTo(long - head, -w / 2)
          ..lineTo(long - head, -w * 1.35)
          ..lineTo(long, 0)
          ..lineTo(long - head, w * 1.35)
          ..lineTo(long - head, w / 2)
          ..lineTo(0, w * .32)
          ..close(),
        fill(ink(math.max(strength, mono ? .5 : 0))),
      );
      c.restore();
    default:
      words(h.a, .62 * h.size, ink(math.max(.25, h.strength)), 9);
  }
}

/// The floor that [h] needs, with its words turned to any side.
Rect spread(Highlight h) {
  final words = h.kind == 'Arrow' ? 0 : h.text.length;
  return h.area.inflate(
    .1 + math.max(math.min(4.6, .19 * h.size * words), .4 * h.size),
  );
}

/// Whether [q] is on [h].
bool touches(Highlight h, Offset q) => switch (h.kind) {
  'Zone' => h.area.contains(q),
  'Arrow' => () {
    final d = h.b - h.a, l = d.distanceSquared;
    if (l == 0) return false;
    final to = q - h.a;
    final t = ((to.dx * d.dx + to.dy * d.dy) / l).clamp(0.0, 1.0);
    return (h.a + d * t - q).distance < math.max(.35, .25 * h.size);
  }(),
  _ =>
    (q.dy - h.a.dy).abs() < .5 * h.size &&
        (q.dx - h.a.dx).abs() < math.max(.5, .19 * h.size * h.text.length),
};

/// Lays a picture over the court without stretching it. The wood keeps its real
/// size, so half a court shows half the boards. A picture covers the shown
/// court, turned so its long side follows the long side of a full court.
void lay(Canvas c, Ground g, String name, bool full) {
  final area = Rect.fromLTWH(-.7, -.7, 16.4, full ? 29.4 : 15.4);
  final image = g.image, size = Size(image.width * 1.0, image.height * 1.0);
  c.save();
  c.clipRect(area.inflate(30));
  final pen = Paint()..filterQuality = FilterQuality.medium;
  final ours = Floors.boards.containsKey(name);
  if (ours) {
    c.drawImageRect(
      image,
      zero & size,
      const Rect.fromLTWH(-.7, -.7, 16.4, 29.4),
      pen,
    );
  } else {
    c.translate(area.center.dx, area.center.dy);
    final turned = full && size.aspectRatio > 1;
    if (turned) c.rotate(math.pi / 2);
    final target = turned ? area.size.flipped : area.size;
    final k = math.max(target.width / size.width, target.height / size.height);
    c.drawImageRect(
      image,
      zero & size,
      Rect.fromCenter(
        center: zero,
        width: size.width * k,
        height: size.height * k,
      ),
      pen,
    );
  }
  c.restore();
  // Pull busy pictures towards their own average, so the diagram stands out.
  c.drawPaint(fill(g.average.withValues(alpha: ours ? .18 : .38)));
}

/// What the court is shown on: a screen in the look of the play, a screen in
/// bright sunlight, or paper.
enum Finish { look, sunny, paper }

void floor(
  Canvas c,
  Look look,
  bool full,
  bool dark, {
  bool hoops = true,
  Finish finish = Finish.look,
}) {
  final colors = surfaces[look.tone];
  var ground = Floors.all[look.floor];
  // Championship colors: maple, blue lanes and surround, white lines.
  final fiba = ground != null && look.floor == Floors.fiba;
  if (finish != Finish.look) ground = null;
  Color shade(int n) => finish == Finish.paper
      // Quiet lines, so that the arrows stand out on any printer.
      ? const [white, Color(0xfff1f3f2), Color(0xff8b9791)][n]
      : finish == Finish.sunny
      ? const [white, Color(0xffe9eeeb), Color(0xff2c3833)][n]
      : dark
      ? Color.alphaBlend(
          Color(colors[n]).withValues(alpha: [.19, .32, .88][n]),
          const Color(0xff0d1914),
        )
      : Color(colors[n]);
  c.drawPaint(fill(ground?.average ?? shade(0)));
  if (ground != null) lay(c, ground, look.floor, full);
  if (fiba) {
    final inside = Rect.fromLTRB(0, 0, 15, full ? 28 : 60);
    c.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(inside.inflate(40))
        ..addRect(inside),
      fill(surround),
    );
  }
  final tape = ground == null
      ? shade(2)
      : fiba
      ? white
      : ground.pale
      ? navy.withValues(alpha: .6)
      : white.withValues(alpha: ground.deep ? .7 : .92);
  final paint = ground == null
      ? shade(1)
      : fiba
      ? const Color(0xff0a86cf)
      : (ground.deep ? white : navy).withValues(alpha: .16);
  final pen = stroke(tape, finish == Finish.sunny ? .08 : .05)
    ..strokeCap = StrokeCap.butt;
  void line(double x, double y, double x2, double y2) =>
      c.drawLine(Offset(x, y), Offset(x2, y2), pen);
  void arc(double y, double r, bool top) => c.drawArc(
    Rect.fromCircle(center: Offset(7.5, y), radius: r),
    top ? math.pi : 0,
    math.pi,
    false,
    pen,
  );
  void half() {
    line(-.025, -.025, 15.025, -.025);
    line(-.025, -.05, -.025, 14);
    line(15.025, -.05, 15.025, 14);
    const key = Rect.fromLTRB(5.075, 0, 9.925, 5.775);
    c.drawRect(key, fill(paint));
    c.drawRect(key, pen);
    line(.925, 0, .925, 2.988);
    line(14.075, 0, 14.075, 2.988);
    final angle = math.acos(6.575 / 6.725);
    c.drawArc(
      Rect.fromCircle(center: const Offset(7.5, 1.575), radius: 6.725),
      angle,
      math.pi - 2 * angle,
      false,
      pen,
    );
    arc(5.775, 1.775, false);
    arc(1.575, 1.275, false);
    for (final x in [6.225, 8.775]) {
      line(x, 1.2, x, 1.575);
    }
    for (final y in [1.775, 2.625, 3.025, 3.875, 4.725]) {
      line(4.95, y, 5.075, y);
      line(9.925, y, 10.05, y);
    }
    // The neutral zones are solid blocks.
    for (final x in [4.95, 9.95]) {
      c.drawRect(Rect.fromLTRB(x, 2.6, x + .1, 3.05), fill(tape));
    }
    line(-.2, 8.3, 0, 8.3);
    line(15, 8.3, 15.2, 8.3);
    if (!hoops) return;
    final board = stroke(
      ground == null
          ? (dark ? white : navy)
          : (ground.pale && !fiba ? navy : white),
      .085,
    );
    c.drawLine(const Offset(6.6, 1.175), const Offset(8.4, 1.175), board);
    c.drawLine(const Offset(7.5, 1.2), const Offset(7.5, 1.35), board);
    c.drawCircle(
      const Offset(7.5, 1.575),
      .23,
      stroke(const Color(0xffd86821), .074),
    );
  }

  half();
  if (full) {
    c.save();
    c.translate(15, 28);
    c.rotate(math.pi);
    half();
    c.restore();
  }
  for (final y in [
    0.0,
    9.0,
    if (full) ...[19.0, 28.0],
  ]) {
    line(-.05, y, -.7, y);
  }
  line(-.2, 14, 15.2, 14);
  arc(14, 1.775, true);
  if (full) arc(14, 1.775, false);
}

// Stop a pass at the edge of the receiver, so its arrow is never covered.
double clearance(Track r, Offset? receiver) {
  if (receiver == null) return 0;
  double back = 0;
  while (back < r.length - .3 &&
      (r.at(1 - back / r.length) - receiver).distance < .66) {
    back += .03;
  }
  return back;
}

void drawAction(
  Canvas c,
  String kind,
  Track r,
  Color color, {
  double trim = 0,
  double weight = 0,
  Color? halo,
}) {
  if (r.length < .01) return;
  final end = math.max(.02, r.length - trim);
  Offset at(double s) => r.at(s / r.length);
  // On a picture, a soft rim keeps the line clear of whatever lies below.
  if (halo != null) {
    drawAction(c, kind, r, halo.withValues(alpha: .5), trim: trim, weight: .13);
  }
  final pen = stroke(color, .092 + weight);
  if (kind == 'Pass' || kind == 'Shot') {
    for (double s = 0; s < end; s += .26) {
      c.drawLine(at(s), at(math.min(end, s + .07)), pen);
    }
  } else {
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    final n = math.max(2, (end / .04).round());
    // A whole number of waves that settles into the arrow at either end.
    final body = math.max(0.0, end - .75), waves = (body / .5).round();
    for (int i = 1; i <= n; i++) {
      final s = end * i / n;
      var p = at(s);
      if (kind == 'Dribble' && waves > 0) {
        final w = (s - .3) / body;
        if (w > 0 && w < 1) {
          final d = at(s + .16) - at(s - .16);
          final swell = math.min(1.0, math.min(w, 1 - w) * body / .25);
          p += Offset.fromDirection(
            d.direction + math.pi / 2,
            math.sin(w * waves * 2 * math.pi) * .13 * swell,
          );
        }
      }
      path.lineTo(p.dx, p.dy);
    }
    c.drawPath(path, pen);
  }
  final b = at(end);
  c.save();
  c.translate(b.dx, b.dy);
  c.rotate((b - at(end - .09)).direction);
  pen.strokeWidth = .125 + weight;
  if (kind == 'Screen') {
    c.drawLine(
      const Offset(0, -.4),
      const Offset(0, .4),
      pen..strokeWidth = .18 + weight,
    );
  } else if (kind == 'Handoff') {
    for (final x in [-.24, .24]) {
      c.drawLine(Offset(x, -.24), Offset(-x, .24), pen);
    }
  } else {
    c.drawPath(
      Path()
        ..moveTo(-.34, -.21)
        ..lineTo(0, 0)
        ..lineTo(-.34, .21),
      pen,
    );
  }
  c.restore();
}

void ball(Canvas c, Offset p, {bool mono = false}) {
  c.save();
  c.translate(p.dx, p.dy);
  final pen = stroke(mono ? navy : const Color(0xff5e300c), mono ? .045 : .03);
  c.drawCircle(zero, .26, fill(mono ? white : orange));
  c.drawCircle(zero, .26, pen);
  for (int i = 0; i < 2; i++) {
    c.drawLine(const Offset(-.26, 0), const Offset(.26, 0), pen);
    c.drawPath(
      Path()
        ..moveTo(-.19, -.18)
        ..quadraticBezierTo(0, 0, -.19, .18),
      pen,
    );
    c.rotate(math.pi);
  }
  c.drawLine(const Offset(0, -.26), const Offset(0, .26), pen);
  c.restore();
}

void token(
  Canvas c,
  Piece p,
  Offset pos, {
  bool wide = false,
  bool selected = false,
  bool arms = true,
  bool mono = false,
  double? bearing,
  double armWave = 0,
  String shirt = '',
}) {
  c.save();
  c.translate(pos.dx, pos.dy);
  final defense = p.kind == 'Defense',
      color = mono
          ? navy
          : p.fill == null
          ? (defense ? red : blue)
          : Color(p.fill!);
  if (selected) c.drawCircle(zero, .78, stroke(const Color(0xff0b9a79), .09));
  if (p.kind == 'Cone') {
    final path = Path()
      ..moveTo(-.4, .4)
      ..lineTo(0, -.48)
      ..lineTo(.4, .4)
      ..close();
    c.drawPath(path, fill(mono ? white : orange));
    c.drawPath(path, stroke(navy, .045));
    c.drawLine(
      const Offset(-.16, 0),
      const Offset(.16, 0),
      stroke(mono ? navy : white, .13),
    );
  } else if (p.kind == 'Marker') {
    c.drawCircle(
      zero,
      .35,
      fill(mono ? const Color(0xffd0d5d2) : const Color(0xffffc34f)),
    );
    c.drawCircle(zero, .35, stroke(navy, .05));
  } else {
    final shape = Path();
    if (p.shape == 'Square') {
      shape.addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-.47, -.47, .47, .47),
          const Radius.circular(.12),
        ),
      );
    } else if (p.shape == 'Diamond') {
      shape.moveTo(0, -.64);
      shape.lineTo(.64, 0);
      shape.lineTo(0, .64);
      shape.lineTo(-.64, 0);
      shape.close();
    } else {
      shape.addOval(Rect.fromCircle(center: zero, radius: .49));
    }
    final hollow = mono && !defense;
    c.drawPath(shape, fill(hollow ? white : color));
    c.drawPath(shape, stroke(hollow ? navy : white, hollow ? .075 : .05));
    if (arms && p.kind != 'Coach') {
      c.save();
      c.rotate(bearing ?? p.bearing);
      for (final x in [-1.0, 1.0]) {
        c.drawPath(
          Path()
            ..moveTo(x * .74 - armWave * .06, -.45 - x * armWave * .19)
            ..quadraticBezierTo(x * .8, .15, x * .45, .18),
          stroke(color, .105),
        );
      }
      c.restore();
    }
    if (wide) c.rotate(math.pi / 2);
    final label = p.kind == 'Coach'
        ? 'C'
        : shirt.isEmpty
        ? numberOf(p)
        : shirt;
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'Figtree',
          fontSize: 55,
          fontWeight: p.style == 'Regular' ? FontWeight.w400 : FontWeight.w800,
          fontStyle: p.style == 'Italic' ? FontStyle.italic : FontStyle.normal,
          color: mono
              ? (hollow ? navy : white)
              : p.ink == null
              ? white
              : Color(p.ink!),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    c.scale(math.min(.01, .78 / text.width));
    text.paint(c, Offset(-text.width / 2, -text.height / 2));
    text.dispose();
  }
  c.restore();
}

/// What stands on the shirt of [p]: the number of the play, or the player's
/// own where the coach wants that.
String shirtOf(Play play, Piece p) {
  final own = play.names[numberOf(p)]?.number ?? '';
  return own.isEmpty ? numberOf(p) : own;
}

/// The name of a player on a small plate, hanging from [at] or standing on it,
/// moved sideways where it would leave [within].
void nameTag(
  Canvas c,
  String name,
  Offset at,
  double font, {
  bool above = false,
  Color edge = navy,
  Rect? within,
}) {
  final text = TextPainter(
    text: TextSpan(
      text: name,
      style: TextStyle(
        fontFamily: 'Figtree',
        // Laid out large, since tiny text is spaced badly.
        fontSize: 40,
        height: 1.15,
        fontWeight: FontWeight.w700,
        color: navy,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: 330);
  c.save();
  final half = (text.width + 32) * font / 80;
  final x = within == null || within.width < 2 * half
      ? at.dx
      : at.dx.clamp(within.left + half, within.right - half);
  c.translate(x, at.dy);
  c.scale(font / 40);
  final box = Rect.fromLTWH(
    -text.width / 2 - 13,
    above ? -text.height - 6 : 0,
    text.width + 26,
    text.height + 6,
  );
  final plate = RRect.fromRectAndRadius(box, const Radius.circular(14));
  c.drawRRect(plate, fill(white.withValues(alpha: .95)));
  c.drawRRect(plate, stroke(edge, 3));
  text.paint(c, box.topLeft + const Offset(13, 3));
  text.dispose();
  c.restore();
}

// Where someone faces: the handle that turns them sits here.

Offset facing(Piece p, [double reach = 1.2]) {
  return p.pos + ahead(p.bearing) * reach;
}

// The floor only changes with the play's look, so it keeps its own layer.
class Floor extends CustomPainter {
  final Look look;
  final bool full, preview, dark;
  final Finish finish;
  final double air;
  Floor(
    Look look,
    this.full,
    this.preview,
    this.dark, {
    this.finish = Finish.look,
    this.air = 0,
  }) : look = look.copy(),
       super(repaint: Floors.all);
  @override
  void paint(Canvas c, Size size) {
    c.clipRect(zero & size);
    CourtView(size, full, preview: preview, air: air).apply(c);
    floor(c, look, full, dark, finish: finish);
  }

  @override
  bool shouldRepaint(Floor old) =>
      old.finish != finish ||
      old.air != air ||
      old.look.tone != look.tone ||
      old.look.floor != look.floor ||
      old.full != full ||
      old.preview != preview ||
      old.dark != dark;
}

Widget diagram(Board b, {Finish finish = Finish.look}) => Stack(
  fit: StackFit.expand,
  children: [
    RepaintBoundary(
      child: CustomPaint(
        painter: Floor(
          b.play.look,
          b.play.full,
          b.preview,
          b.dark,
          finish: finish,
        ),
      ),
    ),
    RepaintBoundary(child: CustomPaint(painter: b)),
  ],
);

class Board extends CustomPainter {
  final Play play;
  final TransitionPlan plan;
  final double time;
  // Read at paint time, so dragging and playback repaint without a rebuild.
  final (TransitionPlan, double) Function()? live;
  final bool preview, dark, playing;

  /// For a black and white printer: attackers white, defenders black.
  final bool mono;
  final double air;
  final Object? selection;

  /// Whether the names of the players show. Small cards have no room.
  final bool names;

  /// Several things chosen together, and the area being drawn to choose them.
  final Set<Object> group;
  final Rect? Function()? band;
  Board(
    this.play,
    this.plan, {
    this.time = 0,
    this.preview = false,
    this.dark = false,
    this.playing = false,
    this.mono = false,
    this.air = 0,
    bool? names,
    this.selection,
    this.group = const {},
    this.band,
    this.live,
    Listenable? repaint,
  }) : names = names ?? !preview,
       super(repaint: Listenable.merge([repaint, Floors.all, Names.all]));
  @override
  void paint(Canvas c, Size size) {
    final (plan, time) = live?.call() ?? (this.plan, this.time);
    final v = CourtView(size, play.full, preview: preview, air: air),
        s = plan.stage;
    c.save();
    c.clipRect(zero & size);
    v.apply(c);
    // On a picture the ink follows the floor, elsewhere it follows the theme.
    final ground = mono ? null : Floors.all[play.look.floor];
    final bright = ground == null ? dark : ground.deep;
    final rim = ground == null ? null : (bright ? navy : white);
    for (final h in s.highlights) {
      highlight(
        c,
        h,
        show: playing ? plan.shows(h, time) : 1,
        wide: v.wide,
        mono: mono,
      );
      if (group.contains(h)) {
        c.drawRect(h.area.inflate(.2), stroke(const Color(0xff0b9a79), .06));
      }
    }
    if (!playing) {
      for (final l in s.lines) {
        drawAction(
          c,
          l.kind,
          plan.paths[l]!,
          selection == l || group.contains(l)
              ? blue
              : bright
              ? white
              : navy,
          halo: rim,
          trim: l.kind == 'Shot'
              ? 0.33
              : clearance(plan.paths[l]!, s.find(l.to)?.pos),
        );
        if (plan.rebounds[l] case final off?) {
          // Crossed out at the rim, and where the ball goes from there.
          final pen = stroke(bright ? white : navy, .1);
          final hoop = l.points.last;
          for (final k in const [-1.0, 1.0]) {
            c.drawLine(
              hoop + Offset(-.26, -.26 * k),
              hoop + Offset(.26, .26 * k),
              pen,
            );
          }
          drawAction(
            c,
            'Pass',
            off,
            (bright ? white : navy).withValues(alpha: .65),
            halo: rim,
            trim: clearance(off, s.find(l.rebound)?.pos),
          );
        }
        if (l.bounce)
          c.drawCircle(
            plan.paths[l]!.at(bouncePoint),
            .18,
            stroke(bright ? white : navy, .068),
          );
        if (plan.layups.containsKey(l)) {
          final path = plan.paths[l]!;
          for (final u in [.48, .63]) {
            final d = path.at(u + .02) - path.at(u - .02);
            c.save();
            c.translate(path.at(u).dx, path.at(u).dy);
            c.rotate(d.direction);
            c.drawOval(
              Rect.fromCenter(
                center: Offset(0, u < .5 ? -.14 : .14),
                width: .27,
                height: .12,
              ),
              fill(bright ? white : navy),
            );
            c.restore();
          }
        }
      }
    }
    if (names && play.names.isNotEmpty) _names(c, v, plan, time);
    for (final p in s.items) {
      token(
        c,
        p,
        plan.tracks[p.id]!.at(time),
        wide: v.wide,
        selected: selection == p || group.contains(p),
        arms: play.look.arms(p.kind),
        mono: mono,
        armWave: p.activeArms
            ? (playing ? plan.armWave(p.id, time, 1) : .8)
            : 0,
        // Attackers' arms follow their run. Defenders face as the coach set.
        bearing: playing && p.kind == 'Attack'
            ? plan.bearing(p.id, time)
            : null,
        shirt: turns(p) && play.names.isNotEmpty ? shirtOf(play, p) : '',
      );
    }
    final b = plan.ball(time);
    if (b != null) {
      for (final f in plan.transfers) {
        if (!playing || !f.bounce || time < f.start || time > f.end) continue;
        final d = ((time - f.start) / (f.end - f.start) - bouncePoint).abs();
        if (d < .13)
          c.drawCircle(
            f.path.at(bouncePoint),
            .31 + d * 2,
            stroke((bright ? white : navy).withValues(alpha: 1 - d / .13), .06),
          );
      }
      if (selection == 'ball' || group.contains('ball'))
        c.drawCircle(b, .42, stroke(blue, .07));
      ball(c, b, mono: mono);
    }
    if (!playing && !preview) {
      if (selection case final Piece p when turns(p)) {
        final h = facing(p);
        c.drawLine(facing(p, .8), h, stroke(blue, .05));
        c.drawCircle(h, .2, fill(white));
        c.drawCircle(h, .2, stroke(blue, .07));
      }
      if (selection case final Highlight h) {
        if (h.kind == 'Text') {
          c.drawCircle(h.a, .12, fill(blue.withValues(alpha: .6)));
        }
        for (final at in h.handles) {
          c.drawCircle(at, .19, fill(white));
          c.drawCircle(at, .19, stroke(blue, .07));
        }
      }
      final l = s.draft ?? (selection is Line ? selection as Line : null);
      if (l != null) {
        final r = plan.paths[l] ?? Track.line(l.points, l.straight);
        if (l == s.draft) drawAction(c, l.kind, r, blue, halo: rim);
        for (int i = 0; i < l.points.length; i++) {
          if (l.straight && i != 0 && i != l.points.length - 1) continue;
          final p = i == 0
              ? r.at(0)
              : i == l.points.length - 1
              ? r.at(1)
              : l.points[i];
          c.drawCircle(p, .19, fill(white));
          c.drawCircle(p, .19, stroke(blue, .07));
        }
      }
    }
    if (band?.call() case final area?) {
      c
        ..drawRect(area, fill(blue.withValues(alpha: .12)))
        ..drawRect(area, stroke(blue, .05));
    }
    for (final line in s.ink) {
      scrawl(
        c,
        line.points,
        mono ? const Color(0xff000000) : Color(line.color),
        .11,
      );
    }
    c.restore();
  }

  /// The names lie under every circle, so that no number is ever covered.
  /// Each takes the freer side of its player, and glides to the other one
  /// while the slide runs when that is better at its end.
  void _names(Canvas c, CourtView v, TransitionPlan plan, double time) {
    // Readable however far the court is away.
    final font = (10.5 / v.scale).clamp(.36, .62);
    final all = [
      for (final p in plan.stage.items)
        if (turns(p))
          if (play.names[numberOf(p)]?.name case final name?)
            if (name.isNotEmpty) (p, name),
    ];
    Offset seen(Offset o) => v.wide ? Offset(o.dy, -o.dx) : o;
    final page = Rect.fromCenter(
      center: seen(v.center),
      width: v.size.width / v.scale,
      height: v.size.height / v.scale,
    );
    List<double> sides(double at) {
      final people = [
        for (final p in plan.stage.items) seen(plan.tracks[p.id]!.at(at)),
      ];
      final taken = <Rect>[];
      return [
        for (final (p, name) in all)
          () {
            final own = seen(plan.tracks[p.id]!.at(at));
            Rect plate(double side) => Rect.fromCenter(
              center: own + Offset(0, side * (.6 + font * .6)),
              width: math.min(name.length * .56 + .6, 9) * font,
              height: font * 1.2,
            );
            double cost(Rect r) {
              // Cut off is worse than anything.
              var sum = math.max(
                0.0,
                math.max(r.bottom - page.bottom, page.top - r.top) * 9,
              );
              for (final o in people) {
                if (o == own) continue;
                final x = r.intersect(Rect.fromCircle(center: o, radius: .5));
                if (x.width > 0 && x.height > 0) sum += x.width * x.height;
              }
              for (final o in taken) {
                final x = r.intersect(o);
                if (x.width > 0 && x.height > 0) sum += x.width * x.height;
              }
              return sum;
            }

            final low = plate(1), high = plate(-1);
            final up = cost(high) < cost(low) - .02;
            taken.add(up ? high : low);
            return up ? -1.0 : 1.0;
          }(),
      ];
    }

    final from = sides(0), to = playing ? sides(1) : from;
    for (final (i, (p, name)) in all.indexed) {
      final at = plan.tracks[p.id]!.at(time);
      final side = from[i] + (to[i] - from[i]) * time * time * (3 - 2 * time);
      c.save();
      c.translate(at.dx, at.dy);
      if (v.wide) c.rotate(math.pi / 2);
      nameTag(
        c,
        name,
        Offset(0, side * (.6 + font * .6) - font * .6),
        font,
        within: page.shift(-seen(at)),
        edge: mono
            ? navy
            : p.fill == null
            ? (p.kind == 'Defense' ? red : blue)
            : Color(p.fill!),
      );
      c.restore();
    }
  }

  @override
  bool shouldRepaint(Board old) => true;
}
