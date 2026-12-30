import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/model.dart';
import 'package:vector_math/vector_math.dart' show Vector3;

/// Any mix of players, paths, actions, slides and speeds.
Play invent(int seed) {
  final r = Random(seed), extra = Random(seed + 500);
  final p = Play('Play $seed')..full = seed.isOdd;
  final deep = p.full ? 27.0 : 13.0;
  Offset spot() => Offset(1 + r.nextDouble() * 13, 1 + r.nextDouble() * deep);
  final s = p.slides.first;
  for (int i = 0; i < 1 + r.nextInt(14); i++) {
    s.items.add(
      Piece(
        i == 0 ? 'Attack' : pieces[r.nextInt(5)],
        spot(),
        number: '$i',
        angle: r.nextInt(12) * 30,
      ),
    );
  }
  for (final x in s.items.where((x) => x.kind == 'Defense')) {
    x.activeArms = extra.nextBool();
  }
  if (seed % 5 != 0) s.owner = s.items.first.id;
  if (seed % 5 == 0) s.loose = spot();
  for (int k = 0; k < 2 + r.nextInt(5); k++) {
    final s = p.slides.last..rate = [.25, .5, 1.0, 1.0, 1.5, 3.0][r.nextInt(6)];
    final people = s.items.where((i) => player(i.kind)).toList();
    for (final a in people) {
      if (r.nextInt(3) == 0) continue;
      s.lines.add(
        Line(
          ['Move', 'Dribble', 'Screen'][r.nextInt(3)],
          [a.pos, for (int n = 0; n <= r.nextInt(5); n++) spot()],
          from: a.id,
          straight: r.nextInt(4) == 0,
        ),
      );
    }
    var holder = s.owner;
    for (int n = 0; n < r.nextInt(4) && holder != null; n++) {
      final to = people[r.nextInt(people.length)];
      if (to.id == holder) continue;
      final from = s.find(holder)!;
      final kind = ['Pass', 'Handoff', 'Shot'][r.nextInt(3)];
      s.lines.add(
        kind == 'Shot'
            ? Line(kind, [from.pos, const Offset(7.5, 1.575)], from: holder)
            : Line(kind, [from.pos, to.pos], from: holder, to: to.id),
      );
      holder = kind == 'Shot' ? null : to.id;
    }
    for (final l in s.lines) {
      l.layup = l.kind == 'Shot' && extra.nextBool();
      l.bounce = l.kind == 'Pass' && extra.nextBool();
    }
    final next = TransitionPlan(s).advance();
    // Sometimes the coach simply gives the ball to someone else.
    if (r.nextInt(4) == 0) {
      next
        ..owner = people[r.nextInt(people.length)].id
        ..loose = null;
    }
    p.slides.add(next);
  }
  return p;
}

List<Play> examples() =>
    (jsonDecode(File('assets/plays.json').readAsStringSync()) as List)
        .map((p) => Play.parse(p))
        .toList();
final plays = [...examples(), for (int i = 0; i < 40; i++) invent(i)];

