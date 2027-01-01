import 'filing.dart';
import 'dart:convert';
import 'dart:math';
import 'dart:ui';
import 'dart:typed_data';
import 'package:image/image.dart' as jpeg;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'acting.dart';
import 'arena.dart';
import 'model.dart';

enum Contact { planted, pivot, lifted }

enum Hold {
  chest,
  hip,
  fake,
  sweep,
  hook,
  release,
  empty,
  gather,
  set,
  guard,
  layup;

  bool get released => this == Hold.release || this == Hold.layup;
}

const origin = Offset(7.5, 4.6);
const degree = pi / 180;
double mix(double a, double b, double t) => a + (b - a) * t;
// Preserve the authored direction of an exact half turn when reflected.
double rotation(double a, double b) {
  final delta = b - a;
  return delta.abs() == 180 ? delta * degree : wrap(delta * degree);
}

double turn(double a, double b, double t) => a + rotation(a, b) * t / degree;

class Shoe {
  // The anchor is at the toe. It is independent of the ankle and heel.
  Offset toe;
  double angle;
  Contact contact;
  Shoe(double x, double z, this.angle, [this.contact = Contact.planted])
    : toe = Offset(x, z);
  bool get lifted => contact == Contact.lifted;
  Shoe mirror() => Shoe(-toe.dx, toe.dy, -angle, contact);
  Json toJson() => {...coords(toe), 'angle': angle, 'contact': contact.name};
  factory Shoe.parse(Json j) {
    final p = position(j);
    return Shoe(
      p.dx,
      p.dy,
      number(j, 'angle', -180, 180),
      Contact.values.byName(j['contact']),
    );
  }
}

double number(Json j, String key, double low, double high) {
  final value = (j[key] as num).toDouble();
  if (!value.isFinite || value < low || value > high)
    throw FormatException('Invalid $key');
  return value;
}

class Moment {
  String name, note;
  List<Shoe> feet;
  double yaw, weight, bend, seconds, twist, rise;
  Hold hold;
  Caption? caption;
  Moment(
    this.name,
    Shoe left,
    Shoe right, {
    this.note = '',
    this.yaw = 0,
    this.weight = .5,
    this.bend = .5,
    this.seconds = .42,
    this.twist = 0,
    this.rise = .12,
    this.hold = Hold.chest,
    this.caption,
  }) : feet = [left, right];
  Moment copy() => Moment.parse(toJson());
  Moment mirror() => Moment(
    name,
    feet[1].mirror(),
    feet[0].mirror(),
    note: note,
    yaw: -yaw,
    weight: 1 - weight,
    bend: bend,
    seconds: seconds,
    twist: -twist,
    rise: rise,
    hold: hold,
    caption: caption == null ? null : Caption.read(Caption.write(caption)),
  );
  Json toJson() => {
    'name': name,
    'note': note,
    'feet': feet.map((f) => f.toJson()).toList(),
    'yaw': yaw,
    'weight': weight,
    'bend': bend,
    'seconds': seconds,
    'twist': twist,
    'rise': rise,
    'hold': hold.name,
    ...Caption.write(caption),
  };
  factory Moment.parse(Json j) => Moment(
    j['name'],
    Shoe.parse(j['feet'][0]),
    Shoe.parse(j['feet'][1]),
    note: j['note'],
    yaw: number(j, 'yaw', -180, 180),
    weight: number(j, 'weight', 0, 1),
    bend: number(j, 'bend', 0, 1),
    seconds: number(j, 'seconds', .12, 3),
    twist: number(j, 'twist', -70, 70),
    rise: number(j, 'rise', .03, .4),
    hold: Hold.values.byName(j['hold']),
    caption: Caption.read(j),
  );
}

const viewSpeeds = <double>[.25, .5, .75, 1, 1.5];

class Orbit {
  double angle, tilt, zoom, speed, start, end;
  bool loop;
  bool guides, footprints, defender, mirrored;

  /// What a close view looks at.
  String focus;

  /// How the 3D view looks: empty for the first style, as in [Look].
  String style;
  Orbit({
    this.style = '',
    this.focus = 'feet',
    this.speed = 1,
    this.start = 0,
    this.end = 1,
    this.loop = false,
    this.angle = -.54,
    this.tilt = .25,
    this.zoom = 1,
    this.guides = true,
    this.footprints = true,
    this.defender = false,
    this.mirrored = false,
  });
  Json toJson() => {
    'angle': angle,
    'tilt': tilt,
    'zoom': zoom,
    'guides': guides,
    'footprints': footprints,
    'defender': defender,
    'mirrored': mirrored,
    'speed': speed,
    'start': start,
    'end': end,
    'loop': loop,
    if (focus != 'feet') 'focus': focus,
    if (style.isNotEmpty) 'style': style,
  };
  factory Orbit.parse(Json j) {
    final view = Orbit(
      angle: number(j, 'angle', -1e6, 1e6),
      tilt: number(j, 'tilt', .06, 1.55),
      zoom: number(j, 'zoom', .65, 3.6),
      speed: number(j, 'speed', .25, 1.5),
      start: number(j, 'start', 0, 1),
      end: number(j, 'end', 0, 1),
      guides: j['guides'],
      footprints: j['footprints'],
      defender: j['defender'],
      mirrored: j['mirrored'],
      loop: j['loop'],
      focus: const ['hands', 'court'].contains(j['focus'])
          ? j['focus']
          : 'feet',
      style: Look.known(j['style']),
    );
    if (!viewSpeeds.contains(view.speed) || view.end - view.start < .025)
      throw const FormatException('Invalid playback settings');
    return view;
  }
  Orbit copy() => Orbit(
    speed: speed,
    start: start,
    end: end,
    loop: loop,
    angle: angle,
    tilt: tilt,
    zoom: zoom,
    guides: guides,
    footprints: footprints,
    defender: defender,
    mirrored: mirrored,
    focus: focus,
    style: style,
  );
  void cameraFrom(Orbit source) {
    angle = source.angle;
    tilt = source.tilt;
    zoom = source.zoom;
    focus = source.focus;
  }

  void preset(String view) {
    angle = switch (view) {
      'Side' => pi / 2,
      'Behind' || 'Above' || 'Court' => pi,
      'Feet' || 'Hands' => -.42,
      _ => 0,
    };
    tilt = view == 'Above'
        ? 1.54
        : view == 'Court'
        ? .8
        : view == 'Feet'
        ? .44
        : view == 'Hands'
        ? .16
        : .21;
    zoom = view == 'Feet' || view == 'Hands' ? 2.60 : 1;
    focus = view == 'Hands'
        ? 'hands'
        : view == 'Court'
        ? 'court'
        : 'feet';
  }
}

