part of 'arena.dart';

/// The sculpted player of tool/sculpt.dart, as one mesh for every part.
class _Statue {
  static const parts = ['skin', 'shirt', 'shorts', 'sock', 'shoe', 'sole'];

  // A device only needs the chosen kit and the levels it can display.
  final _meshes = <(bool, int), SkinnedGeometry>{};
  final _pieces = <(int, int, int, int, int)>[];
  ByteData? _data;
  final binds = <vm.Matrix4>[];

  static Future<_Statue>? _once;
  static Future<_Statue> load() => _once ??= _read().catchError((Object e) {
    _once = null;
    throw e;
  });

  static Future<_Statue> _read() async =>
      _Statue._(await rootBundle.load('assets/figure.bin'));

  _Statue._(ByteData d) {
    const little = Endian.little;
    final size = d.getUint32(0, little);
    final title = String.fromCharCodes(
      d.buffer.asUint8List(d.offsetInBytes + 4, size),
    );
    int at = 4 + size;
    double next() {
      final v = d.getFloat32(at, little);
      at += 4;
      return v;
    }

    for (int b = 0; b < Bone.count; b++) {
      final p = _V(next(), next(), next());
      final x = _V(next(), next(), next()), y = _V(next(), next(), next());
      final z = _V(next(), next(), next());
      binds.add(_matrix(p, vm.Matrix3.columns(x, y, z))..invert());
    }
    _data = d;
    for (final line in title.trim().split('\n')) {
      final w = line.split(' '), n = int.parse(w[2]), m = int.parse(w[3]);
      _pieces.add((parts.indexOf(w[0]), int.parse(w[1]), n, m, at));
      at += n * 26 + m * 2;
    }
  }

  SkinnedGeometry model(bool uniform, int detail) {
    final key = (uniform, detail);
    final found = _meshes[key];
    if (found != null) return found;
    final d = _data!;
    const little = Endian.little, stride = 26;
    final mine = [
      for (final p in _pieces)
        if (p.$2 == detail && (uniform || p.$1 != 1 && p.$1 != 2)) p,
    ];

    // Count only vertices referenced by the original visible triangles.
    // Preserve triangle order, source order and all input attributes.
    final used = Uint8List(mine.fold<int>(0, (n, p) => n + p.$3));
    final faces = Uint16List(mine.fold<int>(0, (n, p) => n + p.$4));
    int base = 0, end = 0;
    for (final (part, _, n, m, from) in mine) {
      final list = from + n * 26;
      bool hidden(int i) =>
          part == 0 && d.getUint8(from + i * 26 + 25) & (uniform ? 3 : 2) != 0;
      for (int i = 0; i < m; i += 3) {
        final a = d.getUint16(list + i * 2, little),
            b = d.getUint16(list + i * 2 + 2, little),
            c = d.getUint16(list + i * 2 + 4, little);
        if (hidden(a) && hidden(b) && hidden(c)) continue;
        used[base + a] = used[base + b] = used[base + c] = 1;
        faces[end++] = base + a;
        faces[end++] = base + b;
        faces[end++] = base + c;
      }
      base += n;
    }
    final id = Uint16List(used.length);
    int count = 0;
    for (int i = 0; i < used.length; i++) {
      if (used[i] != 0) id[i] = count++;
    }
    for (int i = 0; i < end; i++) {
      faces[i] = id[faces[i]];
    }
    final points = Float32List(count * stride);
    base = 0;
    for (final (part, _, n, _, from) in mine) {
      for (int i = 0; i < n; i++) {
        if (used[base + i] == 0) continue;
        final o = id[base + i] * stride, s = from + i * 26;
        for (int k = 0; k < 3; k++) {
          points[o + k] = d.getInt16(s + k * 2, little) / 16000;
          points[o + 3 + k] = d.getInt8(s + 6 + k) / 127;
        }
        points[o + 6] = d.getInt16(s + 18, little) / 16000;
        points[o + 7] = d.getInt16(s + 20, little) / 16000;
        points[o + 8] = d.getInt16(s + 22, little) / 16000;
        points[o + 9] = part.toDouble();
        final open = d.getUint8(s + (part == 0 && !uniform ? 9 : 24)) / 255;
        points[o + 10] = points[o + 11] = points[o + 12] = open;
        points[o + 13] = 1;
        for (int k = 0; k < 4; k++) {
          points[o + 18 + k] = d.getUint8(s + 10 + k).toDouble();
          points[o + 22 + k] = d.getUint8(s + 14 + k) / 255;
        }
      }
      base += n;
    }
    final mesh = SkinnedGeometry()
      ..uploadVertexData(points, count, Uint16List.sublistView(faces, 0, end));
    _meshes[key] = mesh;
    if (_meshes.length == 4) _data = null;
    return mesh;
  }
}

