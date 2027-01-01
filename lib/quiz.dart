// Questions made from a coach's own plays, and what a player knows already.
import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'model.dart';
import 'storage.dart';

/// Where someone goes, who gets the ball, or what someone does.
enum Ask { place, ball, act }

/// One question about slide [slide] of [play], which is the main line of a
/// play or one of its options.
class Question {
  final Play play;
  final Ask topic;
  final int slide;

  /// Whom it is about. For [Ask.ball], who has the ball.
  final Piece who;

  /// What can be chosen, and which of them is right.
  final List<String> answers;
  final int right;

  /// Where each answer is on the court. Empty for [Ask.act].
  final List<Offset> spots;

  /// The same as long as the coach leaves this moment of the play as it is.
  final String key;
  const Question(
    this.play,
    this.topic,
    this.slide,
    this.who,
    this.answers,
    this.right,
    this.spots,
    this.key,
  );
}

/// The play as it is shown in a quiz: nothing on it gives the answer away.
Play unmarked(Play p) {
  final copy = Play.parse(p.toJson())..called = p.names;
  for (final s in copy.slides) {
    s
      ..highlights = []
      ..ink = []
      ..caption = null;
  }
  return copy;
}

/// What a player does without the ball, and with it.
const _free = {
  'Move': 'Runs to another place',
  'Screen': 'Sets a screen',
  '': 'Stays in place',
};
const _ball = {
  'Dribble': 'Dribbles',
  'Pass': 'Passes the ball',
  'Shot': 'Shoots',
  'Handoff': 'Hands the ball over',
};

/// Places players often go to, on the half with the basket at the top.
const _usual = [
  Offset(1, 1.4),
  Offset(14, 1.4),
  Offset(1.9, 6),
  Offset(13.1, 6),
  Offset(7.5, 9.2),
  Offset(4.4, 8.4),
  Offset(10.6, 8.4),
  Offset(5.2, 5.6),
  Offset(9.8, 5.6),
  Offset(4.9, 2.4),
  Offset(10.1, 2.4),
];

String _at(Offset p) => '${p.dx.toStringAsFixed(1)},${p.dy.toStringAsFixed(1)}';

/// Everything that can be asked about [play] and its options. [only] keeps
/// to what the player with that number does.
List<Question> questions(Play play, {String? only, Random? random}) {
  final dice = random ?? Random();
  final clean = unmarked(play), asked = <String>{};
  return [
    ..._line(clean, 0, only, dice),
    // The slides before an option starts are asked about once, above.
    for (final way in clean.options)
      ..._line(clean.along(way), way.after + 1, only, dice),
  ].where((q) => asked.add(q.key)).toList();
}

Iterable<Question> _line(Play p, int from, String? only, Random dice) sync* {
  final movie = Movie(p);
  for (int i = from; i < p.slides.length; i++) {
    final s = p.slides[i], plan = movie.plans[i];
    final team = s.items.where((x) => x.kind == 'Attack').toList();
    // Two with the same number cannot be told apart in a question.
    bool clear(Piece x) =>
        x.number.trim().isNotEmpty &&
        team.where((y) => y.number == x.number).length == 1;
    final owner = plan.initial;
    final flight = plan.transfers.firstOrNull;
    final passes =
        flight != null &&
        flight.to != null &&
        (flight.kind == 'Pass' || flight.kind == 'Handoff');
    for (final x in team.where(clear)) {
      final here = plan.tracks[x.id]!.at(0), there = plan.tracks[x.id]!.at(1);
      final far = (there - here).distance;
      final mine = only == null || x.number == only;
      final id = '${x.number}:${_at(here)}';

      if (mine && far > 1.8) {
        final spots = _spots(p, movie, i, x, here, there, dice);
        if (spots.length > 2) {
          yield Question(
            p,
            Ask.place,
            i,
            x,
            [for (int n = 0; n < spots.length; n++) 'ABCD'[n]],
            spots.indexOf(there),
            spots,
            'go $id>${_at(there)}',
          );
        }
      }

      if (passes && x.id == flight.from && x.id == owner) {
        final others = [
          for (final y in team)
            if (y != x && clear(y)) y,
        ];
        final to = others.indexWhere((y) => y.id == flight.to);
        if (to >= 0 &&
            others.length > 1 &&
            (mine || others[to].number == only)) {
          yield Question(
            p,
            Ask.ball,
            i,
            x,
            [for (final y in others) y.number],
            to,
            [for (final y in others) plan.tracks[y.id]!.at(0)],
            'ball $id>${others[to].number}',
          );
        }
      }

      if (!mine) continue;
      final does = {
        for (final l in s.lines)
          if (l.from == x.id) l.kind,
      };
      // Several things in one slide have no single answer.
      if (does.length > 1) continue;
      final kind = does.firstOrNull ?? (far > 1.8 ? 'Move' : '');
      final has = x.id == owner, list = has ? _ball : _free;
      if (!list.containsKey(kind) || kind.isEmpty && far > .3) continue;
      // Whoever gets the ball does more than stand.
      if (kind.isEmpty && plan.transfers.any((f) => f.to == x.id)) continue;
      yield Question(
        p,
        Ask.act,
        i,
        x,
        [...list.values],
        list.keys.toList().indexOf(kind),
        const [],
        'do $id>$kind',
      );
    }
  }
}

