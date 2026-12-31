import 'dart:math';
import 'dart:ui';
import 'model.dart';

/// The defenses that can be suggested.
enum Cover {
  man('Man-to-man'),
  twoThree('2-3 zone'),
  threeTwo('3-2 zone'),
  oneThreeOne('1-3-1 zone');

  final String label;
  const Cover(this.label);
}

/// Puts defenders in the play and moves them from slide to slide, as the
/// ball, the cuts and the screens ask for. Attackers, the ball and everything
/// a coach placed or drew stay as they are. What an earlier suggestion made is
/// worked out again, except where the coach changed it.
void suggestDefense(Play play, Cover cover, {bool switches = false}) =>
    _Suggestion(play, cover, switches)._make();

/// Something suggested that the coach has changed on slide [index] is theirs
/// from now on. Whoever was placed by hand is run to by the line before.
void adopt(List<Stage> path, int index, Object thing) {
  if (thing is Line) thing.suggested = false;
  if (thing is! Piece || !thing.suggested) return;
  thing
    ..suggested = false
    ..manual = true;
  if (index == 0) return;
  for (final l in path[index - 1].lines) {
    if (l.suggested && l.from == thing.id) {
      l.points = [...l.points.take(l.points.length - 1), thing.pos];
    }
  }
}

/// Whether the play has someone to defend against.
bool defendable(Play p) =>
    p.slides.any((s) => s.items.any((i) => i.kind == 'Attack'));

const _rim = Offset(7.5, 1.575);

/// Where the ball is on a court with the basket at the top, and where the
/// five of a zone stand then. The left side is the mirror of the right.
const _balls = [
  Offset(7.5, 9.1), // Top
  Offset(13, 6), // Wing
  Offset(14.2, 1.8), // Corner
  Offset(7.5, 5.2), // High post
  Offset(10.6, 2.6), // Low post
];
const _zones = {
  Cover.twoThree: (
    // Two guards, two forwards and the center.
    mirror: [1, 0, 3, 2, 4],
    at: [
      [(5.9, 6.8), (9.1, 6.8), (3.3, 3.6), (11.7, 3.6), (7.5, 3.2)],
      [(8.3, 5.6), (11.9, 5.2), (5.4, 2.8), (12.0, 2.6), (8.9, 2.9)],
      [(8.3, 4.7), (11.6, 4.9), (6.4, 2.5), (12.9, 1.9), (10.0, 2.3)],
      [(5.9, 5.6), (9.1, 5.6), (4.6, 2.6), (10.4, 2.6), (7.5, 3.9)],
      [(7.9, 4.2), (10.6, 4.6), (6.3, 2.3), (12.0, 2.4), (9.6, 2.3)],
    ],
  ),
  Cover.threeTwo: (
    // The point, two wings and two at the baseline.
    mirror: [0, 2, 1, 4, 3],
    at: [
      [(7.5, 7.6), (4.0, 5.7), (11.0, 5.7), (5.0, 2.8), (10.0, 2.8)],
      [(9.0, 6.0), (6.0, 4.6), (11.9, 5.4), (7.0, 2.6), (11.4, 2.5)],
      [(8.9, 4.9), (5.9, 3.0), (11.8, 4.6), (9.0, 2.4), (12.9, 1.9)],
      [(7.5, 6.5), (5.4, 5.3), (9.6, 5.3), (6.2, 3.0), (8.8, 3.0)],
      [(8.2, 4.6), (5.6, 3.3), (10.9, 4.2), (7.4, 2.5), (9.7, 2.3)],
    ],
  ),
  Cover.oneThreeOne: (
    // The point, two wings, the middle and the runner on the baseline.
    mirror: [0, 2, 1, 3, 4],
    at: [
      [(7.5, 7.9), (3.6, 5.8), (11.4, 5.8), (7.5, 5.0), (7.5, 2.3)],
      [(10.6, 7.2), (6.0, 3.2), (12.0, 5.3), (9.0, 4.5), (11.6, 2.2)],
      [(9.9, 6.0), (6.4, 3.0), (12.3, 4.2), (9.6, 2.8), (12.9, 1.9)],
      [(7.5, 6.8), (5.2, 5.0), (9.8, 5.0), (7.5, 3.9), (7.5, 2.2)],
      [(8.2, 5.2), (6.4, 2.6), (10.8, 4.4), (9.4, 3.0), (11.6, 2.0)],
    ],
  ),
};