vm.Matrix4 _matrix(_V at, vm.Matrix3 m) => vm.Matrix4(
  m.entry(0, 0),
  m.entry(1, 0),
  m.entry(2, 0),
  0, //
  m.entry(0, 1),
  m.entry(1, 1),
  m.entry(2, 1),
  0, //
  m.entry(0, 2),
  m.entry(1, 2),
  m.entry(2, 2),
  0, //
  at.x,
  at.y,
  at.z,
  1,
);

/// One player: a skinned mesh, its bones and its colors.
class _Star {
  final Performer role;
  final FmatMaterial cloth;
  final root = Node();
  final bones = [for (int i = 0; i < Bone.count; i++) Node()];
  final Node body;
  _Star(this.role, this.cloth, SkinnedGeometry shape, _Statue statue)
    : body = Node(mesh: Mesh(shape, cloth)) {
    root.addAll(bones);
    body.skin = Skin()
      ..joints.addAll(bones)
      ..inverseBindMatrices.addAll(statue.binds);
    // Where a body is lies in its bones, which culling does not look at.
    body.frustumCulled = false;
  }
}

/// Judges playback by the time between frames on the screen. How long drawing
/// takes says little, because it also waits for the screen.
class Pace {
  static const late = Duration(milliseconds: 25);
  // The first second also prepares the shaders.
  int _frames = -60, _late = 0;

  /// True when nine of the last 60 frames came late, about 50 a second.
  bool stutters(Duration gap) {
    if (++_frames <= 0) return false;
    if (gap > late) _late++;
    if (_frames < 60) return false;
    final slow = _late >= 9;
    _frames = _late = 0;
    return slow;
  }
}

/// Release builds then leave every other kind of light out of the shaders.
final _lighting = SceneFeatures.define(const {SceneFeature.shadows});

/// The second style: captured movement and sculpted bodies in a dark arena
/// under warm lamps. The play itself comes from the same [Acting] logic.
class Cinema extends Arena {
  final bool film;
  final Captures _clips;
  final _Statue _statue;
  final _cast = <Actor, _Star>{};
  late final FmatMaterial _hall, _boards;
  int _detail = 0;

  Cinema._(Play play, this.film, this._clips, this._statue)
    : super._(
        play,
        const ui.Color(0xff07090d),
        // Arms at full stretch, and time to land and follow the shot.
        Acting(play, above: 2.42, finish: 2.5, settle: .9),
      );

  static Future<Captures>? _captures;
  static Future<Cinema> create(Play play, bool film) async {
    await Scene.initializeStaticResources();
    final clips = await (_captures ??= rootBundle
        .load('assets/motion.bin')
        .then(Captures.new));
    return Cinema._(play, film, clips, await _Statue.load());
  }

