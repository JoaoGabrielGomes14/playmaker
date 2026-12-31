import 'dart:math' as math;
import 'dart:ui';
import 'model.dart';

const _rim = Offset(7.5, 1.575);

/// Someone's place in a formation.
typedef Spot = ({String kind, String number, Offset pos, double angle});

/// Where everyone starts. Ready-made ones, and those a coach keeps.
class Formation {
  final String id, name;

  /// Only a coach's own ones have an id.
  bool get own => id.isNotEmpty;
  final bool full;
  final List<Spot> spots;

  /// The number of the attacker with the ball.
  final String? ball;

  /// Man-to-man has no places of its own: it guards whoever is there.
  final bool man;
  const Formation(
    this.name,
    this.spots, {
    this.id = '',
    this.full = false,
    this.ball,
    this.man = false,
  });

  bool get defends => man || spots.every((s) => s.kind == 'Defense');

  /// What a coach has on a slide, to use again.
  factory Formation.of(Stage s, String name, bool full) => Formation(
    name,
    [
      for (final p in s.items)
        if (p.kind == 'Attack' || p.kind == 'Defense')
          (kind: p.kind, number: p.number, pos: p.pos, angle: p.angle),
    ],
    id: uid(),
    full: full,
    ball: switch (s.find(s.owner)) {
      final p? when p.kind == 'Attack' => p.number,
      _ => null,
    },
  );

  factory Formation.parse(Json j) {
    final name = j['name'], id = j['id'];
    if (name is! String || name.trim().isEmpty || id is! String || id.isEmpty)
      throw const FormatException('Invalid formation');
    return Formation(
      name,
      [
        for (final s in j['spots'] as List)
          (
            kind: choice(s['kind'], const ['Attack', 'Defense']),
            number: '${s['num']}',
            pos: position(s),
            angle: (s['angle'] as num? ?? 0).toDouble(),
          ),
      ],
      id: id,
      full: j['full'] == true,
      ball: j['ball'] is String ? j['ball'] : null,
    );
  }
  Json toJson() => {
    'id': id,
    'name': name,
    if (full) 'full': true,
    if (ball != null) 'ball': ball,
    'spots': [
      for (final s in spots)
        {'kind': s.kind, 'num': s.number, ...coords(s.pos), 'angle': s.angle},
    ],
  };

  /// Puts everyone in place on slide [index]. Players who are already there
  /// keep their identity, lines and look and only move; the rest join.
  void apply(Play p, int index, [Branch? way]) {
    if (full) p.full = true;
    final stage = p.path(way)[index];
    for (final s in man ? _guards(stage) : spots) {
      final there = stage.items
          .where((x) => x.kind == s.kind && x.number == s.number)
          .firstOrNull;
      if (there == null) {
        p.place(
          index,
          Piece(s.kind, s.pos, number: s.number, angle: s.angle),
          way,
        );
      } else {
        there
          ..pos = s.pos
          ..angle = s.angle
          ..manual = true;
      }
    }
    final holder = stage.items
        .where((x) => x.kind == 'Attack' && x.number == ball)
        .firstOrNull;
    if (holder != null) {
      stage
        ..owner = holder.id
        ..loose = null
        ..manualBall = true;
    }
  }

  /// One defender between each attacker and the basket: tight on the ball,
  /// a step towards help the further away it is.
  static List<Spot> _guards(Stage stage) {
    var men = [
      for (final p in stage.items)
        if (p.kind == 'Attack') (number: p.number, pos: p.pos, id: p.id),
    ];
    var ball = stage.find(stage.owner)?.pos ?? stage.loose;
    if (men.isEmpty) {
      men = [
        for (final s in attack.first.spots)
          (number: s.number, pos: s.pos, id: ''),
      ];
      ball = null;
    }
    // Far from the first basket on a full court, the other one is attacked.
    final at = ball ?? men.first.pos;
    return [
      for (final m in men)
        () {
          final far = m.pos - _rim, room = far.distance;
          final gap = (m.pos - at).distance;
          final back = gap < .5
              ? 1.15
              : (1.0 + gap * .16).clamp(1.2, 2.4).toDouble();
          final towards = gap < .5 ? Offset.zero : (at - m.pos) / gap;
          final pos =
              m.pos -
              far / math.max(room, .1) * math.min(back, room * .55) +
              towards * math.min(.9, gap * .1);
          final look = gap < .5 ? m.pos : (m.pos + at) / 2;
          return (
            kind: 'Defense',
            number: m.number,
            pos: pos,
            angle: _angle(pos, look),
          );
        }(),
    ];
  }
}

