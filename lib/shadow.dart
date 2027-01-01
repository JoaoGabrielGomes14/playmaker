import 'dart:math';
import 'dart:ui';
import 'package:vector_math/vector_math.dart' show Vector3;
import 'acting.dart' show Pose, Foot, smooth;
import 'footwork.dart' show Study;
import 'handling.dart';
import 'model.dart';

/// What the defender does just before a move, for the player to read. Left and
/// right are as the player with the ball sees them.
enum Cue {
  left('Steps left', 'The defender steps left.', 'Go right'),
  right('Steps right', 'The defender steps right.', 'Go left'),
  back('Drops back', 'The defender drops back.', 'Pull up and shoot'),
  close('Comes close', 'The defender comes close.', 'Drive past'),
  reach('Reaches', 'The defender reaches for the ball.', 'Change hands'),
  jump('Jumps', 'The defender jumps.', 'Drive past');

  /// The choice, what is said about it, and the answer that usually fits.
  final String label, seen, usual;
  const Cue(this.label, this.seen, this.usual);

  /// The answers offered next to the right one.
  static const answers = [
    'Go left',
    'Go right',
    'Drive past',
    'Pull up and shoot',
    'Change hands',
    'Step back',
    'Pass',
    'Hold the ball',
  ];

  /// Answers that are clearly not it, so that nobody has to argue.
  List<String> get _wrong => switch (this) {
    left => const ['Go left', 'Hold the ball', 'Step back'],
    right => const ['Go right', 'Hold the ball', 'Step back'],
    back => const ['Drive past', 'Hold the ball', 'Change hands'],
    close => const ['Pull up and shoot', 'Hold the ball', 'Step back'],
    reach => const ['Hold the ball', 'Pull up and shoot', 'Step back'],
    jump => const ['Pull up and shoot', 'Hold the ball', 'Step back'],
  };
}

/// What the player sees and what is right then, in the coach's words or, when
/// [answer] is empty, the usual one.
class Read {
  Cue cue;
  String answer;
  Read(this.cue, [this.answer = '']);
  String get right => answer.isEmpty ? cue.usual : answer;

  /// Three to choose from, always in the same order so that the place of the
  /// right one gives nothing away.
  List<String> get options {
    final list = [right, ...cue._wrong.where((w) => w != right).take(2)];
    int at(String a) {
      final i = Cue.answers.indexOf(a);
      return i < 0 ? right.length % (Cue.answers.length + 1) : i;
    }

    return list..sort((a, b) => at(a).compareTo(at(b)));
  }

  Json toJson() => {'cue': cue.name, if (answer.isNotEmpty) 'answer': answer};

  /// The same for the other hand.
  Read get mirrored => Read(
    switch (cue) {
      Cue.left => Cue.right,
      Cue.right => Cue.left,
      _ => cue,
    },
    switch (answer) {
      'Go left' => 'Go right',
      'Go right' => 'Go left',
      _ => answer,
    },
  );
  static Read? parse(Object? j) {
    if (j is! Map) return null;
    // A cue of a later version is left out, not guessed.
    final cue = Cue.values.where((c) => c.name == j['cue']).firstOrNull;
    final answer = j['answer'];
    return cue == null
        ? null
        : Read(
            cue,
            answer is String && answer.length <= 80 ? answer.trim() : '',
          );
  }
}

/// How much room the defender leaves, in metres.
const rooms = {'Tight': 1.05, 'Normal': 1.4, 'Loose': 2.1};

/// One foot going from one place to the next.
class _Step {
  final double from, to;
  final Offset a, b;
  final double turnA, turnB, high;

  /// How far it swings around the other foot.
  final Offset bow;
  _Step(
    this.from,
    this.to,
    this.a,
    this.b,
    this.turnA,
    this.turnB,
    this.high, [
    this.bow = Offset.zero,
  ]);
}

/// A spell in which the defender is off the way: from, all of it, until, then
/// to which side, how far in front and how far beside.
typedef _Aside = (double, double, double, double, double, double);

/// The defender of a [Motion]. They see everything a moment late, push off
/// with the strength of a person and stay between the ball and the basket for
/// as long as they can. The player with the ball never changes for them.
class Shadow {
  static const _rate = 60, _body = .74, _clear = .43;
  final Motion motion;
  final double room;
  final _p = <Offset>[], _yaw = <double>[], _run = <double>[];
  final _lunge = <double>[];
  final _steps = [<_Step>[], <_Step>[]];
  final _start = <(Offset, double)>[];

