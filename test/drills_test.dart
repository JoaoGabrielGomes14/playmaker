import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/footwork.dart';

void main() {
  final all = footworkLessons();
  test('each drill has a purpose and a difficulty', () {
    expect(all.where((m) => m.drill), hasLength(8));
    expect(all.map((m) => m.name).toSet().length, all.length);
    for (final m in all) {
      expect(m.level, inInclusiveRange(1, 3));
      for (final text in [m.name, m.description, m.keyPoint, m.mistake]) {
        expect(text, isNotEmpty);
      }
    }
  });
  for (final m in all.where((m) => m.drill)) {
    test('${m.name} retains legal contacts, both sides and file identity', () {
      expect(m.steps.length, greaterThan(6));
      m.copy().speak((key) {
        if (key.isNotEmpty) expect(knows(key), true, reason: key);
        return key;
      });
      for (final drill in [m, m.copy(mirror: true)]) {
        final saved = Exercise.decode(drill.bundle());
        expect(saved.bundle(), drill.bundle());
        expect(saved.drill, true);
        expect(saved.level, m.level);
        for (final (i, step) in saved.steps.indexed) {
          expect(stanceHint(step), isNull, reason: 'slide $i');
          expect(travelHint(saved, i), isNull, reason: 'slide $i');
        }
        final study = Study(saved);
        for (double t = 0; t < saved.duration; t += .01) {
          final frame = study.sample(t);
          for (final p in frame.players) {
            for (final i in [0, 1]) {
              expect(p.foot[i].sole.y, greaterThanOrEqualTo(-1e-6));
              expect((p.hip[i] - p.knee[i]).length, closeTo(.45, .0001));
              expect((p.knee[i] - p.foot[i].ankle).length, closeTo(.45, .0001));
            }
          }
        }
      }
    });
  }
}
