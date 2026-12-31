import 'dart:convert';
import 'dart:math';
import 'dart:ui';
import 'model.dart';

/// What the editor does to several things of a slide at once. Things are
/// pieces, lines, and 'ball' for a ball that nobody holds.
const ballThing = 'ball';

double _across(double x) => 15 - x;
Offset _flip(Offset p) => Offset(_across(p.dx), p.dy);

/// Swaps left and right. Everyone turns with it, and so do screens and the
/// hands of dribbles and layups, which follow from where everybody is.
void mirror(Stage s) {
  for (final p in s.items) {
    p
      ..pos = _flip(p.pos)
      ..angle = (360 - p.angle) % 360;
  }
  for (final l in [...s.lines, ?s.draft]) {
    l.points = l.points.map(_flip).toList();
  }
  if (s.loose case final at?) s.loose = _flip(at);
  for (final h in s.highlights) {
    h
      ..a = _flip(h.a)
      ..b = _flip(h.b);
  }
  s.ink = [
    for (final i in s.ink) Scribble(i.color, i.points.map(_flip).toList()),
  ];
}

/// Mirrors one slide of a path. The ones after it follow, as after any other
/// change.
void mirrorSlide(Play p, int index, [Branch? way]) {
  final s = p.path(way)[index];
  mirror(s);
  for (final i in s.items) {
    i.manual = true;
  }
  s.manualBall = true;
  p.propagate(index, way);
}

void mirrorPlay(Play p) => p.all.forEach(mirror);

/// Things and where they were, to move them together.
class Bunch {
  final Stage stage;
  final Map<Object, List<Offset>> _from;
  late final Rect _box;
  late final double _room;
  Bunch(this.stage, Iterable<Object> things)
    : _from = {
        for (final t in things)
          t: switch (t) {
            final Piece p => [p.pos],
            final Line l => [...l.points],
            final Highlight h => [h.a, h.b],
            _ => [stage.loose!],
          },
      } {
    final all = _from.values.expand((v) => v);
    _box = Rect.fromLTRB(
      all.map((o) => o.dx).reduce(min),
      all.map((o) => o.dy).reduce(min),
      all.map((o) => o.dx).reduce(max),
      all.map((o) => o.dy).reduce(max),
    );
    // Only players may stand behind the lines.
    _room = things.every((t) => t is Piece && player(t.kind)) ? .45 : 0;
  }

  /// Moves everything by [by], or as far as the court allows.
  void move(Offset by, bool full) {
    double hold(double d, double low, double high, double end, double far) =>
        d.clamp(min(-_room, low) - low, max(end + far, high) - high).toDouble();
    final d = Offset(
      hold(by.dx, _box.left, _box.right, 15, _room),
      hold(by.dy, _box.top, _box.bottom, full ? 28 : 14, full ? _room : 0),
    );
    for (final MapEntry(key: t, value: at) in _from.entries) {
      switch (t) {
        case final Piece p:
          p
            ..pos = at.single + d
            ..manual = true;
        case final Line l:
          l.points = [for (final o in at) o + d];
        case final Highlight h:
          h
            ..a = at[0] + d
            ..b = at[1] + d;
        default:
          stage
            ..loose = at.single + d
            ..manualBall = true;
      }
    }
  }
}

/// Everything inside [area]. A line needs both its ends in it.
Set<Object> inside(Stage s, TransitionPlan plan, Rect area) => {
  for (final p in s.items)
    if (area.contains(p.pos)) p,
  for (final l in s.lines)
    if (plan.paths[l] case final path?
        when area.contains(path.at(0)) && area.contains(path.at(1)))
      l,
  for (final h in s.highlights)
    if (area.contains(h.a) && area.contains(h.b)) h,
  if (s.loose case final at? when area.contains(at)) ballThing,
};

enum Alignments {
  row('In a row', 2),
  column('In a column', 2),
  even('Same distance apart', 3);

  final String label;
  final int least;
  const Alignments(this.label, this.least);
}

void align(Iterable<Piece> pieces, Alignments how) {
  final all = [...pieces];
  if (all.length < how.least) return;
  double mean(double Function(Piece) of) =>
      all.map(of).reduce((a, b) => a + b) / all.length;
  switch (how) {
    case Alignments.row:
      final y = mean((p) => p.pos.dy);
      for (final p in all) {
        p.pos = Offset(p.pos.dx, y);
      }
    case Alignments.column:
      final x = mean((p) => p.pos.dx);
      for (final p in all) {
        p.pos = Offset(x, p.pos.dy);
      }
    case Alignments.even:
      // Between the two that are furthest apart, who stay where they are.
      var (a, b) = (all[0].pos, all[1].pos);
      for (final p in all) {
        for (final q in all) {
          if ((p.pos - q.pos).distance > (a - b).distance + 1e-9) {
            (a, b) = (p.pos, q.pos);
          }
        }
      }
      final way = b - a;
      if (way.distance < .01) return;
      double along(Piece p) =>
          (p.pos.dx - a.dx) * way.dx + (p.pos.dy - a.dy) * way.dy;
      final order = [...all]..sort((p, q) => along(p).compareTo(along(q)));
      for (final (i, p) in order.indexed) {
        p.pos = a + way * (i / (order.length - 1));
      }
  }
  for (final p in all) {
    p.manual = true;
  }
}

