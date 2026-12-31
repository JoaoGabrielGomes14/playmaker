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
  _pivot(false),
  _pivot(true),
  _jab(),
  _guard(),
  _stop(false),
  _stop(true),
  _finish(false),
  _finish(true),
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
    'Square up',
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
              'Rise up',
              'Ball above the outside shoulder. Eyes on the rim.',
              -.08,
              .42,
              -58,
              Hold.hook,
              .53,
              .49,
              .24,
              twist: 12,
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
          start..seconds = .43,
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
          ..._jump(square..seconds = .225, drift: .19),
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
          start..seconds = .46,
          middle..seconds = .215,
          show..seconds = .345,
          coil..seconds = .355,
          baseline..seconds = .22,
          onPost(
            'Show again',
            'Watch for the second reach. Keep the pivot down.',
            -.12,
            -.48,
            54,
            Hold.fake,
            .35,
            .41,
            .34,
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
          start..seconds = .46,
          middle..seconds = .215,
          show..seconds = .345,
          coil..seconds = .355,
          baseline..seconds = .195,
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

Exercise _pivot(bool reverse) {
  final sign = reverse ? -1.0 : 1.0;
  Moment base(
    String name,
    String note,
    double weight,
    double bend,
    double seconds,
  ) => Moment(
    name,
    Shoe(-.27, 0, -8),
    Shoe(.23, 0, 9, Contact.pivot),
    note: note,
    bend: bend,
    weight: weight,
    seconds: seconds,
  );
  Moment open(
    String name,
    String note,
    double weight,
    double bend,
    double seconds,
  ) => Moment(
    name,
    Shoe(.19, -.52 * sign, sign * 85 - 7),
    Shoe(.23, 0, sign * 82 + 6, Contact.pivot),
    note: note,
    weight: weight,
    bend: bend,
    seconds: seconds,
    yaw: sign * 85,
    twist: -sign * 18,
    hold: reverse ? Hold.sweep : Hold.hip,
  );
  return Exercise(
    reverse ? 'Reverse pivot' : 'Forward pivot',
    [
      base('Set', 'Catch on two and look over the shoulder.', .50, .52, .33)
        ..twist = sign * 20,
      base(
        'Load',
        'Bring the hip over the pivot toe. Unweight the free foot.',
        .82,
        .74,
        .54,
      )..twist = sign * 29,
      open(
        'Open',
        reverse
            ? 'Sweep the free foot back. Put your back between the ball and pressure.'
            : 'Step forward around the planted toe. Bring the chest through.',
        .57,
        .71,
        .34,
      ),
      open(
        'Read',
        'Let the heel settle. Find the passing lane.',
        .48,
        .46,
        .39,
      ),
      open('Reload', 'Bend before turning back.', .79, .72, .54),
      base(
        'Return',
        'Square on the original mark. Keep both knees soft.',
        .52,
        .55,
        .72,
      ),
    ],
    category: 'Face up',
    description: reverse
        ? 'Escape a tight closeout and protect the ball.'
        : 'Face the next pass when the lane ahead is open.',
    keyPoint: 'Take pressure off the heel and turn around the forefoot.',
    mistake: 'Picking up the pivot or twisting its knee over a flat shoe.',
  );
}

Exercise _jab() {
  Moment base(
    String name,
    String note,
    double bend,
    double weight,
    double seconds,
    Hold hold,
  ) => Moment(
    name,
    Shoe(-.22, 0, -9),
    Shoe(.21, .02, 6, Contact.pivot),
    note: note,
    bend: bend,
    weight: weight,
    seconds: seconds,
    hold: hold,
  );
  return Exercise(
    'Jab and rise',
    [
      base(
        'Triple threat',
        'Check the defender’s lead foot.',
        .57,
        .54,
        .28,
        Hold.chest,
      ),
      base(
        'Load',
        'Sit on the inside edge of the pivot.',
        .75,
        .71,
        .23,
        Hold.chest,
      ),
      Moment(
        'Jab',
        Shoe(-.43, -.33, -22),
        Shoe(.21, .02, 6, Contact.pivot),
        yaw: -11,
        twist: -28,
        hold: Hold.sweep,
        bend: .9,
        weight: .56,
        seconds: .168,
        note:
            'Show the drive with the ball and shoulder. Keep enough weight back to recover.',
      ),
      base(
        'Withdraw',
        'Read the retreat and bring the foot back under the hip.',
        .78,
        .59,
        .22,
        Hold.chest,
      ),
      ..._jump(
        base(
          'Set',
          'Stay on balance. Bring the ball to the shooting pocket.',
          .55,
          .50,
          .23,
          Hold.set,
        ),
      ),
    ],
    category: 'Face up',
    description:
        'Create shooting space against a defender who backs off the drive.',
    keyPoint: 'Short step, sharp shoulder dip, then a straight rise.',
    mistake: 'Reaching too far and needing to move the pivot to recover.',
  );
}

Exercise _guard() {
  Moment defend(
    String name,
    String note,
    double lx,
    double lz,
    double rx,
    double rz,
    double yaw,
    double weight,
    double bend,
    double seconds,
  ) => Moment(
    name,
    Shoe(lx, lz, yaw - 10),
    Shoe(rx, rz, yaw + 9),
    yaw: yaw,
    twist: -yaw * .72,
    note: note,
    weight: weight,
    bend: bend,
    seconds: seconds,
    hold: Hold.guard,
  );
  return Exercise(
    'Slide and drop',
    [
      defend(
        'Contain',
        'Stay low with the chest up. Watch the belt line.',
        -.25,
        0,
        .25,
        0,
        0,
        .5,
        .75,
        .32,
      ),
      defend(
        'Push',
        'Load the leg opposite the drive.',
        -.25,
        0,
        .25,
        0,
        0,
        .7,
        .88,
        .24,
      ),
      defend(
        'Lead',
        'Open the lead foot first. Keep both hands wide.',
        -.62,
        0,
        .25,
        0,
        0,
        .33,
        .79,
        .24,
      ),
      defend(
        'Trail',
        'Recover the trailing foot without clicking heels.',
        -.62,
        0,
        -.08,
        0,
        0,
        .56,
        .78,
        .28,
      ),
      Moment(
        'Drop',
        Shoe(-.81, .49, -57),
        Shoe(-.08, 0, 0, Contact.pivot),
        hold: Hold.guard,
        yaw: -38,
        twist: 17,
        weight: .42,
        bend: .84,
        seconds: .29,
        note: 'When beaten, open the near hip and step back on a diagonal.',
      ),
      Moment(
        'Recover',
        Shoe(-.81, .49, -57, Contact.pivot),
        Shoe(-.28, .26, -14),
        hold: Hold.guard,
        yaw: -26,
        twist: 15,
        weight: .48,
        bend: .78,
        seconds: .32,
        note: 'Cut off the line. Bring the far foot back under the shoulder.',
      ),
      defend(
        'Square up',
        'Rebuild a wide stance in front of the ball.',
        -.81,
        .49,
        -.25,
        .48,
        0,
        .5,
        .68,
        .66,
      ),
    ],
    category: 'Defense',
    description:
        'Stay in front of a drive, then regain the angle when the attacker turns the corner.',
    keyPoint: 'Push the floor away. Keep space between the shoes throughout.',
    mistake: 'Crossing feet or standing up between slides.',
  );
}

Exercise _stop(bool jump) {
  final load = Moment(
    'Control',
    _air(-.14, .79, -4),
    Shoe(.13, .56, 4),
    hold: Hold.gather,
    weight: .92,
    bend: .66,
    seconds: .25,
    twist: -12,
    note: 'Secure the catch in stride. The shoe already down is step zero.',
  );
  final one = Moment(
    'One',
    Shoe(-.21, .08, -7, jump ? Contact.planted : Contact.pivot),
    _air(.14, .46, 7),
    weight: .09,
    bend: .69,
    rise: .15,
    seconds: jump ? .16 : .22,
    note: jump
        ? 'Push up from the first step. Keep the hop short.'
        : 'Get the first heel down and sink into that hip. This is the pivot.',
  );
  Moment base(
    String name,
    String note,
    double bend,
    double seconds,
    Hold hold,
  ) => Moment(
    name,
    Shoe(-.21, jump ? -.35 : .08, -7, jump ? Contact.planted : Contact.pivot),
    Shoe(.21, jump ? -.35 : -.02, 8),
    note: note,
    bend: bend,
    hold: hold,
    seconds: seconds,
  );
  return Exercise(
    jump ? 'Jump stop on two' : 'Stride stop',
    [
      load,
      one,
      if (jump)
        Moment(
          'Hop',
          _air(-.21, -.18, -7),
          _air(.21, -.06, 8),
          rise: .08,
          bend: .48,
          seconds: .16,
          note: 'Bring the trailing foot even in the air.',
        ),
      base(
        'Two',
        jump
            ? 'Both feet strike together on step two. Neither can pivot.'
            : 'Brake with the other shoe slightly ahead. Keep the first foot planted.',
        .91,
        .32,
        Hold.chest,
      ),
      base(
        'Balance',
        'Lift your eyes and steady the ball.',
        .59,
        .32,
        Hold.chest,
      ),
      if (jump)
        ..._jump(
          base(
            'Go up',
            'Jump vertically. Release before either shoe returns.',
            .57,
            .26,
            Hold.set,
          ),
        )
      else
        Moment(
          'Open out',
          Shoe(-.21, .08, -55, Contact.pivot),
          Shoe(.16, -.26, -36),
          hold: Hold.hip,
          weight: .55,
          bend: .63,
          yaw: -43,
          twist: 25,
          seconds: .63,
          note:
              'Open the second foot to look up court. Keep the first toe fixed.',
        ),
    ],
    category: 'Stops',
    description: jump
        ? 'Absorb a moving catch in traffic and rise off a wide base.'
        : 'Decelerate into a pass or turn using staggered contacts.',
    keyPoint: jump
        ? 'One foot, short hop, two feet at the same instant. No pivot after this landing.'
        : 'First foot brakes and holds. Second foot can move.',
    mistake: jump
        ? 'Staggering the landing or pivoting after using both steps.'
        : 'Sliding the first shoe forward as the second foot lands.',
  );
}

Exercise _finish(bool euro) {
  final x = euro ? -.85 : -.52;
  final drive = euro ? -.18 : -.36;
  final end = euro ? -.24 : -.46;
  return Exercise(
    euro ? 'Euro step' : 'Inside-foot layup',
    [
      Moment(
        'Gather',
        _air(-.49, 1.08, -7),
        Shoe(-.24, .81, 4),
        hold: Hold.gather,
        note:
            'Secure the ball while the support foot is already down. Count from the next contact.',
        yaw: -9,
        weight: .86,
        bend: .55,
        seconds: .29,
      ),
      Moment(
        'One',
        Shoe(x, .24, euro ? -28 : -5),
        _air(-.26, .63, 1),
        hold: Hold.sweep,
        note: euro
            ? 'Step wide. Show the outside lane with the ball and shoulder.'
            : 'Make the first stride long. Keep the ball outside.',
        weight: .14,
        bend: .72,
        yaw: euro ? -23 : -7,
        twist: euro ? -15 : 5,
        seconds: euro ? .324 : .254,
        rise: .15,
      ),
      Moment(
        'Two',
        _air(x + .04, .07, -7),
        Shoe(drive, -.32, euro ? 16 : 6),
        hold: euro ? Hold.hip : Hold.chest,
        note: euro
            ? 'Change line across the defender. Protect the ball on the way through.'
            : 'Shorten step two and turn horizontal speed into lift.',
        weight: .88,
        bend: .73,
        yaw: euro ? 19 : 3,
        twist: euro ? -17 : -8,
        seconds: euro ? .165 : .195,
        rise: .17,
      ),
      Moment(
        'Knee drive',
        _air(drive - .27, -.55, 5),
        Shoe(drive, -.32, euro ? 16 : 6),
        hold: Hold.hook,
        note: 'Drive up the shooting knee. Extend off the opposite forefoot.',
        weight: .94,
        bend: .28,
        yaw: 7,
        twist: 3,
        rise: .37,
        seconds: .2,
      ),
      Moment(
        'Finish',
        _air(end - .18, -.82, -4),
        _air(end + .15, -.55, 9),
        hold: Hold.layup,
        bend: .05,
        yaw: 9,
        twist: 3,
        rise: .23,
        seconds: .28,
        note: 'Reach high and release softly before returning to the floor.',
      ),
      Moment(
        'Land',
        Shoe(end - .18, -1, -7),
        Shoe(end + .18, -.94, 8),
        hold: Hold.empty,
        bend: .83,
        seconds: .33,
        note: 'Land on balance. Soften both knees.',
      ),
      Moment(
        'Recover',
        Shoe(end - .18, -1, -7),
        Shoe(end + .18, -.94, 8),
        hold: Hold.empty,
        bend: .38,
        seconds: .64,
        note: 'Find the rim again.',
      ),
    ],
    category: 'Finishing',
    description: euro
        ? 'Change lanes around help without taking a third step.'
        : 'Finish a clear lane with the outside hand.',
    keyPoint: euro
        ? 'Sell the first direction, then change the angle with the second step.'
        : 'Long, short, up. Lift the knee on the same side as the shooting hand.',
    mistake: euro
        ? 'Changing hands too low or adding a shuffle before takeoff.'
        : 'Securing the ball too early or drifting under the rim.',
  );
}
