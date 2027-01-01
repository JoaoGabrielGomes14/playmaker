import 'dart:math';
import 'dart:ui' show Offset;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'acting.dart' show ballSize, smooth;
import 'handling.dart';

/// Curves every move can set. Angles are in degrees to the ball's side.
const trackNames = [
  'face', 'twist', 'side', 'head', 'swayX', 'swayZ', //
  'crouch', 'lean', 'gaze', 'bar', 'wide', 'follow', 'reach',
  'calm',
];

/// A simple setting of a move.
class Option {
  final String key, label;
  final double low, high, normal;

  /// What to call the values, from low to high. Empty for a plain number.
  final List<String> names;
  final String unit;
  const Option(
    this.key,
    this.label,
    this.low,
    this.high,
    this.normal, {
    this.names = const [],
    this.unit = '',
  });
}

const _hand = Option(
  'hand',
  'Starting hand',
  -1,
  1,
  0,
  names: ['Left', 'Auto', 'Right'],
);
const _finish = Option(
  'finish',
  'Finishing hand',
  -1,
  1,
  0,
  names: ['Left', 'Auto', 'Right'],
);
const _tempo = Option('tempo', 'Speed', .6, 1.4, 1, unit: '%');
const _height = Option(
  'height',
  'Dribble height',
  -1,
  1,
  0,
  names: ['Low', 'Medium', 'High'],
);
const _turn = Option('turn', 'Direction', -90, 90, 0, unit: '°');
Option _count(double n) => Option('count', 'Dribbles', 1, 10, n);
Option _go(double low, double high, double v) =>
    Option('distance', 'Distance', low, high, v, unit: 'm');

class Skill {
  final String id, name, group, about;
  final List<Option> options;
  final Take Function(Part p, Entry e) build;

  /// It starts with the ball in both hands, or can also start that way.
  final bool needsHold, fromHold, finishes;

  /// The speed it is reached with (m/s), backwards below zero. A move that
  /// [carries] keeps the speed of its neighbours, one that [brakes] uses it up.
  final double pace;
  final bool carries, brakes;

  /// It can go along a way the coach set on the floor.
  final bool follows;
  final bool Function(Part p)? _travels;
  const Skill(
    this.id,
    this.name,
    this.group,
    this.about,
    this.options,
    this.build, {
    this.needsHold = false,
    this.fromHold = false,
    this.finishes = false,
    this.pace = 0,
    this.carries = false,
    this.brakes = false,
    this.follows = false,
    bool Function(Part p)? travels,
  }) : _travels = travels;
  Option? option(String key) => options.where((o) => o.key == key).firstOrNull;
  bool travels(Part p) => finishes || (_travels?.call(p) ?? false);
}

Vector3 _v(double x, double y, double z) => Vector3(x, y, z);
double _mix(double a, double b, double t) => a + (b - a) * t;
final _top = _v(.12, 1, -.12);

/// Seconds down to the floor and back up to a hand.
(double, double) fall(double from, double to) {
  final a = max(.05, from - ballSize), b = max(.05, to - ballSize);
  double down = .56 * sqrt(2 * a / gravity);
  for (int i = 0; i < 24; i++) {
    final speed = .82 * (a / down + gravity * down / 2);
    final left = speed * speed - 2 * gravity * b;
    if (left > .12) return (down, (speed - sqrt(left)) / gravity);
    down *= .95;
  }
  return (down, sqrt(2 * b / gravity) * .8);
}

/// Seconds between steps at a speed.
double stepTime(double v) => .245 + .3 * exp(-(v.abs() - 1) / 1.6);

/// Height of the ball in the hand, and how low the body gets for it.
double pocket(double h) => h < 0 ? _mix(.82, .52, -h) : _mix(.82, .98, h);
double crouchFor(double h) => h < 0 ? _mix(.08, .25, -h) : _mix(.08, .03, h);

// One dribble with the ball hand from one moment to another.
void _dribble(
  Take k,
  double from,
  double to,
  double x,
  double y,
  double z, {
  double push = 0,
  bool open = true,
  bool close = true,
}) {
  final low = y - .13;
  var (down, back) = fall(low, low + .02);
  final span = to - from, room = span - .09;
  if (down + back > room) {
    final f = room / (down + back);
    down *= f;
    back *= f;
  }
  final rest = span - down - back;
  if (open) k.hold(from, x, y, z, palm: _top);
  k.hold(
    from + rest * .52,
    x + .01,
    low,
    z + .03,
    palm: _top,
    beat: 'Push down',
  );
  k.bounce(from + rest * .52 + down, x + .03, z + .06 + push);
  k.hold(
    from + rest * .52 + down + back,
    x,
    low + .02,
    z + .02,
    palm: _top,
    beat: 'Catch',
  );
  if (close) k.hold(to, x, y, z, palm: _top);
}

// Steps for travelling, ending on the foot opposite the ball.
void _gait(Take k, int steps, double speed, {bool stops = false}) {
  final n = max(2, steps + (steps.isOdd ? 1 : 0));
  final t = k.seconds / n, fast = smooth((speed.abs() - 1.5) / 3.5);
  final swing = min(.42, 2 * t * _mix(.62, .72, fast));
  final wide = _mix(.12, .075, smooth((speed.abs() - 1) / 2.5));
  for (int i = 1; i <= n; i++) {
    final foot = i.isOdd ? 1 : 0;
    // The last two steps of a run that ends come down into a stance.
    final out = stops && i > n - 2 ? max(.19, wide) : wide;
    k.step(
      foot,
      i * t,
      foot == 0 ? -out : out,
      stops && i == n - 1 ? .1 : .04,
      yaw: foot == 0 ? -5 : 5,
      ref: i * t + (2 * t - swing) * _mix(.5, .4, fast),
      swing: swing,
      rise: .05 + .02 * speed.abs(),
    );
  }
}

/// How fast a player goes along a way: up to speed, slower through bends and
/// ready for what follows, with the seconds that takes.
(double, List<(double, double)>) ride(
  Bend way,
  double from,
  double pace,
  double to,
) {
  const up = 3.4, down = 3.9, side = 5.2;
  final n = max(8, (way.length / .05).ceil()), ds = way.length / n;
  final v = [
    for (int i = 0; i <= n; i++)
      min(pace, sqrt(side / max(.05, way.tight(i * ds)))),
  ];
  v[0] = min(v[0], from);
  v[n] = min(v[n], to);
  for (int i = 1; i <= n; i++) {
    v[i] = min(v[i], sqrt(v[i - 1] * v[i - 1] + 2 * up * ds));
  }
  for (int i = n - 1; i >= 0; i--) {
    v[i] = min(v[i], sqrt(v[i + 1] * v[i + 1] + 2 * down * ds));
  }
  final raw = [(0.0, v[0])];
  for (int i = 1; i <= n; i++) {
    raw.add((raw.last.$1 + 2 * ds / max(.08, v[i - 1] + v[i]), v[i]));
  }
  // Muscles do not switch on and off: soften where the effort changes.
  final time = raw.last.$1, m = max(6, (time / .06).round());
  final w = min(.16, time / 5);
  return (
    time,
    [
      for (int i = 0; i <= m; i++)
        () {
          final t = time * i / m;
          if (i == 0 || i == m) return (t, i == 0 ? v[0] : v[n]);
          double sum = 0;
          for (int q = -3; q <= 3; q++) {
            sum += curve(raw, (t + q * w / 3).clamp(0.0, time));
          }
          return (t, sum / 7);
        }(),
    ],
  );
}

