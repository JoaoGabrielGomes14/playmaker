part of 'acting.dart';

/// Captured human movement: a few short stretches of features that say where
/// limbs are relative to a body. tool/capture.dart makes the file.
class Captures {
  final _takes = <String, _Take>{};
  Captures(ByteData data) {
    final size = data.getUint32(0, Endian.little);
    final title = String.fromCharCodes(
      data.buffer.asUint8List(data.offsetInBytes + 4, size),
    );
    var from = 4 + size;
    for (final line in title.trim().split('\n')) {
      final w = line.split(' '), n = int.parse(w[1]);
      final values = Float32List(n * _Take.width);
      for (int i = 0; i < values.length; i++) {
        values[i] = data.getInt16(from + i * 2, Endian.little) / 8192;
      }
      from += values.length * 2;
      _takes[w[0]] = _Take(
        values,
        n,
        double.parse(w[2]),
        double.parse(w[3]),
        loop: w[4] != '0',
      );
    }
  }
  _Take operator [](String name) => _takes[name]!;
}

/// The features, as triples of right, up and back:
/// 0 hips, 1-2 pelvis, 3-4 chest and 5-6 head as right and up axes, then for
/// each arm the shoulder, hand and elbow, and for each leg ankle, knee, foot.
class _Take {
  static const width = 57, _arm = 21, _leg = 39;
  final Float32List values;
  final int count;
  final double length, event;
  final bool loop;

  /// When each foot passes below the body, as a share of the cycle.
  double left = 0, right = .5;
  _Take(this.values, this.count, this.length, this.event, {this.loop = false}) {
    if (!loop) return;
    double under(int at) {
      for (int i = 0; i < count - 1; i++) {
        final a = values[i * width + at + 2],
            b = values[(i + 1) * width + at + 2];
        if (a < 0 && b >= 0) return (i + a / (a - b)) / (count - 1);
      }
      return 0;
    }

    left = under(_leg);
    right = under(_leg + 9);
    if (right < left) right += 1;
  }

  static final _from = [
    for (int i = 0; i < width; i++)
      i < _arm
          ? i
          : i < _leg
          ? _arm + (i - _arm + 9) % 18
          : _leg + (i - _leg + 9) % 18,
  ];
  static final _sign = [
    for (int i = 0; i < width; i++)
      // A mirrored right axis points right again, so it flips the others.
      const [1, 3, 5].contains(i ~/ 3)
          ? (i % 3 == 0 ? 1.0 : -1.0)
          : (i % 3 == 0 ? -1.0 : 1.0),
  ];

  /// Adds the moment [seconds] to [out], with a separate share for the arms.
  void add(
    Float64List out,
    double seconds,
    double body,
    double arms, {
    bool mirror = false,
    bool travels = true,
  }) {
    if (body <= 0 && arms <= 0) return;
    var k = seconds / length;
    k = loop ? k - k.floorToDouble() : k.clamp(0.0, 1.0);
    k *= count - 1;
    final a = min(k.floor(), count - 2), u = k - a;
    for (int i = 0; i < width; i++) {
      if (!travels && (i == 0 || i == 2)) continue;
      final w = i >= _arm && i < _leg ? arms : body;
      final j = mirror ? _from[i] : i;
      final x = values[a * width + j], y = values[(a + 1) * width + j];
      out[i] += (x + (y - x) * u) * w * (mirror ? _sign[i] : 1);
    }
  }

  /// The moment of a stride, counted from the left foot below the body.
  double stride(double phase) {
    final p = phase - phase.floorToDouble();
    return length *
        (p < .5 ? _mix(left, right, p * 2) : _mix(right, left + 1, p * 2 - 1));
  }
}

/// The bones of [Figure], in the order the skin uses them. Pairs are left
/// then right.
abstract final class Bone {
  static const pelvis = 0, belly = 1, chest = 2, neck = 3, head = 4;
  static const clavicle = 5, upper = 7, elbow = 9, fore = 11, hand = 13;
  static const fingers = 15, thigh = 17, knee = 19, shin = 21, foot = 23;
  static const toe = 25, count = 27;

  /// Where each bone starts when standing straight with hanging arms.
  static final rest = [
    Vector3(0, .985, 0),
    Vector3(0, 1.085, 0),
    Vector3(0, 1.255, 0),
    Vector3(0, 1.535, 0),
    Vector3(0, 1.635, 0),
    for (final v in [
      Vector3(.03, 1.485, 0),
      Vector3(.185, 1.48, 0),
      Vector3(.185, 1.48 - Performer.upperArm, 0),
      Vector3(.185, 1.48 - Performer.upperArm, 0),
      Vector3(.185, 1.48 - Performer.arm, 0),
      Vector3(.185, 1.48 - Performer.arm - .09, 0),
      Vector3(.092, .985, 0),
      Vector3(.092, .985 - Performer.thigh, 0),
      Vector3(.092, .985 - Performer.thigh, 0),
      Vector3(.092, Performer.ankle, 0),
      Vector3(.092, .025, -.14),
    ])
      for (final s in [-1.0, 1.0]) Vector3(v.x * s, v.y, v.z),
  ];
}

/// Where every bone is and how it is turned, at one moment.
class Figure {
  final at = List.generate(Bone.count, (_) => Vector3.zero());
  final turn = List.generate(Bone.count, (_) => Matrix3.identity());

