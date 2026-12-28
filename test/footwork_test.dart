import 'dart:convert';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/model.dart';

void main() {
  test('pivot stays on its toe through the fake, step, lift and release', () {
    final move = upUnder();
    for (final mirror in [false, true]) {
      final study = Study(move, mirrored: mirror);
      final side = mirror ? 0 : 1;
      final anchor = study.moment(0).feet[side].toe + origin;
      for (double t = 0; t <= move.at(4); t += .004) {
        final f = study.sample(t).players.first.foot[side];
        expect(f.planted, isTrue);
        expect(
          (Offset(f.sole.x, f.sole.z) + ahead(f.yaw) * .15 - anchor).distance,
          lessThan(1e-5),
        );
      }
      expect(study.sample(move.at(5)).players.first.foot[side].planted, false);
      expect(
        study.sample(move.at(6)).players.first.foot.every((f) => !f.planted),
        true,
      );
    }
  });
  for (final move in [upUnder()]) {
    test('${move.name} timing, symmetry, reach and save round trip', () {
      final restored = Exercise.decode(jsonEncode(move));
      expect(jsonEncode(restored), jsonEncode(move));
      final a = Study(move), b = Study(restored, mirrored: true);
      for (int i = 0; i < move.steps.length; i++)
        expect(move.index(move.at(i)), i);
      for (double t = 0; t <= move.duration; t += .01) {
        final p = a.sample(t).players.first, q = b.sample(t).players.first;
        for (final i in [0, 1]) {
          final foot = p.foot[i], other = q.foot[1 - i];
          expect(foot.sole.x + other.sole.x, closeTo(origin.dx * 2, 1e-5));
          expect(foot.sole.z, closeTo(other.sole.z, 1e-5));
          expect(foot.sole.y, greaterThanOrEqualTo(-1e-6));
          expect(foot.pitch, inInclusiveRange(0, pi / 2));
          expect((p.hip[i] - p.knee[i]).length, closeTo(.45, 1e-4));
          expect(
            (p.knee[i] - foot.ankle).length,
            closeTo(.45, 1e-4),
            reason: '$t',
          );
          expect((p.shoulder[i] - p.elbow[i]).length, closeTo(.30, 1e-4));
        }
      }
    });
  }
}