/// What a coach keeps in a library and shares as a file: a move or a movement,
/// with the view it opens in and the picture on its card.
/// Something with a file of its own beside the plays.
abstract class Item with Filed {
  String id = uid();
  @override
  String name;
  Item(this.name);
  Json toJson();
}

abstract class Work extends Item {
  Work(super.name);
  Orbit get view;

  /// Which packaged picture belongs to it. Only ready-made ones have one.
  int? example;
  Uint8List? cover;
  bool customCover = false;
  void refreshCover() {
    if (!customCover) cover = null;
  }

  void setCover(Uint8List? bytes, {bool custom = true}) {
    cover = bytes;
    customCover = custom && bytes != null;
  }

  Json get art => {
    if (cover case final bytes?)
      'cover': {'custom': customCover, 'jpeg': base64Encode(bytes)},
  };
  void readArt(Json j) {
    if (!j.containsKey('cover')) return;
    final art = j['cover'] as Json, code = art['jpeg'] as String;
    if (code.length > 900000)
      throw const FormatException('Thumbnail too large');
    final data = base64Decode(code);
    final info = jpeg.JpegDecoder().startDecode(data);
    if (info == null ||
        info.width != 640 ||
        info.height != 360 ||
        data[data.length - 2] != 255 ||
        data.last != 217) {
      throw const FormatException('Invalid thumbnail');
    }
    setCover(data, custom: art['custom']);
  }
}

class Exercise extends Work {
  String description, keyPoint, mistake, category;
  int level = 0;
  bool drill = false;
  bool rightHanded;
  @override
  Orbit view = Orbit();
  List<Moment> steps;
  @override
  Iterable<String> get notes => [
    description,
    keyPoint,
    mistake,
    for (final m in steps) ...[
      m.name,
      m.note,
      if (m.caption case final c?) c.text,
    ],
  ].where((t) => t.isNotEmpty);
  Exercise(
    super.name,
    this.steps, {
    this.description = '',
    this.keyPoint = '',
    this.mistake = '',
    this.category = 'My moves',
    this.rightHanded = false,
  });
  @override
  Json toJson() => {
    'footwork': 2,
    'id': id,
    if (level > 0) 'level': level,
    if (drill) 'drill': true,
    ...filing,
    ...art,
    'settings': view.toJson(),
    'rightHanded': rightHanded,
    'name': name,
    'description': description,
    'keyPoint': keyPoint,
    'mistake': mistake,
    'category': category,
    'steps': steps.map((m) => m.toJson()).toList(),
  };
  factory Exercise.decode(String text) {
    try {
      return Exercise._read(text);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Incomplete footwork file');
    }
  }

  factory Exercise._read(String text) {
    final j = jsonDecode(text) as Json;
    final legacy = j['footwork'] == 1;
    if ((!legacy && j['footwork'] != 2) || (j['name'] as String).trim().isEmpty)
      throw const FormatException('Invalid move');
    final raw = j['steps'] as List;
    if (raw.length > 500 || raw.any((m) => (m['feet'] as List).length != 2))
      throw const FormatException('Invalid steps');
    final steps = raw.map((m) => Moment.parse(m)).toList();
    if (steps.isEmpty ||
        steps.any(
          (m) =>
              m.feet.any((s) => s.toe.distance > 3) ||
              (m.feet[0].toe - m.feet[1].toe).distance > 1.16,
        ))
      throw const FormatException('Out of reach');
    final move = Exercise(
      j['name'],
      steps,
      description: j['description'],
      keyPoint: j['keyPoint'],
      mistake: j['mistake'],
      category: j['category'],
      rightHanded: legacy ? j['rightHanded'] ?? false : j['rightHanded'],
    );
    if (!legacy) {
      move.readArt(j);
      move.readFiling(j);
      move.level = j['level'] ?? 0;
      move.drill = j['drill'] ?? false;
      if (move.level < 0 || move.level > 3)
        throw const FormatException('Unknown difficulty');
      final id = j['id'] as String;
      if (!validId(id)) throw const FormatException('Invalid move ID');
      move
        ..id = id
        ..view = Orbit.parse(j['settings']);
    }
    return move;
  }
  static bool validId(String id) => RegExp(r'^[a-f0-9]{32}$').hasMatch(id);
  // A transfer preserves identity. A duplicate starts a new edit history.
  String bundle() {
    if (!view.mirrored) return jsonEncode(this);
    final reflected = copy(mirror: true)..id = id;
    return jsonEncode(reflected);
  }

  Exercise copy({bool mirror = false}) {
    final result = Exercise.decode(jsonEncode(this))..id = uid();
    if (mirror) {
      result.view.mirrored = false;
      result.steps = steps.map((m) => m.mirror()).toList();
      result.rightHanded = !rightHanded;
    }
    return result;
  }

  /// Takes over everything a coach can edit, but not the camera.
  void restore(Exercise other) {
    name = other.name;
    description = other.description;
    keyPoint = other.keyPoint;
    mistake = other.mistake;
    rightHanded = other.rightHanded;
    steps = other.steps;
    cover = other.cover;
    customCover = other.customCover;
  }

  /// A lesson in the coach's own language, so that copies and videos are too.
  Exercise speak(String Function(String) tr) {
    name = tr(name);
    description = tr(description);
    keyPoint = tr(keyPoint);
    mistake = tr(mistake);
    for (final m in steps) {
      m.name = tr(m.name);
      m.note = tr(m.note);
    }
    return this;
  }

  double at(int index) => steps.take(index).fold(0.0, (n, m) => n + m.seconds);
  double get duration => at(steps.length);
  int index(double t) {
    var end = 0.0;
    for (final (i, m) in steps.indexed) {
      end += m.seconds;
      if (t < end - 1e-8) return i;
    }
    return steps.length - 1;
  }
}

