import 'dart:ui';
import 'footwork.dart';
import 'lessons.dart';

/// The lesson with number [example] done wrong, the way it usually goes
/// wrong, or null when there is none. Every step still belongs to the same
/// step of the lesson, so that both can be watched side by side.
Exercise? mistakeOf(int? example) {
  if (example == null || example >= _slips.length) return null;
  final move = curriculum()[example];
  final (name, about, change) = _slips[example];
  change(move.steps);
  return move
    ..name = name
    ..description = about
    ..mistake = ''
    ..keyPoint = '';
}

int get mistakes => _slips.length;

/// Moves one shoe from step [from] on, as a dragged foot would.
void _drag(List<Moment> m, int side, int from, Offset by, [int? to]) {
  for (final s in m.sublist(from, to)) {
    s.feet[side].toe += by;
  }
}

final _slips = <(String, String, void Function(List<Moment>))>[
  (
    'The pivot lands again',
    'The pivot foot comes down once more before the ball is gone.',
    (m) {
      m[5]
        ..feet[1] = Shoe(.05, -.6, 2)
        ..weight = .5
        ..bend = .6
        ..note = 'The pivot foot lands with the ball still in the hands.';
    },
  ),
  (
    'The anchor drags',
    'The pivot foot slides into the lane with the drop step.',
    (m) {
      _drag(m, 1, 1, const Offset(-.02, -.24));
      _drag(m, 0, 1, const Offset(-.06, -.12));
      m[1].note = 'Both feet move, so nothing holds the spin.';
    },
  ),
  (
    'Square too early',
    'The chest opens to the rim, and the ball is there to be blocked.',
    (m) {
      for (final s in m.sublist(2)) {
        s
          ..yaw = -6
          ..twist = 0;
        s.feet[0]
          ..toe = Offset(-.28, .06 + s.feet[0].toe.dy - .42)
          ..angle = -15;
        s.feet[1].angle = 4;
      }
      m[2].note = 'No shoulder between the ball and the defender.';
    },
  ),
  (
    'Falling away',
    'Narrow feet and an early lean leave nothing to push from.',
    (m) {
      for (final s in m.sublist(1)) {
        s.feet[0].toe = Offset(-.04, s.feet[0].toe.dy);
      }
      m[1]
        ..bend = .3
        ..note = 'Too tall, with the feet close together.';
      m[2].weight = .92;
      _drag(m, 0, 3, const Offset(0, .2));
      _drag(m, 1, 3, const Offset(0, .2));
      _drag(m, 0, 4, const Offset(0, .2));
      _drag(m, 1, 4, const Offset(0, .2));
    },
  ),
  (
    'The pivot shuffles',
    'The turn back does not stay on the same forefoot.',
    (m) {
      _drag(m, 0, 4, const Offset(.14, -.12));
      _drag(m, 1, 4, const Offset(.16, -.14));
      m[4].note = 'The pivot foot hops along with the turn.';
    },
  ),
  (
    'One fake too many',
    'The gap was open. The second fake lets the defender come back.',
    (m) {
      final again = m[4].copy()
        ..name = 'Show again'
        ..note = 'Nobody is there to fool any more.'
        ..hold = Hold.fake
        ..bend = .32
        ..seconds = .5;
      m.insert(5, again);
    },
  ),
  (
    'The pivot is picked up',
    'The planted foot steps too, instead of turning on its toe.',
    (m) {
      _drag(m, 0, 2, const Offset(.1, -.22));
      _drag(m, 1, 2, const Offset(.1, -.24));
      m[2].note = 'The whole body walks around the turn.';
    },
  ),
  (
    'Standing up',
    'Straight legs and the ball in front: easy to push, easy to reach.',
    (m) {
      for (final s in m) {
        s
          ..bend = .08
          ..hold = Hold.chest
          ..twist = 0;
      }
      m[2].note = 'No bend in the knees, and the ball within reach.';
    },
  ),
  (
    'The jab is too long',
    'The step reaches so far that the pivot has to follow.',
    (m) {
      m[2]
        ..feet[0] = Shoe(-.62, -.72, -24)
        ..feet[1] = Shoe(.07, -.17, 4, Contact.pivot)
        ..weight = .2
        ..bend = 1
        ..note = 'All the weight goes forward and pulls the pivot along.';
      for (final s in m.sublist(3)) {
        s.feet[0].toe += const Offset(-.14, -.19);
        s.feet[1].toe += const Offset(-.14, -.19);
      }
    },
  ),
  (
    'Heels together, chest up',
    'The shoes click and the legs straighten between slides.',
    (m) {
      for (final s in m.sublist(1)) {
        s.bend = .12;
      }
      m[3]
        ..feet[1].toe = const Offset(-.44, 0)
        ..note = 'With the heels together there is no push to either side.';
      m[4].feet[1].toe = const Offset(-.44, 0);
    },
  ),
  (
    'The first foot slides',
    'The braking foot skids on as the second one lands.',
    (m) {
      _drag(m, 0, 2, const Offset(0, -.27));
      _drag(m, 1, 2, const Offset(0, -.16));
      m[1].bend = .3;
      m[2]
        ..bend = .5
        ..note = 'Too tall to brake, so the pivot foot moves.';
    },
  ),
  (
    'One foot after the other',
    'The feet land one by one, which makes a third step.',
    (m) {
      m[3]
        ..feet[1] = Shoe(.21, -.16, 8, Contact.lifted)
        ..weight = .08
        ..note = 'The left foot is down first. The right one is a step more.';
    },
  ),
  (
    'A third step',
    'One more foot comes down between step two and the finish.',
    (m) {
      m[3]
        ..feet[0] = Shoe(-.55, -.62, -2)
        ..weight = .3
        ..bend = .6
        ..hold = Hold.chest
        ..note = 'Gather, one, two, and then this one is too many.';
    },
  ),
  (
    'A shuffle before takeoff',
    'The second foot hops once more to find its balance.',
    (m) {
      m[3]
        ..feet[1] = Shoe(-.06, -.52, 12)
        ..feet[0].toe += const Offset(.1, -.15)
        ..bend = .55
        ..note = 'The same foot twice, with the ball in the hands.';
    },
  ),
];