Take _move(Part p, Entry e, {required double pace, bool back = false}) {
  if (e.way case final way?) return _along(p, e, way, pace, back);
  final v = pace * (back ? -1 : 1);
  final step = stepTime(pace);
  final per = step > .43 ? 1 : (step > .3 ? 2 : 3);
  final count = p.get('count').round(), cycle = max(.5, step * per);
  final time = cycle * count;
  // Getting up to speed and slowing down for what follows take their share.
  final slow = back
      ? 0.0
      : max(0, pace - e.speed) * .3 + max(0, pace - max(1.2, e.next)) * .16;
  final length = p.set['distance'] ?? max(.4 * time, pace * time - slow);
  final k = Take(
    time,
    distance: back ? -length : length,
    enter: v,
    leave: v,
    turn: p.get('turn'),
    turnFrom: .02,
    turnTo: min(.95, .75 / time + .1),
  );
  _gait(k, per * count, pace);
  _bounceAlong(p, k, pace, count, back);
  return k;
}

/// The same run along a way on the floor. The length decides how many steps
/// it takes, and they always come out as whole, natural strides.
Take _along(Part p, Entry e, Bend way, double pace, bool back) {
  final (ideal, speeds) = ride(way, e.speed.abs(), pace, e.next.abs());
  final mean = way.length / ideal;
  final most = max(2, (way.length / .34).floor() ~/ 2 * 2);
  final n = min(
    most,
    max(2, (ideal / stepTime((mean + pace) / 2) / 2).round() * 2),
  );
  final step = (ideal / n).clamp(.29, .5);
  final time = max(.62, step * n);
  final per = step > .43 ? 1 : (step > .32 ? 2 : 3);
  final most2 = max(1, (time / .47).floor());
  final count = (p.set['count'] ?? (n / per).roundToDouble()).round().clamp(
    1,
    most2,
  );
  final s = back ? -1.0 : 1.0;
  final k =
      Take(
          time,
          distance: way.length * s,
          enter: e.speed,
          leave: speeds.last.$2 * s,
        )
        ..course = way
        ..back = back
        ..speeds = [for (final (t, v) in speeds) (t * time / ideal, v)];
  // A sharp change of direction turns on planted feet first.
  k.swing = e.speed.abs() < .3 ? min(time * .7, .5) : min(time * .8, .42);
  _gait(k, n, mean, stops: e.next.abs() < .5);
  _bounceAlong(p, k, mean, count, back);
  return k;
}

// The ball, the hips and the free arm of a player on the way somewhere.
void _bounceAlong(Part p, Take k, double pace, int count, bool back) {
  final time = k.seconds, cycle = time / count, h = p.get('height');
  final y = pocket(h), fast = smooth((pace - 1.4) / 3.4);
  for (int i = 0; i < count; i++) {
    _dribble(
      k,
      i * cycle,
      (i + 1) * cycle,
      back ? .4 : .33,
      y,
      back ? .06 : .3 + .12 * fast,
      push: back ? -.04 : .05 * pace,
      open: i == 0,
    );
  }
  final low = crouchFor(h) - .05 - .045 * fast + (back ? .1 : 0);
  k
    ..track('crouch', [(0, low), (time, low)])
    ..track('gaze', [(0, .05 + low * .3), (time, .05 + low * .3)])
    ..track('bar', [(0, back ? .7 : .1), (time, back ? .7 : .1)]);
  if (back) {
    k
      ..track('face', [(0, 28), (time, 28)])
      ..track('head', [(0, -14), (time, -14)]);
  }
}

Take _spot(Part p, Entry e, {bool shield = false}) {
  final h = p.get('height') - (shield ? .55 : 0);
  final y = pocket(h.clamp(-1, 1));
  final (down, back) = fall(y - .13, y - .11);
  final cycle = down + back + .17, count = p.get('count').round();
  final length = p.set['distance'] ?? 0.0;
  final k = Take(cycle * count, distance: length, turn: p.get('turn'));
  if (length.abs() > .15) {
    _gait(k, (length.abs() / .45).ceil(), length / k.seconds);
  } else {
    k
      ..step(1, .01, .27, shield ? -.12 : -.05, yaw: shield ? 48 : 10, ref: .1)
      ..step(0, 0, -.25, shield ? .16 : .06, yaw: shield ? 20 : -8, ref: .1);
  }
  for (int i = 0; i < count; i++) {
    _dribble(
      k,
      i * cycle,
      (i + 1) * cycle,
      shield ? .4 : .37,
      y,
      shield ? .02 : .24,
      open: i == 0,
      close: !shield || i < count - 1,
    );
  }
  // The ball comes forward again, past the hip, for whatever follows.
  if (shield) k.hold(k.seconds, .42, y + .1, .17, palm: _top);
  final low = crouchFor(h.clamp(-1, 1)) + (shield ? .06 : .05);
  // The knees pulse with every push.
  k.track('crouch', [
    for (int i = 0; i < count; i++) ...[
      (i * cycle, low - .008),
      ((i + .34) * cycle, low + .014),
    ],
    (k.seconds, low - .008),
  ]);
  final guard = shield ? 1.0 : .45;
  k
    ..track('bar', [(0, guard), (k.seconds, guard)])
    ..track('gaze', [(0, .1), (k.seconds, .1)]);
  if (shield) {
    k
      ..track('face', [(0, 52), (k.seconds, 52)])
      ..track('head', [(0, -34), (k.seconds, -34)])
      ..track('twist', [(0, 8), (k.seconds, 8)]);
  }
  return k;
}

/// How far a move carries. It keeps [share] of the speed it is done at, so
/// that a crossover on the run stays a run.
double _far(
  Part p,
  Entry e,
  double seconds,
  double top, {
  double share = .8,
  double still = .2,
}) {
  if (p.set['distance'] case final far?) return far;
  if (!e.moving) return still;
  final v = (min(e.speed, top) + min(max(0, e.next), top)) / 2;
  final far = p.kind.option('distance');
  return max(still, v * share * seconds).clamp(0, far?.high ?? 9).toDouble();
}

/// Comes in at the speed of the last move and leaves ready for the next.
Take _carry(Take k, Entry e, double top) => k
  ..enter = min(max(0, e.speed), top)
  ..leave = min(max(0, e.next), top);

