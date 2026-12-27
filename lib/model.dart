import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

typedef Json = Map<String, dynamic>;
const actions = ['Move', 'Dribble', 'Pass', 'Screen', 'Handoff', 'Shot'];
const pieces = ['Attack', 'Defense', 'Coach', 'Cone', 'Marker'];
bool flight(String k) => const ['Pass', 'Handoff', 'Shot'].contains(k);
bool player(String k) => pieces.take(3).contains(k);
final _rng = Random.secure();
String uid() => List.generate(
  4,
  (_) => _rng.nextInt(1 << 32).toRadixString(16).padLeft(8, '0'),
).join();
Offset grip(Offset p) => p + const Offset(.35, -.3);
Json coords(Offset p) => {'x': p.dx, 'y': p.dy};
Offset position(Json j) {
  final p = Offset((j['x'] as num).toDouble(), (j['y'] as num).toDouble());
  if (!p.isFinite || p.distance > 40)
    throw const FormatException('Invalid coordinate');
  return p;
}

double speed(Json j) => (j['speed'] as num? ?? 1).clamp(.25, 3).toDouble();
String choice(dynamic v, List<String> options) {
  if (!options.contains(v)) throw const FormatException('Unknown type');
  return v as String;
}

int? colorOf(String? s) =>
    s == null ? null : 0xff000000 | int.parse(s.substring(1), radix: 16);
String? colorHex(int? c) =>
    c == null ? null : '#${c.toRadixString(16).padLeft(8, '0').substring(2)}';

class Piece {
  String id, kind, number, shape, style;
  Offset pos;
  int? fill, ink;
  double angle;
  bool manual;
  Piece(
    this.kind,
    this.pos, {
    String? key,
    this.number = '1',
    this.angle = 0,
    this.shape = 'Circle',
    this.style = 'Bold',
    this.fill,
    this.ink,
    this.manual = false,
  }) : id = key ?? uid();
  factory Piece.parse(Json j) => Piece(
    choice(j['kind'], pieces),
    position(j),
    key: j['id'] as String,
    number: (j['num'] ?? 1).toString(),
    angle: (j['angle'] as num? ?? 0).toDouble(),
    shape: j['shape'] ?? 'Circle',
    style: j['style'] ?? 'Bold',
    fill: colorOf(j['color']),
    ink: colorOf(j['text']),
    manual: j['manual'] == true,
  );
  Json toJson() => {
    'id': id,
    'kind': kind,
    ...coords(pos),
    'num': number,
    'angle': angle,
    'shape': shape,
    'style': style,
    'color': colorHex(fill),
    'text': colorHex(ink),
    'manual': manual,
  };
}

class Line {
  String kind;
  String? from, to;
  List<Offset> points;
  bool straight;
  Line(this.kind, this.points, {this.from, this.to, this.straight = false});
  factory Line.parse(Json j, {int min = 2}) {
    final points = (j['points'] as List).map((p) => position(p)).toList();
    if (points.length < min) throw const FormatException('Missing endpoint');
    return Line(
      choice(j['kind'], actions),
      points,
      from: j['from'],
      to: j['to'],
      straight: j['straight'] == true,
    );
  }
  Json toJson() => {
    'kind': kind,
    'points': points.map(coords).toList(),
    'from': from,
    'to': to,
    'straight': straight,
  };
}

class Stage {
  List<Piece> items = [];
  List<Line> lines = [];
  Line? draft;
  String? owner;
  Offset? loose;
  double rate = 1;
  String name = '', description = '';
  bool manualBall = false;
  Piece? find(String? id) => items.where((p) => p.id == id).firstOrNull;
  Stage();
  Stage.parse(Json j) {
    items = (j['items'] as List).map((p) => Piece.parse(p)).toList();
    if (items.map((p) => p.id).toSet().length != items.length)
      throw const FormatException('Duplicate player');
    lines = (j['actions'] as List).map((l) => Line.parse(l)).toList();
    if (j['pending'] != null) draft = Line.parse(j['pending'], min: 1);
    owner = j['owner'] is String ? find(j['owner'])?.id : null;
    if (j['ball'] != null) loose = position(j['ball']);
    name = j['name'] ?? '';
    description = j['description'] ?? '';
    rate = speed(j);
    manualBall = j['manualBall'] == true;
  }
  Stage copy() => Stage.parse(toJson());
  Json toJson() => {
    'items': items.map((p) => p.toJson()).toList(),
    'actions': lines.map((l) => l.toJson()).toList(),
    'name': name,
    'description': description,
    'speed': rate,
    'owner': owner,
    'ball': loose == null ? null : coords(loose!),
    'pending': draft?.toJson(),
    'manualBall': manualBall,
  };
}

