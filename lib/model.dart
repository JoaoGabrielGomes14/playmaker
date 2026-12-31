import 'filing.dart';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';
import 'caption.dart' show Caption, Captions;
import 'names.dart';
export 'caption.dart' show Caption;

typedef Json = Map<String, dynamic>;
const actions = ['Move', 'Dribble', 'Pass', 'Screen', 'Handoff', 'Shot'];
const pieces = ['Attack', 'Defense', 'Coach', 'Cone', 'Marker'];
bool flight(String k) => const ['Pass', 'Handoff', 'Shot'].contains(k);
bool player(String k) => pieces.take(3).contains(k);

/// Someone of a side, who can face a way and have a name.
bool turns(Piece p) => p.kind == 'Attack' || p.kind == 'Defense';

/// How a player is called on the court: 4, or x4 for a defender.
String numberOf(Piece p) => '${p.kind == 'Defense' ? 'x' : ''}${p.number}';
final _rng = Random.secure();
String uid() => List.generate(
  4,
  (_) => _rng.nextInt(1 << 32).toRadixString(16).padLeft(8, '0'),
).join();
// Bearings are in radians, clockwise on the page, and 0 looks up the page.
Offset ahead(double bearing) => Offset(sin(bearing), -cos(bearing));
double bearingOf(Offset d) => atan2(d.dx, -d.dy);
double wrap(double a) => a - 2 * pi * ((a + pi) / (2 * pi)).floor();
// The ball sits in front of the right hand of whoever holds it.
Offset grip(Offset p, [double bearing = 0]) {
  const x = .35, y = -.3;
  final c = cos(bearing), s = sin(bearing);
  return p + Offset(x * c - y * s, x * s + y * c);
}

Json coords(Offset p) => {'x': p.dx, 'y': p.dy};
Offset position(Json j) {
  final p = Offset((j['x'] as num).toDouble(), (j['y'] as num).toDouble());
  if (!p.isFinite || p.distance > 40)
    throw const FormatException('Invalid coordinate');
  return p;
}

/// Degrees of any size, as damage may leave them, within a few turns.
double turned(num degrees) =>
    degrees.isFinite ? degrees.remainder(3600).toDouble() : 0;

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
  bool manual, activeArms;

  /// Placed by the suggested defense, and not changed by the coach since.
  bool suggested;
  double get bearing => angle * pi / 180;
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
    this.activeArms = false,
    this.suggested = false,
  }) : id = key ?? uid();
  factory Piece.parse(Json j) => Piece(
    choice(j['kind'], pieces),
    position(j),
    key: j['id'] as String,
    number: (j['num'] ?? 1).toString(),
    angle: turned(j['angle'] as num? ?? 0),
    shape: j['shape'] ?? 'Circle',
    style: j['style'] ?? 'Bold',
    fill: colorOf(j['color']),
    ink: colorOf(j['text']),
    activeArms: j['kind'] == 'Defense' && j['activeArms'] == true,
    manual: j['manual'] == true,
    suggested: j['suggested'] == true,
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
    if (activeArms) 'activeArms': true,
    if (suggested) 'suggested': true,
  };
}

class Line {
  String kind;
  String? from, to;
  List<Offset> points;
  bool straight, layup, bounce;

  /// A shot that does not go in, and who gets the ball then, if anyone.
  bool missed;
  String? rebound;

  /// Drawn by the suggested defense, and not changed by the coach since.
  bool suggested;
  Line(
    this.kind,
    this.points, {
    this.from,
    this.to,
    this.layup = false,
    this.bounce = false,
    this.straight = false,
    this.suggested = false,
    this.missed = false,
    this.rebound,
  });
  factory Line.parse(Json j, {int min = 2}) {
    final points = (j['points'] as List).map((p) => position(p)).toList();
    if (points.length < min) throw const FormatException('Missing endpoint');
    return Line(
      choice(j['kind'], actions),
      points,
      from: j['from'],
      to: j['to'],
      bounce: j['kind'] == 'Pass' && j['bounce'] == true,
      layup: j['kind'] == 'Shot' && j['layup'] == true,
      missed: j['kind'] == 'Shot' && j['missed'] == true,
      rebound: j['kind'] == 'Shot' ? j['rebound'] as String? : null,
      straight: j['straight'] == true,
      suggested: j['suggested'] == true,
    );
  }
  Json toJson() => {
    'kind': kind,
    'points': points.map(coords).toList(),
    'from': from,
    'to': to,
    'straight': straight,
    if (layup) 'layup': true,
    if (bounce) 'bounce': true,
    if (missed) 'missed': true,
    if (missed && rebound != null) 'rebound': rebound,
    if (suggested) 'suggested': true,
  };
}

/// A line drawn by hand on a slide, in the places of the court.
class Scribble {
  final int color;
  final List<Offset> points;
  Scribble(this.color, this.points);
  factory Scribble.parse(Json j) {
    final n = (j['points'] as List).cast<num>();
    if (n.length < 2 || n.length.isOdd || n.length > 20000) {
      throw const FormatException('Invalid drawing');
    }
    return Scribble(colorOf(j['color'] as String)!, [
      for (var i = 0; i < n.length; i += 2)
        position({'x': n[i], 'y': n[i + 1]}),
    ]);
  }
  // A centimeter is finer than any finger.
  Json toJson() => {
    'color': colorHex(color),
    'points': [
      for (final p in points) ...[
        (p.dx * 100).round() / 100,
        (p.dy * 100).round() / 100,
      ],
    ],
  };
}

/// A zone, an arrow or a text that lies on the court under the players, for
/// one slide. [a] and [b] are opposite corners of a zone, the two ends of an
/// arrow, and the same point for a text.
class Highlight {
  static const kinds = ['Zone', 'Arrow', 'Text'];
  String kind, text;
  Offset a, b;
  int color;

  /// From hardly there to solid, and how large a text or how wide an arrow.
  double strength, size;
  bool oval;
  Highlight(
    this.kind,
    this.a,
    this.b, {
    this.text = '',
    this.color = 0xff0b9a79,
    this.strength = .3,
    this.size = 1,
    this.oval = false,
  });
  factory Highlight.parse(Json j) => Highlight(
    choice(j['kind'], kinds),
    position(j['a']),
    position(j['b']),
    text: j['text'] ?? '',
    color: colorOf(j['color'] as String)!,
    strength: (j['strength'] as num).clamp(.05, 1).toDouble(),
    size: (j['size'] as num).clamp(.3, 4).toDouble(),
    oval: j['oval'] == true,
  );
  Json toJson() => {
    'kind': kind,
    'a': coords(a),
    'b': coords(b),
    if (text.isNotEmpty) 'text': text,
    'color': colorHex(color),
    'strength': strength,
    'size': size,
    if (oval) 'oval': true,
  };
  Highlight copy() => Highlight.parse(toJson());
  Rect get area => Rect.fromPoints(a, b);