  @override
  Future<void> _build() async {
    // Phones get the lighter bodies and shadows from the start.
    final small = !film && defaultTargetPlatform == TargetPlatform.android;
    _detail = small ? 1 : 0;
    _scene.features = _lighting;
    _scene.antiAliasingMode = AntiAliasingMode.msaa;
    _scene.environmentSettings = EnvironmentSettings(
      environment: await _lamps(),
      // A close view shows faces turned away from the lamps too.
      environmentIntensity: _study ? 1.3 : .7,
      toneMapping: ToneMappingMode.aces,
      exposure: 1.12,
      colorGradingEnabled: true,
      contrast: 1.05,
      saturation: 1.06,
      bloomEnabled: !small,
      bloomThreshold: 1.1,
      bloomIntensity: .1,
      vignetteEnabled: true,
      vignetteIntensity: .42,
      vignetteRadius: .78,
      vignetteSmoothness: .6,
    );
    _scene.directionalLight = DirectionalLight(
      direction: _V(-.46, -.92, -.42),
      color: _V(1, .925, .81),
      intensity: 3.5,
      castsShadow: true,
      shadowCascadeCount: 1,
      // Close views of one or two people need fine shadows, not far ones.
      shadowMaxDistance: _study ? 16 : 46,
      shadowMapResolution: small ? 1536 : 4096,
      shadowSoftness: .055,
      shadowStrength: .96,
    );
    PhysicallyBasedMaterial plain(double rough, [double metal = 0]) =>
        PhysicallyBasedMaterial()
          ..roughnessFactor = rough
          ..metallicFactor = metal;
    final solid = plain(.55);
    _hall = await loadFmatMaterial('assets/hall.fmat');
    _boards = await loadFmatMaterial('assets/boards.fmat');
    _contact = _Part(
      _scene,
      _pool(),
      await loadFmatMaterial('assets/contact.fmat'),
    );
    await _floor(_boards, solid);
    _hoops(solid);
    if (play.look.fans) {
      final fans = await loadFmatMaterial('assets/fans.fmat');
      fans.parameters.setVec4('mood', vm.Vector4(.16, .17, .22, 1));
      _crowd = _Bleachers(
        this,
        plain(.9)..baseColorFactor = vm.Vector4(.16, .17, .2, 1),
        fans,
      );
    }
    _hallway(solid);
    _Part part(void Function(_Shape s) draw, Material pen) {
      final s = _Shape();
      draw(s);
      return _Part(_scene, s, pen);
    }

    _cord = part(
      (s) => s.tube(_V.zero(), _V(0, -1, 0), .0065, sides: 5),
      plain(.8),
    );
    _ball = part(_leather, plain(.62));
    _cone = part(_pylon, solid);
    _disc = part(_marker, solid);
    await _dress();
    _look();
    final mid = _seen.fold(_V.zero(), (a, b) => a + b) / (_seen.length + .0);
    _boards.parameters.setVec4(
      'pool',
      vm.Vector4(mid.x, mid.z, play.full ? 12.5 : 7.6, 1),
    );
    _pose(0);
  }

  /// What shines in the varnish and on the shoes: a dark hall with long
  /// warm lamps under the roof and a cool glow from one side.
  Future<EnvironmentMap> _lamps() async {
    const w = 128, h = 64;
    final pixels = Float32List(w * h * 4);
    for (int y = 0; y < h; y++) {
      final up = math.sin((.5 - (y + .5) / h) * math.pi);
      final flat = math.sqrt(1 - up * up);
      for (int x = 0; x < w; x++) {
        final a = 2 * math.pi * (x + .5) / w;
        var r = .1 + .12 * math.max(0, up), g = r * 1.05, b = r * 1.3;
        if (up < 0) {
          // Light thrown back by the floor.
          r = .23 * -up + .06;
          g = .175 * -up + .055;
          b = .12 * -up + .055;
        }
        if (up > .22) {
          final px = math.cos(a) * flat / up, pz = math.sin(a) * flat / up;
          final row = ((px + 40) % 1.3) - .65;
          if (row.abs() < .2 && px.abs() < 3 && pz.abs() < 3.4) {
            r += 3.4;
            g += 3.05;
            b += 2.5;
          }
        }
        final side = math.pow(math.max(0, math.cos(a - 3.9) * flat), 5) * .5;
        r += side * .55;
        g += side * .75;
        b += side;
        final o = (y * w + x) * 4;
        pixels[o] = r;
        pixels[o + 1] = g;
        pixels[o + 2] = b;
        pixels[o + 3] = 1;
      }
    }
    return EnvironmentMap.fromEquirectHdr(
      linearPixels: pixels,
      width: w,
      height: h,
    );
  }

