import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Offset;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'acting.dart';
import 'arena.dart' show BasketHit, StudyFrame;
import 'footwork.dart' show Exercise, Orbit, degree, number;
import 'model.dart';
import 'skills.dart';

const gravity = 9.81, _palm = .139, _grid = 240;
final Offset rimSpot = hoops(false).first;

Vector3 frontOf(double yaw) => Vector3(sin(yaw), 0, -cos(yaw));
Vector3 rightOf(double yaw) => Vector3(cos(yaw), 0, sin(yaw));
double _mix(double a, double b, double t) => a + (b - a) * t;
Vector3 _blend(Vector3 a, Vector3 b, double t) => a + (b - a) * t;

/// Reads (time, value) points as a curve without corners or overshoot.
double curve(List<(double, double)> k, double t) {
  if (k.isEmpty) return 0;
  if (t <= k.first.$1) return k.first.$2;
  if (t >= k.last.$1) return k.last.$2;
  int lo = 0, hi = k.length - 1;
  while (hi - lo > 1) {
    final mid = (lo + hi) ~/ 2;
    k[mid].$1 <= t ? lo = mid : hi = mid;
  }
  double slope(int i) {
    if (i <= 0 || i >= k.length - 1) return 0;
    final h0 = k[i].$1 - k[i - 1].$1, h1 = k[i + 1].$1 - k[i].$1;
    final d0 = (k[i].$2 - k[i - 1].$2) / h0, d1 = (k[i + 1].$2 - k[i].$2) / h1;
    if (d0 * d1 <= 0) return 0;
    final a = 2 * h1 + h0, b = h1 + 2 * h0;
    return (a + b) / (a / d0 + b / d1);
  }

  final h = k[hi].$1 - k[lo].$1;
  return _hermite(
    k[lo].$2,
    slope(lo) * h,
    k[hi].$2,
    slope(hi) * h,
    (t - k[lo].$1) / h,
  );
}

double _hermite(double a, double da, double b, double db, double u) {
  final v = u * u, w = v * u;
  return a * (2 * w - 3 * v + 1) +
      da * (w - 2 * v + u) +
      b * (3 * v - 2 * w) +
      db * (w - v);
}

/// One move of a sequence: what it is, how it is set and what was changed by
/// hand. Edits are offsets from the normal move, mirrored with its hand.
class Part {
  String skill, name;
  final Map<String, double> set;

  /// Key moment → body part → sideways, up, forward (m) and an angle (°).
  final Map<int, Map<String, List<double>>> edits;

  /// Key moment → how much longer the stretch before it takes.
  final Map<int, double> pace;
  Part(
    this.skill, {
    this.name = '',
    Map<String, double>? set,
    Map<int, Map<String, List<double>>>? edits,
    Map<int, double>? pace,
  }) : set = set ?? {},
       edits = edits ?? {},
       pace = pace ?? {};
  Skill get kind => skills[skill]!;
  bool get edited => edits.isNotEmpty || pace.isNotEmpty;
  double get(String key) => set[key] ?? kind.option(key)?.normal ?? 0;
  Part copy() => Part.parse(jsonDecode(jsonEncode(this)));
  void edit(int beat, String part, List<double>? value) {
    if (value == null || value.every((v) => v.abs() < 1e-4)) {
      edits[beat]?.remove(part);
      if (edits[beat]?.isEmpty ?? false) edits.remove(beat);
    } else {
      (edits[beat] ??= {})[part] = value;
    }
  }

  Json toJson() => {
    'skill': skill,
    if (name.isNotEmpty) 'name': name,
    'set': set,
    if (edits.isNotEmpty)
      'edits': {for (final e in edits.entries) '${e.key}': e.value},
    if (pace.isNotEmpty)
      'pace': {for (final e in pace.entries) '${e.key}': e.value},
  };
  factory Part.parse(Json j) {
    final kind = skills[j['skill']];
    if (kind == null) throw const FormatException('Unknown move');
    final given = j['set'] as Map? ?? {};
    return Part(
      j['skill'],
      name: j['name'] ?? '',
      set: {
        for (final o in kind.options)
          if (given[o.key] is num)
            o.key: number(given.cast<String, dynamic>(), o.key, o.low, o.high),
      },
      edits: {
        for (final e in ((j['edits'] ?? {}) as Map).entries)
          int.parse(e.key): {
            for (final p in (e.value as Map).entries)
              if (bodyParts.contains(p.key))
                p.key as String: [
                  for (int i = 0; i < 4; i++)
                    (p.value[i] as num).toDouble().clamp(-90.0, 90.0),
                ],
          },
      },
      pace: {
        for (final e in ((j['pace'] ?? {}) as Map).entries)
          int.parse(e.key): (e.value as num).toDouble().clamp(.4, 3.0),
      },
    );
  }
}

/// What can be moved by hand. 1 is the side the ball starts on, 0 the other.
const bodyParts = {
  'foot0', 'foot1', 'knee0', 'knee1', 'hips', 'chest', 'shoulders', 'head', //
  'elbow0', 'elbow1', 'hand0', 'hand1', 'ball', 'bounce',
};

/// A whole movement of one player with the ball.
class Routine {
  String id = uid(), name, note;
  List<Part> parts;

  /// Where the player starts and faces, or null to fit the finish.
  Offset? start;
  double facing;
  Orbit view = Orbit(guides: false, footprints: false);
  Routine(this.name, this.parts, {this.note = '', this.start, this.facing = 0});
  Json toJson() => {
    'handling': 1,
    'id': id,
    'name': name,
    'note': note,
    if (start != null) 'start': [start!.dx, start!.dy],
    'facing': facing,
    'view': view.toJson(),
    'parts': [for (final p in parts) p.toJson()],
  };
  factory Routine.decode(String text) {
    try {
      final j = jsonDecode(text) as Json;
      if (j['handling'] != 1 || (j['name'] as String).trim().isEmpty)
        throw const FormatException('Not a ball handling file');
      final list = j['parts'] as List;
      if (list.length > 200) throw const FormatException('Too many moves');
      final at = j['start'] as List?;
      final routine = Routine(
        j['name'],
        [for (final p in list) Part.parse(p)],
        note: j['note'] ?? '',
        start: at == null
            ? null
            : Offset(
                (at[0] as num).toDouble().clamp(.3, 14.7),
                (at[1] as num).toDouble().clamp(.3, 27.7),
              ),
        facing: number(j, 'facing', -360, 360),
      );
      if (!Exercise.validId(j['id']))
        throw const FormatException('Invalid identifier');
      return routine
        ..id = j['id']
        ..view = Orbit.parse(j['view']);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Incomplete ball handling file');
    }
  }
  Routine copy() => Routine.decode(jsonEncode(this))..id = uid();

  /// Changes a simple setting. Dribbles and distance depend on each other.
  static void tune(Part p, String key, double value) {
    p.set[key] = value;
    final count = p.kind.option('count'), far = p.kind.option('distance');
    if (count == null || far == null || far.normal == 0) return;
    final each = far.normal / count.normal;
    if (key == 'count') {
      p.set['distance'] = (each * value).clamp(far.low, far.high);
    } else if (key == 'distance') {
      p.set['count'] = (value / each).roundToDouble().clamp(1, count.high);
    }
  }

  /// Puts a new move where it makes sense and returns its place.
  int insert(int after, Part p) {
    bool ends(Part p) => p.kind.finishes || p.skill == 'pass';
    if (ends(p)) {
      if (parts.isNotEmpty && ends(parts.last)) parts.removeLast();
      parts.add(p);
      return parts.length - 1;
    }
    var at = parts.isEmpty ? 0 : after + 1;
    if (parts.isNotEmpty && ends(parts.last)) at = min(at, parts.length - 1);
    parts.insert(at, p);
    return at;
  }

  void restore(Routine o) {
    name = o.name;
    note = o.note;
    parts = o.parts;
    start = o.start;
    facing = o.facing;
  }
}

/// The ball at one moment: in the hands, on the floor or at the rim.
class Node {
  double t;
  final String kind;
  Vector3 at;

  /// From the centre of the ball to each palm that touches it.
  final List<Vector3?> palms;
  final String? beat;

  /// Reach as far as the arm allows, instead of following the body's height.
  Node(this.t, this.kind, this.at, this.palms, [this.beat]);
  bool get held => kind == 'hold';
}

