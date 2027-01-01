import 'dart:math';
import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math.dart' show Vector3;
import 'arena.dart' show StudyFrame, shoeColors;
import 'bench.dart';
import 'footwork.dart';
import 'language.dart';
import 'model.dart';
import 'closeup.dart';
import 'cover.dart';
export 'closeup.dart' show Orbit, Closeup;

const shoes = shoeColors;

class Studio extends Closeup {
  final Exercise move;
  final Orbit orbit;
  final Language language;
  double _framing = 1;
  FloorView? fixed;
  // A narrow viewer may have pulled back to keep the feet in frame.
  // Bake that offset into the current camera before changing to widescreen.
  Orbit recordingView() => orbit.copy()..zoom = orbit.zoom / _framing;
  Studio(
    this.move,
    this.orbit, {
    super.speed,
    this.language = Language.english,
    super.dark,
  });
  @override
  Orbit get view => orbit;
  @override
  double get length => move.duration;
  @override
  (double, Orbit) get shot => suggestedCover(move);
  @override
  (Offset, double) get site => (origin, 6);
  @override
  Play get cast {
    final play = Play('Footwork', look: Look(uniforms: true, floor: 'wood'));
    play.slides.first.items = [
      Piece('Attack', origin, key: 'lead', fill: 0xff185b61),
      Piece(
        'Defense',
        origin - const Offset(0, 1.3),
        key: 'mark',
        fill: 0xff794251,
      ),
    ];
    return play;
  }

  /// Where the lens stands at [t].
  FloorView camera(Size area, double t, Orbit orbit, StudyFrame frame) =>
      FloorView.at(move, orbit, area, frame);

  @override
  void paint(
    Canvas canvas,
    Size area,
    double t,
    double ratio, {
    Orbit? preview,
  }) {
    final orbit = preview ?? this.orbit;
    final study = Study(move, mirrored: orbit.mirrored);
    var frame = study.sample(t, defender: orbit.defender);
    final floor = preview == null && fixed?.area == area
        ? fixed!
        : camera(area, t, orbit, frame);
    if (preview == null) _framing = floor.framing;
    // Seen from the hoop, a made shot would drop right in front of the lens.
    if ((frame.hit, frame.ball) case (
      final hit?,
      final ball?,
    ) when t >= hit.time && (ball - floor.eye).length < 3.2) {
      frame = (players: frame.players, ball: null, spin: 0, hit: frame.hit);
    }
    lit(orbit).paint(
      canvas,
      area,
      t,
      (orbit.angle, orbit.tilt),
      pixelRatio: ratio,
      lens: lensAt(floor.eye, floor.target),
      study: frame,
    );
    if ((orbit.guides || orbit.footprints) && !Bench.without('guides')) {
      Bench.guides.start();
      canvas.save();
      canvas.clipRect(Offset.zero & area);
      drawSteps(
        canvas,
        study,
        t,
        floor.project,
        area,
        preview == null
            ? (area.shortestSide / 365).clamp(.78, 2.0)
            : area.height / 540,
        orbit,
        language,
      );
      canvas.restore();
      Bench.guides.stop();
    }
  }
}

/// The same lens projects guides and casts editor touches onto the parquet.
class FloorView extends Sight {
  final Vector3 target;
  final double framing;
  FloorView(Size area, Vector3 eye, this.target, this.framing)
    : super(lensAt(eye, target), area);
  factory FloorView.at(
    Exercise move,
    Orbit orbit,
    Size area,
    StudyFrame frame,
  ) {
    final feet = frame.players.first.foot;
    final mid = (feet[0].sole + feet[1].sole) * .5;
    final footFocus = ((orbit.zoom - 1.25) / 1.4).clamp(0.0, 1.0);
    final yaw = orbit.angle, tilt = orbit.tilt;

    // Keep floor markings still under short pivots. Ease into tracking
    // only when the feet travel outside the central area of the shot.
    Rect? bounds;
    for (final m in move.steps) {
      for (final s in m.feet) {
        final p = s.toe - ahead(s.angle * degree) * .15;
        final mark = Rect.fromPoints(p, p);
        bounds = bounds?.expandToInclude(mark) ?? mark;
      }
    }
    final centre = bounds!.center;
    final start =
        origin + Offset(orbit.mirrored ? -centre.dx : centre.dx, centre.dy);
    final span = max(bounds.width, bounds.height);
    final follow = ((span - 1.08) / .48).clamp(0.0, 1.0);
    final target = Vector3(
      mix(start.dx, mid.x, follow),
      1.14 - 1.02 * footFocus,
      mix(start.dy, mid.z, follow),
    );
    // Leave room for the nearer toe and its label at a low camera angle.
    target.add(Vector3(sin(yaw), 0, -cos(yaw)) * (.12 * footFocus * cos(tilt)));
    final base = max(4.45, 3.65 / area.aspectRatio);

    final distance = base / orbit.zoom;
    final eye =
        target +
        Vector3(sin(yaw) * cos(tilt), sin(tilt), -cos(yaw) * cos(tilt)) *
            distance;

    return FloorView(area, eye, target, base / 4.45);
  }
  // Steps are counted from the middle of the teaching spot.
  Offset project(Offset p) =>
      show(Vector3(origin.dx + p.dx, .012, origin.dy + p.dy));

