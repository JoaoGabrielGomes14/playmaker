import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/model.dart';
import '../tool/review.dart' show drill;

void main() {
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
}