/// One landing of a foot. [at] is seen from the body at [ref].
class Fall {
  double t;
  final int foot;
  double ref;
  Offset at;
  double yaw;
  double? swing;

  /// Height of the swinging foot, and whether the body is in the air.
  final double rise;
  final bool jump, pivot;
  double lift = double.infinity;
  Offset spot = Offset.zero;
  double angle = 0;
  Fall(
    this.foot,
    this.t,
    this.at, {
    this.yaw = 0,
    double? ref,
    this.swing,
    this.rise = .07,
    this.jump = false,
    this.pivot = false,
  }) : ref = ref ?? t;
}

/// A move as it would be done with the ball in the right hand, in its own
/// time. The foot opposite the ball has just landed when it starts, and the
/// foot opposite the ball has just landed when it ends.
class Take {
  double seconds;

  /// How far it travels, and the speeds it would like to start and end with.
  double distance, across, enter, leave;

  /// The change of direction, in degrees to the right, and when it happens.
  double turn, turnFrom, turnTo;

  /// Speed over time on top of the entry and exit speeds. Null cruises.
  List<(double, double)>? shape;
  final falls = <Fall>[];
  final ball = <Node>[];
  final tracks = <String, List<(double, double)>>{};
  final jumps = <(double, double)>[];
  final marks = <(double, String)>[];
  bool switches = false, holds = false, shoots = false;

  /// Where the rim should be at the release, seen from the body.
  Offset? rim;
  double rimAt = 0, approach = 0;

  /// The mark a turning body circles.
  Offset? orbit;
  Take(
    this.seconds, {
    this.distance = 0,
    this.across = 0,
    double? enter,
    double? leave,
    this.turn = 0,
    this.turnFrom = .2,
    this.turnTo = .9,
  }) : enter = enter ?? distance / seconds,
       leave = leave ?? distance / seconds;
  void hold(
    double t,
    double x,
    double y,
    double z, {
    Vector3? palm,
    Vector3? other,
    String? beat,
  }) => ball.add(
    Node(t, 'hold', Vector3(x, y, z), [
      other?.normalized(),
      palm?.normalized(),
    ], beat),
  );
  void bounce(double t, double x, double z) => ball.add(
    Node(t, 'bounce', Vector3(x, ballSize, z), const [null, null], 'Bounce'),
  );
  void step(
    int foot,
    double t,
    double x,
    double z, {
    double yaw = 0,
    double? ref,
    double? swing,
    double rise = .07,
    bool jump = false,
    bool pivot = false,
  }) => falls.add(
    Fall(
      foot,
      t,
      Offset(x, z),
      yaw: yaw,
      ref: ref,
      swing: swing,
      rise: rise,
      jump: jump,
      pivot: pivot,
    ),
  );
  void track(String name, List<(double, double)> keys) => tracks[name] = keys;

  /// The key moments a coach can open.
  List<(double, String)> get beats {
    final list = [
      (0.0, 'Start'),
      ...marks,
      for (final n in ball)
        if (n.beat != null) (n.t, n.beat!),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return list;
  }

  void warp(double Function(double) f) {
    for (final n in ball) {
      n.t = f(n.t);
    }
    for (final s in falls) {
      final swing = s.swing;
      if (swing != null) s.swing = f(s.t) - f(s.t - swing);
      s.ref = f(s.ref);
      s.t = f(s.t);
    }
    for (final (i, j) in jumps.indexed) {
      // A jump keeps its height: only what comes before and after stretches.
      jumps[i] = (f(j.$1), f(j.$2));
    }
    for (final (i, m) in marks.indexed) {
      marks[i] = (f(m.$1), m.$2);
    }
    tracks.updateAll((_, k) => [for (final (t, v) in k) (f(t), v)]);
    shape = shape == null ? null : [for (final (t, v) in shape!) (f(t), v)];
    rimAt = f(rimAt);
    turnFrom = f(turnFrom * seconds) / f(seconds);
    turnTo = f(turnTo * seconds) / f(seconds);
    seconds = f(seconds);
  }
}

/// What one move receives from the last one.
class Entry {
  /// 1 when the ball is in the right hand, -1 in the left.
  final double sign;
  final bool held, moving;
  final double low;
  const Entry(this.sign, this.held, this.moving, this.low);
}

/// A move, or a link the app added, placed in the sequence.
class Phase {
  final int index;
  final String title;
  final bool link;
  final Take take;
  final double start, sign;
  Phase(this.index, this.title, this.link, this.take, this.start, this.sign);
  double get end => start + take.seconds;
}

class Trouble {
  final int index;
  final String text, fix;
  const Trouble(this.index, this.text, this.fix);
}

/// The sequence acted out: one continuous movement from start to end.
class Motion {
  final Routine routine;
  final clips = <Phase>[];
  final troubles = <Trouble>[];
  final _falls = [<Fall>[], <Fall>[]];
  final _nodes = <Node>[];
  final _tracks = <String, List<(double, double)>>{};
  final _jumps = <(double, double)>[];
  final _speeds = <(double, double)>[];
  List<double> _x = [], _z = [], _h = [];
  // Hand edits as (start, peak, end, value) per actual body part.
  final _offsets = <String, List<(double, double, double, List<double>)>>{};

  /// How far a foot really went, by move, key moment and body part.
  final reached = <(int, int, String), List<double>>{};
  double total = 0;
  BasketHit? hit;
  Offset begin = Offset.zero;
  double heading = 0;

  Motion(this.routine) {
    _arrange();
    _travel();
    _lines();
    _stand();
    _change();
    _level();
    _avoid();
    _clearFloor();
  }

  Phase? clip(int index) =>
      clips.where((c) => c.index == index && !c.link).firstOrNull;
  int at(double t) {
    for (final c in clips) {
      if (t < c.end - 1e-6) return c.index;
    }
    return clips.isEmpty ? 0 : clips.last.index;
  }

  /// The key moments of a move, in seconds of the whole sequence.
  List<(double, String)> beats(int index) {
    final c = clip(index);
    return [
      if (c != null)
        for (final (t, name) in c.take.beats) (c.start + t, name),
    ];
  }

  // Lines up the moves. Hand, feet, direction and speed carry over.
  void _arrange() {
    var sign = 1.0, held = false, used = false, over = false, time = 0.0;
    // Before the first move is chosen the player waits with the ball.
    final parts = routine.parts.isEmpty ? [Part('dribble')] : routine.parts;
    final first = parts.first;
    if (first.get('hand') != 0) sign = first.get('hand');
    held = first.kind.needsHold;
    void add(int index, String title, bool link, Take take) {
      clips.add(Phase(index, title, link, take, time, sign));
      time += take.seconds;
      if (take.switches) sign = -sign;
      if (take.shoots) over = true;
      if (take.holds != held) {
        if (take.holds) used = true;
        held = take.holds;
      }
    }

    bool travels(int i) =>
        i >= 0 && i < parts.length && parts[i].kind.travels(parts[i]);
    for (final (i, p) in parts.indexed) {
      final kind = p.kind;
      if (over) {
        troubles.add(
          Trouble(
            i,
            'The ball is already gone. Put the finish at the end.',
            'Move it to the end',
          ),
        );
        break;
      }
      final hand = p.get('hand');
      Entry entry() =>
          Entry(sign, held, travels(i - 1) || travels(i + 1), p.get('height'));
      if (!held && kind.needsHold) {
        add(i, 'Pick up the ball', true, pickUp(entry()));
      }
      if (held && !kind.needsHold && !kind.fromHold) {
        if (used) {
          troubles.add(
            Trouble(
              i,
              'Double dribble. After picking up the ball, pass, shoot or pivot.',
              'Keep dribbling instead',
            ),
          );
          break;
        }
        if (hand != 0) sign = hand;
        add(i, 'Start the dribble', true, putDown(entry()));
      } else if (!held && hand != 0 && hand != sign && !kind.finishes) {
        add(i, 'Change hands', true, changeHands(entry()));
      }
      final take = kind.build(p, entry());
      final speed = p.set['tempo'] ?? 1;
      if (speed != 1) take.warp((t) => t / speed);
      _slow(take, p);
      if (kind.finishes) _aim(i, take, time, entry(), add);
      add(i, p.name.isEmpty ? kind.name : p.name, false, take);
    }
    if (!over && !held && clips.isNotEmpty && clips.last.take.leave > .8) {
      add(
        clips.last.index,
        'Slow down',
        true,
        skills['stop']!.build(Part('stop'), Entry(sign, false, true, 0)),
      );
    }
    total = time;
  }

