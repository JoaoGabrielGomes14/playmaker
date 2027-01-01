import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Offset;
import 'package:vector_math/vector_math.dart' show Matrix3, Quaternion, Vector3;
import 'model.dart';

part 'performer.dart';

// Metres, with y up. The court's x and y become x and z.
const ballSize = .12, rimHeight = 3.05;
const _upperArm = .3, _foreArm = .31, _thigh = .45, _shin = .45;
// Where a ball rests in the hands, and where it leaves them.
const _held = 1.08, _chest = 1.3, _low = 1.1, _above = 2.27;

/// Where a rebound is taken out of the air.
const _grab = 2.45;

double smooth(double x) {
  final t = x.clamp(0, 1).toDouble();
  return t * t * (3 - 2 * t);
}

double _mix(double a, double b, double t) => a + (b - a) * t;
Vector3 _blend(Vector3 a, Vector3 b, double t) => a + (b - a) * t;

/// The hoops of the shown court, seen from above.
List<Offset> hoops(bool full) => [
  const Offset(7.5, 1.575),
  if (full) const Offset(7.5, 26.425),
];

/// A stretch of time in which the ball is held, in the air or lying loose.
class _Spell {
  final double start, end;
  final String? from, to;
  final String kind;
  final Offset? spot;
  double low = ballSize, high = ballSize, arc = 0;
  double spun = 0, descent = 0;
  int? finishHand;
  bool shooting = false, bounce = false;

  _Spell(this.kind, this.start, this.end, {this.from, this.to, this.spot});
  bool get held => kind == 'Hold';
  bool get loose => kind == 'Loose';
  bool get flies => !held && !loose;
  double get length => end - start;
}

/// The whole play acted out: where every joint and the ball are at any moment.
/// Positions on the court come from the same [Movie] as the 2D animation.
class Acting {
  final Play play;
  final Movie movie;
  final actors = <Actor>[];
  final _spells = <_Spell>[];
  double _tail = 0, _land = 0;

  /// How high the ball leaves a jump shot and a layup, and how long everyone
  /// has to come to rest at the end. A style may ask for its own.
  final double above, finish, settle;
  Acting(this.play, {this.above = _above, this.finish = 2.39, this.settle = 0})
    : movie = Movie(play) {
    _follow();
    // Let the last shot drop through the net.
    if (_spells.length > 1 && _spells.last.loose && _spells.last.length == 0)
      _spells.removeLast();
    if (_spells.lastOrNull case final last? when last.kind == 'Shot')
      _tail = 1.1;
    if (_tail > 0) {
      final last = _spells.last;
      _spells.add(
        _Spell(
            'Loose',
            last.end,
            last.end + _tail,
            spot: movie.plans.last.ball(1),
          )
          ..low = last.high
          ..descent = _entry(last),
      );
    }
    final seen = <String>{};
    for (final s in play.slides) {
      for (final p in s.items) {
        if (seen.add(p.id)) actors.add(Actor._(this, p));
      }
    }
  }

  /// Seconds at normal speed.
  double get total => movie.total / 1000 + max(max(_tail, _land), settle);
  double startOf(int i) => i == 0 ? 0 : movie.ends[i - 1] / 1000;
  double endOf(int i) => movie.ends[i] / 1000;

  void _follow() {
    var spin = 0.0;
    void add(_Spell s) {
      final last = _spells.lastOrNull;
      // Holding on through several slides is one long spell.
      if (last != null &&
          (s.held && last.held && s.to == last.to ||
              s.loose &&
                  last.loose &&
                  (s.spot! - last.spot!).distance < .00001)) {
        _spells.removeLast();
        s = _Spell(s.kind, last.start, s.end, to: s.to, spot: s.spot);
      }
      _spells.add(s);
    }

    for (final (i, plan) in movie.plans.indexed) {
      final a = startOf(i), d = endOf(i) - a;
      if (d <= 0) continue;
      var from = 0.0, holder = plan.initial;
      void rest(double until) {
        final spot = plan.ball(from + (until - from) / 2);
        if (spot == null) return;
        add(
          _Spell(
            holder == null ? 'Loose' : 'Hold',
            a + from * d,
            a + until * d,
            to: holder,
            spot: spot,
          ),
        );
      }

      for (final f in plan.transfers) {
        rest(f.start);
        _spells.add(
          _Spell(
              f.kind,
              a + f.start * d,
              a + f.end * d,
              from: f.from,
              to: f.to,
              spot: f.path.samples.last,
            )
            ..bounce = f.bounce
            ..finishHand = f.finishHand,
        );
        from = f.end;
        holder = f.to;
      }
      rest(1);
    }
    // Whoever catches a rebound at the very end comes down with it.
    if (_spells.length > 1 &&
        _spells.last.held &&
        _spells[_spells.length - 2].kind == 'Rebound' &&
        _spells.last.length < .7) {
      final last = _spells.removeLast();
      _land = .7 - last.length;
      _spells.add(
        _Spell(
          'Hold',
          last.start,
          last.start + .7,
          to: last.to,
          spot: last.spot,
        ),
      );
    }
    // Give each spell its heights, so one always starts where another ended.
    for (final (i, s) in _spells.indexed) {
      final before = i == 0 ? null : _spells[i - 1];
      s.low = before?.high ?? (s.loose ? ballSize : _held);
      s.spun = spin;
      if (s.held) {
        final next = i + 1 < _spells.length ? _spells[i + 1] : null;
        s.shooting = next?.kind == "Shot";
        final wanted = switch (next?.kind) {
          'Shot' => next?.finishHand == null ? above : finish,
          'Handoff' => _low,
          'Pass' => next!.bounce ? 1.09 : _chest,
          _ => _held,
        };
        // A quick touch pass leaves no time to raise the ball.
        s.high = s.shooting || i == 0 && s.length == 0
            ? wanted
            : _mix(s.low, wanted, min(1, s.length / .35));
      } else if (s.loose) {
        s.descent = before?.kind == "Shot" ? _entry(before!) : 0;
        s.high = _fall(s.low, s.length, s.descent);
      } else {
        final distance = _run(s);
        if (s.to != null) {
          s.high = s.bounce
              ? 1.04
              : s.kind == 'Handoff'
              ? _low
              : _chest;
        } else if (s.kind == 'Shot' && hoop(s.spot!)) {
          // Off the top of the rim, or through it.
          final off =
              i + 1 < _spells.length && _spells[i + 1].kind == 'Rebound';
          s.high = off ? rimHeight + ballSize + .02 : rimHeight;
        }
        if (s.kind == 'Rebound' && s.to != null) s.high = _grab;
        s.arc = switch (s.kind) {
          'Shot' => s.finishHand != null ? .35 : .7 + distance * .13,
          'Handoff' => 0,
          // Nothing but its weight, once it has left the rim.
          'Rebound' => min(1.3, 9.81 * s.length * s.length / 8),
          _ => s.low < .3 && s.high < .3 ? 0 : min(1, .1 + distance * .05),
        };
        spin += s.length;
      }
    }
  }

  // Use actual flight endpoints. A shot drawn wide of the rim is not a make.
  late final makes = [
    for (final s in _spells)
      if (s.kind == 'Shot' && s.to == null)
        for (final h in hoops(play.full))
          if ((s.spot! - h).distance <= .105)
            (
              time: s.end,
              rim: h,
              direction: (h - place(max(s.start, s.end - .065))).direction,
            ),
  ];

