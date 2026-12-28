import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/model.dart';
import '../tool/review.dart' show drill;

void main() {
  test('right-side pressure sends the ball across low into the left palm', () {
    final acting = Acting(drill('cross')), plan = acting.movie.plans.first;
    final actor = acting.actors.first;
    final beat = plan.dribble(.39)!;
    expect((beat.from, beat.to), (0.0, 1.0));
    final floor = (beat.start + beat.end) * 1.2;
    expect(acting.ball(floor)!.y, closeTo(ballSize, .001));
    final end = beat.end * 2.4, ball = acting.ball(end)!;
    expect(ball.x, lessThan(actor.place(end).dx));
    expect((actor.pose(end).hand[0] - ball).length, lessThan(.17));
  });
  test('fast ball gather lands together, stride stop lands one then two', () {
    for (final name in ['jumpstop', 'brake']) {
      final actor = Acting(drill(name)).actors.first;
      expect(
        actor.pose(2.37).foot.where((f) => f.planted).length,
        name == 'brake' ? 1 : 0,
      );
      expect(actor.pose(2.4).foot.every((f) => f.planted), true);
      expect(actor.pose(2.4).hips.y, lessThan(actor.pose(2.95).hips.y));
    }
  });
  test('screener faces the arriving defender and holds a wide plant', () {
    final a = Acting(drill('screen')).actors.first;
    final p = a.pose(2.7);
    expect(p.yaw, closeTo(bearingOf(const Offset(.63, -.35)), .03));
    expect((p.foot[0].sole - p.foot[1].sole).length, greaterThan(.54));
    expect(p.hips.y, lessThan(.82));
    expect((p.hand[0] - p.hand[1]).length, lessThan(.14));
    for (final i in [0, 1]) {
      expect(
        (p.foot[i].sole - a.pose(3.2).foot[i].sole).length,
        lessThan(1e-5),
      );
    }
  });
  test('jump shot releases at the apex, palm underneath, lands and holds', () {
    final acting = Acting(drill('shot')), a = acting.actors.first;
    final t = acting.movie.plans.first.transfers.single.start * 2.4;
    final p = a.pose(t), b = acting.ball(t)!;
    expect(b.y, greaterThan(2.2));
    expect(p.hand[1].y, lessThan(b.y));
    expect((p.hand[1] - b).length, lessThan(.17));
    expect(p.elbow[1].y, lessThan(p.hand[1].y));
    expect(a.pose(t + .16).fingers[1].y, lessThan(-.5));
    for (final i in [0, 1]) {
      expect(p.foot[i].sole.y, greaterThan(.23));
      expect(a.pose(t + .4).foot[i].sole.y, closeTo(0, .001));
    }
  });
  for (final name in ['layup', 'left']) {
    test(
      '$name uses the opposite foot, shared approach and inherited finish',
      () {
        final play = drill(name), s = play.slides.first;
        final a = Acting(play), actor = a.actors.first;
        final transfer = a.movie.plans.first.transfers.single;
        final release = transfer.start * 2.4, hand = transfer.finishHand!;
        expect(hand, name == 'left' ? 0 : 1);
        expect(actor.pose(release - .29).foot[1 - hand].planted, true);
        final pose = actor.pose(release);
        expect(pose.knee[hand].y, greaterThan(pose.knee[1 - hand].y + .2));
        expect((pose.hand[hand] - a.ball(release)!).length, lessThan(.19));
        final end = play.slides.last.items.first.pos;
        expect((end - s.lines.single.points.last).distance, closeTo(.58, .01));
        for (int i = 0; i < 100; i++) {
          expect(
            (actor.place(i * .024) -
                    Offset.lerp(s.items.first.pos, end, i / 100)!)
                .distance,
            lessThan(1e-5),
          );
        }
        s.lines.single.layup = false;
        play.propagate(0);
        expect(play.slides.last.items.single.pos, s.items.single.pos);
      },
    );
  }
  test('three point corners, arc and opposite basket', () {
    final s = drill('layup').slides.first;
    bool eligible(double x, double y) {
      s.items.first.pos = Offset(x, y);
      return TransitionPlan(s).layups.isNotEmpty;
    }

    expect(eligible(.84, 1), false);
    expect(eligible(.94, 1), true);
    expect(eligible(7.5, 8.4), false);
    s.lines.first.points.last = const Offset(7.5, 26.425);
    expect(eligible(7.5, 20), true);
    expect(eligible(7.5, 19), false);
  });
  test('step through a chest pass to hands on a moving cut', () {
    final a = Acting(drill('pass'));
    final f = a.movie.plans.first.transfers.single;
    final start = f.start * 2.4, end = f.end * 2.4;
    final p = a.actors.first.pose(start);
    expect((p.foot[0].sole - p.foot[1].sole).length, greaterThan(.31));
    for (final (actor, t) in [(a.actors.first, start), (a.actors.last, end)]) {
      final pose = actor.pose(t);
      for (final hand in pose.hand) {
        expect((hand - a.ball(t)!).length, closeTo(.145, .042));
      }
    }
    expect(
      (a.actors.last.place(end + .1) - a.actors.last.place(end)).distance,
      greaterThan(.1),
    );
  });
  test('bounce pass strikes the floor once and rises into the catch', () {
    final acting = Acting(drill('bounce'));
    final f = acting.movie.plans.first.transfers.single;
    double height(double u) =>
        acting.ball(2.4 * (f.start + (f.end - f.start) * u))!.y;
    expect(height(.64), closeTo(ballSize, .0001));
    expect(height(.6), greaterThan(ballSize));
    expect(height(.7), greaterThan(ballSize));
    expect(height(1), closeTo(1.04, .01));
  });
  test('handoff shares top, bottom and side contacts at closest approach', () {
    final acting = Acting(drill('handoff'));
    final f = acting.movie.plans.first.transfers.single;
    final t = (f.start + f.end) * 1.2;
    final ball = acting.ball(t)!, giver = acting.actors.first.pose(t);
    expect(giver.hand.first.y, lessThan(ball.y - .11));
    expect(giver.hand.last.y, greaterThan(ball.y + .11));
    for (final actor in acting.actors) {
      final pose = actor.pose(t);
      for (int i = 0; i < 2; i++) {
        expect((pose.hand[i] - ball).length, closeTo(.143, .04));
        expect(pose.fingers[i].y.abs(), lessThan(.16));
      }
    }
  });
  test('running through a cut keeps each stance fixed', () {
    final a = Acting(drill('run')).actors.first;
    var contact = 0;
    for (int k = 1; k <= 480; k++) {
      final t = k / 200, now = a.pose(t), before = a.pose(t - .005);
      for (int side = 0; side < 2; side++) {
        final foot = now.foot[side], last = before.foot[side];
        if (foot.planted && last.planted) {
          expect((foot.sole - last.sole).length, lessThan(.0001));
          contact++;
        }
      }
    }
    expect(contact, greaterThan(140));
  });
  test(
    'a defender pushes off and recovers without crossing, arms optional',
    () {
      final play = drill('defense');
      final active = Acting(play).actors.first;
      final copy = Play.parse(play.toJson());
      copy.slides.first.items.first.activeArms = false;
      final steady = Acting(copy).actors.first;
      double height(Actor a, double t) {
        final pose = a.pose(t);
        return (pose.hand[0] - pose.shoulder[0]).y;
      }

      for (int k = 0; k < 240; k++) {
        final t = k * .01, p = active.pose(t);
        expect(p.foot[0].sole.x - p.foot[1].sole.x, greaterThan(.48));
        expect(height(steady, t), closeTo(height(steady, 0), .001));
      }
      final heights = [for (int k = 0; k < 240; k++) height(active, k * .01)]
        ..sort();
      expect(heights.last - heights.first, greaterThan(.5));
    },
  );
  test(
    'complete drills on either basket with simultaneous cutters and transfers',
    () {
      for (final full in [false, true]) {
        for (final count in [4, 10, 14]) {
          for (final rate in [.55, 1.0, 1.7]) {
            final p = Play('Pressure')..full = full;
            final s = p.slides.first..rate = rate;
            Offset spot(double x, double y) =>
                full ? Offset(15 - x, 28 - y) : Offset(x, y);
            void add(String kind, double x, double y) {
              s.items.add(
                Piece(
                  kind,
                  spot(x, y),
                  key: 'p${s.items.length}',
                  angle: full ? 0 : 180,
                  activeArms: kind == 'Defense',
                ),
              );
            }

            add('Attack', 6, 10);
            add('Attack', 7, 9);
            add('Attack', 12, 6);
            add('Defense', 11, 5);
            for (int k = 4; k < count; k++) {
              add(
                k.isEven ? 'Attack' : 'Defense',
                1 + (k % 4) * 1.3,
                1 + (k ~/ 4) * 1.8,
              );
            }
            s.owner = 'p0';
            s.lines = [
              Line('Dribble', [
                spot(6, 10),
                spot(5, 9),
                spot(6, 7),
              ], from: 'p0'),
              Line('Move', [spot(7, 9), spot(7, 7), spot(9, 4)], from: 'p1'),
              Line('Screen', [spot(12, 6), spot(9, 5.3)], from: 'p2'),
              Line('Move', [spot(11, 5), spot(9.8, 5)], from: 'p3'),
              Line('Handoff', [spot(6, 10), spot(7, 9)], from: 'p0', to: 'p1'),
              Line(
                'Pass',
                [spot(7, 9), spot(6, 10)],
                from: 'p1',
                to: 'p0',
                bounce: true,
              ),
            ];
            final cut = TransitionPlan(s).advance()..rate = rate;
            cut.lines = [
              Line('Pass', [spot(6, 7), spot(9, 5.3)], from: 'p0', to: 'p2'),
              Line('Move', [
                spot(9, 5.3),
                spot(count == 4 ? 11 : 10, 6),
              ], from: 'p2'),
            ];
            final shot = TransitionPlan(cut).advance()..rate = rate;
            shot.lines = [
              Line(
                'Shot',
                [shot.find('p2')!.pos, spot(7.5, 1.575)],
                from: 'p2',
                layup: count != 10,
              ),
            ];
            p.slides.addAll([cut, shot, TransitionPlan(shot).advance()]);
            final a = Acting(Play.parse(p.toJson()));
            for (double t = 0; t < a.total; t += .03) {
              final (i, u) = a.movie.sample(t * 1000);
              final plan = a.movie.plans[i], b = a.ball(t)!;
              expect(
                (Offset(b.x, b.z) - plan.ball(u)!).distance,
                lessThan(2e-6),
              );
              expect(b.y, greaterThanOrEqualTo(ballSize - 1e-6));
              for (final actor in a.actors) {
                final pose = actor.pose(t);
                expect(actor.place(t), plan.tracks[actor.id]!.at(u));
                expect(pose.hand.every((x) => x.length.isFinite), true);
                expect(pose.foot.every((x) => x.sole.y > -.002), true);
              }
            }
            for (final end in a.movie.ends) {
              final t = end / 1000;
              expect((a.ball(t - .0001)! - a.ball(t)!).length, lessThan(.02));
            }
          }
        }
      }
    },
  );
  test('a moving catch into a shot keeps the high release on fast slides', () {
    for (final speed in [.75, 1.0, 2.0, 3.0]) {
      final play = drill('pullup');
      play.slides.first.rate = speed;
      final a = Acting(play);
      final release = a.movie.plans.first.transfers.last.start * 2.4 / speed;
      final actor = a.actors.last;
      expect(a.ball(release)!.y, greaterThan(2.2));
      expect(
        (actor.pose(release).hand[1] - a.ball(release)!).length,
        lessThan(.2),
      );
      for (final foot in actor.pose(release - .24).foot) {
        expect(foot.planted, true);
      }
    }
  });
  test('a knee never flips when a player turns round to run', () {
    final play = drill('defense'), s = play.slides.first;
    for (final angle in [0.0, 180.0]) {
      s.items.first.angle = angle;
      s.lines.single.points = [const Offset(10, 6), const Offset(10, 9)];
      final a = Acting(play).actors.first;
      for (double t = .01; t < 2.4; t += .01) {
        final now = a.pose(t), old = a.pose(t - .01);
        for (final side in [0, 1]) {
          expect((now.knee[side] - old.knee[side]).length, lessThan(.13));
        }
      }
    }
  });
  test('a layup out of range leaves a hand-placed player alone', () {
    final play = drill('layup'), s = play.slides.first;
    final next = play.slides.last.items.first;
    s.items.first.pos = const Offset(7.5, 12);
    s.lines.single.points.first = const Offset(7.5, 12);
    next
      ..pos = const Offset(3, 3)
      ..manual = true;
    play.propagate(0);
    expect(next.pos, const Offset(3, 3));
  });
}