// How a play is drawn. New plays copy the app's own defaults.
class Look {
  bool attackArms, defenseArms;
  int tone;
  // Empty for the plain court color, 'wood', or the name of a stored picture.
  String floor;
  Look({
    this.attackArms = true,
    this.defenseArms = true,
    this.tone = 0,
    this.floor = '',
  });
  factory Look.parse(Json j) {
    final tone = j['tone'] ?? 0;
    if (tone is! int || tone < 0 || tone >= 6)
      throw const FormatException('Unknown court color');
    return Look(
      attackArms: j['attackArms'] != false,
      defenseArms: j['defenseArms'] != false,
      tone: tone,
      floor: j['floor'] is String ? j['floor'] : '',
    );
  }
  Look copy() => Look.parse(toJson());
  bool arms(String kind) =>
      kind == 'Attack' && attackArms || kind == 'Defense' && defenseArms;
  Json toJson() => {
    'tone': tone,
    'floor': floor,
    'attackArms': attackArms,
    'defenseArms': defenseArms,
  };
}

class Play {
  String name, description, id = uid();
  int changed = 0;
  Look look;
  int get tone => look.tone;
  bool full = false, star = false;
  double rate = 1;
  List<Stage> slides = [Stage()];
  // The picture of a custom floor, only while a shared file is read.
  Uint8List? picture;
  Play(this.name, {this.description = '', Look? look}) : look = look ?? Look();
  factory Play.parse(Json j) {
    if (j['version'] != 1)
      throw const FormatException('Unsupported play format');
    final p = Play(
      j['name'],
      description: j['description'] ?? '',
      look: Look.parse(j),
    );
    if (j['picture'] is String) p.picture = base64Decode(j['picture']);
    p.id = j['id'] ?? uid();
    p.full = j['full'] == true;
    p.star = j['star'] == true;
    p.rate = speed(j);
    p.changed = j['changed'] ?? 0;
    p.slides = (j['slides'] as List).map((s) => Stage.parse(s)).toList();
    if (p.slides.isEmpty || p.name.trim().isEmpty)
      throw const FormatException('Invalid play');
    return p;
  }
  factory Play.decode(String text) => Play.parse(jsonDecode(text));
  // A shared file holds one play, or a list when a whole playbook moves.
  static List<Play> decodeAll(String text) {
    final data = jsonDecode(text);
    if (data is! List) return [Play.parse(data)];
    if (data.isEmpty) throw const FormatException('Empty playbook');
    return [for (final j in data) Play.parse(j)];
  }

  Json toJson() => {
    'version': 1,
    'name': name,
    'description': description,
    'id': id,
    'full': full,
    'star': star,
    ...look.toJson(),
    'speed': rate,
    'changed': changed,
    'slides': slides.map((s) => s.toJson()).toList(),
  };
  // Someone added late still belongs on the slides that follow.
  void place(int index, Piece p) {
    for (final s in slides.skip(index)) {
      s.items.add(Piece.parse(p.toJson()));
    }
  }

  void remove(int index, String id) {
    for (final s in slides.skip(index)) {
      final p = s.find(id);
      if (p == null) continue;
      s.items.remove(p);
      s.lines.removeWhere((l) => l.from == id || l.to == id);
      if (s.owner == id) {
        s.owner = null;
        s.loose = grip(p.pos);
      }
    }
  }

  // Carry the consequences of earlier edits through inherited positions.
  void propagate(int index) {
    for (int i = index; i < slides.length - 1; i++) {
      final s = slides[i], n = slides[i + 1], end = TransitionPlan(s).advance();
      for (final p in n.items) {
        final source = end.find(p.id);
        if (source != null &&
            (!p.manual ||
                s.lines.any((l) => l.from == p.id && !flight(l.kind)))) {
          p.pos = source.pos;
          p.manual = false;
        }
      }
      if (!n.manualBall) {
        n.owner = n.find(end.owner)?.id;
        n.loose = end.loose;
      }
    }
  }
}

class Track {
  final List<Offset> samples;
  final List<double> lengths = [0];
  double get length => lengths.last;
  Track(this.samples) {
    for (int i = 1; i < samples.length; i++) {
      lengths.add(lengths.last + (samples[i] - samples[i - 1]).distance);
    }
  }
  factory Track.line(List<Offset> pts, [bool straight = false]) {
    if (pts.length < 3 || straight) return Track([pts.first, pts.last]);
    final out = [pts.first];
    // Chord-scaled tangents at the points, natural ones at both ends, so the
    // line bends like a CAD spline instead of a rounded corner.
    final chords = [
      for (int i = 1; i < pts.length; i++) (pts[i] - pts[i - 1]).distance,
    ];
    Offset tangent(int i) {
      if (i <= 0 || i >= pts.length - 1) return Offset.zero;
      final before = chords[i - 1], after = chords[i];
      if (before < 1e-8 || after < 1e-8) return Offset.zero;
      return ((pts[i] - pts[i - 1]) * (after / before) +
              (pts[i + 1] - pts[i]) * (before / after)) /
          (before + after);
    }

    for (int i = 1; i < pts.length; i++) {
      final b = pts[i - 1], c = pts[i], chord = chords[i - 1];
      var m = tangent(i - 1) * chord, n = tangent(i) * chord;
      if (i == 1) m = ((c - b) * 3 - n) / 2;
      if (i == pts.length - 1) n = ((c - b) * 3 - m) / 2;
      final steps = max(48, (chord * 72).ceil());
      for (int j = 1; j <= steps; j++) {
        final t = j / steps;
        out.add(
          b +
              (c - b) * (t * t * (3 - 2 * t)) +
              (m * (1 - t) - n * t) * (t * (1 - t)),
        );
      }
    }
    return Track(out);
  }
  // Binary search accumulated arc length. Knot spacing never sets speed.
  Offset at(double t) {
    if (length == 0 || t <= 0) return samples.first;
    if (t >= 1) return samples.last;
    final goal = t * length;
    int lo = 0, hi = samples.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      if (lengths[mid] < goal) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return Offset.lerp(
      samples[lo],
      samples[hi],
      (goal - lengths[lo]) / (lengths[hi] - lengths[lo]),
    )!;
  }
}