Exercise upUnder() {
  Shoe pivot(double a) => Shoe(.17, 0, a, Contact.pivot);
  return Exercise(
    'Up and under',
    [
      Moment(
        'Seal',
        Shoe(.4, -.46, 106),
        pivot(119),
        yaw: 114,
        twist: 18,
        weight: .72,
        bend: .72,
        hold: Hold.hip,
        seconds: .56,
        note: 'Catch on two feet. Load the pivot and look over the shoulder.',
      ),
      Moment(
        'Square up',
        Shoe(-.32, .08, -20),
        pivot(8),
        yaw: -7,
        weight: .61,
        bend: .74,
        seconds: .32,
        note: 'Open the free foot. Keep the pivot toe on its mark.',
      ),
      Moment(
        'Show',
        Shoe(-.32, .08, -20),
        pivot(8),
        yaw: -7,
        bend: .18,
        hold: Hold.fake,
        seconds: .3,
        note: 'Eyes and ball go up. Keep both shoes down.',
      ),
      Moment(
        'Duck',
        Shoe(-.32, .08, -20),
        pivot(8),
        yaw: -7,
        weight: .72,
        twist: -31,
        bend: .94,
        hold: Hold.sweep,
        seconds: .39,
        note: 'Stay compact as the defender rises.',
      ),
      Moment(
        'Step through',
        Shoe(-.41, -.56, -24),
        pivot(-16),
        yaw: -36,
        twist: 18,
        weight: .22,
        bend: .69,
        hold: Hold.sweep,
        seconds: .24,
        note: 'Get past the high shoulder and transfer onto the free foot.',
      ),
      Moment(
        'Extend',
        Shoe(-.41, -.56, -24),
        Shoe(.04, -.23, -18, Contact.lifted),
        yaw: -24,
        twist: 19,
        weight: .12,
        bend: .25,
        hold: Hold.hook,
        seconds: .24,
        note: 'Drive up off the step. The pivot stays in the air.',
      ),
      Moment(
        'Release',
        Shoe(-.39, -.69, -13, Contact.lifted),
        Shoe(.0, -.52, 4, Contact.lifted),
        yaw: -9,
        bend: .08,
        hold: Hold.release,
        rise: .23,
        seconds: .28,
        note: 'Let the ball go before landing.',
      ),
      Moment(
        'Land',
        Shoe(-.41, -.8, -12),
        Shoe(.02, -.75, 7),
        yaw: 0,
        hold: Hold.empty,
        bend: .81,
        seconds: .32,
        note: 'Land on two feet and absorb the floor.',
      ),
      Moment(
        'Recover',
        Shoe(-.41, -.8, -12),
        Shoe(.02, -.75, 7),
        hold: Hold.empty,
        bend: .39,
        seconds: .68,
      ),
    ],
    category: 'Post',
    description: 'Counter a defender who jumps at the first shot fake.',
    keyPoint: 'Turn on the ball of one foot. Sell the shot with your eyes.',
    mistake: 'Hopping on the fake or replanting the pivot before release.',
  );
}

Vector3 _forward(double yaw) => Vector3(sin(yaw), 0, -cos(yaw));
Vector3 _right(double yaw) => Vector3(cos(yaw), 0, sin(yaw));
Vector3 _point(Offset p, double h) =>
    Vector3(origin.dx + p.dx, h, origin.dy + p.dy);
Vector3 _lerp(Vector3 a, Vector3 b, double t) => a + (b - a) * t;

Offset stanceCentre(Moment m) => (m.feet[0].toe + m.feet[1].toe) * .5;

/// Turn an ink stroke into ordinary editable step slides. The lead shoe opens
/// the stance before the trail shoe closes it. A reversal swaps their roles.
List<Moment> traceSteps(Moment first, List<Offset> ink) {
  final origin = stanceCentre(first);
  final knots = [origin];
  for (final p in ink) {
    if ((knots.last - p).distance > .095) knots.add(p);
  }
  if (knots.length < 2) return [];
  if ((knots.last - ink.last).distance < .095) knots.last = ink.last;
  final line = Track.line(knots);
  final result = <Moment>[];
  final across = ahead(first.yaw * degree + pi / 2);
  final forward = ahead(first.yaw * degree);
  final width = first.hold == Hold.guard ? .27 : .205;
  var m = first;
  final n = (line.length / .37).ceil().clamp(1, 100);
  for (int j = 1; j <= n; j++) {
    final center = line.at(j / n);
    final delta = center - stanceCentre(m);
    final sideways = delta.dx * across.dx + delta.dy * across.dy;
    final aheadBy = delta.dx * forward.dx + delta.dy * forward.dy;
    final lead = sideways.abs() > .045
        ? (sideways > 0 ? 1 : 0)
        : (m.weight > .5 ? 0 : 1);
    final goals = [center - across * width, center + across * width];
    if (goals.any((p) => p.distance > 2.99)) break;
    for (final i in [lead, 1 - lead]) {
      final last = j == n && i != lead;
      final target = goals[i];
      if ((target - m.feet[i].toe).distance < .01) continue;
      final span = (target - m.feet[1 - i].toe).distance;
      if (span > 1.15 || span < .16) return result;
      final next = m.copy()
        ..name = ''
        ..note = ''
        ..hold = first.hold == Hold.guard ? Hold.guard : Hold.empty
        ..weight = last
            ? .5
            : i == 0
            ? .3
            : .7
        ..bend = last
            ? .58
            : first.hold == Hold.guard
            ? .78
            : .51
        ..seconds = last
            ? .42
            : (.165 + delta.distance * .19 + (aheadBy < 0 ? .035 : 0))
        ..twist = last ? 0 : (i == 0 ? 1 : -1) * aheadBy * 22;
      for (final shoe in next.feet) {
        shoe.contact = Contact.planted;
      }
      next.feet[i]
        ..toe = target
        ..angle = wrap((first.yaw + (i == 0 ? -8 : 8)) * degree) / degree;
      result.add(next);
      m = next;
    }
  }
  return result;
}

class Study {
  final Exercise move;
  final bool mirrored;
  Study(this.move, {this.mirrored = false});
  Moment moment(int i) => mirrored ? move.steps[i].mirror() : move.steps[i];
  double get sign => mirrored != move.rightHanded ? -1 : 1;
  static bool turnsOnToe(Shoe f, Shoe g) =>
      !f.lifted &&
      !g.lifted &&
      (f.toe - g.toe).distance <= .002 &&
      rotation(f.angle, g.angle).abs() > .01;

  /// How far slide [i] has come. A shot fake is held for a beat, so that the
  /// defender has something to bite on before the counter.
  double progress(int i, double t) {
    final u = ((t - move.at(i)) / move.steps[i].seconds).clamp(0.0, 1.0);
    return move.steps[i].hold == Hold.fake
        ? ((u - .26) / .74).clamp(0.0, 1.0)
        : u;
  }