Take _cross(Part p, Entry e, {bool quick = false}) {
  final k = Take(
    .76,
    distance: _far(p, e, .76, 2.9, share: quick ? .9 : .78),
    across: quick ? -.12 : -.3,
    turn: p.set['turn'] ?? (e.moving && !quick ? -14 : 0),
    turnFrom: .4,
    turnTo: .95,
  )..switches = true;
  k
    ..hold(0, .35, .72, .28, palm: _top)
    ..hold(.11, .41, .62, .26, palm: _v(.55, .85, 0))
    ..hold(.235, .26, .47, .36, palm: _v(.88, .45, -.1), beat: 'Push down')
    ..bounce(.335, -.02, .42)
    ..hold(.48, -.39, .5, .4, other: _v(-.5, .86, -.05), beat: 'Catch')
    ..hold(.76, -.35, .72, .28, other: _v(-.12, 1, -.12))
    ..step(1, .19, .30, .1, yaw: 14, ref: .24)
    ..step(0, .46, -.26, .14, yaw: -18, ref: .55)
    ..step(1, .76, .07, .1, yaw: -4, ref: .88)
    ..track('crouch', [(0, .15), (.24, .27), (.45, .25), (.76, .14)])
    ..track('swayX', [(0, 0), (.2, .09), (.5, -.06), (.76, 0)])
    ..track('side', [(0, 0), (.18, .1), (.45, -.1), (.76, 0)])
    ..track('twist', [(0, 6), (.16, 13), (.42, -14), (.76, -4)])
    ..track('head', [(0, 0), (.16, 11), (.42, -8), (.76, 0)])
    ..track('gaze', [(0, .08), (.3, .15), (.76, .08)])
    ..track('bar', [(0, .2), (.76, .2)]);
  return _carry(k, e, 2.9);
}

Take _between(Part p, Entry e) {
  final k = Take(
    .84,
    distance: _far(p, e, .84, 2.3, share: .76, still: .1),
    across: e.moving ? -.1 : 0,
    turn: p.get('turn'),
    turnFrom: .5,
  )..switches = true;
  k
    ..step(0, 0, -.13, .37, yaw: -6, ref: .33)
    ..step(1, .15, .17, -.2, yaw: 16, ref: .33, swing: .2)
    ..step(0, .59, -.16, .2, yaw: -8, ref: .68)
    ..step(1, .84, .12, .08, yaw: 4, ref: .94)
    ..hold(0, .35, .70, .28, palm: _top)
    ..hold(.12, .40, .60, .30, palm: _v(.6, .8, .1))
    ..hold(.235, .29, .44, .19, palm: _v(.92, .4, .12), beat: 'Push down')
    ..bounce(.335, .02, .05)
    ..hold(.485, -.33, .45, -.04, other: _v(-.75, .6, -.2), beat: 'Catch')
    ..hold(.84, -.35, .72, .28, other: _v(-.12, 1, -.12))
    ..track('crouch', [(0, .14), (.25, .21), (.48, .2), (.84, .1)])
    ..track('lean', [(0, .04), (.3, .12), (.84, 0)])
    ..track('twist', [(0, 6), (.22, -10), (.48, -16), (.84, -4)])
    ..track('side', [(0, 0), (.22, .06), (.48, -.07), (.84, 0)])
    ..track('gaze', [(0, .1), (.3, .2), (.84, .08)])
    ..track('bar', [(0, .2), (.84, .2)]);
  return _carry(k, e, 2.3);
}

Take _behind(Part p, Entry e) {
  final k = Take(
    .88,
    distance: _far(p, e, .88, 2.8, share: .86, still: .15),
    across: e.moving ? -.2 : 0,
    turn: p.set['turn'] ?? (e.moving ? -10 : 0),
    turnFrom: .5,
  )..switches = true;
  if (k.distance > .5) {
    k
      ..step(1, .27, .13, .06, yaw: 8, ref: .36)
      ..step(0, .56, -.16, .06, yaw: -12, ref: .66)
      ..step(1, .88, .1, .06, yaw: 2, ref: .98);
  } else {
    k
      ..step(0, 0, -.26, .1, yaw: -10, ref: .3)
      ..step(1, .05, .26, -.02, yaw: 12, ref: .3)
      ..step(0, .56, -.27, .12, yaw: -12, ref: .66);
  }
  k
    ..hold(0, .36, .76, .24, palm: _top)
    ..hold(.15, .41, .78, .0, palm: _v(.55, .55, .6))
    ..hold(.3, .2, .75, -.30, palm: _v(.8, .35, -.35), beat: 'Push down')
    ..bounce(.42, -.22, -.24)
    ..hold(.585, -.40, .58, .12, other: _v(-.45, .88, -.1), beat: 'Catch')
    ..hold(.88, -.35, .76, .28, other: _v(-.12, 1, -.12))
    ..track('crouch', [(0, .13), (.3, .2), (.55, .2), (.88, .13)])
    ..track('twist', [(0, 6), (.27, 30), (.55, -8), (.88, -4)])
    ..track('swayZ', [(0, 0), (.28, .07), (.6, .03), (.88, 0)])
    ..track('head', [(0, 0), (.25, -6), (.55, -6), (.88, 0)])
    ..track('side', [(0, 0), (.28, .09), (.58, -.05), (.88, 0)])
    ..track('gaze', [(0, .1), (.88, .1)])
    ..track('bar', [(0, .2), (.88, .2)]);
  return _carry(k, e, 2.8);
}

/// A quick low change in front, when the next move needs the other hand.
Take changeHands(Entry e) => _cross(Part('cross'), e, quick: true);

/// A run-up to where a finish begins.
Take drive(Entry e, double distance) => _along(
  Part('jog'),
  e,
  e.way!,
  (1.9 + distance * .3).clamp(2.6, 4.4),
  false,
);

Take putDown(Entry e) {
  final k = Take(
    .62,
    distance: e.next > .6 ? .62 : .25,
    enter: 0,
    leave: e.next.clamp(0, 2.2),
  );
  k
    ..hold(0, .02, 1.0, .33, palm: _v(1, .1, -.3), other: _v(-1, .1, -.3))
    ..hold(.14, .26, .92, .36, palm: _v(.35, .95, -.1), other: null)
    ..hold(.24, .32, .74, .40, palm: _top, beat: 'Push down')
    ..bounce(.4, .34, .46)
    ..step(1, .32, .14, .12, ref: .42)
    ..step(0, .62, -.13, .1, ref: .74)
    ..hold(.62, .33, .80, .3, palm: _top)
    ..track('crouch', [(0, .14), (.25, .2), (.62, .13)]);
  return k;
}

final _r = _v(1, .05, -.35), _l = _v(-1, .05, -.35);