  /// The place under a finger, or null in the sky.
  Offset? ground(Offset point) {
    final p = floor(point);
    return p == null ? null : p - origin;
  }
}

void drawSteps(
  Canvas c,
  Study study,
  double t,
  Offset Function(Offset) project,
  Size area,
  double scale,
  Orbit orbit,
  Language language,
) {
  final names = [language.tr('L'), language.tr('R')];
  final occupied = <Rect>[];
  final move = study.move, index = move.index(t);
  final current = study.moment(index),
      next = study.moment(min(index + 1, move.steps.length - 1));
  final u = study.progress(index, t);
  final feet = [for (int i = 0; i < 2; i++) study.foot(i, current, next, u)];
  final weight = !feet[0].planted
      ? 1.0
      : !feet[1].planted
      ? 0.0
      : mix(current.weight, next.weight, u * u * (3 - 2 * u));
  void badge(Offset p, String text, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Figtree',
          fontSize: 12 * scale,
          fontWeight: FontWeight.w800,
          color: const Color(0xffffffff),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final mx = min(area.width / 2, painter.width / 2 + 10 * scale),
        my = min(area.height / 2, 14 * scale);
    final request = p;
    p = Offset(
      p.dx.clamp(mx, area.width - mx),
      p.dy.clamp(my, area.height - my),
    );
    for (int k = 0; k < 4; k++) {
      final region = Rect.fromCenter(center: p, width: 2 * mx, height: 2 * my);
      if (!occupied.any((b) => b.overlaps(region))) break;
      p += Offset(0, p.dy > area.height / 2 ? -my * 2 : my * 2);
    }
    if ((p - request).distance > 8)
      c.drawLine(
        request,
        p,
        Paint()
          ..color = color
          ..strokeWidth = scale * 1.7,
      );
    final rect = Rect.fromCenter(
      center: p,
      width: painter.width + 14 * scale,
      height: 22 * scale,
    );
    occupied.add(rect);
    c.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(9 * scale)),
      Paint()..color = color,
    );
    painter.paint(c, p - Offset(painter.width / 2, painter.height / 2));
    painter.dispose();
  }

  final right = (weight * 100).round();
  if (orbit.guides)
    badge(
      Offset(75 * scale, area.height - 26 * scale),
      feet.every((f) => !f.planted)
          ? language.tr('Airborne')
          : '${names[0]} ${100 - right}%   ·   $right% ${names[1]}',
      const Color(0xe619302e),
    );

  const red = Color(0xffc9352b);
  Offset? mark;
  // A foot that goes a step too far is ringed until the ball is gone.
  final slip = travel(move);
  if (slip != null &&
      index >= slip.step &&
      !move.steps
          .sublist(slip.step, index + 1)
          .any((m) => m.hold == Hold.empty)) {
    final side = orbit.mirrored ? 1 - slip.foot : slip.foot;
    final shoe = study.moment(slip.step).feet[side];
    final centre = project(shoe.toe - ahead(shoe.angle * degree) * .13);
    c.drawOval(
      Rect.fromCenter(center: centre, width: 78 * scale, height: 46 * scale),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * scale
        ..color = red,
    );
    mark = centre;
  }

  final counts = [0, 0];
  int order = 0;
  for (int k = 0; k <= index; k++) {
    final m = study.moment(k);
    final prev = k > 0 ? study.moment(k - 1) : null;
    final zero = k == 0 || m.hold == Hold.gather;
    if (zero) order = 0;
    var contact = false;
    for (int side = 0; side < 2; side++) {
      if (!m.feet[side].lifted &&
          (prev == null ||
              prev.feet[side].lifted ||
              (m.feet[side].toe - prev.feet[side].toe).distance > .002)) {
        // A two-foot landing is one step, regardless of starting side.
        if (!zero && !contact) order++;
        contact = true;
        counts[side] = order;
      }
    }
  }
  for (int i = 0; i < 2; i++) {
    final a = current.feet[i], b = next.feet[i];
    final color = shoes[i], tag = names[i];
    final pen = Paint()
      ..strokeWidth = 2.2 * scale
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeCap = StrokeCap.round;
    void printAt(Shoe s, double opacity) {
      final f = ahead(s.angle * degree), r = ahead(s.angle * degree + pi / 2);
      final path = Path();
      for (int j = 0; j <= 32; j++) {
        final angle = j * pi / 16;
        final pt = project(
          s.toe -
              f * (.15 - .163 * cos(angle)) +
              r *
                  (.073 *
                      sin(angle) *
                      (1 +
                          .15 * cos(angle) -
                          .18 * exp(-pow((cos(angle) + .26) / .29, 2)))),
        );
        if (j == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      c.drawPath(path, Paint()..color = color.withValues(alpha: .21 * opacity));
      c.drawPath(path, pen..color = color.withValues(alpha: opacity));
    }

    final landing = !b.lifted && (a.lifted || (a.toe - b.toe).distance > .002);
    if (orbit.footprints) {
      if (!a.lifted) printAt(a, .86);
      if (landing) printAt(b, .68);
    }
    if (!orbit.guides) continue;
    final foot = feet[i];
    final toe =
        Offset(foot.sole.x, foot.sole.z) - origin + ahead(foot.yaw) * .15;
    final dot = project(toe);
    final pivot = a.contact == Contact.pivot || Study.turnsOnToe(a, b);
    final pressure = foot.planted ? (i == 0 ? 1 - weight : weight) : 0.0;
    final side = (i == 0 ? -1.0 : 1.0);
    final pivotAngle = Study.turnsOnToe(a, b)
        ? rotation(a.angle, b.angle)
        : 0.0;
    if (pivot && pivotAngle.abs() > .06) {
      final arc = Path();
      for (int j = 0; j <= 24; j++) {
        final p = project(
          toe - ahead(a.angle * degree + pivotAngle * j / 24) * .36,
        );
        if (j == 0) {
          arc.moveTo(p.dx, p.dy);
        } else {
          arc.lineTo(p.dx, p.dy);
        }
      }
      c.drawPath(arc, pen);
      final end = project(toe - ahead(b.angle * degree) * .36);
      final before = project(
        toe - ahead(b.angle * degree - .04 * pivotAngle.sign) * .36,
      );
      final tangent = (end - before).direction;
      for (final angle in [-.54, .54]) {
        c.drawLine(
          end,
          end - Offset.fromDirection(tangent + angle, 9 * scale),
          pen,
        );
      }
    }
    var goals = false;
    if (landing) {
      final goal = project(b.toe - ahead(b.angle * degree) * .15);
      c.drawLine(dot, goal, pen..color = color.withValues(alpha: .68));
      if (!foot.planted || u < .09) {
        badge(
          project(b.toe + Offset(.23 * (i == 0 ? -1 : 1), -.13)),
          '$tag ${order + 1}',
          color,
        );
        goals = true;
      }
    }
    c.drawCircle(
      dot,
      (4 + pressure * 6) * scale,
      Paint()..color = const Color(0xfffafcfa),
    );
    c.drawCircle(dot, (2 + pressure * 6) * scale, Paint()..color = color);
    final arrow = pivot && pivotAngle.abs() > .06
        ? (pivotAngle > 0 ? ' ↻' : ' ↺')
        : '';
    final label = project(toe + Offset(.23 * side, .02));
    final arrived =
        foot.planted &&
        u >= .91 &&
        (a.lifted || (a.toe - b.toe).distance > .002);
    final number = arrived ? order + 1 : counts[i];
    final caption = foot.planted
        ? '${number == 0 && current.hold != Hold.gather ? "" : "$number "}${pivot ? "${language.tr('Pivot')} " : ""}$tag$arrow'
        : '$tag ↑';
    // A lifted shoe is already named where it will land.
    if (foot.planted || !goals) badge(label, caption, color);
  }
  if (mark case final at?) {
    badge(at + Offset(0, 36 * scale), language.tr('Travel'), red);
  }
}
