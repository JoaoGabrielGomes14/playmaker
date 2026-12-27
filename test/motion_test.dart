import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/model.dart';

List<Play> examples() =>
    (jsonDecode(File('assets/plays.json').readAsStringSync()) as List)
        .map((p) => Play.parse(p))
        .toList();
void main() {
  final a = Piece('Attack', Offset.zero),
      b = Piece('Attack', const Offset(0, 5));
  final s = Stage()
    ..items = [a, b]
    ..owner = a.id
    ..lines = [
      Line('Dribble', [a.pos, const Offset(4, 0)], from: a.id),
      Line('Move', [b.pos, const Offset(8, 5)], from: b.id),
      Line('Pass', [a.pos, const Offset(4, 4), b.pos], from: a.id, to: b.id),
    ];
  final plan = TransitionPlan(s);
  test('simultaneous departure and arrival, 1:2 speed', () {
    for (final t in [0.0, .001, .1, .35, .9, .999, 1.0]) {
      expect(plan.tracks[a.id]!.at(t).dx, 4 * t);
      expect(plan.tracks[b.id]!.at(t).dx, 8 * t);
    }
  });
  test('clustered curve knots and straight toggle', () {
    final pts = [
      Offset.zero,
      const Offset(.15, .1),
      const Offset(1, 2),
      const Offset(8, 3),
      const Offset(9, 8),
    ];
    final r = Track.line(pts);
    for (int i = 1; i <= 2000; i++) {
      expect(
        (r.at(i / 2000) - r.at((i - 1) / 2000)).distance * 2000 / r.length,
        closeTo(1, .01),
      );
    }
    expect(Track.line(pts, true).length, pts.last.distance);
  });
  test('dribble then moving catch', () {
    expect(plan.ball(.5), grip(const Offset(2, 0)));
    expect(plan.ball(1), grip(const Offset(8, 5)));
    expect(plan.advance().owner, b.id);
    for (int i = 1; i <= 1000; i++) {
      expect(
        (plan.ball(i / 1000)! - plan.ball((i - 1) / 1000)!).distance,
        lessThan(.04),
      );
    }
  });
  test('all standard plays and all six actions survive transfer', () {
    final all = examples();
    expect(all.length, 6);
    for (final play in all) {
      expect(jsonEncode(Play.decode(jsonEncode(play))), jsonEncode(play));
    }
    final p = all[1], movie = Movie(p);
    expect(p.slides.length, 5);
    expect(p.slides.first.items.length, 10);
    expect(
      p.slides.expand((s) => s.lines.map((l) => l.kind)).toSet(),
      actions.toSet(),
    );
    Offset? prior;
    for (int ms = 0; ms <= movie.total; ms++) {
      final (i, t) = movie.sample(ms.toDouble());
      final pos = movie.plans[i].ball(t)!;
      if (prior != null) expect((prior - pos).distance, lessThan(.04));
      prior = pos;
    }
  });
  test(
    'every example moves everyone together at an even, proportional speed',
    () {
      for (final play in examples()) {
        final movie = Movie(play);
        for (final (i, plan) in movie.plans.indexed) {
          final next = i + 1 < play.slides.length ? play.slides[i + 1] : null;
          for (final item in play.slides[i].items) {
            final r = plan.tracks[item.id]!;
            expect(r.at(0), item.pos);
            if (next?.find(item.id) case final Piece end)
              expect((r.at(1) - end.pos).distance, lessThan(1e-9));
            if (r.length < .01) continue;
            // Distance covered in any slice of time is that share of the path.
            // Chords cut corners, so sum finer steps inside each slice.
            for (int k = 0; k < 20; k++) {
              double covered = 0;
              for (int m = 0; m < 50; m++) {
                covered +=
                    (r.at((k + (m + 1) / 50) / 20) - r.at((k + m / 50) / 20))
                        .distance;
              }
              expect(covered / r.length, closeTo(.05, .0008));
            }
          }
        }
      }
    },
  );
  test('manual possession changes across reordered slides', () {
    final n = plan.advance()..owner = a.id;
    n.items.first.pos = const Offset(6, 0);
    final tr = TransitionPlan(s, n);
    expect(tr.ball(1), grip(n.items.first.pos));
    for (int i = 1; i <= 1000; i++)
      expect(
        (tr.ball(i / 1000)! - tr.ball((i - 1) / 1000)!).distance,
        lessThan(.06),
      );
  });
}