/// The five places of a zone with the ball at [ball].
List<Offset> _shell(Cover cover, Offset ball) {
  final zone = _zones[cover]!;
  final at = Offset(ball.dx, min(ball.dy, 9.1));
  final sum = List.filled(5, Offset.zero);
  var all = 0.0;
  void add(Offset key, Offset Function(int) place) {
    final w = 1 / (pow((at - key).distance, 3) + .05);
    all += w;
    for (var k = 0; k < 5; k++) {
      sum[k] += place(k) * w;
    }
  }

  for (final (i, key) in _balls.indexed) {
    Offset spot(int k) => Offset(zone.at[i][k].$1, zone.at[i][k].$2);
    add(key, spot);
    if (key.dx != 7.5) {
      add(Offset(15 - key.dx, key.dy), (k) {
        final o = spot(zone.mirror[k]);
        return Offset(15 - o.dx, o.dy);
      });
    }
  }
  return [for (final o in sum) o / all];
}

double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;
Offset _unit(Offset o) => o.distance < 1e-6 ? Offset.zero : o / o.distance;

/// Where one defender stands for [man]. On the ball between it and the
/// basket; off it further away the further the ball is, towards both.
Offset _guard(Offset man, Offset ball, {bool on = false, bool shot = false}) {
  final room = (man - _rim).distance, home = _unit(_rim - man);
  if (on) {
    final back = shot ? 1.0 : 1.4 + .25 * ((room - 7.5) / 3).clamp(0.0, 3.0);
    return man + home * min(back, room * .6);
  }
  // Between a rebounder and the basket.
  if (shot) return man + home * min(.95, room * .45);
  final gap = (ball - man).distance, u = ((gap - 3) / 8).clamp(0.0, 1.0);
  return man +
      home * min(1 + 1.1 * u, room * .5) +
      _unit(ball - man) * min(.5 + 1.1 * u, gap * .35);
}

/// Who guards whom, or which place of a zone someone has.
class _State {
  final man = <String, String>{};
  final slot = <String, int>{};

  /// Screens that stand and nobody has used yet.
  final screens = <String>{};
  _State();
  _State.of(_State s) {
    man.addAll(s.man);
    slot.addAll(s.slot);
    screens.addAll(s.screens);
  }
}

class _Suggestion {
  final Play play;
  final Cover cover;
  final bool switches;
  _Suggestion(this.play, this.cover, this.switches);

  /// The far basket is attacked: everything is worked out as for the near one.
  late final bool far;
  Offset _turn(Offset o) => far ? Offset(15 - o.dx, 28 - o.dy) : o;

  /// Defenders this suggestion may move.
  final mine = <String>{};

  void _make() {
    far = _far();
    final all = play.all.toList();
    final ids = {
      for (final s in all)
        for (final p in s.items)
          if (p.suggested) p.id,
    };
    for (final s in all) {
      s.lines.removeWhere((l) => l.suggested && ids.contains(l.from));
    }
    for (final id in ids) {
      final touched = all.any(
        (s) =>
            s.owner == id ||
            s.lines.any((l) => l.from == id || l.to == id) ||
            s.items.any((p) => p.id == id && !p.suggested),
      );
      if (touched) {
        mine.add(id);
      } else {
        for (final s in all) {
          s.items.removeWhere((p) => p.id == id);
        }
      }
    }
    final after = <int, _State>{};
    _walk(play.slides, 0, _State(), null, after);
    for (final o in play.options) {
      _walk(play.path(o), o.after + 1, _State.of(after[o.after]!), o, {});
    }
    play.propagate(0);
  }

  bool _far() {
    if (!play.full) return false;
    for (final s in play.slides.reversed) {
      for (final l in s.lines.reversed) {
        if (l.kind == 'Shot') return l.points.last.dy > 14;
      }
    }
    final last = TransitionPlan(play.slides.last);
    return (last.ball(1)?.dy ?? 0) > 14;
  }

  void _walk(
    List<Stage> path,
    int from,
    _State now,
    Branch? way,
    Map<int, _State> after,
  ) {
    for (var i = from; i < path.length; i++) {
      _slide(path, i, now, way);
      after[i] = _State.of(now);
    }
  }