  /// Jumps as the moment of leaving the floor and the time in the air, and
  /// the spells in which a hand goes for the ball.
  final jumps = <(double, double)>[];
  final _pokes = <(double, double)>[];

  final _asides = <_Aside>[];

  /// When each read can be seen, by move.
  final reads = <int, (double, double)>{};

  Shadow(this.motion) : room = motion.routine.room {
    _cues();
    _move();
    _walk();
    _sink();
  }

  double get _total => motion.total;
  int get _count => (_total * _rate).ceil() + 1;
  Offset _way = const Offset(0, -1);

  /// The basket counts once the movement has a place on the court.
  late final _placed = motion.drawn || motion.hit != null;

  void _cues() {
    for (final (i, p) in motion.routine.parts.indexed) {
      final c = motion.clip(i);
      if (p.read == null || c == null) continue;
      // At the very start there is no time before the move.
      final far = p.read!.cue == Cue.back ? .75 : .5;
      final from = max(0.0, c.start - far);
      reads[i] = (from, max(from + .4, c.start + .06));
      if (p.read!.cue == Cue.jump) jumps.add((from + .1, .44));
      if (p.read!.cue == Cue.reach) _pokes.add((from, from + .62));
    }
    for (final MapEntry(key: i, value: (_, end)) in reads.entries) {
      // Whoever goes for it is late for a while. Only a step back is safe.
      final cue = motion.routine.parts[i].read!.cue;
      if (cue == Cue.back) continue;
      final s = switch (cue) {
        Cue.left => -1.0,
        Cue.right => 1.0,
        _ => -_ballSide(end + .25),
      };
      // In time for what they do next.
      final next = reads.values
          .map((r) => r.$1 - .5)
          .where((t) => t > end)
          .fold(end + 1.7, min);
      _asides.add((end - .05, end + .3, max(end + .7, next), s, .05, 1.0));
    }
    if (motion.passed case final at?) {
      _asides.add((at - .7, at - .25, at + .6, -_ballSide(at), .85, .72));
    }
    if (motion.release case final at?) {
      // Nobody stands in front of a layup. They contest it from the side.
      final before = motion.root(max(0, at - .45));
      if ((motion.root(at) - before).distance > .8) {
        _asides.add((at - .85, at - .35, 1e9, -_ballSide(at - .5), .3, .86));
      }
      if (jumps.isEmpty || at > jumps.last.$1 + jumps.last.$2 + .25) {
        jumps.add((at - .02, .46));
      }
    }
  }

  /// On which side of the way to the basket the ball is.
  double _ballSide(double t) {
    final man = motion.root(t), ball = motion.ball(t);
    if (ball == null) return 1;
    final way = _goal(man, t);
    final d = Offset(ball.x, ball.z) - man;
    return d.dy * way.dx - d.dx * way.dy < 0 ? -1 : 1;
  }

  bool _air(double t) => jumps.any((j) => t > j.$1 && t < j.$1 + j.$2);

  Offset _goal(Offset at, double t) {
    if (!_placed) {
      final a = motion.course(t);
      return Offset(sin(a), -cos(a));
    }
    final d = rimSpot - at;
    // Under the basket the way there means nothing any more.
    return d.distance < .7 ? _way : d / d.distance;
  }