typedef Flight = ({double start, double end, Track path, String? to});

class TransitionPlan {
  final Stage stage;
  final tracks = <String, Track>{};
  final paths = <Line, Track>{};
  final transfers = <Flight>[];
  String? initial;
  TransitionPlan(this.stage, [Stage? next]) {
    for (final p in stage.items) {
      final samples = [p.pos];
      for (final l in stage.lines.where(
        (l) => l.from == p.id && !flight(l.kind),
      )) {
        final r = Track.line([samples.last, ...l.points.skip(1)], l.straight);
        paths[l] = r;
        samples.addAll(r.samples.skip(1));
      }
      final end = next?.find(p.id);
      if (end != null && end.pos != samples.last) samples.add(end.pos);
      tracks[p.id] = Track(samples);
    }
    for (final l in stage.lines) {
      paths.putIfAbsent(l, () => Track.line(l.points, l.straight));
    }
    final sends = stage.lines.where((l) => flight(l.kind)).toList();
    initial = stage.owner;
    if (initial == null && stage.loose == null)
      initial =
          sends.firstOrNull?.from ??
          stage.lines.where((l) => l.kind == 'Dribble').firstOrNull?.from;
    final last = sends.lastOrNull;
    final receiver = next?.find(next.owner);
    final target = receiver == null ? next?.loose : grip(receiver.pos);
    final finish = location(
      last == null ? initial : last.to,
      1,
      last?.points.last ?? stage.loose,
    );
    final exchange =
        target != null && finish != null && (target - finish).distance > .00001;
    String? holder = initial;
    Offset? loose = stage.loose;
    for (int i = 0; i < sends.length; i++) {
      final l = sends[i], span = (exchange ? 0.75 : 1) / sends.length;
      final start = (i + ((tracks[holder]?.length ?? 0) > 0 ? 0.55 : 0)) * span,
          end = (i + 1) * span;
      final source = location(holder, start, loose ?? l.points.first)!;
      final dest = location(l.to, end, l.points.last)!;
      final r = Track.line([
        source,
        ...l.points.skip(1).take(l.points.length - 2),
        dest,
      ], l.straight);
      transfers.add((start: start, end: end, path: r, to: l.to));
      paths[l] = r;
      holder = l.to;
      loose = dest;
    }
    if (exchange) {
      transfers.add((
        start: .75,
        end: 1.0,
        path: Track([location(holder, .75, loose)!, target]),
        to: receiver?.id,
      ));
    }
  }
  Offset? location(String? id, double t, Offset? fallback) =>
      tracks[id] == null ? fallback : grip(tracks[id]!.at(t));
  Offset? ball(double t) {
    var p = location(initial, t, stage.loose);
    for (final f in transfers) {
      if (t < f.start) break;
      if (t < f.end) return f.path.at((t - f.start) / (f.end - f.start));
      p = location(f.to, t, f.path.samples.last);
    }
    return p;
  }

  String? get finalOwner => transfers.isEmpty ? initial : transfers.last.to;
  Stage advance() {
    final n = Stage()..owner = finalOwner;
    for (final p in stage.items) {
      n.items.add(
        Piece.parse(p.toJson())
          ..pos = tracks[p.id]!.at(1)
          ..manual = false,
      );
    }
    if (n.owner == null) n.loose = ball(1);
    return n;
  }
}

class Movie {
  final plans = <TransitionPlan>[], ends = <double>[];
  double get total => ends.last;
  Movie(Play p) {
    double ms = 0;
    for (int i = 0; i < p.slides.length; i++) {
      final s = p.slides[i], last = i == p.slides.length - 1;
      plans.add(TransitionPlan(s, last ? null : p.slides[i + 1]));
      if (!last || s.lines.isNotEmpty || i == 0) ms += 2400 / s.rate;
      ends.add(ms);
    }
  }
  (int, double) sample(double ms) {
    for (int i = 0; i < ends.length; i++) {
      final start = i == 0 ? 0.0 : ends[i - 1];
      if (ms < ends[i])
        return (i, ((ms - start) / (ends[i] - start)).clamp(0, 1).toDouble());
    }
    return (ends.length - 1, 1);
  }
}