Take pickUp(Entry e) {
  final k = Take(
    .78,
    distance: .1 + .32 * max(0, e.speed),
    enter: e.speed,
    leave: 0,
  )..holds = true;
  k
    ..hold(0, .34, .8, .28, palm: _top)
    ..hold(.1, .33, .68, .32, palm: _top, beat: 'Push down')
    ..bounce(.24, .22, .40)
    ..hold(.42, .1, .66, .36, palm: _r, other: _l, beat: 'Gather')
    ..hold(.78, .04, 1.0, .33, palm: _r, other: _l)
    ..step(1, .3, .24, .12, yaw: 10, ref: .5)
    ..step(0, .46, -.24, .1, yaw: -8, ref: .6)
    ..track('crouch', [(0, .13), (.42, .25), (.78, .16)])
    ..track('lean', [(0, 0), (.42, .1), (.78, .05)]);
  return k;
}

// Everything after a shot has left: the ball drops through the net.
const _after = .85;

/// Finishes off one foot: the gather, two steps, the jump and the landing.
Take _run(Part p, Entry e, String kind) {
  final euro = kind == 'euro', back = kind == 'reverse';
  final float = kind == 'floater';
  final want = p.get('finish'), hand = want == 0 ? 1.0 : want * e.sign;
  // The jump is off the foot opposite the finishing hand.
  final same = hand > 0;
  final a = same ? .30 : .56, b = a + (euro ? .36 : .29), off = b + .17;
  final air = float ? .52 : .62;
  final up = off + air * (float ? .4 : .47), land = off + air;
  final fly = float ? .95 : .47;
  final end = up + fly + _after;
  final shot = float ? p.get('range') : 0.0;
  final k = Take(
    end,
    distance:
        (float
            ? 3.1
            : euro
            ? 4.1
            : 4.45) +
        (same ? 0 : .85),
    enter: float
        ? 2.5
        : euro
        ? 2.7
        : 3.1,
    leave: 0,
  )..shoots = true;
  // The speed of the run goes into the jump, and in the air nothing brakes.
  k.shape = [
    (0, 0),
    (.12, .18),
    (.21, .5),
    (.3, .82),
    (.42, 1),
    (off, 1),
    (land, float ? .8 : .95),
    (land + .5, .26),
    (land + .95, 0),
    (end, 0),
  ];
  final jump = same ? 0 : 1, other = 1 - jump, s = hand;
  double out(int foot) => foot == 0 ? -1 : 1;
  if (!same) k.step(1, .29, .1, .1, ref: .37);
  k
    ..step(
      other,
      a,
      (euro ? .46 : .11) * out(other),
      .16,
      yaw: euro ? 18 * out(other) : 0,
      ref: a + .1,
    )
    ..step(
      jump,
      b,
      (euro ? .40 : .06) * out(jump),
      .17,
      yaw: euro ? 6 * out(jump) : 0,
      ref: b + .08,
      rise: .05,
    )
    ..step(
      jump,
      land,
      .13 * out(jump),
      0,
      ref: land + .05,
      swing: air,
      jump: true,
    )
    ..step(
      other,
      land + .05,
      .15 * out(other),
      .12,
      ref: land + .1,
      swing: land + .05 - (b + .05),
      rise: float ? .38 : .5,
      jump: true,
    )
    ..step(jump, land + .44, .15 * out(jump), .1, ref: land + .55)
    ..step(other, land + .8, .17 * out(other), .06, ref: land + .86);
  // The last dribble comes up into both hands.
  final low = euro ? .84 : .98;
  k
    ..hold(0, .34, .78, .32, palm: _top)
    ..hold(.09, .33, .68, .37, palm: _top, beat: 'Push down')
    ..bounce(.22, .3, .5)
    ..hold(
      .38,
      euro ? .26 : .2,
      .72,
      .36,
      palm: _v(1, .15, -.3),
      other: _v(-1, .15, -.3),
      beat: 'Gather',
    );
  if (euro) {
    k
      ..hold(a + .06, .3 * s, .9, .37, palm: _r, other: _l)
      ..hold(b, -.2 * s, .95, .42, palm: _r, other: _l, beat: 'Second step');
  } else {
    k.hold(b, .16 * s, low, .31, palm: _r, other: _l);
  }
  // After the side step the body is still over the foot it jumps from.
  final by = euro ? .17 : 0.0;
  k.hold(
    off,
    (.14 - by) * s,
    1.34,
    euro ? .4 : .34,
    palm: _v(.75, -.45, -.4),
    other: _v(-.75, -.45, -.4),
    beat: 'Take-off',
  );
  void carry(
    double t,
    double x,
    double y,
    double z,
    Vector3 under, [
    String? beat,
  ]) => k.hold(
    t,
    x * s,
    y,
    z,
    palm: same ? under : null,
    other: same ? null : _v(-under.x, under.y, under.z),
    beat: beat,
  );
  if (float) {
    carry(off + .07, .2, 1.62, .34, _v(.2, -.75, -.6));
    carry(up, .19, 1.93, .40, _v(.05, -.72, -.7), 'Release');
  } else if (back) {
    carry(off + .1, .24, 1.68, .22, _v(.35, -.85, -.1));
    carry(up, .30, 1.98, -.02, _v(.25, -.92, .3), 'Release');
  } else {
    carry(off + .1, .17 - by * .8, 1.70, .37, _v(.35, -.85, -.35));
    carry(up, .16 - by * .5, 1.98, .4, _v(.05, -.95, -.3), 'Release');
  }
  if (!float) {
    k.ball.add(
      Node(up + .24, 'board', _v((back ? -.17 : .17) * s, 3.42, 0), [
        null,
        null,
      ]),
    );
  }
  k.ball.add(Node(up + fly, 'rim', Vector3.zero(), [null, null]));
  final face = back ? 34.0 * s : 0.0;
  k
    ..jumps.add((off, land))
    ..marks.addAll([(a, 'First step'), (land + .06, 'Landing')])
    ..rim = float
        ? Offset(-.15 * s, shot)
        : back
        ? Offset(.46 * s, -.44)
        : Offset(-.1 * s, .72)
    ..rimAt = up
    ..approach =
        (float
            ? -12
            : back
            ? -80
            : -38) *
        s
    ..track('face', [
      (0, 0),
      (b, 0),
      (up, face),
      (land + .3, face * .8),
      (end, 0),
    ])
    ..track('crouch', [
      (0, .1),
      (a, .13),
      (b + .05, .18),
      (off, 0),
      (land, .05),
      (land + .14, .19),
      (land + .6, .07),
      (end, .03),
    ])
    ..track('lean', [
      (0, .04),
      (b, .03),
      (off, -.04),
      (up, back ? -.12 : -.02),
      (land, 0),
      (end, 0),
    ])
    ..track('twist', [
      (0, 4),
      (b, 10 * s),
      (up, (back ? 16 : -14) * s),
      (land, 0),
      (end, 0),
    ])
    ..track('side', [
      (0, 0),
      (off, 0),
      (up, (back ? .06 : -.1) * s),
      (land, 0),
      (end, 0),
    ])
    ..track('head', [
      (0, 0),
      (b, 0),
      (up, (back ? 50 : 0) * s),
      (land + .5, (back ? 60 : 0) * s),
      (end, 0),
    ])
    ..track('gaze', [
      (0, .1),
      (.35, .3),
      (up, .55),
      (land + .3, .45),
      (end, .15),
    ])
    ..track('follow', [
      (up - .01, 0),
      (up + .07, .85),
      (up + .22, .6),
      (land + .1, 0),
      (end, 0),
    ])
    ..track('wide', [(off, 0), (up, .2), (land, .45), (land + .5, 0), (end, 0)])
    ..track('calm', [(0, 0), (land + .3, 0), (land + .9, 1), (end, 1)]);
  if (euro) {
    k
      ..track('swayX', [
        (0, 0),
        (a + .04, .24 * s),
        (b + .06, -.24 * s),
        (off, -.2 * s),
        (land + .3, 0),
        (end, 0),
      ])
      ..tracks['side'] = [
        (0, 0),
        (a, .12 * s),
        (b, -.14 * s),
        (up, -.06 * s),
        (end, 0),
      ];
  }
  return k;
}

