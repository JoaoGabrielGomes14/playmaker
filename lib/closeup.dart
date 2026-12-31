import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show Listenable, debugPrint;
import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart' show PerspectiveCamera;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'arena.dart';
import 'footwork.dart' show Orbit;
import 'model.dart';
import 'video.dart';
export 'footwork.dart' show Orbit;

/// The close view of one player, for Footwork and Ball Handling. Every section
/// brings its own movement and camera. The scene, its two styles, the picture
/// and the film are the same.
abstract class Closeup extends Scenes {
  final double speed;
  final bool dark;

  /// The styles that are ready. They show the same moment of the same poses.
  final _styles = <String, Arena>{};
  bool _closed = false;
  Closeup({this.speed = 1, this.dark = false});

  /// The camera on screen, which also names the style.
  Orbit get view;

  /// Seconds at normal speed.
  double get length;

  /// Who stands on which floor. The movement comes later, with every picture.
  Play get cast;

  /// The moment and camera of an automatic picture.
  (double, Orbit) get shot;

  /// The middle of the movement on the floor, and how far it goes from there.
  (Offset, double) get site;
  void paint(
    Canvas canvas,
    Size area,
    double t,
    double ratio, {
    Orbit? preview,
  });

  bool ready(String style) => _styles.containsKey(style);
  Arena arena(Orbit v) => _styles[v.style] ?? _styles.values.first;
  Listenable get wake =>
      Listenable.merge([for (final a in _styles.values) a.wake]);

  @override
  Future<void> prepare({bool live = false}) async {
    try {
      await _open(view.style, live);
    } catch (e) {
      // A device that cannot show the heavier style still has the first.
      if (view.style.isEmpty) rethrow;
      debugPrint('${view.style} could not start: $e');
      view.style = '';
      await _open('', live);
    }
  }

  /// Opens the other styles behind the scenes, so that switching is instant.
  Future<void> warm() async {
    for (final style in const ['', Look.cinema]) {
      if (_closed || ready(style)) continue;
      try {
        await _open(style, true);
      } catch (e) {
        debugPrint('The other 3D style could not start: $e');
        if (view.style == style) view.style = _styles.keys.first;
      }
    }
  }

  Future<void> _open(String style, bool live) async {
    final arena = await Arena.open(
      cast,
      dark: dark,
      film: !live,
      study: true,
      style: style,
    );
    if (_closed) return arena.dispose();
    _styles[style] = arena;
  }

  @override
  Size get natural => const Size(1920, 1080);
  @override
  double get seconds => length / speed;
  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    final r = ui.PictureRecorder();
    paint(Canvas(r), Size(width + .0, height + .0), t * length, 1);
    final p = r.endRecording(), image = await p.toImage(width, height);
    p.dispose();
    return image;
  }

  /// The scene that fits a camera, lit for this movement.
  Arena lit(Orbit v) {
    final (at, reach) = site;
    return arena(v)..light(at, reach);
  }

  @override
  void dispose() {
    _closed = true;
    for (final a in _styles.values) {
      a.dispose();
    }
    _styles.clear();
  }
}

/// Every close camera has the same lens.
PerspectiveCamera lensAt(Vector3 eye, Vector3 target) => PerspectiveCamera(
  position: eye,
  target: target,
  fovRadiansY: .65,
  fovNear: .04,
  fovFar: 90,
);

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

  /// Marks lie just above the boards, and a finger points at the marks.
  static const _above = .012;

  /// A spot on the floor, or null behind the camera.
  Offset? spot(Offset p) {
    final v = Vector3(p.dx, _above, p.dy);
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
    final p = eye + ray * ((_above - eye.y) / ray.y);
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
