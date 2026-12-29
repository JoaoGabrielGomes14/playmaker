import 'dart:math' as math;
import 'dart:io';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/skills.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

Motion solve(List<String> ids, {double hand = 0, double tempo = 1}) {
  final r = Routine('Test', [for (final id in ids) Part(id)]);
  r.parts.first.set['hand'] = hand;
  if (tempo != 1) {
    for (final p in r.parts) {
      if (p.kind.option('tempo') != null) p.set['tempo'] = tempo;
    }
  }
  return Motion(r);
}

double near(Vector3 p, Vector3 a, Vector3 b) {
  final d = b - a, u = ((p - a).dot(d) / d.length2).clamp(0.0, 1.0);
  return (p - (a + d * u)).length;
}

/// Steps through a movement and checks everything that would look wrong.
void inspect(Motion m, String name, {bool clear = true}) {
  const step = 1 / 90;
  var last = m.sample(0);
  for (double t = step; t < m.total; t += step) {
    final f = m.sample(t), p = f.players.first, q = last.players.first;
    final at = '$name at ${t.toStringAsFixed(2)}';
    expect((p.hips - q.hips).length / step, lessThan(9), reason: 'hips $at');
    for (int s = 0; s < 2; s++) {
      expect(p.foot[s].sole.y, greaterThan(-.005), reason: 'floor $at');
      final thigh = (p.knee[s] - p.hip[s]).length;
      final shin = (p.foot[s].ankle - p.knee[s]).length;
      final upper = (p.elbow[s] - p.shoulder[s]).length;
      final fore = (p.hand[s] - p.elbow[s]).length;
      expect(thigh, closeTo(.45, .02), reason: 'thigh $at');
      expect(shin, closeTo(.45, .02), reason: 'shin $at');
      expect(upper, closeTo(.30, .02), reason: 'upper arm $at');
      expect(fore, closeTo(.31, .02), reason: 'forearm $at');
      expect(
        (p.hand[s] - q.hand[s]).length / step,
        lessThan(16),
        reason: 'hand $at',
      );
      if (p.foot[s].planted && q.foot[s].planted)
        expect(
          (p.foot[s].sole - q.foot[s].sole).length,
          lessThan(.004),
          reason: 'slide $at',
        );
    }
    if (f.ball case final b?) {
      expect(b.y, greaterThan(.11), reason: 'ball in floor $at');
      expect((b - last.ball!).length / step, lessThan(18), reason: 'ball $at');
      if (clear) {
        expect(near(b, p.hips, p.neck), greaterThan(.2), reason: 'body $at');
        for (int s = 0; s < 2; s++) {
          expect(
            near(b, p.knee[s], p.foot[s].ankle),
            greaterThan(.13),
            reason: 'leg $at',
          );
        }
      }
    }
    last = f;
  }
}