  // Timing changes stretch what comes before each key moment.
  void _slow(Take take, Part p) {
    if (p.pace.isEmpty) return;
    final from = <double>[0], to = <double>[0];
    for (final (i, b) in take.beats.indexed) {
      if (b.$1 <= from.last) continue;
      to.add(to.last + (b.$1 - from.last) * (p.pace[i] ?? 1));
      from.add(b.$1);
    }
    take.warp((t) {
      for (int i = 1; i < from.length; i++) {
        if (t <= from[i])
          return to[i - 1] +
              (t - from[i - 1]) * (to[i] - to[i - 1]) / (from[i] - from[i - 1]);
      }
      return to.last + t - from.last;
    });
  }

  // Runs to where the finish starts, when the coach chose the start.
  void _aim(
    int index,
    Take take,
    double time,
    Entry entry,
    void Function(int, String, bool, Take) add,
  ) {
    final goal = take.rim;
    if (goal == null || routine.start == null) return;
    total = time;
    _travel();
    final (at, h) = _x.isEmpty
        ? (routine.start!, routine.facing * degree)
        : (Offset(_x.last, _z.last), _h.last);
    // Where the body has to be when the ball leaves, seen from the basket.
    final reach = _advance(take, take.rimAt);
    final s = entry.sign;
    final toRim = rimSpot - at;
    final need = goal + reach;
    final away = toRim.distance;
    final travel = away - need.distance;
    final bearing = atan2(toRim.dx, -toRim.dy);
    final offset = atan2(need.dx * s, need.dy);
    final angle = wrap(bearing - offset - h);
    final dribbling = !entry.held;
    if (travel < -.35 || !dribbling && travel > .35 && !take.shoots) {
      troubles.add(
        Trouble(
          index,
          'Too close to the basket for this finish. Start farther away or shorten the path.',
          'Fit the path to the finish',
        ),
      );
    } else if (angle.abs() > 115 * degree) {
      troubles.add(
        Trouble(
          index,
          'The path leads away from the basket.',
          'Fit the path to the finish',
        ),
      );
    }
    if (dribbling && travel > .5) {
      add(
        index,
        'Drive to the basket',
        true,
        drive(entry, travel, angle / degree * s),
      );
    } else if (angle.abs() > .02 && angle.abs() <= 115 * degree) {
      take
        ..turn = angle / degree * s
        ..turnFrom = 0
        ..turnTo = .3;
    }
  }

  /// How far the body has come [t] seconds into a take that goes straight.
  Offset _advance(Take take, double t) {
    final v = _profile(take, take.enter, take.leave);
    double z = 0;
    const dt = 1 / _grid;
    for (double k = 0; k < t; k += dt) {
      z += v(k) * dt;
    }
    return Offset(take.across * smooth((t / take.seconds - .2) / .7), z);
  }

  double Function(double) _profile(Take k, double a, double b) {
    final d = k.seconds, ramp = min(.42, d * .45);
    double base(double t) =>
        a * (1 - smooth(t / ramp)) + b * smooth((t - d + ramp) / ramp);
    double shape(double t) => k.shape != null
        ? curve(k.shape!, t)
        : smooth(t / ramp) * (1 - smooth((t - d + ramp) / ramp));
    double area = 0, own = 0;
    const n = 64;
    for (int i = 0; i < n; i++) {
      final t = (i + .5) * d / n;
      area += shape(t) * d / n;
      own += base(t) * d / n;
    }
    final c = area.abs() < 1e-6 ? 0.0 : (k.distance - own) / area;
    return (t) => base(t) + c * shape(t);
  }

  // The body's path over the floor, sampled finely.
  void _travel() {
    final xs = <double>[], zs = <double>[], hs = <double>[];
    double join(int i) {
      if (i < 0 || i >= clips.length - 1) {
        final c = i < 0 ? clips.firstOrNull : clips.lastOrNull;
        return i < 0 ? 0 : (c?.take.leave ?? 0);
      }
      final a = clips[i].take.leave, b = clips[i + 1].take.enter;
      return a * b <= 0 ? 0 : (a.abs() < b.abs() ? a : b);
    }

    double x = 0, z = 0, h = 0;
    const dt = 1 / _grid;
    int n = 0;
    _speeds.clear();
    for (final (i, c) in clips.indexed) {
      final k = c.take, v = _profile(k, join(i - 1), join(i));
      final from = h;
      final pin = k.orbit == null
          ? null
          : Offset(x, z) + _spun(Offset(k.orbit!.dx * c.sign, -k.orbit!.dy), h);
      while (n * dt < c.end) {
        final t = n * dt - c.start, u = t / k.seconds;
        h =
            from +
            k.turn *
                degree *
                c.sign *
                smooth((u - k.turnFrom) / max(.01, k.turnTo - k.turnFrom));
        if (k.orbit case final o?) {
          final mark = Offset(o.dx * c.sign, -o.dy);
          final now = pin! - _spun(mark, h);
          x = now.dx;
          z = now.dy;
        }
        xs.add(x);
        zs.add(z);
        hs.add(h);
        if (k.orbit != null) {
          n++;
          continue;
        }
        final w = ((u - .2) / .7).clamp(0.0, 1.0);
        final side = k.across * c.sign * 6 * w * (1 - w) / .7 / k.seconds;
        final speed = v(t);
        x += (sin(h) * speed + cos(h) * side) * dt;
        z += (-cos(h) * speed + sin(h) * side) * dt;
        n++;
      }
      h = from + k.turn * degree * c.sign;
    }
    // Turn and move the whole path to its place on the court.
    final last = clips.lastOrNull;
    var by = routine.facing * degree, to = routine.start ?? Offset.zero;
    if (routine.start == null) {
      if (last?.take.rim case final rim? when xs.isNotEmpty) {
        final t = last!.start + last.take.rimAt;
        final i = min(xs.length - 1, (t * _grid).round());
        // Turn the approach only as far as the lines of the court ask for.
        var least = double.infinity;
        for (final turn in const [
          0,
          8,
          -8,
          16,
          -16,
          24,
          -24,
          32,
          -32,
          42,
          56,
        ]) {
          final want = (last.take.approach + turn) * degree * last.sign;
          final f = frontOf(want), r = rightOf(want);
          final body =
              rimSpot -
              Offset(
                f.x * rim.dy + r.x * rim.dx * last.sign,
                f.z * rim.dy + r.z * rim.dx * last.sign,
              );
          final angle = want - hs[i];
          final place = body - _spun(Offset(xs[i], zs[i]), angle);
          var out = 0.0;
          for (int k = 0; k < i; k += 24) {
            out = max(out, outside(_spun(Offset(xs[k], zs[k]), angle) + place));
          }
          if (out < least - .01) {
            least = out;
            by = angle;
            to = place;
          }
          if (least == 0) break;
        }
      } else {
        // Without a finish, centre the movement in front of the basket.
        by = 0;
        var box = (0.0, 0.0, 0.0, 0.0);
        for (int i = 0; i < xs.length; i++) {
          box = (
            min(box.$1, xs[i]),
            max(box.$2, xs[i]),
            min(box.$3, zs[i]),
            max(box.$4, zs[i]),
          );
        }
        to = Offset(
          7.5 - (box.$1 + box.$2) / 2,
          max(4.2 - box.$3, 7.4 - (box.$3 + box.$4) / 2),
        );
      }
    }
    for (int i = 0; i < xs.length; i++) {
      final p = _spun(Offset(xs[i], zs[i]), by) + to;
      xs[i] = p.dx;
      zs[i] = p.dy;
      hs[i] += by;
    }
    begin = to;
    heading = by;
    _x = xs;
    _z = zs;
    _h = hs;
  }

  /// How far a point is outside the lines, with room for the body.
  static double outside(Offset p) =>
      [0.0, .3 - p.dx, p.dx - 14.7, .2 - p.dy, p.dy - 27.8].reduce(max);