  /// Four corners of a zone, two ends of an arrow, none of a text.
  List<Offset> get handles => switch (kind) {
    'Zone' => [a, Offset(b.dx, a.dy), b, Offset(a.dx, b.dy)],
    'Arrow' => [a, b],
    _ => const [],
  };
  void pull(int handle, Offset to) {
    if (kind == 'Arrow') {
      handle == 0 ? a = to : b = to;
      return;
    }
    final left = handle == 0 || handle == 3, top = handle < 2;
    a = Offset(left ? to.dx : a.dx, top ? to.dy : a.dy);
    b = Offset(left ? b.dx : to.dx, top ? b.dy : to.dy);
  }

  void shift(Offset by) {
    a += by;
    b += by;
  }
}

class Stage {
  List<Piece> items = [];

  /// What lies on the court to point something out.
  List<Highlight> highlights = [];

  /// What was drawn by hand on the courtside board.
  List<Scribble> ink = [];
  List<Line> lines = [];
  Line? draft;
  String? owner;
  Offset? loose;
  double rate = 1;
  String name = '', description = '';
  bool manualBall = false;
  Caption? caption;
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
    caption = Caption.read(j);
    if (j['highlights'] case final List all) {
      highlights = [for (final h in all) Highlight.parse(h)];
    }
    if (j['ink'] case final List all) {
      ink = [for (final s in all) Scribble.parse(s)];
    }
  }
  bool get blank =>
      items.isEmpty &&
      highlights.isEmpty &&
      ink.isEmpty &&
      lines.isEmpty &&
      draft == null &&
      loose == null &&
      name.isEmpty &&
      description.isEmpty &&
      caption == null;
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
    ...Caption.write(caption),
    if (highlights.isNotEmpty)
      'highlights': highlights.map((h) => h.toJson()).toList(),
    if (ink.isNotEmpty) 'ink': ink.map((s) => s.toJson()).toList(),
  };
}

// How a play is drawn. New plays copy the app's own defaults.
class Look {
  bool attackArms, defenseArms, uniforms, fans;

  /// A pane of light in 3D wherever a screen is set. Off unless chosen.
  bool wall;
  int tone;
  // Empty for the plain court color, 'wood', 'fiba', or a stored picture's name.
  String floor;

  /// How the 3D view looks and moves: empty for the first style.
  static const cinema = 'cinema';

  /// A style from a later version falls back to the first one.
  static String known(Object? style) => style == cinema ? cinema : '';
  String style;
  Look({
    this.style = '',
    this.fans = false,
    this.uniforms = false,
    this.wall = false,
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
      fans: j['fans'] == true,
      uniforms: j['uniforms'] == true,
      wall: j['wall'] == true,
      attackArms: j['attackArms'] != false,
      defenseArms: j['defenseArms'] != false,
      tone: tone,
      floor: j['floor'] is String ? j['floor'] : '',
      style: known(j['style']),
    );
  }
  Look copy() => Look.parse(toJson());
  bool arms(String kind) =>
      kind == 'Attack' && attackArms || kind == 'Defense' && defenseArms;
  Json toJson() => {
    'tone': tone,
    'floor': floor,
    'fans': fans,
    'uniforms': uniforms,
    'attackArms': attackArms,
    'defenseArms': defenseArms,
    if (style.isNotEmpty) 'style': style,
    if (wall) 'wall': true,
  };
}

/// Another way a play can go: it follows the main slides up to the one at
/// [after] and then has slides of its own.
class Branch {
  String name;
  int after;
  List<Stage> slides;
  Branch(this.name, this.after, this.slides);
  factory Branch.parse(Json j, int count) {
    final slides = [for (final s in j['slides'] as List) Stage.parse(s)];
    final name = (j['name'] as String).trim();
    if (slides.isEmpty || name.isEmpty) {
      throw const FormatException('Invalid option');
    }
    return Branch(name, (j['after'] as int).clamp(0, count - 1), slides);
  }
  Json toJson() => {
    'name': name,
    'after': after,
    'slides': slides.map((s) => s.toJson()).toList(),
  };
}

class Play with Filed {
  @override
  String name;
  String description, id = uid();
  int changed = 0;
  Look look;
  int get tone => look.tone;
  bool full = false, star = false;
  double rate = 1;
  List<Stage> slides = [Stage()];

  /// The option this is a view of, at the end of its name. Never saved.
  String view = '';

  /// Most plays have none, and are saved as they always were.
  List<Branch> options = [];

  /// Hints the coach does not want to see again, by their keys.
  Set<String> quiet = {};

  /// Who plays each number, where it is not what this device knows. Only a
  /// file that is shared with its names ever holds it.
  Map<String, Called>? called;
  Map<String, Called> get names => called ?? Names.all.of(id);

  /// The same play without anyone's name. The slides are not copies.
  Play get unnamed => names.isEmpty
      ? this
      : (Play(name, description: description, look: look)
          ..id = id
          ..view = view
          ..full = full
          ..star = star
          ..folder = folder
          ..tags = tags
          ..rate = rate
          ..slides = slides
          ..options = options
          ..quiet = quiet
          ..called = const {});

  // The picture of a custom floor, only while a shared file is read.
  Uint8List? picture;

  /// Who plays, as it came with a shared file.
  Json? cast;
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
    if (j['cast'] case final Json cast) p.cast = cast;
    p.id = j['id'] ?? uid();
    p.full = j['full'] == true;
    p.star = j['star'] == true;
    p.readFiling(j);
    p.rate = speed(j);
    p.changed = j['changed'] ?? 0;
    p.slides = (j['slides'] as List).map((s) => Stage.parse(s)).toList();
    if (j['options'] case final List all) {
      p.options = [for (final o in all) Branch.parse(o, p.slides.length)];
    }
    if (j['quiet'] case final List all) p.quiet = {...all.cast<String>()};
    // Version 2.0 never showed which way an attacker faced, so any angle it
    // saved means nothing. They start out facing the basket.
    if (j['attackArms'] == null) {
      for (final a in p.slides.expand((s) => s.items)) {
        if (a.kind == 'Attack') a.angle = 0;
      }
    }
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