  /// The middle of each sole on the floor plan, and whether it stands.
  final sole = [Vector3.zero(), Vector3.zero()];
  final planted = [false, false];

  /// Where each palm touches a ball.
  Vector3 palm(int side) =>
      at[Bone.hand + side] -
      turn[Bone.hand + side].getColumn(1) * Performer.grip -
      turn[Bone.hand + side].getColumn(0) * ((side == 0 ? -1 : 1) * .02);
}

/// Dresses a pose that was solved elsewhere, as in Footwork and Ball Handling,
/// in the bones of the sculpted body. Shoes stay exactly where they stand and
/// palms stay on the [ball].
Figure figureOf(Pose p, Vector3? ball) {
  final fig = Figure(), up = Vector3(0, 1, 0);
  void bone(int k, Vector3 at, Matrix3 turn) {
    fig.at[k].setFrom(at);
    fig.turn[k].setFrom(turn);
  }

  // Shoes first, and the hips as low as the legs need them to be.
  final ankles = [
    for (final f in p.foot) Performer._ankleOver(f.sole, f.yaw, f.pitch),
  ];
  final hip = (p.hip[0] + p.hip[1]) * .5;
  final pelvis = Performer._axes(p.hip[1] - p.hip[0], _blend(up, p.spine, .45));
  Vector3 joint(int s) =>
      hip + pelvis.transformed(Vector3(s == 0 ? -.092 : .092, 0, 0));
  const full = Performer.leg * .996;
  for (int s = 0; s < 2; s++) {
    final d = ankles[s] - joint(s), flat = d.x * d.x + d.z * d.z;
    final drop = -d.y - sqrt(max(.2, full * full - flat));
    if (drop > 0) hip.y -= min(drop, .08);
  }

  // The trunk keeps its shape between the hips and the neck.
  final line = p.neck - hip, k = line.length / .55;
  final across = _right(p.chestYaw);
  final chest = Performer._axes(across, p.spine);
  final belly = Performer._between(pelvis, chest, .5);
  final low = hip + pelvis.getColumn(1) * (.1 * k);
  final ribs = p.neck - chest.getColumn(1) * (.28 * k);
  bone(Bone.pelvis, hip, pelvis);
  bone(Bone.belly, _blend(low, hip + line * (.1 / .55), .4), belly);
  bone(Bone.chest, ribs, chest);

  final skull = p.neck + _blend(chest.getColumn(1), up, .35).normalized() * .1;
  final head =
      Performer._yawed(p.headYaw) * Matrix3.rotationX(p.gaze - .24 * p.lean)
          as Matrix3;
  bone(Bone.neck, p.neck, Performer._between(chest, head, .45));
  bone(Bone.head, skull, head);

  for (int s = 0; s < 2; s++) {
    final f = p.foot[s], from = joint(s), to = ankles[s].clone();
    final bend = p.knee[s] - (p.hip[s] + f.ankle) * .5;
    if (bend.length < .02) bend.add(_front(f.yaw) * .05);
    final mid = bendJoint(from, to, Performer.thigh, Performer.shin, bend);
    final turnA = Performer._hang(from, mid, -bend);
    final turnB = Performer._hang(mid, to, -bend);
    bone(Bone.thigh + s, from, turnA);
    bone(Bone.knee + s, mid, Performer._between(turnA, turnB, .5));
    bone(Bone.shin + s, mid, turnB);
    final flat = Performer._yawed(f.yaw);
    final foot = flat * Matrix3.rotationX(-f.pitch) as Matrix3;
    bone(Bone.foot + s, to, foot);
    bone(
      Bone.toe + s,
      to + foot.transformed(Vector3(0, .025 - Performer.ankle, -.14)),
      f.pitch <= 0
          ? foot
          : flat * Matrix3.rotationX(-f.pitch * (f.planted ? 0 : .55))
                as Matrix3,
    );
    fig.sole[s].setFrom(f.sole);
    fig.planted[s] = f.planted;
  }

  for (int s = 0; s < 2; s++) {
    final sign = s == 0 ? -1.0 : 1.0;
    // Raised arms lift the shoulder with them, as solved.
    final level = p.neck + chest.transformed(Vector3(.185 * sign, -.055, 0));
    final lift = (p.shoulder[s] - level).dot(chest.getColumn(1));
    final shoulder = level + chest.getColumn(1) * lift.clamp(-.02, .07);
    final tips = p.fingers[s].normalized();
    var palm = p.palm[s] - tips * p.palm[s].dot(tips);
    if (palm.length < .05) palm = across * -sign;
    palm.normalize();
    // The knuckles of both bodies meet, whatever their wrists do.
    var wrist = p.hand[s] - tips * .075, hold = 0.0;
    if (ball != null) {
      final middle = wrist + tips * Performer.grip, off = middle - ball;
      final gap = off.length;
      hold = 1 - smooth((gap - ballSize - .045) / .05);
      if (gap > .02 && hold > 0) {
        final wanted = off * ((ballSize + .022) / gap);
        wrist += (wanted - off) * hold;
        palm = _blend(palm, -off / gap, .6 * hold);
        palm = (palm - tips * palm.dot(tips))..normalize();
      }
    }
    final pole = p.elbow[s] - (p.shoulder[s] + p.hand[s]) * .5;
    if (pole.length < .02) pole.add(chest.getColumn(2) * .05);
    final mid = bendJoint(
      shoulder,
      wrist,
      Performer.upperArm,
      Performer.foreArm,
      pole,
    );
    final turnA = Performer._hang(shoulder, mid, pole);
    final fore = Performer._hang(mid, wrist, pole);
    final hand = Performer._axes(palm * -sign, tips * -1.0);
    // The forearm shares the twist of the hand.
    final turnB = Performer._hang(
      mid,
      wrist,
      _blend(fore.getColumn(2), hand.getColumn(2), .5),
    );
    bone(
      Bone.clavicle + s,
      p.neck + chest.transformed(Vector3(.03 * sign, -.05, 0)),
      chest,
    );
    bone(Bone.upper + s, shoulder, turnA);
    bone(Bone.elbow + s, mid, Performer._between(turnA, turnB, .5));
    bone(Bone.fore + s, mid, turnB);
    bone(Bone.hand + s, wrist, hand);
    final bent =
        hand * Matrix3.rotationZ(-_mix(.42, .3, hold) * sign) as Matrix3;
    bone(Bone.fingers + s, wrist - hand.getColumn(1) * .09, bent);
  }
  return fig;
}