  // Interpolate a free step around the supporting toe. A planted foot
  // never follows the hips. A pivot rotates about its ground contact.
  Foot foot(int side, Moment a, Moment b, double u, {Moment? previous}) {
    final f = a.feet[side], g = b.feet[side], other = 1 - side;
    final step = (f.toe - g.toe).distance > .002;
    final pivot = turnsOnToe(f, g);
    // During a running exchange the old foot still bears weight while
    // the other leg swings. Roll the heel up before the toe leaves.
    final departing = !f.lifted && g.lifted;
    final exchange = departing && a.feet[other].lifted && !b.feet[other].lifted;
    final push = exchange
        ? .61
        : departing
        ? .16
        : 0.0;
    final air = ((u - push) / (1 - push)).clamp(0.0, 1.0);
    final landing = f.lifted && !g.lifted;
    // The leg swings through quickly, then brakes before accepting load.
    final phase = landing
        ? air * air
        : departing
        ? air * (2 - air)
        : smooth(air);
    final travel = departing || f.lifted
        ? smooth(air)
        : smooth((u - (pivot ? .06 : .105)) / (pivot ? .87 : .75));
    final yaw = turn(f.angle, g.angle, travel) * degree;
    var anchor = Offset.lerp(f.toe, g.toe, travel)!;
    final axis = a.feet[other].toe;
    if (step &&
        (axis - b.feet[other].toe).distance < .002 &&
        !a.feet[other].lifted) {
      final v = f.toe - axis, w = g.toe - axis;
      var arc = wrap(w.direction - v.direction);
      if ((arc.abs() - pi).abs() < 1e-7) {
        final body = rotation(a.yaw, b.yaw);
        arc = body == 0 ? pi * sign : pi * body.sign;
      }
      if (arc.abs() > .55)
        anchor =
            axis +
            Offset.fromDirection(
              v.direction + arc * travel,
              mix(v.distance, w.distance, travel),
            );
    }
    final swing = sin(pi * travel);
    double clearance(Moment m) =>
        m.rise + (m.hold == Hold.layup && side == (sign < 0 ? 1 : 0) ? .22 : 0);
    final h =
        mix(f.lifted ? clearance(a) : 0, g.lifted ? clearance(b) : 0, phase) +
        (step && !f.lifted && !g.lifted
            ? (a.hold == Hold.guard ? .046 : .105) * swing
            : 0);
    // Land on the forefoot after a jump. The heel settles over the first
    // 85 ms of the next slide, so scrubbing through contact stays continuous.
    double impact(Moment? from, Moment to) {
      if (from == null || !from.feet[side].lifted || to.feet[side].lifted)
        return 0;
      return from.feet.every((shoe) => shoe.lifted) ? .21 : .038;
    }

    double rest(Shoe x) => x.lifted
        ? .34
        : x.contact == Contact.pivot
        ? .035
        : 0;
    final roll = departing
        ? smooth(u / (push + .12))
        : landing
        ? smooth((u - .22) / .76)
        : smooth(u);
    final pitch =
        mix(rest(f), rest(g), roll) +
        impact(previous, a) *
            (1 - smooth(u * a.seconds / min(.085, a.seconds))) +
        impact(a, b) * smooth(u) +
        (departing ? .16 * sin(pi * air) : 0) +
        // Release heel pressure before winding the toe. Keep the heel up
        // through the fast part of the turn and settle it after rotation.
        (pivot
            ? (.115 + .079 * rotation(f.angle, g.angle).abs().clamp(0, 1.8)) *
                  smooth(u / .23) *
                  (1 - smooth((u - .74) / .26))
            : step && !g.lifted && !f.lifted
            ? .23 * smooth(u / .175) * (1 - smooth((u - .18) / .5))
            : 0);
    return Foot(_point(anchor - ahead(yaw) * .15, h), yaw, pitch, h < 1e-7);
  }

  /// A body with its hips over its feet, without the arms. In a quick run they
  /// go [over] a place on the floor instead, as long as the legs reach, and no
  /// higher than [top].
  static Pose lower(
    List<Foot> feet,
    double yaw,
    double weight,
    double bend,
    double twist, {
    Offset? over,
    double top = 9,
  }) {
    final p = Pose()
      ..yaw = yaw
      ..headYaw = yaw + twist * 1.35
      ..chestYaw = yaw + twist
      ..gaze = .05
      ..lean = .055 + .23 * bend;
    p.foot.addAll(feet);
    final right = _right(yaw), front = _forward(yaw);
    // Bound a deep lunge by the reach of the trailing leg.
    final spread = feet[1].ankle - feet[0].ankle - right * .2
      ..y = 0;
    final limit = (.68 / max(.01, spread.length) - .5).clamp(0.0, .37);
    var middle =
        _lerp(
          feet[0].ankle,
          feet[1].ankle,
          .5 + (.74 * (weight - .5)).clamp(-limit, limit),
        ) -
        front * (.09 * bend);
    if (over != null) {
      middle = Vector3(over.dx, middle.y, over.dy) - front * (.09 * bend);
      for (int pass = 0; pass < 3; pass++) {
        for (int i = 0; i < 2; i++) {
          final hip = middle + right * (i == 0 ? -.1 : .1);
          final away = hip - feet[i].ankle
            ..y = 0;
          if (away.length > .7) {
            middle -= away * (1 - .7 / away.length);
          }
        }
      }
    }
    double height =
        .956 - .235 * bend + min(feet.first.sole.y, feet.last.sole.y);
    for (int i = 0; i < 2; i++) {
      final away = feet[i].ankle - (middle + right * (i == 0 ? -.1 : .1))
        ..y = 0;
      height = min(
        height,
        feet[i].ankle.y + sqrt(max(.045, .797 - away.length2)),
      );
    }
    p.hips = middle..y = min(height, top);
    for (int i = 0; i < 2; i++) {
      final hip = p.hips + right * (i == 0 ? -.1 : .1);
      p.hip.add(hip);
      p.knee.add(
        bendJoint(
          hip,
          feet[i].ankle,
          .45,
          .45,
          _forward(yaw + .56 * sin(feet[i].yaw - yaw) + (i == 0 ? -.12 : .12)),
        ),
      );
    }
    p.spine = Vector3(0, cos(p.lean), 0) + front * sin(p.lean);
    p.neck = p.hips + p.spine * .53;
    return p;
  }