/// The right place among others that could be meant, far enough apart to be
/// told from each other.
List<Offset> _spots(
  Play p,
  Movie movie,
  int slide,
  Piece who,
  Offset here,
  Offset there,
  Random dice,
) {
  final plan = movie.plans[slide];
  final taken = [
    for (final x in plan.stage.items)
      if (x.id != who.id) plan.tracks[x.id]!.at(0),
  ];
  bool open(Offset o) => taken.every((t) => (t - o).distance > 1);
  final far = p.full && here.dy > 14;
  final likely = [
    // Where they go at another time, and where the others go.
    for (final m in movie.plans) ?m.tracks[who.id]?.at(1),
    for (final t in plan.tracks.values) t.at(1),
    Offset(15 - there.dx, there.dy),
  ]..shuffle(dice);
  final usual = [for (final o in _usual) far ? Offset(o.dx, 28 - o.dy) : o]
    ..shuffle(dice);
  final all = [...likely.take(5), ...usual];
  // If only the right one were free of players, it would give itself away.
  final alike = open(there);
  final spots = [there];
  for (final strict in const [true, false]) {
    for (final o in all) {
      if (spots.length == 4) break;
      if (o.dx < .3 || o.dx > 14.7 || o.dy < .3 || o.dy > (p.full ? 27.7 : 14))
        continue;
      if (strict && open(o) != alike) continue;
      if ((o - here).distance < 1.4) continue;
      if (spots.any((s) => (s - o).distance < 2.2)) continue;
      spots.add(o);
    }
  }
  // From left to right, so that the letters are easy to find.
  return spots..sort((a, b) => a.dx.compareTo(b.dx));
}

/// Whether this device is a player's, and what the player knows.
extension Learning on Library {
  bool get player => file('player').existsSync();
  set player(bool on) {
    if (on) {
      write('player', '1');
    } else if (player) {
      file('player').deleteSync();
    }
  }

  /// For each play, how often in a row each question was answered right.
  Map<String, Map<String, int>> readScores() {
    try {
      final data = jsonDecode(file('quiz').readAsStringSync()) as Map;
      return {
        for (final MapEntry(:key, :value) in data.entries)
          if (value is Map)
            '$key': {
              for (final e in value.entries)
                if (e.value case final int n) '${e.key}': n.clamp(0, 9),
            },
      };
    } catch (_) {
      return {};
    }
  }

  void score(Question q, bool right) {
    final all = readScores();
    final own = all[q.play.id] ??= {};
    own[q.key] = right ? min(9, (own[q.key] ?? 0) + 1) : 0;
    write('quiz', jsonEncode(all));
  }

  void forgetScores() {
    if (file('quiz').existsSync()) file('quiz').deleteSync();
  }

  /// How many of [list] were right the last time.
  int known(List<Question> list, [Map<String, Map<String, int>>? scores]) {
    final all = scores ?? readScores();
    return list.where((q) => (all[q.play.id]?[q.key] ?? 0) > 0).length;
  }

  /// The next round: first what was wrong or never asked, then what was right
  /// the fewest times.
  List<Question> round(List<Question> list, {int most = 10, Random? random}) {
    final all = readScores();
    int streak(Question q) => all[q.play.id]?[q.key] ?? 0;
    final dice = random ?? Random();
    // Where to go and who gets the ball come a little more often.
    final order = {
      for (final q in list)
        q: dice.nextDouble() + (q.topic == Ask.act ? .35 : 0),
    };
    final mixed = [...list]
      ..sort((a, b) {
        final by = streak(a).compareTo(streak(b));
        return by != 0 ? by : order[a]!.compareTo(order[b]!);
      });
    return mixed.take(most).toList()..shuffle(dice);
  }
}