  void _lines() {
    for (final c in clips) {
      if (c.take.shoots) continue;
      for (double t = c.start; t < c.end; t += .1) {
        if (outside(root(t)) < .3) continue;
        troubles.add(
          Trouble(
            c.index,
            'The path leaves the court.',
            'Bring it back onto the court',
          ),
        );
        return;
      }
    }
  }

  static Offset _spun(Offset p, double a) =>
      Offset(p.dx * cos(a) - p.dy * sin(a), p.dx * sin(a) + p.dy * cos(a));

  double _sample(List<double> k, double t) {
    if (k.isEmpty) return 0;
    final p = (t * _grid).clamp(0.0, k.length - 1.0), i = p.floor();
    return _mix(k[i], k[min(i + 1, k.length - 1)], p - i);
  }

  Offset root(double t) => Offset(_sample(_x, t), _sample(_z, t));
  double course(double t) => _sample(_h, t);
  double _track(String k, double t) => curve(_tracks[k] ?? const [], t);
  double facing(double t) => course(t) + _track('face', t) * degree;
  Offset _velocity(double t, [double w = .05]) {
    final a = max(0.0, t - w), b = min(total, t + w);
    return b <= a ? Offset.zero : (root(b) - root(a)) / (b - a);
  }

  static const _mirrored = {'face', 'twist', 'side', 'head', 'swayX'};
  // Places everything the moves describe on the shared clock.
  void _stand() {
    var spun = 0.0;
    for (final (n, c) in clips.indexed) {
      final k = c.take, s = c.sign;
      for (final name in trackNames) {
        var keys = k.tracks[name] ?? [(0.0, 0.0), (k.seconds, 0.0)];
        // Something steady is reached soon and kept until near the end.
        if (keys.length == 2 &&
            keys.first.$2 == keys.last.$2 &&
            k.seconds > .62) {
          final v = keys.first.$2;
          keys = [(0, v), (.28, v), (k.seconds - .28, v), (k.seconds, v)];
        }
        final list = _tracks[name] ??= [];
        final flip = _mirrored.contains(name) ? s : 1.0;
        final plus = name == 'face' ? spun : 0.0;
        for (final (t, v) in keys) {
          final at = c.start + t, value = v * flip + plus;
          if (list.isNotEmpty && at - list.last.$1 < .02) {
            // Two moves meet: share the value, halfway.
            final (_, old) = list.removeLast();
            list.add((at, (old + value) / 2));
          } else {
            list.add((at, value));
          }
        }
      }
      if (k.tracks['face'] case final f?) {
        final turns = (f.last.$2 / 360).truncate() * 360.0;
        spun += turns * s;
      }
      for (final j in k.jumps) {
        _jumps.add((c.start + j.$1, c.start + j.$2));
      }
      for (final node in k.ball) {
        final t = c.start + node.t;
        final at = Vector3(node.at.x * s, node.at.y, node.at.z);
        Vector3? flip(Vector3? v) =>
            v == null ? null : Vector3(v.x * s, v.y, v.z);
        final palms = s > 0
            ? [flip(node.palms[0]), flip(node.palms[1])]
            : [flip(node.palms[1]), flip(node.palms[0])];
        final moved = Node(t, node.kind, at, palms, node.beat);
        final last = _nodes.lastOrNull;
        if (last != null && last.held && moved.held && t - last.t < .03) {
          _nodes.removeLast();
          // The hands of the later move take over at the same place.
          _nodes.add(
            Node(t, 'hold', (last.at + at) * .5, [
              last.palms[0] ?? palms[0],
              last.palms[1] ?? palms[1],
            ], node.beat ?? last.beat),
          );
        } else {
          _nodes.add(moved);
        }
      }
      for (final f in k.falls) {
        final foot = s > 0 ? f.foot : 1 - f.foot, t = c.start + f.t;
        final fall = Fall(
          foot,
          t,
          Offset(f.at.dx * s, f.at.dy),
          yaw: f.yaw * s,
          ref: c.start + f.ref,
          swing: f.swing,
          rise: f.rise,
          jump: f.jump,
          pivot: f.pivot,
        );
        final list = _falls[foot];
        // A move can ask for a better place for the step it starts from.
        while (list.isNotEmpty && !f.pivot && t - list.last.t < .2) {
          list.removeLast();
        }
        list.add(fall);
      }
      if (n == 0) {
        for (int foot = 0; foot < 2; foot++) {
          if (_falls[foot].isEmpty || _falls[foot].first.t > .02) {
            _falls[foot].insert(
              0,
              Fall(foot, -1, Offset(foot == 0 ? -.19 : .19, -.02), ref: 0)
                ..yaw = (foot == 0 ? -8 : 8),
            );
          } else {
            _falls[foot].first.t = -1;
          }
        }
      }
    }
    for (final list in _falls) {
      for (final (i, f) in list.indexed) {
        final p = root(f.ref), h = course(f.ref);
        final r = rightOf(h), a = frontOf(h);
        f.spot =
            p +
            Offset(
              r.x * f.at.dx + a.x * f.at.dy,
              r.z * f.at.dx + a.z * f.at.dy,
            );
        // No step reaches farther than a leg can carry the body.
        if (f.t > 0) {
          final body = root(f.t), out = f.spot - body;
          if (out.distance > .7) f.spot = body + out * (.7 / out.distance);
        }
        f.angle = h + f.yaw * degree;
        if (i > 0) {
          // A pivot turns on its mark.
          if (f.pivot) f.spot = list[i - 1].spot;
          final gap = f.t - list[i - 1].t;
          final swing = min(f.swing ?? min(.42, gap * .62), gap - .07);
          list[i - 1].lift = f.t - max(.09, swing);
          // At speed a foot leaves the floor once the body is well past it.
          final last = list[i - 1];
          while (!f.pivot &&
              !f.jump &&
              last.lift > max(0, last.t) + .06 &&
              (last.spot - root(last.lift)).distance > .66) {
            last.lift -= .01;
          }
        }
      }
    }
  }