double _angle(Offset from, Offset to) =>
    ((bearingOf(to - from) * 180 / math.pi) / 5).round() * 5 % 360;

/// Attackers look at the ball, and whoever holds it at the basket.
Formation _five(
  String name,
  List<(double, double)> at, {
  int ball = 1,
  bool throwIn = false,
}) {
  final places = [for (final (x, y) in at) Offset(x, y)];
  final holder = places[ball - 1];
  return Formation(name, [
    for (final (i, pos) in places.indexed)
      (
        kind: 'Attack',
        number: '${i + 1}',
        pos: pos,
        angle: _angle(
          pos,
          i == ball - 1 ? (throwIn ? const Offset(7.5, 5) : _rim) : holder,
        ),
      ),
  ], ball: '$ball');
}

Formation _zone(
  String name,
  List<(double, double)> at, {
  Offset ball = const Offset(7.5, 9.2),
  bool full = false,
}) => Formation(name, [
  for (final (i, (x, y)) in at.indexed)
    (
      kind: 'Defense',
      number: '${i + 1}',
      pos: Offset(x, y),
      angle: _angle(Offset(x, y), ball),
    ),
], full: full);

/// Metres from the baseline and the left sideline of a FIBA court. Shooters
/// stand behind the 6.75 m line, posts beside the lane and never in it.
final attack = [
  _five('5-out', [(7.5, 9.1), (13.2, 6.2), (1.8, 6.2), (.7, 1.7), (14.3, 1.7)]),
  _five('4-out 1-in', [
    (5, 8.6),
    (10.6, 8.5),
    (1.2, 5.1),
    (13.8, 5.1),
    (10.6, 2.9),
  ]),
  _five('Horns', [(7.5, 9.3), (14.3, 1.7), (.7, 1.7), (4.7, 5.8), (10.3, 5.8)]),
  _five('Box', [(7.5, 9.2), (4.5, 2.7), (10.5, 2.7), (4.6, 5.8), (10.4, 5.8)]),
  _five('1-4 high', [
    (7.5, 9.3),
    (13.6, 5.8),
    (1.4, 5.8),
    (4.7, 5.6),
    (10.3, 5.6),
  ]),
  _five('1-4 low', [
    (7.5, 9.2),
    (14.3, 1.7),
    (.7, 1.7),
    (4.5, 2.5),
    (10.5, 2.5),
  ]),
  _five(
    'Baseline inbounds',
    [(9.9, 5.8), (11.4, -.35), (4.9, 5.8), (4.5, 2.7), (10.5, 2.7)],
    ball: 2,
    throwIn: true,
  ),
  // Beside the throw-in line of the frontcourt, 8.325 m from the baseline.
  _five(
    'Sideline inbounds',
    [(9.4, 9.2), (15.35, 8.35), (1.2, 4.6), (5.2, 5.8), (10, 5.8)],
    ball: 2,
    throwIn: true,
  ),
];

final defense = [
  const Formation('Man-to-man', [], man: true),
  _zone('2-3 zone', [
    (5.4, 6.3),
    (9.6, 6.3),
    (3.2, 3.3),
    (11.8, 3.3),
    (7.5, 3),
  ]),
  _zone('3-2 zone', [
    (7.5, 7.3),
    (3.5, 5.7),
    (11.5, 5.7),
    (4.9, 2.7),
    (10.1, 2.7),
  ]),
  _zone('1-3-1 zone', [
    (7.5, 7.9),
    (3.3, 5.2),
    (11.7, 5.2),
    (7.5, 5),
    (7.5, 2.1),
  ]),
  // A diamond against a throw-in from the far baseline.
  _zone(
    'Full-court press',
    [(7.9, 26.5), (4.2, 22.4), (10.8, 22.4), (7.5, 15.8), (7.5, 7.5)],
    ball: const Offset(9.6, 28.3),
    full: true,
  ),
];
