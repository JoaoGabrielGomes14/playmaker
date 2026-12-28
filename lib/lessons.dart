import 'footwork.dart';

// The lessons use only controls available in the slide editor. A fresh copy
// per call keeps the shoes independent when a coach edits a single contact.
List<Exercise> curriculum() => [
  upUnder(),
  _post(_Read.drop),
  _post(_Read.hook),
  _post(_Read.turn),
  _post(_Read.shake),
  _post(_Read.counter),
];

enum _Read { drop, hook, turn, shake, counter }

Shoe _air(double x, double z, double angle) =>
    Shoe(x, z, angle, Contact.lifted);

// From a balanced base, finish in the air and hold the wrist through landing.
List<Moment> _jump(Moment load, {bool hook = false, double drift = 0}) {
  final l = load.feet.first, r = load.feet.last;
  Moment pose(
    String name,
    String note,
    double bend,
    Hold hold,
    double seconds, {
    bool air = false,
  }) {
    Shoe shoe(Shoe s) => Shoe(
      s.toe.dx,
      s.toe.dy + drift * (air ? .48 : 1),
      s.angle,
      air ? Contact.lifted : Contact.planted,
    );
    return Moment(
      name,
      shoe(l),
      shoe(r),
      note: note,
      yaw: load.yaw,
      twist: load.twist,
      bend: bend,
      hold: hold,
      seconds: seconds,
      rise: .21,
    );
  }

  return [
    load,
    pose(
      'Release',
      hook
          ? 'Keep the shoulder between ball and defender. Finish high.'
          : 'Extend up through both ankles. Let go before returning to the floor.',
      .07,
      Hold.release,
      .27,
      air: true,
    ),
    pose(
      'Land',
      'Soften the knees and keep the chest tall.',
      .81,
      Hold.empty,
      .34,
    ),
    pose('Balance', 'Stay ready for the rebound.', .43, Hold.empty, .65),
  ];
}

Exercise _post(_Read read) {
  final start = upUnder().steps.first;
  Moment onPost(
    String name,
    String note,
    double x,
    double z,
    double yaw,
    Hold hold,
    double bend,
    double weight,
    double seconds, {
    double twist = 0,
  }) => Moment(
    name,
    Shoe(x, z, yaw - 10),
    Shoe(.17, 0, yaw + 9, Contact.pivot),
    note: note,
    yaw: yaw,
    twist: twist,
    hold: hold,
    bend: bend,
    weight: weight,
    seconds: seconds,
  );
  final middle = onPost(
    'Middle',
    'Swing the free foot into the lane. Lead with the eyes.',
    -.28,
    .26,
    -31,
    Hold.chest,
    .73,
    .60,
    .25,
    twist: 24,
  );
  final show = onPost(
    'Show high',
    'Raise the ball and straighten slightly. Stay on the floor.',
    -.28,
    .26,
    -31,
    Hold.fake,
    .27,
    .54,
    .27,
    twist: 28,
  );
  final coil = onPost(
    'Reload',
    'Tuck the ball. Turn the head before the hips.',
    -.28,
    .26,
    -31,
    Hold.hip,
    .79,
    .78,
    .46,
    twist: 49,
  );
  final baseline = onPost(
    'Baseline',
    'Turn back on the very same forefoot. Shield the ball.',
    -.12,
    -.48,
    54,
    Hold.sweep,
    .76,
    .4,
    .26,
    twist: -29,
  );
  final square = onPost(
    'Square',
    'Open the free foot and line up the shoulder with the rim.',
    -.28,
    .03,
    -4,
    Hold.set,
    .58,
    .49,
    .26,
    twist: 4,
  );
  switch (read) {
    case _Read.drop:
      start.seconds = .41;
      return Exercise(
        'Drop step',
        [
          start,
          onPost(
            'Drop behind',
            'Plant the free foot deep beside the defender. Keep the elbow in.',
            .01,
            -.59,
            68,
            Hold.sweep,
            .89,
            .34,
            .33,
            twist: -31,
          ),
          ..._jump(
            onPost(
              'Power up',
              'Keep the wide base. Bring the ball above the outside shoulder.',
              .01,
              -.59,
              68,
              Hold.hook,
              .62,
              .44,
              .28,
              twist: -48,
            ),
            hook: true,
            drift: -.16,
          ),
        ],
        category: 'Post',
        description: 'Seal high pressure and finish on the open baseline.',
        keyPoint:
            'Step behind the high foot before opening the chest. Jump off two.',
        mistake: 'Dragging the anchor across the lane or swinging the elbows.',
      );
    case _Read.hook:
      return Exercise(
        'Jump hook',
        [
          start..seconds = .46,
          middle,
          onPost(
            'Shield',
            'Get side on. Keep the inside arm bent in your space.',
            -.08,
            .42,
            -58,
            Hold.sweep,
            .77,
            .44,
            .3,
            twist: 22,
          ),
          ..._jump(
            onPost(
              'Lift',
              'Ball above the outside shoulder. Eyes on the rim.',
              -.08,
              .42,
              -58,
              Hold.hook,
              .53,
              .49,
              .24,
              twist: 37,
            ),
            hook: true,
          ),
        ],
        category: 'Post',
        description: 'Shoot over a defender sitting on the baseline.',
        keyPoint:
            'Use the inside shoulder as a shield and shoot with the far hand.',
        mistake:
            'Squaring too early or pushing the defender with the free arm.',
      );
    case _Read.turn:
      return Exercise(
        'Turnaround',
        [
          start,
          onPost(
            'Find the rim',
            'Swing around the pivot. Spot the target before you rise.',
            -.28,
            .03,
            -4,
            Hold.chest,
            .79,
            .62,
            .21,
            twist: 4,
          ),
          ..._jump(square, drift: .12),
        ],
        category: 'Post',
        description: 'Rise into space when the defender gives ground.',
        keyPoint: 'Turn low, then lift with a small backward drift.',
        mistake: 'Leaning away before the feet are under the shoulders.',
      );
    case _Read.shake:
      return Exercise(
        'Dream Shake',
        [
          start,
          middle,
          show,
          coil,
          baseline,
          onPost(
            'Show again',
            'Watch for the second reach. Keep the pivot down.',
            -.12,
            -.48,
            54,
            Hold.fake,
            .26,
            .41,
            .29,
            twist: -38,
          ),
          onPost(
            'Spin out',
            'Bring the ball inside and load the pivot once more.',
            -.12,
            -.48,
            54,
            Hold.sweep,
            .82,
            .78,
            .36,
            twist: -54,
          ),
          ..._jump(square, drift: .1),
        ],
        category: 'Counters',
        description:
            'Draw a reach middle, show baseline and turn back into the open shot.',
        keyPoint:
            'Let the eyes and shoulders sell both fakes. Only the free foot changes marks.',
        mistake: 'Shuffling the pivot between turns or faking at one speed.',
      );
    case _Read.counter:
      return Exercise(
        'Shake to baseline',
        [
          start,
          middle,
          show,
          coil,
          baseline,
          ..._jump(
            onPost(
              'Take the gap',
              'The defender stayed middle. Skip the second fake and go straight up.',
              -.12,
              -.48,
              54,
              Hold.hook,
              .56,
              .47,
              .23,
              twist: -38,
            ),
            hook: true,
            drift: -.17,
          ),
        ],
        category: 'Counters',
        description:
            'Read the first fake. Finish baseline if the defender commits middle.',
        keyPoint:
            'Use the same opening as the double fake. Accelerate out of the turn.',
        mistake: 'Waiting for a second contest when the gap is already open.',
      );
  }
}
