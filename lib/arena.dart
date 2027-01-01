import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart'
    show ChangeNotifier, Listenable, TargetPlatform, defaultTargetPlatform;
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;
import 'acting.dart';
import 'bench.dart';
import 'court.dart';
import 'floors.dart';
import 'footwork_grip.dart';
import 'model.dart';
import 'video.dart';
import 'version.dart';

part 'cinema.dart';
part 'stands.dart';
part 'footwork_style.dart';

typedef _V = vm.Vector3;

/// The places to watch from, on a map with the top hoop above:
/// across from -1 (left) to 1 (right), down from -1 (top) to 1 (bottom).
class Seat {
  final String name;
  final int across, down;
  const Seat(this.name, this.across, this.down);
  static List<Seat> all(bool full) => [
    Seat(full ? 'Top left corner' : 'Left baseline corner', -1, -1),
    Seat(full ? 'Below the top hoop' : 'Below the hoop', 0, -1),
    Seat(full ? 'Top right corner' : 'Right baseline corner', 1, -1),
    Seat(full ? 'Half court, left side' : 'Left sideline', -1, 0),
    Seat(full ? 'Half court, right side' : 'Right sideline', 1, 0),
    Seat(full ? 'Bottom left corner' : 'Left halfway corner', -1, 1),
    Seat(full ? 'Below the bottom hoop' : 'Half court, facing the hoop', 0, 1),
    Seat(full ? 'Bottom right corner' : 'Right halfway corner', 1, 1),
  ];

  /// Coaches usually watch from the bench side, or facing the only hoop.
  static Seat first(bool full) => all(full)[full ? 4 : 6];

  /// The direction to look from, as a turn around the court and a height.
  (double, double) angles(bool full) {
    final deep = full ? 28 / 15 : 14 / 15;
    final turn = math.atan2(across.toDouble(), -down * deep);
    final low = across == 0 && (full || down < 0);
    return (turn, low ? .3 : (across == 0 || down == 0 ? .42 : .4));
  }
}

/// Gathers triangles, all sides facing outwards.
class _Shape {
  final points = <double>[], normals = <double>[], colors = <double>[];
  final indices = <int>[];
  ui.Color color = const ui.Color(0xffffffff);
  int _add(_V p, _V n) {
    points.addAll(p.storage);
    normals.addAll(n.storage);
    colors.addAll(_linear(color).storage);
    return points.length ~/ 3 - 1;
  }

  void quad(_V a, _V b, _V c, _V d) {
    final n = (b - a).cross(c - a)..normalize();
    final i = _add(a, n);
    _add(b, n);
    _add(c, n);
    _add(d, n);
    indices.addAll([i, i + 1, i + 2, i, i + 2, i + 3]);
  }

  void box(_V low, _V high) {
    _V at(int i) => _V(
      (i & 1) == 0 ? low.x : high.x,
      (i & 2) == 0 ? low.y : high.y,
      (i & 4) == 0 ? low.z : high.z,
    );
    for (final f in const [
      [0, 2, 3, 1],
      [4, 5, 7, 6],
      [0, 1, 5, 4],
      [2, 6, 7, 3],
      [0, 4, 6, 2],
      [1, 3, 7, 5],
    ]) {
      quad(at(f[0]), at(f[1]), at(f[2]), at(f[3]));
    }
  }

  /// Rings of (height, half width, half depth, shift back) from top to bottom.
  /// A higher [square] makes them boxier.
  void rings(
    List<(double, double, double, double)> profile, {
    int sides = 18,
    double square = 2,
  }) {
    double bow(double v) => v.sign * math.pow(v.abs(), 2 / square).toDouble();
    final grid = [
      for (final (y, w, d, z) in profile)
        [
          for (int i = 0; i <= sides; i++)
            _V(
              w * bow(math.cos(2 * math.pi * i / sides)),
              y,
              z + d * bow(math.sin(2 * math.pi * i / sides)),
            ),
        ],
    ];
    final start = points.length ~/ 3;
    for (int r = 0; r < grid.length; r++) {
      final up = grid[math.max(0, r - 1)],
          down = grid[math.min(grid.length - 1, r + 1)];
      for (int i = 0; i <= sides; i++) {
        final around =
            grid[r][(i + 1) % sides] - grid[r][(i + sides - 1) % sides];
        final n = (up[i] - down[i]).cross(around);
        // At a tip every direction meets.
        if (n.length < 1e-7) n.setValues(0, r == 0 ? 1 : -1, 0);
        n.normalize();
        // Outwards, whichever way the ring runs.
        final out = grid[r][i] - _V(0, grid[r][i].y, profile[r].$4);
        if (n.dot(out) < -1e-6) n.negate();
        _add(grid[r][i], n);
      }
    }
    final w = sides + 1;
    for (int r = 0; r < grid.length - 1; r++) {
      for (int i = 0; i < sides; i++) {
        final a = start + r * w + i;
        indices.addAll([a, a + 1, a + w, a + 1, a + w + 1, a + w]);
      }
    }
  }

  /// A bone from the origin downwards, round at both ends.
  void bone(double length, double top, double bottom, {int sides = 18}) {
    rings([
      for (int i = 0; i <= 5; i++)
        (
          top * math.cos(math.pi / 2 * i / 5),
          top * math.sin(math.pi / 2 * i / 5),
          top * math.sin(math.pi / 2 * i / 5),
          0,
        ),
      (-length * .18, top * .985, top, 0),
      (-length * .36, _swell(top, bottom), _swell(top, bottom) * 1.045, 0),
      (-length * .62, top * .52 + bottom * .51, top * .55 + bottom * .52, 0),
      (-length * .88, bottom * 1.03, bottom * 1.04, 0),
      for (int i = 5; i >= 0; i--)
        (
          -length - bottom * math.cos(math.pi / 2 * i / 5),
          bottom * math.sin(math.pi / 2 * i / 5),
          bottom * math.sin(math.pi / 2 * i / 5),
          0,
        ),
    ], sides: sides);
  }

  static double _swell(double a, double b) => a * .82 + b * .3;

  void sphere(double r, [_V? at, double tall = 1, int sides = 20]) {
    final from = points.length;
    rings([
      for (int i = 0; i <= sides ~/ 2; i++)
        (
          r * tall * math.cos(2 * math.pi * i / sides),
          r * math.sin(2 * math.pi * i / sides),
          r * math.sin(2 * math.pi * i / sides),
          0,
        ),
    ], sides: sides);
    if (at != null) _move(from, at);
  }

  void _move(int from, _V by) {
    for (int i = from; i < points.length; i++) {
      points[i] += by.storage[(i - from) % 3];
    }
  }

  void tube(_V a, _V b, double r, {int sides = 8}) {
    final d = (b - a)..normalize();
    final u = d.cross(d.y.abs() > .9 ? _V(1, 0, 0) : _V(0, 1, 0))..normalize();
    final v = d.cross(u);
    final i0 = points.length ~/ 3;
    for (final end in [a, b]) {
      for (int i = 0; i <= sides; i++) {
        final t = 2 * math.pi * i / sides;
        final n = u * math.cos(t) + v * math.sin(t);
        _add(end + n * r, n);
      }
    }
    for (int i = 0; i < sides; i++) {
      final p = i0 + i, q = p + sides + 1;
      indices.addAll([p, p + 1, q, p + 1, q + 1, q]);
    }
  }