  // Applies what the coach moved by hand.
  void _change() {
    for (final c in clips) {
      if (c.link || routine.parts.isEmpty) continue;
      final part = routine.parts[c.index], s = c.sign, beats = c.take.beats;
      final edits = [
        for (final e in part.edits.entries)
          for (final v in e.value.entries) (e.key, v.key, v.value),
      ];
      // The feet first: the hips can only go where the legs still reach.
      for (final (b, name, v) in [
        ...edits.where((e) => e.$2.startsWith('foot')),
        ...edits.where((e) => !e.$2.startsWith('foot')),
      ]) {
        if (b >= beats.length) continue;
        final t = c.start + beats[b].$1;
        final from = b == 0 ? t - .24 : c.start + beats[b - 1].$1;
        final to = b == beats.length - 1 ? t + .24 : c.start + beats[b + 1].$1;
        {
          final last = name.codeUnitAt(name.length - 1) - 48;
          final paired = last == 0 || last == 1;
          final stem = paired ? name.substring(0, name.length - 1) : name;
          final side = !paired
              ? 0
              : s > 0
              ? last
              : 1 - last;
          final h = facing(t), r = rightOf(h), a = frontOf(h);
          final floor = Offset(
            r.x * v[0] * s + a.x * v[2],
            r.z * v[0] * s + a.z * v[2],
          );
          if (stem == 'foot') {
            final list = _falls[side];
            var i = list.lastIndexWhere((f) => f.t <= t + .02);
            if (i < 0) i = 0;
            var free = t > list[i].lift + .02 && i + 1 < list.length;
            final leaves = list[i].lift;
            if (free) i++;
            // A turning foot stays on its mark, so the mark itself moves.
            while (i > 0 && list[i].pivot) {
              free = false;
              i--;
            }
            final f = list[i], old = f.spot;
            f
              ..spot += floor
              ..angle += v[3] * degree * s;
            // Never farther than a leg can reach while the foot stands there.
            double far(Offset spot) {
              final a = max(0.0, f.t), z = max(a, min(total, f.lift));
              return [
                for (int k = 0; k <= 6; k++)
                  (spot - root(_mix(a, z, k / 6))).distance,
              ].reduce(max);
            }

            final most = max(.62, far(old)), goal = f.spot - old;
            for (int k = 19; k >= 0 && far(f.spot) > most + 1e-6; k--) {
              f.spot = old + goal * (k / 20);
            }
            for (int k = i + 1; k < list.length && list[k].pivot; k++) {
              list[k].spot = f.spot;
            }
            final moved = f.spot - old;
            reached[(c.index, b, name)] = [
              (moved.dx * r.x + moved.dy * r.z) * s,
              v[1],
              moved.dx * a.x + moved.dy * a.z,
              v[3],
            ];
            if (!free) continue;
            // A foot in the air is only partly on its way to the new spot.
            final u = ((t - leaves) / (f.t - leaves)).clamp(0.0, 1.0);
            final w = f.jump ? _mix(u, smooth(u), .3) : smooth(u);
            final room = smooth(min(t - leaves, f.t - t) / .06);
            (_offsets['foot$side'] ??= []).add((
              leaves,
              t,
              f.t,
              [
                moved.dx * (1 - w) * room,
                v[1] * room,
                moved.dy * (1 - w) * room,
                0,
              ],
            ));
            continue;
          }
          final node = _nodes.where((n) => (n.t - t).abs() < .015).firstOrNull;
          if (stem == 'bounce') {
            if (node != null && !node.held)
              node.at += Vector3(v[0] * s, 0, v[2]);
            continue;
          }
          // A hand that has the ball takes the ball along.
          if (node != null &&
              node.held &&
              (stem == 'ball' || stem == 'hand' && node.palms[side] != null)) {
            node.at += Vector3(v[0] * s, v[1], v[2]);
            continue;
          }
          final until = max(to, t + .08);
          var k = 1.0;
          if (stem == 'hips') {
            bool far() {
              for (int i = 0; i <= 12; i++) {
                final at = _mix(max(0, from), min(total, until), i / 12);
                final w = at < t
                    ? smooth((at - from) / (t - from))
                    : smooth((until - at) / (until - t));
                final body = root(at);
                for (int foot = 0; foot < 2; foot++) {
                  final f = this.foot(foot, at);
                  if (!f.planted) continue;
                  final off = Offset(f.sole.x, f.sole.z) - body;
                  final now = off.distance;
                  if ((off - floor * (w * k)).distance > max(.62, now))
                    return true;
                }
              }
              return false;
            }

            while (k > 0 && far()) {
              k = max(0, k - .1);
            }
          }
          (_offsets['$stem${paired ? side : ''}'] ??= []).add((
            from,
            t,
            until,
            [
              v[0] * s * k,
              v[1] * (stem == 'shoulders' ? s : 1),
              v[2] * k,
              v[3] * (stem == 'elbow' ? 1 : s),
            ],
          ));
        }
      }
    }
  }

  List<double>? _offset(String part, double t) {
    final list = _offsets[part];
    if (list == null) return null;
    final sum = [0.0, 0.0, 0.0, 0.0];
    var any = false;
    for (final (a, m, b, v) in list) {
      if (t <= a || t >= b) continue;
      any = true;
      final w = t < m ? smooth((t - a) / (m - a)) : smooth((b - t) / (b - m));
      for (int i = 0; i < 4; i++) {
        sum[i] += v[i] * w;
      }
    }
    return any ? sum : null;
  }

  // World positions and speeds at which the ball changes between hand and air.
  List<Vector3> _place = [], _in = [], _out = [];
  void _solve() {
    _place = [];
    _in = [];
    _out = [];
    for (final n in _nodes) {
      if (n.kind == 'bounce') {
        final p = root(n.t), h = facing(n.t);
        final w =
            Vector3(p.dx, 0, p.dy) + rightOf(h) * n.at.x + frontOf(h) * n.at.z;
        _place.add(w..y = ballSize);
      } else if (n.held) {
        _place.add(_reach(n.at, n.palms, n.t));
      } else {
        _place.add(
          n.kind == 'rim'
              ? Vector3(rimSpot.dx, rimHeight, rimSpot.dy)
              : n.kind == 'board'
              ? Vector3(rimSpot.dx + n.at.x, n.at.y, rimSpot.dy - .255)
              : _world(n.at, n.t),
        );
      }
    }
    // Speeds in the body's own space, so that a carried ball moves with it.
    for (int i = 0; i < _nodes.length; i++) {
      final n = _nodes[i];
      Vector3 near(int k) => _local(_place[k], _nodes[k].t);
      Vector3 rest() {
        if (i == 0 ||
            i == _nodes.length - 1 ||
            !_nodes[i - 1].held ||
            !_nodes[i + 1].held)
          return Vector3.zero();
        final a = near(i - 1), b = near(i), c = near(i + 1);
        final h0 = n.t - _nodes[i - 1].t, h1 = _nodes[i + 1].t - n.t;
        final v = Vector3.zero();
        for (int k = 0; k < 3; k++) {
          final d0 = (b[k] - a[k]) / h0, d1 = (c[k] - b[k]) / h1;
          v[k] = d0 * d1 <= 0 ? 0 : 2 * d0 * d1 / (d0 + d1);
        }
        return v;
      }

      Vector3 flying(int from, double t, double e) {
        final a = _local(_flight(from, t), t);
        final b = _local(_flight(from, t + e), t + e);
        return (b - a) / e;
      }

      if (!n.held) {
        _in.add(Vector3.zero());
        _out.add(Vector3.zero());
        continue;
      }
      final leaves = i + 1 < _nodes.length && !_nodes[i + 1].held;
      final comes = i > 0 && !_nodes[i - 1].held;
      final v = leaves
          ? flying(i, n.t, .002)
          : comes
          ? flying(i - 1, n.t, -.002)
          : rest();
      _in.add(v);
      _out.add(v);
    }
    final rim = _nodes.indexWhere((n) => n.kind == 'rim');
    if (rim > 0) {
      final from = _place[rim - 1], to = _place[rim];
      hit = (
        time: _nodes[rim].t,
        rim: rimSpot,
        direction: Offset(to.x - from.x, to.z - from.z).direction,
      );
    }
  }

  Vector3 _world(Vector3 p, double t) {
    final o = root(t), h = facing(t);
    return Vector3(o.dx, p.y, o.dy) + rightOf(h) * p.x + frontOf(h) * p.z;
  }

  Vector3 _local(Vector3 p, double t) {
    final o = root(t), h = facing(t);
    final d = Vector3(p.x - o.dx, 0, p.z - o.dy);
    return Vector3(d.dot(rightOf(h)), p.y, d.dot(frontOf(h)));
  }

  // Keeps a carried ball where the arm can really hold it.
  Vector3 _reach(Vector3 at, List<Vector3?> palms, double t) {
    final body = _body(t), h = facing(t);
    final ball = _world(at, t)..y += _rise(t);
    for (int pass = 0; pass < 3; pass++) {
      for (int side = 0; side < 2; side++) {
        final palm = palms[side];
        if (palm == null) continue;
        final hand = ball + _turned(palm, h) * _palm;
        final arm = hand - body.shoulder[side];
        if (arm.length > .598) ball.sub(arm * (1 - .598 / arm.length));
      }
    }
    if (ball.y < ballSize) ball.y = ballSize;
    return ball;
  }

  static Vector3 _turned(Vector3 v, double h) =>
      rightOf(h) * v.x + frontOf(h) * v.z + Vector3(0, v.y, 0);

  // Free flight from one node to the next, under real gravity.
  Vector3 _flight(int i, double t) {
    final a = _nodes[i], b = _nodes[i + 1], d = b.t - a.t;
    final p = _place[i], q = _place[i + 1], u = (t - a.t) / d;
    return _blend(p, q, u)
      ..y = _mix(p.y, q.y, u) + .5 * gravity * d * d * u * (1 - u);
  }

  int _node(double t) {
    int lo = 0, hi = _nodes.length - 1;
    if (hi < 0 || t < _nodes.first.t) return -1;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      _nodes[mid].t <= t ? lo = mid : hi = mid - 1;
    }
    return lo;
  }

  Vector3? ball(double t) {
    final i = _node(t);
    if (i < 0) return _nodes.isEmpty ? null : _place.first;
    final n = _nodes[i];
    if (i == _nodes.length - 1) {
      if (n.held)
        return _reach(_local(_place[i], n.t)..y -= _rise(n.t), n.palms, t);
      return _drop(i, t - n.t);
    }
    final next = _nodes[i + 1];
    if (!n.held || !next.held) return _flight(i, t);
    final d = next.t - n.t, u = (t - n.t) / d;
    final a = _local(_place[i], n.t), b = _local(_place[i + 1], next.t);
    final p = Vector3.zero();
    for (int k = 0; k < 3; k++) {
      p[k] = _hermite(a[k], _out[i][k] * d, b[k], _in[i + 1][k] * d, u);
    }
    p.y -= _rise(t);
    return _reach(p, _palms(t), t);
  }

