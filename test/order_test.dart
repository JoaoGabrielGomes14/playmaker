import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/acting.dart';
import 'package:playmaker/model.dart';

const home = Offset(7.7, 9.6), mate = Offset(13.9, 5.6);
final paths = <String, List<Offset>>{
  'short': [home, const Offset(7.7, 8)],
  'straight': [home, const Offset(2, 3)],
  'curve': [
    home,
    const Offset(8.6, 4.6),
    const Offset(6.8, 1.7),
    const Offset(.9, 1.2),
  ],
};

/// Player a has the ball, b is the target and c waits elsewhere.
Play court(List<Line> lines, {double rate = 1}) {
  final p = Play('Order'), s = p.slides.first..rate = rate;
  s.items = [
    Piece('Attack', home, key: 'a', number: '1'),
    Piece('Attack', mate, key: 'b', number: '2'),
    Piece('Attack', const Offset(1.5, 6), key: 'c', number: '3'),
  ];
  s.owner = 'a';
  s.lines = lines;
  p.slides.add(TransitionPlan(s).advance());
  return p;
}

Line pass({bool bounce = false, String kind = 'Pass'}) =>
    Line(kind, [home, mate], from: 'a', to: 'b', bounce: bounce);
Line run(String path, [String kind = 'Move']) =>
    Line(kind, [...paths[path]!], from: 'a', straight: path == 'straight');
Line cut() => Line('Move', [mate, const Offset(10, 2)], from: 'b');

List<Offset> shape(Play p, Line l) {
  final path = TransitionPlan(p.slides.first).paths[l]!;
  return [for (int i = 0; i <= 20; i++) path.at(i / 20)];
}

void same(List<Offset> a, List<Offset> b) {
  for (int i = 0; i < a.length; i++) {
    expect((a[i] - b[i]).distance, lessThan(1e-9), reason: 'point $i');
  }
}

/// Everything 2D, 3D, the film and the next slide rely on.
void sound(Play p) {
  final acting = Acting(p), movie = acting.movie;
  for (double t = 0; t < acting.total; t += .02) {
    final (i, u) = movie.sample(t * 1000);
    final plan = movie.plans[i], ball = acting.ball(t)!, flat = plan.ball(u)!;
    expect((Offset(ball.x, ball.z) - flat).distance, lessThan(2e-6));
    for (final x in acting.actors) {
      expect(x.place(t), plan.tracks[x.id]!.at(u));
    }
  }
  final first = movie.plans.first, next = p.slides[1];
  for (final x in next.items) {
    expect((first.tracks[x.id]!.at(1) - x.pos).distance, lessThan(1e-9));
  }
}