/// A jump shot, off the dribble or with the ball already in both hands.
Take _shot(Part p, Entry e) {
  final want = p.get('finish'), hand = want == 0 ? 1.0 : want * e.sign;
  final s = hand, same = hand > 0;
  final base = e.held ? 0.0 : .52, off = base + .42, air = .54;
  final up = off + air * .4, land = off + air;
  final range = p.get('range'), fly = .72 + range * .055;
  final end = up + fly + _after;
  final k = Take(
    end,
    distance: e.held ? 0 : .14 + .36 * e.speed.clamp(0, 3.2),
    enter: e.held ? 0 : e.speed.clamp(0, 3.2),
    leave: 0,
  )..shoots = true;
  if (!e.held) {
    k.shape = [(0, 0), (.2, 1), (base + .06, .12), (off, 0), (end, 0)];
    k
      ..step(1, .3, .2, .1, yaw: 6, ref: .52)
      ..step(0, base - .04, -.2, .04, yaw: 4, ref: .62)
      ..step(
        1,
        land + .01,
        .2,
        .02,
        yaw: 5,
        ref: land,
        swing: air,
        rise: .02,
        jump: true,
      )
      ..step(
        0,
        land,
        -.2,
        -.02,
        yaw: 0,
        ref: land,
        swing: air,
        rise: .02,
        jump: true,
      )
      ..hold(0, .34, .78, .3, palm: _top)
      ..hold(.09, .33, .68, .35, palm: _top, beat: 'Push down')
      ..bounce(.23, .24, .42);
    k.hold(base - .1, .12, .74, .36, palm: _r, other: _l, beat: 'Gather');
  } else {
    k
      ..step(
        1,
        land + .01,
        .22,
        .06,
        yaw: 5,
        ref: land,
        swing: air,
        rise: .02,
        jump: true,
      )
      ..step(
        0,
        land,
        -.22,
        .02,
        yaw: 0,
        ref: land,
        swing: air,
        rise: .02,
        jump: true,
      )
      ..hold(0, .04, 1.0, .33, palm: _r, other: _l)
      ..hold(.16, .08 * s, .86, .34, palm: _r, other: _l, beat: 'Dip');
  }
  final guide = _v(-1 * s, .0, .1), behind = _v(.1 * s, -.45, -.9);
  final under = _v(.05 * s, -.86, -.5);
  void set(double t, double x, double y, double z, Vector3 h, [String? beat]) =>
      k.hold(
        t,
        x * s,
        y,
        z,
        palm: same ? h : guide,
        other: same ? guide : h,
        beat: beat,
      );
  set(off - .06, .13, 1.42, .30, behind, 'Set');
  set(off + .1, .15, 1.72, .27, under);
  k.hold(
    up,
    .15 * s,
    1.97,
    .36,
    palm: same ? under : null,
    other: same ? null : under,
    beat: 'Release',
  );
  k.ball.add(Node(up + fly, 'rim', Vector3.zero(), [null, null]));
  k
    ..jumps.add((off, land))
    ..marks.add((land + .05, 'Landing'))
    ..rim = Offset(-.15 * s, range)
    ..rimAt = up
    ..approach = e.held ? 0 : -14 * s
    ..track('crouch', [
      (0, .1),
      (base + .12, .24),
      (off, 0),
      (land, .05),
      (land + .13, .16),
      (land + .5, .05),
      (end, .03),
    ])
    ..track('lean', [
      (0, .02),
      (base, .04),
      (off, -.09),
      (land, -.05),
      (end, 0),
    ])
    ..track('twist', [(0, 0), (off, -7 * s), (land, -7 * s), (end, 0)])
    ..track('gaze', [(0, .15), (base, .4), (up, .42), (end, .32)])
    ..track('follow', [
      (up - .01, 0),
      (up + .06, 1),
      // The hand stays up until the ball is there.
      (up + fly - .1, .85),
      (up + fly + .5, 0),
      (end, 0),
    ])
    ..track('calm', [(0, 0), (up + fly, 0), (up + fly + .7, 1), (end, 1)]);
  return k;
}

Take _pass(Part p, Entry e) {
  final low = p.get('height') < 0;
  const out = .46;
  final k = Take(1.5, turn: p.get('turn'), turnFrom: 0, turnTo: .24)
    ..shoots = true;
  k
    ..step(0, .44, -.13, .42, yaw: 0, ref: .4)
    ..hold(0, .03, 1.0, .33, palm: _r, other: _l)
    ..hold(
      .2,
      .02,
      1.06,
      .27,
      palm: _v(1, .1, -.6),
      other: _v(-1, .1, -.6),
      beat: 'Load',
    )
    ..hold(
      out,
      0,
      low ? .94 : 1.2,
      .66,
      palm: _v(.8, 0, -.8),
      other: _v(-.8, 0, -.8),
      beat: 'Release',
    );
  if (low) {
    k.ball.add(Node(out + .34, 'bounce', _v(0, ballSize, 3.6), [null, null]));
    k.ball.add(Node(out + .62, 'air', _v(0, 1.0, 5.6), [null, null]));
  } else {
    k.ball.add(Node(out + .55, 'air', _v(0, 1.2, 5.8), [null, null]));
  }
  k
    ..track('crouch', [(0, .14), (.24, .17), (.5, .13), (1.5, .05)])
    ..track('swayZ', [(0, 0), (.2, -.03), (.5, .17), (1.1, .14), (1.5, .14)])
    ..track('lean', [(0, .03), (.5, .08), (1.5, 0)])
    ..track('reach', [
      (out - .01, 0),
      (out + .05, 1),
      (out + .3, .9),
      (1.2, 0),
      (1.5, 0),
    ])
    ..track('calm', [(0, 0), (.85, 0), (1.4, 1), (1.5, 1)]);
  return k;
}