  bool hoop(Offset p) => hoops(play.full).any((h) => (h - p).distance < .8);
  double _run(_Spell s) => (place(s.end) - place(s.start)).distance;
  Offset place(double t) => floorBall(t) ?? Offset.zero;

  static double _entry(_Spell s) =>
      min(9, max(0, (4 * s.arc + s.low - s.high) / max(.4, s.length)));
  static double _fall(double from, double t, double speed) {
    const g = 9.81;
    final drop =
        (sqrt(max(0, speed * speed + 2 * g * (from - ballSize))) - speed) / g;
    if (t < drop) return from - speed * t - g * t * t / 2;
    var left = t - drop, v = (speed + g * drop) * .68;
    while (v > .5) {
      final airborne = 2 * v / g;
      if (left < airborne) return ballSize + v * left - g * left * left / 2;
      left -= airborne;
      v *= .68;
    }
    return ballSize;
  }

  int _spell(double t) {
    int lo = 0, hi = _spells.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (t < _spells[mid].end) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo;
  }

  /// Where the 2D animation has the ball.
  Offset? floorBall(double t) {
    final (i, u) = movie.sample(t * 1000);
    return movie.plans[i].ball(u);
  }

  Vector3? ball(double t) {
    final p = floorBall(t);
    if (p == null || _spells.isEmpty) return null;
    final s = _spells[_spell(t)];
    double y;
    if (s.held) {
      y = _held;
      final (i, u) = movie.sample(t * 1000);
      final plan = movie.plans[i], beat = plan.dribble(u);
      if (beat != null) {
        final f = (u - beat.start) / (beat.end - beat.start);
        final x = (2 * f - 1).abs();
        final peak = f < .5
            ? beat.initialPeak
            : beat.last
            ? _held
            : beat.peak;
        y = ballSize + (peak - ballSize) * x * (2 - x);
      }
      final half = s.length / 2;
      final short = s.low > 2.3 && s.length < .5 || s.shooting && s.length < .5;
      if (short && s.length > 0) {
        // A quick catch goes straight into the shot pocket without a
        // second dip to waist height.
        y = _mix(s.low, s.high, smooth((t - s.start) / s.length));
      } else if (half > 0) {
        final settle = min(.22, half),
            raise = min(s.shooting ? .49 : .35, s.length - settle);
        y = _mix(s.low, y, smooth((t - s.start) / settle));
        y = _mix(y, s.high, smooth((t - s.end + raise) / raise));
      } else {
        y = s.high;
      }
    } else if (s.loose) {
      y = _fall(s.low, max(0, t - s.start), s.descent);
    } else {
      final u = s.length == 0
          ? 1.0
          : ((t - s.start) / s.length).clamp(0, 1).toDouble();
      if (s.bounce) {
        // Two concave-down arcs meet at the radius, with an instantaneous
        // change of vertical velocity at contact.
        final down = u < bouncePoint;
        final v = down
            ? u / bouncePoint
            : (u - bouncePoint) / (1 - bouncePoint);
        final part = s.length * (down ? bouncePoint : 1 - bouncePoint);
        final arc = s.kind == 'Rebound'
            ? 9.81 * part * part / 8
            : down
            ? .17
            : .12;
        y =
            (down ? _mix(s.low, ballSize, v) : _mix(ballSize, s.high, v)) +
            4 * arc * v * (1 - v);
      } else {
        y = _mix(s.low, s.high, u) + 4 * u * (1 - u) * s.arc;
      }
    }
    return Vector3(p.dx, y, p.dy);
  }

  /// How far the ball has turned, in radians. It only spins in the air.
  double spin(double t) {
    if (_spells.isEmpty) return 0;
    final s = _spells[_spell(t)];
    return 9 * (s.spun + (s.flies ? (t - s.start).clamp(0, s.length) : 0));
  }
}

/// One foot on the ground, from when it lands to when it lifts.
class _Print {
  /// Around the other leg on the way to the next one, once it is known.
  Offset? bow;
  final double on, x, z, yaw;
  double off = double.infinity;
  final bool running;
  _Print(this.on, this.x, this.z, this.yaw, [this.running = false]);
}

class Foot {
  /// The middle of the sole, its heading, and how far the heel is raised.
  final Vector3 sole;
  final double yaw, pitch;
  final bool planted;
  Foot(this.sole, this.yaw, this.pitch, this.planted);
  Vector3 get ankle {
    // Turn about the ball of the foot.
    const back = .20, up = .09;
    final c = cos(pitch), s = sin(pitch);
    final z = back * c - up * s - .15, y = up * c + back * s;
    return sole + Vector3(-sin(yaw) * z, y, cos(yaw) * z);
  }
}

/// Everything needed to draw someone at one moment.
class Pose {
  late double yaw, chestYaw, lean, headYaw, gaze;
  late Vector3 hips, neck;
  late Vector3 spine;
  final hip = <Vector3>[], knee = <Vector3>[], foot = <Foot>[];
  final fingers = <Vector3>[], palm = <Vector3>[];
  final shoulder = <Vector3>[], elbow = <Vector3>[], hand = <Vector3>[];
}

Vector3 _right(double yaw) => Vector3(cos(yaw), 0, sin(yaw));
Vector3 _front(double yaw) => Vector3(sin(yaw), 0, -cos(yaw));

/// How far a step has to bow out in its middle to pass the standing leg.
/// [gaps] is where the foot would be beside it, over the time of the step,
/// and [out] is its own side for when it would step right on it.
Offset bowOut(List<(double, Offset)> gaps, Offset out) {
  const room = .16;
  if (gaps.length < 3) return Offset.zero;
  var k = 0;
  for (int i = 1; i < gaps.length; i++) {
    if (gaps[i].$2.distance < gaps[k].$2.distance) k = i;
  }
  final (u, gap) = gaps[k];
  if (gap.distance >= room) return Offset.zero;
  final way = gaps[min(k + 1, gaps.length - 1)].$2 - gaps[max(k - 1, 0)].$2;
  if (way.distance < 1e-4) return Offset.zero;
  var across = Offset(-way.dy, way.dx) / way.distance;
  double side(Offset v) => v.dx * across.dx + v.dy * across.dy;
  final off = side(gap);
  if ((off.abs() > .02 ? off : side(out)) < 0) across = -across;
  final push = (room - off.abs()) / pow(sin(pi * u), 1.5);
  return across * min(push, .25);
}

/// Knees that would touch give way to their own sides. Each turns about the
/// line from hip to ankle, so that no bone changes its length.
List<Vector3> kneesApart(
  List<Vector3> hip,
  List<Vector3> knee,
  List<Vector3> ankle,
  Vector3 across,
) {
  const room = .155;
  var now = knee;
  for (int k = 0; k < 8; k++) {
    final gap = now[1] - now[0], short = room - gap.length;
    if (short <= .001) break;
    final way = (gap + across * .06)..normalize();
    now = [
      for (int s = 0; s < 2; s++)
        () {
          final line = (ankle[s] - hip[s])..normalize();
          final foot = hip[s] + line * (now[s] - hip[s]).dot(line);
          final arm = now[s] - foot, long = arm.length;
          if (long < .03) return now[s];
          var to = arm + way * ((s == 0 ? -.6 : .6) * short);
          to -= line * to.dot(line);
          return to.length < .01 ? now[s] : foot + to * (long / to.length);
        }(),
    ];
  }
  return now;
}