void main() {
  for (final path in paths.keys) {
    for (final bounce in [false, true]) {
      for (final moving in [false, true]) {
        for (final rate in [.5, 1.0, 2.0]) {
          test('pass then $path run, bounce $bounce, moving receiver $moving, '
              'speed $rate', () {
            final others = [if (moving) cut()];
            final only = pass(bounce: bounce), l = pass(bounce: bounce);
            final alone = court([only, ...others], rate: rate);
            final p = court([l, run(path), ...others], rate: rate);
            // The line stays exactly as it was drawn.
            same(shape(p, l), shape(alone, only));
            expect((shape(p, l).first - home).distance, lessThan(.7));

            final plan = Movie(p).plans.first, was = Movie(alone).plans.first;
            final f = plan.transfers.single, g = was.transfers.single;
            expect(f.start, lessThan(g.start));
            expect(f.end - f.start, greaterThan(g.end - g.start - .02));
            final way = plan.tracks['a']!;
            // He passes, pauses for about half a second at normal speed,
            // leaves while the ball flies and arrives with everyone else.
            final ms = 2400 / rate, go = way.legs.last.$1;
            expect(way.at(f.start), home);
            expect(way.at(go), home);
            expect((go - f.start) * ms, closeTo(rate > 1 ? 212 : 500, 15));
            expect(f.start * ms, greaterThan(340));
            expect(go, lessThan(.48));
            expect((way.at(f.end) - home).distance, greaterThan(.05));
            expect((way.at(.98) - way.at(1)).distance, greaterThan(.01));
            expect((way.at(1) - paths[path]!.last).distance, lessThan(1e-9));
            sound(p);
          });
        }
      }
    }
  }
  for (final kind in ['Move', 'Dribble']) {
    for (final path in paths.keys) {
      test('$kind along $path, then pass, stays on the run', () {
        final l = pass();
        final p = court([run(path, kind), l]);
        final plan = Movie(p).plans.first, f = plan.transfers.single;
        final way = plan.tracks['a']!;
        expect(f.start, closeTo(.67, 1e-9));
        for (final t in [.1, .4, .67, .9]) {
          expect(
            (way.at(t) - Track.line(paths[path]!, path == 'straight').at(t))
                .distance,
            lessThan(1e-9),
          );
        }
        sound(p);
      });
    }
  }
  test('drawing on after a dribble and a pass leaves the pass alone', () {
    final l = pass(), m = pass();
    final p = court([run('curve', 'Dribble'), l]);
    final q = court([
      run('curve', 'Dribble'),
      m,
      Line('Move', [paths['curve']!.last, const Offset(4, 6)], from: 'a'),
    ]);
    same(shape(p, l), shape(q, m));
    expect(TransitionPlan(q.slides.first).tracks['a']!.at(1).dx, 4);
    sound(q);
  });
  test('catch, pass on and cut', () {
    final give = pass();
    final on = Line('Pass', [mate, const Offset(1.5, 6)], from: 'b', to: 'c');
    final off = Line('Move', [mate, const Offset(9, 1)], from: 'b');
    final p = court([give, on, off]);
    final plan = Movie(p).plans.first, way = plan.tracks['b']!;
    final [first, second] = plan.transfers;
    // Waits for the ball, passes from the same spot, then goes.
    for (final t in [first.start, first.end, second.start]) {
      expect(way.at(t), mate);
    }
    expect((way.at(second.end) - mate).distance, greaterThan(.05));
    expect(way.at(1), const Offset(9, 1));
    same(shape(p, on), shape(court([give, on]), on));
    sound(p);
  });
  test('give and go returns the ball to the runner', () {
    final back = Line('Pass', [mate, home], from: 'b', to: 'a');
    final p = court([pass(), run('straight'), back]);
    final plan = Movie(p).plans.first;
    expect(plan.tracks['a']!.at(plan.transfers.first.start), home);
    expect(plan.finalOwner, 'a');
    expect(p.slides[1].owner, 'a');
    sound(p);
  });
  test('a shot or handoff drawn first also happens first', () {
    for (final first in [
      pass(kind: 'Handoff'),
      Line('Shot', [home, const Offset(7.5, 1.575)], from: 'a'),
    ]) {
      final only = court([first]), before = shape(only, first);
      final p = court([first, run('curve')]);
      expect((shape(p, first).first - before.first).distance, lessThan(.01));
      final plan = Movie(p).plans.first;
      expect(plan.tracks['a']!.at(plan.transfers.single.start), home);
      // Enough of the slide is left to run at a human pace.
      expect(plan.tracks['a']!.legs.last.$1, lessThan(.62));
      sound(p);
    }
  });
  test('editing, deleting and redrawing either line', () {
    final l = pass(), go = run('curve');
    final p = court([l, go]), s = p.slides.first;
    final drawn = shape(p, l);
    go.points[1] = const Offset(3, 8);
    go.points.add(const Offset(5, 5));
    same(shape(p, l), drawn);
    s.lines.remove(go);
    same(shape(p, l), drawn);
    s.lines = [go];
    expect(TransitionPlan(s).tracks['a']!.at(.5), isNot(home));
    // Drawn again after the run, the pass comes second.
    s.lines = [go, l];
    expect(TransitionPlan(s).transfers.single.start, closeTo(.67, 1e-9));
    s.lines = [l, go];
    l.points.last = const Offset(1.5, 6);
    l.to = 'c';
    expect((shape(p, l).first - home).distance, lessThan(.7));
    p.propagate(0);
    expect(p.slides[1].owner, 'c');
    sound(p);
  });
  test('saved plays keep the order and old ones open corrected', () {
    final p = court([pass(), run('curve')]);
    final q = Play.decode(jsonEncode(p));
    expect(jsonEncode(q), jsonEncode(p));
    same(
      shape(q, q.slides.first.lines.first),
      shape(p, p.slides.first.lines.first),
    );
    // Three examples written by the first version pass and then move.
    final old =
        (jsonDecode(File('assets/plays.json').readAsStringSync()) as List).map(
          (j) => Play.parse(j),
        );
    var seen = 0;
    for (final play in old) {
      for (final plan in Movie(play).plans) {
        final lines = plan.stage.lines;
        for (final f in plan.transfers) {
          final i = lines.indexWhere((l) => flight(l.kind) && l.from == f.from);
          if (i < 0 ||
              !lines.skip(i).any((l) => l.from == f.from && !flight(l.kind)))
            continue;
          seen++;
          expect(
            plan.tracks[f.from]!.at(f.start),
            plan.stage.find(f.from)!.pos,
          );
        }
      }
    }
    expect(seen, 3);
  });
}