  // Ball positions in chest space. Hook and release use the outside hand.
  Vector3 _pocket(Hold h) => switch (h) {
    Hold.hip => Vector3(.22 * sign, -.29, .29),
    Hold.sweep => Vector3(-.25 * sign, -.3, .32),
    Hold.set => Vector3(-.12 * sign, .22, .31),
    Hold.fake => Vector3(-.09 * sign, .235, .32),
    Hold.hook => Vector3(-.31 * sign, .265, .235),
    Hold.layup => Vector3(-.26 * sign, .58, .38),
    Hold.release => Vector3(-.21 * sign, .68, .25),
    _ => Vector3(0, -.15, .36),
  };

  /// Adds an arm that ends at [aim].
  static void arm(
    Pose p,
    int i,
    Vector3 aim,
    Vector3 pole,
    Vector3 tips,
    Vector3 palm, {
    double elevation = 0,
  }) {
    final shoulder =
        p.neck - p.spine * .065 + _right(p.chestYaw) * (i == 0 ? -.196 : .196);
    shoulder.y += elevation;
    p.shoulder.add(shoulder);
    p.elbow.add(bendJoint(shoulder, aim, .30, .31, pole));
    p.hand.add(aim);
    p.fingers.add(tips..normalize());
    p.palm.add(palm);
  }

  // Keep velocity through intermediate poses, with zero tangent at a
  // reversal, a held fake or an extremum. Time-weighted harmonic slopes
  // cannot overshoot the coach's pressure or joint limits.
  double _curve(int i, double u, double Function(Moment) read) {
    final a = moment(i), b = moment(min(i + 1, move.steps.length - 1));
    final from = read(a), to = read(b);
    double slope(int j) {
      if (j <= 0 || j >= move.steps.length - 1 || moment(j).hold == Hold.fake)
        return 0;
      final l = moment(j - 1), c = moment(j), r = moment(j + 1);
      final x = (read(c) - read(l)) / l.seconds,
          y = (read(r) - read(c)) / c.seconds;
      if (x * y <= 0) return 0;
      return 2 * x * y / (x + y);
    }

    return mix(from, to, smooth(u)) +
        a.seconds * u * (1 - u) * ((1 - u) * slope(i) - u * slope(i + 1));
  }

  // Read the lateral lane across two contacts. The open hand stays in
  // that lane as the trail foot comes in. It swaps on the brake, not on
  // every shuffle. A stationary guard keeps the authored lead side.
  double _shadeAt(int index) {
    final here = moment(index);
    if (here.hold != Hold.guard) return 0;
    final left = moment(max(0, index - 1));
    final right = moment(min(move.steps.length - 1, index + 1));
    final delta =
        stanceCentre(right.hold == Hold.guard ? right : here) -
        stanceCentre(left.hold == Hold.guard ? left : here);
    final across = ahead(here.yaw * degree + pi / 2);
    return ((delta.dx * across.dx + delta.dy * across.dy) / .31).clamp(-1, 1);
  }