/// Turns on one foot with the ball in both hands.
Take _pivot(Part p, Entry e) {
  final forward = p.get('way') >= 0, angle = p.get('angle');
  // Forward, the free side comes around in front. In reverse it opens.
  final spin = forward ? -angle : angle;
  final two = angle > 80, d = .5 + angle / 260;
  final k = Take(d, turn: spin, turnFrom: .06, turnTo: .92)
    ..holds = true
    ..orbit = const Offset(-.22, 0);
  k.step(0, d * .93, -.22, 0, yaw: -4, swing: d * .84, pivot: true);
  if (two) {
    k
      ..step(1, d * .52, .24, .02, yaw: 8, ref: d * .56, swing: d * .4)
      ..step(1, d * .97, .24, .02, yaw: 8, ref: d, swing: d * .38);
  } else {
    k.step(1, d * .92, .24, .02, yaw: 8, ref: d, swing: d * .7);
  }
  k
    ..hold(0, .04, 1.0, .33, palm: _r, other: _l)
    ..hold(d * .45, .12, .92, .32, palm: _r, other: _l, beat: 'Turn')
    ..hold(d, .04, 1.0, .33, palm: _r, other: _l)
    ..marks.add((d * .96, 'Plant'))
    ..track('crouch', [(0, .15), (d * .5, .2), (d, .15)])
    ..track('twist', [(0, 0), (d * .4, spin.sign * 12), (d, 0)])
    ..track('head', [(0, 0), (d * .35, spin.sign * 26), (d, 0)]);
  return k;
}

Take _inOut(Part p, Entry e) {
  final k = Take(
    .74,
    distance: _far(p, e, .74, 3, share: .86),
    across: e.moving ? .22 : 0,
    turn: p.set['turn'] ?? (e.moving ? 8 : 0),
    turnFrom: .45,
  );
  k
    ..step(0, 0, -.32, .26, yaw: -20, ref: .2)
    ..step(1, .4, .24, .12, yaw: 14, ref: .48)
    ..step(0, .74, -.08, .1, yaw: 4, ref: .86)
    ..hold(0, .30, .74, .32, palm: _top)
    // The hand rolls over the ball and shows it to the other side.
    ..hold(.14, .05, .68, .45, palm: _v(-.1, 1, -.1), beat: 'Show')
    ..hold(.27, .22, .52, .42, palm: _v(-.55, .85, 0), beat: 'Push down')
    ..bounce(.37, .43, .45)
    ..hold(.56, .42, .58, .32, palm: _v(.3, 1, -.05), beat: 'Catch')
    ..hold(.74, .34, .76, .3, palm: _top)
    ..track('crouch', [(0, .15), (.15, .22), (.4, .2), (.74, .11)])
    ..track('swayX', [(0, 0), (.13, -.12), (.42, .06), (.74, 0)])
    ..track('side', [(0, 0), (.13, -.12), (.42, .08), (.74, 0)])
    ..track('twist', [(0, 0), (.13, -16), (.4, 12), (.74, 0)])
    ..track('head', [(0, 0), (.12, -16), (.36, 6), (.74, 0)])
    ..track('gaze', [(0, .12), (.74, .1)])
    ..track('bar', [(0, .2), (.74, .2)]);
  return _carry(k, e, 3);
}

Take _hesitate(Part p, Entry e) {
  final k = Take(
    1.06,
    distance: _far(p, e, 1.06, 2.8, share: .64, still: .25),
    turn: p.get('turn'),
    turnFrom: .55,
  )..shape = [(0, 0), (.25, .5), (.5, .7), (.75, .6), (1.06, 0)];
  k
    ..step(1, .22, .2, .08, yaw: 8, ref: .36)
    ..step(0, .42, -.21, .12, yaw: -6, ref: .54, swing: .16)
    ..step(1, .78, .1, .1, ref: .88)
    ..step(0, 1.06, -.09, .1, ref: 1.16)
    // The ball floats up in the hand while the body rises.
    ..hold(0, .34, .8, .28, palm: _top)
    ..hold(.3, .37, .96, .26, palm: _v(.4, 1, -.1), beat: 'Freeze')
    ..hold(.56, .34, .66, .34, palm: _top, beat: 'Push down')
    ..bounce(.69, .36, .52)
    ..hold(.92, .33, .66, .36, palm: _top, beat: 'Catch')
    ..hold(1.06, .33, .78, .32, palm: _top)
    ..track('crouch', [(0, .1), (.3, -.01), (.6, .19), (1.06, .06)])
    ..track('lean', [(0, .03), (.3, -.05), (.62, .16), (1.06, .04)])
    ..track('gaze', [(0, .1), (.3, .34), (.62, .1), (1.06, .05)])
    ..track('bar', [(0, .25), (.3, .1), (.65, .35), (1.06, .15)]);
  return _carry(k, e, 2.8);
}

Take _spin(Part p, Entry e) {
  final k = Take(
    1.14,
    distance: _far(p, e, 1.14, 2.2, share: .72, still: .7),
    across: -.42,
    turn: p.get('turn'),
    turnFrom: .7,
  )..switches = true;
  k
    ..step(0, 0, .0, .34, yaw: -4, ref: .26)
    ..step(0, .47, 0, 0, yaw: 150, swing: .4, pivot: true)
    ..step(1, .52, -.1, .30, yaw: 214, ref: .66, swing: .38, rise: .1)
    ..step(0, .82, -.2, .16, yaw: 352, ref: .92, swing: .27, rise: .08)
    ..step(1, .84, 0, 0, yaw: 318, swing: .27, pivot: true)
    ..step(1, 1.14, .1, .1, yaw: 360, ref: 1.24)
    // The arm pulls the ball around with the hip.
    ..hold(0, .34, .76, .26, palm: _top)
    ..hold(.16, .37, .74, .17, palm: _v(.35, .75, .55))
    ..hold(.34, .36, .72, .13, palm: _v(.3, .45, .85), beat: 'Pull')
    ..hold(.56, .33, .62, .20, palm: _v(.2, .95, .3), beat: 'Push down')
    ..bounce(.68, .14, .42)
    ..hold(.88, -.32, .62, .32, other: _v(-.2, 1, -.1), beat: 'Catch')
    ..hold(1.14, -.35, .76, .28, other: _v(-.12, 1, -.12))
    ..track('face', [
      (0, 0),
      (.08, 8),
      (.34, 128),
      (.56, 236),
      (.86, 350),
      (1.0, 360),
      (1.14, 360),
    ])
    ..track('crouch', [(0, .13), (.2, .22), (.6, .21), (1.14, .11)])
    ..track('twist', [(0, 0), (.18, -10), (.5, 12), (.85, 6), (1.14, 0)])
    ..track('side', [(0, 0), (.3, -.07), (.7, -.05), (1.14, 0)])
    ..track('bar', [(0, .4), (.3, .5), (.6, .2), (1.14, .2)])
    ..track('gaze', [(0, .1), (1.14, .1)]);
  return _carry(k, e, 2.2);
}