  /// A ring lying flat, or upright when [axis] says so.
  void torus(double r, double thick, {_V? at, int axis = 1, int sides = 32}) {
    final c = at ?? _V.zero(), i0 = points.length ~/ 3;
    _V turn(double a, double b, double up) => switch (axis) {
      0 => _V(up, a, b),
      1 => _V(b, up, a),
      _ => _V(a, b, up),
    };
    for (int i = 0; i <= sides; i++) {
      final t = 2 * math.pi * i / sides;
      for (int j = 0; j <= 8; j++) {
        final s = 2 * math.pi * j / 8;
        final n = turn(
          math.cos(t) * math.cos(s),
          math.sin(t) * math.cos(s),
          math.sin(s),
        );
        _add(c + turn(math.cos(t) * r, math.sin(t) * r, 0) + n * thick, n);
      }
    }
    for (int i = 0; i < sides; i++) {
      for (int j = 0; j < 8; j++) {
        final a = i0 + i * 9 + j, b = a + 9;
        indices.addAll([a, b, a + 1, b, b + 1, a + 1]);
      }
    }
  }

  /// A flat ring on the floor.
  void washer(double inner, double outer, {int sides = 36}) {
    for (int i = 0; i < sides; i++) {
      _V at(double r, int k) => _V(
        r * math.cos(2 * math.pi * k / sides),
        0,
        r * math.sin(2 * math.pi * k / sides),
      );
      quad(at(inner, i), at(inner, i + 1), at(outer, i + 1), at(outer, i));
    }
  }

  MeshGeometry build() => MeshGeometry.fromArrays(
    positions: Float32List.fromList(points),
    normals: Float32List.fromList(normals),
    colors: Float32List.fromList(colors),
    indices: indices,
  );
}

vm.Vector4 _linear(ui.Color c, [double k = 1]) {
  double f(double v) =>
      (v <= .04045 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble()) *
      k;
  return vm.Vector4(f(c.r), f(c.g), f(c.b), 1);
}

/// Every copy of one body part, with the shadow it throws on the floor.
class _Part {
  final InstancedMesh solid;
  final InstancedMesh? shadow;
  int _next = 0;
  _Part(Scene scene, _Shape shape, Material pen, [Material? dark])
    : this._(scene, shape.build(), pen, dark);
  _Part._(Scene scene, Geometry g, Material pen, Material? dark)
    : solid = InstancedMesh(geometry: g, material: pen),
      shadow = dark == null
          ? null
          : InstancedMesh(geometry: g, material: dark) {
    for (final m in [solid, ?shadow]) {
      // The empty part must not be hidden for lying outside the picture.
      scene.add(
        Node()
          ..frustumCulled = false
          ..addComponent(InstancedMeshComponent(m)),
      );
    }
  }
  static final _none = vm.Matrix4.diagonal3Values(0, 0, 0)
    ..setTranslationRaw(7.5, -5, 7);
  void begin() => _next = 0;
  void put(vm.Matrix4 at, vm.Vector4 color, [bool shade = true]) {
    if (_next == solid.instanceCount) {
      solid.addInstance(at, color: color);
      shadow?.addInstance(at);
    } else {
      solid.setInstanceTransform(_next, at);
      solid.setInstanceColor(_next, color);
    }
    shadow?.setInstanceTransform(_next, shade ? _flat * at : _none);
    _next++;
  }

  void end() {
    for (; _next < solid.instanceCount; _next++) {
      solid.setInstanceTransform(_next, _none);
      shadow?.setInstanceTransform(_next, _none);
    }
  }

  // Onto the floor, away from the sun.
  static final _flat = vm.Matrix4.identity()
    ..setEntry(1, 1, 0)
    ..setEntry(0, 1, -.36 / .85)
    ..setEntry(2, 1, -.39 / .85)
    ..setEntry(1, 3, .008);
}

vm.Matrix4 _place(_V at, [double yaw = 0]) {
  final c = math.cos(yaw), s = math.sin(yaw);
  return vm.Matrix4(c, 0, s, 0, 0, 1, 0, 0, -s, 0, c, 0, at.x, at.y, at.z, 1);
}

/// Hangs a bone from [a] towards [b], its front to [front].
vm.Matrix4 _along(_V a, _V b, _V front) {
  final y = (a - b)..normalize();
  final x = y.cross(front);
  if (x.length < 1e-4) x.setValues(1, 0, 0);
  x.normalize();
  final z = x.cross(y);
  return vm.Matrix4(
    x.x,
    x.y,
    x.z,
    0, //
    y.x,
    y.y,
    y.z,
    0, //
    z.x,
    z.y,
    z.z,
    0, //
    a.x,
    a.y,
    a.z,
    1,
  );
}

const _skin = ui.Color(0xffe9e2d8), _dark = ui.Color(0xff3a4147);
const _grey = ui.Color(0xffa9b0b0), _wall = ui.Color(0xff5b6a70);

/// The left and the right shoe in close views and in the guides.
const leftColor = Color(0xff087c76), rightColor = Color(0xffc65929);
const shoeColors = [leftColor, rightColor];

typedef BasketHit = ({double time, Offset rim, double direction});
typedef StudyFrame = ({
  List<Pose> players,
  _V? ball,
  double spin,
  BasketHit? hit,
});

void _leather(_Shape s, {bool close = false}) {
  s.color = const ui.Color(0xffe8772a);
  s.sphere(ballSize, null, 1, 40);
  if (close) _StudyKit.leather(s);
  s.color = const ui.Color(0xff361b10);
  for (int axis = 0; axis < 2; axis++) {
    s.torus(ballSize * .987, .0048, axis: axis, sides: 44);
  }
  for (final sign in [-1, 1]) {
    _V seam(int i) {
      final a = math.pi * i / 24;
      final y = math.sin(a);
      final z = sign * (.26 + .54 * y * y);
      final r = math.sqrt(1 - z * z);
      return _V(math.cos(a) * r, y * r, z) * (ballSize * .993);
    }

    for (int i = 0; i < 48; i++) {
      s.tube(seam(i), seam(i + 1), .0042, sides: 6);
    }
  }
}

void _pylon(_Shape s) {
  s.color = const ui.Color(0xfffc8b2f);
  s.box(_V(-.2, 0, -.2), _V(.2, .03, .2));
  s.rings(const [
    (.55, .001, .001, 0),
    (.545, .03, .03, 0),
    (.4, .065, .065, 0),
  ]);
  s.color = const ui.Color(0xffffffff);
  s.rings(const [(.4, .065, .065, 0), (.25, .1, .1, 0)]);
  s.color = const ui.Color(0xfffc8b2f);
  s.rings(const [(.25, .1, .1, 0), (.03, .15, .15, 0)]);
}

void _marker(_Shape s) {
  s.color = const ui.Color(0xffffc34f);
  s.rings(const [
    (.05, .001, .001, 0),
    (.05, .07, .07, 0),
    (.045, .09, .09, 0),
    (.0, .17, .17, 0),
  ], sides: 28);
}

/// A soft round shadow.
_Shape _pool() {
  final pool = _Shape();
  for (final (i, r) in [0.0, .22, .52, .78, 1.0].indexed) {
    pool.color = ui.Color.fromARGB(255, [255, 225, 147, 72, 0][i], 0, 0);
    for (int j = 0; j < 24; j++) {
      final a = j * math.pi / 12;
      final k = pool._add(_V(math.sin(a) * r, 0, math.cos(a) * r), _V(0, 1, 0));
      final l = j == 23 ? k - 23 : k + 1;
      if (i > 0) pool.indices.addAll([k - 24, k, l, l, l - 24, k - 24]);
    }
  }
  return pool;
}

/// A play on a 3D court. Draws any moment from any side.
class Arena {
  bool _study = false;
  _Part? _joints;
  FmatMaterial? _boardsLit;

  /// Lights the part of the floor a close view is about. Only a change
  /// touches the material, since every change makes the scene ask for
  /// another picture, and this runs while the view paints.
  void light(Offset at, double reach) {
    if (_lit == (at, reach)) return;
    _lit = (at, reach);
    final was = _painting;
    _painting = true;
    try {
      _spot(at, reach);
    } finally {
      _painting = was;
    }
  }

