import 'dart:convert';
import 'dart:math';
import 'dart:ui' show Offset;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'acting.dart';
import 'arena.dart' show BasketHit, StudyFrame;
import 'dose.dart' show Dose;
import 'footwork.dart' show Work, Exercise, Orbit, degree, number;
import 'model.dart';
import 'shadow.dart';
import 'skills.dart';
export 'shadow.dart' show Cue, Read, rooms;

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

/// A smooth way over the court through the points a coach pressed, measured
/// in metres along it.
class Bend {
  final points = <Offset>[];
  final _far = <double>[0], _heads = <double>[];
  double get length => _far.last;

  /// [lead] is the way a running player already goes. The curve grows out of
  /// it instead of turning a corner.
  Bend(List<Offset> through, [Offset? lead]) {
    final p = [through.first];
    for (final q in through.skip(1)) {
      if ((q - p.last).distance > .12) p.add(q);
    }
    if (p.length == 1) p.add(p.first + (lead ?? const Offset(0, -1)) * .12);
    final chord = [
      for (int i = 1; i < p.length; i++) (p[i] - p[i - 1]).distance,
    ];
    Offset inner(int i) {
      final a = chord[i - 1], b = chord[i];
      return ((p[i] - p[i - 1]) * (b / a) + (p[i + 1] - p[i]) * (a / b)) /
          (a + b);
    }

    points.add(p.first);
    for (int i = 1; i < p.length; i++) {
      final a = p[i - 1], b = p[i], d = chord[i - 1];
      var m = i == 1 ? Offset.zero : inner(i - 1) * d;
      var n = i == p.length - 1 ? Offset.zero : inner(i) * d;
      if (i == p.length - 1) n = ((b - a) * 3 - m) / 2;
      if (i == 1) {
        m = lead == null ? ((b - a) * 3 - n) / 2 : lead * d;
        if (i == p.length - 1) n = lead == null ? b - a : ((b - a) * 3 - m) / 2;
      }
      final steps = max(8, (d * 24).ceil());
      for (int j = 1; j <= steps; j++) {
        final t = j / steps;
        points.add(
          a +
              (b - a) * (t * t * (3 - 2 * t)) +
              (m * (1 - t) - n * t) * (t * (1 - t)),
        );
      }
    }
    _measure();
  }
  void _measure() {
    _far
      ..clear()
      ..add(0);
    _heads.clear();
    for (int i = 1; i < points.length; i++) {
      final d = points[i] - points[i - 1];
      _far.add(_far.last + d.distance);
      final h = atan2(d.dx, -d.dy);
      _heads.add(_heads.isEmpty ? h : _heads.last + wrap(h - _heads.last));
    }
  }

  /// Ends the way [much] metres earlier.
  void shorten(double much) {
    final keep = max(.3, length - much);
    final end = at(keep);
    while (points.length > 2 && _far[points.length - 1] > keep) {
      points.removeLast();
    }
    points.add(end);
    _measure();
  }

  (int, double) _find(double d) {
    int lo = 0, hi = points.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      _far[mid] <= d ? lo = mid : hi = mid;
    }
    final gap = _far[hi] - _far[lo];
    return (lo, gap < 1e-9 ? 0 : ((d - _far[lo]) / gap).clamp(0.0, 1.0));
  }

  Offset at(double d) {
    final (i, u) = _find(d);
    return Offset.lerp(points[i], points[i + 1], u)!;
  }

  /// The direction at a distance, without jumps over a full turn.
  double head(double d) {
    final (i, u) = _find(d);
    if (u < .5) return _mix(_heads[max(0, i - 1)], _heads[i], .5 + u);
    return _mix(_heads[i], _heads[min(_heads.length - 1, i + 1)], u - .5);
  }

  /// How sharply it bends there, as one over the radius.
  double tight(double d) {
    const w = .3;
    final a = max(0.0, d - w), b = min(length, d + w);
    return b - a < .05 ? 0 : (head(b) - head(a)).abs() / (b - a);
  }
}

/// One move of a sequence: what it is, how it is set and what was changed by
/// hand. Edits are offsets from the normal move, mirrored with its hand.
class Part {
  String skill, name;
  Caption? caption;
  final Map<String, double> set;

  /// Key moment → body part → sideways, up, forward (m) and an angle (°).
  final Map<int, Map<String, List<double>>> edits;

  /// Key moment → how much longer the stretch before it takes.
  final Map<int, double> pace;

  /// Points on the court this move goes through, in metres. The last one is
  /// where it ends. Empty for a move with a distance of its own.
  List<Offset> way;

  /// Landing of a foot → sideways, forward (m) and turned (°) by the coach.
  final Map<int, List<double>> steps;