Take _stepBack(Part p, Entry e) {
  final far = p.get('distance');
  final k =
      Take(
          1.0,
          distance: -far + .24 * max(0, e.speed),
          enter: max(0, e.speed),
          leave: 0,
          turn: p.get('turn'),
          turnFrom: .3,
        )
        ..shape = [
          (0, 0),
          (.16, 0),
          (.32, .45),
          (.5, 1),
          (.68, .35),
          (.82, 0),
          (1, 0),
        ];
  k
    ..step(1, .22, .15, .36, yaw: 6, ref: .24)
    ..step(
      1,
      .62,
      .24,
      .02,
      yaw: 10,
      ref: .82,
      swing: .25,
      rise: .05,
      jump: true,
    )
    ..step(
      0,
      .7,
      -.24,
      .06,
      yaw: -8,
      ref: .82,
      swing: .36,
      rise: .06,
      jump: true,
    )
    ..hold(0, .34, .74, .3, palm: _top)
    ..hold(.18, .36, .60, .36, palm: _v(.2, .9, .35), beat: 'Push down')
    ..bounce(.33, .34, .26)
    ..hold(.56, .36, .66, .2, palm: _v(.3, .9, .3), beat: 'Catch')
    ..hold(1, .34, .8, .28, palm: _top)
    ..jumps.add((.42, .62))
    ..marks.add((.72, 'Land'))
    ..track('crouch', [
      (0, .12),
      (.24, .24),
      (.42, .08),
      (.62, .1),
      (.78, .23),
      (1, .14),
    ])
    ..track('lean', [(0, .06), (.22, .16), (.5, -.06), (.8, .06), (1, .02)])
    ..track('bar', [(0, .3), (.22, .6), (.6, .3), (1, .3)])
    ..track('gaze', [(0, .08), (.6, .2), (1, .15)]);
  return k;
}

Take _halt(Part p, Entry e) {
  final k = Take(
    .86,
    distance: .1 + .3 * max(0, e.speed),
    enter: e.speed,
    leave: 0,
  )..shape = [(0, 0), (.2, 1), (.5, .25), (.66, 0), (.86, 0)];
  k
    ..step(1, .27, .25, .24, yaw: 14, ref: .42)
    ..step(0, .43, -.25, .16, yaw: -12, ref: .66)
    ..track('crouch', [(0, .1), (.4, .25), (.86, .16)])
    ..track('lean', [(0, .02), (.35, -.02), (.86, .02)])
    ..track('bar', [(0, .2), (.45, .5), (.86, .4)])
    ..track('gaze', [(0, .1), (.86, .12)]);
  _dribble(k, 0, .86, .37, .7, .24);
  return k;
}

Take _pace(Part p, Entry e) {
  final far = p.get('distance');
  final k = Take(
    1.5,
    distance: far,
    enter: 2.0,
    leave: 4.2,
    turn: p.get('turn'),
    turnFrom: .55,
  )..shape = [(0, 0), (.4, .75), (.85, .8), (1.15, 1), (1.5, 0)];
  k
    ..step(1, .42, .13, .1, ref: .56)
    ..step(0, .84, -.13, .1, ref: .94)
    ..step(1, 1.2, .1, .08, ref: 1.28)
    ..step(0, 1.5, -.09, .06, ref: 1.58);
  _dribble(k, 0, .84, .35, .9, .27);
  _dribble(k, .84, 1.5, .34, .74, .4, push: .2, open: false);
  k
    ..marks.add((.9, 'Explode'))
    ..track('crouch', [(0, .07), (.45, .0), (.95, .17), (1.5, .04)])
    ..track('lean', [(0, .02), (.5, -.04), (.98, .2), (1.5, .06)])
    ..track('gaze', [(0, .1), (.45, .26), (1.0, .06), (1.5, .05)])
    ..track('bar', [(0, .1), (.95, .4), (1.5, .1)]);
  return k;
}

const _range = 'Distance to the basket';