  // The loose ball bounces away from the player, not into them.
  Offset _roll = Offset.zero;
  void _clearFloor() {
    final last = _nodes.lastOrNull;
    if (last == null || last.held) return;
    var best = 0.0, pick = Offset.zero;
    for (final speed in [0.0, .35, .7, 1.05]) {
      for (int k = 0; k < (speed == 0 ? 1 : 8); k++) {
        _roll = Offset.fromDirection(k * pi / 4, speed);
        var near = 9.0;
        for (double t = last.t + .1; t <= total; t += .06) {
          final p = root(t), b = ball(t)!;
          near = min(near, (Offset(b.x, b.z) - p).distance);
        }
        if (near > best + .02) {
          best = near;
          pick = _roll;
        }
        if (best > .55) break;
      }
      if (best > .55) break;
    }
    _roll = pick;
  }

  // After the last contact the ball falls and settles.
  Vector3 _drop(int i, double dt) {
    final from = _place[i];
    var v = Vector3.zero();
    if (i > 0) {
      final d = _nodes[i].t - _nodes[i - 1].t;
      v = (_place[i] - _place[i - 1]) / d;
      v.y -= gravity * d / 2;
    }
    final net = _nodes[i].kind == 'rim';
    final slow = net ? .16 : .8;
    final p = Vector3(
      from.x + (v.x * slow + _roll.dx) * dt,
      0,
      from.z + (v.z * slow + _roll.dy) * dt,
    );
    var y = from.y, vy = net ? max(v.y, -3.2) : v.y, left = dt;
    for (int k = 0; k < 6; k++) {
      final land =
          (vy + sqrt(max(0.0, vy * vy + 2 * gravity * (y - ballSize)))) /
          gravity;
      if (left < land) {
        return p..y = y + vy * left - gravity * left * left / 2;
      }
      left -= land;
      vy = (gravity * land - vy) * .66;
      y = ballSize;
      if (vy < .4) break;
    }
    return p..y = ballSize;
  }

  List<Vector3?> _palms(double t) {
    final i = _node(t);
    if (i < 0) return _nodes.isEmpty ? [null, null] : _nodes.first.palms;
    if (!_nodes[i].held) return [null, null];
    if (i == _nodes.length - 1) return _nodes[i].palms;
    if (!_nodes[i + 1].held) return [null, null];
    final a = _nodes[i], b = _nodes[i + 1];
    final u = smooth((t - a.t) / (b.t - a.t));
    return [
      for (int s = 0; s < 2; s++)
        if (a.palms[s] case final x?)
          if (b.palms[s] case final y?) _blend(x, y, u).normalized() else null
        else
          null,
    ];
  }

  /// How high the body is off the ground in a jump.
  double _rise(double t) {
    for (final (a, b) in _jumps) {
      if (t > a && t < b) return gravity / 2 * (t - a) * (b - t);
    }
    return 0;
  }

  /// The legs load before a jump and give after it, so that the body never
  /// changes speed from one moment to the next.
  double _spring(double t) {
    double sum = 0;
    for (final (a, b) in _jumps) {
      final v = gravity * (b - a) / 2;
      for (final (gap, w) in [(a - t, .2), (t - b, .24)]) {
        if (gap < 0 || gap >= w) continue;
        final s = 1 - gap / w;
        sum += v * w * (s * s * s - s * s);
      }
    }
    return sum;
  }

  /// 0 to 1 while a foot carries weight.
  double _load(int side, double t) {
    final list = _falls[side];
    if (list.isEmpty) return 1;
    var i = list.lastIndexWhere((f) => f.t <= t);
    if (i < 0) i = 0;
    final f = list[i];
    return smooth((t - f.t + .03) / .1) * (1 - smooth((t - f.lift + .08) / .1));
  }

  /// The foot as it moves over the floor. Planted toes never slide.
  Foot foot(int side, double t) {
    final list = _falls[side];
    var i = list.lastIndexWhere((f) => f.t <= t);
    if (i < 0) i = 0;
    final f = list[i], next = i + 1 < list.length ? list[i + 1] : null;
    Vector3 toe(Offset p) => Vector3(p.dx, 0, p.dy);
    final far = next == null ? 0.0 : (next.spot - f.spot).distance;
    final brisk = smooth((far - .25) / .9);
    if (next == null || t <= f.lift) {
      final push = next == null
          ? 0.0
          : smooth((t - f.lift + .17) / .17) * (.2 + .36 * brisk);
      final landed = f.t < 0
          ? 0.0
          : (f.jump ? .34 : .1) * (1 - smooth((t - f.t) / .09));
      return Foot(toe(f.spot), f.angle, max(push, landed), true);
    }
    final d = next.t - f.lift, u = ((t - f.lift) / d).clamp(0.0, 1.0);
    // In a jump the feet travel with the body, on the ground they brake.
    final w = next.jump ? _mix(u, smooth(u), .3) : smooth(u);
    final angle =
        f.angle +
        (next.pivot ? next.angle - f.angle : wrap(next.angle - f.angle)) * w;
    if (next.pivot) {
      return Foot(toe(f.spot), angle, .16 + .2 * sin(pi * u), true);
    }
    final peak = next.rise + (next.jump ? 0 : .07 * brisk);
    final arc = pow(sin(pi * pow(u, .82)), 1.2).toDouble();
    final from = .2 + .36 * brisk;
    final pitch = next.jump
        ? _mix(from, .34, smooth(u)) + .3 * sin(pi * u)
        : from * (1 - smooth(u / .8)) +
              (.12 + .8 * brisk) * sin(pi * pow(u, .7)) * (1 - u) +
              .1 * smooth(u);
    final by = _offset('foot$side', t) ?? const [0.0, 0.0, 0.0, 0.0];
    return Foot(
      toe(Offset.lerp(f.spot, next.spot, w)! + Offset(by[0], by[2]))
        ..y = max(0, peak * arc + by[1]) + _rise(t),
      angle,
      pitch,
      false,
    );
  }