  void _slide(List<Stage> path, int i, _State now, Branch? way) {
    final s = path[i], next = i + 1 < path.length ? path[i + 1] : null;
    final men = [
      for (final p in s.items)
        if (p.kind == 'Attack') p,
    ];
    now.man.removeWhere((d, m) => s.find(d) == null || s.find(m) == null);
    now.slot.removeWhere((d, _) => s.find(d) == null);
    if (men.isEmpty) return;
    final time = 2400 / s.rate;
    final plan = TransitionPlan(s, next, const {}, time);
    Offset at(String id, double t) => _turn(plan.tracks[id]!.at(t));
    final holder = s.find(plan.initial)?.kind == 'Attack' ? plan.initial : null;
    final ball = _turn(plan.ball(0) ?? men.first.pos);
    _join(path, i, now, way, men, at, holder, ball);

    // Where everyone starts, and the way they look: at the ball, and off it
    // at the man too.
    final team = [
      for (final p in s.items)
        if (now.man.containsKey(p.id) || now.slot.containsKey(p.id)) p,
    ];
    for (final d in team) {
      if (!mine.contains(d.id) || !d.suggested) continue;
      final man = now.man[d.id], me = _turn(d.pos);
      final look = man == null || man == holder
          ? ball
          : (at(man, 0) + ball) / 2;
      final a = bearingOf(_turn(look) - _turn(me)) * 180 / pi;
      d.angle = (a / 5).round() * 5 % 360;
    }
    // A last slide on which nothing happens only shows where all ended.
    if (next == null && i > 0 && s.lines.isEmpty) return;

    // How it ends. A shot is contested where it leaves the hand.
    final shot = plan.transfers.where((f) => f.kind == 'Shot').lastOrNull;
    final shooter = shot?.from;
    final keeper = shooter ?? next?.owner ?? plan.finalOwner;
    final end = shot != null && shooter != null && plan.tracks[shooter] != null
        ? at(shooter, shot.start)
        : keeper != null && plan.tracks[keeper] != null
        ? at(keeper, 1)
        : _turn(next?.loose ?? plan.ball(1) ?? _turn(ball));

    // Screens that are set now or stand since the slide before.
    final set = {
      for (final l in s.lines)
        if (l.kind == 'Screen' && s.find(l.from)?.kind == 'Attack') l.from!,
    };
    final stand = {
      for (final id in now.screens)
        if (plan.tracks[id] != null) id: at(id, 0),
      for (final id in set) id: at(id, 1),
      for (final f in plan.transfers)
        if (f.kind == 'Handoff' && plan.tracks[f.from] != null)
          f.from!: at(f.from!, f.start),
    };
    final used = <(String, String)>[];
    for (final MapEntry(key: by, value: spot) in stand.entries) {
      for (final m in men) {
        final track = plan.tracks[m.id]!;
        if (m.id == by || track.length < 1) continue;
        var near = 9.0, moment = 0.0;
        for (var t = 0.0; t <= 1; t += .02) {
          final d = (at(m.id, t) - spot).distance;
          if (d < near) (near, moment) = (d, t);
        }
        if (near < 1.5 && (at(m.id, 1) - at(m.id, moment)).distance > .7) {
          used.add((m.id, by));
        }
      }
    }
    now.screens
      ..clear()
      ..addAll(set.difference({for (final (_, by) in used) by}));

    String? guards(String man) =>
        now.man.entries.where((e) => e.value == man).firstOrNull?.key;
    final trail = <String, Offset>{}, helps = <String>{};
    for (final (m, by) in used) {
      final a = guards(m), b = guards(by);
      if (a == null || b == null) continue;
      if (switches && mine.contains(a) && mine.contains(b)) {
        now.man[a] = by;
        now.man[b] = m;
      } else {
        trail[a] = stand[by]!;
        if (m == keeper && shot == null) helps.add(b);
      }
    }

    // Where the defense wants to be when the slide ends.
    final goals = <String, Offset>{};
    if (cover == Cover.man) {
      for (final d in team) {
        final man = now.man[d.id];
        if (man == null) continue;
        final to = man == shooter ? end : at(man, 1), on = man == keeper;
        var goal = _guard(to, end, on: on, shot: shot != null);
        if (on && trail.containsKey(d.id)) {
          // Over the screen, one is late: beside the dribbler, not in front.
          final late = _unit(_turn(d.pos) - to);
          goal = to + _unit(_unit(_rim - to) * .6 + late) * 1.3;
        }
        if (helps.contains(d.id)) {
          goal = end + _unit(_rim - end) * 1.8 + _unit(to - end) * .5;
        } else if (set.contains(man) &&
            stand[man] != null &&
            now.screens.contains(man) &&
            keeper != null &&
            (stand[man]! - end).distance < 2.4) {
          // Up to the level of a ball screen, where the dribbler comes out.
          final home = _unit(_rim - to), side = to - end;
          goal = to + home * 1.25 + _unit(side - home * _dot(side, home)) * .9;
        }
        goals[d.id] = goal;
      }
    } else {
      final shell = _shell(cover, end);
      for (final MapEntry(key: d, value: k) in now.slot.entries) {
        goals[d] = shell[k];
      }
      final free = {...goals.keys};
      final open = {
        for (final m in men) m.id: m.id == shooter ? end : at(m.id, 1),
      };
      if (keeper != null && open.containsKey(keeper)) {
        final spot = _guard(end, end, on: true, shot: shot != null);
        if ((end - _rim).distance < 9.5 && free.isNotEmpty) {
          final d = free.reduce(
            (a, b) => (goals[a]! - spot).distance <= (goals[b]! - spot).distance
                ? a
                : b,
          );
          goals[d] = spot;
          free.remove(d);
        }
        open.remove(keeper);
      }
      // Everyone leans towards who is in their part of the zone.
      while (free.isNotEmpty && open.isNotEmpty) {
        var best = 2.4;
        String? who, whom;
        for (final d in free) {
          for (final m in open.entries) {
            final gap = (goals[d]! - m.value).distance;
            if (gap < best) (best, who, whom) = (gap, d, m.key);
          }
        }
        if (who == null) break;
        goals[who] = Offset.lerp(
          goals[who],
          _guard(open[whom]!, end, shot: shot != null),
          shot != null ? .75 : .4,
        )!;
        free.remove(who);
        open.remove(whom);
      }
    }

    // Nobody can be everywhere: about as fast as a good runner.
    final reach = 4.4 * time / 1000;
    final fixed = <Offset>[for (final m in men) at(m.id, 1)];
    final others = <Offset>[];
    for (final d in team) {
      final then = next?.find(d.id);
      if (mine.contains(d.id) &&
          !s.lines.any((l) => l.from == d.id) &&
          (then == null || then.suggested)) {
        final way = goals[d.id]! - _turn(d.pos);
        goals[d.id] =
            _turn(d.pos) + _unit(way) * min(way.distance, max(.1, reach));
        continue;
      }
      goals.remove(d.id);
      others.add(then == null ? at(d.id, 1) : _turn(then.pos));
      if (then != null &&
          mine.contains(d.id) &&
          !s.lines.any((l) => l.from == d.id)) {
        // The coach placed them on the next slide: that is where they go.
        if ((then.pos - d.pos).distance > .25) {
          s.lines.add(
            Line(
              'Move',
              [d.pos, then.pos],
              from: d.id,
              suggested: true,
              straight: true,
            ),
          );
        }
      }
    }
    _part(goals, fixed, others);
    _routes(
      s,
      next,
      time,
      [
        for (final d in team)
          if (goals.containsKey(d.id)) d,
      ],
      goals,
      trail,
    );
    for (final d in team) {
      if (!goals.containsKey(d.id)) continue;
      final track = s.lines.where((l) => l.from == d.id).firstOrNull;
      next?.find(d.id)
        ?..pos = track?.points.last ?? d.pos
        ..manual = false;
    }
  }