  /// What the defender does just before, and what is right then.
  Read? read;
  Part(
    this.skill, {
    this.name = '',
    Map<String, double>? set,
    Map<int, Map<String, List<double>>>? edits,
    Map<int, double>? pace,
    List<Offset>? way,
    Map<int, List<double>>? steps,
    this.caption,
    this.read,
  }) : way = way ?? [],
       steps = steps ?? {},
       set = set ?? {},
       edits = edits ?? {},
       pace = pace ?? {};
  Skill get kind => skills[skill]!;
  bool get edited => edits.isNotEmpty || pace.isNotEmpty || steps.isNotEmpty;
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
    if (way.isNotEmpty)
      'way': [
        for (final p in way) [p.dx, p.dy],
      ],
    if (steps.isNotEmpty)
      'steps': {for (final e in steps.entries) '${e.key}': e.value},
    if (read != null) 'read': read,
    ...Caption.write(caption),
  };
  factory Part.parse(Json j) {
    final kind = skills[j['skill']];
    if (kind == null) throw const FormatException('Unknown move');
    final given = j['set'] as Map? ?? {};
    return Part(
      j['skill'],
      name: j['name'] ?? '',
      caption: Caption.read(j),
      read: Read.parse(j['read']),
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
      way: [
        if (kind.follows)
          for (final p in ((j['way'] ?? []) as List).take(60))
            onCourt(Offset((p[0] as num) + .0, (p[1] as num) + .0)),
      ],
      steps: {
        for (final e in ((j['steps'] ?? {}) as Map).entries)
          int.parse(e.key): [
            for (int i = 0; i < 3; i++)
              (e.value[i] as num).toDouble().clamp(-90.0, 90.0),
          ],
      },
    );
  }
}

/// The nearest spot with room for a player inside the lines.
Offset onCourt(Offset p) => Offset(p.dx.clamp(.4, 14.6), p.dy.clamp(.5, 27.5));

/// The few points that keep the shape of a line drawn with a finger.
List<Offset> thin(List<Offset> line, {double off = .16}) {
  if (line.length < 3) return [...line];
  final a = line.first, b = line.last, d = b - a;
  var far = 0.0, at = 0;
  for (int i = 1; i < line.length - 1; i++) {
    final p = line[i] - a;
    final u = d.distanceSquared < 1e-9
        ? 0.0
        : ((p.dx * d.dx + p.dy * d.dy) / d.distanceSquared).clamp(0.0, 1.0);
    final gap = (p - d * u).distance;
    if (gap > far) {
      far = gap;
      at = i;
    }
  }
  if (far < off) return [a, b];
  return [
    ...thin(line.sublist(0, at + 1), off: off)..removeLast(),
    ...thin(line.sublist(at), off: off),
  ];
}

/// What can be moved by hand. 1 is the side the ball starts on, 0 the other.
const bodyParts = {
  'foot0', 'foot1', 'knee0', 'knee1', 'hips', 'chest', 'shoulders', 'head', //
  'elbow0', 'elbow1', 'hand0', 'hand1', 'ball', 'bounce',
};

/// A whole movement of one player with the ball.
class Routine extends Work {
  String note;
  List<Part> parts;
  @override
  Iterable<String> get notes => [
    note,
    for (final p in parts) ...[
      p.name,
      p.kind.name,
      if (p.caption case final c?) c.text,
    ],
  ].where((t) => t.isNotEmpty);

  /// Where the player starts and faces, or null to fit the finish.
  Offset? start;
  double facing;

  /// How much room a defender leaves. They are there when the view says so.
  double room = rooms['Normal']!;

  /// The ball starts in the left hand when the first move does not say. Only
  /// for [mirrored], never saved.
  bool _lefty = false;