  @override
  Iterable<String> get notes => [
    description,
    for (final o in options) o.name,
    for (final s in all) ...[
      s.name,
      s.description,
      if (s.caption case final c?) c.text,
      for (final h in s.highlights) h.text,
    ],
  ].where((t) => t.isNotEmpty);

  /// Nothing was drawn, placed or written yet.
  bool get blank =>
      description.isEmpty &&
      options.isEmpty &&
      slides.length == 1 &&
      slides.single.blank;

  /// Every slide there is, of the main line and of the options.
  Iterable<Stage> get all => [...slides, for (final o in options) ...o.slides];

  /// The slides from the start to the end of [way], or of the main line.
  List<Stage> path([Branch? way]) =>
      way == null ? slides : [...slides.take(way.after + 1), ...way.slides];

  /// Whether slide [index] of the path belongs to [way] alone.
  static bool own(int index, Branch? way) => way != null && index > way.after;

  /// [way] as a play that can be watched, printed or filmed like any other.
  /// The slides are the same ones, not copies.
  Play along(Branch? way) => way == null
      ? this
      : (Play('$name · ${way.name}', description: description, look: look)
          ..id = id
          ..view = way.name
          ..full = full
          ..star = star
          ..folder = folder
          ..tags = tags
          ..rate = rate
          ..called = called
          ..slides = path(way));

  /// Slide [index] of the path and everything that can come after it.
  Iterable<Stage> _from(int index, Branch? way) => own(index, way)
      ? way!.slides.skip(index - way.after - 1)
      : [
          ...slides.skip(index),
          for (final o in options)
            if (o.after >= index) ...o.slides,
        ];

  /// The numbers in use from slide [index] on.
  Set<String> numbers(int index, String kind, [Branch? way]) => {
    for (final s in _from(index, way))
      for (final p in s.items)
        if (p.kind == kind) p.number,
  };

  /// Puts [s] in the path at [at], which is after another slide.
  void insert(int at, Stage s, [Branch? way]) {
    if (own(at, way)) {
      way!.slides.insert(at - way.after - 1, s);
      return;
    }
    slides.insert(at, s);
    for (final o in options) {
      if (o.after >= at) o.after++;
    }
  }

  /// Takes a slide out. An option goes with its last slide; one that came
  /// after a main slide follows the slide before it instead.
  void drop(int index, [Branch? way]) {
    if (own(index, way)) {
      way!.slides.removeAt(index - way.after - 1);
      if (way.slides.isEmpty) options.remove(way);
      return;
    }
    slides.removeAt(index);
    for (final o in options) {
      if (o.after >= index) o.after = max(0, o.after - 1);
    }
  }

  /// Moves a slide within the main line, or within its option.
  void shift(int from, int to, [Branch? way]) {
    if (own(from, way)) {
      final base = way!.after + 1;
      way.slides.insert(max(0, to - base), way.slides.removeAt(from - base));
      return;
    }
    final stems = [for (final o in options) slides[o.after]];
    to = min(to, slides.length - 1);
    slides.insert(to, slides.removeAt(from));
    for (final (i, o) in options.indexed) {
      o.after = slides.indexOf(stems[i]);
    }
  }

  Json toJson() => {
    'version': 1,
    'name': name,
    'description': description,
    'id': id,
    'full': full,
    'star': star,
    ...filing,
    ...look.toJson(),
    'speed': rate,
    'changed': changed,
    'slides': slides.map((s) => s.toJson()).toList(),
    if (options.isNotEmpty) 'options': [for (final o in options) o.toJson()],
    if (quiet.isNotEmpty) 'quiet': [...quiet],
  };
  // Someone added late still belongs on the slides that follow.
  void place(int index, Piece p, [Branch? way]) {
    for (final s in _from(index, way)) {
      s.items.add(Piece.parse(p.toJson()));
    }
  }

  void remove(int index, String id, [Branch? way]) {
    for (final s in _from(index, way)) {
      final p = s.find(id);
      if (p == null) continue;
      s.items.remove(p);
      s.lines.removeWhere((l) => l.from == id || l.to == id);
      for (final l in s.lines) {
        if (l.rebound == id) l.rebound = null;
      }
      if (s.owner == id) {
        s.owner = null;
        s.loose = grip(p.pos, p.bearing);
      }
    }
  }

  // Carry the consequences of earlier edits through inherited positions.
  void propagate(int index, [Branch? way]) {
    if (own(index, way)) return _carryOn(path(way), index);
    _carryOn(slides, index);
    for (final o in options) {
      if (o.after >= index) _carryOn(path(o), o.after);
    }
  }