  /// Finds a defender for everyone, or for every place of the zone.
  void _join(
    List<Stage> path,
    int i,
    _State now,
    Branch? way,
    List<Piece> men,
    Offset Function(String, double) at,
    String? holder,
    Offset ball,
  ) {
    final s = path[i];
    final idle = [
      for (final p in s.items)
        if (p.kind == 'Defense' &&
            !now.man.containsKey(p.id) &&
            !now.slot.containsKey(p.id))
          p,
    ];
    var count = s.items.where((p) => p.kind == 'Defense').length;
    final fresh = <String, Offset>{};
    String add(Offset spot, String number) {
      final taken = play.numbers(i, 'Defense', way);
      for (var n = 1; taken.contains(number); n++) {
        number = '$n';
      }
      final d = Piece('Defense', _turn(spot), number: number, suggested: true);
      play.place(i, d, way);
      mine.add(d.id);
      count++;
      fresh[d.id] = spot;
      return d.id;
    }

    /// Who is there already takes the nearest job; the same number first.
    Piece? take(Offset spot, String? number) {
      if (idle.isEmpty) return null;
      final same = idle.where((p) => p.number == number).firstOrNull;
      final d =
          same ??
          idle.reduce(
            (a, b) =>
                (_turn(a.pos) - spot).distance <= (_turn(b.pos) - spot).distance
                ? a
                : b,
          );
      idle.remove(d);
      return d;
    }

    if (cover == Cover.man) {
      final open = [
        for (final m in men)
          if (!now.man.containsValue(m.id)) m,
      ];
      final wanted = {for (final m in open) m.number};
      for (final m in open) {
        final spot = _guard(at(m.id, 0), ball, on: m.id == holder);
        final d =
            idle.where((p) => p.number == m.number).firstOrNull ??
            (idle.any((p) => !wanted.contains(p.number))
                ? take(spot, m.number)
                : null);
        idle.remove(d);
        if (d != null) {
          now.man[d.id] = m.id;
        } else if (count < 5) {
          now.man[add(spot, m.number)] = m.id;
        }
      }
    } else if (now.slot.length < 5) {
      final shell = _shell(cover, ball);
      if (holder != null && (ball - _rim).distance < 9.5) {
        final spot = _guard(ball, ball, on: true);
        var k = 0;
        for (var j = 1; j < 5; j++) {
          if ((shell[j] - spot).distance < (shell[k] - spot).distance) k = j;
        }
        shell[k] = spot;
      }
      for (var k = 0; k < 5; k++) {
        if (now.slot.containsValue(k)) continue;
        final d = take(shell[k], '${k + 1}');
        if (d != null) {
          now.slot[d.id] = k;
        } else if (count < 5) {
          now.slot[add(shell[k], '${k + 1}')] = k;
        }
      }
    }
    _part(
      fresh,
      [for (final m in men) at(m.id, 0)],
      [
        for (final p in s.items)
          if (p.kind == 'Defense' && !fresh.containsKey(p.id)) _turn(p.pos),
      ],
    );
    // They join on this slide and are on all that follow.
    fresh.forEach((id, spot) => s.find(id)!.pos = _turn(spot));
  }