  (Offset, double)? _lit;
  void _spot(Offset at, double reach) => _boardsLit?.parameters.setVec4(
    'spot',
    vm.Vector4(at.dx, at.dy, .99 / math.max(6, reach), 0),
  );
  final Play play;
  final Acting acting;
  final Scene _scene = Scene();
  final ui.Color backdrop;
  late final _Part _torso,
      _pelvis,
      _head,
      _upper,
      _fore,
      _hand,
      _otherHand,
      _thigh,
      _shin;
  late final _Part _contact, _cord, _trim, _cuff, _sock, _sole;
  bool get _uniform => play.look.uniforms;
  _Bleachers? _crowd;
  bool get hasStands => _crowd != null;

  /// Whether this scene grows simpler when frames take too long.
  bool get adapts => hasStands;

  /// The [gap] since the frame before is known only during playback.
  void sampleFrame(Duration build, Duration raster, Duration? gap) =>
      _crowd?.sample(build, raster);
  bool _netResting = false;
  late final _Part _short, _shoe, _ring, _ball, _cone, _disc;
  final _numbers = <Actor, Node>{};
  final _stands = <(Node, double)>[];
  final _seen = <_V>[];
  double? _posed;

  Arena._(this.play, this.backdrop, [Acting? acting])
    : acting = acting ?? Acting(play);

  /// Throws when this device cannot show 3D. Shows the style of the play
  /// unless another [style] is asked for.
  static Future<Arena> open(
    Play play, {
    required bool dark,
    bool film = false,
    bool study = false,
    String? style,
  }) async {
    // Work on a copy, so that later edits cannot disturb a running animation.
    final copy = Play.parse(play.toJson())..called = {...play.names};
    final arena = (style ?? play.look.style) == Look.cinema
        ? await Cinema.create(copy, film)
        : Arena._(
            copy,
            dark ? const ui.Color(0xff0e1412) : const ui.Color(0xfff3f6f3),
          );
    arena._study = study;
    await Scene.initializeStaticResources();
    // A film needs every frame, a screen may skip one when the GPU is behind.
    // Android keeps the engine's one frame: a second blocks the app there.
    if (film) {
      arena._scene.maxGpuFramesInFlight = 0;
    } else if (defaultTargetPlatform != TargetPlatform.android) {
      arena._scene.maxGpuFramesInFlight = 2;
    }
    await arena._build();
    if (!film)
      arena._scene.repaintRequested.listenable.addListener(arena._wake);
    return arena;
  }

  /// Asks for another paint after a skipped frame.
  final _redraw = Redraw();
  Listenable get wake => _redraw;
  bool _painting = false;
  void _wake() {
    // Node mutations during this paint are already visible in this frame.
    if (!_painting) _redraw.request();
  }

  /// Draws one picture nobody sees, so that the first real one comes quickly.
  Future<void> rehearse() async {
    const size = Size(192, 108);
    final r = ui.PictureRecorder();
    paint(ui.Canvas(r), size, 0, Seat.first(play.full).angles(play.full));
    final p = r.endRecording(), image = await p.toImage(192, 108);
    image.dispose();
    p.dispose();
  }

  void dispose() {
    _scene.repaintRequested.listenable.removeListener(_wake);
    _redraw.dispose();
    _scene.dispose();
  }