/// Swings [pole] out until neither the elbow nor the forearm is in the trunk,
/// which stands on [hips] along [spine]. [side] is -1 for the left arm.
Vector3 elbowOut(
  Vector3 hips,
  Vector3 spine,
  Vector3 across,
  Vector3 shoulder,
  Vector3 hand,
  Vector3 pole,
  double side, {
  double upper = .30,
  double fore = .31,
}) {
  final line = hand - shoulder;
  if (line.length < 1e-6) return pole;
  line.normalize();
  final out = across * side;
  var way = pole - line * pole.dot(line);
  if (way.length < 1e-6) return pole;
  way.normalize();
  for (int k = 0; k < 24; k++) {
    final elbow = bendJoint(shoulder, hand, upper, fore, way);
    final push = Vector3.zero();
    for (final u in const [0.0, .3, .6]) {
      final d = elbow + (hand - elbow) * u - hips;
      final h = d.dot(spine);
      if (h < -.05 || h > .56) continue;
      final o = d - spine * h, x = o.dot(across);
      final z = sqrt(max(0, o.length2 - x * x));
      const wide = .185, deep = .135;
      final short = 1 - sqrt(x * x / (wide * wide) + z * z / (deep * deep));
      if (short <= 0) continue;
      // Always out to its own side, however close to the middle.
      final flat = out + o * (.4 / max(.08, o.length));
      push.add(flat * (short * (1 - u * .5)));
    }
    if (push.length2 == 0) break;
    way = way + push * .4;
    way -= line * way.dot(line);
    if (way.length < 1e-4) way = out - line * out.dot(line);
    way.normalize();
  }
  return way;
}

/// The joint between two bones, bent towards [pole]. Moves [end] into reach.
Vector3 bendJoint(
  Vector3 start,
  Vector3 end,
  double a,
  double b,
  Vector3 pole,
) {
  final d = end - start;
  var length = d.length;
  if (length < 1e-6) {
    d.setValues(0, -1, 0);
    length = 1;
  }
  d.scale(1 / length);
  length = length.clamp((a - b).abs() + .02, (a + b) * .998).toDouble();
  end.setFrom(start + d * length);
  final along = (a * a - b * b + length * length) / (2 * length);
  final side = pole - d * pole.dot(d);
  side.normalize();
  return start + d * along + side * sqrt(max(0, a * a - along * along));
}

class Actor {
  static const _rate = 60;
  final Acting acting;
  final Piece piece;
  final String id;
  bool get person => player(piece.kind);

  /// When someone who joins or leaves on a later slide is on the court.
  final _present = <(double, double)>[];
  final _prints = [<_Print>[], <_Print>[]];
  // Each run is a list of moments: the step at k passes under the body then.
  final _runs = <(List<double>, int)>[];
  late final Float32List _running, _speed, _guard, _screen, _setting;
  // A stable phase per player keeps a replay identical after sharing.
  late final double phase =
      id.codeUnits.fold<int>(0, (n, c) => (n * 31 + c) & 255) * 2.39996;
  final _brakes = <(double, double, bool)>[];
  late final Float32List _mark, _pressure;
  final _finishes = <double, int>{};
  final _steps = <double>[];
  final _gathers = <double, double>{};
  final _shots = <double>[];

  /// When a rebound is caught, at the top of a jump.
  final _boards = <double>[];
  // Spells in which this player has a hand on the ball.
  final _touch = <(double, double, double, double)>[];

  Actor._(this.acting, this.piece) : id = piece.id {
    final slides = acting.play.slides;
    for (int i = 0; i < slides.length; i++) {
      if (slides[i].find(id) == null) continue;
      var end = acting.endOf(i);
      if (i == slides.length - 1) end = double.infinity;
      if (_present.isNotEmpty && _present.last.$2 == acting.startOf(i)) {
        _present.last = (_present.last.$1, end);
      } else {
        _present.add((acting.startOf(i), end));
      }
    }
    if (person) {
      _turning();
      _feel();
      for (final (a, b) in _present) {
        _walk(a, min(b, acting.total));
      }
    }
  }

  bool here(double t) => _present.any((p) => t >= p.$1 && t < p.$2);

  (int, double) _when(double t) {
    final (i, u) = acting.movie.sample(t * 1000);
    if (acting.movie.plans[i].tracks.containsKey(id)) return (i, u);
    // Just outside their time on court, stay at its edge.
    var k = i;
    while (k > 0 && !acting.movie.plans[k].tracks.containsKey(id)) {
      k--;
    }
    if (acting.movie.plans[k].tracks.containsKey(id)) return (k, 1);
    while (!acting.movie.plans[k].tracks.containsKey(id)) {
      k++;
    }
    return (k, 0);
  }

  /// Exactly the position of the 2D animation.
  Offset place(double t) {
    final (i, u) = _when(t);
    return acting.movie.plans[i].tracks[id]!.at(u);
  }

  /// The facing of the 2D animation, which turns sharply.
  double _drawn(double t) {
    final (i, u) = _when(t);
    return acting.movie.plans[i].bearing(id, u);
  }

  /// Where the body faces. A body has weight: it starts a turn a moment
  /// early and ends it a moment late instead of snapping round. At the
  /// edges of its time on the court it faces exactly as drawn.
  double bearing(double t) => _yaw == null ? _drawn(t) : _read(_yaw!, t);
  Float32List? _yaw;

  // How far the chest turns from the hips to pass or catch, times how much
  // of the body does it. Smoothed, so the spine winds up and unwinds at a
  // human pace, and never past what a spine allows.
  late final Float32List _twist, _twisting;

  void _turning() {
    final n = (acting.total * _rate).ceil() + 1;
    final raw = Float64List(n);
    var last = 0.0;
    for (int i = 0; i < n; i++) {
      final t = i / _rate;
      var b = _drawn(t);
      if (i > 0) b = last + wrap(b - last);
      raw[i] = last = b;
    }
    // A wide enough window to turn half round in about a third of a second.
    const sigma = .075 * _rate;
    final reach = (3 * sigma).ceil();
    final weight = [
      for (int k = 0; k <= reach; k++) exp(-k * k / (2 * sigma * sigma)),
    ];
    final yaw = Float32List(n);
    // Each time on court is smoothed by itself, as if it stood still before
    // and after: a body already turning at the start keeps its weight.
    final inside = [for (int i = 0; i < n; i++) here(i / _rate)];
    var from = 0;
    for (int i = 0; i < n; i++) {
      if (i > 0 && inside[i] != inside[i - 1]) from = i;
      var to = i;
      while (to + 1 < n && inside[to + 1] == inside[i]) {
        to++;
        if (to - i >= reach) break;
      }
      double at(int k) => raw[k.clamp(from, to)];
      var sum = raw[i], total = 1.0;
      for (int k = 1; k <= reach; k++) {
        sum += (at(i - k) + at(i + k)) * weight[k];
        total += 2 * weight[k];
      }
      yaw[i] = sum / total;
    }
    _yaw = yaw;

    final twist = Float64List(n), share = Float64List(n);
    for (int i = 0; i < n; i++) {
      final t = i / _rate;
      final (k, u) = _when(t);
      final x = acting.movie.plans[k].exchangePose(id, u);
      if (x == null || !inside[i]) continue;
      // The same way to face as in 2D, measured from where the body faces.
      final turn = wrap(_drawn(t) + x.turn - yaw[i]).clamp(-1.22, 1.22);
      twist[i] = turn * x.weight;
      share[i] = x.weight;
    }
    const soft = .045 * _rate;
    final near = (3 * soft).ceil();
    final w = [for (int k = 0; k <= near; k++) exp(-k * k / (2 * soft * soft))];
    Float32List blur(Float64List v) {
      final out = Float32List(n);
      for (int i = 0; i < n; i++) {
        var sum = v[i], total = 1.0;
        for (int k = 1; k <= near; k++) {
          sum += (v[max(0, i - k)] + v[min(n - 1, i + k)]) * w[k];
          total += 2 * w[k];
        }
        out[i] = sum / total;
      }
      return out;
    }

    _twist = blur(twist);
    _twisting = blur(share);
  }