void main() {
  test('every move is sound with both hands and at any speed', () {
    for (final s in catalogue) {
      for (final hand in [-1.0, 1.0]) {
        inspect(solve([s.id], hand: hand), '${s.id} $hand');
      }
      for (final tempo in [.7, 1.3]) {
        inspect(solve([s.id], tempo: tempo), '${s.id} x$tempo');
      }
    }
  });

  test('moves connect in any order', () {
    final random = Random(7);
    final open = [
      for (final s in catalogue)
        if (!s.finishes && !s.needsHold && s.id != 'pickup') s.id,
    ];
    final ends = [
      for (final s in catalogue)
        if (s.finishes) s.id,
    ];
    for (int i = 0; i < 40; i++) {
      final ids = [
        for (int k = 0; k < 2 + random.nextInt(4); k++)
          open[random.nextInt(open.length)],
        ends[random.nextInt(ends.length)],
      ];
      final m = solve(ids, hand: random.nextBool() ? 1 : -1);
      expect(m.troubles, isEmpty, reason: '$ids');
      inspect(m, ids.join('+'));
    }
  });

  test('ready-made movements have no problems and survive saving', () {
    for (final r in starters()) {
      final m = Motion(r);
      expect(m.troubles, isEmpty, reason: r.name);
      expect(jsonEncode(Routine.decode(jsonEncode(r))), jsonEncode(r));
    }
  });

  // Ways as a coach presses them: straight, bent, short, back and around.
  final ways = <String, List<Offset>>{
    'straight': const [Offset(7.5, 6)],
    'bent': const [Offset(5, 10), Offset(4, 7), Offset(6, 5)],
    'short': const [Offset(7.5, 12.2)],
    'sideways': const [Offset(3, 13)],
    'around': const [Offset(10, 9), Offset(7.5, 6), Offset(5, 9)],
  };
  for (final skill in ['walk', 'jog', 'sprint']) {
    test('$skill takes natural steps along any way', () {
      for (final MapEntry(key: name, value: way) in ways.entries) {
        final m = Motion(
          Routine('Way', [Part(skill, way: way)], start: const Offset(7.5, 13)),
        );
        final why = '$skill $name';
        expect(m.troubles, isEmpty, reason: why);
        final c = m.clip(0)!;
        // It passes every point and ends on the last.
        for (final p in way) {
          var near = 9.0;
          for (double t = c.start; t <= c.end; t += .01) {
            near = math.min(near, (m.root(t) - p).distance);
          }
          expect(near, lessThan(.12), reason: why);
        }
        expect((m.root(c.end) - way.last).distance, lessThan(.05), reason: why);
        final steps = m.prints(0);
        for (int i = 1; i < steps.length; i++) {
          final a = steps[i - 1], b = steps[i];
          expect(a.side, isNot(b.side), reason: why);
          expect((a.spot - b.spot).distance, lessThan(2.1), reason: why);
          // Each foot lands on its own side of the way.
          final h = m.course(b.t), d = b.spot - m.root(b.t);
          final out = d.dx * math.cos(h) + d.dy * math.sin(h);
          expect(out * (b.side == 0 ? -1 : 1), greaterThan(-.1), reason: why);
        }
      }
    });
  }

  test('a finish works from wherever the player was sent', () {
    for (final to in const [
      Offset(6.6, 6.5),
      Offset(5, 6),
      Offset(3, 3),
      Offset(9, 7),
      Offset(13, 9),
      Offset(9.9, 1.4),
    ]) {
      for (final before in ['hesitation', 'spin', 'behind', '']) {
        // Beside the basket there is no floor left for a move.
        if (to.dy < 2 && before.isNotEmpty) continue;
        for (final last in ['layup', 'reverse', 'euro', 'floater', 'pullup']) {
          final m = Motion(
            Routine('Finish', [
              Part('jog', way: [to]),
              if (before.isNotEmpty) Part(before),
              Part(last),
            ], start: const Offset(7.5, 11)),
          );
          final why = '$to $before $last';
          expect(m.troubles, isEmpty, reason: why);
          expect(m.hit, isNotNull, reason: why);
          for (double t = .1; t < m.total - .1; t += .05) {
            final a = m.root(t + .05) - m.root(t) * 2 + m.root(t - .05);
            expect(a.distance / .0025, lessThan(36), reason: '$why at $t');
          }
        }
      }
    }
  });

  test('a landing can be moved and the rest stays natural', () {
    final r = Routine('Way', [
      Part('jog', way: const [Offset(7.5, 6)]),
    ], start: const Offset(7.5, 13));
    final a = Motion(r).prints(0), one = a[2];
    r.parts.single.steps[one.order] = [
      ...Motion(r).foothold(0, one, const Offset(.1, .08)),
      0,
    ];
    final b = Motion(r).prints(0);
    expect(
      (b[2].spot - one.spot - const Offset(.1, .08)).distance,
      lessThan(.03),
    );
    for (final i in [0, 1, 3, 4]) {
      expect((b[i].spot - a[i].spot).distance, lessThan(.02));
    }
    expect(jsonEncode(Routine.decode(jsonEncode(r))), jsonEncode(r));
  });

  test('a run keeps its speed through the moves', () {
    for (final id in ['cross', 'behind', 'inout', 'hesitation']) {
      final m = Motion(Routine('Run', [Part('jog'), Part(id), Part('jog')]));
      for (double t = .7; t < m.total - .5; t += .05) {
        final v = (m.root(t + .05) - m.root(t - .05)).distance / .1;
        expect(
          v,
          greaterThan(id == 'hesitation' ? .6 : .9),
          reason: '$id at $t',
        );
      }
    }
  });

  test('every move and movement speaks every language', () {
    final words = <String>{
      for (final s in catalogue) ...[
        s.name,
        s.group,
        s.about,
        for (final o in s.options) ...[o.label, ...o.names],
        for (final (_, name) in solve([s.id]).beats(0)) name,
      ],
      for (final r in starters()) ...[r.name, r.note],
      // Everything the editor says itself.
      for (final m in RegExp(
        r"tr\(\s*'([^'$]+)'",
      ).allMatches(File('lib/workshop.dart').readAsStringSync()))
        m[1]!,
    };
    for (final w in words) {
      expect(knows(w), true, reason: w);
    }
  });

  test('a foot goes exactly where it is dragged', () {
    for (final s in catalogue) {
      for (final hand in [-1.0, 1.0]) {
        final plain = solve([s.id], hand: hand);
        final beats = plain.beats(0);
        for (final (b, (time, _)) in beats.indexed) {
          for (final f in [0, 1]) {
            final r = Routine('Test', [
              Part(s.id)..edit(b, 'foot$f', [.06, 0, .05, 0]),
            ]);
            r.parts.first.set['hand'] = hand;
            r
              ..start = plain.begin
              ..facing = plain.heading * 180 / pi;
            final base = Routine('Test', [Part(s.id)])
              ..start = r.start
              ..facing = r.facing;
            base.parts.first.set['hand'] = hand;
            final m = Motion(r), o = Motion(base);
            final got = m.reached[(0, b, 'foot$f')]!;
            final side = plain.hand(0) > 0 ? f : 1 - f;
            final moved = m.local(
              m.foot(side, time).sole - o.foot(side, time).sole,
              time,
              m.hand(0),
            );
            final spare = o.foot(side, time).planted ? .012 : .035;
            expect(
              moved[0],
              closeTo(got[0], spare),
              reason: '${s.id} $b foot$f',
            );
            expect(
              moved[2],
              closeTo(got[2], spare),
              reason: '${s.id} $b foot$f',
            );
            inspect(m, '${s.id} edited', clear: false);
          }
        }
      }
    }
  });

  test('large edits never break the body', () {
    final random = Random(3);
    for (final s in catalogue) {
      final beats = solve([s.id]).beats(0).length;
      for (int i = 0; i < 4; i++) {
        final p = Part(s.id);
        double any(double v) => (random.nextDouble() * 2 - 1) * v;
        for (final name in bodyParts) {
          p.edit(random.nextInt(beats), name, [
            any(.25),
            any(.2),
            any(.25),
            any(30),
          ]);
        }
        inspect(Motion(Routine('Test', [p])), '${s.id} by hand', clear: false);
      }
    }
  });
}
