import 'model.dart';

/// The hand a drill begins with.
enum Hands {
  right('Right'),
  left('Left'),
  both('Both');

  final String label;
  const Hands(this.label);
}

/// How much of a movement a drill asks for: sets of repetitions or of time,
/// the rest between them, and with which hand.
class Dose {
  int sets, reps, seconds, rest;
  bool timed;
  Hands hands;
  Dose({
    this.sets = 3,
    this.reps = 8,
    this.seconds = 30,
    this.rest = 30,
    this.timed = false,
    this.hands = Hands.both,
  });

  static const most = (sets: 20, reps: 50, seconds: 600, rest: 300);

  Json toJson() => {
    'sets': sets,
    if (timed) 'seconds': seconds else 'reps': reps,
    'rest': rest,
    'hands': hands.name,
  };

  static Dose? parse(Object? j) {
    if (j is! Map) return null;
    int read(String key, int low, int high, int usual) => switch (j[key]) {
      final num n when n.isFinite => n.round().clamp(low, high),
      _ => usual,
    };
    return Dose(
      sets: read('sets', 1, most.sets, 3),
      reps: read('reps', 1, most.reps, 8),
      seconds: read('seconds', 5, most.seconds, 30),
      timed: j['seconds'] != null,
      rest: read('rest', 0, most.rest, 30),
      hands: Hands.values.asNameMap()[j['hands']] ?? Hands.both,
    );
  }

  Dose copy() => parse(toJson())!;

  /// Everything one after the other. [once] is what the movement takes.
  List<Bout> bouts(double once) {
    final list = <Bout>[];
    final sides = switch (hands) {
      Hands.right => const [false],
      Hands.left => const [true],
      Hands.both => const [false, true],
    };
    for (int s = 0; s < sets; s++) {
      for (final (i, left) in sides.indexed) {
        final pause = list.isEmpty
            ? Bout.ready
            : i > 0
            ? Bout.change
            : rest;
        if (pause > 0) {
          list.add(
            Bout(
              list.isEmpty
                  ? Spell.ready
                  : i > 0
                  ? Spell.change
                  : Spell.rest,
              s,
              left,
              pause + .0,
            ),
          );
        }
        list.add(Bout(Spell.work, s, left, timed ? seconds + .0 : reps * once));
      }
    }
    return list;
  }

  double length(double once) =>
      bouts(once).fold(0.0, (sum, b) => sum + b.seconds);

  /// Whole minutes for a practice plan.
  int minutes(double once) => (length(once) / 60).ceil().clamp(1, 180);

  /// Such as "3 × 10  ·  both hands  ·  30 s rest".
  String told(String Function(String key, [Object? a]) tr) => [
    '$sets × ${timed ? tr('{0} s', seconds) : reps}',
    tr(switch (hands) {
      Hands.right => 'Right hand',
      Hands.left => 'Left hand',
      Hands.both => 'Both hands',
    }),
    if (rest > 0 && sets > 1) tr('{0} s rest', rest),
  ].join('  ·  ');
}

enum Spell { ready, work, rest, change }

/// One stretch of a drill. A pause already says what comes after it.
class Bout {
  static const ready = 5, change = 5;
  final Spell spell;
  final int set;
  final bool left;
  final double seconds;
  const Bout(this.spell, this.set, this.left, this.seconds);
  bool get works => spell == Spell.work;
}
