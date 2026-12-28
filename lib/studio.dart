import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart' show PerspectiveCamera;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'arena.dart';
import 'footwork.dart';
import 'model.dart';
import 'video.dart';

const shoes = [Color(0xff087c76), Color(0xffc65929)];

class Orbit {
  double angle, tilt, zoom;
  bool guides, footprints, defender, mirrored;
  Orbit({
    this.angle = -.54,
    this.tilt = .25,
    this.zoom = 1,
    this.guides = true,
    this.footprints = true,
    this.defender = false,
    this.mirrored = false,
  });
  Orbit copy() => Orbit(
    angle: angle,
    tilt: tilt,
    zoom: zoom,
    guides: guides,
    footprints: footprints,
    defender: defender,
    mirrored: mirrored,
  );
  void cameraFrom(Orbit source) {
    angle = source.angle;
    tilt = source.tilt;
    zoom = source.zoom;
  }

  void preset(String view) {
    angle = switch (view) {
      'Side' => pi / 2,
      'Behind' || 'Above' => pi,
      'Feet' => -.42,
      _ => 0,
    };
    tilt = view == 'Above'
        ? 1.54
        : view == 'Feet'
        ? .44
        : .21;
    zoom = view == 'Feet' ? 2.60 : 1;
  }
}

class Studio extends Scenes {
  final Exercise move;
  final Orbit orbit;
  final double speed;
  Arena? _arena;
  double _framing = 1;
  // A narrow viewer may have pulled back to keep the feet in frame.
  // Bake that offset into the current camera before changing to widescreen.
  Orbit recordingView() => orbit.copy()..zoom = orbit.zoom / _framing;
  Studio(this.move, this.orbit, {this.speed = 1});
  @override
  Future<void> prepare({bool live = false}) async {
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
    _arena = await Arena.open(play, dark: false, film: !live, study: true);
  }

  @override
  Size get size => const Size(1920, 1080);
  @override
  double get seconds => move.duration / speed;
  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    final r = ui.PictureRecorder();
    paint(
      Canvas(r),
      Size(width.toDouble(), height.toDouble()),
      t * move.duration,
      1,
    );
    final p = r.endRecording();
    final image = await p.toImage(width, height);
    p.dispose();
    return image;
  }

  @override
  void dispose() => _arena?.dispose();

  void paint(
    Canvas canvas,
    Size area,
    double t,
    double ratio, {
    Orbit? preview,
  }) {
    final orbit = preview ?? this.orbit;
    final study = Study(move, mirrored: orbit.mirrored);
    final frame = study.sample(t, defender: orbit.defender);
    final footFocus = ((orbit.zoom - 1.25) / 1.4).clamp(0.0, 1.0);
    final yaw = orbit.angle, tilt = orbit.tilt;
    final feet = frame.players.first.foot;
    final mid = (feet[0].sole + feet[1].sole) * .5;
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
    if (preview == null) _framing = base / 4.45;
    final distance = base / orbit.zoom;
    final eye =
        target +
        Vector3(sin(yaw) * cos(tilt), sin(tilt), -cos(yaw) * cos(tilt)) *
            distance;
    final lens = PerspectiveCamera(
      position: eye,
      target: target,
      fovRadiansY: .65,
      fovNear: .04,
      fovFar: 90,
    );
    _arena!.paint(
      canvas,
      area,
      t,
      (yaw, tilt),
      pixelRatio: ratio,
      lens: lens,
      study: frame,
    );
    if (orbit.guides || orbit.footprints) {
      final forward = (target - eye)..normalize();
      final right = forward.cross(Vector3(0, 1, 0))..normalize();
      final up = right.cross(forward);
      Offset project(Offset p) {
        final d = Vector3(origin.dx + p.dx, .018, origin.dy + p.dy) - eye;
        final scale = area.height / (2 * tan(.325) * max(.08, d.dot(forward)));
        return area.center(Offset.zero) +
            Offset(d.dot(right), -d.dot(up)) * scale;
      }

      canvas.save();
      canvas.clipRect(Offset.zero & area);
      drawSteps(
        canvas,
        study,
        t,
        project,
        area,
        preview == null
            ? (area.shortestSide / 365).clamp(.78, 2.0)
            : area.height / 540,
        orbit,
      );
      canvas.restore();
    }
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
) {
  final occupied = <Rect>[];
  final move = study.move, index = move.index(t);
  final current = study.moment(index),
      next = study.moment(min(index + 1, move.steps.length - 1));
  final u = ((t - move.at(index)) / current.seconds).clamp(0.0, 1.0);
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
      Offset(63, 20) * scale,
      feet.every((f) => !f.planted)
          ? 'Airborne'
          : 'L ${100 - right}%   ·   $right% R',
      const Color(0xe619302e),
    );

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
    final color = shoes[i], tag = i == 0 ? 'L' : 'R';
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
    if (landing) {
      final goal = project(b.toe - ahead(b.angle * degree) * .15);
      c.drawLine(dot, goal, pen..color = color.withValues(alpha: .68));
      if (!foot.planted || u < .09) badge(goal, '$tag ${order + 1}', color);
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
        ? '${number == 0 && current.hold != Hold.gather ? "" : "$number "}${pivot ? "Pivot " : ""}$tag$arrow'
        : '$tag ↑';
    badge(label, caption, color);
  }
}