  /// How much of it the coach last asked for in a drill.
  Dose? dose;
  @override
  Orbit view = Orbit(guides: false, footprints: false);
  Routine(
    super.name,
    this.parts, {
    this.note = '',
    this.start,
    this.facing = 0,
  });
  @override
  Json toJson() => {
    'handling': 1,
    'id': id,
    'name': name,
    'note': note,
    if (start != null) 'start': [start!.dx, start!.dy],
    'facing': facing,
    if (room != rooms['Normal']) 'room': room,
    if (dose != null) 'drill': dose,
    'view': view.toJson(),
    ...art,
    ...filing,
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
        ..room = switch (j['room']) {
          final num r => r.toDouble().clamp(.9, 3.0),
          _ => rooms['Normal']!,
        }
        ..dose = Dose.parse(j['drill'])
        ..view = Orbit.parse(j['view'])
        ..readFiling(j)
        ..readArt(j);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Incomplete ball handling file');
    }
  }
  Routine copy() => Routine.decode(jsonEncode(this))..id = uid();

  bool get leftHanded => switch (parts.firstOrNull?.get('hand') ?? 0) {
    0 => _lefty,
    final hand => hand < 0,
  };

  /// The same movement with the other hand, on the other side of the court.
  /// What is set for a move is kept for the ball's side and turns with it.
  Routine mirrored() {
    Offset flip(Offset p) => Offset(2 * rimSpot.dx - p.dx, p.dy);
    final r = copy()
      ..facing = -facing
      .._lefty = !_lefty;
    if (r.start case final p?) r.start = flip(p);
    for (final p in r.parts) {
      for (final key in const ['hand', 'finish']) {
        if (p.set[key] case final v?) p.set[key] = -v;
      }
      p
        ..way = [for (final q in p.way) flip(q)]
        ..read = p.read?.mirrored;
    }
    return r;
  }

  /// Changes a simple setting. Dribbles and distance depend on each other.
  static void tune(Part p, String key, double value) {
    p.set[key] = value;
    final count = p.kind.option('count'), far = p.kind.option('distance');
    if (count == null || far == null || far.normal == 0) return;
    final each = far.normal / count.normal;
    if (key == 'count') {
      // The dribbles decide how far it goes.
      p.set.remove('distance');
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
    room = o.room;
    dose = o.dose;
    setCover(o.cover, custom: o.customCover);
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

  /// The move it belongs to and its place among that move's landings.
  int owner = -1, order = -1;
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

  /// A way over the court to follow, with the speed along it over time, how
  /// long the body takes to turn into it, and whether it goes backwards.
  Bend? course;
  var speeds = <(double, double)>[];
  double swing = .35;
  bool back = false;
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
    speeds = [for (final (t, v) in speeds) (f(t), v)];
    shape = shape == null ? null : [for (final (t, v) in shape!) (f(t), v)];
    rimAt = f(rimAt);
    turnFrom = f(turnFrom * seconds) / f(seconds);
    turnTo = f(turnTo * seconds) / f(seconds);
    seconds = f(seconds);
  }
}

/// A foot on the floor as the coach sees it: which one, where and when.
class Print {
  final int side, order;
  final double t, angle, ref;
  final Offset spot;
  const Print(this.side, this.order, this.t, this.spot, this.angle, this.ref);
}

/// What one move receives from the last one.
class Entry {
  /// 1 when the ball is in the right hand, -1 in the left.
  final double sign;
  final bool held, moving;
  final double low;

  /// The speed it is reached with, and the speed the next move wants (m/s).
  /// Negative is backwards.
  final double speed, next;
  final Bend? way;
  const Entry(
    this.sign,
    this.held,
    this.moving,
    this.low, {
    this.speed = 0,
    this.next = 0,
    this.way,
  });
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
  List<double> _x = [], _z = [], _h = [];
  // Hand edits as (start, peak, end, value) per actual body part.
  final _offsets = <String, List<(double, double, double, List<double>)>>{};

  /// How far a foot really went, by move, key moment and body part.
  final reached = <(int, int, String), List<double>>{};

  /// The same for the landings a coach moved, by move and landing.
  final landed = <(int, int), List<double>>{};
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

  /// Whether the coach set a way on the floor, so that every place is real.
  late final drawn = routine.parts.any((p) => p.way.isNotEmpty);
  late final Offset? _from =
      routine.start ?? (drawn ? const Offset(7.5, 11) : null);

  // Where the moves so far have brought the body, and which way it goes.
  (Offset, double) _here = (Offset.zero, 0);

  /// How much of its speed a player keeps through a change of direction.
  static double _corner(double angle) {
    final a = angle.abs() / degree;
    return a > 75 ? 0 : 1 - .5 * smooth((a - 12) / 63);
  }