class _Body {
  final Vector3 middle;
  final double yaw;
  final Float64List f;
  _Body(this.middle, this.yaw, this.f);
}

/// Plays one [Actor] with captured movement. Where people are, when their
/// feet land and where the ball is all come from the shared [Acting].
class Performer {
  static const thigh = .455, shin = .445, leg = thigh + shin, ankle = .085;
  static const upperArm = .3, foreArm = .265, arm = upperArm + foreArm;
  static const grip = .085;
  static const _rate = 120;
  final Actor actor;
  final Captures clips;
  Acting get acting => actor.acting;
  late final Float32List _x, _z, _yaw;

  Performer(this.actor, this.clips) {
    // A body has weight: it needs a moment to pick up speed and to lose it.
    // That moves it by a few centimetres from the even pace of the play.
    final n = (acting.total * _rate).ceil() + 1;
    _x = Float32List(n);
    _z = Float32List(n);
    _yaw = Float32List(n);
    const reach = 20;
    final xs = Float64List(n + 2 * reach), zs = Float64List(n + 2 * reach);
    final turns = Float64List(n + 2 * reach);
    for (int i = 0; i < xs.length; i++) {
      final t = max(0.0, (i - reach) / _rate), p = actor.place(t);
      xs[i] = p.dx;
      zs[i] = p.dy;
      final yaw = actor.bearing(t);
      turns[i] = i == 0 ? yaw : turns[i - 1] + wrap(yaw - turns[i - 1]);
    }
    double soft(Float64List from, int i, int r) {
      double sum = 0, all = 0;
      for (int k = -r; k <= r; k++) {
        final w = (r + 1.0 - k.abs());
        sum += from[i + k] * w;
        all += w;
      }
      return sum / all;
    }

    for (int i = 0; i < n; i++) {
      _x[i] = soft(xs, i + reach, reach);
      _z[i] = soft(zs, i + reach, reach);
      _yaw[i] = soft(turns, i + reach, 8);
    }
  }

  double _table(Float32List list, double t) {
    final k = (t * _rate).clamp(0, list.length - 1).toDouble(), i = k.floor();
    return _mix(list[i], list[min(i + 1, list.length - 1)], k - i);
  }

  Vector3 _glide(double t) => Vector3(_table(_x, t), 0, _table(_z, t));

  /// The shot nearest to [t]: seconds since its release, the finishing hand of
  /// a layup and the time there was to get ready.
  (double, int?, double) _shot(double t) {
    var d = 99.0, gather = .57;
    int? hand;
    for (final release in actor._shots) {
      if ((t - release).abs() < d.abs()) {
        d = t - release;
        hand = actor._finishes[release];
        gather = actor._gathers[release]!;
      }
    }
    return (d, hand, gather);
  }

  /// Whoever has the ball at the end keeps it while everyone comes to rest.
  double _holding(double t) => actor._reach(min(t, acting.movie.total / 1000));

  static double _window(double t, double a, double b, double c, double d) =>
      smooth((t - a) / (b - a)) * (1 - smooth((t - c) / (d - c)));

  double _phase(double t) {
    for (final (steps, first) in actor._runs) {
      if (t < steps.first - .12 || t > steps.last + .12) continue;
      int k = 0;
      while (k < steps.length - 2 && t > steps[k + 1]) {
        k++;
      }
      final u = (t - steps[k]) / (steps[k + 1] - steps[k]);
      return (k + first + u) / 2;
    }
    return 0;
  }

