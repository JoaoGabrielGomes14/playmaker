import 'dart:math';
import 'dart:ui';
import 'model.dart';

enum Doubt {
  speed('{0} would have to run about {1} km/h here. Give it more time.'),
  same('{0} and {1} end up in the same place.'),
  close('{0} and {1} stay close together. More room is harder to guard.'),
  jump('The ball goes from {0} to {1} without a pass.'),
  missing('There is no ball here, but there is one on other slides.'),
  floor('Nobody goes for the ball on the floor.'),
  outside('{0} steps out of bounds with the ball.'),
  halfway('The ball goes back over halfway. That is a turnover.'),
  lane('{0} is in the lane for about {1} seconds. Three is the most.'),
  many('One team has {0} players here. Five may play at a time.');

  final String text;
  const Doubt(this.text);
}

/// Something worth a second look. Never an error: the coach knows best.
class Hint {
  final Doubt doubt;

  /// The slide of the main line, or of the path of [way].
  final int slide;
  final Branch? way;
  final List<Piece> who;
  final int amount;
  const Hint(
    this.doubt,
    this.slide, {
    this.way,
    this.who = const [],
    this.amount = 0,
  });

  /// The same doubt about the same players, on whichever slide.
  String get key =>
      [doubt.name, ...who.map((p) => p.id).toList()..sort()].join(' ');

  /// What goes into the text.
  List<Object> get words => [
    for (final p in who) label(p),
    if (amount > 0) amount,
  ];
}

/// How a player is called in a text, as on the court.
String label(Piece p) => '${p.kind == 'Defense' ? 'x' : ''}${p.number}';

/// Faster than the best players run with a start and a stop, in m/s.
const _sprint = 9.0;
const _touching = .45, _crowded = 1.9, _patience = 7.0;
const _court = Rect.fromLTRB(0, 0, 15, 28);

/// What a careful assistant would mention about [p], each doubt once, on the
/// first slide where it shows. The coach's [Play.quiet] ones are left out
/// unless [all].
List<Hint> hintsFor(Play p, {bool all = false}) {
  final found = <String, Hint>{};
  for (final way in [null, ...p.options]) {
    for (final h in _look(p, way)) {
      if (all || !p.quiet.contains(h.key)) found.putIfAbsent(h.key, () => h);
    }
  }
  int place(Hint h) =>
      h.slide + (h.way == null ? 0 : 1000 * (p.options.indexOf(h.way!) + 1));
  return found.values.toList()..sort((a, b) => place(a) - place(b));
}