  /// The floor of the hall, its dark walls and the rail around the court.
  void _hallway(Material solid) {
    final area = _area, mid = area.center;
    final reach = play.look.fans ? 30.0 : 24.0;
    final ground = _Shape()..color = const ui.Color(0xff1c2028);
    ground.quad(
      _V(mid.dx - 45, -.42, mid.dy - 45),
      _V(mid.dx - 45, -.42, mid.dy + 45),
      _V(mid.dx + 45, -.42, mid.dy + 45),
      _V(mid.dx + 45, -.42, mid.dy - 45),
    );
    // Far from the lamps, so it only shows a trace of them.
    _scene.add(
      Node(mesh: Mesh(ground.build(), UnlitMaterial()))
        ..shadowCastingMode = ShadowCastingMode.off,
    );
    final wall = _Shape();
    const sides = 48;
    _V at(int i, double y) => _V(
      mid.dx + math.cos(2 * math.pi * i / sides) * reach,
      y,
      mid.dy + math.sin(2 * math.pi * i / sides) * reach,
    );
    for (int i = 0; i < sides; i++) {
      wall.quad(at(i, -1), at(i + 1, -1), at(i + 1, 26), at(i, 26));
    }
    _hall.parameters.setVec4(
      'mid',
      vm.Vector4(mid.dx, mid.dy, reach, play.look.fans ? 1 : 0),
    );
    _scene.add(
      Node(mesh: Mesh(wall.build(), _hall))
        ..shadowCastingMode = ShadowCastingMode.off
        ..frustumCulled = false,
    );
    if (play.look.fans) return;
    final rail = _Shape()..color = const ui.Color(0xffb98a3e);
    for (int i = 0; i < sides; i++) {
      final a = at(i, 0) - _V(mid.dx, 0, mid.dy),
          b = at(i + 1, 0) - _V(mid.dx, 0, mid.dy);
      final c = _V(mid.dx, .62, mid.dy);
      rail.tube(a * .93 + c, b * .93 + c, .035, sides: 6);
    }
    _scene.add(
      Node(mesh: Mesh(rail.build(), solid))
        ..shadowCastingMode = ShadowCastingMode.off,
    );
  }

  @override
  void light(Offset at, double reach) => _boards.parameters.setVec4(
    'pool',
    vm.Vector4(at.dx, at.dy, math.max(6.5, reach * 1.15), 1),
  );

  Future<void> _dress() async {
    final people = acting.actors.where((a) => a.person).toList();
    if (people.isEmpty) return;
    final columns = math.min(8, people.length);
    final rows = (people.length / columns).ceil();
    final digits = await _digits(people, columns, rows, 256);
    final shape = _statue.model(_uniform, _detail);
    // Keep an adaptive change instant during live desktop playback.
    if (!film && _detail == 0) _statue.model(_uniform, 1);
    for (final (i, a) in people.indexed) {
      final p = a.piece, defense = p.kind == 'Defense';
      final coach = p.kind == 'Coach';
      final team = p.fill == null ? (defense ? red : blue) : Color(p.fill!);
      final pale = team.computeLuminance() > .5;
      final cloth = await loadFmatMaterial('assets/player.fmat');
      void set(String name, vm.Vector4 v) => cloth.parameters.setVec4(name, v);
      set('shirt', _linear(team));
      set('shorts', _linear(coach ? _dark : team, coach || _uniform ? 1 : .7));
      set('trim', _linear(pale ? _dark : const ui.Color(0xfff2f0ea)));
      set(
        'body',
        _linear(
          coach || _uniform
              ? const ui.Color(0xff9a9c9e)
              : defense
              ? const ui.Color(0xff43484f)
              : const ui.Color(0xffd9d3c9),
        ),
      );
      final black = _uniform ? pale : defense;
      set('shoe', _linear(ui.Color(black ? 0xff1a1c20 : 0xfff0eee9)));
      set(
        'sole',
        _linear(_uniform || defense ? const ui.Color(0xffe9e7e2) : team),
      );
      if (_study && !defense) {
        // Left and right are told apart by color, as in the guides.
        set('shoe', _linear(shoeColors[0]));
        set('other', _linear(shoeColors[1]));
      }
      set(
        'cell',
        vm.Vector4(
          (i % columns) / columns,
          (i ~/ columns) / rows,
          1 / columns,
          1 / rows,
        ),
      );
      final ink = _linear(
        p.ink == null ? (pale ? _dark : white) : Color(p.ink!),
      );
      set('ink', vm.Vector4(ink.x, ink.y, ink.z, _uniform ? 0 : 1));
      cloth.parameters.setTextureSource('number', digits);
      final star = _cast[a] = _Star(
        Performer(a, _clips),
        cloth,
        shape,
        _statue,
      );
      _scene.add(star.root);
      _scene.add(star.body);
    }
  }