  Future<void> _build() async {
    _scene.toneMapping = ToneMappingMode.linear;
    // Left to itself the engine skips smoothing on phones.
    _scene.antiAliasingMode = AntiAliasingMode.msaa;
    final solid = await loadFmatMaterial(
      _study ? 'assets/footwork_kit.fmat' : 'assets/figure.fmat',
    );
    final shade = await loadFmatMaterial(
      _study ? 'assets/footwork_parquet.fmat' : 'assets/shade.fmat',
    );
    if (_study) _boardsLit = shade;
    _contact = _Part(
      _scene,
      _pool(),
      await loadFmatMaterial('assets/contact.fmat'),
    );
    await _addWall();
    await _floor(shade, solid);
    _hoops(solid);
    if (play.look.fans && !Bench.without('fans')) {
      _crowd = _Bleachers(
        this,
        solid,
        await loadFmatMaterial('assets/fans.fmat'),
      );
    }
    _Part part(void Function(_Shape s) draw, [bool shadow = true]) {
      final s = _Shape();
      draw(s);
      return _Part(_scene, s, solid, shadow ? shade : null);
    }

    _cord = part((s) => s.tube(_V.zero(), _V(0, -1, 0), .006, sides: 5), false);
    _torso = part(
      (s) => s.rings(
        _uniform
            ? const [
                (.58, .001, .001, 0),
                (.576, .07, .059, 0),
                (.555, .137, .083, 0),
                (.536, .183, .095, 0),
                (.496, .202, .105, 0),
                (.43, .213, .12, -.002),
                (.38, .209, .124, -.002),
                (.31, .196, .12, 0),
                (.215, .169, .112, 0),
                (.145, .166, .11, 0),
                (.113, .17, .115, 0),
                (.104, .168, .113, 0),
                (.085, .176, .118, 0),
                (.057, .168, .116, 0),
                (.039, .162, .11, 0),
                (.018, .155, .106, 0),
                (.016, .001, .001, 0),
              ]
            : const [
                (.585, .001, .001, 0),
                (.58, .06, .05, 0),
                (.559, .113, .071, 0),
                (.543, .156, .085, 0),
                (.52, .185, .095, 0),
                (.49, .202, .105, 0),
                (.46, .207, .112, 0),
                (.36, .2, .122, 0),
                (.29, .187, .119, 0),
                (.22, .170, .112, 0),
                (.14, .16, .11, 0),
                (.08, .157, .108, 0),
                (-.02, .162, .112, 0),
                (-.04, .001, .001, 0),
              ],
        sides: 30,
        square: 2.5,
      ),
    );
    _trim = part((s) {
      if (_study) _StudyKit.trim(s);
      if (_uniform) {
        // Bound V neck, shoulder tape and a woven waistband.
        for (final sign in [-1, 1]) {
          s.tube(_V(0, .456, -.121), _V(sign * .081, .543, -.085), .009);
          s.tube(_V(sign * .081, .543, -.085), _V(sign * .086, .575, 0), .009);
          s.tube(_V(sign * .086, .575, 0), _V(sign * .081, .543, .085), .009);
          s.tube(_V(sign * .081, .543, .085), _V(0, .524, .105), .009);
          s.tube(_V(sign * .154, .54, -.061), _V(sign * .164, .548, 0), .008);
          s.tube(_V(sign * .164, .548, 0), _V(sign * .154, .54, .061), .008);
        }
      } else {
        s.torus(.078, .006, at: _V(0, .565, 0));
      }
      s.rings(
        const [(.059, .171, .12, 0), (.045, .17, .12, 0)],
        sides: 28,
        square: 2.5,
      );
    }, false);
    _pelvis = part(
      (s) => s.rings(
        const [
          (.08, .001, .001, 0),
          (.075, .15, .1, 0),
          (.0, .17, .122, 0),
          (-.07, .172, .125, 0),
          (-.12, .13, .1, 0),
          (-.13, .001, .001, 0),
        ],
        sides: 24,
        square: 2.4,
      ),
    );
    _head = part((s) {
      s.rings(const [
        (.055, .058, .06, 0),
        (-.035, .051, .056, 0),
        (-.123, .064, .068, .003),
      ]);
      if (_uniform) {
        for (final sign in [-1, 1]) {
          s.sphere(.015, _V(.096 * sign, .122, .01), 1.85, 12);
        }
      }
      // A soft jaw and a rounded crown, with no facial features.
      s.rings(
        const [
          (.26, .001, .001, 0),
          (.257, .029, .035, 0),
          (.246, .055, .064, 0),
          (.228, .076, .085, 0),
          (.204, .091, .102, 0),
          (.175, .098, .111, 0),
          (.14, .099, .113, 0),
          (.103, .094, .108, -.004),
          (.074, .085, .097, -.013),
          (.045, .074, .081, -.024),
          (.021, .061, .061, -.036),
          (.006, .041, .039, -.049),
          (.001, .02, .02, -.052),
          (0, .001, .001, -.052),
        ],
        sides: 28,
        square: 2.12,
      );
    });
    _upper = part((s) {
      if (!_uniform) {
        s.bone(.3, .069, .046);
        return;
      }
      s.rings(const [
        (.076, .001, .001, 0),
        (.07, .033, .036, 0),
        (.056, .054, .056, 0),
        (.03, .07, .07, 0),
        (0, .077, .078, 0),
        (-.048, .074, .077, 0),
        (-.09, .064, .069, 0),
        (-.145, .059, .068, -.002),
        (-.174, .058, .067, -.003),
        (-.23, .05, .055, 0),
        (-.274, .047, .046, 0),
        (-.305, .047, .047, 0),
        (-.33, .038, .038, 0),
        (-.347, .001, .001, 0),
      ], sides: 22);
    });
    _fore = part((s) => s.bone(.25, .046, .031));
    _Part palm(double sign) => part((s) {
      final thumb = _V(sign * .061, -.023, .028);
      s.tube(_V(sign * .025, .031, 0), thumb, .014);
      s.sphere(.014, thumb, 1, 10);
      if (_study) {
        _StudyKit.pads(s, sign);
        final pad = _V(sign * .038, .006, .02);
        s.sphere(.018, pad, 1.58, 14);
        s.tube(pad, thumb, .013, sides: 12);
      } else if (_uniform) {
        for (int i = 0; i < 4; i++) {
          final x = (i - 1.5) * .021 * sign;
          final tip = _V(x * 1.22, -const [.076, .094, .1, .091][i], .017);
          final knuckle = _V(x * 1.16, tip.y + .03, .006);
          s.tube(_V(x, -.009, 0), knuckle, .011, sides: 7);
          s.tube(knuckle, tip, .01, sides: 7);
          s.sphere(.01, tip, 1, 8);
        }
      }
      s.rings(
        [
          (.075, .012, .014, 0),
          (.057, .032, .025, 0),
          (.02, .047, .026, 0),
          (-.018, .044, .019, 0),
          if (_uniform)
            (-.032, .001, .001, 0)
          else ...const [
            (-.028, .045, .022, 0),
            (-.066, .034, .016, .006),
            (-.082, .012, .009, .012),
            (-.084, .001, .001, .012),
          ],
        ],
        sides: 16,
        square: 2.5,
      );
    });
    if (_study) _joints = part(_StudyKit.finger, false);
    _hand = palm(1);
    _otherHand = palm(-1);
    // In close views both bones end in the same ball, so the knee has no ridge.
    List<(double, double, double, double)> joint(double y, int way) => [
      for (int i = 0; i <= 8; i++)
        (
          y + way * .065 * math.cos(math.pi / 16 * i),
          math.max(.001, .065 * math.sin(math.pi / 16 * i)),
          math.max(.001, .065 * math.sin(math.pi / 16 * i)),
          0,
        ),
    ];
    _thigh = part(
      (s) => _study
          ? s.rings([
              (.08, .001, .001, 0),
              (.06, .053, .053, 0),
              (0, .082, .084, 0),
              (-.08, .079, .084, -.003),
              (-.16, .073, .078, -.004),
              (-.22, .067, .071, -.002),
              ...joint(-.29, -1).reversed,
            ], sides: 28)
          : s.bone(.29, .08, .063),
    );
    _shin = part(
      (s) => s.rings([
        if (_study)
          ...joint(0, 1)
        else ...const [
          (.062, .001, .001, 0),
          (.05, .042, .044, 0),
          (.028, .057, .058, 0),
          (.0, .064, .066, 0),
        ],
        (-.055, .061, .063, 0),
        (-.105, .062, .07, .007),
        (-.153, .063, .071, .011),
        (-.194, .058, .066, .013),
        (-.244, .05, .058, .01),
        (-.31, .04, .046, .006),
        (-.39, .035, .038, 0),
        (-.448, .04, .042, 0),
        (-.478, .027, .027, 0),
        (-.487, .001, .001, 0),
      ], sides: _study ? 28 : 22),
    );
    _sock = part((s) {
      s.rings(
        _uniform
            ? const [
                (-.263, .052, .064, .008),
                (-.27, .052, .064, .008),
                (-.29, .047, .057, .007),
                (-.37, .041, .046, 0),
                (-.416, .044, .046, 0),
                (-.45, .044, .046, 0),
              ]
            : const [
                (-.378, .04, .044, 0),
                (-.43, .044, .045, 0),
                (-.45, .043, .045, 0),
              ],
      );
      if (_study) _StudyKit.sock(s);
    }, false);
    _cuff = part((s) {
      s.rings(const [(-.25, .107, .114, 0), (-.267, .108, .115, 0)]);
      if (_uniform) {
        s.rings(const [(-.272, .107, .115, 0), (-.28, .107, .114, 0)]);
        for (final sign in [-1, 1]) {
          s.tube(_V(sign * .094, -.028, 0), _V(sign * .104, -.252, 0), .009);
        }
      }
    }, false);
    _short = part(
      (s) => s.rings(const [
        (.05, .001, .001, 0),
        (.04, .06, .07, 0),
        (.0, .096, .106, 0),
        (-.15, .103, .11, 0),
        (-.24, .104, .11, 0),
        (-.277, .105, .111, 0),
        (-.286, .103, .109, 0),
        (-.287, .08, .08, 0),
      ]),
    );
    _shoe = part(
      (s) => s.rings(
        const [
          (.115, .001, .001, .05),
          (.112, .036, .042, .055),
          (.094, .043, .051, .055),
          (.082, .045, .073, .037),
          (.06, .048, .118, .0),
          (.049, .052, .137, -.003),
          (.036, .056, .146, -.005),
          (.019, .056, .146, -.004),
          (.006, .055, .144, -.003),
          (.0, .05, .133, 0),
          (.0, .001, .001, 0),
        ],
        sides: 20,
        square: 2.4,
      ),
    );
    _sole = part((s) {
      if (_study) return _StudyKit.shoe(s);
      s.rings(
        const [
          (.029, .057, .148, -.004),
          (.014, .059, .149, -.004),
          (.006, .057, .146, -.004),
          (.001, .054, .141, -.003),
        ],
        sides: 24,
        square: 2.5,
      );
      if (_uniform) {
        for (int i = 0; i < 4; i++) {
          final y = .093 - i * .008, z = -.018 - i * .021;
          s.tube(_V(-.031, y, z), _V(.031, y, z - .014), .004);
          s.tube(_V(.031, y, z), _V(-.031, y, z - .014), .004);
        }
        for (final sign in [-1, 1]) {
          s.tube(
            _V(sign * .051, .036, -.018),
            _V(sign * .042, .073, .064),
            .008,
          );
        }
      }
    }, false);
    _ring = part((s) => s.washer(.432, .477, sides: 64), false);
    _ball = part((s) => _leather(s, close: _study));
    _cone = part(_pylon);
    _disc = part(_marker);
    await _numerals();
    _look();
    _pose(0);
  }

