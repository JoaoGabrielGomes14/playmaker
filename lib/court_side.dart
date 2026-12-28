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
      motion = Motion(routine);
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

  PerspectiveCamera lens(double t, Size area, [Orbit? other]) {
    final v = other ?? view;
    final close = smooth((v.zoom - 1.25) / 1.2);
    final low = v.focus == 'feet' ? .16 : 1.02;
    final high = motion.lofty(t) * (1 - close);
    final target = _follow(t)..y = _mix(1.0, low, close) + .62 * high;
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
  Orbit recordingView(Size area) => view.copy()
    ..zoom = (view.zoom * 4.5 / max(4.5, 3.9 / area.aspectRatio)).clamp(
      .65,
      3.6,
    );

  (Vector3, Vector3, Vector3, Vector3) _axes(double t, Size area) {
    final lens = this.lens(t, area);
    final forward = (lens.target - lens.position)..normalize();
    final right = forward.cross(Vector3(0, 1, 0))..normalize();
    return (lens.position, forward, right, right.cross(forward));
  }

  static double _scale(Size area) => area.height / (2 * tan(.325));

  /// Where a point of the scene appears in the picture.
  Offset project(Vector3 p, double t, Size area) {
    final (eye, forward, right, up) = _axes(t, area);
    final d = p - eye, k = _scale(area) / max(.05, d.dot(forward));
    return area.center(Offset.zero) + Offset(d.dot(right), -d.dot(up)) * k;
  }

  /// How far a drag in the picture moves something at [p]: along the floor,
  /// or facing the camera.
  Vector3 drag(
    Vector3 p,
    Offset by,
    double t,
    Size area, {
    bool floor = false,
  }) {
    final (eye, forward, right, up) = _axes(t, area);
    final k = _scale(area), deep = (p - eye).dot(forward);
    if (!floor) return (right * by.dx - up * by.dy) * (deep / k);
    Vector3 hit(Offset o) {
      final c = o - area.center(Offset.zero);
      final ray = forward + (right * c.dx - up * c.dy) / k;
      if (ray.y > -.04) ray.y = -.04;
      return eye + ray * ((p.y - eye.y) / ray.y);
    }

    final at = project(p, t, area), moved = hit(at + by) - hit(at);
    return moved.length > .6 ? moved * (.6 / moved.length) : moved;
  }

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

double _mix(double a, double b, double t) => a + (b - a) * t;