  // Lines up the moves. Hand, feet, direction and speed carry over.
  void _arrange() {
    var sign = 1.0, held = false, used = false, over = false, time = 0.0;
    // Before the first move is chosen the player waits with the ball.
    final parts = routine.parts.isEmpty ? [Part('dribble')] : routine.parts;
    final first = parts.first;
    if (routine.leftHanded) sign = -1;
    held = first.kind.needsHold;
    if (_from case final from?) {
      final to = first.way.isEmpty
          ? null
          : Bend([from, ...first.way]).head(0) + (first.kind.pace < 0 ? pi : 0);
      _here = (from, to ?? routine.facing * degree);
    }
    void add(int index, String title, bool link, Take take) {
      final last = clips.lastOrNull?.take;
      if (last != null) {
        final v = _meet(last.leave, take.enter);
        last.leave = take.enter = v;
      } else {
        take.enter = 0;
      }
      clips.add(Phase(index, title, link, take, time, sign));
      _here = _go(clips.last, _here, 0, 1 / 60);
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
    // The speed a move would like to be reached with.
    double wants(int i) {
      if (i >= parts.length) return 0;
      final p = parts[i];
      if (!p.kind.carries) return travels(i) || p.kind.brakes ? p.kind.pace : 0;
      return travels(i - 1) || wants(i + 1).abs() > .6 ? p.kind.pace : 0;
    }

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
      Entry entry([Bend? way, double? next, double? speed]) {
        final now = speed ?? clips.lastOrNull?.take.leave ?? 0;
        final then = next ?? wants(i + 1);
        return Entry(
          sign,
          held,
          now.abs() > .6 || then.abs() > .6,
          p.get('height'),
          speed: now,
          next: then,
          way: way,
        );
      }

      Entry link() => entry(null, wants(i));
      if (!held && kind.needsHold) {
        add(i, 'Pick up the ball', true, pickUp(link()));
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
        add(i, 'Start the dribble', true, putDown(link()));
      } else if (!held && hand != 0 && hand != sign && !kind.finishes) {
        add(i, 'Change hands', true, changeHands(link()));
      }
      Take take;
      if (p.way.isNotEmpty) {
        final back = kind.pace < 0;
        final then = i + 1 < parts.length ? parts[i + 1] : null;
        final (bend, speed) = _bend(p.way, back);
        if (then != null) _makeRoom(bend, then, sign, held);
        var next = wants(i + 1);
        if (then != null && then.way.isNotEmpty) {
          final away = then.way.first - bend.points.last;
          final other = then.kind.pace < 0 ? pi : 0;
          next *= _corner(
            atan2(away.dx, -away.dy) +
                other -
                bend.head(bend.length) -
                (back ? pi : 0),
          );
        } else if (then != null &&
            (_runs(then) ||
                then.skill == 'pullup' &&
                    (rimSpot - bend.points.last).distance > 7.8)) {
          final way = rimSpot - bend.points.last;
          final off = wrap(
            atan2(way.dx, -way.dy) - bend.head(bend.length) - (back ? pi : 0),
          );
          next = min(next, _runUp(way.distance));
          if (off.abs() > 70 * degree) next *= _corner(off);
        }
        take = kind.build(p, entry(bend, next, speed));
      } else {
        take = kind.build(p, entry());
      }
      final tempo = p.set['tempo'] ?? 1;
      if (tempo != 1) take.warp((t) => t / tempo);
      _slow(take, p);
      if (drawn && p.way.isEmpty && take.rim == null) _keepIn(p, take, sign);
      if (take.rim != null && _from != null)
        take = _aim(i, p, take, entry, add);
      add(i, p.name.isEmpty ? kind.name : p.name, false, take);
    }
    if (!over && !held && clips.isNotEmpty && clips.last.take.leave > .8) {
      add(
        clips.last.index,
        'Slow down',
        true,
        skills['stop']!.build(
          Part('stop'),
          Entry(sign, false, true, 0, speed: clips.last.take.leave),
        ),
      );
    }
    total = time;
  }

  static double _meet(double a, double b) =>
      a * b <= 0 ? 0 : (a.abs() < b.abs() ? a : b);

  /// The way through some points from here, and the speed it starts with. A
  /// running player rounds a slight change of direction. A sharp one takes a
  /// plant, so there the way starts from a stand.
  (Bend, double) _bend(List<Offset> points, bool back) {
    final (at, h) = _here;
    final to = points.firstWhere(
      (p) => (p - at).distance > .12,
      orElse: () => points.last,
    );
    final straight = atan2(to.dx - at.dx, -(to.dy - at.dy));
    final now = back ? h + pi : h, off = wrap(straight - now);
    final v = clips.lastOrNull?.take.leave ?? 0;
    final rolls = v.abs() > .8 && (v < 0) == back && _corner(off) > 0;
    return (
      Bend([at, ...points], rolls ? Offset(sin(now), -cos(now)) : null),
      rolls ? v * _corner(off) : 0,
    );
  }

  // A finish on the move, not a shot from where the player stands.
  static bool _runs(Part p) =>
      p.kind.finishes && p.skill != 'pullup' && p.skill != 'pass';

  /// The speed for a finish that starts this far from the basket. Near it a
  /// player takes two short steps instead of two long ones.
  static double _runUp(double far) =>
      (.3 + .85 * (far - .7)).clamp(1.1, 3.1).toDouble();
  static double _least(Part p) => p.skill == 'floater' ? 1.25 : 1.75;

  // A move that would carry over a line of the court travels less.
  void _keepIn(Part p, Take take, double sign) {
    if (p.set['distance'] != null || take.course != null) return;
    if (take.distance.abs() < .4) return;
    final last = clips.lastOrNull?.take;
    final enter = last == null ? 0.0 : _meet(last.leave, take.enter);
    final whole = take.distance, leave = take.leave;
    for (double k = 1; k > .1; k -= .1) {
      take
        ..distance = whole * k
        ..enter = min(enter, 2.2 * k)
        ..leave = min(leave, 2.2 * k);
      if (k == 1) {
        take
          ..enter = enter
          ..leave = leave;
      }
      final to = _go(Phase(0, '', false, take, 0, sign), _here, 0, 1 / 60).$1;
      if (outside(to) <= .1) return;
    }
  }