  // The same painting as in 2D, on a floor with a darker rim around it.
  double get _deep => play.full ? 28 : 14;
  Rect get _area => Rect.fromLTRB(-1.6, -2.6, 16.6, play.full ? 30.6 : 15.2);
  Future<void> _floor(FmatMaterial shade, Material solid) async {
    final ground = await Floors.all.load(play.look.floor);
    final area = _area;
    final k = math.min(162.0, 4096 / area.longestSide);
    final w = (area.width * k).round(), h = (area.height * k).round();
    final r = ui.PictureRecorder(), c = ui.Canvas(r);
    c.scale(w / area.width, h / area.height);
    c.translate(-area.left, -area.top);
    final base = ground?.average ?? Color(surfaces[play.look.tone][1]);
    final rim = play.look.floor == Floors.fiba
        ? surround
        : Color.lerp(base, navy, ground == null ? .1 : .3)!;
    c.drawPaint(fill(rim));
    c.save();
    c.clipRect(Rect.fromLTRB(-.7, -.7, 15.7, _deep + .7));
    floor(c, play.look, play.full, false, hoops: false);
    c.restore();
    final picture = r.endRecording(), image = await picture.toImage(w, h);
    picture.dispose();
    final texture = await Texture2D.fromImage(image);
    image.dispose();
    shade.parameters.setTextureSource('ground', texture);
    shade.parameters.setVec4(
      'area',
      vm.Vector4(area.left, area.top, area.width, area.height),
    );
    _scene.add(
      Node(
        mesh: Mesh(PlaneGeometry(width: area.width, depth: area.height), shade),
      )..position = _V(area.center.dx, 0, area.center.dy),
    );
    final slab = _Shape()..color = Color.lerp(rim, navy, .35)!;
    slab.box(_V(area.left, -.35, area.top), _V(area.right, -.003, area.bottom));
    slab.color = Color.lerp(rim, navy, .72)!;
    slab.box(
      _V(area.left + .045, -.41, area.top + .045),
      _V(area.right - .045, -.35, area.bottom - .045),
    );
    slab.color = Color.lerp(rim, white, .42)!;
    slab.box(
      _V(area.left - .003, -.062, area.top - .003),
      _V(area.right + .003, -.045, area.bottom + .003),
    );
    _scene.add(Node(mesh: Mesh(slab.build(), solid)));
    if (!_study) await _highlights(shade);
  }

  /// The highlights of every slide that has some, as pictures the floor
  /// takes in, so that light and shadows fall on them as on the court. Texts
  /// are painted for all four sides, to be read from wherever one looks.
  final _marks = <int, (List<Texture2D>, Rect)>{};
  FmatMaterial? _marked;
  Future<void> _highlights(FmatMaterial ground) async {
    final done = <String, (List<Texture2D>, Rect)>{};
    for (final (i, s) in play.slides.indexed) {
      if (s.highlights.isEmpty) continue;
      final key = jsonEncode(s.highlights);
      if (done[key] case final same?) {
        _marks[i] = same;
        continue;
      }
      // Only as much of the floor as they need.
      final area = s.highlights
          .map(spread)
          .reduce((a, b) => a.expandToInclude(b))
          .intersect(_area);
      final k = math.min(110.0, 2048 / area.longestSide);
      final w = (area.width * k).ceil(), h = (area.height * k).ceil();
      final sides = s.highlights.any((h) => h.text.isNotEmpty) ? 4 : 1;
      final pictures = <Texture2D>[];
      for (var side = 0; side < sides; side++) {
        final r = ui.PictureRecorder(), c = ui.Canvas(r);
        c.scale(w / area.width, h / area.height);
        c.translate(-area.left, -area.top);
        for (final mark in s.highlights) {
          highlight(c, mark, turn: side * math.pi / 2);
        }
        final picture = r.endRecording(), image = await picture.toImage(w, h);
        picture.dispose();
        pictures.add(await Texture2D.fromImage(image));
        image.dispose();
      }
      _marks[i] = done[key] = (pictures, area);
    }
    if (_marks.isNotEmpty) _marked = ground;
  }

  /// Lays out what belongs to the slide at [t]. All of a slide comes and goes
  /// together, unless the slide beside it shows the same.
  void _mark(double t, PerspectiveCamera view) {
    final ground = _marked;
    if (ground == null) return;
    final (i, u) = acting.movie.sample(math.max(0, t * 1000 - .01));
    final plan = acting.movie.plans[i];
    var show = 0.0;
    if (_marks[i] case (final pictures, final area)) {
      final back = view.position - view.target;
      // Upwards in a text points away from whoever looks.
      final side = (math.atan2(back.x, -back.z) / (math.pi / 2)).round() + 2;
      ground.parameters
        ..setTextureSource('marks', pictures[side % pictures.length])
        ..setVec4(
          'marksat',
          vm.Vector4(area.left, area.top, area.width, area.height),
        );
      show = plan.stage.highlights
          .map((h) => plan.shows(h, u))
          .reduce(math.max);
    }
    ground.parameters.setVec4('marked', vm.Vector4(show, 0, 0, 0));
  }

  void _hoops(Material solid) {
    for (final far in [false, if (play.full) true]) {
      // The court repeats itself, turned around its centre.
      final turn = far
          ? (_place(_V(15, 0, 28), math.pi))
          : vm.Matrix4.identity();
      final stand = _Shape()..color = _wall;
      stand.box(_V(7.25, 0, -2.45), _V(7.75, .32, -1.35));
      stand.box(_V(7.39, .3, -2.1), _V(7.61, 2.95, -1.88));
      stand.tube(_V(7.5, 2.85, -2), _V(7.5, 3.3, 1.1), .06);
      stand.tube(_V(7.5, 2, -2), _V(7.5, 3, .95), .035);
      stand.color = const ui.Color(0xff1b6a4d);
      stand.box(_V(7.32, .3, -1.9), _V(7.68, 2.1, -1.76));
      stand.color = const ui.Color(0xff354956);
      for (final side in [-1, 1]) {
        final x = 7.5 + side * .79;
        stand.tube(_V(7.5, 3.16, .19), _V(x, 3.78, 1.14), .026);
        stand.tube(_V(7.5, 3.03, .22), _V(x, 3.0, 1.14), .022);
        stand.box(_V(x - .036, 2.94, 1.115), _V(x + .036, 3.9, 1.166));
        stand.box(
          _V(7.5 + side * .24 - .065, .005, -2.53),
          _V(7.5 + side * .24 + .065, .12, -1.29),
        );
      }
      stand.box(_V(6.56, 2.85, 1.105), _V(8.44, 2.92, 1.226));
      stand.box(_V(7.335, .14, -1.76), _V(7.665, 1.85, -1.69));
      final board = _Shape()..color = const ui.Color(0xfff7faf9);
      // FIBA: 1.80 by 1.05 m, its lower edge 2.90 m up, 1.20 m inside.
      const front = 1.2, back = 1.17;
      void bar(double x, double y, double x2, double y2) =>
          board.box(_V(x, y, back - .004), _V(x2, y2, front + .004));
      bar(6.6, 2.9, 8.4, 2.95);
      bar(6.6, 3.9, 8.4, 3.95);
      bar(6.6, 2.95, 6.65, 3.9);
      bar(8.35, 2.95, 8.4, 3.9);
      final square = _Shape()..color = const ui.Color(0xffc33e37);
      void mark(double x, double y, double x2, double y2) =>
          square.box(_V(x, y, back - .004), _V(x2, y2, front + .004));
      mark(7.205, 3.05, 7.795, 3.1);
      mark(7.205, 3.45, 7.795, 3.5);
      mark(7.205, 3.1, 7.255, 3.45);
      mark(7.745, 3.1, 7.795, 3.45);
      board.color = const ui.Color(0xffd86821);
      const centre = 1.575;
      board.torus(.235, .01, at: _V(7.5, rimHeight, centre));
      board.box(_V(7.42, 3.0, 1.19), _V(7.58, 3.06, 1.34));
      board.box(_V(7.4, 2.965, 1.19), _V(7.6, 3.11, 1.234));
      for (final sign in [-1, 1]) {
        board.tube(
          _V(7.5 + .07 * sign, 2.985, 1.226),
          _V(7.5 + .152 * sign, 3.05, 1.395),
          .011,
        );
      }
      for (int k = 0; k < 12; k++) {
        final a = k * math.pi / 6;
        board.sphere(
          .012,
          _V(7.5 + .234 * math.cos(a), 3.041, centre + .234 * math.sin(a)),
          1.28,
          8,
        );
      }
      final glass = _Shape();
      glass.quad(
        _V(6.65, 2.95, front),
        _V(8.35, 2.95, front),
        _V(8.35, 3.9, front),
        _V(6.65, 3.9, front),
      );
      Node add(Mesh mesh) {
        final n = Node(mesh: mesh)..localTransform = turn;
        _scene.add(n);
        return n;
      }

      add(Mesh(board.build(), solid));
      final pane = UnlitMaterial()
        ..baseColorFactor = vm.Vector4(.85, .92, .95, .3)
        ..alphaMode = AlphaMode.blend
        ..doubleSided = true;
      for (final mesh in [
        Mesh(stand.build(), solid),
        Mesh(square.build(), solid),
        Mesh(glass.build(), pane),
      ]) {
        _stands.add((add(mesh), far ? 1.0 : -1.0));
      }
    }
  }

