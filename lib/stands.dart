part of 'arena.dart';

/// One draw for all fans in a pair of rows. The only per-frame upload is time.
class _Bleachers {
  final Arena arena;
  final FmatMaterial fans;
  final sections = <(Node, _V, _V, int)>[];
  int _frames = 0, _slow = 0, _detail = 3;
  _Bleachers(this.arena, Material solid, this.fans) {
    final person = _spectator();
    final random = math.Random(443);
    final deep = arena._deep;
    final apron = _Shape()..color = const Color(0xff344654);
    apron.box(_V(-2.45, -.4, -3.15), _V(17.45, -.003, deep + 3.15));
    arena._scene.add(Node(mesh: Mesh(apron.build(), solid)));
    for (final (centre, yaw, length) in [
      (_V(7.5, 0, -3.15), math.pi, 19.0),
      (_V(7.5, 0, deep + 3.15), 0.0, 19.0),
      (_V(-2.45, 0, deep / 2), math.pi / 2, deep + 6),
      (_V(17.45, 0, deep / 2), -math.pi / 2, deep + 6),
    ]) {
      final transform = _place(centre, yaw);
      final normal = _V(math.sin(yaw), 0, -math.cos(yaw));
      void add(Node n, int tier) {
        arena._scene.add(n..frustumCulled = false);
        sections.add((n, centre, normal, tier));
      }

      final bays = (length / 6.6).round();
      final span = length / bays;
      final count = ((span - 1.08) / .61).floor();
      const colors = [
        0xff9aaebf,
        0xff558987,
        0xff72879c,
        0xff405977,
        0xffb49b87,
        0xffbd7272,
        0xff5578a1,
        0xff859598,
      ];
      for (int tier = 0; tier < 3; tier++) {
        final group = InstancedMesh(geometry: person, material: fans);
        final deck = _Shape();
        final edge = length / 2;
        for (int row = tier * 2; row < tier * 2 + 2; row++) {
          final y = .12 + row * .36, z = row * .94;
          deck.color = const Color(0xff495d6a);
          deck.box(_V(-edge, -.39, z), _V(edge, y, z + .94));
          deck.color = const Color(0xff263c4b);
          deck.box(_V(-edge, y - .16, z - .018), _V(edge, y - .03, z));
          for (int bay = 0; bay < bays; bay++) {
            final mid = -edge + span * bay + count * .305;
            final aisle = mid + (count * .61) / 2;
            if (row < 5) {
              deck.color = const Color(0xff82949c);
              deck.box(
                _V(aisle, y, z + .47),
                _V(aisle + span - count * .61, y + .18, z + .94),
              );
              deck.color = const Color(0xffc7b480);
              deck.box(
                _V(aisle, y + .15, z + .46),
                _V(aisle + span - count * .61, y + .18, z + .47),
              );
            }
            for (int i = 0; i < count; i++) {
              final x = mid + (i - (count - 1) / 2) * .61, back = z + .625;
              if (row.isEven && i == 0) {
                deck.color = const Color(0xffb6c4ca);
                deck.tube(
                  _V(aisle + .24, y, z + .16),
                  _V(aisle + .24, y + .86, z + .16),
                  .026,
                );
                deck.tube(
                  _V(aisle + .24, y + .86, z + .16),
                  _V(aisle + .24, y + 1.56, z + 2.04),
                  .026,
                );
                deck.tube(
                  _V(aisle + .24, y + 1.56, z + 2.04),
                  _V(aisle + .24, y + .72, z + 2.04),
                  .026,
                );
              }
              deck.color = const Color(0xff263949);
              deck.box(
                _V(x - .055, y, back),
                _V(x + .055, y + .39, back + .12),
              );
              deck.color = const Color(0xff365569);
              deck.box(
                _V(x - .247, y + .36, back - .28),
                _V(x + .247, y + .42, back + .16),
              );
              deck.box(
                _V(x - .247, y + .41, back + .135),
                _V(x + .247, y + .85, back + .195),
              );
              if (random.nextDouble() < .15) continue;
              final w = .86 + random.nextDouble() * .2;
              group.addInstance(
                transform *
                      _place(_V(x, y, back), random.nextDouble() * .26 - .13)
                  ..scaleByDouble(
                    w,
                    .945 + random.nextDouble() * .11,
                    1.0,
                    1.0,
                  ),
                color: _linear(Color(colors[random.nextInt(colors.length)])),
              );
            }
          }
        }
        add(
          Node(mesh: Mesh(deck.build(), solid))..localTransform = transform,
          tier,
        );
        add(Node()..addComponent(InstancedMeshComponent(group)), tier);
      }
    }
  }

  MeshGeometry _spectator() {
    final s = _Shape();
    final uv = <double>[];
    void mark(double joint, {bool head = false, bool tube = false}) {
      final n = s.points.length ~/ 3, mid = (n + uv.length ~/ 2) ~/ 2;
      for (int i = uv.length ~/ 2; i < n; i++) {
        uv.addAll([head || tube && i >= mid ? 1 : 0, joint]);
      }
    }

    s.rings(const [
      (1.0, .07, .07, 0),
      (.93, .19, .108, 0),
      (.84, .202, .125, 0),
      (.57, .158, .119, 0),
      (.45, .169, .12, 0),
    ], sides: 10);
    mark(1);
    s.sphere(.102, _V(0, 1.099, -.022), 1.25, 10);
    mark(1, head: true);
    for (final side in [-1.0, 1.0]) {
      for (final j in [2, 3]) {
        s.tube(_V.zero(), _V(0, -.26, 0), .047, sides: 6);
        mark(j * side, tube: true);
      }
      s.sphere(.059, null, 1.12, 6);
      mark(4 * side, head: true);
      s.color = const Color(0xff677483);
      final x = .105 * side, knee = _V(x, .45, -.35);
      s.tube(_V(x, .49, 0), knee, .081, sides: 7);
      final n = s.points.length ~/ 3;
      for (int k = 0; k < 16; k++) {
        uv.addAll([0, k < 8 ? 1 : 0]);
      }
      assert(n == uv.length ~/ 2);
      s.tube(knee, _V(x, .068, -.36), .061, sides: 7);
      s.box(_V(x - .063, .005, -.51), _V(x + .063, .108, -.29));
      mark(0);
      s.color = const Color(0xffffffff);
    }
    return MeshGeometry.fromArrays(
      positions: Float32List.fromList(s.points),
      normals: Float32List.fromList(s.normals),
      colors: Float32List.fromList(s.colors),
      texCoords: Float32List.fromList(uv),
      indices: s.indices,
    );
  }

  void update(_V eye, double t) {
    final made = arena.acting.makes.where((m) => m.time <= t).lastOrNull;
    fans.parameters.setVec4(
      'clock',
      vm.Vector4(t, made == null ? 10 : t - made.time, 0, 0),
    );
    for (final (node, centre, normal, tier) in sections) {
      node.visible = tier < _detail && (eye - centre).dot(normal) > 1;
    }
  }

  void sample(Duration build, Duration raster) {
    if (_detail == 1) return;
    if (math.max(build.inMicroseconds, raster.inMicroseconds) > 16667) _slow++;
    if (++_frames < 60) return;
    if (_slow >= 12) _detail--;
    _slow = 0;
    _frames = 0;
  }
}