  static void _carryOn(List<Stage> path, int index) {
    for (int i = index; i < path.length - 1; i++) {
      final s = path[i], n = path[i + 1], plan = TransitionPlan(s);
      final end = plan.advance();
      for (final p in n.items) {
        final source = end.find(p.id);
        if (source != null &&
            (!p.manual ||
                s.lines.any(
                  (l) =>
                      l.from == p.id &&
                      (!flight(l.kind) || plan.layups.containsKey(l)),
                ))) {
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

/// Whether someone stands or goes behind a line of the court.
bool outside(Play p) {
  final court = Rect.fromLTRB(.1, .1, 14.9, (p.full ? 28 : 14) - .1);
  return p.all.any(
    (s) =>
        s.items.any((i) => !court.contains(i.pos)) ||
        s.lines.any((l) => l.points.any((o) => !court.contains(o))),
  );
}

class Track {
  final List<Offset> samples;
  final List<double> lengths = [0];
  double get length => lengths.last;
  // Moments with the distance covered by then. Without any, the pace is even.
  final stops = <(double, double)>[];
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

  /// Each stretch at one pace: from, to and the distance covered.
  Iterable<(double, double, double)> get legs sync* {
    var (from, done) = (0.0, 0.0);
    for (final (t, d) in [...stops, (1.0, length)]) {
      if (t > from) yield (from, t, d - done);
      (from, done) = (t, d);
    }
  }

  /// Standing still at [t], before a run that starts later.
  bool rests(double t) => stops.any((s) => t < s.$1 && s.$2 == 0);

  /// Where someone is at [t] on the way to [reach], given the stops so far.
  Offset towards(double reach, double t) {
    final (from, done) = stops.lastOrNull ?? (0.0, 0.0);
    if (t <= from || stops.isEmpty && reach == length) return at(t);
    return _point(_ahead(reach, from, done, t));
  }

  static double _ahead(double reach, double from, double done, double t) =>
      done + (reach - done) * min(1, (t - from) / (1 - from));

  /// Leaves for the rest of the route at [t] and a [pause], having gone
  /// towards [reach].
  void leave(double reach, double t, [double pause = 0]) {
    final (from, done) = stops.lastOrNull ?? (0.0, 0.0);
    if (t <= from || t + pause >= 1) return;
    final now = _ahead(reach, from, done, t);
    stops.add((t, now));
    if (pause > 0) stops.add((t + pause, now));
  }

  Offset at(double t) {
    if (length == 0 || t <= 0) return samples.first;
    if (t >= 1) return samples.last;
    if (stops.isEmpty) return _point(t * length);
    var (from, done) = (0.0, 0.0);
    for (final (to, d) in stops) {
      if (t <= to) return _point(done + (d - done) * (t - from) / (to - from));
      (from, done) = (to, d);
    }
    return _point(_ahead(length, from, done, t));
  }

  // Binary search accumulated arc length. Knot spacing never sets speed.
  Offset _point(double goal) {
    if (goal <= 0) return samples.first;
    if (goal >= length) return samples.last;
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

const bouncePoint = .64;

/// Where a missed shot from [from] touches the rim, and where the ball comes
/// down. Long shots go further, mostly to the other side. From the front it
/// comes back to one side, never behind the board.
({Offset contact, Offset landing}) carom(Offset from, Offset rim) {
  final into = rim.dy > 14 ? -1.0 : 1.0, d = from - rim, far = d.distance;
  var x = far < .1 ? .6 : -d.dx / far, y = far < .1 ? .8 : -d.dy * into / far;
  if (x.abs() < .5) x = d.dx > 0 ? -.6 : .6;
  y = far < 2.2 ? .75 : max(.35, y.abs() * .55);
  final way = Offset(x, y * into) / sqrt(x * x + y * y);
  return (
    contact: rim + way * .2,
    landing: rim + way * (1.15 + .17 * far).clamp(1.2, 2.6),
  );
}

typedef Flight = ({
  double start,
  double end,
  Track path,
  String? from,
  String? to,
  String kind,
  int? finishHand,
  bool bounce,
});

typedef ExchangePose = ({
  double turn,
  double weight,
  double extension,
  double dt,
  double? offer,
  bool sending,
  bool bounce,
});

// One floor contact between two touches. Times are slide fractions.
typedef Bounce = ({
  String owner,
  double start,
  double end,
  double from,
  double to,
  double initialPeak,
  double peak,
  bool first,
  bool last,
});

class TransitionPlan {
  final _bounces = <Bounce>[];
  Bounce? dribble(double t) {
    for (final b in _bounces) {
      if (t >= b.start && t <= b.end) return b;
    }
    return null;
  }

  // At a crossover the ball crosses the body at floor level.
  double leftShare(Bounce b, double t) {
    final x = ((t - b.start) / (b.end - b.start) - .21) / .58;
    final u = x.clamp(0.0, 1.0);
    return b.from + (b.to - b.from) * u * u * (3 - 2 * u);
  }

  void _carry(String? id, double start, double end, String? next) {
    final r = tracks[id];
    if (id == null || r == null || r.length < .4) return;
    final a = start + (start == 0 ? 100 : 310) / duration;
    final b =
        end -
        (next == 'Shot'
                ? 560
                : next == null
                ? 150
                : 380) /
            duration;
    final span = (b - a) * duration;
    if (span < 380 || r.rests(b)) return;
    final speed = r.length * 1000 / duration;
    final count = max(1, (span / (630 - 34 * min(6.0, speed))).round());
    double left = 0;
    for (int k = 1; k <= count; k++) {
      final t = a + (b - a) * k / count;
      final yaw = bearing(id, t), right = ahead(yaw + pi / 2);
      final turn = sin(bearing(id, t + .09) - bearing(id, t - .09));
      double threat = 0;
      for (final p in stage.items) {
        if (p.kind != 'Defense' || p.id == id) continue;
        final d = tracks[p.id]!.at(t) - r.at(t);
        final side =
            (d.dx * right.dx + d.dy * right.dy) *
            (2.2 - d.distance).clamp(0.0, 1.0);
        if (side.abs() > threat.abs()) threat = side;
      }
      final choice = threat.abs() > .27 ? -threat : turn;
      final target = k == count
          ? 0.0
          : choice.abs() < .26
          ? left
          : choice < 0
          ? 1.0
          : 0.0;
      _bounces.add((
        owner: id,
        start: a + (b - a) * (k - 1) / count,
        end: t,
        from: left,
        to: target,
        initialPeak: k == 1 ? 1.08 : _bounces.last.peak,
        peak:
            1.04 +
            .012 * min(speed, 6.0) -
            .16 * min(1.0, threat.abs() + turn.abs()),
        first: k == 1,
        last: k == count,
      ));
      left = target;
    }
  }

  final Stage stage;
  final retreats = <String>{};
  final slidesLaterally = <String>{};
  final tracks = <String, Track>{};
  final inside = <Line>{};
  final layups = <Line, int>{};
  final paths = <Line, Track>{};

  /// The way of the ball from the rim after each missed shot.
  final rebounds = <Line, Track>{};
  final transfers = <Flight>[];
  String? initial;
  // How everyone faced when this slide began, and how long it lasts.
  final Map<String, double> facing;
  final double duration;
  final double elapsed;
  double armWave(String id, double u, double side) {
    final t = (elapsed + duration * u) / 1000;
    final phase =
        t * 4.8 +
        (id.isEmpty
            ? 0
            : id.codeUnits.fold<int>(0, (n, c) => (n * 31 + c) & 255) * .31);
    return .65 * sin(phase) * side + .35 * sin(t * 7.3 + side);
  }

  final Stage? next;

  /// Highlights that were not on the slide before, and those that are gone on
  /// the next one. The others stay as they are from slide to slide.
  final appear = <Highlight>{}, vanish = <Highlight>{};

  /// How much of [h] shows at [t], from 0 to 1.
  double shows(Highlight h, double t) {
    double ease(double x) => x <= 0 ? 0 : (x >= 1 ? 1 : x * x * (3 - 2 * x));
    final ms = duration.clamp(1, 1e9);
    return (appear.contains(h) ? ease(t * ms / 260) : 1.0) *
        (vanish.contains(h) ? ease((1 - t) * ms / 200) : 1.0);
  }

  // Whoever set a screen on the slide before keeps facing the same way.
  final Set<String> screeners;
  final _bearings = <String, List<double>>{};
  // Local (right, forward) ball targets. Ease into these before release.
  final _contacts = <String, List<(double, double, Offset)>>{};
  final _passes =
      <
        String,
        List<
          ({
            double time,
            double angle,
            double before,
            double after,
            double? offer,
            bool sending,
            bool bounce,
            // The way round to turn, when it was chosen on an earlier slide.
            double? toward,
          })
        >
      >{};
  final _looks = <String, List<(double, double, double)>>{};
  TransitionPlan(
    this.stage, [
    this.next,
    this.facing = const {},
    this.duration = 2400,
    this.screeners = const {},
    this.elapsed = 0,
    bool drawn = true,
  ]) {
    // A missed shot goes on from the rim, as a flight of its own.
    final off = <Line, Line>{};
    final sends = <Line>[];
    for (final l in stage.lines) {
      if (!flight(l.kind)) continue;
      sends.add(l);
      if (!l.missed) continue;
      final to = stage.find(l.rebound)?.id;
      sends.add(off[l] = Line('Rebound', [l.points.last], to: to));
    }
    initial = stage.owner;
    if (initial == null && stage.loose == null)
      initial =
          sends.firstOrNull?.from ??
          stage.lines.where((l) => l.kind == 'Dribble').firstOrNull?.from;
    // Lines happen in the order they were drawn. For everyone who lets the
    // ball go, how far their route goes before that, if it goes on after it.
    final reach = <Line, double>{};
    for (final p in stage.items) {
      final samples = [p.pos], releases = <Line, int>{};
      for (final l in stage.lines) {
        final i = sends.indexOf(l);
        if (i >= 0 && (i == 0 ? initial : sends[i - 1].to) == p.id)
          releases[l] = samples.length - 1;
        if (l.from != p.id) continue;
        if (!flight(l.kind)) {
          final r = Track.line([samples.last, ...l.points.skip(1)], l.straight);
          paths[l] = r;
          samples.addAll(r.samples.skip(1));
          continue;
        }
        if (l.kind != 'Shot') continue;
        final rim = l.points.last, d = samples.last - rim;
        final bottom = rim.dy > 14;
        // The FIBA arc meets the two straight corner lines.
        if ((rim - Offset(7.5, bottom ? 26.425 : 1.575)).distance > .01 ||
            d.dx.abs() >= 6.6 ||
            (bottom ? -d.dy : d.dy) > sqrt(6.75 * 6.75 - d.dx * d.dx))
          continue;
        inside.add(l);
        if (!l.layup) continue;
        final approach = Track.line([
          samples.last,
          ...l.points.skip(1),
        ], l.straight);
        paths[l] = approach;
        final stop = max(
          0.0,
          approach.length - min(.58, approach.length * .45),
        );
        final finish = approach.at(
          approach.length == 0 ? 1 : stop / approach.length,
        );
        layups[l] = (finish.dx - rim.dx) * (bottom ? -1 : 1) < 0 ? 0 : 1;
        for (
          int i = 1;
          i < approach.samples.length && approach.lengths[i] < stop;
          i++
        ) {
          samples.add(approach.samples[i]);
        }
        samples.add(finish);
        if (releases.containsKey(l)) releases[l] = samples.length - 1;
      }
      final end = next?.find(p.id);
      if (end != null && end.pos != samples.last) samples.add(end.pos);
      final track = tracks[p.id] = Track(samples);
      releases.forEach((l, i) {
        if (track.length - track.lengths[i] > .05) reach[l] = track.lengths[i];
      });
    }
    for (final l in stage.lines) {
      paths.putIfAbsent(l, () => Track.line(l.points, l.straight));
    }
    // A screen has no target id. Square up to the nearest defender at
    // arrival, keeping the drawn angle when nobody is within screening range.
    for (final l in stage.lines.where((l) => l.kind == 'Screen')) {
      final id = l.from, track = tracks[id];
      if (id == null || track == null || track.samples.last != l.points.last)
        continue;
      var nearest = 1.65;
      for (final p in stage.items) {
        if (p.kind != 'Defense' || p.id == id) continue;
        final d = tracks[p.id]!.samples.last - track.samples.last;
        if (d.distance < .02 || d.distance >= nearest) continue;
        nearest = d.distance;
        _looks[id] = [(track.length > .05 ? .8 : 0.0, 1, bearingOf(d))];
      }
    }
    for (final p in stage.items) {
      if (p.kind != 'Defense' ||
          p.id == initial ||
          sends.any((l) => l.to == p.id))
        continue;
      final r = tracks[p.id]!;
      if (r.length <= .05 || r.length > duration * .0034) continue;
      final axis = ahead(p.bearing + pi / 2);
      double lateral = 0;
      for (int k = 0; k < 12; k++) {
        final delta = r.at((k + 1) / 12) - r.at(k / 12);
        lateral += (delta.dx * axis.dx + delta.dy * axis.dy).abs();
      }
      if (lateral > r.length * .72) {
        slidesLaterally.add(p.id);
      } else {
        final d = r.samples.last - r.samples.first, f = ahead(p.bearing);
        if (d.dx * f.dx + d.dy * f.dy < -.68 * r.length &&
            r.length < duration * .00265)
          retreats.add(p.id);
      }
    }
    for (final MapEntry(key: l, value: rest) in off.entries) {
      final i = sends.indexOf(l), by = i == 0 ? initial : sends[i - 1].to;
      final way = tracks[by], gone = reach[l];
      final from = way == null
          ? l.points.first
          : gone == null
          ? way.samples.last
          : way._point(gone);
      final (:contact, :landing) = carom(from, l.points.last);
      rest.points = [contact, landing];
    }
    // Who holds the ball at the end, and who should hold it on the next slide.
    final last = sends.lastOrNull, taker = next?.find(next!.owner);
    final keeper = last == null ? initial : last.to;
    final resting = last?.points.last ?? stage.loose;
    final exchange = taker != null
        ? keeper != taker.id && (keeper != null || resting != null)
        : next?.loose != null &&
              (keeper != null ||
                  resting != null &&
                      (resting - next!.loose!).distance > .00001);
    // Times first, then the directions people look in, then the ball's paths.
    final times = <(double, double)>[];
    String? holder = initial;
    // Where someone is during action [i], before any stop still to be set.
    Offset? spot(String? id, double t, int i) {
      var by = i == 0 ? initial : sends[i - 1].to;
      for (; i < sends.length; by = sends[i++].to) {
        if (by == id && reach.containsKey(sends[i]))
          return tracks[id]?.towards(reach[sends[i]]!, t);
      }
      return tracks[id]?.at(t);
    }

    final room = exchange ? 0.75 : 1.0;
    // Everything takes as long, but for the way down from the rim.
    const fall = .72;
    final parts = sends.length - off.length * (1 - fall);
    // The moment [part] of the way through action [i].
    double at(int i, double part) {
      if (off.isEmpty) return (i + part) * (room / sends.length);
      final before = sends.take(i).where((l) => l.kind == 'Rebound').length;
      final long = sends[i].kind == 'Rebound' ? fall : 1.0;
      return (i - before * (1 - fall) + part * long) * room / parts;
    }

    for (int i = 0; i < sends.length; i++) {
      final span = at(i, 1) - at(i, 0);
      final send = sends[i], route = tracks[holder];
      final leaves = reach.containsKey(send);
      final before = reach[send] ?? route?.length ?? 0;
      if (send.kind == 'Rebound') {
        // Up from the rim and down into someone's hands, or to the floor.
        final start = times.last.$2;
        final air = (send.to == null ? 1250 : 860) / duration;
        times.add((start, min(at(i, send.to == null ? 1 : .92), start + air)));
        holder = send.to;
        continue;
      }
      var start = at(i, before > 0 ? .55 : 0);
      if (send.kind == 'Shot' && holder != null && route != null) {
        final distance = (send.points.last - spot(holder, start, i)!).distance;
        final hand = layups[send];
        final air = hand != null
            ? .41
            : sqrt(8 * (.65 + .13 * distance) / 9.81);
        start =
            at(i, 1) -
            min(
              span * (hand != null ? .24 : (send.missed ? .7 : .52)),
              air * 1000 / duration,
            );
        // Someone who goes on afterwards needs time for that.
        if (leaves) start = min(start, at(i, .4));
        (_contacts[holder] ??= []).add((
          start,
          min(start - at(i, 0), 550 / duration),
          hand == null
              ? const Offset(.165, .29)
              : Offset(hand == 0 ? -.2 : .2, .31),
        ));
      }
      var end = leaves && send.kind == 'Shot'
          ? min(at(i, 1), start + span * .52)
          : at(i, 1);
      if ((send.kind == 'Pass' || send.kind == 'Handoff') &&
          route != null &&
          holder != null) {
        final moving = before > .05;
        start = at(i, moving ? .67 : .36);
        // Pass early enough to pause afterwards without a faster run.
        if (leaves && !moving && send.kind == 'Pass')
          start = max(
            at(i, 0) + min(.36 * span, 350 / duration),
            start - 500 / duration,
          );
        final target = tracks[send.to];
        final distance =
            ((spot(send.to, end, i + 1) ?? send.points.last) -
                    spot(holder, start, i)!)
                .distance;
        final air = (.22 + distance / 11) * 1000 / duration;
        end = min(end - span * .085, start + air);
        final handoff = send.kind == 'Handoff';
        if (handoff) {
          // Choose the closest reachable meeting in this action's slot.
          var best = double.infinity;
          for (int k = 0; k <= 64; k++) {
            // Someone who goes on afterwards needs time for that.
            final u = at(i, .22 + (leaves ? .4 : .65) * k / 64);
            final gap =
                ((spot(send.to, u, i + 1) ?? send.points.last) -
                        spot(holder, u, i)!)
                    .distance;
            final cost = (gap - .94).abs() + .025 * (k / 64 - .5).abs();
            if (cost < best) {
              best = cost;
              final half = min(
                .09 * span,
                (65 + min(160, max(0, gap - 1.1) * 70)) / duration,
              );
              start = u - half;
              end = u + half;
            }
          }
        }
        final d =
            (spot(send.to, end, i + 1) ?? send.points.last) -
            spot(holder, start, i)!;
        final offer = handoff
            ? (d.distance * .47).clamp(.24, .545).toDouble()
            : null;
        if (d.distance > .05) {
          (_passes[holder] ??= []).add((
            time: start,
            angle: bearingOf(d),
            before: min(
              520 / duration,
              handoff || leaves && !moving
                  ? start - at(i, 0)
                  : span * (moving ? .17 : .35),
            ),
            after: min(
              355 / duration,
              handoff ? at(i, 1) - start : end - start,
            ),
            offer: offer,
            sending: true,
            bounce: send.bounce,
            toward: null,
          ));
          if (send.to != null && target != null) {
            (_passes[send.to!] ??= []).add((
              time: end,
              angle: bearingOf(-d),
              before: min(
                510 / duration,
                handoff ? end - at(i, 0) : end - start,
              ),
              offer: offer,
              after: min(360 / duration, at(i, 1) - end),
              sending: false,
              bounce: send.bounce,
              toward: null,
            ));
          }
        }
      }
      times.add((start, end));
      // Go half a second after a pass, or less when little time is left, once
      // a handoff is over or once a jump has landed.
      if (leaves)
        switch (send.kind) {
          case 'Pass':
            route!.leave(before, start, min(500 / duration, (1 - start) / 4));
          case 'Handoff':
            route!.leave(before, end);
          default:
            route!.leave(before, start + min((1 - start) / 2, 260 / duration));
        }
      holder = sends[i].to;
    }
    holder = initial;
    for (final (i, send) in sends.indexed) {
      final (start, end) = times[i];
      _look(
        holder,
        send.to,
        send.points.last,
        start,
        end,
        close: send.kind == 'Handoff',
        shot: send.kind == 'Shot',
      );
      // Off the rim, everybody turns to the ball.
      if (send.kind == 'Rebound') {
        for (final p in stage.items.where((p) => player(p.kind))) {
          final t = tracks[p.id]!, away = send.points.first - t.at(end);
          if (away.distance < .3) continue;
          (_looks[p.id] ??= []).add((
            t.length > .05 ? max(.8, start) : start - .1,
            1,
            bearingOf(away),
          ));
        }
      }
      holder = send.to;
    }
    if (exchange)
      _look(
        holder,
        taker?.id,
        taker?.pos ?? next!.loose!,
        .75,
        1,
        source: resting,
      );
    // Someone about to pass at the start of the next slide turns there early.
    final nextTransfer = next?.lines.where((l) => flight(l.kind)).firstOrNull;
    if (nextTransfer != null && next!.owner != null) {
      final from = next!.find(next!.owner)!;
      final goes = next!.lines
          .takeWhile((l) => l != nextTransfer)
          .any((l) => l.from == from.id && !flight(l.kind));
      final d =
          (next!.find(nextTransfer.to)?.pos ?? nextTransfer.points.last) -
          from.pos;
      if (!goes && d.distance > .01)
        (_looks[from.id] ??= []).add((
          (tracks[from.id]?.length ?? 0) > 0 ? .86 : .7,
          1,
          bearingOf(d),
        ));
    }
    holder = initial;
    Offset? loose = stage.loose;
    for (int i = 0; i < sends.length; i++) {
      final l = sends[i];
      final (start, end) = times[i];
      final source = location(holder, start, loose ?? l.points.first)!;
      final dest = location(l.to, end, off[l]?.points.first ?? l.points.last)!;
      final r = Track.line([
        source,
        if (!layups.containsKey(l))
          ...l.points.skip(1).take(l.points.length - 2),
        dest,
      ], l.straight);
      transfers.add((
        start: start,
        end: end,
        path: r,
        from: holder,
        to: l.to,
        kind: l.kind,
        finishHand: layups[l],
        bounce: l.bounce || l.kind == 'Rebound' && l.to == null,
      ));
      if (l.kind == 'Rebound') {
        rebounds[sends[i - 1]] = r;
        holder = l.to;
        loose = dest;
        continue;
      }
      if (!layups.containsKey(l)) paths[l] = r;
      // The editor shows a pass as if the passer stayed, so that drawing or
      // editing a later run never touches it.
      if (drawn && next == null && reach.containsKey(l)) {
        final after = stage.lines.indexOf(l);
        paths[l] = TransitionPlan(
          Stage()
            ..items = stage.items
            ..owner = stage.owner
            ..loose = stage.loose
            ..lines = [
              for (final (k, x) in stage.lines.indexed)
                if (k <= after || x.from != holder || flight(x.kind)) x,
            ],
          null,
          facing,
          duration,
          screeners,
          elapsed,
          false,
        ).paths[l]!;
      }
      holder = l.to;
      loose = dest;
    }
    if (exchange) {
      transfers.add((
        start: .75,
        end: 1.0,
        path: Track([
          location(holder, .75, loose)!,
          taker == null
              ? next!.loose!
              : location(taker.id, 1, grip(taker.pos, taker.bearing))!,
        ]),
        from: holder,
        to: taker?.id,
        kind: 'Pass',
        finishHand: null,
        bounce: false,
      ));
    }
    var since = 0.0;
    holder = initial;
    for (final f in transfers) {
      _carry(holder, since, f.start, f.kind);
      since = f.end;
      holder = f.to;
    }
    _carry(holder, since, 1, null);
  }

  // Passer and receiver turn to each other while the ball is on its way.
  void _look(
    String? from,
    String? to,
    Offset spot,
    double start,
    double end, {
    Offset? source,
    bool close = false,
    bool shot = false,
  }) {
    final a = tracks[from]?.at(start) ?? source,
        b = tracks[to]?.at(end) ?? spot;
    if (a == null || (b - a).distance < .01) return;
    if (from != null)
      (_looks[from] ??= []).add((
        shot ? start - .35 : start - .2,
        shot
            ? end
            : close
            ? end + .16
            : start + .12,
        bearingOf(b - a),
      ));
    if (to != null)
      (_looks[to] ??= []).add((
        close ? start - .1 : max(start - .1, end - .5),
        end + .08,
        bearingOf(a - b),
      ));
  }

  static const _steps = 96;

  /// The way someone faces. They turn smoothly towards where they are going,
  /// and otherwise face the ball they await, or the way the coach turned them.
  double bearing(String id, double t) {
    final table = _bearings[id] ??= _turns(id);
    final k = t.clamp(0, 1) * _steps, i = min(k.floor(), _steps - 1);
    return table[i] + (table[i + 1] - table[i]) * (k - i);
  }

  List<double> _turns(String id) {
    final track = tracks[id]!;
    var rest = stage.find(id)?.bearing ?? 0;
    final looks = _looks[id] ?? const [];
    final goes =
        track.length > .05 &&
        !slidesLaterally.contains(id) &&
        !retreats.contains(id);
    // About a tenth of a second to turn most of the way.
    final ease = 1 - exp(-duration / _steps / 95);
    var now = facing[id] ?? rest;
    if (screeners.contains(id)) rest = now;
    final out = [now];
    for (int i = 1; i <= _steps; i++) {
      final t = i / _steps;
      var goal = rest;
      final waits = track.rests(t);
      if (waits && t >= track.stops.first.$1) {
        goal = now;
      } else if (goes && !waits) {
        final near = min(1.0, t + .03);
        final d = track.at(near) - track.at(near - .03);
        goal = d.distance > 1e-6 ? bearingOf(d) : now;
      }
      for (final (from, to, way) in looks) {
        // Runners keep running forwards until the pass that opens a slide.
        if (t >= from &&
            t <= to &&
            (!goes || waits || from >= .8 || _contacts.containsKey(id)))
          goal = way;
      }
      now += wrap(goal - now) * ease;
      out.add(now);
    }
    return out;
  }

  // Turn the trunk separately so a cutter can show both hands without
  // changing stride. Pick the turning direction once, even on a bend.
  ExchangePose? exchangePose(String id, double t) {
    final list = _passes[id];
    if (list == null) return null;
    // Where a catch overlaps the next pass, one pose fades into the other.
    ExchangePose? out;
    var keep = 0.0, sum = 0.0, turns = 0.0, reaches = 0.0;
    for (final x in list) {
      final dt = t - x.time;
      if (dt <= -x.before || dt >= x.after) continue;
      double ease(double u) => u * u * (3 - 2 * u);
      final weight = ease(1 - dt.abs() / (dt < 0 ? x.before : x.after));
      final seconds = dt * duration / 1000;
      final reach = (1 - seconds.abs() / (x.sending ? .185 : .21))
          .clamp(0, 1)
          .toDouble();
      final at = bearing(id, x.time);
      final turn = ((x.toward ?? at + wrap(x.angle - at)) - bearing(id, t))
          .clamp(-1.68, 1.68)
          .toDouble();
      if (out == null || weight > out.weight) {
        out = (
          turn: turn,
          weight: weight,
          extension: ease(reach),
          dt: seconds,
          offer: x.offer,
          sending: x.sending,
          bounce: x.bounce,
        );
      }
      keep *= 1 - weight;
      if (sum == 0) keep = 1 - weight;
      sum += weight;
      turns += turn * weight;
      reaches += ease(reach) * weight;
    }
    if (out == null || sum <= 0) return out;
    return (
      turn: turns / sum,
      weight: 1 - keep,
      extension: reaches / sum,
      dt: out.dt,
      offer: out.offer,
      sending: out.sending,
      bounce: out.bounce,
    );
  }

  Offset? location(String? id, double t, Offset? fallback) {
    final track = tracks[id];
    if (track == null || id == null) return fallback;
    final p = track.at(t), angle = bearing(id, t);
    var result = grip(p, angle);
    final beat = dribble(t);
    if (beat != null && beat.owner == id) {
      final share = leftShare(beat, t);
      if (share > 0)
        result =
            result -
            ahead(angle + pi / 2) * (.7 * share) +
            ahead(angle) * (1.04 * share * (1 - share));
    }
    if (exchangePose(id, t) case final x?) {
      final forward = x.offer ?? .32 + (x.sending ? .33 : .218) * x.extension;
      final yaw = angle + x.turn * x.weight;
      result = Offset.lerp(grip(p, yaw), p + ahead(yaw) * forward, x.weight)!;
    }
    for (final (moment, lead, target)
        in _contacts[id] ?? const <(double, double, Offset)>[]) {
      if (t > moment || t < moment - lead || lead <= 0) continue;
      final u = (1 - (moment - t) / lead).clamp(0, 1).toDouble();
      result = Offset.lerp(
        result,
        p + ahead(angle + pi / 2) * target.dx + ahead(angle) * target.dy,
        u * u * (3 - 2 * u),
      )!;
    }
    return result;
  }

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
    var facing = <String, double>{}, screeners = <String>{};
    for (int i = 0; i < p.slides.length; i++) {
      final s = p.slides[i], last = i == p.slides.length - 1;
      final next = last ? null : p.slides[i + 1], length = 2400 / s.rate;
      var plan = TransitionPlan(s, next, facing, length, screeners, ms);
      if (i == 0) {
        // Whoever passes in the first instant already looks that way.
        final first = plan.transfers.firstOrNull;
        final giver = plan.tracks[first?.from];
        if (first != null && first.start == 0 && giver != null) {
          final d = first.path.samples.last - giver.at(0);
          facing = {first.from!: bearingOf(d)};
          plan = TransitionPlan(s, next, facing, length, screeners, ms);
        }
      }
      if (plans.isNotEmpty) _carry(plans.last, plan);
      plans.add(plan);
      facing = {for (final id in plan.tracks.keys) id: plan.bearing(id, 1)};
      screeners = {
        for (final l in s.lines)
          if (l.kind == 'Screen') ?l.from,
        for (final id in screeners)
          if ((plan.tracks[id]?.length ?? 0) <= .05) id,
      };
      if (!last || s.lines.isNotEmpty || i == 0) ms += 2400 / s.rate;
      ends.add(ms);
    }
    _highlights();
  }

  void _highlights() {
    if (plans.every((p) => p.stage.highlights.isEmpty)) return;
    final texts = [
      for (final p in plans)
        {for (final h in p.stage.highlights) h: jsonEncode(h)},
    ];
    for (final (i, p) in plans.indexed) {
      // A last slide that takes no time shows everything at once.
      final still = i > 0 && ends[i] == ends[i - 1];
      for (final MapEntry(key: h, value: text) in texts[i].entries) {
        if (i > 0 && !still && !texts[i - 1].containsValue(text)) {
          p.appear.add(h);
        }
        if (i < plans.length - 1 && !texts[i + 1].containsValue(text)) {
          p.vanish.add(h);
        }
      }
    }
  }

  // A catch just before a slide ends would leave the catcher only a moment
  // to bring the ball back in. Let it settle into the next slide instead,
  // fading into the next pass if one begins.
  static void _carry(TransitionPlan from, TransitionPlan to) {
    const settle = 360.0;
    for (final MapEntry(key: id, value: list) in from._passes.entries) {
      if (!to.tracks.containsKey(id)) continue;
      for (final (k, x) in list.indexed) {
        final used = x.after * from.duration;
        if (x.sending ||
            x.time + x.after < 1 - 1e-9 ||
            used >= settle - 1e-6 ||
            x.time >= 1) {
          continue;
        }
        final after = settle;
        final at = from.bearing(id, x.time);
        final toward = x.toward ?? at + wrap(x.angle - at);
        list[k] = (
          time: x.time,
          angle: x.angle,
          before: x.before,
          after: after / from.duration,
          offer: x.offer,
          sending: false,
          bounce: x.bounce,
          toward: x.toward,
        );
        (to._passes[id] ??= []).insert(0, (
          time: -used / to.duration,
          angle: x.angle,
          before: 0,
          after: after / to.duration,
          offer: x.offer,
          sending: false,
          bounce: x.bounce,
          toward: toward,
        ));
      }
    }
  }

  /// The captions of [p] on its playback clock, [ms] long at speed 1.
  Captions captions(Play p, [double? ms]) => Captions([
    for (int i = 0; i < ends.length; i++)
      (
        (i == 0 ? 0 : ends[i - 1]) / 1000 / p.rate,
        ends[i] / 1000 / p.rate,
        p.slides[i].caption,
      ),
  ], (ms ?? total) / 1000 / p.rate);

  /// Where the players and the ball go during slide [i], on the court.
  Iterable<Offset> spots(int i) sync* {
    final plan = plans[i];
    for (int k = 0; k <= 5; k++) {
      final u = k / 5;
      for (final track in plan.tracks.values) {
        yield track.at(u);
      }
      if (plan.ball(u) case final ball?) yield ball;
    }
  }

  (int, double) sample(double ms) {
    for (int i = 0; i < ends.length; i++) {
      final start = i == 0 ? 0.0 : ends[i - 1];
      if (ms < ends[i])
        return (i, ((ms - start) / (ends[i] - start)).clamp(0, 1).toDouble());
    }
    // A last slide without actions only shows where everyone ended.
    final n = ends.length;
    return (n - 1, n > 1 && ends[n - 1] == ends[n - 2] ? 0 : 1);
  }
}