  /// Keeps bodies apart, and everyone on the court.
  void _part(Map<String, Offset> who, List<Offset> men, List<Offset> others) {
    Offset keep(Offset o) =>
        Offset(o.dx.clamp(.3, 14.7), o.dy.clamp(.3, play.full ? 27.7 : 13.7));
    for (var round = 0; round < 24; round++) {
      for (final id in who.keys) {
        var o = who[id]!;
        void away(Offset from, double least, double share) {
          final d = o - from;
          if (d.distance >= least) return;
          final way = d.distance < .02 ? _unit(_rim - o) : _unit(d);
          o += way * (least - d.distance) * share;
        }

        for (final m in men) {
          away(m, 1.08, 1);
        }
        for (final m in others) {
          away(m, 1.1, 1);
        }
        for (final x in who.entries) {
          if (x.key != id) away(x.value, 1.1, .5);
        }
        who[id] = keep(o);
      }
    }
  }

  /// Watches everyone move at once and gives each defender the best way: a
  /// straight one, or else one bend around whoever would be run into, or a
  /// place close by. Those with a shorter way choose last.
  void _routes(
    Stage s,
    Stage? next,
    double time,
    List<Piece> team,
    Map<String, Offset> goals,
    Map<String, Offset> trail,
  ) {
    final plan = TransitionPlan(s, _without(next, team), const {}, time);
    const steps = 24;
    List<Offset> walk(Track t) => [
      for (var k = 0; k <= steps; k++) t.at(k / steps),
    ];
    final ways = <String, List<Offset>>{};
    final seen = <String, List<Offset>>{
      for (final p in s.items)
        if (player(p.kind)) p.id: walk(plan.tracks[p.id]!).map(_turn).toList(),
    };
    final men = {
      for (final p in s.items)
        if (p.kind != 'Defense') p.id,
    };
    final reach = 4.4 * time / 1000 + .3;
    for (final d in team) {
      final from = _turn(d.pos), want = goals[d.id]!;
      final goal = (want - from).distance < .55 ? from : want;
      ways[d.id] = [from, goal];
      seen[d.id] = walk(Track([from, goal]));
    }
    double gapOf(Piece d) => (goals[d.id]! - _turn(d.pos)).distance;
    final order = [...team]..sort((a, b) => gapOf(b).compareTo(gapOf(a)));
    for (var round = 0; round < 3; round++) {
      var calm = true;
      for (final d in order) {
        final from = _turn(d.pos), want = goals[d.id]!;
        final screen = trail[d.id];
        List<Offset> walked = const [];
        double cost(List<Offset> points) {
          final track = Track.line(points);
          walked = walk(track);
          var sum = .35 * (track.length - (want - from).distance).abs();
          sum += (points.last - want).distance * .8;
          sum += 4 * max(0, track.length - reach);
          for (final MapEntry(key: id, value: other) in seen.entries) {
            if (id == d.id) continue;
            final least = men.contains(id) ? 1.0 : .95;
            var worst = 0.0, near = 9.0, side = Offset.zero;
            for (var k = 1; k <= steps; k++) {
              final gap = walked[k] - other[k];
              final far = gap.distance;
              if (far < least) worst = max(worst, least - far);
              if (far < near) (near, side) = (far, gap);
            }
            sum += 14 * worst * worst + 2 * worst;
            // Over a screen, not under it.
            if (screen != null &&
                men.contains(id) &&
                (other.last - screen).distance < .1 &&
                near < 2 &&
                _dot(side, screen - _rim) < 0) {
              sum += .8;
            }
          }
          for (final o in walked) {
            final deep = play.full ? 27.9 : 13.9;
            if (o.dx < .1 || o.dx > 14.9 || o.dy < .1 || o.dy > deep) {
              sum += .5;
            }
          }
          return sum;
        }

        var best = ways[d.id]!;
        var least = cost(best);
        var trace = walked;
        final before = least;
        void attempt(List<Offset> points) {
          // A step this small is not worth a line.
          if (points.length < 3 && (points.last - from).distance < .55) {
            points = [from, from];
          }
          final c = cost(points);
          if (c < least - .02) (best, least, trace) = (points, c, walked);
        }

        void bends(Offset goal) {
          final way = goal - from, long = way.distance;
          final along = long < .3 ? const Offset(1, 0) : way / long;
          for (final off in const [.5, 1.0, 1.6]) {
            for (final sign in const [-1, 1]) {
              final side = Offset(-along.dy, along.dx) * (off * sign);
              for (final part in long < .3 ? const [.5] : const [.3, .5, .7]) {
                attempt([from, from + way * part + side, goal]);
              }
            }
            if (long < .3) {
              attempt([from, from + along * off, goal]);
              attempt([from, from - along * off, goal]);
            }
          }
        }

        attempt([from, want]);
        if (least > .25) bends(want);
        if (least > .5) {
          for (final off in const [.6, 1.1]) {
            for (var k = 0; k < 8; k++) {
              final goal = want + Offset.fromDirection(k * pi / 4, off);
              attempt([from, goal]);
              if (off < 1) bends(goal);
            }
          }
        }
        if (least < before - .02) calm = false;
        ways[d.id] = best;
        seen[d.id] = trace;
      }
      if (calm) break;
    }
    for (final d in team) {
      final points = ways[d.id]!;
      if (points.length < 3 && (points.last - points.first).distance < .55) {
        continue;
      }
      s.lines.add(
        Line(
          'Move',
          [d.pos, for (final o in points.skip(1)) _turn(o)],
          from: d.id,
          suggested: true,
          straight: points.length < 3,
        ),
      );
    }
  }