  static Vector3 _get(Float64List f, int i) =>
      Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2]);

  // Everything above the feet that needs no contact: the mix of captures.
  _Body _body(double t) {
    final f = Float64List(_Take.width), a = actor;
    final (shot, finish, gather) = _shot(t);
    final act = finish != null
        ? _window(shot, -.78, -.52, .42, .86)
        : _window(shot, -min(.66, gather + .1), -.3, .52, 1.02);
    final run = a._read(a._running, t) * (1 - act);
    final v = a._read(a._speed, t);
    final still = max(0.0, 1 - act - run);
    final guard = a._read(a._guard, t), screen = a._read(a._screen, t);
    final ball = _holding(t);
    // How low someone stands who is part of the action.
    final low = max(guard, max(.85 * screen, .34 + .3 * ball));
    // Back and forth, so that waiting never repeats a jump.
    double sway(_Take take, double speed) {
      final k = (t * speed + a.phase) / take.length;
      return take.length * (.5 - .5 * cos(pi * k));
    }

    final idle = clips['idle'], ready = clips['ready'];
    idle.add(f, sway(idle, .8), still * (1 - low), still * (1 - guard));
    ready.add(f, sway(ready, .5), still * low, still * guard);
    if (run > 0) {
      final phase = _phase(t);
      final fast = smooth((v - 2.7) / 1.7), slow = 1 - smooth((v - 1.3) / 1.3);
      for (final (name, w) in [
        ('walk', slow),
        ('jog', (1 - slow) * (1 - fast)),
        ('run', (1 - slow) * fast),
      ]) {
        final take = clips[name];
        take.add(f, take.stride(phase), run * w, run * w);
      }
    }
    if (act > 0) {
      final take = clips[finish == null ? 'shot' : 'layup'];
      take.add(
        f,
        take.event + shot,
        act,
        act,
        mirror: finish == 0,
        travels: false,
      );
    }
    // The captured stance is a deep defensive one, and the captured layup
    // falls away from the rim. Bring both back over the feet.
    final raise =
        still * low * (.62 - .3 * guard) + (finish == null ? 0 : act * .6);
    for (final k in [2, 4, 6]) {
      f[k * 3 + 2] *= 1 - raise;
      f[k * 3 + 1] = _mix(f[k * 3 + 1], 1, raise);
    }
    final yaw = _table(_yaw, t), at = _glide(t);
    final speedUp = (_glide(t + .05) + _glide(t - .05) - at * 2) / .0025;
    final effort = min(9.0, speedUp.length) * (1 - act);
    final height =
        ankle +
        leg * f[1] -
        .0125 * effort -
        .035 * run * smooth((v - 1.5) / 2) -
        .03 * guard * a._read(a._pressure, t);
    final middle =
        at +
        _right(yaw) * (f[0] * leg * .6) -
        _front(yaw) * (f[2] * leg * .6) +
        Vector3(0, height, 0);
    return _Body(middle, yaw, f);
  }

  static Matrix3 _yawed(double yaw) =>
      Matrix3.columns(_right(yaw), Vector3(0, 1, 0), -_front(yaw));

  /// Axes from a wanted right and up.
  static Matrix3 _axes(Vector3 right, Vector3 up) {
    final y = up.normalized(), x = right - y * right.dot(y);
    if (x.length2 < 1e-9) x.setFrom(Vector3(1, 0, 0));
    x.normalize();
    return Matrix3.columns(x, y, x.cross(y));
  }

  /// A bone hanging from [a] to [b], its back towards [back].
  static Matrix3 _hang(Vector3 a, Vector3 b, Vector3 back) {
    final y = (a - b)..normalize();
    var x = y.cross(back);
    if (x.length2 < 1e-9) x = Vector3(1, 0, 0);
    x.normalize();
    return Matrix3.columns(x, y, x.cross(y));
  }

  static Matrix3 _between(Matrix3 a, Matrix3 b, double u) => _axes(
    _blend(a.getColumn(0), b.getColumn(0), u),
    _blend(a.getColumn(1), b.getColumn(1), u),
  );

  /// The ankle above a sole. Raised heels turn about the ball of the foot,
  /// raised toes about the heel.
  static Vector3 _ankleOver(Vector3 sole, double yaw, double pitch) {
    final pivot = pitch >= 0 ? -.075 : .125;
    final y = ankle, z = .06 - pivot, c = cos(pitch), s = sin(pitch);
    return sole -
        _front(yaw) * (pivot + z * c - y * s) +
        Vector3(0, y * c + z * s, 0);
  }

  // The shared foot plan, with the planted steps of a pull-up or layup.
  Foot _planned(int side, double t, double shot, int? finish) {
    var foot = actor.foot(side, t);
    if (finish != null) {
      foot = actor._gather(foot, side, side == finish, t - shot, t);
    } else if (shot.abs() < .53 && actor._read(actor._speed, t - shot) > .05) {
      foot = actor._pullUp(foot, side, shot, t);
    }
    return foot;
  }

  /// Where the captured leg would put the ankle.
  Vector3 _free(_Body b, int side) {
    final m = _yawed(b.yaw), at = _Take._leg ~/ 3 + side * 3;
    return b.middle +
        m.transformed(Vector3(side == 0 ? -.092 : .092, 0, 0)) +
        m.transformed(_get(b.f, at)) * leg;
  }

  static double _dipOf(_Body b, int side) {
    final d = _get(b.f, _Take._leg ~/ 3 + side * 3 + 2);
    return -asin((d.y / max(.001, d.length)).clamp(-1.0, 1.0)) - .27;
  }

  // A swinging foot follows the capture, bent so that it leaves and lands
  // exactly at its planned steps.
  (Vector3, double, double, bool) _step(int side, double t, _Body now) {
    final (shot, finish, _) = _shot(t);
    (Vector3, double, double) stand(double t, double shot) {
      final foot = _planned(side, t, shot, finish);
      return (
        _ankleOver(foot.sole, foot.yaw, max(0, foot.pitch)),
        foot.yaw,
        max(0, foot.pitch),
      );
    }

    (Vector3, double, double) swing(double from, double to, double u) {
      final release = t - shot;
      final (a, yawA, dipA) = stand(from, from - release);
      final (b, yawB, dipB) = stand(to, to - release);
      final before = _body(from), after = _body(to), e = smooth(u);
      final move = _blend(a - _free(before, side), b - _free(after, side), e);
      final dip =
          _dipOf(now, side) +
          _mix(dipA - _dipOf(before, side), dipB - _dipOf(after, side), e);
      final at = _free(now, side) + move;
      // Never through the floor, whatever the paces.
      at.y = max(at.y, ankle + .16 * max(0.0, sin(dip)));
      return (at, yawA + wrap(yawB - yawA) * e, dip);
    }

    final (up, down) = finish == null ? (-.215, .262) : (-.3, .36);
    if (shot > up && shot < down) {
      final (at, yaw, dip) = swing(
        t - shot + up,
        t - shot + down,
        (shot - up) / (down - up),
      );
      if (side == finish) {
        // The knee on the shooting side drives up, as the shared layup asks.
        final w = .85 * _window(shot, -.3, -.12, .05, .34);
        final knee =
            now.middle +
            _front(now.yaw) * .13 +
            _right(now.yaw) * (side == 0 ? -.1 : .1) -
            Vector3(0, .5, 0);
        return (_blend(at, knee, w), yaw, _mix(dip, .35, w), false);
      }
      return (at, yaw, dip, false);
    }
    final foot = _planned(side, t, shot, finish);
    final list = actor._prints[side];
    int i = 0;
    while (i < list.length - 1 && list[i + 1].on <= t) {
      i++;
    }
    final p = list[i];
    if (t > p.off && i < list.length - 1 && shot.abs() > .5) {
      // The planned take-off and landing take over little by little.
      final free = smooth((shot.abs() - .5) / .16);
      final q = list[i + 1], u = (t - p.off) / (q.on - p.off);
      final far = Offset(q.x - p.x, q.z - p.z).distance;
      final w =
          smooth((far - .45) / .5) * actor._read(actor._running, t) * free;
      final plain = _ankleOver(foot.sole, foot.yaw, max(0, foot.pitch));
      if (w > 0) {
        final (at, yaw, dip) = swing(p.off, q.on, u);
        return (_blend(plain, at, w), yaw, _mix(foot.pitch, dip, w), false);
      }
      return (plain, foot.yaw, max(0, foot.pitch), false);
    }
    return (
      _ankleOver(foot.sole, foot.yaw, max(0, foot.pitch)),
      foot.yaw,
      max(0, foot.pitch),
      foot.planted,
    );
  }

  Figure pose(double t) {
    final fig = Figure(), a = actor, b = _body(t), f = b.f;
    final base = _yawed(b.yaw), up = Vector3(0, 1, 0);
    final (shot, finish, gather) = _shot(t);
    final run = a._read(a._running, t), guard0 = a._read(a._guard, t);
    final guard = guard0 * (1 - run * .85);
    final screen = a._read(a._screen, t) * (1 - run);
    final reach = _holding(t), ball = acting.ball(t);
    final (i, u) = a._when(t);
    final plan = acting.movie.plans[i], beat = plan.dribble(u);
    final handling = beat != null && beat.owner == a.id;
    final dribble = handling
        ? smooth(
            min(
                  beat.first ? u - beat.start : 1.0,
                  beat.last ? beat.end - u : 1.0,
                ) *
                plan.duration /
                120,
          )
        : 0.0;
    final left = handling ? plan.leftShare(beat, u) : 0.0;
    final pass = plan.exchangePose(a.id, u), passing = pass?.weight ?? 0.0;
    final set =
        smooth((shot + gather) / (gather * .47)) *
        (1 - smooth((shot - .58) / .5));

    // Lean into speeding up, away from slowing down, and into bends.
    final here = _glide(t);
    final push = (_glide(t + .07) + _glide(t - .07) - here * 2) / .0049;
    final act = finish != null
        ? _window(shot, -.78, -.52, .42, .86)
        : _window(shot, -.6, -.3, .52, 1.02);
    final ahead0 = _front(b.yaw), side0 = _right(b.yaw);
    final lean =
        (.034 * push.dot(ahead0)).clamp(-.2, .24) * (1 - act) +
        .1 * run * smooth((a._read(a._speed, t) - 2) / 4) +
        .1 * guard +
        .1 * screen +
        .08 * dribble +
        (pass == null ? 0 : passing * (pass.offer != null ? .16 : .08));
    final bank = (.03 * push.dot(side0)).clamp(-.2, .2) * (1 - act);
    Matrix3 tip(double share) {
      final axis = side0 * (-lean * share) - ahead0 * (-bank * share);
      final angle = axis.length;
      if (angle < 1e-6) return Matrix3.identity();
      return Quaternion.axisAngle(axis / angle, angle).asRotationMatrix();
    }

    Matrix3 tipped(double share, Matrix3 m) => tip(share) * m as Matrix3;
    Matrix3 twisted(double angle, Matrix3 m) =>
        (_yawed(b.yaw + angle) * base.transposed()) * m as Matrix3;

    // The trunk opens towards a ball at the side and towards a pass.
    final focus = a._read(a._mark, t) * guard;
    final open =
        .5 * reach * (1 - dribble * .75) * (1 - set) * (1 - passing) +
        .35 * focus +
        (pass == null ? 0 : pass.turn * passing);
    final pelvis = twisted(
      open * .4,
      tipped(.45, base * _axes(_get(f, 1), _get(f, 2)) as Matrix3),
    );
    final chest = twisted(
      open,
      tipped(1, base * _axes(_get(f, 3), _get(f, 4)) as Matrix3),
    );
    final belly = _between(pelvis, chest, .5);

    // Feet first. A planted foot rolls onto its toes before the hips give in.
    final feet = [for (int s = 0; s < 2; s++) _step(s, t, b)];
    final hip = Vector3.copy(b.middle);
    final (leap, low) = a._leap(t);
    hip.y += leap - low;
    if (leap > 0) {
      for (int s = 0; s < 2; s++) {
        final (at, yaw, pitch, _) = feet[s];
        // Toes hang down in the air.
        feet[s] = (
          at + up * leap,
          yaw,
          _mix(pitch, .7, smooth(leap / .2)),
          false,
        );
      }
    }
    Vector3 joint(int s) =>
        hip + pelvis.transformed(Vector3(s == 0 ? -.092 : .092, 0, 0));
    const full = leg * .992;
    for (int s = 0; s < 2; s++) {
      var (at, yaw, pitch, stands) = feet[s];
      if (!stands) continue;
      final sole = at - (_ankleOver(Vector3.zero(), yaw, pitch));
      if ((at - joint(s)).length > full) {
        double lo = pitch, hi = 1.05;
        for (int k = 0; k < 12; k++) {
          final mid = (lo + hi) / 2;
          if ((_ankleOver(sole, yaw, mid) - joint(s)).length > full) {
            lo = mid;
          } else {
            hi = mid;
          }
        }
        pitch = hi;
        at = _ankleOver(sole, yaw, pitch);
      }
      feet[s] = (at, yaw, pitch, stands);
      // Whatever is still missing comes from sinking a little.
      final d = at - joint(s), flat = Offset(d.x, d.z).distance;
      final drop = -d.y - sqrt(max(.2, full * full - flat * flat));
      if (drop > 0) hip.y -= min(drop, .14);
    }
    void bone(int k, Vector3 at, Matrix3 turn) {
      fig.at[k].setFrom(at);
      fig.turn[k].setFrom(turn);
    }

    bone(Bone.pelvis, hip, pelvis);
    final waist = hip + pelvis.getColumn(1) * .1;
    final ribs = waist + belly.getColumn(1) * .17;
    final neck = ribs + chest.getColumn(1) * .28;
    bone(Bone.belly, waist, belly);
    bone(Bone.chest, ribs, chest);

    // Both knees first, so that they can make way for each other.
    final bends = <Vector3>[], heels = <Vector3>[];
    for (int s = 0; s < 2; s++) {
      final (at, yaw, _, _) = feet[s];
      final pole = _get(f, _Take._leg ~/ 3 + s * 3 + 1);
      final toes = _front(b.yaw + .55 * sin(yaw - b.yaw));
      bends.add(
        _blend(toes, base.transformed(pole) * 2, .3)..add(Vector3(0, .1, 0)),
      );
      heels.add(Vector3.copy(at));
    }
    final hips = [joint(0), joint(1)];
    final knees = kneesApart(
      hips,
      [
        for (int s = 0; s < 2; s++)
          bendJoint(hips[s], heels[s], thigh, shin, bends[s]),
      ],
      heels,
      pelvis.getColumn(0),
    );
    for (int s = 0; s < 2; s++) {
      var (at, yaw, pitch, stands) = feet[s];
      final from = hips[s], bend = bends[s], mid = knees[s];
      final wanted = Vector3.copy(at);
      at = heels[s];
      final turnA = _hang(from, mid, -bend), turnB = _hang(mid, at, -bend);
      bone(Bone.thigh + s, from, turnA);
      bone(Bone.knee + s, mid, _between(turnA, turnB, .5));
      bone(Bone.shin + s, mid, turnB);
      final flat = _yawed(yaw);
      final foot = flat * Matrix3.rotationX(-pitch) as Matrix3;
      bone(Bone.foot + s, at, foot);
      final ballOf = at + foot.transformed(Vector3(0, .025 - ankle, -.14));
      // Toes stay flat on the floor under a raised heel.
      final bent = pitch <= 0
          ? foot
          : flat * Matrix3.rotationX(-pitch * (stands ? 0 : .55)) as Matrix3;
      bone(Bone.toe + s, ballOf, bent);
      fig.sole[s].setFrom(at - (_ankleOver(Vector3.zero(), yaw, pitch)));
      fig.planted[s] = stands && (wanted - at).length < 1e-3;
    }

    // Eyes on the ball, within what a neck allows.
    final skull = neck + _blend(chest.getColumn(1), up, .35).normalized() * .1;
    var head = tipped(.3, base * _axes(_get(f, 5), _get(f, 6)) as Matrix3);
    if (ball != null) {
      final to = ball - skull, near = Offset(to.x, to.z).distance;
      final facing = atan2(-chest.entry(0, 2), chest.entry(2, 2));
      final way = near < .05 ? facing : atan2(to.x, -to.z);
      final swivel = wrap(way - facing);
      // Someone behind is not worth breaking a neck for.
      final turn =
          swivel.clamp(-1.15, 1.15) * smooth((3.1 - swivel.abs()) / .9);
      final tilt = atan2(to.y, max(.7, near)).clamp(-.5, .6);
      final look =
          _yawed(facing + turn) * Matrix3.rotationX(tilt * .8) as Matrix3;
      final mine = reach * smooth((.9 - near) / .4);
      head = _between(head, look, (.82 - .5 * mine) * (1 - run * .25));
    }
    bone(Bone.neck, neck, _between(chest, head, .45));
    bone(Bone.head, skull, head);

    final trunk = atan2(-chest.entry(0, 2), chest.entry(2, 2));
    final across = _right(trunk), ahead = _front(trunk);
    final snap = smooth((shot + .03) / .13);
    final active = a.piece.activeArms;
    final contest = a._read(a._pressure, t) * guard;
    for (int s = 0; s < 2; s++) {
      final sign = s == 0 ? -1.0 : 1.0, at = _Take._arm ~/ 3 + s * 3;
      final lift = smooth((_get(f, at + 1).y + .2) / 1.1);
      final shoulder =
          neck +
          chest.transformed(Vector3(.185 * sign * (1 - .1 * lift), -.055, 0)) +
          chest.getColumn(1) * (.055 * lift);
      Vector3 point(double x, double y, double z) =>
          shoulder + across * (x * sign) + ahead * z + up * y;
      final swung = twisted(open, tipped(.7, base));
      var wrist = shoulder + swung.transformed(_get(f, at + 1)) * arm;
      var pole = swung.transformed(_get(f, at + 2)) * 3;
      pole.add(chest.getColumn(2) * .25 + across * (sign * .12));
      // Fingers and palm, and how much they matter against the forearm.
      var tips = ahead + up * .2, palm = across * -sign, hold = 0.0;
      var curl = _mix(.42, .75, run);
      void aim(Vector3 w, Vector3 f, Vector3 n, Vector3 p, double k) {
        wrist = _blend(wrist, w, k);
        tips = _blend(tips, f.normalized(), hold < .01 ? 1 : k);
        palm = _blend(palm, n.normalized(), hold < .01 ? 1 : k);
        pole = _blend(pole, p, k);
        hold = max(hold, k);
        curl = _mix(curl, .3, k);
      }

      // The palm rests on the ball on the side [c].
      void touch(
        Vector3 centre,
        Vector3 c,
        Vector3 f,
        Vector3 p,
        double k, [
        double away = 0,
      ]) {
        final n = c.normalized();
        var along = f - n * f.dot(n);
        along = along.normalized();
        aim(
          centre + n * (ballSize + .022 + away) - along * grip,
          along,
          -n,
          p,
          k,
        );
      }

      if (guard > 0) {
        final wave = active
            ? acting.movie.plans[i].armWave(a.id, u, sign)
            : .12 * sin(t * 1.9 + a.phase + sign);
        final high = active && ball != null
            ? contest * smooth((ball.y - 1.25) / .8)
            : 0.0;
        final raise = max(0.0, wave);
        aim(
          point(
            .335 - .12 * raise,
            -.17 + .06 * sign * focus + .36 * _mix(wave, 1, high),
            .24 + .1 * raise,
          ),
          up * (.35 + raise) + ahead * .7 + across * (.45 * sign),
          ahead + across * (-.35 * sign) - up * .1,
          across * (sign * .55) - up * .8 - ahead * .35,
          guard,
        );
        curl = _mix(curl, .18, guard);
      }
      if (screen > 0) {
        aim(
          neck +
              chest.transformed(
                Vector3(-.045 * sign, -.31 - .05 * s, -.205 - .035 * s),
              ),
          across * (-sign) + up * .25,
          -ahead,
          across * (sign * .8) - up * .6 + ahead * .1,
          screen,
        );
      }
      final roll = max(0.0, a._read(a._screen, t - .32) - screen);
      final after = a._steps.fold<double>(
        0,
        (w, r) => max(w, _window(t - r, .05, .25, .3, .8)),
      );
      final target = max(roll, after * .7) * (1 - reach);
      if (target > 0) {
        aim(
          point(-.02, -.2, .33),
          up + ahead * .5,
          ahead,
          across * (sign * .5) - up,
          target,
        );
      }
      if (ball != null && reach > 0) {
        final elbows = across * (sign * .55) - up * .75 - ahead * .45;
        final carry = reach * (1 - dribble);
        // Ready hands reach towards a ball that is still coming.
        final far = max(0.0, (ball - shoulder).length - .62);
        final spot = far > 0
            ? shoulder + (ball - shoulder).normalized() * .6
            : ball;
        touch(
          spot,
          across * sign - ahead * .38 - up * .12,
          ahead + up * .45,
          elbows,
          carry,
          .05 * smooth(far * 3),
        );
        if (dribble > 0) {
          final mine = s == 0 ? left : 1 - left;
          final top = Vector3(ball.x, max(ball.y, .84), ball.z);
          final press = smooth((ball.y - .8) / .22);
          touch(
            top,
            up - ahead * .22 + across * (sign * .25),
            ahead - up * _mix(.75, .05, press),
            across * (sign * .3) - ahead * .9 - up * .2,
            reach * dribble * mine,
          );
          // The free arm guards the ball without copying a statue.
          final keep = point(.1, -.27, .27);
          wrist = _blend(
            wrist,
            _blend(keep, wrist, .5 * run),
            dribble * (1 - mine) * .75,
          );
        }
      }
      if (pass != null && ball != null && pass.offer != null) {
        final gone = smooth(((pass.sending ? pass.dt : -pass.dt) - .07) / .135);
        touch(
          _blend(ball, point(-.06, -.24, .3), gone),
          pass.sending ? up * sign + ahead * -.25 : across * sign - ahead * .2,
          pass.sending ? ahead + across * (-.35 * sign) : ahead + up * .1,
          across * (sign * .55) - up * .6 - ahead * .5,
          passing,
          .05 * gone,
        );
      } else if (pass != null && ball != null) {
        final moment = t - pass.dt, free = pass.sending == (pass.dt > 0);
        var spot = ball;
        if (free) {
          final moved = a.place(t) - a.place(moment);
          spot = acting.ball(moment)! + Vector3(moved.dx, 0, moved.dy);
        }
        final flick = pass.sending ? smooth(pass.dt / .1) : 0.0;
        final wait = free && !pass.sending ? smooth(-pass.dt / .22) : 0.0;
        final elbows = across * (sign * .6) - up * .85 - ahead * .2;
        touch(
          spot,
          across * sign - ahead * (.55 + .2 * flick),
          ahead + up * _mix(.75, pass.bounce ? -.55 : -.15, flick),
          elbows,
          passing,
          .045 * wait,
        );
        if (flick > 0) {
          // Arms finish long, thumbs down, and stay out for a moment.
          aim(
            point(.03, pass.bounce ? -.3 : -.06, pass.bounce ? .44 : .53),
            ahead - up * (pass.bounce ? .7 : .3) + across * (sign * .2),
            across * (sign * .75) - up * .5,
            elbows,
            passing * flick,
          );
        }
      }
      if (set > 0 && ball != null) {
        final main = s == (finish ?? 1);
        final gone = shot > 0, from = gone ? acting.ball(t - shot)! : ball;
        final rise = smooth((shot + .42) / .3);
        final still = 1 - smooth(shot / .12);
        final under = ahead * .5 - up * .15;
        if (main) {
          // Under and behind the ball, elbow in, then the wrist folds over.
          touch(
            from,
            -ahead * _mix(.8, .62, rise) -
                up * _mix(.35, .85, rise) +
                across * (sign * _mix(.45, .05, rise)),
            up * _mix(.6, .85, rise) - ahead * (.7 * rise * (1 - snap)),
            ahead * .55 - up + across * (sign * .12),
            set * still,
          );
          if (gone) {
            final fall = smooth((shot - .28) / .5);
            aim(
              point(-.03, .5 - .16 * fall, .22 + .05 * fall),
              ahead * .75 - up * (.95 * snap),
              ahead * .4 - up,
              under,
              set * (1 - still),
            );
          }
        } else {
          final drop = finish == null
              ? smooth((shot - .1) / .5)
              : smooth((shot + .3) / .25);
          touch(
            from,
            across * sign - ahead * .18 + up * .05,
            up + ahead * .25,
            across * (sign * .85) - up * .45 + ahead * .25,
            set * still * (1 - drop),
          );
          if (finish != null) {
            // The free arm guards the finish in front of the body.
            aim(
              point(.13, -.06, .3),
              up * .8 + ahead * .5,
              ahead * .5 - across * sign,
              across * (sign * .8) - up * .7,
              set * drop,
            );
          }
          if (gone && finish == null) {
            aim(
              point(-.03, .33 - .26 * drop, .27),
              up + ahead * .3,
              across * -sign,
              across * (sign * .85) - up * .5,
              set * (1 - still) * (1 - .6 * drop),
            );
          }
        }
      }
      // A hand on its way to the ball goes around the belly.
      final tall = (neck - hip).normalized();
      for (int k = 0; k < 6; k++) {
        final d = wrist - hip, h = d.dot(tall);
        if (h < -.05 || h > .5) break;
        final o = d - tall * h, x = o.dot(across), z = o.dot(ahead);
        final short = 1 - sqrt(x * x / (.17 * .17) + z * z / (.125 * .125));
        if (short <= 0) break;
        wrist += (ahead + across * (sign * .7)) * (short * .07);
      }
      pole = elbowOut(
        hip,
        tall,
        across,
        shoulder,
        wrist,
        pole,
        sign,
        upper: upperArm,
        fore: foreArm,
      );
      final mid = bendJoint(shoulder, wrist, upperArm, foreArm, pole);
      final turnA = _hang(shoulder, mid, pole);
      var turnB = _hang(mid, wrist, pole);
      var turnC = turnB;
      if (hold > 0) {
        final x = palm * -sign, y = tips * -1.0;
        turnC = _between(turnB, _axes(x, y), hold);
        // The forearm shares the twist of the hand.
        turnB = _hang(
          mid,
          wrist,
          _blend(turnB.getColumn(2), turnC.getColumn(2), .5 * hold),
        );
      }
      bone(
        Bone.clavicle + s,
        neck + chest.transformed(Vector3(.03 * sign, -.05, 0)),
        chest,
      );
      bone(Bone.upper + s, shoulder, turnA);
      bone(Bone.elbow + s, mid, _between(turnA, turnB, .5));
      bone(Bone.fore + s, mid, turnB);
      bone(Bone.hand + s, wrist, turnC);
      // Fingers close towards the palm.
      final bent = turnC * Matrix3.rotationZ(-curl * sign) as Matrix3;
      bone(Bone.fingers + s, wrist - turnC.getColumn(1) * .09, bent);
    }
    return fig;
  }
}