  void _move() {
    const dt = 1 / _rate;
    _way = _goal(motion.root(0), 0);
    var p = motion.root(0) + _way * room, v = Offset.zero;
    var yaw = _facing(_way);
    for (int i = 0; i < _count; i++) {
      final t = min(_total, i * dt);
      final read = _reading(t);
      // A defender who has just been fooled takes longer to see the next step.
      final late = reads.values.any((r) => t > r.$2 - .1 && t < r.$2 + .3)
          ? .3
          : .16;
      final seen = max(0.0, t - late), man = motion.root(seen);
      final speed =
          (motion.root(seen + .03) - motion.root(max(0, seen - .03))) /
          (.03 + min(.03, seen) + 1e-9);
      _way = _goal(motion.root(t), t);
      final side = Offset(-_way.dy, _way.dx);
      final here = motion.root(t), gap = p - here;
      final ahead = gap.dx * _way.dx + gap.dy * _way.dy;
      var space = room;
      if (_placed) space = min(space, max(.8, (rimSpot - here).distance * .62));
      var lunge = 0.0, target = Offset.zero;
      final beaten = ahead < .3;
      if (beaten) {
        // At the hip, and round to the front again if there is time.
        final s = gap.dx * side.dx + gap.dy * side.dy < 0 ? -1.0 : 1.0;
        target = man + speed * (late + .1) + _way * .5 + side * (s * .78);
      } else {
        target = man + speed * (late * .8);
        if (read != null) {
          switch (read) {
            case Cue.left:
              target -= side * .95;
              lunge = 1;
            case Cue.right:
              target += side * .95;
              lunge = 1;
            case Cue.back:
              space += 1.4;
              lunge = .6;
            case Cue.close:
              space = .86;
              lunge = .5;
            case Cue.reach:
              space = min(space, 1.0);
              lunge = .7;
            case Cue.jump:
              break;
          }
        }
        target += _way * space;
      }
      for (final (from, full, to, s, front, beside) in _asides) {
        if (t < from || t > to) continue;
        final w =
            smooth((t - from) / (full - from)) *
            (1 - smooth((t - to + .5) / .5));
        final place =
            man + speed * (late * .6) + _way * front + side * (s * beside);
        target = Offset.lerp(target, place, w)!;
      }
      var push = (target - p) * 30 - v * 10.5;
      // Make way before the two meet, to the side the defender is on.
      if (gap.distance < 1.05) {
        final out = gap / max(.05, gap.distance);
        push += out * ((1.05 - gap.distance) * 60);
      }
      // The play is over. No need to go anywhere.
      if (motion.release case final at? when t > at + .6) push = v * -7;
      final strength = read != null ? 13.0 : 10.0;
      if (push.distance > strength) push = push / push.distance * strength;
      if (_air(t)) push = Offset.zero;
      v += push * dt;
      final top = beaten || _run.isNotEmpty && _run.last > .5 ? 6.0 : 4.3;
      if (v.distance > top) v = v / v.distance * top;
      p += v * dt;
      final off = p - motion.root(t);
      if (off.distance < .6)
        p = motion.root(t) + off / max(.01, off.distance) * .6;
      p = Offset(p.dx.clamp(.4, 14.6), p.dy.clamp(.75, 27.3));
      final fast = smooth((v.distance - 2.9) / 1.3);
      final running = (_run.isEmpty ? 0.0 : _run.last);
      _run.add(running + (fast - running).clamp(-dt / .22, dt / .22));
      _lunge.add(lunge);
      // Chest to the ball, and hips round to the way when it gets fast.
      var look = _facing(p - man);
      if (v.distance > .5) {
        look += wrap(atan2(v.dx, -v.dy) - look) * .8 * _run.last;
      }
      yaw += wrap(look - yaw).clamp(-8.5 * dt, 8.5 * dt);
      _p.add(p);
      _yaw.add(yaw);
    }
    _soften();
  }

  double _facing(Offset away) => atan2(-away.dx, away.dy);

  Cue? _reading(double t) {
    for (final MapEntry(key: i, value: (a, b)) in reads.entries) {
      if (t >= a && t < b) return motion.routine.parts[i].read!.cue;
    }
    return null;
  }

  /// Clear of the body and of the ball.
  Offset _apart(Offset p, double t) {
    final man = motion.root(t), ball = motion.ball(t);
    var d = p - man;
    if (d.distance < .01) d = _way;
    if (d.distance < _body) p = man + d / d.distance * _body;
    // A passed ball is not dodged.
    if (ball != null &&
        ball.y < 1.5 &&
        (Offset(ball.x, ball.z) - man).distance < .85) {
      final at = Offset(ball.x, ball.z), e = p - at;
      if (e.distance < _clear && e.distance > .01) {
        p = at + e / e.distance * _clear;
        // Squeezed between both: out along the body.
        final f = p - man;
        if (f.distance < _body) p = man + f / f.distance * _body;
      }
    }
    return p;
  }