void main() {
  final all = [for (final p in plays) Acting(p)];
  void walk(void Function(Acting a, double t) look, [double step = .031]) {
    for (final a in all) {
      for (double t = 0; t <= a.total; t += step) {
        look(a, t);
      }
    }
  }

  test('2D and 3D have everyone and the ball at the same place', () {
    walk((a, t) {
      final (i, u) = a.movie.sample(t * 1000);
      final plan = a.movie.plans[i];
      final flat = plan.ball(u), ball = a.ball(t);
      expect(ball == null, flat == null);
      if (ball != null) {
        expect(Offset(ball.x, ball.z).dx, closeTo(flat!.dx, 1e-6));
        expect(ball.z, closeTo(flat.dy, 1e-6));
      }
      for (final actor in a.actors) {
        if (!actor.here(t)) {
          expect(plan.stage.find(actor.id), isNull);
          continue;
        }
        expect(actor.place(t), plan.tracks[actor.id]!.at(u));
        if (!actor.person) continue;
        // The body leans, but it never leaves its place.
        final hips = actor.pose(t).hips;
        expect(
          (Offset(hips.x, hips.z) - actor.place(t)).distance,
          lessThan(.12),
        );
      }
    }, .13);
  });

  test('the ball never jumps, vanishes or goes through the floor', () {
    for (final (n, a) in all.indexed) {
      Vector3? old;
      for (double t = 0; t <= a.total; t += .004) {
        final ball = a.ball(t);
        if (n < 6) expect(ball, isNotNull);
        if (ball != null) expect(ball.y, greaterThan(ballSize - 1e-6));
        if (ball != null && old != null) {
          final flat = (Offset(ball.x, ball.z) - Offset(old.x, old.z)).distance;
          expect(
            (ball.y - old.y).abs(),
            lessThan(.075 + flat * 2),
            reason: '${a.play.name} at $t',
          );
        }
        old = ball;
      }
    }
  });

  test('feet on the floor never slide or sink, and legs reach them', () {
    var slides = 0, total = 0;
    for (final a in all) {
      for (final actor in a.actors.where((x) => x.person)) {
        final old = <Foot?>[null, null];
        for (double t = 0; t < a.total; t += 1 / 60) {
          if (!actor.here(t)) {
            old.fillRange(0, 2, null);
            continue;
          }
          final p = actor.pose(t);
          for (int side = 0; side < 2; side++) {
            final foot = p.foot[side], before = old[side];
            expect(foot.sole.y, greaterThan(-.02));
            if (before != null && before.planted && foot.planted) {
              total++;
              final d = foot.sole - before.sole;
              if (sqrt(d.x * d.x + d.z * d.z) > .012) slides++;
            }
            old[side] = foot;
          }
        }
      }
    }
    // Only landings between two samples may differ.
    expect(slides / total, lessThan(.004));
  });

  test('whoever holds the ball has a hand on it', () {
    walk((a, t) {
      final (i, u) = a.movie.sample(t * 1000);
      final plan = a.movie.plans[i];
      var holder = plan.initial;
      // A layup from the left side finishes with the left hand.
      final left = plan.transfers.any(
        (f) => f.finishHand == 0 && u <= f.start && f.start - u < .4,
      );
      for (final f in plan.transfers) {
        if (u > f.start) holder = u >= f.end ? f.to : null;
      }
      if (holder == null) return;
      final actor = a.actors.firstWhere((x) => x.id == holder);
      if (!actor.person) return;
      final ball = a.ball(t)!, p = actor.pose(t);
      // While it bounces, the hand waits right above.
      final bounce = plan.dribble(u);
      final cross = bounce != null && plan.leftShare(bounce, u) > .5;
      final d = p.hand[cross || left && ball.y > 1.2 ? 0 : 1] - ball;
      expect(
        sqrt(d.x * d.x + d.z * d.z),
        lessThan(.3),
        reason: '${a.play.name} $t',
      );
      if (ball.y > .85)
        expect(d.length, lessThan(.32), reason: '${a.play.name} $t');
    });
  });

  test('bodies flow from one movement into the next', () {
    for (final a in all) {
      for (final actor in a.actors.where((x) => x.person)) {
        Pose? old;
        Offset? place;
        for (double t = 0; t < a.total; t += .01) {
          if (!actor.here(t)) {
            old = null;
            continue;
          }
          final p = actor.pose(t), at = actor.place(t);
          if (old != null) {
            final carried = (at - place!).distance;
            final body = (p.neck - old.neck).length;
            expect(body, lessThan(carried + .07), reason: '${a.play.name} $t');
            for (int side = 0; side < 2; side++) {
              final knee = (p.knee[side] - old.knee[side]).length;
              expect(knee, lessThan(carried + .3), reason: '${a.play.name} $t');
              final hand = (p.hand[side] - old.hand[side]).length - carried;
              // A hand may only be quicker to meet a ball that is.
              final flight = (a.floorBall(t)! - a.floorBall(t - .01)!).distance;
              expect(
                hand,
                lessThan(.25 + flight * 1.5),
                reason: '${a.play.name} $t',
              );
            }
          }
          for (final v in [
            p.neck,
            ...p.hand,
            ...p.elbow,
            ...p.knee,
            ...p.hip,
          ]) {
            expect(v.storage.every((x) => x.isFinite), true);
          }
          old = p;
          place = at;
        }
      }
    }
  });

  test('a last shot drops through the net to the floor', () {
    for (final a in all.take(6)) {
      final shot = a.movie.plans.expand((p) => p.transfers).last;
      expect(shot.kind, 'Shot');
      final end = a.movie.total / 1000;
      expect(a.total, greaterThan(end + 1));
      expect(a.ball(end)!.y, closeTo(rimHeight, .01));
      final heights = [
        for (double t = end; t < a.total; t += .01) a.ball(t)!.y,
      ];
      expect(heights.reduce(min), lessThan(.2));
      expect(a.ball(a.total)!.x, a.ball(end)!.x);
    }
  });

  test('the energy wall stands while a screen is set and fades as it goes', () {
    final p = Play.parse(
      jsonDecode(File('assets/plays.json').readAsStringSync())[1],
    );
    final a = Acting(p), five = a.actors.firstWhere((x) => x.id == 'p5');
    // p5 walks into a ball screen on the first slide, holds it, then rolls.
    expect(five.screening(2.2), greaterThan(.6));
    expect(five.screening(3.6), lessThan(.05));
    // Everyone who never screens has none.
    final one = a.actors.firstWhere((x) => x.id == 'p1');
    for (double t = 0; t < a.total; t += .1) {
      expect(one.screening(t), 0);
    }
    // It never jumps from one frame to the next.
    for (double t = 0; t < a.total; t += 1 / 60) {
      expect(
        (five.screening(t + 1 / 60) - five.screening(t)).abs(),
        lessThan(.12),
      );
    }
  });

  test('the energy wall is off unless chosen and travels with the play', () {
    final p = Play('Wall');
    expect(p.look.wall, false);
    expect(p.toJson().containsKey('wall'), false);
    p.look.wall = true;
    expect(Play.parse(jsonDecode(jsonEncode(p.toJson()))).look.wall, true);
  });

  test('bodies have weight: no whip turns or flung hands in real plays', () {
    final real = [
      ...examples(),
      for (final f in Directory('plays').listSync())
        Play.parse(jsonDecode(File(f.path).readAsStringSync())),
    ];
    const dt = 1 / 120;
    var turn = 0.0, chest = 0.0, hand = 0.0, catches = 0.0;
    for (final p in real) {
      final a = Acting(p);
      for (final actor in a.actors.where((x) => x.person)) {
        Pose? old;
        Offset? was;
        for (double t = 0; t < a.total; t += dt) {
          if (!actor.here(t)) {
            old = null;
            continue;
          }
          final q = actor.pose(t), at = actor.place(t);
          if (old != null) {
            turn = max(turn, wrap(q.yaw - old.yaw).abs() / dt);
            chest = max(chest, wrap(q.chestYaw - old.chestYaw).abs() / dt);
            final moved = Vector3(at.dx - was!.dx, 0, at.dy - was.dy);
            for (int side = 0; side < 2; side++) {
              final v = (q.hand[side] - old.hand[side] - moved).length / dt;
              hand = max(hand, v);
              if (v > 12) catches++;
            }
          }
          old = q;
          was = at;
        }
      }
    }
    // A hard cut turns about 700 degrees a second; 2.6 had 1787.
    expect(turn * 180 / pi, lessThan(750));
    expect(chest * 180 / pi, lessThan(1200));
    // Before 2.7 a caught ball swung across the body at over 20 m/s.
    expect(hand, lessThan(18));
    expect(catches, lessThan(40));
  });
}
