import 'dart:math';
import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart' show PerspectiveCamera;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'acting.dart' show smooth;
import 'handling.dart';
import 'model.dart';
import 'closeup.dart';
import 'cover.dart';
import 'caption.dart' show Captions;
export 'closeup.dart' show Orbit, Sight, Closeup;

/// Films a [Routine]. The camera travels with the player.
class Courtside extends Closeup {
  Routine routine;
  @override
  Orbit view;
  Motion motion;
  Courtside(this.routine, {Orbit? view, super.speed, super.dark})
    : view = view ?? routine.view,
      motion = Motion(routine) {
    frame = area();
  }

  /// The part of the floor the wide camera shows, and how far the coach
  /// moved it.
  late Rect frame;
  Offset pan = Offset.zero;

  /// The way, the basket and some floor to go on to.
  Rect area() {
    var box = Rect.fromPoints(rimSpot, motion.root(0));
    for (double t = 0; t <= motion.total; t += .1) {
      final p = motion.root(t);
      box = box.expandToInclude(Rect.fromPoints(p, p));
    }
    box = Rect.fromLTRB(
      box.left - 1.6,
      max(0, box.top - .6),
      box.right + 1.6,
      box.bottom + 1.8,
    );
    final wide = max(9.0, box.width), deep = max(7.0, box.height);
    return Rect.fromCenter(center: box.center, width: wide, height: deep);
  }

  void refresh() {
    motion = Motion(routine);
    site = _site();
  }

  /// The captions of the moves, on a clock running at [rate].
  Captions captions(double rate) => Captions([
    for (final (i, p) in routine.parts.indexed)
      if (motion.clip(i) case final c?)
        (c.start / rate, c.end / rate, p.caption)
      else
        (0, 0, null),
  ], motion.total / rate);

  @override
  late (Offset, double) site = _site();
  (Offset, double) _site() {
    final box = area();
    return (box.center, box.longestSide / 2 + 1.5);
  }

  @override
  (double, Orbit) get shot => suggestedShot(routine, motion);
  @override
  double get length => motion.total;
  @override
  Play get cast {
    final play = Play(
      'Ball Handling',
      look: Look(uniforms: true, floor: 'wood'),
    )..full = true;
    play.slides.first.items = [
      Piece('Attack', const Offset(7.5, 7), key: 'lead', fill: 0xff185b61),
      Piece('Defense', const Offset(7.5, 5), key: 'mark', fill: 0xff794251),
    ];
    return play;
  }

  /// Averages the path, so that the camera glides instead of shaking.
  Vector3 _follow(double t) {
    double x = 0, z = 0, sum = 0;
    for (int i = -6; i <= 6; i++) {
      final w = 1 - (i / 7).abs(),
          p = motion.root((t + i * .09).clamp(0, motion.total));
      x += p.dx * w;
      z += p.dy * w;
      sum += w;
    }
    return Vector3(x / sum, 0, z / sum);
  }

  // From high up behind the player, as in the diagram of a play.
  PerspectiveCamera _wide(Size area, Orbit v) {
    final yaw = v.angle, tilt = max(.3, v.tilt);
    final back = Vector3(
      sin(yaw) * cos(tilt),
      sin(tilt),
      -cos(yaw) * cos(tilt),
    );
    final forward = -back;
    final right = forward.cross(Vector3(0, 1, 0))..normalize();
    final up = right.cross(forward);
    final centre = Vector3(frame.center.dx, 0, frame.center.dy);
    final corners = [
      for (final p in [
        frame.topLeft,
        frame.topRight,
        frame.bottomLeft,
        frame.bottomRight,
      ])
        for (final y in [0.0, 1.5]) Vector3(p.dx, y, p.dy) - centre,
      // The whole basket, whenever its floor is in the picture.
      if (frame.contains(rimSpot)) Vector3(rimSpot.dx, 3.9, 1.2) - centre,
    ];
    // As near as possible with every corner in the picture.
    final h = tan(.325) * .96, w = h * area.aspectRatio;
    var far = 2.0, dx = 0.0, dy = 0.0;
    for (int pass = 0; pass < 6; pass++) {
      var need = 0.0;
      (double, double) x = (9, -9), y = (9, -9);
      for (final c in corners) {
        final a = c.dot(right) - dx, b = c.dot(up) - dy, d = -c.dot(back);
        need = max(need, max(a.abs() / w, b.abs() / h) - d);
      }
      far = need;
      for (final c in corners) {
        final d = far - c.dot(back);
        final a = (c.dot(right) - dx) / d, b = (c.dot(up) - dy) / d;
        x = (min(x.$1, a), max(x.$2, a));
        y = (min(y.$1, b), max(y.$2, b));
      }
      dx += (x.$1 + x.$2) / 2 * far;
      dy += (y.$1 + y.$2) / 2 * far;
    }
    final target = centre + right * dx + up * dy + Vector3(pan.dx, 0, pan.dy);
    return PerspectiveCamera(
      position: target + back * (far / v.zoom),
      target: target,
      fovRadiansY: .65,
      fovNear: .1,
      fovFar: 90,
    );
  }

  PerspectiveCamera lens(double t, Size area, [Orbit? other]) {
    final v = other ?? view;
    if (v.focus == 'court') return _wide(area, v);
    final close = smooth((v.zoom - 1.25) / 1.2);
    final low = v.focus == 'feet' ? .16 : 1.02;
    final high = motion.lofty(t) * (1 - close);
    final target = _follow(t)..y = _mix(.93, low, close) + .66 * high;
    final base = max(4.5, 3.9 / area.aspectRatio) / v.zoom * (1 + .42 * high);
    final yaw = v.angle + motion.aim, tilt = v.tilt;
    final eye =
        target +
        Vector3(sin(yaw) * cos(tilt), sin(tilt), -cos(yaw) * cos(tilt)) * base;
    // Under the net instead of inside it.
    final near =
        1 - smooth(((Offset(eye.x, eye.z) - rimSpot).distance - .9) / 1.3);
    if (eye.y > 2.1) eye.y = _mix(eye.y, 2.1, near);
    return lensAt(eye, target);
  }

  /// The camera keeps its distance when a narrow picture becomes wide.
  Orbit recordingView(Size area) => view.focus == 'court'
      ? view.copy()
      : (view.copy()
          ..zoom = (view.zoom * 4.5 / max(4.5, 3.9 / area.aspectRatio)).clamp(
            .65,
            3.6,
          ));

  /// The camera of one picture, to go from the scene to the screen and back.
  Sight sight(double t, Size area) => Sight(lens(t, area), area);
  Offset project(Vector3 p, double t, Size area) => sight(t, area).show(p);

  @override
  void paint(
    Canvas canvas,
    Size area,
    double t,
    double ratio, {
    Orbit? preview,
  }) {
    final v = preview ?? view;
    lit(v).paint(
      canvas,
      area,
      t,
      (v.angle + motion.aim, v.tilt),
      pixelRatio: ratio,
      lens: lens(t, area, preview),
      study: motion.sample(t, defender: v.defender),
    );
  }
}

double _mix(double a, double b, double t) => a + (b - a) * t;
