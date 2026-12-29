import 'dart:math';
import 'package:vector_math/vector_math.dart';

/// Joint centres in palm space. Ball clearance is evaluated after each
/// phalanx so the fingers can open independently at the release.
Iterable<(Vector3, Vector3, double)> gripJoints(
  int side,
  Vector3? ball,
  double time,
) sync* {
  final grip = ball == null
      ? 0.0
      : ((.24 - ball.length) / .087).clamp(0.0, 1.0);
  for (int i = 0; i < 4; i++) {
    final s = (i - 1.5) * (side == 0 ? 1 : -1);
    final length = const [.064, .082, .087, .078][i];
    var start = Vector3(s * .021, -.016, 0);
    for (final j in [0, 1, 2]) {
      final radius = .0108 - .0009 * j;
      final flex =
          .075 + .135 * j + grip * (.11 + .095 * j) + .035 * sin(time * 4 + i);
      final dir = Vector3(s * (.055 + .086 * grip), -cos(flex), sin(flex))
        ..normalize();
      final end = start + dir * (length * const [.47, .3, .23][j]);
      if (ball != null && grip > 0) {
        final normal = end - ball;
        if (normal.length < .119 + radius && normal.length > .0001) {
          end.setFrom(ball + normal.normalized() * (.119 + radius));
        }
      }
      yield (start, end, radius);
      start = end;
    }
  }
}