/// What was copied. It can be pasted on any slide of any play.
class Copied {
  final List<Json> _pieces, _lines, _marks;
  final String? _holder;
  final Offset? _ball;
  Copied(Stage s, Iterable<Object> things)
    : _pieces = [for (final p in things.whereType<Piece>()) _json(p.toJson())],
      // In the order they happen.
      _lines = [
        for (final l in s.lines)
          if (things.contains(l)) _json(l.toJson()),
      ],
      _marks = [
        for (final h in s.highlights)
          if (things.contains(h)) _json(h.toJson()),
      ],
      _holder = things.whereType<Piece>().any((p) => p.id == s.owner)
          ? s.owner
          : null,
      _ball = things.contains(ballThing) ? s.loose : null;
  static Json _json(Json j) => jsonDecode(jsonEncode(j)) as Json;
  int get length =>
      _pieces.length + _lines.length + _marks.length + (_ball == null ? 0 : 1);

  /// Puts it all on slide [index] and gives back what is there now. On the
  /// slide it came from, players get doubles beside them. Elsewhere in the
  /// play, a player who is already there takes the copied place instead:
  /// nobody is on the court twice.
  Set<Object> paste(Play play, int index, [Branch? way]) {
    final s = play.path(way)[index], out = <Object>{};
    // Where all of it already is, as on the slide it came from.
    final here =
        _pieces.every((j) => s.find(j['id'] as String)?.pos == position(j)) &&
        _lines.every((j) {
          final text = jsonEncode(j);
          return s.lines.any((l) => jsonEncode(l) == text);
        }) &&
        _marks.every((j) {
          final text = jsonEncode(j);
          return s.highlights.any((h) => jsonEncode(h) == text);
        });
    final names = <String, String>{};
    final known = {
      for (final x in play.all)
        for (final p in x.items) p.id,
    };
    final limit = play.full ? 28.0 : 14.0;
    Offset keep(Offset o, [double room = 0]) => Offset(
      o.dx.clamp(-room, 15 + room),
      o.dy.clamp(-room, limit + (play.full ? room : 0)),
    );
    var shift = Offset.zero;
    // Pasted again and again, they do not hide each other.
    for (var n = 1; here && n < 8; n++) {
      shift = const Offset(.9, .9) * n.toDouble();
      final taken = _pieces.any((j) {
        final at = keep(position(j) + shift, .45);
        return s.items.any((p) => (p.pos - at).distance < .4);
      });
      final covered = _marks.any((j) {
        final at = position(j['a']) + shift;
        return s.highlights.any((h) => (h.a - at).distance < .4);
      });
      if (!taken && !covered) break;
    }
    for (final j in _pieces) {
      final copy = Piece.parse(j), there = here ? null : s.find(copy.id);
      if (there != null) {
        there
          ..pos = keep(copy.pos, .45)
          ..angle = copy.angle
          ..manual = true;
        names[copy.id] = copy.id;
        out.add(there);
        continue;
      }
      final old = copy.id;
      if (known.contains(old)) copy.id = uid();
      names[old] = copy.id;
      final used = play.numbers(index, copy.kind, way);
      for (var n = 1; used.contains(copy.number); n++) {
        copy.number = '$n';
      }
      copy.pos = keep(copy.pos + shift, player(copy.kind) ? .45 : 0);
      play.place(index, copy, way);
      out.add(s.find(copy.id)!);
    }
    if (s.owner == null && s.loose == null) {
      s.owner = names[_holder];
      if (s.owner == null && _ball != null) {
        s.loose = _ball;
        out.add(ballThing);
      }
      if (s.owner != null || s.loose != null) s.manualBall = true;
    }
    for (final j in _lines) {
      final l = Line.parse(j);
      final from = names[l.from] ?? s.find(l.from)?.id;
      final to = names[l.to] ?? s.find(l.to)?.id;
      // Without its player, or for a double without the ball, a line would
      // mean nothing.
      if (l.from != null && from == null) continue;
      final doubled = here && names.containsKey(l.from);
      if (doubled && (flight(l.kind) || l.kind == 'Dribble')) continue;
      final plan = TransitionPlan(s);
      if (!doubled && flight(l.kind) && plan.finalOwner != from) continue;
      var by = shift;
      if (here && !doubled) {
        // The same player does it again, from where the last line ended.
        by = (plan.tracks[from]?.at(1) ?? l.points.first) - l.points.first;
      }
      l
        ..from = from
        ..to = to
        ..rebound = names[l.rebound] ?? s.find(l.rebound)?.id
        ..points = [for (final o in l.points) keep(o + by, .45)];
      s.lines.add(l);
      out.add(l);
    }
    for (final j in _marks) {
      final h = Highlight.parse(j)..shift(shift);
      s.highlights.add(h);
      Bunch(s, [h]).move(Offset.zero, play.full);
      out.add(h);
    }
    play.propagate(index, way);
    return out;
  }
}