Iterable<Hint> _look(Play p, Branch? way) sync* {
  final path = p.path(way), movie = Movie(p.along(way));
  Hint hint(Doubt t, int i, [List<Piece> who = const [], int amount = 0]) =>
      Hint(t, i, way: Play.own(i, way) ? way : null, who: who, amount: amount);
  bool ball(Stage s) => s.owner != null || s.loose != null;
  final played = path.any(ball);
  // Where the team that shoots is going, on a full court.
  final aim = path
      .expand((s) => s.lines)
      .where((l) => l.kind == 'Shot')
      .firstOrNull
      ?.points
      .last;
  String? team;
  var front = false, had = false;
  final since = <String, double>{};

  for (final (i, plan) in movie.plans.indexed) {
    final s = path[i], next = i + 1 < path.length ? path[i + 1] : null;
    final people = [
      for (final x in s.items)
        if (player(x.kind) && x.kind != 'Coach') x,
    ];
    final still = next == null && i > 0 && s.lines.isEmpty;
    final seconds = plan.duration / 1000;

    if (!still) {
      for (final x in people) {
        final t = plan.tracks[x.id]!;
        var top = 0.0;
        for (final (from, to, way) in t.legs) {
          if (way > 1.5) top = max(top, way / ((to - from) * seconds));
        }
        if (top > _sprint) {
          yield hint(Doubt.speed, i, [x], (top * 3.6).round());
        }
      }
    }

    // Two bodies in one spot, unless the ball or a screen brings them there.
    final together = {
      for (final l in s.lines)
        if (l.kind == 'Handoff' || l.kind == 'Screen') ...[l.from, l.to],
    };
    Offset end(Piece x) => plan.tracks[x.id]!.at(1);
    bool stays(Piece x) =>
        plan.tracks[x.id]!.length < .1 &&
        !together.contains(x.id) &&
        x.id != plan.initial &&
        x.id != plan.finalOwner &&
        (next == null || !next.lines.any((l) => l.from == x.id));
    for (final (k, a) in people.indexed) {
      for (final b in people.skip(k + 1)) {
        final gap = (end(a) - end(b)).distance;
        if (gap < _touching) {
          yield hint(Doubt.same, i, [a, b]);
        } else if (gap < _crowded &&
            a.kind == 'Attack' &&
            b.kind == 'Attack' &&
            !still &&
            s.lines.isNotEmpty &&
            // Away from the lane, where they only take room from each other.
            [a, b].every((x) => stays(x) && _open(end(x), p.full))) {
          yield hint(Doubt.close, i, [a, b]);
        }
      }
    }

    if (played && !ball(s) && s.lines.isNotEmpty) {
      yield hint(Doubt.missing, i);
    }
    // As drawn: the film itself fills in a pass that is not there.
    final from = s.find(TransitionPlan(s).finalOwner);
    final to = next?.find(next.owner);
    if (next != null && from != null && to != null && from.id != to.id) {
      yield hint(Doubt.jump, i, [from, to]);
    }
    if (had &&
        s.owner == null &&
        s.loose != null &&
        plan.finalOwner == null &&
        s.lines.isNotEmpty &&
        !s.lines.any((l) => flight(l.kind))) {
      yield hint(Doubt.floor, i);
    }
    had |= s.owner != null;

    // A full team against at least four: a game, not a drill with a line.
    final counts = [
      for (final kind in const ['Attack', 'Defense'])
        people.where((x) => x.kind == kind).length,
    ];
    if (counts.reduce(max) == 6 && counts.reduce(min) >= 4) {
      yield hint(Doubt.many, i, const [], 6);
    }

    if (still) continue;
    var inside = false, out = false;
    for (int k = 0; k <= 24; k++) {
      final t = k / 24;
      final flying = plan.transfers.any((f) => t > f.start && t < f.end);
      final id = plan.transfers
          .where((f) => f.end <= t)
          .fold<String?>(plan.initial, (_, f) => f.to);
      final who = flying ? null : s.find(id);
      if (plan.transfers.any(
        (f) => f.kind == 'Shot' && t >= f.start && t < f.start + 1.01 / 24,
      )) {
        team = null;
        front = false;
        since.clear();
      }
      if (who == null) {
        if (!flying) since.clear();
        continue;
      }
      if (who.kind != team) {
        team = who.kind;
        front = false;
        since.clear();
      }
      final at = plan.tracks[who.id]!.at(t);
      final within = _court.contains(at);
      inside |= k == 0 && within;
      if (inside && !out && !_court.inflate(.25).contains(at)) {
        out = true;
        yield hint(Doubt.outside, i, [who]);
      }
      if (!within) {
        // A throw-in starts everything again.
        front = false;
        since.clear();
        continue;
      }
      if (p.full && aim != null && who.kind == 'Attack') {
        final past = aim.dy > 14 ? at.dy - 14 : 14 - at.dy;
        if (past > .4) front = true;
        if (front && past < -.4) {
          front = false;
          yield hint(Doubt.halfway, i);
        }
      }
      final now = (i == 0 ? 0 : movie.ends[i - 1]) / 1000 + t * seconds;
      for (final x in people) {
        if (x.kind != team) continue;
        final spot = plan.tracks[x.id]!.at(t);
        final far = aim == null ? (p.full && spot.dy > 14) : aim.dy > 14;
        final deep = far ? 28 - spot.dy : spot.dy;
        final lane = (spot.dx - 7.5).abs() < 2.3 && deep > 0 && deep < 5.6;
        if (!lane || p.full && aim == null) {
          since.remove(x.id);
          continue;
        }
        final long = now - (since[x.id] ??= now);
        if (long > _patience) {
          since[x.id] = double.infinity;
          yield hint(Doubt.lane, i, [x], long.round());
        }
      }
    }
  }
}

bool _open(Offset at, bool full) {
  final deep = full && at.dy > 14 ? 28 - at.dy : at.dy;
  return deep > 6 || (at.dx - 7.5).abs() > 3.2;
}
