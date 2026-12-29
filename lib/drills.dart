import 'dart:ui';
import 'footwork.dart';
import 'lessons.dart';

/// Exercises remain ordinary sequences of editable contacts. Keep all
/// joins in the same possession, or without the ball throughout.
List<Exercise> footworkLessons() {
  final moves = curriculum();
  const levels = [2, 2, 2, 3, 3, 3, 1, 1, 1, 1, 1, 2, 2, 3];
  for (final (i, m) in moves.indexed) {
    m.level = levels[i];
  }
  List<Moment> beats(int lesson, int start, [int? end]) => [
    for (final m in moves[lesson].steps.sublist(start, end)) m.copy(),
  ];
  Exercise drill(
    String name,
    String group,
    int level,
    List<Moment> moments,
    String purpose,
    String key,
    String mistake,
  ) =>
      Exercise(
          name,
          moments,
          description: purpose,
          keyPoint: key,
          mistake: mistake,
          category: group,
        )
        ..level = level
        ..drill = true;

  final probe = moves[8].steps[2].copy()
    ..bend = .73
    ..twist = -12
    ..seconds = .19;
  probe.feet.first.toe = const Offset(-.33, -.15);
  final turn = beats(7, 1);
  // Continue the face-up sequence on the same spot as the previous pivot.
  final jab = beats(8, 1);
  for (final m in jab) {
    for (final shoe in m.feet) {
      shoe.toe += const Offset(.02, -.02);
    }
  }
  final contain = moves[9].steps.first;
  List<Moment> slides(List<Offset> marks) {
    final path = traceSteps(contain, marks);
    for (final (i, m) in path.indexed) {
      // A change of direction needs a brake before the next push.
      final prev = i == 0 ? contain : path[i - 1];
      final side = (stanceCentre(m) - stanceCentre(prev)).dx.sign;
      final next = i + 1 < path.length
          ? (stanceCentre(path[i + 1]) - stanceCentre(m)).dx.sign
          : 0;
      final reversing = side * next < 0;
      m.bend = reversing
          ? .93
          : i.isEven
          ? .8
          : .7;
      m.seconds = reversing ? .29 : m.seconds * (i.isEven ? .9 : 1);
      m.twist = side * (i.isEven ? 13 : 6);
      m.name = i.isEven ? 'Lead' : 'Trail';
      m.note = i.isEven
          ? 'Open the lead foot first. Keep both hands wide.'
          : 'Recover the trailing foot without clicking heels.';
    }
    return [contain.copy(), ...path];
  }

  final stop = beats(10, 0);
  // The stride stop controls on R, lands L then R. Turn on L.
  final reset = stop[2].copy()..seconds = .31;
  final open = stop.last.copy()..seconds = .36;
  stop.last.seconds = .38;
  final reads = beats(4, 0, 4);
  final pass = beats(0, 1);
  final list = [
    ...moves,
    drill(
      'Pivot compass',
      'Face up',
      1,
      [...(beats(6, 0)..last.seconds = .29), ...turn],
      'Find two passing lanes on the same pivot.',
      'Open forward, square, then turn away.',
      'Switching the anchor between turns.',
    ),
    drill(
      'Double jab and rise',
      'Face up',
      2,
      [...beats(8, 0, 2), probe, ...beats(8, 3, 4), ...beats(8, 1)],
      'Read a short probe before committing to the second jab.',
      'Make the second step deeper and pull it back quickly.',
      'Giving both probes the same rhythm.',
    ),
    drill(
      'Reverse into jab',
      'Face up',
      3,
      [...(beats(7, 0)..last.seconds = .28), ...jab],
      'Escape pressure, then attack the closeout.',
      'Keep the ball protected until the chest comes through.',
      'Moving the pivot when facing up.',
    ),
    drill(
      'Stop and scan',
      'Stops',
      1,
      [...stop, reset, open, reset.copy()..seconds = .58],
      'Brake a moving catch and look twice for the outlet.',
      'Hold the first landing while the other foot opens and closes.',
      'Changing feet after the catch.',
    ),
    drill(
      'Show twice and step through',
      'Counters',
      3,
      [...reads, ...pass],
      'Draw a second contest before stepping underneath.',
      'Reload low after the first show and wait for the jump.',
      'Lifting the pivot during the first fake.',
    ),
    drill(
      'Middle read to hook',
      'Post',
      2,
      [...beats(4, 0, 4), ...beats(2, 1)],
      'Show the shot, tuck the ball, then protect a hook.',
      'Hide the ball behind the shoulder on the second turn.',
      'Exposing the ball while reloading.',
    ),
    drill(
      'Slide shuttle',
      'Defense',
      1,
      slides(const [
        Offset(-.36, 0),
        Offset(-.71, 0),
        Offset(-.36, 0),
        Offset(.0, 0),
        Offset(.36, 0),
        Offset(.71, 0),
        Offset(.36, 0),
        Offset.zero,
      ]),
      'Contain two changes of direction.',
      'Push from the far leg and stay level.',
      'Clicking heels at the turn.',
    ),
    drill(
      'Retreat and recover',
      'Defense',
      2,
      slides(const [
        Offset(-.42, .4),
        Offset(-.76, .81),
        Offset(-.31, .48),
        Offset(0, .15),
        Offset(.36, .44),
        Offset(.75, .8),
        Offset(.43, .42),
        Offset.zero,
      ]),
      'Recover the driving lane on both sides.',
      'Drop diagonally, then close space under control.',
      'Turning the chest away from the ball.',
    ),
  ];
  for (final (i, m) in list.indexed) {
    m.example = i;
  }
  return list;
}