  // Numbers for the front and back of every shirt, on one picture.
  Future<void> _numerals() async {
    final people = acting.actors.where((a) => a.person).toList();
    if (people.isEmpty) return;
    final columns = math.min(8, people.length);
    final rows = (people.length / columns).ceil();
    final sheet = UnlitMaterial(
      colorTexture: await _digits(people, columns, rows),
    )..alphaMode = AlphaMode.blend;
    for (final (i, a) in people.indexed) {
      final u = (i % columns) / columns, v = (i ~/ columns) / rows;
      final du = 1 / columns, dv = 1 / rows;
      const size = .128, y = .326, z = .129;
      final node = Node(
        mesh: Mesh(
          MeshGeometry.fromArrays(
            positions: Float32List.fromList([
              // The front is seen from ahead, where right is left.
              size, y - size, -z, -size, y - size, -z, //
              -size, y + size, -z, size, y + size, -z,
              -size, y - size, z, size, y - size, z,
              size, y + size, z, -size, y + size, z,
            ]),
            texCoords: Float32List.fromList([
              for (int side = 0; side < 2; side++) ...[
                u, v + dv, u + du, v + dv, u + du, v, u, v, //
              ],
            ]),
            indices: const [0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7],
          ),
          sheet,
        ),
      )..frustumCulled = false;
      _scene.add(node);
      _numbers[a] = node;
    }
  }

