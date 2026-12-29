import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart' show PerspectiveCamera;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'acting.dart' show smooth;
import 'arena.dart';
import 'footwork.dart' show Orbit;
import 'handling.dart';
import 'model.dart';
import 'video.dart';

/// Films a [Routine]. The camera travels with the player.
class Courtside extends Scenes {
  Routine routine;
  final double speed;
  final bool dark;
  Orbit view;
  Arena? _arena;
  Motion motion;
  Courtside(this.routine, {Orbit? view, this.speed = 1, this.dark = false})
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

  bool get ready => _arena != null;
  Listenable? get wake => _arena?.wake;
  void refresh() => motion = Motion(routine);
  @override
  Future<void> prepare({bool live = false}) async {
    final play = Play(
      'Ball Handling',
      look: Look(uniforms: true, floor: 'wood'),
    )..full = true;
    play.slides.first.items = [
      Piece('Attack', const Offset(7.5, 7), key: 'lead', fill: 0xff185b61),
    ];
    _arena = await Arena.open(play, dark: dark, film: !live, study: true);
  }

  @override
  Size get size => const Size(1920, 1080);
  @override
  double get seconds => motion.total / speed;
  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    final r = ui.PictureRecorder();
    paint(Canvas(r), Size(width + .0, height + .0), t * motion.total, 1);
    final p = r.endRecording(), image = await p.toImage(width, height);
    p.dispose();
    return image;
  }

  @override
  void dispose() => _arena?.dispose();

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
    return PerspectiveCamera(
      position: eye,
      target: target,
      fovRadiansY: .65,
      fovNear: .04,
      fovFar: 90,
    );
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

  void paint(
    Canvas canvas,
    Size area,
    double t,
    double ratio, {
    Orbit? preview,
  }) {
    final v = preview ?? view;
    _arena!.paint(
      canvas,
      area,
      t,
      (v.angle + motion.aim, v.tilt),
      pixelRatio: ratio,
      lens: lens(t, area, preview),
      study: motion.sample(t),
    );
  }
}

/// Where things of the scene are in a picture, and what a finger points at.
class Sight {
  final Size area;
  final Vector3 eye;
  late final Vector3 forward, right, up;
  late final double scale = area.height / (2 * tan(.325));
  Sight(PerspectiveCamera lens, this.area) : eye = lens.position {
    forward = (lens.target - eye)..normalize();
    right = forward.cross(Vector3(0, 1, 0))..normalize();
    up = right.cross(forward);
  }
  double depth(Vector3 p) => (p - eye).dot(forward);
  Offset show(Vector3 p) {
    final d = p - eye, k = scale / max(.05, d.dot(forward));
    return area.center(Offset.zero) + Offset(d.dot(right), -d.dot(up)) * k;
  }

  /// A spot on the floor, or null behind the camera.
  Offset? spot(Offset p) {
    final v = Vector3(p.dx, .012, p.dy);
    return depth(v) < .3 ? null : show(v);
  }

  /// How many points one metre takes there.
  double metre(Offset p) => scale / max(.3, depth(Vector3(p.dx, 0, p.dy)));
  Vector3 _ray(Offset at) {
    final c = at - area.center(Offset.zero);
    return forward + (right * c.dx - up * c.dy) / scale;
  }

  /// The place on the floor under a finger, or null in the sky.
  Offset? floor(Offset at) {
    final ray = _ray(at);
    if (ray.y > -.02) return null;
    final p = eye + ray * (-eye.y / ray.y);
    return Offset(p.x, p.z);
  }

  /// How far a drag in the picture moves something at [p]: along the floor,
  /// or facing the camera.
  Vector3 drag(Vector3 p, Offset by, {bool floor = false}) {
    final deep = depth(p);
    if (!floor) return (right * by.dx - up * by.dy) * (deep / scale);
    Vector3 hit(Offset o) {
      final ray = _ray(o);
      if (ray.y > -.04) ray.y = -.04;
      return eye + ray * ((p.y - eye.y) / ray.y);
    }

    final at = show(p), moved = hit(at + by) - hit(at);
    return moved.length > .6 ? moved * (.6 / moved.length) : moved;
  }
}

double _mix(double a, double b, double t) => a + (b - a) * t;