  /// How firmly a screen stands: rising as the screener slows into place,
  /// full while it is held and falling as they run off.
  double screening(double t) =>
      _read(_setting, t) * (1 - smooth(_read(_speed, t) / 2.4));

  static double _softMin(double a, double b, double k) {
    final h = (.5 + .5 * (b - a) / k).clamp(0.0, 1.0);
    return b + (a - b) * h - k * h * (1 - h);
  }

  double _read(Float32List list, double t) {
    final k = (t * _rate).clamp(0, list.length - 1).toDouble(), i = k.floor();
    return _mix(list[i], list[min(i + 1, list.length - 1)], k - i);
  }

  // Weights for each way of moving, softened so that one flows into the next.
  void _feel() {
    final movie = acting.movie, slides = acting.play.slides;
    final n = (acting.total * _rate).ceil() + 1;
    final running = Float32List(n),
        speed = Float32List(n),
        guard = Float32List(n),
        screen = Float32List(n),
        // From the start of a slide with a screen until the screener moves on:
        // with the running weight it says when the screen stands.
        setting = Float32List(
          n,
        );
    void paint(Float32List to, double a, double b, double v) {
      final end = min(n - 1, (b * _rate).round());
      for (int i = max(0, (a * _rate).round()); i <= end; i++) {
        to[i] = v;
      }
    }

    var screening = false;
    for (final (i, plan) in movie.plans.indexed) {
      final a = acting.startOf(i), b = acting.endOf(i);
      final length = plan.tracks[id]?.length ?? 0;
      if (b <= a) continue;
      final moves = length > .05;
      if (moves) {
        screening = false;
        for (final (from, to, far) in plan.tracks[id]!.legs) {
          if (far == 0) continue;
          final start = a + (b - a) * from, end = a + (b - a) * to;
          final v = far / (end - start);
          if (!plan.slidesLaterally.contains(id) && !plan.retreats.contains(id))
            paint(running, start, end, smooth(v / 1.4));
          paint(speed, start, end, v);
        }
      }
      if (screening) {
        paint(screen, a, b, 1);
        paint(setting, a, b, 1);
      }
      if (slides[i].lines.any((l) => l.kind == 'Screen' && l.from == id)) {
        paint(setting, a, b, 1);
        final stop = moves ? b : a + .2;
        paint(screen, max(a, stop - .16), b, 1);
        paint(running, max(a, stop - .1), b, 0);
        screening = true;
      }
    }
    if (screening) {
      paint(screen, movie.total / 1000, acting.total, 1);
      paint(setting, movie.total / 1000, acting.total, 1);
    }
    if (piece.kind == 'Defense') guard.fillRange(0, n, 1);
    for (final s in acting._spells) {
      if (s.held && s.to == id) {
        // Quick hands: reach for the ball before it comes, and let it go.
        final i = acting._spells.indexOf(s);
        final before = i > 0 ? acting._spells[i - 1] : null;
        final after = i + 1 < acting._spells.length
            ? acting._spells[i + 1]
            : null;
        double share(_Spell? x, double quick) => x == null
            ? 0
            : min(quick, x.length * (x.kind == 'Handoff' ? .3 : 1));
        // In a handoff both have a hand on the ball halfway.
        double shared(_Spell? x) => x?.kind == 'Handoff' ? x!.length * .55 : 0;
        _touch.add((
          s.start - shared(before),
          s.end + shared(after),
          max(.01, share(before, .5)),
          max(.01, after?.kind == 'Shot' ? .5 : share(after, .3)),
        ));
        if (after?.kind == 'Shot') {
          _shots.add(s.end);
          _gathers[s.end] = min(.57, max(.01, s.length));
        }
        if (after?.kind == 'Pass') _steps.add(s.end);
        if (before?.kind == 'Rebound') _boards.add(s.start);
        if (after?.finishHand case final hand?) _finishes[s.end] = hand;
        paint(guard, s.start - .2, s.end + .1, 0);
        paint(screen, s.start - .2, s.end, 0);
      }
    }
    // Sample the nearby offense once, outside the render loop. Blend
    // attention across a switch instead of snapping to a new nearest man.
    final mark = Float32List(n), pressure = Float32List(n);
    if (piece.kind == 'Defense') {
      for (int k = 0; k < n; k += 6) {
        final t = k / _rate;
        if (!here(t)) continue;
        final (i, u) = _when(t);
        final plan = movie.plans[i],
            hereAt = place(t),
            right = ahead(bearing(t) + pi / 2);
        double total = 0, turn = 0, close = 0;
        void notice(Offset target, double importance) {
          final d = target - hereAt;
          final w = smooth((3.8 - d.distance) / 3) * importance;
          total += w;
          close = max(close, w);
          turn +=
              w * (d.dx * right.dx + d.dy * right.dy) / max(.55, d.distance);
        }

        for (final a in plan.stage.items) {
          if (a.kind == 'Attack') notice(plan.tracks[a.id]!.at(u), .88);
        }
        final ball = plan.ball(u);
        if (ball != null) notice(ball, 1);
        for (int j = k; j < min(k + 6, n); j++) {
          mark[j] = turn / max(1, total);
          pressure[j] = close;
        }
      }
    }
    _mark = _soften(mark, 10);
    _pressure = _soften(pressure, 10);
    _running = _soften(running, 9);
    _speed = _soften(speed, 14);
    _guard = _soften(guard, 12);
    _screen = _soften(screen, 8);
    _setting = _soften(setting, 8);
  }

  static Float32List _soften(Float32List from, int reach) {
    var now = from;
    for (int pass = 0; pass < 2; pass++) {
      final out = Float32List(now.length);
      double sum = 0;
      double at(int i) => now[i.clamp(0, now.length - 1)];
      for (int i = -reach; i <= reach; i++) {
        sum += at(i);
      }
      for (int i = 0; i < now.length; i++) {
        out[i] = sum / (2 * reach + 1);
        sum += at(i + reach + 1) - at(i - reach);
      }
      now = out;
    }
    return now;
  }

  // Where a foot belongs while standing.
  _Print _stand(int side, double t) {
    final p = place(t), yaw = bearing(t), s = side == 0 ? -1.0 : 1.0;
    final set = _shots.any(
      (release) => t >= release - .62 && t < release + .46,
    );
    final wide = set
        ? .204
        : .13 +
              max(
                (.135 + .037 * _read(_pressure, t)) * _read(_guard, t),
                .17 * _read(_screen, t),
              );
    final step = side == 0 && _steps.any((r) => t >= r - .15 && t < r + .25);
    final fore = step
        ? .255
        : set
        ? .05 * s
        : -.05 * s * _read(_guard, t);
    return _Print(
      t,
      p.dx + cos(yaw) * wide * s + sin(yaw) * fore,
      p.dy + sin(yaw) * wide * s - cos(yaw) * fore,
      yaw + s * .16,
    );
  }