  /// The next slide with the places that are still to be worked out left open.
  static Stage? _without(Stage? next, List<Piece> team) {
    if (next == null) return null;
    final ids = {for (final d in team) d.id};
    return Stage()
      ..owner = next.owner
      ..loose = next.loose
      ..lines = next.lines
      ..items = [
        for (final p in next.items)
          if (!ids.contains(p.id)) p,
      ];
  }
}

/// Lets [shot] on slide [index] go in, or miss and come down to [by]. Who gets
/// it runs there by an ordinary line, unless the coach drew them one.
void miss(
  Play p,
  int index,
  Line shot, {
  required bool missed,
  String? by,
  Branch? way,
}) {
  final s = p.path(way)[index];
  Offset? landing() {
    shot.rebound = null;
    return TransitionPlan(s).rebounds[shot]?.samples.last;
  }

  // The run to the last place goes with it.
  final old = shot.rebound, last = shot.missed ? landing() : null;
  if (old != null && last != null) {
    s.lines.removeWhere(
      (l) =>
          l.from == old &&
          l.kind == 'Move' &&
          l.points.length == 2 &&
          (l.points.last - last).distance < .01,
    );
  }
  shot.missed = missed;
  if (!missed) return;
  final at = landing(), who = s.find(by);
  shot.rebound = who?.id;
  if (at == null || who == null) return;
  final since = s.lines.indexOf(shot);
  final busy = s.lines.indexed.any(
    (e) =>
        e.$2.from == by &&
        !flight(e.$2.kind) &&
        // A shooter can run in once the ball is gone.
        (shot.from != by || e.$1 > since),
  );
  final from = TransitionPlan(s).tracks[by]!.at(1);
  if (busy || (from - at).distance < .3) return;
  s.lines.add(Line('Move', [from, at], from: by, straight: true));
}