  /// Everything but the arms. It never depends on the ball.
  Pose _body(double t, {bool level = false}) {
    final p = Pose(), at = root(t);
    final course = this.course(t), face = facing(t);
    p.yaw = face;
    final front = frontOf(face), right = rightOf(face);
    final v = _velocity(t);
    final a = (_velocity(t + .09, .08) - _velocity(t - .09, .08)) / .18;
    final speed = v.distance, run = smooth((speed - .5) / 1.6);
    final feet = [foot(0, t), foot(1, t)];
    final up = Vector3(0, 1, 0);
    double along(Foot f) =>
        (f.sole.x - at.dx) * front.x + (f.sole.z - at.dy) * front.z;
    final stride = ((along(feet[1]) - along(feet[0])) / .85).clamp(-1.0, 1.0);
    final hipsBy = _offset('hips', t), chestBy = _offset('chest', t);
    final turnBy = _offset('shoulders', t), headBy = _offset('head', t);
    final air = _rise(t);
    final l0 = _load(0, t), l1 = _load(1, t);
    final crouch = .03 + _track('crouch', t) - (hipsBy?[1] ?? 0) + .03 * run;
    // Over the standing leg the hips rise, between steps they sink.
    final settle = .03 * run * (1 - (l0 - l1).abs());
    final sway = level ? (l1 - l0) * _mix(.05, .024, run) : _sample(_sways, t);
    final middle =
        Vector3(at.dx, 0, at.dy) +
        right * (sway + _track('swayX', t) + (hipsBy?[0] ?? 0)) +
        front *
            (_track('swayZ', t) -
                .3 * max(0, crouch - .05) +
                (hipsBy?[2] ?? 0));
    final joint = [
      for (final s in [-.1, .1]) middle + right * s,
    ];
    double height = .955 - crouch.clamp(-.02, .46) - settle + air;
    if (level) {
      // How high the hips could be with both legs still on their feet.
      for (int side = 0; side < 2; side++) {
        final f = feet[side],
            flat = f.sole - joint[side]
              ..y = 0;
        final steep = Foot(f.sole, f.yaw, max(f.pitch, .55), true).ankle;
        final d = (steep - joint[side])..y = 0;
        final low = min(
          height,
          steep.y + sqrt(max(.1, _leg * _leg - d.length2)),
        );
        height = _mix(height, low, f.planted ? 1 : _grounded(side, t));
        if (flat.length > .9) height = min(height, .8);
      }
      _height = height;
      _sway = sway;
      return p;
    }
    height = _sample(_hips, t);
    for (int side = 0; side < 2; side++) {
      var f = feet[side];
      joint[side].y = height;
      // The heel comes up before a leg would ever have to stretch.
      bool far(Foot f) => (joint[side] - f.ankle).length > _leg;
      if (far(f)) {
        double lo = f.pitch, hi = 1.2;
        for (int k = 0; k < 12; k++) {
          final mid = (lo + hi) / 2;
          far(Foot(f.sole, f.yaw, mid, f.planted)) ? lo = mid : hi = mid;
        }
        f = Foot(f.sole, f.yaw, hi, f.planted);
        if (far(f) && !f.planted) {
          // A free foot simply stays closer.
          final away = f.ankle - joint[side];
          f = Foot(
            f.sole - away * (1 - _leg / away.length),
            f.yaw,
            f.pitch,
            false,
          );
        }
      }
      feet[side] = f;
    }
    p.foot.addAll(feet);
    p.hips = middle..y = height;
    for (int side = 0; side < 2; side++) {
      final hip = p.hips + right * (side == 0 ? -.1 : .1);
      final f = feet[side], ankle = f.ankle, wanted = ankle.clone();
      final out = (_offset('knee$side', t)?[3] ?? 0) * degree;
      p.hip.add(hip);
      p.knee.add(
        bendJoint(
          hip,
          ankle,
          .45,
          .45,
          frontOf(
                face + .55 * sin(f.yaw - face) + (side == 0 ? -.1 : .1) + out,
              ) +
              Vector3(0, .12, 0),
        ),
      );
      f.sole.add(ankle - wanted);
    }
    // The body leans into its acceleration and forward with speed.
    final ahead = Offset(sin(course), -cos(course));
    final forward = v.dx * ahead.dx + v.dy * ahead.dy;
    final tilt = Offset(
      ahead.dx * (.05 * forward) + a.dx * .02,
      ahead.dy * (.05 * forward) + a.dy * .02,
    );
    final limit = min(1.0, .3 / max(.01, tilt.distance));
    final lean = _track('lean', t) + .85 * crouch + (chestBy?[2] ?? 0) * 1.9;
    final side = _track('side', t) + (chestBy?[0] ?? 0) * 1.9;
    p.spine =
        (up +
              Vector3(tilt.dx, 0, tilt.dy) * limit +
              front * lean +
              right * (side - .05 * (l1 - l0) * (1 - run)))
          ..normalize();
    p.lean = asin(p.spine.dot(front).clamp(-1, 1));
    p.neck = p.hips + p.spine * .53;
    p.chestYaw =
        face +
        _track('twist', t) * degree +
        .15 * stride * run +
        ((turnBy?[3] ?? 0) + (chestBy?[3] ?? 0)) * degree;
    p.headYaw =
        _mix(face, course, .5 * cos((face - course) / 2).abs()) +
        _track('head', t) * degree +
        (headBy?[3] ?? 0) * degree;
    final spun = wrap(_track('face', t) * degree).abs();
    p.headYaw +=
        wrap(_spot(t, p.chestYaw) - p.headYaw) * smooth((spun - 1.1) / .6);
    p.gaze = (.05 + _track('gaze', t) + (headBy?[1] ?? 0) * 2).clamp(-.5, .6);
    final across = rightOf(p.chestYaw);
    final drop = (turnBy?[1] ?? 0);
    for (int s = 0; s < 2; s++) {
      p.shoulder.add(
        p.neck -
            p.spine * (.06 + drop * (s == 0 ? -.5 : .5)) +
            across * (s == 0 ? -.2 : .2),
      );
    }
    _stride = stride;
    _run = run;
    return p;
  }

  static const _leg = .893;
  double _stride = 0, _run = 0, _height = 0, _sway = 0;
  List<double> _hips = [], _sways = [];

  /// How much a swinging foot is about to land or has only just left.
  double _grounded(int side, double t) {
    final list = _falls[side];
    final i = list.lastIndexWhere((f) => f.t <= t);
    if (i < 0 || i + 1 >= list.length) return 1;
    final u = (t - list[i].lift) / (list[i + 1].t - list[i].lift);
    // In a jump the legs hang freely until just before the landing.
    return list[i + 1].jump
        ? smooth((u - .9) / .1)
        : max(1 - smooth(u / .25), smooth((u - .55) / .4));
  }

  // The hips follow the lowest height the legs allow, without a jolt.
  void _level() {
    final raw = <double>[], side = <double>[];
    for (int i = 0; i <= (total * _grid).ceil(); i++) {
      if (i.isEven) {
        _body(i / _grid, level: true);
        raw.add(_height - _rise(i / _grid));
        side.add(_sway);
      }
    }
    if (raw.isEmpty) return;
    const w = 7;
    double at(List<double> l, int i) => l[i.clamp(0, l.length - 1)];
    final low = [
      for (int i = 0; i < raw.length; i++)
        [for (int k = -w; k <= w; k++) at(raw, i + k)].reduce(min),
    ];
    List<double> soft(List<double> l, int w, double Function(int) plus) => [
      for (int i = 0; i < l.length * 2; i++)
        () {
          double sum = 0, n = 0;
          for (int k = -w; k <= w; k++) {
            final c = 1 + cos(pi * k / (w + 1));
            sum += c * (at(l, i ~/ 2 + k) + at(l, (i + 1) ~/ 2 + k)) / 2;
            n += c;
          }
          return sum / n + plus(i);
        }(),
    ];
    _hips = soft(low, w, (i) => _rise(i / _grid) + _spring(i / _grid));
    _sways = soft(side, 15, (_) => 0);
  }

  // The ball gives way to the legs and the body, wherever it was put.
  void _avoid() {
    _solve();
    for (int pass = 0; pass < 10; pass++) {
      final push = List.generate(_nodes.length, (_) => Vector3.zero());
      var worst = 0.0;
      for (int i = 0; i < _nodes.length - 1; i++) {
        final a = _nodes[i], b = _nodes[i + 1];
        if (!a.held && a.kind != 'bounce' || !b.held && b.kind != 'bounce')
          continue;
        for (int k = 0; k <= 6; k++) {
          final u = k / 6, t = _mix(a.t, b.t - 1e-4, u);
          final at = ball(t)!, body = _body(t), away = Vector3.zero();
          void keep(Vector3 from, Vector3 to, double room) {
            final d = to - from;
            final v = ((at - from).dot(d) / d.length2).clamp(0.0, 1.0);
            final gap = at - (from + d * v);
            final short = room - gap.length;
            if (short <= 0) return;
            final flat = Vector3(gap.x, 0, gap.z);
            if (flat.length < .01) return;
            away.add(flat * (short / flat.length));
          }

          for (int s = 0; s < 2; s++) {
            keep(body.hip[s], body.knee[s], ballSize + .085);
            keep(body.knee[s], body.foot[s].ankle, ballSize + .068);
          }
          keep(body.hips, body.neck, ballSize + .145);
          if (away.length2 == 0) continue;
          worst = max(worst, away.length);
          final h = facing(t);
          final mine = Vector3(away.dot(rightOf(h)), 0, away.dot(frontOf(h)));
          for (final (n, w) in [(i, 1 - u), (i + 1, u)]) {
            final v = mine * w;
            if (v.length2 > push[n].length2) push[n].setFrom(v);
          }
        }
      }
      if (worst < .004) break;
      for (final (i, n) in _nodes.indexed) {
        n.at += push[i] * .8;
      }
      _solve();
    }
  }

  // A turning player keeps looking where they go for as long as they can.
  double _spot(double t, double chest) {
    final way = wrap(course(t) - chest);
    return chest +
        (way.abs() < pi * .75
            ? way.clamp(-1.1, 1.1)
            : way.sign * 1.1 * (1 - (way.abs() - pi * .75) / (pi * .25)));
  }