  // Push off the trailing leg. Lead with the foot on the travel side,
  // then recover the wide base without crossing the ankles.
  void _shuffle(double a, double b, double length) {
    final cycles = (length / (.46 + .045 * sin(phase))).ceil();
    final period = (b - a) / cycles;
    for (int k = 0; k < cycles; k++) {
      final start = a + k * period, end = start + period;
      final d = place(end) - place(start),
          right = ahead(bearing(start) + pi / 2);
      final lead = d.dx * right.dx + d.dy * right.dy >= 0 ? 1 : 0;
      for (int side = 0; side < 2; side++) {
        final first = side == lead;
        final at = _stand(side, end);
        final prints = _prints[side];
        prints.last.off = max(
          prints.last.on,
          first ? start : start + period * .48,
        );
        prints.add(
          _Print(first ? start + period * .48 : end, at.x, at.z, at.yaw),
        );
      }
    }
  }

  void _walk(double from, double to) {
    for (int side = 0; side < 2; side++) {
      if (_prints[side].isNotEmpty) _prints[side].last.off = from;
      _prints[side].add(_stand(side, from));
    }
    // Every stretch at one pace, and whether it is a defensive slide.
    final legs = [
      for (final (i, plan) in acting.movie.plans.indexed)
        for (final (u, v, far)
            in plan.tracks[id]?.legs ?? const [(0.0, 1.0, 0.0)])
          (
            acting.startOf(i) + (acting.endOf(i) - acting.startOf(i)) * u,
            acting.startOf(i) + (acting.endOf(i) - acting.startOf(i)) * v,
            far,
            plan.slidesLaterally.contains(id),
          ),
    ];
    var now = from, next = sin(phase) > 0 ? 1 : 0;
    int i = 0;
    while (true) {
      // The next run, across every slide it lasts.
      final steps = <double>[];
      final gaps = <double>[];
      double? start;
      while (i < legs.length) {
        final (a, b, length, slides) = legs[i];
        if (b <= a || a < from || a >= to || length <= .05) {
          i++;
          if (start != null && b > a) break;
          continue;
        }
        if (slides) {
          if (start != null) break;
          _settle(now, a);
          _shuffle(a, b, length);
          now = b;
          i++;
          continue;
        }
        start ??= a;
        if (steps.isEmpty) steps.add(a);
        final v = length / (b - a);
        final stride = ((.38 + .227 * v) * (1 + .055 * sin(phase))).clamp(
          .39,
          2.04,
        );
        final count = max(1, (length / stride).round());
        for (int k = 1; k <= count; k++) {
          steps.add(a + (b - a) * k / count);
          // How much of a step a foot stays down either side of the body.
          gaps.add(
            min(_mix(.56, .31, smooth((v - 1.15) / 2.6)), .37 * count / length),
          );
        }
        i++;
      }
      _settle(now, start ?? to);
      if (start == null) return;
      _runs.add((steps, next));
      final last = steps.length - 1;
      final end = steps.last, step = end - steps[last - 1];
      final braking = smooth(
        ((place(end) - place(end - min(.18, step))).distance / min(.18, step) -
                .7) /
            4,
      );
      final together =
          braking > .18 &&
          (_read(_screen, end) > .4 ||
              _reach(end) > .65 ||
              _shots.any((r) => r >= end && r - end < .8));
      _brakes.add((end, braking, together));
      for (int k = 0; k < last; k++) {
        final side = (k + 1 + next) & 1, gap = gaps[k];
        final step = steps[k + 1] - steps[k];
        final t = steps[k + 1];
        // The other foot is the one that just carried the body.
        final lift = k == 0
            ? steps[0]
            : steps[k - 1] + gaps[k - 1] * (steps[k] - steps[k - 1]);
        _prints[side].last.off = max(_prints[side].last.on, lift);
        if (k + 1 == last) {
          final goal = _stand(side, end);
          final lead = together ? 0.0 : min(.105, step * .21);
          _prints[side].add(_Print(t - lead, goal.x, goal.z, goal.yaw));
          continue;
        }
        final p = place(t);
        final d = place(min(t + .02, steps[last])) - place(t - .02);
        final travel = d.distance < 1e-6 ? bearing(t) : bearingOf(d);
        final yaw = cos(travel - bearing(t)) < -.6 ? bearing(t) : travel;
        final bank = sin(bearing(t + .16) - bearing(t - .16));
        // Widen the outside plant on a change of direction.
        final sign = side == 0 ? -1.0 : 1.0;
        final s = sign * (.095 + .105 * max(0.0, -bank * sign));
        _prints[side].add(
          _Print(
            t - gap * step,
            p.dx + cos(yaw) * s,
            p.dy + sin(yaw) * s,
            yaw,
            k + 1 < last,
          ),
        );
      }
      // Close the trailing foot at arrival, even on the last slide.
      final side = (last + 1 + next) & 1;
      now = end;
      _prints[side].last.off = max(
        _prints[side].last.on,
        steps[last - 1] + gaps.last * step,
      );
      _prints[side].add(_stand(side, now));
      next = (next + last) & 1;
    }
  }

  // Small steps while standing, whenever a turn or a new stance needs them.
  void _settle(double from, double to) {
    for (double t = from; t + .24 <= to; t += .02) {
      double worst = .09;
      int? move;
      for (int side = 0; side < 2; side++) {
        final at = _prints[side].last, goal = _stand(side, t + .24);
        final off =
            sqrt(pow(at.x - goal.x, 2) + pow(at.z - goal.z, 2)) +
            .3 * wrap(at.yaw - goal.yaw).abs();
        if (off > worst) {
          worst = off;
          move = side;
        }
      }
      if (move == null) continue;
      _prints[move].last.off = t;
      _prints[move].add(_stand(move, t + .24));
      t += .22;
    }
  }

  /// A foot in the air turns the way the hips do.
  double _veer(_Print p, _Print q) {
    final yaw = _yaw;
    final body = yaw == null ? 0.0 : _read(yaw, q.on) - _read(yaw, p.off);
    return body + wrap(q.yaw - p.yaw - body);
  }

  /// How far a step bows out, so that it goes around the standing leg.
  Offset _around(int side, _Print p, _Print q) {
    Offset ankle(Offset toe, double yaw) => toe - ahead(yaw) * .13;
    final from = Offset(p.x, p.z) - place(p.off);
    final to = Offset(q.x, q.z) - place(q.on);
    final turn = _veer(p, q);
    final gaps = <(double, Offset)>[];
    for (double u = .1; u <= .91; u += .04) {
      final t = _mix(p.off, q.on, u), e = smooth(u);
      final other = _prints[1 - side]
          .where((o) => o.on <= t && t <= o.off)
          .firstOrNull;
      if (other == null) continue;
      final at = ankle(place(t) + Offset.lerp(from, to, e)!, p.yaw + turn * e);
      gaps.add((u, at - ankle(Offset(other.x, other.z), other.yaw)));
    }
    final right = ahead(bearing(_mix(p.off, q.on, .5)) + pi / 2);
    return bowOut(gaps, right * (side == 0 ? -1.0 : 1.0));
  }