  /// Evens out the way, and makes room early instead of all at once.
  void _soften() {
    List<Offset> even(List<Offset> k, int wide) => [
      for (int i = 0; i < k.length; i++)
        () {
          var sum = Offset.zero, all = 0.0;
          for (int d = -wide; d <= wide; d++) {
            final w = wide + 1.0 - d.abs();
            sum += k[(i + d).clamp(0, k.length - 1)] * w;
            all += w;
          }
          return sum / all;
        }(),
    ];
    final smoothed = even(_p, 6);
    _p.setAll(0, smoothed);
    for (int pass = 0; pass < 30; pass++) {
      var most = 0.0;
      final by = [
        for (final (i, p) in _p.indexed) _apart(p, min(_total, i / _rate)) - p,
      ];
      for (final o in by) {
        most = max(most, o.distance);
      }
      if (most < .006) break;
      final wide = even(by, pass < 10 ? 12 : 5);
      for (int i = 0; i < _p.length; i++) {
        _p[i] += wide[i] * 1.7;
      }
    }
  }

  double _read(List<double> k, double t) {
    final x = (t * _rate).clamp(0.0, k.length - 1.0), i = x.floor();
    final b = k[min(i + 1, k.length - 1)];
    return k[i] + (b - k[i]) * (x - i);
  }

  /// Where the middle of the body is over the floor.
  Offset root(double t) {
    final x = (t * _rate).clamp(0.0, _p.length - 1.0), i = x.floor();
    return Offset.lerp(_p[i], _p[min(i + 1, _p.length - 1)], x - i)!;
  }

  double facing(double t) => _read(_yaw, t);
  Offset _speed(double t) => (root(t + .04) - root(t - .04)) / .08;

  Offset _stance(int side, double t) {
    final yaw = facing(t), run = _read(_run, t);
    final wide = .3 - .19 * run + .06 * _read(_lunge, t);
    final s = side == 0 ? -1.0 : 1.0;
    return root(t) +
        Offset(cos(yaw), sin(yaw)) * (s * wide) +
        Offset(sin(yaw), -cos(yaw)) * (s * .07 * (1 - run));
  }

  /// One foot after the other, each set down where the body will be.
  void _walk() {
    final at = [_stance(0, 0), _stance(1, 0)], turn = [facing(0), facing(0)];
    for (int s = 0; s < 2; s++) {
      _start.add((at[s], turn[s]));
    }
    final busy = [0.0, 0.0], left = [0.0, 0.0];
    for (int i = 0; i < _count; i++) {
      final t = i / _rate;
      if (jumps.where((j) => (t - j.$1).abs() < .5 / _rate).firstOrNull
          case (final _, final air)?) {
        // Both leave together and land together.
        for (int s = 0; s < 2; s++) {
          if (busy[s] > t) {
            // Out of a step, straight into the jump.
            final last = _steps[s].removeLast();
            final u = smooth((t - last.from) / (last.to - last.from));
            _steps[s].add(
              _Step(
                last.from,
                t,
                last.a,
                Offset.lerp(last.a, last.b, u)!,
                last.turnA,
                last.turnA + wrap(last.turnB - last.turnA) * u,
                last.high,
              ),
            );
            at[s] = _steps[s].last.b;
            turn[s] = _steps[s].last.turnB;
          }
          _put(s, t, t + air, at, turn, 0);
          busy[s] = t + air;
        }
        continue;
      }
      if (jumps.any((j) => t > j.$1 - .12 && t < j.$1 + j.$2 + .06)) continue;
      final run = _read(_run, t), v = _speed(t).distance;
      final length = (.25 - .022 * v).clamp(.15, .25);
      double off(int s) {
        final next = _stance(s, t + .08);
        return (next - at[s]).distance +
            .3 * wrap(facing(t + .08) - turn[s]).abs();
      }

      bool free(int s) {
        if (busy[s] > t) return false;
        final other = busy[1 - s];
        // Running, the next foot leaves before the last one is down.
        return other <= t ||
            run > .6 && (t - left[1 - s]) > (other - left[1 - s]) * .6;
      }

      final e = [off(0), off(1)];
      final go = _speed(t + .1), yaw = facing(t);
      final lead = go.dx * cos(yaw) + go.dy * sin(yaw) < 0 ? 0 : 1;
      final first = (e[0] - e[1]).abs() < .07 ? lead : (e[0] > e[1] ? 0 : 1);
      if (e[first] < .13 || !free(first)) continue;
      final end = t + length;
      left[first] = t;
      busy[first] = end;
      _put(first, t, end, at, turn, .045 + .1 * run);
    }
  }