  Future<Texture2D> _digits(
    List<Actor> people,
    int columns,
    int rows, [
    int cell = 128,
  ]) async {
    final w = columns * cell, h = rows * cell;
    final r = ui.PictureRecorder(), c = ui.Canvas(r);
    for (final (i, a) in people.indexed) {
      final p = a.piece;
      final text = TextPainter(
        text: TextSpan(
          text: p.kind == 'Coach' ? 'C' : shirtOf(play, p),
          style: TextStyle(
            fontFamily: 'Figtree',
            fontSize: cell * 100 / 128,
            fontWeight: p.style == 'Regular'
                ? FontWeight.w500
                : FontWeight.w800,
            fontStyle: p.style == 'Italic'
                ? FontStyle.italic
                : FontStyle.normal,
            color: p.ink == null ? white : Color(p.ink!),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      c.save();
      c.translate((i % columns + .5) * cell, (i ~/ columns + .5) * cell);
      c.scale(math.min(1, (cell - 12 * cell / 128) / text.width));
      text.paint(c, Offset(-text.width / 2, -text.height / 2));
      text.dispose();
      c.restore();
    }
    final picture = r.endRecording(), image = await picture.toImage(w, h);
    picture.dispose();
    final texture = await Texture2D.fromImage(image);
    image.dispose();
    return texture;
  }

  // Split each panel diagonally into diamonds. Keep the top twelve
  // loops pinned, send a pulse down the mesh, then damp the recoil.
  void _nets(double t, StudyFrame? study) {
    final makes = study == null ? acting.makes : <BasketHit>[?study.hit];
    final hits = makes.where((h) => t >= h.time && t < h.time + 1.05);
    if (_netResting && hits.isEmpty) return;
    _netResting = hits.isEmpty;
    _cord.begin();
    final cotton = vm.Vector4(.93, .97, 1, 1);
    void tie(_V a, _V b) {
      _cord.put(
        _along(a, b, _V(1, 0, 0))..scaleByDouble(1, (a - b).length, 1, 1),
        cotton,
      );
    }

    for (final h in hoops(play.full)) {
      final hit = hits.where((m) => m.rim == h).lastOrNull;
      var last = <_V>[];
      for (int row = 0; row <= 5; row++) {
        final depth = row / 5;
        final dt = hit == null
            ? 0.0
            : math.max(0.0, t - hit.time - depth * .047);
        final pull = math.sin(dt * 19) * math.exp(-dt * 5.8) * depth;
        final sway = hit == null
            ? Offset.zero
            : Offset.fromDirection(hit.direction, pull * .13);
        final radius =
            const [.234, .193, .165, .141, .129, .124][row] + .086 * pull;
        final ring = [
          for (int j = 0; j < 12; j++)
            _V(
              h.dx + sway.dx + math.cos((j + row * .5) * math.pi / 6) * radius,
              rimHeight - .009 - depth * .417 - .14 * pull,
              h.dy + sway.dy + math.sin((j + row * .5) * math.pi / 6) * radius,
            ),
        ];
        if (row > 0) {
          for (int k = 0; k < 12; k++) {
            tie(last[k], ring[k]);
            tie(last[k], ring[(k + 11) % 12]);
            if (row == 5) tie(ring[k], ring[(k + 1) % 12]);
          }
        }
        last = ring;
      }
    }
    _cord.end();
  }

  void _pose(double t, [StudyFrame? study]) {
    if (study == null && _posed == t) return;
    _posed = t;
    _nets(t, study);
    final parts = [
      ?_joints, _contact, _trim, _cuff, _sock, _sole,
      _torso,
      _pelvis,
      _head,
      _upper,
      _fore,
      _hand,
      _otherHand,
      _thigh,
      _shin, //
      _short, _shoe, _ring, _ball, _cone, _disc,
    ];
    for (final p in parts) {
      p.begin();
    }
    final white = vm.Vector4(1, 1, 1, 1);
    void contact(
      _V at,
      double x,
      double z,
      double opacity, [
      double angle = 0,
    ]) {
      _contact.put(
        _place(_V(at.x, .012, at.z), angle)..scaleByDouble(x, 1, z, 1),
        vm.Vector4(opacity, 0, 0, 1),
      );
    }

    for (final (index, a) in acting.actors.indexed) {
      final here = study == null ? a.here(t) : index < study.players.length;
      _numbers[a]?.visible = here;
      if (!here) continue;
      final at = a.place(t), piece = a.piece;
      if (!a.person) {
        (piece.kind == 'Cone' ? _cone : _disc).put(
          _place(_V(at.dx, 0, at.dy)),
          white,
        );
        continue;
      }
      final defense = piece.kind == 'Defense', coach = piece.kind == 'Coach';
      final team = piece.fill == null
          ? (defense ? red : blue)
          : Color(piece.fill!);
      final shirt = _linear(team), pants = _linear(team, .62);
      // Defenders are dark mannequins and attackers light ones, whatever
      // color the coach gave them.
      final body = _linear(
        coach || _uniform
            ? _grey
            : defense
            ? _dark
            : _skin,
      );
      final cloth = coach ? _linear(_dark) : pants;
      final p = study?.players[index] ?? a.pose(t);
      contact(p.hips, .69, .62, .29);
      final front = _V(math.sin(p.yaw), 0, -math.cos(p.yaw));
      final chestFront = _V(math.sin(p.chestYaw), 0, -math.cos(p.chestYaw));
      final chest = _along(p.hips + p.spine * .53, p.hips, -chestFront)
        ..setTranslation(p.hips);
      _torso.put(chest, shirt);
      final trim = team.computeLuminance() > .68 ? _linear(_dark) : white;
      _trim.put(chest, trim);
      _numbers[a]!.localTransform = chest;
      _pelvis.put(_along(p.hips, p.hips - p.spine, -front), cloth);
      _head.put(
        _place(p.neck + p.spine * .072, p.headYaw)
          ..rotateX(p.gaze - .24 * p.lean),
        body,
      );
      if (study == null) _ring.put(_place(_V(at.dx, .016, at.dy)), shirt);
      for (int s = 0; s < 2; s++) {
        final out = -chestFront;
        _upper.put(_along(p.shoulder[s], p.elbow[s], out), body);
        final wrist = p.hand[s] - p.fingers[s] * .056;
        _fore.put(
          _along(p.elbow[s], wrist, out)
            ..scaleByDouble(1, (p.elbow[s] - wrist).length / .25, 1, 1),
          body,
        );
        final palm = _along(p.hand[s], p.hand[s] + p.fingers[s], p.palm[s]);
        (s == 0 ? _hand : _otherHand).put(palm, body);
        if (_joints case final digits?)
          _StudyKit.poseHand(digits, palm, s, study?.ball, t, body);
        final f = p.foot[s];
        contact(f.sole, .145, .25, .68 / (1 + f.sole.y * 20), f.yaw);
        final knee = -_V(math.sin(f.yaw), 0, -math.cos(f.yaw));
        // Start inside the short leg so the round cap cannot poke through
        // the waistband when the knee drives up.
        _thigh.put(
          _along(p.hip[s], p.knee[s], -front)..translateByDouble(0, -.16, 0, 1),
          coach ? cloth : body,
        );
        final thigh = _along(p.hip[s], p.knee[s], -front);
        _short.put(thigh, cloth);
        _cuff.put(thigh, trim);
        final shin = _along(p.knee[s], f.ankle, knee);
        _shin.put(shin, coach ? cloth : body);
        if (!coach) _sock.put(shin, white);
        final shoe = _place(f.sole, f.yaw)
          ..translateByDouble(0, 0, -.15, 1)
          ..rotateX(-f.pitch)
          ..translateByDouble(0, 0, .15, 1);
        _shoe.put(
          shoe,
          _study && !defense
              ? _linear(shoeColors[s])
              : _uniform
              ? shirt
              : defense
              ? _linear(const ui.Color(0xff14181b))
              : white,
        );
        _sole.put(shoe, _uniform ? white : shirt);
        if (_study) {
          contact(
            shoe.transform3(_V(0, 0, -.076)),
            .091,
            .139,
            .82 / (1 + f.sole.y * 60),
            f.yaw,
          );
          contact(
            shoe.transform3(_V(0, 0, .077)),
            .079,
            .115,
            .72 / (1 + f.sole.y * 60 + f.pitch * 15),
            f.yaw,
          );
        }
      }
    }
    if ((study == null ? acting.ball(t) : study.ball) case final ball?) {
      contact(
        ball,
        .22,
        .22,
        .76 / (1 + math.max(0.0, ball.y - ballSize) * 10),
      );
      final spin = study?.spin ?? acting.spin(t);
      _ball.put(
        _place(ball)
          ..rotateY(.63)
          ..rotateX(.5 - spin),
        white,
      );
    }
    for (final p in parts) {
      p.end();
    }
    _screens(t, study);
  }

  _Part? _panes;

  /// The panes of light for screens, only when the play asks for them.
  Future<void> _addWall() async {
    if (!play.look.wall || _study || Bench.without('wall')) return;
    // Red runs across the pane and green up it, for the material to read.
    const across = .7, tall = 2.45;
    final g = MeshGeometry.fromArrays(
      positions: Float32List.fromList([
        -across, 0, 0, across, 0, 0, across, tall, 0, -across, tall, 0, //
      ]),
      normals: Float32List.fromList([0, 0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1]),
      colors: Float32List.fromList([
        0, 0, 0, 1, 1, 0, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, //
      ]),
      indices: [0, 1, 2, 0, 2, 3],
    );
    _panes = _Part._(
      _scene,
      g,
      await loadFmatMaterial('assets/wall.fmat'),
      null,
    );
  }

  /// Stands a pane across the way of each screen while it is set: it follows
  /// the screener's body, grows in as the screen is set and fades as they go.
  void _screens(double t, StudyFrame? study) {
    final wall = _panes;
    if (wall == null) return;
    wall.begin();
    if (study == null) {
      for (final a in acting.actors) {
        if (!a.person || !a.here(t)) continue;
        final k = smooth(a.screening(t));
        if (k < .02) continue;
        final at = a.place(t), yaw = a.bearing(t);
        // Just in front of the chest, where the defender runs into it.
        final front = _V(math.sin(yaw), 0, -math.cos(yaw)) * .36;
        wall.put(
          _place(_V(at.dx, 0, at.dy) + front, yaw)
            ..scaleByDouble(1, .88 + .12 * k, 1, 1),
          vm.Vector4(1, 1, 1, k),
        );
      }
    }
    wall.end();
  }

  // Everything that must stay in the picture: all players at all times, the
  // ball, and the hoops it goes to.
  void _look() {
    var low = const Offset(99, 99), high = const Offset(-99, -99);
    void floor(double x, double z) {
      low = Offset(math.min(low.dx, x), math.min(low.dy, z));
      high = Offset(math.max(high.dx, x), math.max(high.dy, z));
    }

    final near = hoops(play.full);
    final used = <Offset>{if (!play.full) near.first};
    for (double t = 0; t <= acting.total + .05; t += .1) {
      for (final a in acting.actors) {
        if (!a.here(t)) continue;
        final p = a.place(t);
        for (final (x, z) in const [
          (-.6, 0.0),
          (.6, 0.0),
          (0.0, -.6),
          (0.0, .6),
        ]) {
          _seen.add(_V(p.dx + x, 0, p.dy + z));
          _seen.add(_V(p.dx + x, a.person ? 2.1 : .5, p.dy + z));
        }
        floor(p.dx, p.dy);
      }
      if (acting.ball(t) case final b?) {
        _seen.add(b);
        for (final h in near) {
          if (b.y > 2.4 && (h - Offset(b.x, b.z)).distance < 3) used.add(h);
        }
      }
    }
    if (low.dx > high.dx) {
      floor(7.5, 1.6);
      floor(7.5, 9);
    }
    for (final h in used) {
      _seen.add(_V(h.dx - .9, 4, h.dy));
      _seen.add(_V(h.dx + .9, 4, h.dy));
      floor(h.dx, h.dy);
    }
    for (final s in play.slides) {
      for (final h in s.highlights) {
        final r = spread(h).intersect(_area);
        for (final p in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
          _seen.add(_V(p.dx, 0, p.dy));
        }
      }
    }
    // A single player still gets a good piece of court around them.
    final centre = Offset.lerp(low, high, .5)!,
        area = Rect.fromLTRB(0, 0, 15, _deep);
    final around = Rect.fromCenter(center: centre, width: 9, height: 9);
    final shown = around.intersect(area);
    for (final p in [
      shown.topLeft,
      shown.topRight,
      shown.bottomLeft,
      shown.bottomRight,
    ]) {
      _seen.add(_V(p.dx, 0, p.dy));
    }
    // Only the outermost points matter. Sorting out the rest once keeps the
    // camera cheap while it moves.
    final keep = <_V>{};
    for (int i = 0; i < 48; i++) {
      for (int j = -4; j <= 4; j++) {
        final a = i * math.pi / 24, e = j * math.pi / 9;
        final d = _V(
          math.cos(a) * math.cos(e),
          math.sin(e),
          math.sin(a) * math.cos(e),
        );
        keep.add(_seen.reduce((x, y) => x.dot(d) >= y.dot(d) ? x : y));
      }
    }
    _seen
      ..clear()
      ..addAll(keep);
  }

  /// The closest camera on that side which still shows the whole play.
  PerspectiveCamera camera((double, double) angles, double aspect) {
    // Tall screens have room to look from higher up.
    final turn = angles.$1, tilt = angles.$2 + (aspect < .85 ? .24 : 0);
    final back = _V(
      math.sin(turn) * math.cos(tilt),
      math.sin(tilt),
      -math.cos(turn) * math.cos(tilt),
    );
    // Tall pictures open up further, or everyone would be tiny.
    final fov = aspect >= 1.2 ? .62 : (aspect > .75 ? .75 : .95);
    final v = math.tan(fov / 2) * .94, h = math.tan(fov / 2) * aspect * .94;
    final right = _V(0, 1, 0).cross(back)..normalize();
    final up = back.cross(right);
    double a = -1e9, b = -1e9, c = -1e9, d = -1e9;
    for (final p in _seen) {
      final x = p.dot(right), y = p.dot(up), z = p.dot(back);
      a = math.max(a, x + h * z);
      b = math.max(b, -x + h * z);
      c = math.max(c, y + v * z);
      d = math.max(d, -y + v * z);
    }
    final away = math.max((a + b) / (2 * h), (c + d) / (2 * v));
    final eye = right * ((a - b) / 2) + up * ((c - d) / 2) + back * away;
    return PerspectiveCamera(
      position: eye,
      target: eye - back,
      fovRadiansY: fov,
      fovNear: math.max(.3, away * .06),
      fovFar: 160,
    );
  }

  /// Where the players stand and reach on a picture of [size] seen from
  /// [angles] between [from] and [to] seconds, from 0 to 1 across and down.
  Iterable<Offset> spots(
    double from,
    double to,
    (double, double) angles,
    Size size,
  ) sync* {
    final view = camera(angles, size.aspectRatio);
    final area = Size2D(size.width, size.height);
    for (int k = 0; k <= 5; k++) {
      final t = from + (to - from) * k / 5;
      for (final a in acting.actors) {
        if (!a.person || !a.here(t)) continue;
        final p = a.place(t);
        for (final high in const [0.0, 1.9]) {
          final uv = view.projectToScreenUv(_V(p.dx, high, p.dy), area);
          if (uv != null) yield Offset(uv.x, uv.y);
        }
      }
    }
  }

  void paint(
    ui.Canvas c,
    Size size,
    double seconds,
    (double, double) angles, {
    double? pixelRatio,
    PerspectiveCamera? lens,
    StudyFrame? study,
  }) {
    if (size.isEmpty) return;
    _behind(c, size);
    _painting = true;
    try {
      if (Bench.on) {
        Bench.painted++;
        Bench.pose.start();
      }
      _pose(seconds, study);
      Bench.pose.stop();
      final (turn, tilt) = angles;
      // From right behind a hoop, only its frame, rim and net stay in the way.
      for (final (node, end) in _stands) {
        node.visible = -math.cos(turn) * end < .78;
      }
      final view = lens ?? camera(angles, size.aspectRatio);
      if (study == null) _mark(seconds, view);
      Bench.fans.start();
      _crowd?.update(view.position, seconds);
      Bench.fans.stop();
      Bench.scene.start();
      _scene.render(
        view,
        c,
        viewport: Offset.zero & size,
        pixelRatio: pixelRatio == null ? null : math.max(1.25, pixelRatio),
      );
      Bench.scene.stop();
      if (study == null && play.names.isNotEmpty) _tags(c, size, seconds, view);
    } finally {
      _painting = false;
    }
  }

  /// The names over the heads, the nearest player's on top.
  void _tags(ui.Canvas c, Size size, double t, PerspectiveCamera view) {
    final area = Size2D(size.width, size.height);
    final font = (size.shortestSide * .026).clamp(11.0, 60.0);
    final all = <(double, Offset, Actor, String)>[];
    for (final a in acting.actors) {
      if (!a.person || a.piece.kind == 'Coach' || !a.here(t)) continue;
      final name = play.names[numberOf(a.piece)]?.name ?? '';
      if (name.isEmpty) continue;
      final p = a.pose(t);
      final top = _V(p.neck.x, p.neck.y + .46, p.neck.z);
      final uv = view.projectToScreenUv(top, area);
      if (uv == null) continue;
      all.add((
        (top - view.position).length,
        Offset(uv.x * size.width, uv.y * size.height),
        a,
        name,
      ));
    }
    all.sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, at, a, name) in all) {
      final p = a.piece;
      nameTag(
        c,
        name,
        at,
        font,
        above: true,
        within: Offset.zero & size,
        edge: p.fill == null
            ? (p.kind == 'Defense' ? red : blue)
            : Color(p.fill!),
      );
    }
  }

  void _behind(ui.Canvas c, Size size) {
    // Blended by the corners, since Impeller breaks this gradient in two.
    // The wall behind stays the app's own surface, a little deeper on top.
    final top = Color.lerp(backdrop, navy, backdrop.r < .5 ? .3 : .14)!;
    final low = Color.lerp(backdrop, navy, .03)!;
    c.drawVertices(
      ui.Vertices(
        ui.VertexMode.triangleStrip,
        [
          Offset.zero,
          Offset(size.width, 0),
          Offset(0, size.height),
          Offset(size.width, size.height),
        ],
        colors: [top, top, low, low],
      ),
      ui.BlendMode.dst,
      ui.Paint(),
    );
  }
}

/// The 3D animation as a video, from one place.
class Stadium extends Scenes {
  final Play play;
  final Seat view;