  Foot foot(int side, double t) {
    final list = _prints[side];
    int lo = 0, hi = list.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (list[mid].on <= t) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    final p = list[lo];
    double raise(_Print p, double t) {
      if (!p.running || p.off == double.infinity) return 0;
      final from = p.on + (p.off - p.on) * .45;
      return (.32 + .4 * smooth((_read(_speed, p.on) - 1) / 3)) *
          smooth((t - from) / (p.off - from + 1e-9));
    }

    if (t <= p.off || lo == list.length - 1) {
      return Foot(Vector3(p.x, 0, p.z), p.yaw, raise(p, t), true);
    }
    final q = list[lo + 1], u = (t - p.off) / (q.on - p.off), e = smooth(u);
    final far = sqrt(pow(q.x - p.x, 2) + pow(q.z - p.z, 2));
    final drive = smooth((far - 1.0) / 1.8);
    final up = .036 + .035 * min(far, 2) + (q.running ? .119 : .036) * drive;
    final lift = sin(pi * u);
    final pitch =
        raise(p, p.off) * (1 - e) + lift * (.52 * drive * (1 - u) - .21 * u);
    // The foot swings past the body, which moves on meanwhile.
    final a = Offset(p.x, p.z) - place(p.off),
        b = Offset(q.x, q.z) - place(q.on);
    // Fold the heel early, then carry the knee through before foot strike.
    final now =
        place(t) +
        Offset.lerp(a, b, e)! -
        ahead(p.yaw) * (.27 * drive * lift * (1 - u)) +
        (p.bow ??= _around(side, p, q)) * pow(lift, 1.5).toDouble();
    return Foot(
      Vector3(now.dx, up * lift * (1.34 - .68 * u), now.dy),
      p.yaw + _veer(p, q) * e,
      pitch,
      false,
    );
  }

  // Swings between -1 and 1: how far the right leg is ahead.
  double _swing(double t) {
    for (final (steps, first) in _runs) {
      if (t < steps.first || t > steps.last) continue;
      int k = 0;
      while (k < steps.length - 2 && t > steps[k + 1]) {
        k++;
      }
      final phase = k + (t - steps[k]) / (steps[k + 1] - steps[k]);
      // Step k belongs to side (k + first) & 1, and 1 is right.
      return sin(pi * (((first & 1) == 1 ? 0 : 1) - phase));
    }
    return 0;
  }

  double _jump(double t) {
    double up = _leap(t).$1;
    for (final s in _shots) {
      final u = (t - s - .023) / .235;
      if (u.abs() < 1)
        up = max(up, (_finishes.containsKey(s) ? .405 : .265) * (1 - u * u));
    }
    return up;
  }

  /// Up for a rebound, and how low the knees go before and after.
  (double, double) _leap(double t) {
    var up = 0.0, low = 0.0;
    for (final s in _boards) {
      final u = (t - s) / .27;
      if (u.abs() < 1) up = max(up, .34 * (1 - u * u));
      for (final (middle, half) in const [(-.39, .15), (.38, .13)]) {
        final v = (t - s - middle) / half;
        if (v.abs() < 1) low = max(low, .1 * pow(1 - v * v, 2));
      }
    }
    return (up, low);
  }

  double _dip(double t) {
    double d = _leap(t).$2;
    for (final s in _shots) {
      final u = (t - s + .355) / .17;
      final land = (t - s - .33) / .105;
      if (land.abs() < 1) d = max(d, .095 * pow(1 - land * land, 2));
      if (u.abs() < 1) d = max(d, .12 * pow(1 - u * u, 2));
    }
    return d;
  }

  double _reach(double t) {
    double w = 0;
    for (final (a, b, before, after) in _touch) {
      if (t >= a && t <= b) return 1;
      if (t < a) w = max(w, smooth(1 - (a - t) / before));
      if (t > b) w = max(w, smooth(1 - (t - b) / after));
    }
    return w;
  }

  // Gather on the finishing side, then load the opposite leg. Fixed
  // world contacts let the hips travel over each foot before take-off.
  Foot _gather(Foot base, int side, bool drive, double release, double t) {
    final dt = t - release;
    final plant = drive ? -.65 : -.33;
    final lift = drive ? -.54 : -.212;
    if (dt < plant - .27 || dt > .45) return base;
    final heading = bearing(release + plant);
    final offset = ahead(heading + pi / 2) * (side == 1 ? .124 : -.124);
    final anchor = place(release + plant) + offset;
    final w =
        smooth((dt - plant + .27) / .17) * (1 - smooth((dt - .105) / .153));
    final rise = smooth((dt - lift) / (-lift));
    final pos = Offset.lerp(
      anchor,
      place(t) + offset + ahead(heading) * (drive ? .19 : -.25),
      rise,
    )!;
    final up = drive ? .36 * rise * (1 - smooth((dt - .04) / .21)) : 0.0;
    final swing = sin(pi * smooth((dt - plant + .27) / .17)) * .1;
    return Foot(
      _blend(base.sole, Vector3(pos.dx, up + swing, pos.dy), w),
      base.yaw + wrap(heading - base.yaw) * w,
      _mix(base.pitch, drive ? .18 * rise : .8 * rise, w),
      w == 1 && dt <= lift,
    );
  }

  // A pull-up keeps the shared horizontal momentum. Plant a two-foot
  // stop around take-off and absorb the landing before resuming the run.
  Foot _pullUp(Foot base, int side, double dt, double t) {
    final release = t - dt;
    final sign = side == 0 ? -1.0 : 1.0;
    final yaw = bearing(release) + .12 * sign;
    final offset =
        ahead(yaw + pi / 2) * (.19 * sign) + ahead(yaw) * (.07 * sign);
    final planted = dt < -.212 || dt > .258;
    final anchor = dt < 0 ? -.253 : .296;
    final w = smooth((dt + .5) / .205) * (1 - smooth((dt - .335) / .195));
    final load = smooth((dt + .212) / .13);
    final land = smooth((dt - .135) / .123);
    final at = place(t) + offset;
    final delta = place(release + anchor) - place(t);
    // Shorten the contact window on routes faster than a human sprint.
    final inReach = delta.distance <= .25;
    final goal =
        at +
        delta * ((1 - load + land) * min(1.0, .25 / max(.001, delta.distance)));
    final lift = .08 * sin(pi * w);
    return Foot(
      _blend(base.sole, Vector3(goal.dx, lift, goal.dy), w),
      base.yaw + wrap(yaw - base.yaw) * w,
      _mix(base.pitch, .3 * (load - land), w),
      w == 1 && planted && inReach,
    );
  }