  void _put(
    int s,
    double from,
    double to,
    List<Offset> at,
    List<double> turn,
    double high,
  ) {
    // Down a little ahead, so that the body passes over it.
    final until = min(_total, to + (high == 0 ? 0 : (to - from) * .45));
    final yaw = turn[s] + wrap(facing(until) - turn[s]);
    final out = Offset(cos(yaw), sin(yaw)) * (s == 0 ? -1.0 : 1.0);
    var b = _stance(s, until);
    // Never on the other shoe, nor through that leg on the way.
    final other = at[1 - s], beside = b - other;
    final wide = beside.dx * out.dx + beside.dy * out.dy;
    if (high > 0 && beside.distance < .34 && wide < .2) b += out * (.2 - wide);
    final way = b - at[s], l = max(1e-6, way.distanceSquared);
    final to0 = other - at[s];
    final u = ((to0.dx * way.dx + to0.dy * way.dy) / l).clamp(0.0, 1.0);
    final past = at[s] + way * u - other;
    final bow = high > 0 && u > 0 && u < 1 && past.distance < .22
        ? out * (.24 - past.distance)
        : Offset.zero;
    _steps[s].add(_Step(from, to, at[s], b, turn[s], yaw, high, bow));
    at[s] = b;
    turn[s] = yaw;
  }

  double _height(double t) {
    for (final (from, air) in jumps) {
      final d = t - from;
      if (d > 0 && d < air) return 4.905 * d * (air - d);
    }
    return 0;
  }

  Foot foot(int side, double t) {
    final list = _steps[side], up = _height(t);
    final i = list.lastIndexWhere((s) => s.from <= t);
    var (at, turn) = i < 0 ? _start[side] : (list[i].b, list[i].turnB);
    var lift = 0.0, pitch = 0.0;
    if (i >= 0 && t < list[i].to) {
      final s = list[i], u = (t - s.from) / (s.to - s.from);
      at = Offset.lerp(s.a, s.b, smooth(u))! + s.bow * sin(pi * u);
      turn = s.turnA + (s.turnB - s.turnA) * smooth(u);
      lift = s.high * sin(pi * u);
      pitch = (s.high * 3.2) * sin(pi * min(1, u * 1.25)).clamp(0, 1);
    }
    for (final (from, air) in jumps) {
      final d = t - from;
      if (d > -.1 && d < 0) pitch = max(pitch, .38 * smooth((d + .1) / .1));
      if (d >= 0 && d < air) pitch = .38 + .16 * sin(pi * d / air);
      if (d >= air && d < air + .1) {
        pitch = max(pitch, .38 * (1 - smooth((d - air) / .1)));
      }
    }
    final h = lift + up;
    return Foot(Vector3(at.dx, h, at.dy), turn, pitch, h < 1e-7);
  }

  static double _bump(double t, double from, double to, double soft) =>
      smooth((t - from) / soft) * (1 - smooth((t - to + soft) / soft));

  /// How high the hips can be so that no long step pulls them down at once.
  /// They sink early and come up again slowly.
  final _top = <double>[];
  void _sink() {
    final need = [
      for (int i = 0; i < _count; i++) _legs(min(_total, i / _rate)).hips.y,
    ];
    const wide = 5;
    double at(List<double> k, int i) => k[i.clamp(0, k.length - 1)];
    final low = [
      for (int i = 0; i < _count; i++)
        [for (int d = -wide; d <= wide; d++) at(need, i + d)].reduce(min),
    ];
    for (int i = 0; i < _count; i++) {
      var sum = 0.0;
      for (int d = -wide; d <= wide; d++) {
        sum += at(low, i + d);
      }
      _top.add(sum / (2 * wide + 1));
    }
  }

  /// How far the hands are up against a shot, from 0 to 1.
  double _contest(double t) => [
    for (final (from, air) in jumps) _bump(t - from, -.16, air + .3, .16),
  ].fold(0.0, max);

  /// The angle from the way the body faces to the ball.
  double _look(double t) {
    final ball = motion.ball(t);
    return ball == null
        ? 0
        : wrap(_facing(root(t) - Offset(ball.x, ball.z)) - facing(t));
  }