/// Every move, in the order of the library.
final List<Skill> catalogue = [
  Skill(
    'dribble',
    'Dribble on the spot',
    'Dribbles',
    'Knees bent, eyes up, fingertips on the ball.',
    [_hand, _count(3), _height, _tempo],
    _spot,
  ),
  Skill(
    'shield',
    'Protected dribble',
    'Dribbles',
    'Side on to the defender. Low ball at the back hip, arm up.',
    [_hand, _count(3), _go(0, 6, 0), _turn],
    (p, e) => _spot(p, e, shield: true),
  ),
  Skill(
    'walk',
    'Walking dribble',
    'Dribbles',
    'An easy walk with the ball at the waist.',
    [_hand, _count(4), _go(.5, 12, 2.7), _turn, _height],
    (p, e) => _move(p, e, pace: 1.35),
    travels: (_) => true,
    pace: 1.35,
    follows: true,
  ),
  Skill(
    'jog',
    'Jogging dribble',
    'Dribbles',
    'A steady run with the ball ahead and outside the foot.',
    [_hand, _count(2), _go(.5, 14, 3.8), _turn, _height],
    (p, e) => _move(p, e, pace: 2.8),
    travels: (_) => true,
    pace: 2.8,
    follows: true,
  ),
  Skill(
    'sprint',
    'Speed dribble',
    'Dribbles',
    'Full speed. Push the ball far out in front.',
    [_hand, _count(2), _go(1, 16, 7.5), _turn],
    (p, e) => _move(p, e, pace: 4.8),
    travels: (_) => true,
    pace: 4.8,
    follows: true,
  ),
  Skill(
    'retreat',
    'Backwards dribble',
    'Dribbles',
    'Back away side on, eyes on the defender.',
    [_hand, _count(3), _go(.5, 8, 2.1), _turn],
    (p, e) => _move(p, e, pace: 1.3, back: true),
    travels: (_) => true,
    pace: -1.3,
    follows: true,
  ),
  Skill(
    'cross',
    'Crossover',
    'Moves',
    'Plant the outside foot and snap the ball low across.',
    [_hand, _go(0, 2.5, .95), _turn, _tempo],
    _cross,
    pace: 2.7,
    carries: true,
  ),
  Skill(
    'between',
    'Between the legs',
    'Moves',
    'Opposite foot forward. The ball bounces under the hips.',
    [_hand, _go(0, 2.2, .75), _turn, _tempo],
    _between,
    pace: 2.2,
    carries: true,
  ),
  Skill(
    'behind',
    'Behind the back',
    'Moves',
    'Pull the ball around the hip into the other hand.',
    [_hand, _go(0, 2.8, 1.3), _turn, _tempo],
    _behind,
    pace: 2.7,
    carries: true,
  ),
  Skill(
    'inout',
    'In and out',
    'Moves',
    'Show the ball to one side, then keep it in the same hand.',
    [_hand, _go(0, 2.5, 1.15), _turn, _tempo],
    _inOut,
    pace: 3,
    carries: true,
  ),
  Skill(
    'hesitation',
    'Hesitation',
    'Moves',
    'Rise as if to stop or shoot, then drop and go.',
    [_hand, _go(0, 3, 1.5), _turn, _tempo],
    _hesitate,
    pace: 2.6,
    carries: true,
  ),
  Skill(
    'pace',
    'Change of pace',
    'Moves',
    'Slow the defender down, then burst past.',
    [_hand, _go(1.5, 5, 3.1), _turn],
    _pace,
    travels: (_) => true,
    pace: 2.4,
  ),
  Skill(
    'spin',
    'Spin move',
    'Moves',
    'Plant, turn the back to the defender and pull the ball along.',
    [_hand, _go(.3, 2.4, 1.25), _turn, _tempo],
    _spin,
    pace: 2.3,
    carries: true,
  ),
  Skill(
    'stepback',
    'Step back',
    'Moves',
    'Push off the front foot and land balanced, away from the defender.',
    [_hand, _go(.4, 1.6, 1), _turn, _tempo],
    _stepBack,
    pace: 1.9,
    brakes: true,
  ),
  Skill(
    'stop',
    'Hard stop',
    'Moves',
    'Stop low in two steps and keep the dribble alive.',
    [_hand, _tempo],
    _halt,
    pace: 2.4,
    brakes: true,
  ),
  Skill(
    'pickup',
    'Pick up the ball',
    'With both hands',
    'End the dribble on two feet with the ball at the chest.',
    [_tempo],
    (p, e) => pickUp(e),
    finishes: false,
    pace: 1.8,
    brakes: true,
  ),
  Skill(
    'pivot',
    'Pivot',
    'With both hands',
    'Turn on one foot. The other foot is free to step.',
    [
      Option('way', 'Turn', -1, 1, 1, names: ['Backwards', 'Forwards']),
      Option('angle', 'How far', 30, 180, 90, unit: '°'),
      _tempo,
    ],
    _pivot,
    needsHold: true,
    pace: 1.8,
    brakes: true,
  ),
  Skill(
    'layup',
    'Layup',
    'Finishes',
    'Two steps, up off one foot, high off the board.',
    [_finish, _tempo],
    (p, e) => _run(p, e, 'layup'),
    finishes: true,
    pace: 3.2,
  ),
  Skill(
    'reverse',
    'Reverse layup',
    'Finishes',
    'Go under the basket and finish on the other side.',
    [_finish, _tempo],
    (p, e) => _run(p, e, 'reverse'),
    finishes: true,
    pace: 3.2,
  ),
  Skill(
    'euro',
    'Euro step',
    'Finishes',
    'Wide to one side, then wide to the other.',
    [_finish, _tempo],
    (p, e) => _run(p, e, 'euro'),
    finishes: true,
    pace: 2.9,
  ),
  Skill(
    'floater',
    'Floater',
    'Finishes',
    'A soft high shot off one foot, before the big defender.',
    [_finish, const Option('range', _range, 1.8, 4.5, 2.8, unit: 'm'), _tempo],
    (p, e) => _run(p, e, 'floater'),
    finishes: true,
    pace: 2.7,
  ),
  Skill(
    'pullup',
    'Jump shot',
    'Finishes',
    'Stop on balance, rise straight up and hold the follow-through.',
    [_finish, const Option('range', _range, 2.5, 7.5, 4.6, unit: 'm'), _tempo],
    _shot,
    finishes: true,
    fromHold: true,
    pace: 2.4,
  ),
  Skill(
    'pass',
    'Pass',
    'Finishes',
    'Pick up the ball, step and pass from the chest.',
    [
      Option('height', 'Pass', -1, 1, 1, names: ['Bounce', 'Chest']),
      _turn,
      _tempo,
    ],
    _pass,
    needsHold: true,
    pace: 1.8,
    brakes: true,
  ),
];
final skills = {for (final s in catalogue) s.id: s};

/// Movements to open, watch and change.
List<Routine> starters() {
  Part p(String id, [Map<String, double>? set]) {
    final part = Part(id);
    set?.forEach((k, v) => Routine.tune(part, k, v));
    return part;
  }

  final all = [
    Routine('Between, behind and finish', [
      p('jog'),
      p('between'),
      p('behind'),
      p('jog'),
      p('layup'),
    ], note: 'Two changes of hand on the way to a layup.'),
    Routine('Crossover to a jump shot', [
      p('jog'),
      p('cross'),
      p('jog', {'count': 1}),
      p('pullup'),
    ], note: 'Beat the first defender, stop on balance and shoot.'),
    Routine('Hesitate, spin and score', [
      p('walk', {'count': 2}),
      p('hesitation'),
      p('jog', {'count': 1}),
      p('spin'),
      p('layup'),
    ], note: 'Slow the defender down, then turn away from the help.'),
    Routine('Ball control on the spot', [
      p('dribble', {'count': 2, 'height': -1}),
      p('cross'),
      p('between'),
      p('behind'),
      p('cross'),
      p('dribble', {'count': 2}),
    ], note: 'Every change of hand without leaving the spot.'),
    Routine('Change of pace to a floater', [
      p('jog', {'count': 1}),
      p('pace'),
      p('floater'),
    ], note: 'Attack the space in front of the big defender.'),
    Routine('In and out, euro step', [
      p('jog'),
      p('inout'),
      p('jog', {'count': 1}),
      p('euro'),
    ], note: 'Freeze the first defender and step around the second.'),
    Routine('Step back shot', [
      p('jog'),
      p('stop'),
      p('between'),
      p('stepback'),
      p('pullup', {'range': 6.2}),
    ], note: 'Drive, stop hard and create space.'),
    Routine('Baseline reverse', [
      p('sprint', {'count': 1}),
      p('cross'),
      p('jog', {'count': 1}),
      p('reverse'),
    ], note: 'Use the rim to protect the ball from the shot blocker.'),
    Routine('Pick up, pivot and pass', [
      p('shield', {'count': 2}),
      p('retreat', {'count': 2}),
      p('pickup'),
      p('pivot', {'way': -1, 'angle': 90}),
      p('pass'),
    ], note: 'Stay calm under pressure and find the open player.'),
    Routine(
      'Read the defender',
      [
        p('jog'),
        p('cross')..read = Read(Cue.right),
        p('jog', {'count': 1}),
        p('stop'),
        p('between'),
        p('pullup')..read = Read(Cue.back),
      ],
      note:
          'Watch what the defender does and choose the answer: go past, or stop and shoot.',
    )..view.defender = true,
  ];
  for (final (i, r) in all.indexed) {
    r.example = i;
  }
  return all;
}