  /// The look of the 3D view, or the play's own.
  final String? style;
  Arena? _arena;
  double _seconds = 0;
  @override
  bool get prepared => _arena != null;
  Arena? get arena => _arena;
  Stadium(this.play, this.view, [this.style]);
  @override
  Future<void> prepare() async {
    _arena = await Arena.open(play, dark: false, film: true, style: style);
    _seconds = _arena!.acting.total / play.rate;
  }

  @override
  ui.Size get natural => const ui.Size(1920, 1080);
  @override
  double get seconds => _seconds;
  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    final arena = _arena!, r = ui.PictureRecorder();
    arena.paint(
      ui.Canvas(r),
      ui.Size(width.toDouble(), height.toDouble()),
      arena.acting.total * t,
      view.angles(play.full),
      pixelRatio: 1,
    );
    final p = r.endRecording(), image = await p.toImage(width, height);
    p.dispose();
    return image;
  }

  @override
  void dispose() {
    _arena?.dispose();
    _arena = null;
  }
}

/// Asks a view for another paint. A request in the middle of a frame waits
/// for its end: marking a view while it paints would paint it once more in
/// every following frame, which made the close views unusable.
class Redraw extends ChangeNotifier {
  bool _waiting = false, _gone = false;
  void request() {
    if (_gone) return;
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      if (_waiting) return;
      _waiting = true;
      binding.addPostFrameCallback((_) {
        _waiting = false;
        request();
      });
      return;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}