  (Pose, Vector3?) _body(double t) {
    final i = move.index(t),
        a = moment(i),
        b = moment(min(move.steps.length - 1, i + 1));
    final u = progress(i, t), v = smooth(u);
    final previous = i == 0 ? null : moment(i - 1);
    final feet = [
      for (int side = 0; side < 2; side++)
        foot(side, a, b, u, previous: previous),
    ];
    final delta = rotation(a.yaw, b.yaw);
    final arc = sin(pi * v);
    // Lead with the eyes, drive the hips, let the shoulders catch up.
    final hipTime = smooth(u + .08 * sin(pi * u));
    final yaw = turn(a.yaw, b.yaw, hipTime) * degree;
    final wind = delta.clamp(-1.25, 1.25) * arc;
    final jump = a.feet.every((s) => s.lifted);
    final launches = !jump && b.feet.every((s) => s.lifted);
    final lands = jump && b.feet.every((s) => !s.lifted);
    final landed =
        previous != null &&
        previous.feet.every((s) => s.lifted) &&
        a.feet.every((s) => !s.lifted);
    // Also cushion the second contact of a running one-two. Keep the
    // first ankle loaded rather than dipping both hips before the catch.
    bool braking(Moment? from, Moment to) =>
        from != null &&
        from.feet.where((f) => f.lifted).length == 1 &&
        to.feet.every((f) => !f.lifted) &&
        to.bend > .8;
    final settle =
        (landed
            ? .36
            : braking(previous, a)
            ? .18
            : 0.0) *
        (1 - smooth(u * a.seconds / min(.115, a.seconds)));
    final breath = sin(t * 2.65 + .37);
    final weight = _curve(i, u, (m) => m.weight);
    final show = mix(
      a.hold == Hold.fake ? 1 : 0,
      b.hold == Hold.fake ? 1 : 0,
      v,
    );
    final anticipation = rotation(
      a.yaw + a.twist,
      b.yaw + b.twist,
    ).clamp(-1.1, 1.1);
    final shift = (weight - .5) * 2;
    final sink = (a.hold == Hold.fake ? .09 : 0) * arc;

    // During a pivot or a jab the support leg carries the hips through the swing.
    double drive(int side) {
      final f = a.feet[side], g = b.feet[side];
      if (f.lifted || g.lifted) return 0;
      return ((g.toe - f.toe).distance / .36).clamp(0.0, 1.0);
    }

    final load = (drive(0) - drive(1)) * arc;
    final shuffle = a.hold == Hold.guard && b.hold == Hold.guard;
    final drop = shuffle ? .048 * load.abs() : 0.0;
    final bend =
        (lands || launches
            ? mix(a.bend, b.bend, lands ? u * u : smooth(u / .78))
            : _curve(i, u, (m) => m.bend)) -
        (settle +
            (lands
                    ? .36
                    : braking(a, b)
                    ? .18
                    : 0) *
                u *
                u) +
        .08 * load.abs() -
        drop +
        sink +
        .012 * breath +
        (launches ? .08 * sin(2 * pi * v) : 0);
    final p = lower(
      feet,
      yaw,
      weight + .21 * load,
      bend.clamp(0, 1),
      _curve(i, u, (m) => m.twist) * degree - .19 * wind + .018 * shift,
    );
    // Counterbalance over the stance leg. Keep the sternum and the ball
    // attached as the eyes lead the turn and the shooting shoulder rises.
    p.headYaw +=
        .29 * wind +
        .28 * anticipation * sin(pi * sqrt(v)) +
        .019 * sign * sin(t * 3.1);
    p.lean += .024 * breath - .065 * show + .035 * arc * load.abs();
    p.spine =
        (Vector3(0, cos(p.lean), 0) +
              _forward(yaw) * sin(p.lean) +
              _right(yaw) * (.087 * shift + .046 * load))
          ..normalize();
    p.neck = p.hips + p.spine * (.53 + .005 * breath + .012 * show);
    final f = _forward(p.chestYaw),
        r = _right(p.chestYaw),
        up = Vector3(0, 1, 0);
    final follow = a.hold.released && b.hold == Hold.empty;
    final armTime = follow
        ? smooth((u - .55) / .45)
        : b.hold == Hold.fake
        ? smooth(u / .81)
        : a.hold == Hold.fake
        ? smooth((u - .17) / .83)
        : b.hold.released
        ? smooth((u - .12) / .88)
        : v;
    final pocket = _lerp(_pocket(a.hold), _pocket(b.hold), armTime);
    if (a.hold == Hold.hook && b.hold == Hold.release) {
      pocket.x -= .079 * sign * arc;
      pocket.z -= .085 * arc;
    }
    // Carry across a defender's hands above the hip on a change of lane.
    if (a.hold == Hold.sweep && b.hold == Hold.hip) {
      pocket.y += .245 * arc;
      pocket.z += .065 * arc;
    }
    pocket.x += .028 * shift;
    // A hook finishes beside the head. Keep the hand on the same side
    // through the release frame, including after a scrub to that frame.
    final hookStart = previous?.hold == Hold.hook && a.hold == Hold.release;
    final hookEnd = a.hold == Hold.hook && b.hold == Hold.release;
    final hook = hookEnd
        ? armTime
        : hookStart
        ? 1 - armTime
        : 0.0;
    pocket.x -= .081 * sign * hook;
    pocket.z -= .103 * hook;
    final ball = p.neck + f * pocket.z + r * pocket.x + up * pocket.y;
    double influence(Hold h) =>
        mix(a.hold == h ? 1 : 0, b.hold == h ? 1 : 0, armTime);
    final lift =
        influence(Hold.hook) + influence(Hold.release) + influence(Hold.layup);
    final fake = influence(Hold.fake);
    final look = b.hold == Hold.fake || b.hold == Hold.set || b.hold.released;
    p.gaze +=
        .31 * (fake + lift + influence(Hold.set)) + (look ? .09 * arc : 0);
    p.gaze += .19 * influence(Hold.empty);
    // The shooter's eyes find the rim, as far as the neck turns.
    final rim = hoops(false).first;
    final aim = atan2(rim.dx - p.neck.x, p.neck.z - rim.dy);
    final eyes = rotation(p.chestYaw / degree, aim / degree).clamp(-1.15, 1.15);
    p.headYaw += (p.chestYaw + eyes - p.headYaw) * min(1, lift);
    final guard = influence(Hold.guard);
    final free = influence(Hold.empty) + guard;
    final lane = guard == 0
        ? 0.0
        : mix(
            _shadeAt(i),
            _shadeAt(min(i + 1, move.steps.length - 1)),
            smooth((u - .06) / .94),
          );
    // Keep eyes upcourt through a drop step. Let the chest open
    // further than the chin, which tracks the ball.
    p.headYaw -= guard * (.76 * (p.chestYaw - yaw) + .09 * lane);
    final hooked = influence(Hold.hook) + hook;
    final bar = lift == 0
        ? 0.0
        : ((hooked + influence(Hold.layup)) / lift).clamp(0.0, 1.0);
    for (int side = 0; side < 2; side++) {
      final s = side == 0 ? -1.0 : 1.0, shoot = s == -sign;
      final grip =
          ball + r * (s * .137) - f * .031 + up * (shoot ? -.028 : .014);
      // The guide hand stays by the ball on a jump shot. On a hook and a
      // layup the arm is a bar in front of the chest.
      final seat = shoot
          ? ball - up * .129 - f * .058
          : p.neck +
                r * (s * mix(.1, .3, bar)) +
                f * mix(.29, .31, bar) +
                up * mix(.27, -.03, bar);
      final arm = _lerp(grip, seat, lift);
      final snap = shoot && follow ? smooth(u / .34) * (1 - armTime) : 0.0;
      final shade = s * (weight - .5);
      final relaxed = influence(Hold.empty);
      final lead = lane * s;
      final handLevel = .09 * s * sign * (1 - lane.abs()) + .17 * lead;
      final ready =
          p.neck +
          r * (s * (.39 + (.177 + shade * .15 - .049 * lead) * guard)) +
          f *
              (.29 -
                  .12 * relaxed +
                  (.064 - shade * .22 + .08 * lead) * guard) -
          up * (.24 + .31 * relaxed + (handLevel + .24 * shade) * guard);
      // The guide hand peels away as the shooting hand extends.
      final target =
          _lerp(arm, ready, free) +
          up * (free * .018 * sin(t * 4 + s * sign)) +
          f *
              (guard * .065 * s * load +
                  relaxed * (.13 * load * s + .019 * cos(3 * t + s * sign)));
      // Lower the shooting hand in front of the body, never past the ear.
      if (shoot && follow) target.add(f * (.3 * sin(pi * armTime)));
      final shoulderLift =
          .024 * show + (shoot ? .054 : .005) * lift - .028 * s * shift;
      final socket =
          p.neck - p.spine * .065 + r * (s * .196) + up * shoulderLift;
      final reach = target - socket;
      if (reach.length > .606)
        target.setFrom(socket + reach.normalized() * .606);
      Study.arm(
        p,
        side,
        target,
        r * (s * (.42 + .75 * hooked)) - up - f * (.57 - lift),
        _lerp(
          _lerp(f + up * .25, shoot ? f + up * (.24 - 1.6 * snap) : f, lift),
          f * .31 - up,
          relaxed,
        ),
        _lerp(
          -r * s + f * .23,
          up * (1 - 2 * snap) - f * .24,
          shoot ? lift : 0,
        ),
        elevation: shoulderLift,
      );
    }
    return (p, free == 1 ? null : ball);
  }