  Pose pose(double t) {
    final p = Pose(), at = place(t);
    final v = _read(_speed, t);
    final start = _read(_running, t - .16) * smooth(t / .19);
    final stop = _read(_running, t + .16) * smooth((acting.total - t) / .19);
    final run = _read(_running, t) * (.5 + .25 * (start + stop));
    final curve = sin(bearing(t + .1) - bearing(t - .1)) * run;
    final jog = smooth((v - 1.1) / 1.45);
    final sprint = smooth((v - 3.5) / 3.2);
    final drive = (.62 * jog + .38 * sprint) * run;
    double brake = 0, hop = 0;
    for (final (end, force, together) in _brakes) {
      final dt = t - end;
      if (dt < -.36 || dt > .32) continue;
      brake = max(
        brake,
        force * smooth((dt + .36) / .32) * (1 - smooth(dt / .32)),
      );
      if (together && dt < 0 && dt > -.17)
        hop = .064 * force * sin(-pi * dt / .17);
    }

    final guard = _read(_guard, t) * (1 - run * .85);
    final focus = _read(_mark, t) * guard;
    final contest = _read(_pressure, t) * guard;
    final screen = _read(_screen, t) * (1 - run);
    final (i, u) = _when(t);
    final plan = acting.movie.plans[i], beat = plan.dribble(u);
    final handling = beat != null && beat.owner == id;
    final reach = _reach(t);
    final dribble = handling
        ? smooth(
            min(
                  beat.first ? u - beat.start : 1.0,
                  beat.last ? beat.end - u : 1.0,
                ) *
                plan.duration /
                105,
          )
        : 0.0;
    final left = handling ? plan.leftShare(beat, u) : 0.0;
    final jump = max(_jump(t), hop), ball = acting.ball(t);
    // Signed time from release, including a held follow-through.
    var shot = 10.0;
    int? finish;
    var gather = .57;
    for (final release in _shots) {
      if ((t - release).abs() < shot.abs()) {
        shot = t - release;
        finish = _finishes[release];
        gather = _gathers[release]!;
      }
    }
    final set =
        smooth((shot + gather) / (gather * .47)) *
        (1 - smooth((shot - .25) / .49));
    final snap = smooth((shot + .05) / .145);
    final pass = plan.exchangePose(id, u);
    final passWeight = pass?.weight ?? 0;
    final swing =
        _swing(t) *
        min(1.0, 12 / max(1.0, v)) *
        run *
        (1 - set) *
        (1 - passWeight);
    p.yaw = bearing(t);
    p.lean =
        (min(.27, .046 * v) + .056 * sprint) * run -
        .155 * brake +
        .12 * run * (stop - start) +
        .3 * guard +
        .055 * contest +
        .19 * screen +
        .1 * dribble +
        .05 * reach * (1 - run);
    final crouch =
        .02 +
        (.018 + .028 * jog) * run * (1 - set) +
        .094 * brake +
        .048 * run * (1 - start) +
        .038 * curve.abs() +
        .035 * run * (1 - stop) +
        .152 * guard +
        .054 * contest +
        .15 * screen +
        .05 * dribble +
        .04 * reach +
        _dip(t);
    // Breathing keeps a waiting player alive.
    final idle = (1 - run) * (1 - reach) * (1 - screen) * (1 - set);
    final breath = sin(t * (2.1 + .19 * sin(phase)) + phase) * .009 * (1 - run);
    final shift = sin(t * 1.65 + phase) * idle;
    final front = _front(p.yaw), right = _right(p.yaw);
    final middle =
        Vector3(at.dx, 0, at.dy) -
        front * min(.1, .32 * crouch) +
        right * (.042 * shift - .017 * swing);
    double height =
        .955 - crouch + breath + (.02 + .032 * drive) * swing * swing;
    for (int side = 0; side < 2; side++) {
      var foot = this.foot(side, t);
      if (finish != null)
        foot = _gather(foot, side, side == finish, t - shot, t);
      if (finish == null && shot.abs() < .53 && _read(_speed, t - shot) > .05) {
        foot = _pullUp(foot, side, shot, t);
      }
      final joint = middle + right * (side == 0 ? -.1 : .1);
      var ankle = foot.ankle;
      final away = Vector3(ankle.x - joint.x, 0, ankle.z - joint.z);
      // On paths faster than anyone can run, a foot comes along rather
      // than pulling the hips to the floor.
      if (away.length > .64) {
        final sole = foot.sole - away * (1 - .64 / away.length);
        foot = Foot(sole, foot.yaw, foot.pitch, false);
        ankle = foot.ankle;
      }
      p.foot.add(foot);
      final dx = ankle.x - joint.x, dz = ankle.z - joint.z;
      const leg = (_thigh + _shin) * .99;
      // A soft limit: the hips ease down as a leg straightens instead of
      // stopping on it with a jolt.
      height = _softMin(
        height,
        ankle.y + sqrt(max(.09, leg * leg - dx * dx - dz * dz)),
        .04,
      );
    }
    p.hips = middle + Vector3(0, height + jump, 0);
    for (int side = 0; side < 2; side++) {
      final joint = p.hips + right * (side == 0 ? -.1 : .1);
      final f = p.foot[side];
      if (jump > 0) {
        f.sole.y += jump;
        p.foot[side] = Foot(f.sole, f.yaw, f.pitch, false);
      }
      final ankle = f.ankle, wanted = ankle.clone();
      p.hip.add(joint);
      p.knee.add(
        bendJoint(
          joint,
          ankle,
          _thigh,
          _shin,
          // Between body and foot. A foot pointing backwards must not flip it.
          _front(p.yaw + .5 * sin(f.yaw - p.yaw)) + Vector3(0, .15, 0),
        ),
      );
      f.sole.add(ankle - wanted);
    }
    p.knee.setAll(
      0,
      kneesApart(p.hip, p.knee, [for (final f in p.foot) f.ankle], right),
    );
    // The chest turns with the arms, and towards a ball held at the side.
    p.chestYaw =
        p.yaw +
        shift * .075 +
        .4 * focus +
        swing * (.12 + .115 * drive) +
        .5 * reach * (1 - dribble * .8) * (1 - set);
    final share = _read(_twisting, t);
    p.chestYaw = p.chestYaw * (1 - share) + p.yaw * share + _read(_twist, t);
    if (pass != null) {
      p.lean +=
          pass.weight *
          (pass.offer != null
              ? .175
              : pass.bounce
              ? .19
              : pass.sending
              ? .09
              : .04);
    }
    p.spine =
        (Vector3(0, cos(p.lean), 0) +
              front * sin(p.lean) +
              right * (curve * .16 + .079 * focus))
          ..normalize();
    p.neck = p.hips + p.spine * .53;
    final across = _right(p.chestYaw), ahead = _front(p.chestYaw);
    final watch = ball == null
        ? 0.0
        : atan2(ball.x - at.dx, -(ball.z - at.dy)) - p.yaw;
    final far = ball == null
        ? 0.0
        : smooth((Offset(ball.x, ball.z) - at).distance - .5);
    p.headYaw = p.yaw + focus * .4 + .73 * sin(watch) * far * (1 - run * .4);
    // Stabilise the head over a leaning torso, track the arc vertically.
    final sight = ball == null
        ? 0.0
        : atan2(
            ball.y - p.neck.y - .19,
            max(1.0, (Offset(ball.x, ball.z) - at).distance),
          );
    p.gaze = (.72 * sight * far + .23 * set).clamp(-.25, .56);
    if (pass != null) p.headYaw = _mix(p.headYaw, p.chestYaw, pass.weight);
    for (int side = 0; side < 2; side++) {
      final s = side == 0 ? -1.0 : 1.0;
      final shoulder = p.neck - p.spine * .06 + across * (.2 * s);
      Vector3 point(double x, double y, double z) =>
          shoulder + across * (x * s) + ahead * z + Vector3(0, y, 0);
      // The arm goes forward with the opposite leg.
      final sway = (side == 0 ? swing : -swing) * (.63 + .37 * drive);
      var hand = point(
        .065,
        -.536 + .035 * s * shift,
        .124 + breath * 2 + .036 * idle * sin(t * 2.7 + phase + s),
      );
      final pump = point(
        .04 - .09 * max(0, sway),
        -.35 + .19 * sway + .13 * sway * sway,
        .198 + .296 * sway,
      );
      final walk = point(.042, -.56 + .07 * sway * sway, .095 + .34 * sway);
      hand = _blend(hand, _blend(walk, pump, jog), run);
      hand = _blend(hand, point(.09, -.33, .27), brake * .63);
      // Show a target as the screen opens and keep the hands ready
      // between the release and the first step of a give-and-go.
      final roll = max(0.0, _read(_screen, t - .32) - screen);
      final recover = _steps.fold<double>(
        0,
        (w, r) =>
            max(w, smooth((t - r) / .2) * (1 - smooth((t - r - .25) / .47))),
      );
      hand = _blend(
        hand,
        point(.02, -.24, .35),
        max(roll, recover) * (1 - reach),
      );
      final active = piece.activeArms
          ? acting.movie.plans[i].armWave(id, u, s)
          : 0.0;
      final raise = max(0.0, active);
      final challenge = piece.activeArms && ball != null
          ? contest * smooth((ball.y - 1.25) / .8)
          : 0.0;
      hand = _blend(
        hand,
        point(
          .41 - .19 * raise,
          -.082 + .43 * _mix(active, 1, challenge),
          .284 + .09 * raise,
        ),
        guard,
      );
      hand = _blend(
        hand,
        p.neck +
            across * (.034 * s) +
            ahead * (.236 + .025 * side) +
            Vector3(0, -.39 - .046 * side, 0),
        screen,
      );
      if (ball != null && reach > 0) {
        final grip = ball + across * (.15 * s);
        final contact = side == 0 ? left : 1 - left;
        final top = Vector3(ball.x, max(ball.y, .77) + ballSize + .029, ball.z);
        final protect = _blend(point(.09, -.22, .35), pump, run * .42);
        grip.setFrom(_blend(grip, _blend(protect, top, contact), dribble));
        // Stretch towards a ball that is still far away.
        final way = grip - shoulder, long = way.length;
        if (long > .59) grip.setFrom(shoulder + way * (.59 / long));
        hand = _blend(hand, grip, reach);
      }
      final up = Vector3(0, 1, 0);
      var pole = across * ((.55 - .5 * screen) * s) - ahead * .8 - up * .7;
      pole = _blend(
        pole,
        -ahead - up * .24 + across * (s * .14),
        run * (1 - reach),
      );
      if (pass != null && ball != null && pass.offer != null) {
        // Leave the sides clear. The cutter closes from the sides as
        // the giver peels the top and bottom hands away.
        final away = smooth(((pass.sending ? pass.dt : -pass.dt) - .07) / .135);
        final seat = pass.sending ? up * s : across * s;
        final contact = ball + seat * (.143 + .055 * away);
        final ready = point(-.04, -.23, .29) + seat * .09;
        hand = _blend(hand, _blend(contact, ready, away), passWeight);
        pole = _blend(
          pole,
          across * (s * .42) - up * .65 - ahead * .53,
          passWeight,
        );
      } else if (pass != null && ball != null) {
        final open = pass.sending
            ? smooth(pass.dt / .095)
            : smooth(-pass.dt / .18);
        // The hands wait where the ball arrives, and leave it where it goes.
        final moment = t - pass.dt, free = pass.sending == (pass.dt > 0);
        var spot = ball;
        if (free) {
          final moved = at - place(moment);
          spot = acting.ball(moment)! + Vector3(moved.dx, 0, moved.dy);
        }
        final contact = spot + across * (.14 * s) - ahead * .037;
        final ready = point(
          -.06 + .086 * open,
          pass.bounce ? -.32 : -.045,
          pass.bounce
              ? .51
              : pass.sending
              ? .604
              : .515,
        );
        hand = _blend(
          hand,
          free ? _blend(contact, ready, smooth(pass.dt.abs() / .08)) : contact,
          passWeight,
        );
        pole = _blend(pole, across * (s * .38) - up, passWeight);
      }
      if (set > 0 && ball != null) {
        // The shooting palm rolls from behind to underneath. The guide
        // hand brakes at the side while the shooting wrist folds forward.
        final lift = smooth((shot + .42) / .24);
        final shooting = side == (finish ?? 1);
        final releaseBall = shot <= 0 ? ball : acting.ball(t - shot) ?? ball;
        final seat = shooting
            ? releaseBall -
                  ahead * (.124 - .055 * lift) -
                  up * (.048 + .073 * lift)
            : releaseBall + across * (.14 * s);
        final follow = shooting
            ? point(-.036, .55 - .042 * snap, .24 + .094 * snap)
            : point(-.15, .38, .31);
        var goal = shot < 0 ? seat : _blend(seat, follow, smooth(shot / .078));
        if (finish != null && !shooting) {
          goal = _blend(
            goal,
            point(.05, -.21, .36),
            smooth((shot + .33) / .24),
          );
        }
        hand = _blend(hand, goal, set);
        pole = _blend(
          pole,
          ahead * .45 - up + across * (side == 1 ? .02 : -.32),
          set,
        );
      }
      // Sliding a palm between grips follows the outside of the ball,
      // not a chord through its centre.
      if (ball != null && (reach > 0 || pass != null)) {
        final normal = hand - ball;
        final distance = normal.length;
        if (distance < .139 && distance > .001) {
          hand = ball + normal * (.139 / distance);
        }
      }
      p.shoulder.add(shoulder);
      final way = elbowOut(
        p.hips,
        p.spine,
        across,
        shoulder,
        hand,
        pole,
        s,
        upper: _upperArm,
        fore: _foreArm,
      );
      p.elbow.add(bendJoint(shoulder, hand, _upperArm, _foreArm, way));
      p.hand.add(hand);
      final fore = hand - p.elbow.last
        ..normalize();
      final fold = side == (finish ?? 1)
          ? ahead + up * (.28 - 1.88 * snap)
          : up + ahead * .45;
      final tips = _blend(fore, fold, set);
      if (guard > 0)
        tips.setFrom(
          _blend(
            tips,
            up * (.26 + raise) + ahead * .78 + across * (s * .28),
            guard,
          ),
        );
      if (pass != null) {
        final flick = pass.sending && pass.offer == null
            ? smooth(pass.dt / .09)
            : 0.0;
        tips.setFrom(
          _blend(
            tips,
            ahead +
                across * (s * flick) -
                up * (.44 * flick + (pass.bounce ? .46 : 0)),
            passWeight,
          ),
        );
      }
      if (pass?.offer != null) {
        tips.setFrom(_blend(tips, ahead - across * (s * .37), passWeight));
      }
      final pressing = dribble * (side == 0 ? left : 1 - left);
      tips.setFrom(_blend(tips, ahead - up * .3, pressing));
      p.fingers.add(tips..normalize());
      p.palm.add(
        _blend(
          pass?.offer != null && pass!.sending
              ? _blend(across * (-s), up * (-s), passWeight)
              : across * (-s),
          side == (finish ?? 1)
              ? up * (1 - 2 * snap) - ahead * .35
              : across * (-s),
          set,
        ),
      );
      p.palm.last.setFrom(_blend(p.palm.last, -up, pressing));
    }
    return p;
  }
}