/// Whoever is likely to get the ball: the nearest but for the shooter.
String? rebounder(Stage s, Line shot) {
  final by = shot.rebound, missed = shot.missed;
  shot
    ..missed = true
    ..rebound = null;
  final plan = TransitionPlan(s), at = plan.rebounds[shot]?.samples.last;
  shot
    ..missed = missed
    ..rebound = by;
  if (at == null) return null;
  final all = [
    for (final p in s.items)
      if (p.kind != 'Coach' && player(p.kind) && p.id != plan.initial) p,
  ];
  if (all.isEmpty) return null;
  double far(Piece p) => (plan.tracks[p.id]!.at(1) - at).distance;
  return all.reduce((a, b) => far(a) <= far(b) ? a : b).id;
}

/// Sends every defender without a line on slide [index] between an attacker
/// and the basket. Gives back how many went.
int boxOut(Play p, int index, Line shot, [Branch? way]) {
  final path = p.path(way), s = path[index];
  final next = index + 1 < path.length ? path[index + 1] : null;
  final help = _Suggestion(p, Cover.man, false)..far = shot.points.last.dy > 14;
  final plan = TransitionPlan(s, next, const {}, 2400 / s.rate);
  Offset end(Piece x) => help._turn(plan.tracks[x.id]!.at(1));
  final free = [
    for (final d in s.items)
      if (d.kind == 'Defense' &&
          d.id != shot.rebound &&
          !s.lines.any((l) => l.from == d.id))
        d,
  ];
  final men = [
    for (final m in s.items)
      if (m.kind == 'Attack') m,
  ];
  final open = [...men], left = [...free], goals = <String, Offset>{};
  while (left.isNotEmpty && open.isNotEmpty) {
    var best = double.infinity;
    late Piece who, whom;
    for (final d in left) {
      for (final m in open) {
        final gap = (help._turn(d.pos) - end(m)).distance;
        if (gap < best) (best, who, whom) = (gap, d, m);
      }
    }
    goals[who.id] = _guard(end(whom), end(whom), shot: true);
    left.remove(who);
    open.remove(whom);
  }
  if (goals.isEmpty) return 0;
  help
    .._part(
      goals,
      [for (final m in men) end(m)],
      [
        for (final d in s.items)
          if (d.kind == 'Defense' && !goals.containsKey(d.id)) end(d),
      ],
    )
    .._routes(
      s,
      next,
      2400 / s.rate,
      [
        for (final d in free)
          if (goals.containsKey(d.id)) d,
      ],
      goals,
      const {},
    );
  return goals.length;
}
