part of 'arena.dart';

/// Extra detail for the two-person teaching scene. All dimensions in metres.
/// Details share an existing instance transform, including the heel roll.
abstract final class _StudyKit {
  static void shoe(_Shape s) {
    // Cushioned lip, darker rubber footbed and tread with raised forefoot.
    s.color = const Color(0xffeff2ec);
    s.rings(
      const [
        (.041, .056, .136, -.004),
        (.033, .058, .146, -.004),
        (.026, .06, .148, -.004),
        (.016, .06, .149, -.004),
      ],
      sides: 36,
      square: 2.55,
    );
    s.color = const Color(0xff253744);
    s.rings(
      const [
        (.017, .0605, .149, -.004),
        (.012, .06, .148, -.004),
        (.006, .058, .146, -.004),
        (.001, .054, .143, -.003),
        (.0005, .045, .122, 0),
        (.0005, .001, .001, 0),
      ],
      sides: 36,
      square: 2.55,
    );
    for (final x in [-1, 1]) {
      for (int i = 0; i < 11; i++) {
        final z = -.119 + i * .022;
        s.tube(_V(0, .002, z), _V(x * .036, .002, z + .011), .002, sides: 6);
      }
    }
    // Tongue under the crossed laces. Follow the instep instead of
    // drawing horizontal bars in mid-air.
    s.color = const Color(0xff223441);
    s.rings(
      const [
        (.111, .03, .012, .007),
        (.101, .035, .017, .007),
        (.085, .037, .036, -.006),
        (.069, .038, .061, -.023),
        (.055, .039, .083, -.03),
        (.049, .039, .08, -.03),
      ],
      sides: 24,
      square: 2.7,
    );
    s.torus(.045, .009, at: _V(0, .108, .052), sides: 36);
    s.color = const Color(0xfff8f6e8);
    s.torus(.046, .0036, at: _V(0, .115, .052), sides: 36);
    for (final side in [-1, 1]) {
      for (int i = 0; i < 5; i++) {
        final z = -.013 - i * .0175, y = .102 - .008 * i;
        final a = _V(side * .029, y - .005, z),
            b = _V(0, y + .004, z - .008),
            c = _V(-side * .029, y - .011, z - .016);
        s.tube(a, b, .0033, sides: 8);
        s.tube(b, c, .0033, sides: 8);
        s.sphere(.004, b, 1, 8);
        s.sphere(.005, a, 1, 8);
      }
      // A flexible side cage and a narrow heel seam.
      s.tube(_V(side * .052, .034, -.04), _V(side * .046, .063, .008), .0045);
      s.tube(_V(side * .046, .063, .008), _V(side * .041, .085, .044), .0045);
      s.tube(_V(side * .041, .085, .044), _V(side * .047, .034, .086), .0045);
    }
    s.color = const Color(0xffc6cfd2);
    s.tube(_V(0, .03, .145), _V(0, .11, .099), .006);
  }

  static void trim(_Shape s) {
    for (final x in [-1, 1]) {
      final seam = [
        _V(x * .17, .083, .0),
        _V(x * .168, .15, .0),
        _V(x * .172, .22, .0),
        _V(x * .2, .32, .0),
        _V(x * .215, .415, .0),
      ];
      for (int j = 1; j < seam.length; j++) s.tube(seam[j - 1], seam[j], .0045);
    }
    s.rings(
      const [(.076, .176, .121, 0), (.071, .175, .12, 0)],
      sides: 36,
      square: 2.5,
    );
  }

  static void sock(_Shape s) {
    s.color = const Color(0xff294251);
    for (int j = 0; j < 2; j++) {
      final y = -.273 - .014 * j;
      s.rings([
        (y, .052 - .003 * j, .064 - .004 * j, .008),
        (y - .007, .051 - .003 * j, .063 - .004 * j, .008),
      ], sides: 30);
    }
  }

  static void pads(_Shape s, double sign) {
    for (int i = 0; i < 4; i++) {
      final x = (i - 1.5) * .021 * sign;
      s.sphere(.012, _V(x, -.018, .006), 1.42, 12);
      s.tube(_V(x * .76, .032, -.014), _V(x, -.019, -.009), .006, sides: 9);
    }
  }

  static void finger(_Shape s) => s.bone(.03, .010, .009, sides: 10);

  static void poseHand(
    _Part part,
    vm.Matrix4 palm,
    int side,
    _V? ball,
    double t,
    vm.Vector4 color,
  ) {
    final local = ball == null
        ? null
        : vm.Matrix4.inverted(palm).transform3(ball.clone());
    for (final (start, end, r) in gripJoints(side, local, t)) {
      final segment = _along(start, end, _V(0, 0, 1))
        ..scaleByDouble(r * 100, (end - start).length / .03, r * 100, 1);
      part.put(palm * segment, color);
    }
  }

  static void leather(_Shape s) {
    // Shallow embossed band next to the channel.
    s.color = const Color(0xffaa471c);
    for (int axis = 0; axis < 2; axis++) {
      s.torus(ballSize * .978, .006, axis: axis, sides: 64);
    }
  }
}