  // Where the defender stands as each slide begins. They keep an arm's
  // length, give ground to a jab or a drive, and close out a retreat.
  late final _spots = () {
    var spot = Offset(.43 * sign, -1.25), close = false;
    Offset target(int i) {
      final m = moment(i);
      return Offset.lerp(m.feet[0].toe, m.feet[1].toe, m.weight)!;
    }

    return [
      for (int i = 0; i < move.steps.length; i++)
        () {
          final m = moment(i), man = target(i);
          var away = spot - man;
          if (away.distance < .01) away = const Offset(0, -.01);
          close = close || away.distance < 1.42;
          var gap = away.distance;
          if (close) gap = gap.clamp(1.04, 1.42);
          final jab =
              m.hold == Hold.sweep &&
              m.bend >= .85 &&
              m.feet[sign < 0 ? 1 : 0].toe.dy < -.2;
          spot = man + away / away.distance * (gap + (jab ? .28 : 0));
          final face = man - spot;
          return (
            spot,
            wrap(atan2(face.dx, -face.dy) - pi).clamp(-.5, .5).toDouble(),
          );
        }(),
    ];
  }();

  // The last fake draws a jump and earlier ones a stretch. A defender who
  // has only just landed cannot jump again, and contests with a hand.
  late final _jumps = () {
    final jumps = <({double at, double air})>[], reaches = <double>[];
    final fakes = [
      for (final (i, m) in move.steps.indexed)
        if (m.hold == Hold.fake) i,
    ];
    void jump(double at, double height) {
      if (jumps.isEmpty || at > jumps.last.at + jumps.last.air + .3) {
        jumps.add((at: at, air: 2 * sqrt(2 * height / 9.81)));
      } else {
        reaches.add(at);
      }
    }

    for (final (i, m) in move.steps.indexed) {
      if (m.hold == Hold.fake) {
        i == fakes.last ? jump(move.at(i) + .14, .2) : reaches.add(move.at(i));
      } else if (m.hold.released &&
          (i == 0 || !move.steps[i - 1].hold.released)) {
        jump(move.at(i) - .06, .15);
      }
    }
    return (jumps, reaches);
  }();

  static double _along(double t, List<(double, double)> keys) {
    if (t <= keys.first.$1) return keys.first.$2;
    for (int i = 1; i < keys.length; i++) {
      final (from, low) = keys[i - 1];
      final (to, high) = keys[i];
      if (t < to) return mix(low, high, smooth((t - from) / (to - from)));
    }
    return keys.last.$2;
  }

  Pose _defender(double t) {
    // Dip, extend, fly, then give at the knees on landing.
    double bend = .72 + .02 * sin(t * 5), height = 0, pitch = 0, reach = 0;
    for (final (at: from, :air) in _jumps.$1) {
      final d = t - from;
      if (d > 0 && d < air) height = 4.905 * d * (air - d);
      bend += _along(d, [
        (-.26, 0),
        (-.11, .19),
        (0, -.54),
        (air * .6, -.48),
        (air, -.34),
        (air + .12, .19),
        (air + .46, 0),
      ]);
      pitch += _along(d, [
        (-.1, 0),
        (0, .42),
        (air * .5, .52),
        (air, .24),
        (air + .1, 0),
      ]);
      reach = max(
        reach,
        _along(d, [
          (-.2, 0),
          (.03, .8),
          (air * .5, 1),
          (air, .8),
          (air + .4, 0),
        ]),
      );
    }
    for (final from in _jumps.$2) {
      final up = _along(t - from, [(-.02, 0), (.17, 1), (.28, 1), (.6, 0)]);
      bend -= .4 * up;
      pitch = max(pitch, .16 * up);
      reach = max(reach, .8 * up);
    }

    // React a moment late and shuffle, one shoe after the other.
    final late = max(0.0, t - .1), i = move.index(late);
    final next = min(i + 1, move.steps.length - 1);
    final u = ((late - move.at(i)) / move.steps[i].seconds).clamp(0.0, 1.0);
    final (from, oldTurn) = _spots[i];
    final (to, newTurn) = _spots[next];
    final travel = to - from;
    final yaw = pi + mix(oldTurn, newTurn, smooth(u));
    final lead = travel.dx < 0 || travel.dx == 0 && sign > 0 ? 1 : 0;
    Foot step(int side) {
      final v = smooth((u - (side == lead ? 0 : .42)) / .58);
      final turn = pi + mix(oldTurn, newTurn, v);
      final across = side == 0 ? -.303 : .303;
      final lift =
          min(1.0, travel.distance / .3 + (newTurn - oldTurn).abs()) *
          .05 *
          sin(pi * v);
      final h = height + lift;
      return Foot(
        _point(from + travel * v + Offset(cos(turn), sin(turn)) * across, h),
        turn,
        pitch + lift * 3,
        h < 1e-7,
      );
    }

    final man = moment(i), then = moment(next);
    final sway = mix(
      sin((man.yaw + man.twist) * degree),
      sin((then.yaw + then.twist) * degree),
      smooth(u),
    );
    final p = lower(
      [step(0), step(1)],
      yaw,
      .5 + .2 * sway * (1 - reach),
      bend.clamp(0, 1),
      0,
    );
    p.headYaw += sway * .33;
    p.gaze += .34 * reach;
    final front = _forward(yaw), across = _right(yaw), up = Vector3(0, 1, 0);
    for (int i = 0; i < 2; i++) {
      final s = i == 0 ? -1.0 : 1.0;
      // Contest with the hand nearest the ball and keep the other one wide.
      final raise = reach * (s == sign ? 1 : .42);
      arm(
        p,
        i,
        p.neck +
            across * (s * (.53 - .28 * raise)) +
            up * (-.16 + .66 * raise + s * sign * .049 * cos(t * 5.4)) +
            front * (.29 + .03 * sin(t * 4 + i * 2)),
        across * s - up - front * .28,
        across * (s * .23) + up * (.56 + raise) + front * .48,
        front + up * .1,
      );
    }
    return p;
  }