  // A run that ends under the basket leaves room for the finish after it.
  void _makeRoom(Bend bend, Part then, double sign, bool held) {
    if (!then.kind.finishes || held) return;
    final least = then.kind.option('range');
    final p = least == null ? then : (then.copy()..set['range'] = least.low);
    final k = then.kind.build(p, Entry(sign, false, true, 0, speed: 3));
    if (k.rim == null) return;
    if (_runs(then)) {
      k
        ..distance = _least(then)
        ..enter = 1.1;
    }
    final room = (k.rim! + _advance(k, k.rimAt)).distance;
    double far(double d) => (rimSpot - bend.at(d)).distance;
    if (far(bend.length) >= room) return;
    for (double d = bend.length; d > .3; d -= .05) {
      if (far(d) < room) continue;
      bend.shorten(bend.length - d);
      return;
    }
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

  // Runs to where the finish starts, when the place on the court is real.
  Take _aim(
    int index,
    Part p,
    Take plan,
    Entry Function([Bend?, double?, double?]) entry,
    void Function(int, String, bool, Take) add,
  ) {
    var take = plan;
    final now = entry(), dribbling = !now.held, s = now.sign;
    // A shot leaves from where the coach sent the player.
    final range = p.kind.option('range');
    void place() {
      if (!drawn || range == null || p.set['range'] != null) return;
      final far = (rimSpot - _here.$1).distance - _advance(take, take.rimAt).dy;
      final near = p.copy()..set['range'] = far.clamp(range.low, range.high);
      take = p.kind.build(near, now);
      final tempo = p.set['tempo'] ?? 1;
      if (tempo != 1) take.warp((t) => t / tempo);
      _slow(take, p);
    }

    place();
    // Where the body has to be when the ball leaves, seen from the basket.
    (double, double) aim() {
      final (at, h) = _here;
      final need = take.rim! + _advance(take, take.rimAt), way = rimSpot - at;
      return (
        way.distance - need.distance,
        wrap(atan2(way.dx, -way.dy) - atan2(need.dx * s, need.dy) - h),
      );
    }

    var (travel, angle) = aim();
    final shot = p.kind.id == 'pullup';
    final runs = drawn && dribbling && _runs(p);
    // The run-up takes the room there is.
    void fit() {
      if (!runs || travel >= 0) return;
      take.enter = min(take.enter, _runUp((rimSpot - _here.$1).distance));
      for (int k = 0; k < 5 && travel < -.01; k++) {
        take.distance = max(_least(p), take.distance + travel * 1.2);
        (travel, angle) = aim();
      }
    }

    // Facing away, the player turns to the basket with a dribble first.
    if (runs && angle.abs() > 70 * degree) {
      final at = _here.$1;
      final way = rimSpot - at, far = way.distance;
      final step = max(.35, min(1.3, far - _least(p) - .55));
      if (far > 2.2) {
        final (bend, speed) = _bend([
          at + way * (max(step, travel) / far),
        ], false);
        final next = _runUp(far - max(step, travel));
        add(
          index,
          'Drive to the basket',
          true,
          drive(entry(bend, min(take.enter, next), speed), bend.length),
        );
        place();
        (travel, angle) = aim();
      }
    }
    fit();
    if (travel < -.35 || !dribbling && travel > .35 && !take.shoots) {
      troubles.add(
        Trouble(
          index,
          'Too close to the basket for this finish. Start farther away or shorten the path.',
          'Fit the path to the finish',
        ),
      );
    } else if (!shot && travel < .8 && angle.abs() > 115 * degree) {
      troubles.add(
        Trouble(
          index,
          'The path leads away from the basket.',
          'Fit the path to the finish',
        ),
      );
    }
    if (dribbling && travel > .5) {
      final (at, h) = _here;
      final way = Offset(sin(h + angle), -cos(h + angle));
      final (bend, speed) = _bend([at + way * travel], false);
      add(
        index,
        'Drive to the basket',
        true,
        drive(entry(bend, take.enter, speed), travel),
      );
      (travel, angle) = aim();
    }
    if (angle.abs() > .02 && (shot || angle.abs() <= 115 * degree)) {
      final until = take.jumps.firstOrNull?.$1 ?? take.rimAt;
      take
        ..turn = angle / degree * s
        ..turnFrom = 0
        ..turnTo = max(.12, until - .1) / take.seconds;
    }
    return take;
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

  /// Takes the body through one move. Every step is handed to [put], and
  /// where it ends comes back.
  (Offset, double) _go(
    Phase c,
    (Offset, double) from,
    double first,
    double dt, [
    void Function(double, double, double)? put,
  ]) {
    final k = c.take;
    final (start, h0) = from;
    var x = start.dx, z = start.dy, h = h0;
    if (k.course case final way?) {
      final turned = k.back ? pi : 0.0;
      final off = wrap(way.head(0) + turned - h0),
          lead = start - way.points.first;
      var area = 0.0, gone = 0.0;
      const n = 200;
      for (int i = 0; i < n; i++) {
        area += curve(k.speeds, (i + .5) * k.seconds / n) * k.seconds / n;
      }
      final scale = way.length / max(1e-6, area);
      double heading(double d, double t) =>
          h0 + way.head(d) - way.head(0) + off * smooth(t / k.swing);
      if (put != null) {
        for (double t = first; t < k.seconds; t += dt) {
          final p = way.at(gone) + lead * (1 - gone / way.length);
          put(p.dx, p.dy, heading(gone, t));
          gone = min(way.length, gone + curve(k.speeds, t) * scale * dt);
        }
      }
      return (way.points.last, heading(way.length, k.seconds));
    }
    final v = _profile(k, k.enter, k.leave);
    final pin = k.orbit == null
        ? null
        : Offset(x, z) + _spun(Offset(k.orbit!.dx * c.sign, -k.orbit!.dy), h);
    for (double t = first; t < k.seconds; t += dt) {
      final u = t / k.seconds;
      h =
          h0 +
          k.turn *
              degree *
              c.sign *
              smooth((u - k.turnFrom) / max(.01, k.turnTo - k.turnFrom));
      if (k.orbit case final o?) {
        final now = pin! - _spun(Offset(o.dx * c.sign, -o.dy), h);
        x = now.dx;
        z = now.dy;
      }
      put?.call(x, z, h);
      if (k.orbit != null) continue;
      final w = ((u - .2) / .7).clamp(0.0, 1.0);
      final side = k.across * c.sign * 6 * w * (1 - w) / .7 / k.seconds;
      final speed = v(t);
      x += (sin(h) * speed + cos(h) * side) * dt;
      z += (-cos(h) * speed + sin(h) * side) * dt;
    }
    return (Offset(x, z), h0 + k.turn * degree * c.sign);
  }

  // The body's path over the floor, sampled finely.
  void _travel() {
    final xs = <double>[], zs = <double>[], hs = <double>[];
    var at = (Offset.zero, 0.0);
    if (_from case final from?) {
      final c = clips.firstOrNull?.take;
      at = (
        from,
        c?.course == null
            ? routine.facing * degree
            : c!.course!.head(0) + (c.back ? pi : 0),
      );
      begin = at.$1;
      heading = at.$2;
    }
    const dt = 1 / _grid;
    for (final c in clips) {
      at = _go(c, at, xs.length * dt - c.start, dt, (x, z, h) {
        xs.add(x);
        zs.add(z);
        hs.add(h);
      });
    }
    if (_from != null) {
      _x = xs;
      _z = zs;
      _h = hs;
      return;
    }
    // Turn and move the whole path to its place on the court.
    final last = clips.lastOrNull;
    var by = 0.0, to = Offset.zero;
    {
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
      for (final (order, f) in k.falls.indexed) {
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
        if (!c.link) {
          fall
            ..owner = c.index
            ..order = order;
        }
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

  /// Moves one landing as far as the legs allow and returns how far that was.
  Offset _shift(int side, int i, Offset by, double turn) {
    final list = _falls[side], f = list[i], old = f.spot;
    f.angle += turn;
    // As far as the leg reaches from touch-down to lift-off. At the limit the
    // shoe slides along it, so that it never sticks under a finger.
    final a = max(0.0, f.t), z = max(a, min(total, f.lift));
    final body = [for (int k = 0; k <= 6; k++) root(_mix(a, z, k / 6))];
    final most = max(
      .66,
      body.map((b) => (old - b).distance).reduce(max) + .07,
    );
    var spot = old + by;
    for (int pass = 0; pass < 24; pass++) {
      for (final b in body) {
        final d = spot - b;
        if (d.distance > most) spot = b + d * (most / d.distance);
      }
    }
    f.spot = spot;
    for (int n = i + 1; n < list.length && list[n].pivot; n++) {
      list[n].spot = f.spot;
    }
    return f.spot - old;
  }

  /// Where the feet land in a move, in order.
  List<Print> prints(int index) {
    final c = clip(index);
    if (c == null) return const [];
    return [
      for (int side = 0; side < 2; side++)
        for (final f in _falls[side])
          if (f.owner == index && !f.pivot)
            Print(
              side,
              f.order,
              c.start + (f.t < 0 ? 0 : f.t - c.start),
              f.spot,
              f.angle,
              f.ref,
            ),
    ]..sort((a, b) => a.t.compareTo(b.t));
  }

  /// A drag over the floor in the terms a landing is stored in.
  List<double> foothold(int index, Print p, Offset d) {
    final h = course(p.ref), r = rightOf(h), a = frontOf(h);
    final s = clip(index)?.sign ?? 1;
    return [(d.dx * r.x + d.dy * r.z) * s, d.dx * a.x + d.dy * a.z];
  }

  // Applies what the coach moved by hand.
  void _change() {
    for (final c in clips) {
      if (c.link || routine.parts.isEmpty) continue;
      for (final MapEntry(key: order, value: v)
          in routine.parts[c.index].steps.entries) {
        for (int side = 0; side < 2; side++) {
          final i = _falls[side].indexWhere(
            (f) => f.owner == c.index && f.order == order,
          );
          if (i < 0) continue;
          final h = course(_falls[side][i].ref);
          final r = rightOf(h), a = frontOf(h);
          final by = _shift(
            side,
            i,
            Offset(
              r.x * v[0] * c.sign + a.x * v[1],
              r.z * v[0] * c.sign + a.z * v[1],
            ),
            v[2] * degree * c.sign,
          );
          landed[(c.index, order)] = [
            (by.dx * r.x + by.dy * r.z) * c.sign,
            by.dx * a.x + by.dy * a.z,
            v[2],
          ];
        }
      }
    }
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
            final f = list[i];
            final moved = _shift(side, i, floor, v[3] * degree * s);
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
    for (int pass = 0; pass < 5; pass++) {
      // Both arms pull at once, so that neither hand counts for more.
      final pull = Vector3.zero();
      for (int side = 0; side < 2; side++) {
        final palm = palms[side];
        if (palm == null) continue;
        final hand = ball + _turned(palm, h) * _palm;
        final arm = hand - body.shoulder[side];
        if (arm.length > .598) pull.add(arm * (1 - .598 / arm.length));
      }
      ball.sub(pull);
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
      for (final (gap, w) in [(a - t, .26), (t - b, .32)]) {
        if (gap < 0 || gap >= w) continue;
        final s = 1 - gap / w;
        sum += v * w * (s * s * s - s * s);
      }
    }
    return sum;
  }

  late final _landings = [
    for (final list in _falls)
      for (final f in list)
        if (!f.pivot && f.t > .05) f.t,
  ]..sort();

  /// A runner sinks onto every foot and springs off it again.
  double _bob(double t) {
    if (_landings.length < 2) return 0;
    // The rhythm of the first and last step goes on beyond them.
    final i = _landings
        .lastIndexWhere((x) => x <= t)
        .clamp(0, _landings.length - 2);
    final gap = max(.02, _landings[i + 1] - _landings[i]),
        v = _velocity(t).distance;
    final much =
        smooth((v - 1.2) / 1.6) *
        smooth((gap - .1) / .12) *
        (1 - smooth((gap - .5) / .15));
    for (final (a, b) in _jumps) {
      if (t > a - .26 && t < b + .32) return 0;
    }
    return .024 * much * (cos(2 * pi * ((t - _landings[i]) / gap - .8)) - 1);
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

  /// A foot in the air turns the way the hips do.
  double _turning(Fall from, Fall to) {
    final body = facing(to.t) - facing(from.lift);
    return body + wrap(to.angle - from.angle - body);
  }

  /// How far a swinging foot bows out so that it goes around the other leg.
  Offset _around(int side, int step) => _bows[side][step] ??= () {
    final from = _falls[side][step - 1], to = _falls[side][step];
    final long = (to.spot - from.spot).distance;
    if (to.jump || to.pivot || long < .1) return Offset.zero;
    Offset ankle(Offset toe, double angle) =>
        toe - Offset(sin(angle), -cos(angle)) * .13;
    final others = _falls[1 - side];
    final turn = _turning(from, to);
    var worst = 0.0, bow = Offset.zero;
    for (double u = .15; u <= .86; u += .05) {
      final t = _mix(from.lift, to.t, u), w = smooth(u);
      final k = others.lastIndexWhere((f) => f.t <= t);
      if (k < 0 || k + 1 < others.length && others[k].lift < t) continue;
      final at = ankle(
        Offset.lerp(from.spot, to.spot, w)!,
        from.angle + turn * w,
      );
      final gap = at - ankle(others[k].spot, others[k].angle);
      final short = .15 - gap.distance;
      if (short <= 0 || gap.distance < .001) continue;
      final push = short / pow(sin(pi * w), 1.5);
      if (push > worst) {
        worst = push;
        bow = gap / gap.distance * push;
      }
    }
    return worst > .3 ? bow * (.3 / worst) : bow;
  }();
  late final _bows = [
    for (final list in _falls) List<Offset?>.filled(list.length, null),
  ];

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
        f.angle + (next.pivot ? next.angle - f.angle : _turning(f, next)) * w;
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
    // Off one foot the free knee drives up and forward with the ball.
    final drive = next.jump && next.rise > .25 && far > .1
        ? (next.spot - f.spot) / far * (.4 * sin(pi * pow(u, .62)))
        : Offset.zero;
    return Foot(
      toe(
        Offset.lerp(f.spot, next.spot, w)! +
            Offset(by[0], by[2]) +
            drive +
            _around(side, i + 1) * pow(sin(pi * w), 1.5).toDouble(),
      )..y = max(0, peak * arc + by[1]) + _rise(t),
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
    // Walking, the hips rise over the standing leg and sink between steps.
    // Running is the other way round: see [_bob].
    final settle = .03 * (1 - run) * smooth(speed / .8) * (1 - (l0 - l1).abs());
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
      ahead.dx * (.066 * forward) + a.dx * .022,
      ahead.dy * (.066 * forward) + a.dy * .022,
    );
    final limit = min(1.0, .36 / max(.01, tilt.distance));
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
        .24 * stride * run +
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
    _hips = soft(
      low,
      w,
      (i) => _rise(i / _grid) + _spring(i / _grid) + _bob(i / _grid),
    );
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
            // In front of the body the way around a leg is over the knee.
            final front = frontOf(facing(t));
            final fore = (at - body.hips).dot(front);
            flat.add(front * (.12 * smooth((fore - .05) / .14)));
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
            if (v.length2 > push[n].length2 * 1.001 + 1e-8) push[n].setFrom(v);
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
        // Back to the hip, and in front up to the chest.
        point(
          .05 - .07 * sway,
          -.35 + .06 * sway * sway + .13 * max(0, sway),
          .12 + .31 * sway,
        ),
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
        // Coming back from the other side it goes around the chest.
        if (w0 > 0 && !quick) {
          final from = leave - p.neck, over = -from.dot(across) * s;
          final front = smooth(from.dot(ahead) / .2);
          hand += ahead * (.72 * w0 * (1 - w0) * front * smooth(over / .15));
        }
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
          _outside(
            p,
            shoulder,
            hand,
            bend * cos(swing) + (up + across * (s * .4)) * sin(swing),
            across * s,
          ),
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

  /// Swings the elbow out until neither it nor the forearm is in the chest.
  static Vector3 _outside(
    Pose p,
    Vector3 shoulder,
    Vector3 hand,
    Vector3 pole,
    Vector3 out,
  ) {
    final line = (hand - shoulder)..normalize();
    var way = pole - line * pole.dot(line);
    if (way.length < 1e-6) return pole;
    way.normalize();
    final across = rightOf(p.chestYaw);
    for (int k = 0; k < 14; k++) {
      final elbow = bendJoint(shoulder, hand, .30, .31, way);
      final push = Vector3.zero();
      for (final u in const [0.0, .3, .6]) {
        final d = elbow + (hand - elbow) * u - p.hips;
        final h = d.dot(p.spine);
        if (h < -.05 || h > .56) continue;
        final o = d - p.spine * h, x = o.dot(across);
        final z = sqrt(max(0, o.length2 - x * x));
        const w = .185, deep = .135;
        final short = 1 - sqrt(x * x / (w * w) + z * z / (deep * deep));
        if (short <= 0) continue;
        push.add((o.normalized() + out * .5) * (short * (1 - u * .5)));
      }
      if (push.length2 == 0) break;
      way = (way + push * .8)..sub(line * (way + push * .8).dot(line));
      if (way.length < 1e-4) way = out - line * out.dot(line);
      way.normalize();
    }
    return way;
  }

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
    // On a drawn way the basket gives the direction, so nothing swings round
    // while the coach works on it.
    if (drawn) return 0.0;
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

  /// When the ball leaves the hands for the basket.
  double? get release {
    final i = _nodes.indexWhere((n) => n.kind == 'rim' || n.kind == 'board');
    return i < 1 ? null : _nodes[i - 1].t;
  }

  /// When a pass leaves the hands.
  double? get passed {
    final i = _nodes.lastIndexWhere((n) => n.held);
    return routine.parts.lastOrNull?.skill == 'pass' &&
            i >= 0 &&
            i < _nodes.length - 1
        ? _nodes[i].t
        : null;
  }

  /// The defender, worked out only when there is one.
  late final shadow = Shadow(this);

  StudyFrame sample(double t, {bool defender = false}) {
    final time = t.clamp(0.0, total);
    return (
      players: [pose(time), if (defender) shadow.pose(time)],
      ball: ball(time),
      spin: spin(time),
      hit: hit,
    );
  }
}