  @override
  void _pose(double t, [StudyFrame? study]) {
    if (study == null && _posed == t) return;
    _posed = t;
    _nets(t, study);
    for (final p in [_contact, _ball, _cone, _disc]) {
      p.begin();
    }
    final white = vm.Vector4(1, 1, 1, 1);
    void contact(_V at, double x, double z, double dark, [double yaw = 0]) {
      _contact.put(
        _place(_V(at.x, .012, at.z), yaw)..scaleByDouble(x, 1, z, 1),
        vm.Vector4(dark, 0, 0, 1),
      );
    }

    for (final (index, a) in acting.actors.indexed) {
      final here = study == null ? a.here(t) : index < study.players.length;
      final at = a.place(t), star = _cast[a];
      star?.body.visible = here;
      if (!here) continue;
      if (star == null) {
        (a.piece.kind == 'Cone' ? _cone : _disc).put(
          _place(_V(at.dx, 0, at.dy)),
          white,
        );
        continue;
      }
      final f = study == null
          ? star.role.pose(t)
          : figureOf(study.players[index], study.ball);
      for (int i = 0; i < Bone.count; i++) {
        star.bones[i].localTransform = _matrix(f.at[i], f.turn[i]);
      }
      final hips = f.at[Bone.pelvis];
      contact(hips, .55, .5, .3 / (1 + math.max(0, hips.y - 1) * 2));
      for (int s = 0; s < 2; s++) {
        final way = f.turn[Bone.foot + s].getColumn(2);
        contact(
          f.sole[s],
          .11,
          .2,
          .62 / (1 + math.max(0, f.sole[s].y) * 18),
          math.atan2(-way.x, way.z),
        );
      }
    }
    if ((study == null ? acting.ball(t) : study.ball) case final ball?) {
      contact(ball, .16, .16, .7 / (1 + math.max(0.0, ball.y - ballSize) * 11));
      _ball.put(
        _place(ball)
          ..rotateY(.63)
          ..rotateX(.5 - (study?.spin ?? acting.spin(t))),
        white,
      );
    }
    for (final p in [_contact, _ball, _cone, _disc]) {
      p.end();
    }
  }

  @override
  bool get adapts => !film;

  final _pace = Pace();
  int _tier = 0;

  /// How many steps of detail were given up, from 0 to 3.
  int get simplified => _tier;

  /// Gives up detail for good, one step at a time, while playback stutters.
  @override
  void sampleFrame(Duration build, Duration raster, Duration? gap) {
    if (film || gap == null) return;
    // The fans have steps of their own, and count only what is truly late.
    _crowd?.sample(Duration.zero, gap > Pace.late ? gap : Duration.zero);
    if (_tier < 3 && _pace.stutters(gap)) simplify();
  }

  void simplify() {
    _tier++;
    switch (_tier) {
      case 1:
        _detail = 1;
        for (final star in _cast.values) {
          star.body.mesh!.primitives.first.geometry = _statue.model(
            _uniform,
            1,
          );
        }
        _scene.environmentSettings = _scene.environmentSettings
          ..bloomEnabled = false;
        _scene.directionalLight!.shadowMapResolution = 1024;
      case 2:
        _scene.renderScale = .75;
      default:
        _scene.antiAliasingMode = AntiAliasingMode.fxaa;
        _scene.renderScale = .6;
    }
  }

  @override
  void _behind(ui.Canvas c, Size size) =>
      c.drawRect(Offset.zero & size, ui.Paint()..color = backdrop);
}