  /// The spells in which a hand touches the ball, as node numbers.
  late final _touches = [
    for (int side = 0; side < 2; side++)
      () {
        final list = <(int, int)>[];
        for (int i = 0; i < _nodes.length; i++) {
          if (!_nodes[i].held || _nodes[i].palms[side] == null) continue;
          if (list.isNotEmpty && list.last.$2 == i - 1) {
            list.last = (list.last.$1, i);
          } else {
            list.add((i, i));
          }
        }
        return list;
      }(),
  ];

  Pose pose(double t) {
    final p = _body(t), ball = this.ball(t);
    final stride = _stride, run = _run;
    final up = Vector3(0, 1, 0), face = facing(t);
    final ahead = frontOf(p.chestYaw), across = rightOf(p.chestYaw);
    final bar = _track('bar', t), wide = _track('wide', t);
    final follow = _track('follow', t);
    for (int side = 0; side < 2; side++) {
      final s = side == 0 ? -1.0 : 1.0, shoulder = p.shoulder[side];
      Vector3 point(double x, double y, double z) =>
          shoulder + across * (x * s) + ahead * z + up * y;
      // A free arm swings against the legs, or guards the ball.
      final sway = side == 0 ? stride : -stride;
      var free = _blend(
        point(.07, -.29, .33),
        point(.05 - .05 * sway, -.33 + .12 * sway.abs(), .17 + .25 * sway),
        run,
      );
      free = _blend(free, point(-.02, -.1, .4), bar);
      free = _blend(free, point(.4, -.16, .16), wide);
      if (follow > 0) {
        final shooting = _shooter == side;
        free = _blend(
          free,
          shooting ? point(-.05, .47, .33) : point(-.02, .16, .4),
          follow,
        );
      }
      free = _blend(free, point(-.13, .02, .58), _track('reach', t));
      free = _blend(free, point(.07, -.53, .1), _track('calm', t));
      if (_offset('hand$side', t) case final v?) {
        free += across * v[0] + ahead * v[2] + up * v[1];
      }
      var hand = free, grip = 0.0;
      var palm = _blend(across * -s, -up, .35 + .3 * wide);
      Vector3 contact(int node, double time) {
        // Where the palm touches at that node, carried along by the body.
        final n = _nodes[node];
        final w = _place[node] + _turned(n.palms[side]!, facing(n.t)) * _palm;
        return _world(_local(w, n.t), time)..y += _rise(time) - _rise(n.t);
      }

      Vector3 speed(int node) => _turned(_out[node], face);
      final list = _touches[side];
      int before = -1, after = -1, now = -1;
      for (final (i, (a, b)) in list.indexed) {
        if (_nodes[b].t < t) before = i;
        if (_nodes[a].t <= t && t <= _nodes[b].t) now = i;
        if (_nodes[a].t > t && after < 0) after = i;
      }
      final last = _nodes.isEmpty ? 0 : _nodes.length - 1;
      if (now < 0 && before >= 0 && list[before].$2 == last) now = before;
      if (now >= 0 && ball != null) {
        final n = _palms(t)[side] ?? _nodes[list[now].$2].palms[side]!;
        final out = _turned(n, face);
        hand = ball + out * _palm;
        palm = -out;
        grip = 1;
      } else {
        // Follow through after a push, and rise to meet the ball again.
        double w0 = 0, w1 = 0;
        Vector3 leave = free, meet = free;
        final gap = before >= 0 && after >= 0
            ? _nodes[list[after].$1].t - _nodes[list[before].$2].t
            : 9.0;
        final quick = gap < .62;
        const slide = .055;
        if (before >= 0) {
          final n = list[before].$2, dt = t - _nodes[n].t;
          w0 = 1 - smooth(dt / (quick ? gap : .34));
          leave = contact(n, t) + speed(n) * (slide * (1 - exp(-dt / slide)));
          palm = _blend(palm, -_turned(_nodes[n].palms[side]!, face), w0);
        }
        if (after >= 0) {
          final n = list[after].$1, dt = _nodes[n].t - t;
          w1 = quick ? 1 - w0 : 1 - smooth(dt / .32);
          meet = contact(n, t) - speed(n) * (slide * (1 - exp(-dt / slide)));
          palm = _blend(palm, -_turned(_nodes[n].palms[side]!, face), w1);
        }
        final sum = w0 + w1;
        if (sum > 1) {
          w0 /= sum;
          w1 /= sum;
        }
        hand = free * (1 - w0 - w1) + leave * w0 + meet * w1;
        grip = max(w0, w1);
        // A passing ball pushes the palm aside, never through it.
        if (ball != null) {
          final d = hand - ball;
          if (d.length < _palm + .004 && d.length > .001)
            hand = ball + d * ((_palm + .004) / d.length);
        }
      }
      // Arms stay outside the ribs and the hips.
      hand = _clear(hand, p, .1);
      final swing = (_offset('elbow$side', t)?[3] ?? 0) * degree;
      final pole = _blend(
        _blend(
          across * (s * .5) - ahead * .75 - up * .35,
          across * (s * .16) - ahead - up * .25,
          run * (1 - grip),
        ),
        across * (s * .9) + up * .25,
        bar * (grip > 0 ? 1 - grip : 1),
      );
      final high = smooth((hand.y - shoulder.y + .05) / .35);
      final bend = _blend(
        pole,
        ahead * .9 + across * (s * .35) - up * .3,
        high,
      );
      p.elbow.add(
        bendJoint(
          shoulder,
          hand,
          .30,
          .31,
          bend * cos(swing) + (up + across * (s * .4)) * sin(swing),
        ),
      );
      p.hand.add(hand);
      final fore = (hand - p.elbow.last)..normalize();
      palm.normalize();
      // Fingers lie along the ball, away from the forearm.
      var tips = _blend(fore, frontOf(face) + fore * .5, grip * (1 - high));
      tips -= palm * tips.dot(palm);
      if (tips.length < .05) tips = up.clone();
      final flick = follow * (_shooter == side ? 1 : 0);
      if (flick > 0) {
        tips = _blend(tips.normalized(), ahead * .75 - up * .7, flick);
        palm = _blend(palm, -up - ahead * .3, flick)..normalize();
      }
      p.fingers.add(tips.normalized());
      p.palm.add(palm);
    }
    return p;
  }

  late final int _shooter = () {
    final i = _nodes.indexWhere((n) => n.kind == 'rim' || n.kind == 'board');
    if (i < 1) return 1;
    return _nodes[i - 1].palms[1] != null ? 1 : 0;
  }();

  static Vector3 _clear(Vector3 q, Pose p, double r) {
    final u = ((q - p.hips).dot(p.spine)).clamp(-.12, .5);
    final near = p.hips + p.spine * u, d = q - near;
    final wide = .13 + r * .5;
    final len = d.length;
    return len >= wide || len < .001 ? q : near + d * (wide / len);
  }

  double spin(double t) {
    final v = _velocity(t);
    return (t * 5 + v.distance * .2 * t);
  }

  /// Which hand the ball is in as a move begins: 1 right, -1 left.
  double hand(int index) => clip(index)?.sign ?? 1;

  /// Turns a movement in the scene into the terms edits are stored in.
  List<double> local(Vector3 d, double t, double sign) {
    final h = facing(t);
    return [d.dot(rightOf(h)) * sign, d.y, d.dot(frontOf(h)), 0];
  }

  /// The hands that hold the ball at a moment.
  List<bool> holding(double t) => [for (final p in _palms(t)) p != null];

  /// The way the player mostly goes. Cameras are named from there.
  late final double aim = () {
    var sum = Offset.zero;
    for (final h in _h) {
      sum += Offset(sin(h), cos(h));
    }
    return _h.isEmpty ? 0.0 : atan2(sum.dx, sum.dy);
  }();

  /// 0 to 1 while a shot needs room above the player.
  double lofty(double t) {
    final h = hit;
    if (h == null) return 0;
    final from = clips.last.start + clips.last.take.rimAt;
    return smooth((t - from + .95) / .8) *
        (1 - smooth((t - h.time - .35) / .8));
  }

  StudyFrame sample(double t) {
    final time = t.clamp(0.0, total);
    return (
      players: [pose(time)],
      ball: ball(time),
      spin: spin(time),
      hit: hit,
    );
  }
}