  /// Everything but the arms.
  Pose _legs(double t) {
    final run = _read(_run, t);
    var bend = .74 - .36 * run + .02 * sin(t * 5);
    for (final (from, air) in jumps) {
      final d = t - from;
      bend +=
          .2 * _bump(d, -.28, -.02, .12) -
          .62 * _bump(d, -.06, air + .04, .07) +
          .16 * _bump(d, air - .02, air + .42, .12);
    }
    return Study.lower(
      [foot(0, t), foot(1, t)],
      facing(t),
      .5,
      bend.clamp(0, 1),
      _look(t).clamp(-.55, .55) * (.25 + .5 * run),
      over: root(t),
      top: _top.length == _count ? _read(_top, t) : 9,
    );
  }

  Pose pose(double t) {
    final run = _read(_run, t), yaw = facing(t), contest = _contest(t);
    final ball = motion.ball(t), man = motion.pose(t), look = yaw + _look(t);
    final p = _legs(t), feet = p.foot;
    p.headYaw = yaw + wrap(look - yaw).clamp(-1.15, 1.15);
    p.gaze = ball == null || ball.y > 1.3 ? -.12 : .22;
    var poke = 0.0;
    for (final (from, to) in _pokes) {
      poke = max(poke, _bump(t, from, to, .2));
    }
    final front = frontOf(p.chestYaw), across = rightOf(p.chestYaw);
    final up = Vector3(0, 1, 0);
    final on = ball == null || (ball - p.neck).dot(across) >= 0 ? 1 : 0;
    for (int i = 0; i < 2; i++) {
      final s = i == 0 ? -1.0 : 1.0, near = i == on;
      final shoulder = p.neck - p.spine * .065 + across * (s * .196);
      // Wide and ready: the hand on the ball low, the other in the lane.
      var hand =
          p.neck +
          across * (s * (.52 - .03 * sin(t * 4.4 + i))) +
          up * ((near ? -.34 : -.1) + .035 * sin(t * 5.1 + i * 2)) +
          front * (near ? .36 : .27);
      // Running arms swing against the legs.
      final swing = (feet[i].sole - feet[1 - i].sole).dot(front).clamp(-.8, .8);
      hand = _blend(
        hand,
        shoulder +
            across * (s * .06) -
            up * (.3 - .1 * swing.abs()) +
            front * (.14 - .32 * swing),
        run,
      );
      final high =
          shoulder +
          up * (near ? .52 : .16) +
          front * (near ? .22 : .3) +
          across * (s * (near ? .02 : .22));
      hand = _blend(hand, high, contest);
      if (near && ball != null) {
        final to = ball - shoulder, far = to.length;
        // Active hands follow a ball that comes near. A reach goes for it.
        final want = max(
          poke,
          .35 * (1 - smooth((far - .75) / .5)) * (1 - run),
        );
        final aim = shoulder + to * (min(far - .17, .59) / max(.2, far));
        hand = _blend(hand, aim, want * (1 - contest));
      }
      hand = _free(hand, man, ball);
      final reach = hand - shoulder;
      if (reach.length > .6) hand = shoulder + reach * (.6 / reach.length);
      final raised = max(contest, 0.0);
      final fore = _blend(
        up * .9 + front * .5,
        front + up * .1,
        near ? poke : 0,
      );
      Study.arm(
        p,
        i,
        hand,
        across * (s * (1 - .5 * run)) - up - front * (.28 + .6 * run),
        _blend(fore + across * (s * .2), up + front * .15, raised),
        _blend(front + up * .1, front, raised)..normalize(),
      );
    }
    return p;
  }

  /// Hands stay out of the other body and beside the ball.
  static Vector3 _free(Vector3 hand, Pose man, Vector3? ball) {
    final spine = man.neck - man.hips, l = spine.length2;
    final u = ((hand - man.hips).dot(spine) / l).clamp(-.1, 1.25);
    final near = man.hips + spine * u, d = hand - near;
    if (d.length < .24 && d.length > .001) {
      hand = near + d * (.24 / d.length);
    }
    if (ball != null) {
      final e = hand - ball;
      if (e.length < .17 && e.length > .001) {
        hand = ball + e * (.17 / e.length);
      }
    }
    return hand;
  }

  static Vector3 _blend(Vector3 a, Vector3 b, double t) => a * (1 - t) + b * t;
}