  StudyFrame sample(double t, {bool defender = true}) {
    final (p, held) = _body(t);
    var ball = held, spin = 0.0;
    double elapsed = 0;
    double? shot;
    for (final m in move.steps) {
      if (elapsed > t) break;
      if (m.hold.released) {
        shot ??= elapsed;
      } else if (m.hold != Hold.empty && m.hold != Hold.guard) {
        shot = null;
      }
      elapsed += m.seconds;
    }
    BasketHit? hit;
    if (shot != null) {
      final dt = t - shot;
      final from = _body(shot).$2!;
      final rim = hoops(false).first;
      const flight = .77, gravity = 9.81;
      hit = (
        time: shot + flight,
        rim: rim,
        direction: (rim - Offset(from.x, from.z)).direction,
      );
      final v = (rimHeight - from.y) / flight + .5 * gravity * flight;
      final fallSpeed = gravity * flight - v;
      final impact = sqrt(
        fallSpeed * fallSpeed + 2 * gravity * (rimHeight - ballSize),
      );
      final ground = flight + (impact - fallSpeed) / gravity;
      ball = _lerp(
        from,
        Vector3(rim.dx, rimHeight, rim.dy),
        min(1.0, dt / flight),
      );
      ball.y = from.y + dt * (v - .5 * gravity * dt);
      // A long recovery can outlast the first bounce. Let the ball settle
      // at the hoop until another possession is explicitly authored.
      if (dt > ground) {
        final bounce = dt - ground;
        ball.y =
            ballSize +
            max(0.0, bounce * (.42 * impact - .5 * gravity * bounce));
      }
      spin = min(dt, ground + .84 * impact / gravity) * 10;
    }
    return (
      players: [p, if (defender) _defender(t)],
      ball: ball,
      spin: spin,
      hit: hit,
    );
  }
}

/// Non-blocking editor guidance. Compare the shoe volumes as well as toe
/// marks, since turning two well-spaced toes inward can overlap the heels.
String? stanceHint(Moment m) {
  final a = m.feet.first, b = m.feet.last;
  if (m.feet.any((f) => rotation(m.yaw, f.angle).abs() > 1.90)) {
    return 'Turn the hips or the shoe so the knee can follow the toes.';
  }
  if (a.lifted || b.lifted) return null;
  final across = ahead(m.yaw * degree + pi / 2);
  final span = b.toe - a.toe;
  if (span.dx * across.dx + span.dy * across.dy < -.03) {
    return 'The legs cross. Turn the body or switch the foot positions.';
  }
  if (a.contact == Contact.pivot && b.contact == Contact.pivot) {
    return 'Choose one pivot and keep the other shoe free to step.';
  }
  for (final f in [a, b]) {
    final other = f == a ? b : a;
    final axis = ahead(other.angle * degree);
    for (final d in [.05, .245]) {
      final gap = other.toe - f.toe + ahead(f.angle * degree) * d;
      final along = (gap.dx * axis.dx + gap.dy * axis.dy).clamp(.05, .245);
      if ((gap - axis * along).distance < .104)
        return 'Separate the shoes or rotate a heel outward.';
    }
  }
  return null;
}

/// A warning for the authored contacts, not a referee. A moving gather
/// counts the next landing, not the shoe already down at control.
String? travelHint(Exercise move, int until) => travel(move, until)?.text;

/// Where the ball is carried too far: the step, the foot that is wrong there
/// and why. Follows article 25 of the FIBA rules of 2026: the foot already
/// down at control does not count, two steps may follow it.
({int step, int foot, String text})? travel(Exercise move, [int? until]) {
  int? pivot;
  bool lifted = false, gather = false, holding = false;
  int landings = 0;
  for (int i = 0; i <= (until ?? move.steps.length - 1); i++) {
    final m = move.steps[i];
    if (m.hold == Hold.empty || m.hold == Hold.guard) {
      holding = false;
      pivot = null;
      lifted = false;
      gather = false;
      landings = 0;
      continue;
    }
    if (holding &&
        m.hold == Hold.gather &&
        move.steps[i - 1].hold != Hold.gather) {
      return (
        step: i,
        foot: m.feet[0].lifted ? 1 : 0,
        text:
            'Already holding the ball. Mark control once, when the catch or dribble ends.',
      );
    }
    if (!holding) {
      landings = 0;
      lifted = false;
      holding = true;
      gather = m.hold == Hold.gather;
      final down = [
        for (int j = 0; j < 2; j++)
          if (!m.feet[j].lifted) j,
      ];
      if (down.isEmpty) gather = true;
      pivot = down.length == 1 ? down.first : null;
      continue;
    }
    final prev = move.steps[i - 1];
    final changed = [
      for (int j = 0; j < 2; j++)
        (prev.feet[j].toe - m.feet[j].toe).distance > .002,
    ];
    final lands = [
      for (int j = 0; j < 2; j++)
        if (!m.feet[j].lifted && (changed[j] || prev.feet[j].lifted)) j,
    ];
    if (gather && lands.isNotEmpty) {
      landings++;
      if (landings == 1) {
        if (lands.length == 1 && lands.first == pivot) {
          return (
            step: i,
            foot: lands.first,
            text:
                'Possible travel. Avoid consecutive contacts with the same foot after control.',
          );
        }
        if (m.feet.every((shoe) => !shoe.lifted)) {
          pivot = null;
          gather = false;
        } else {
          pivot = lands.first;
        }
        continue;
      }
      // The first foot never left the floor, so it slid.
      if (lands.contains(pivot) && !prev.feet[pivot!].lifted) {
        return (
          step: i,
          foot: pivot,
          text:
              'Possible travel. Keep the pivot on its mark or release before another foot lands.',
        );
      }
      if (landings > 2 || lands.contains(pivot) && lands.length == 1)
        return (
          step: i,
          foot: lands.first,
          text:
              'Check the gather. Use two different steps, then release before landing again.',
        );
      if (lands.length == 2) {
        pivot = null;
        lifted = true;
        if (m.feet.any((s) => s.contact == Contact.pivot))
          return (
            step: i,
            foot: m.feet.indexWhere((s) => s.contact == Contact.pivot),
            text: 'Both feet landed on step two. Neither can pivot.',
          );
      } else {
        lifted = m.feet[pivot!].lifted;
      }
      gather = false;
      continue;
    }
    if (lifted &&
        pivot == null &&
        m.feet.any((s) => s.contact == Contact.pivot)) {
      return (
        step: i,
        foot: m.feet.indexWhere((s) => s.contact == Contact.pivot),
        text: 'Both feet landed on step two. Neither can pivot.',
      );
    }
    if (pivot == null && !lifted) {
      for (int j = 0; j < 2; j++) {
        if (changed[j] || m.feet[j].lifted) {
          pivot = 1 - j;
          break;
        }
      }
    }
    if (lifted && lands.isNotEmpty || pivot != null && lands.contains(pivot)) {
      return (
        step: i,
        foot: lands.contains(pivot) ? pivot! : lands.first,
        text:
            'Possible travel. Keep the pivot on its mark or release before another foot lands.',
      );
    }
    if (pivot != null && m.feet[pivot].lifted) lifted = true;
    if (m.hold.released) holding = false;
  }
  return null;
}
