part of 'main.dart';

/// Ready-made movements and the coach's own, as a section of the library.
class Handling extends StatefulWidget {
  final Library library;
  final String query;
  final Widget? title;
  const Handling(this.library, {this.query = '', this.title, super.key});
  @override
  State<Handling> createState() => _Handling();
}

class _Handling extends _Shelf<Handling, Routine> {
  @override
  Library get lib => widget.library;
  @override
  String get query => widget.query;
  @override
  Widget? get title => widget.title;
  @override
  Files<Routine> get files => lib.movements;
  @override
  final kind = 'Ball Handling';
  @override
  final words = (
    options: 'Movement options',
    rename: 'Rename movement',
    none: 'No movements of your own yet',
    missing: 'No matching movements',
    start: 'New movement starts one, or copy a ready-made one',
    glyph: I.hand,
  );
  @override
  List<Routine> stock() => [
    for (final r in starters())
      r
        ..name = context.tr(r.name)
        ..note = context.tr(r.note),
  ];

  // Building starts right away. A name can wait.
  void create() {
    final base = context.tr('New movement');
    final names = {for (final r in files.read()) r.name};
    var name = base;
    for (int i = 2; names.contains(name); i++) {
      name = '$base $i';
    }
    keep(
      Routine(name, [])
        ..view.preset('Court')
        ..view.style = lib.look.style,
    );
  }

  @override
  Widget editor(Routine w, bool own) => Workshop(lib, w, own: own);
  @override
  Closeup stage(Routine w) => Courtside(w);
  @override
  bool drawable(Routine w) => w.parts.isNotEmpty;
  @override
  Routine copy(Routine w) => w.copy();
  @override
  String about(Routine w) => w.note;
  @override
  void describe(Routine w, String note) => w.note = note;
  @override
  Widget sketch(Routine w) =>
      CustomPaint(painter: PathMap(Motion(w), context.dark));
  @override
  String summary(BuildContext c, Routine w, bool own) => w.parts.isEmpty
      ? c.tr('No moves yet')
      : [
          for (final p in w.parts) p.name.isEmpty ? c.tr(p.kind.name) : p.name,
        ].join('  ·  ');
  @override
  List<Routine> get shown => [
    if (filter != 'Ready-made') ...mine,
    if (filter != 'My movements') ...ready,
  ];
  @override
  Widget filters(BuildContext c) => steps(
    c,
    const ['All', 'My movements', 'Ready-made'],
    filter,
    (s) => setState(() => filter = s),
  );
}

/// The player's path seen from above. The line has the color of the hand
/// that has the ball.
class PathMap extends CustomPainter {
  final Motion motion;
  final bool dark;

  /// The selected move, or null for a still preview.
  final int? selected;
  final Animation<double>? clock;
  final Rect? frame;
  PathMap(this.motion, this.dark, {this.selected, this.clock, this.frame})
    : super(repaint: clock);

  /// The part of the court that is shown, in metres.
  static Rect area(Motion m, Size size) {
    var box = Rect.fromCenter(center: rimSpot, width: 3, height: 1.4);
    for (double t = 0; t <= m.total; t += .1) {
      final p = m.root(t);
      box = box.expandToInclude(Rect.fromCircle(center: p, radius: .9));
    }
    final k = size.aspectRatio;
    var w = math.max(box.width, 7.5), h = math.max(box.height, 5.0);
    w / h < k ? w = h * k : h = w / k;
    return Rect.fromCenter(center: box.center, width: w, height: h);
  }

  static Offset show(Offset p, Rect area, Size size) => Offset(
    (p.dx - area.left) / area.width * size.width,
    (p.dy - area.top) / area.height * size.height,
  );

  @override
  void paint(Canvas c, Size size) {
    final box = frame ?? area(motion, size), k = size.width / box.width;
    Offset at(Offset p) => show(p, box, size);
    c.save();
    c.clipRect(Offset.zero & size);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = (dark ? mint : pine).withValues(alpha: .3);
    // The half court, in its real measures.
    c.drawRect(
      Rect.fromPoints(at(Offset.zero), at(const Offset(15, 28))),
      line,
    );
    c.drawRect(
      Rect.fromPoints(at(const Offset(5.05, 0)), at(const Offset(9.95, 5.8))),
      line,
    );
    c.drawCircle(at(const Offset(7.5, 5.8)), 1.8 * k, line);
    c.drawLine(at(const Offset(0, 14)), at(const Offset(15, 14)), line);
    c.drawCircle(at(const Offset(7.5, 14)), 1.8 * k, line);
    c.drawLine(at(const Offset(.9, 0)), at(const Offset(.9, 2.99)), line);
    c.drawLine(at(const Offset(14.1, 0)), at(const Offset(14.1, 2.99)), line);
    c.drawArc(
      Rect.fromCircle(center: at(rimSpot), radius: 6.75 * k),
      .211,
      math.pi - .422,
      false,
      line,
    );
    c.drawLine(at(const Offset(6.6, 1.2)), at(const Offset(8.4, 1.2)), line);
    c.drawCircle(
      at(rimSpot),
      math.max(4, .225 * k),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = const Color(0xffd86a2b),
    );
    final live = selected != null;
    final teal = dark ? const Color(0xff27aba2) : leftColor;
    for (final part in motion.clips) {
      final path = Path();
      for (double t = part.start; ; t += .04) {
        final p = at(motion.root(math.min(t, part.end)));
        t == part.start ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        if (t >= part.end) break;
      }
      final on = !live || part.index == selected;
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = on ? 4 : 3
          ..color = (part.sign > 0 ? rightColor : teal).withValues(
            alpha: on ? 1 : .55,
          ),
      );
    }
    void dot(Offset p, double r, Color color) {
      c.drawCircle(p, r + 1.6, fill(white));
      c.drawCircle(p, r, fill(color));
    }

    for (final part in motion.clips) {
      if (part.link || part.take.shoots) continue;
      dot(
        at(motion.root(part.end)),
        live && part.index == selected ? 6.5 : 4,
        part.sign * (part.take.switches ? -1 : 1) > 0 ? rightColor : teal,
      );
    }
    final start = at(motion.begin);
    final way = Offset(math.sin(motion.heading), -math.cos(motion.heading));
    if (live) {
      c.drawLine(
        start,
        start + way * 26,
        Paint()
          ..color = dark ? mint : pine
          ..strokeWidth = 2,
      );
      final side = Offset(-way.dy, way.dx), tip = start + way * 37;
      c.drawPath(
        Path()..addPolygon([
          tip,
          tip - way * 13 + side * 7.5,
          tip - way * 13 - side * 7.5,
        ], true),
        fill(dark ? mint : pine),
      );
    }
    dot(start, live ? 7 : 5, dark ? const Color(0xff2f7d5e) : pine);
    if (clock case final time?) {
      final p = at(motion.root(time.value * motion.total));
      c.drawCircle(
        p,
        10,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = dark ? white : navy,
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(PathMap old) =>
      old.motion != motion || old.selected != selected || old.dark != dark;
}

/// A move at a glance: where the feet and the ball go, seen from above.
class _Glyph extends CustomPainter {
  final Motion motion;
  final Color ink;

  /// Which move of the movement, or its only one.
  final int? index;
  _Glyph(this.motion, this.ink, [this.index]);
  static final _known = <String, Motion>{};
  factory _Glyph.of(Part p, Color ink) =>
      _Glyph(_known[jsonEncode(p)] ??= Motion(Routine('-', [p.copy()])), ink);
  @override
  void paint(Canvas c, Size size) {
    final m = motion;
    final clip = m.clips
        .where((c) => !c.link && (index == null || c.index == index))
        .firstOrNull;
    if (clip == null) return;
    final still = clip.take.rim == null && clip.take.distance.abs() < 2;
    final end = clip.take.rim == null
        ? clip.end
        : math.min(clip.end, (m.hit?.time ?? clip.end));
    // A short move is drawn around the body, a long one over the floor.
    Offset seen(Vector3 p, double t) {
      final o = still ? m.root(t) : m.root(clip.start);
      final h = m.course(still ? t : clip.start);
      final d = Offset(p.x, p.z) - o;
      return Offset(
        d.dx * math.cos(h) + d.dy * math.sin(h),
        -d.dx * math.sin(h) + d.dy * math.cos(h),
      );
    }

    final ball = <Offset>[], feet = <(Offset, int)>[], marks = <Offset>[];
    for (double t = clip.start; t < end; t += .02) {
      if (m.ball(t) case final b?) ball.add(seen(b, t));
    }
    for (int s = 0; s < 2; s++) {
      Foot? last;
      for (double t = clip.start; t < end; t += .03) {
        final f = m.foot(s, t);
        if (f.planted && (last == null || !last.planted))
          feet.add((seen(f.sole, still ? clip.start + .3 : t), s));
        last = f;
      }
    }
    for (final (t, name) in m.beats(clip.index)) {
      if (name == 'Bounce') marks.add(seen(m.ball(t)!, t));
    }
    var box = Rect.fromCircle(center: Offset.zero, radius: .42);
    for (final p in [...ball, for (final f in feet) f.$1]) {
      box = box.expandToInclude(Rect.fromCircle(center: p, radius: .1));
    }
    final k = math.min(size.width / box.width, size.height / box.height);
    Offset at(Offset p) => size.center(Offset.zero) + (p - box.center) * k;
    for (final (p, s) in feet) {
      c.drawOval(
        Rect.fromCenter(
          center: at(p),
          width: math.max(4, .13 * k),
          height: math.max(8, .3 * k),
        ),
        fill(
          Color.lerp(
            s == 0 ? leftColor : rightColor,
            ink,
            .12,
          )!.withValues(alpha: .72),
        ),
      );
    }
    if (ball.isEmpty) return;
    c.drawPath(
      Path()..addPolygon([for (final p in ball) at(p)], false),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = ink,
    );
    for (final p in marks) {
      c.drawCircle(at(p), 2.6, fill(ink));
    }
  }

  @override
  bool shouldRepaint(_Glyph old) =>
      old.motion != motion || old.ink != ink || old.index != index;
}

/// What can be dragged on the player, and what it is called.
const _grips = <String, (String, List<(int, String, double)>)>{
  'head': ('Head', [(3, 'Turn', 60), (1, 'Up', .2)]),
  'shoulders': ('Shoulders', [(3, 'Turn', 45), (1, 'Tilt', .2)]),
  'chest': (
    'Upper body',
    [(0, 'Lean sideways', .25), (2, 'Lean forward', .25)],
  ),
  'hips': (
    'Hips',
    [(0, 'Sideways', .25), (1, 'Height', .3), (2, 'Forward', .25)],
  ),
  'elbow': ('Elbow', [(3, 'Raise', 70)]),
  'hand': (
    'Hand',
    [(0, 'Sideways', .4), (1, 'Height', .5), (2, 'Forward', .4)],
  ),
  'knee': ('Knee', [(3, 'Turn', 35)]),
  'foot': (
    'Foot',
    [(0, 'Sideways', .5), (2, 'Forward', .5), (3, 'Turn', 60), (1, 'Lift', .3)],
  ),
  'ball': (
    'Ball',
    [(0, 'Sideways', .4), (1, 'Height', .5), (2, 'Forward', .4)],
  ),
  'bounce': ('Bounce', [(0, 'Sideways', .5), (2, 'Forward', .5)]),
};

/// One screen to watch a movement and to build it. The floor of the main view
/// is where the player is sent, the row below holds the slides.
class Workshop extends StatefulWidget {
  final Library library;
  final Routine routine;

  /// False for a ready-made movement. The first change continues in a copy.
  final bool own;
  const Workshop(this.library, this.routine, {super.key, this.own = false});
  @override
  State<Workshop> createState() => _Workshop();
}

/// What a finger found on the floor.
typedef _Hold = ({String kind, int index});

class _Workshop extends State<Workshop>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final clock = AnimationController(vsync: this)..addListener(advance);
  late final glide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  /// A ready-made movement is opened as a copy that is not saved yet, so the
  /// original can never change.
  late final Routine routine = widget.own
      ? widget.routine
      : widget.routine.copy();
  late bool own = widget.own;
  Orbit get orbit => routine.view;
  late final court = Courtside(routine, dark: context.dark);

  /// Captions show unless the coach hides them, and then their holds go too.
  bool captioned = true;
  Captions get captions =>
      captioned ? court.captions(1) : Captions.none(motion.total);
  late final pauses = Pauses(
    captions,
    clock,
    () => motion.total,
    () => run(until == double.infinity ? motion.total : until),
  );
  Motion get motion => court.motion;
  final keys = FocusNode(debugLabel: 'ball handling');
  final strip = ScrollController();
  final history = <(String, int)>[], future = <(String, int)>[];
  late List<Part> saved = widget.library.readParts();
  Timer? saving, fading;

  /// Said over the view for a moment.
  String? notice;
  DateTime dragged = DateTime(0);
  bool ready = false, failed = false, playing = false;

  /// Whether the next press on the floor goes on with the same way.
  bool drawing = false;

  /// Choosing the next move, or another one for this slide.
  bool adding = false, swapping = false;

  /// The body is being placed by hand, and the rarer settings are open.
  bool detail = false, more = false, wide = false, low = false;

  /// Practising the reads: the slide that is asked about now, what was
  /// answered, and how many were right the first time.
  bool quiz = false;
  int? asked;
  String? answered;
  int hits = 0, tries = 0;
  int index = 0, beat = 0;
  String? grip;

  /// The landing or the point of the way that was last touched.
  int? foot, knot;
  // How far the camera was before the close look.
  Orbit? before;

  /// The whole court always shows the way, a close look only when asked.
  bool get marked => orbit.focus == 'court' || orbit.footprints || drawing;
  Size lensSize = const Size(16, 9);
  double scaleStart = 1, until = double.infinity;
  bool holding = false;
  _Hold? held;
  Offset grab = Offset.zero;

  /// The stroke being drawn on the floor, in metres.
  List<Offset>? ink;
  double turned = 0;
  Print? moved;
  List<double> footStart = const [0, 0, 0];
  Part? get part => index < routine.parts.length ? routine.parts[index] : null;
  double get now => clock.value * motion.total;
  Sight get sight => court.sight(now, lensSize);

  /// Whether the player stands exactly at the selected key moment.
  bool get posed {
    final list = motion.beats(index);
    return detail &&
        !playing &&
        beat < list.length &&
        (list[beat].$1 - now).abs() < .012;
  }

  void reread() => setState(() => saved = widget.library.readParts());

  @override
  void initState() {
    super.initState();
    widget.library.changes.addListener(reread);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await court.prepare(live: true);
        if (!mounted) return court.dispose();
        setState(() => ready = true);
        await Future.delayed(const Duration(milliseconds: 600));
        await court.warm();
        if (mounted) setState(() {});
      } catch (_) {
        if (mounted) setState(() => failed = true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused) return;
    flush();
    if (playing) pause();
  }

  @override
  void dispose() {
    widget.library.changes.removeListener(reread);
    WidgetsBinding.instance.removeObserver(this);
    flush();
    fading?.cancel();
    keys.dispose();
    pauses.dispose();
    clock.dispose();
    glide.dispose();
    strip.dispose();
    if (ready) court.dispose();
    super.dispose();
  }

  // --- Watching -------------------------------------------------------------

  void advance() {
    if (!mounted || !playing) return;
    if (now >= until - 1e-6) return;
    final i = motion.at(now);
    if (i != index && (until == double.infinity || quiz)) {
      setState(() {
        index = i;
        foot = knot = null;
      });
      track();
    }
  }

  void track() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) SlideStrip.follow(strip, index);
  });

  void run(double seconds) {
    final end = (seconds / motion.total).clamp(0.0, 1.0);
    until = seconds >= motion.total ? double.infinity : seconds;
    setState(() => playing = true);
    clock
        .animateTo(
          end,
          duration: Duration(
            microseconds: math.max(
              1,
              ((end - clock.value) * motion.total * 1e6 / orbit.speed).round(),
            ),
          ),
        )
        .whenComplete(() {
          if (!mounted || !playing || clock.value < end - 1e-6) return;
          if (quiz) return ask();
          if (orbit.loop && until == double.infinity) {
            clock.value = 0;
            return run(motion.total);
          }
          setState(() => playing = false);
          until = double.infinity;
        });
  }

  void play() {
    finish();
    if (detail) {
      // By hand, only the move itself plays.
      final c = motion.clip(index);
      if (c != null && (now < c.start - .01 || now >= c.end - .02))
        clock.value = c.start / motion.total;
      return run(c?.end ?? motion.total);
    }
    foot = knot = null;
    if (quiz) return goOn();
    // The close look at the feet would lose the player.
    if (orbit.focus == 'court') frame();
    if (clock.value >= 1 - 1e-6) clock.value = 0;
    run(motion.total);
  }

  // --- Reads ----------------------------------------------------------------

  /// Plays the movement and stops at every read to ask what is right.
  void practise() {
    finish();
    clock.stop();
    // Left and right are as the player sees them.
    if (orbit.focus != 'court' && math.cos(orbit.angle) > -.5) {
      look('Behind');
      // A little from the side and above, to see how far away they are.
      changeView(() {
        orbit
          ..angle = math.pi * .84
          ..tilt = .36;
      });
    }
    if (orbit.focus == 'court') frame();
    setState(() {
      quiz = true;
      adding = swapping = false;
      foot = knot = asked = answered = null;
      hits = tries = 0;
      index = 0;
    });
    clock.value = 0;
    goOn();
  }

  /// On to the next read, or to the end.
  void goOn() {
    setState(() => asked = answered = null);
    final next = motion.shadow.reads.values
        .map((r) => r.$2)
        .where((t) => t > now + .02)
        .fold(motion.total, math.min);
    run(next);
  }

  void ask() {
    final i = motion.shadow.reads.entries
        .where((e) => (e.value.$2 - now).abs() < .02)
        .firstOrNull
        ?.key;
    until = double.infinity;
    setState(() {
      playing = false;
      if (i == null) {
        quiz = false;
      } else {
        asked = index = i;
      }
    });
    if (i == null) {
      say(context.tr('{0} of {1} right', hits, tries));
    } else {
      track();
    }
  }

  void answer(String a) => setState(() {
    if (answered == null) {
      tries++;
      if (a == part!.read!.right) hits++;
    }
    answered = a;
  });

  /// The same moment once more, before the answer counts.
  void lookAgain() {
    final (from, _) = motion.shadow.reads[asked!]!;
    clock.value = math.max(0, from - .4) / motion.total;
    goOn();
  }

  void quit() {
    pause();
    setState(() {
      quiz = false;
      asked = answered = null;
    });
  }

  String spoken(BuildContext c, String a) =>
      Cue.answers.contains(a) ? c.tr(a) : a;

  Widget watching(BuildContext c) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
    children: [
      heading(c.tr('Watch the defender'), 19),
      const SizedBox(height: 4),
      Text(
        c.tr('The movement stops when it is time to decide.'),
        style: TextStyle(color: c.colors.onSurfaceVariant),
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.tonalIcon(
          onPressed: quit,
          icon: const Icon(I.x, size: 17),
          label: Text(c.tr('Stop practising')),
        ),
      ),
    ],
  );

  Widget question(BuildContext c) {
    final read = routine.parts[asked!].read!, said = answered;
    final right = said == read.right;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: heading(
                    c.tr(
                      said == null
                          ? 'What now?'
                          : right
                          ? 'Right!'
                          : 'Not this time',
                    ),
                    18,
                  ),
                ),
                icon(I.x, 'Stop practising', quit),
              ],
            ),
            if (said != null) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '${c.tr(read.cue.seen)} ${c.tr('Right answer: {0}', spoken(c, read.right))}',
                ),
              ),
            ],
            gap,
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (said == null) ...[
                  for (final a in read.options)
                    FilledButton.tonal(
                      onPressed: () => answer(a),
                      child: Text(spoken(c, a)),
                    ),
                ] else
                  FilledButton(onPressed: goOn, child: Text(c.tr('Go on'))),
                TextButton.icon(
                  onPressed: lookAgain,
                  icon: const Icon(I.rotateCcw, size: 16),
                  label: Text(c.tr('Look again')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The defender, and what they do before this slide.
  List<Widget> defending(BuildContext c, Part p) {
    final read = p.read;
    Widget pick(
      String name,
      String text,
      Map<String, IconData?> items,
      String? current,
      ValueChanged<String> select,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(flex: 4, child: label(name)),
          Flexible(
            flex: 7,
            child: Align(
              alignment: Alignment.centerRight,
              child: choiceMenu(
                name,
                I.chevronDown,
                items,
                select,
                current: current,
                child: tag(c, text, read != null, more: true),
              ),
            ),
          ),
        ],
      ),
    );
    final names = {for (final q in Cue.values) q.label: q};
    return [
      const Divider(height: 28),
      Row(
        children: [
          const Icon(I.shield, size: 17),
          gap,
          Expanded(child: label('Defender')),
          Semantics(
            label: c.tr('Defender'),
            child: Switch(
              value: orbit.defender,
              onChanged: (v) => changeView(() {
                orbit.defender = v;
                if (!v) quiz = false;
                asked = answered = null;
              }),
            ),
          ),
        ],
      ),
      if (orbit.defender) ...[
        choice(
          c,
          'Room',
          [...rooms.keys],
          rooms.entries
              .reduce(
                (a, b) =>
                    (a.value - routine.room).abs() <
                        (b.value - routine.room).abs()
                    ? a
                    : b,
              )
              .key,
          (v) => change(() => routine.room = rooms[v]!),
        ),
        pick(
          'Before this move',
          c.tr(read?.cue.label ?? 'Nothing special'),
          {'Nothing special': null, for (final n in names.keys) n: null},
          read?.cue.label ?? 'Nothing special',
          (v) {
            change(() => p.read = names[v] == null ? null : Read(names[v]!));
            // The step just before the move.
            if (motion.shadow.reads[index] case (final from, final to)?) {
              clock.value = math.max(0, from - .5) / motion.total;
              run(math.min(motion.total, to + .9));
            }
          },
        ),
        if (read != null) ...[
          pick(
            'Right answer',
            spoken(c, read.right),
            {for (final a in Cue.answers) a: null, 'Own words': I.pencil},
            read.right,
            (v) async {
              var text = v;
              if (v == 'Own words') {
                final own = await _askName(
                  context,
                  'Right answer',
                  spoken(context, read.right),
                );
                if (own == null || !mounted) return;
                text = own.length > 80 ? own.substring(0, 80) : own;
              }
              change(() => p.read = Read(read.cue, text));
            },
          ),
        ],
        if (routine.parts.any((p) => p.read != null))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.tonalIcon(
              onPressed: practise,
              icon: const Icon(I.listChecks, size: 17),
              label: Text(c.tr('Practise the reads')),
            ),
          ),
      ],
    ];
  }

  /// Sets, repetitions and rest, with this movement to follow.
  Future<void> drill() async {
    if (routine.parts.isEmpty) return say('Add a slide first.');
    if (playing) pause();
    if (quiz) quit();
    finish();
    final dose = await askDose(
      context,
      routine.dose ?? Dose(),
      motion.total / orbit.speed,
    );
    if (dose == null || !mounted) return;
    routine.dose = dose;
    if (own) save();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => Drilling(routine, dose)),
    );
  }

  /// Shows what a slide does as soon as it changed.
  void preview() {
    final c = motion.clip(index);
    if (c == null) return;
    clock
      ..stop()
      ..value = c.start / motion.total;
    run(c.end - .001);
  }

  void pause() {
    pauses.cancel();
    clock.stop();
    until = double.infinity;
    setState(() => playing = false);
  }

  void seek(double seconds) {
    asked = answered = null;
    pauses.cancel();
    clock.stop();
    until = double.infinity;
    clock.value = (seconds / motion.total).clamp(0, 1);
    setState(() {
      playing = false;
      if (!detail) index = motion.at(now);
    });
  }

  void select(int i) {
    if (routine.parts.isEmpty) return;
    final to = i.clamp(0, routine.parts.length - 1);
    if (motion.clip(to) case final c?) seek(c.start + .001);
    setState(() {
      index = to;
      beat = 0;
      grip = null;
      foot = knot = null;
      drawing = adding = swapping = false;
    });
    track();
  }

  // --- The camera -----------------------------------------------------------

  void changeView(VoidCallback update) {
    setState(update);
    if (own) later();
  }

  void look(String name) {
    changeView(() => orbit.preset(name));
    if (name == 'Court') {
      court.pan = Offset.zero;
      frame(at: court.area(), jump: true);
    }
  }

  /// The same moment and place in the other style, still running if it was.
  void restyle(String style) => changeView(() {
    orbit.style = style;
    routine.refreshCover();
  });

  Future<void> cover() {
    pause();
    return _chooseCover(
      context,
      routine,
      ready ? court : null,
      time: now,
      camera: () => court.recordingView(lensSize),
      change: (update) => change(update, artwork: true),
    );
  }

  /// Slides the wide camera to a part of the floor.
  void frame({Rect? at, bool jump = false}) {
    final to = at ?? court.area(), from = court.frame;
    if (jump) return setState(() => court.frame = to);
    if ((to.topLeft - from.topLeft).distance +
            (to.bottomRight - from.bottomRight).distance <
        .1)
      return;
    late final VoidCallback step;
    step = () {
      if (!mounted) return;
      setState(
        () => court.frame = Rect.lerp(
          from,
          to,
          Curves.easeInOut.transform(glide.value),
        )!,
      );
    };
    glide
      ..stop()
      ..value = 0
      ..addListener(step)
      ..forward().whenCompleteOrCancel(() => glide.removeListener(step));
  }

  /// Comes near enough to see and drag the shoes of this slide.
  void nearFeet() {
    final list = motion.prints(index);
    if (list.isEmpty) return;
    pause();
    var box = Rect.fromCircle(center: list.first.spot, radius: .5);
    for (final p in list) {
      box = box.expandToInclude(Rect.fromCircle(center: p.spot, radius: .5));
    }
    setState(() {
      drawing = false;
      orbit.preset('Court');
      orbit.tilt = 1.05;
      court.pan = Offset.zero;
    });
    if (motion.clip(index) case final c?) seek(c.start + .001);
    frame(
      at: Rect.fromCenter(
        center: box.center,
        width: math.max(2.6, box.width),
        height: math.max(2, box.height),
      ),
    );
  }

  // --- Changing -------------------------------------------------------------

  void later() {
    saving?.cancel();
    saving = Timer(const Duration(milliseconds: 400), save);
  }

  void flush() {
    if (saving?.isActive ?? false) save();
  }

  void save() {
    saving?.cancel();
    if (!own) return;
    try {
      widget.library.movements.save(routine);
    } catch (_) {
      if (mounted) say('Could not save this movement.');
    }
  }

  /// A word over the view. It never covers the slides, as a bar below would.
  void say(String text) {
    fading?.cancel();
    setState(() => notice = text);
    fading = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => notice = null);
    });
  }

  // A ready-made movement never changes. The work goes on in a copy.
  void fork() {
    if (own) return;
    final names = {for (final r in widget.library.movements.read()) r.name};
    final base = '${routine.name} ${context.tr('copy')}';
    var name = base;
    for (int i = 2; names.contains(name); i++) {
      name = '$base $i';
    }
    routine
      ..name = name
      ..example = null;
    own = true;
    say('Saved as your own copy. The ready-made one stays as it was.');
  }

  /// Every edit goes through here: one step of undo, one new solution.
  void change(VoidCallback update, {bool drag = false, bool artwork = false}) {
    quiz = false;
    asked = answered = null;
    clock.stop();
    until = double.infinity;
    final time = DateTime.now();
    final same = drag && time.difference(dragged).inMilliseconds < 700;
    fork();
    if (!same) {
      history.add((jsonEncode(routine), index));
      if (history.length > 80) history.removeAt(0);
    }
    future.clear();
    dragged = drag ? time : DateTime(0);
    final at = now;
    setState(() {
      playing = false;
      if (!artwork) routine.refreshCover();
      update();
      settle(at);
    });
    drag ? later() : save();
  }

  // Solves again and stays at the moment that is being worked on.
  void settle(double at) {
    court.refresh();
    index = index.clamp(0, math.max(0, routine.parts.length - 1));
    if (detail) {
      final list = motion.beats(index);
      if (list.isEmpty) {
        detail = false;
      } else {
        beat = beat.clamp(0, list.length - 1);
        at = list[beat].$1;
      }
    }
    clock.value = (at / motion.total).clamp(0, 1);
  }

  void restore(List<(String, int)> from, List<(String, int)> to) {
    if (from.isEmpty) return;
    quiz = false;
    asked = answered = null;
    to.add((jsonEncode(routine), index));
    final (data, i) = from.removeLast();
    clock.stop();
    until = double.infinity;
    dragged = DateTime(0);
    final at = now;
    final count = routine.parts.length, open = index;
    setState(() {
      playing = false;
      routine.restore(Routine.decode(data));
      index = i;
      foot = knot = null;
      // Still the same way, or that slide is gone and the next one is new.
      drawing =
          drawing &&
          count == routine.parts.length &&
          open == i &&
          (part?.way.isNotEmpty ?? false);
      settle(at);
    });
    save();
    track();
  }

  // Real places from here on, where the player already is.
  void pin() {
    if (routine.start != null) return;
    routine
      ..start = onCourt(motion.begin)
      ..facing = wrap(motion.heading) / degree;
  }

  /// Where the player is once slide [i] is done, and which way they face.
  (Offset, double) after(int i) {
    final c = motion.clip(i);
    return c == null || routine.parts.isEmpty
        ? (motion.root(0), motion.course(0))
        : (motion.root(c.end - .001), motion.course(c.end - .001));
  }

  /// Sends the player to a spot on the floor.
  void go(Offset to) {
    to = onCourt(to);
    final p = part;
    if (drawing && p != null && p.way.isNotEmpty) {
      if ((to - p.way.last).distance < .25) return finish();
      change(() {
        p.way.add(to);
        p.steps.clear();
      });
    } else {
      final ends = p != null && (p.kind.finishes || p.skill == 'pass');
      final (from, _) = p == null
          ? (motion.root(0), 0.0)
          : after(ends ? index - 1 : index);
      final far = (to - from).distance;
      if (far < .3) return;
      change(() {
        pin();
        index = routine.insert(
          index,
          Part(far < 1.6 ? 'walk' : 'jog', way: [to]),
        );
        drawing = true;
        adding = swapping = false;
        foot = knot = null;
      });
      track();
    }
    preview();
  }

  /// Sends the player along a curve drawn in one stroke.
  void draw(List<Offset> line) {
    final p = part, more = drawing && p != null && p.way.isNotEmpty;
    final ends = p != null && (p.kind.finishes || p.skill == 'pass');
    final from = more
        ? p.way.last
        : p == null
        ? motion.root(0)
        : after(ends ? index - 1 : index).$1;
    final way = <Offset>[];
    for (final q in thin([from, ...line.map(onCourt)]).skip(1)) {
      if ((q - (way.lastOrNull ?? from)).distance >= .45) way.add(q);
    }
    if (way.isEmpty) return;
    change(() {
      if (more) {
        p.way.addAll(way);
        p.steps.clear();
      } else {
        pin();
        index = routine.insert(index, Part('jog', way: way));
      }
      drawing = adding = swapping = false;
      foot = knot = null;
    });
    track();
    frame();
    preview();
  }

  /// The way is done. The next press on the floor is a new slide.
  void finish() {
    if (!drawing) return;
    setState(() {
      drawing = false;
      knot = null;
    });
    frame();
  }

  void add(Part p) {
    final fresh = p.copy();
    if (swapping && part != null) {
      change(() {
        final old = part!, hand = old.set['hand'];
        if (hand != null && fresh.kind.option('hand') != null)
          fresh.set['hand'] = hand;
        if (fresh.kind.follows && fresh.way.isEmpty) fresh.way = [...old.way];
        routine.parts[index] = fresh;
      });
    } else {
      change(() {
        final (from, face) = after(index);
        // On a drawn way a dribble goes to a real place as well.
        if (motion.drawn && fresh.kind.travels(fresh) && fresh.kind.follows) {
          final far = fresh.kind.option('distance')!.normal;
          final to = face + (fresh.kind.pace < 0 ? math.pi : 0);
          fresh.way = [
            onCourt(from + Offset(math.sin(to), -math.cos(to)) * far),
          ];
        }
        index = routine.insert(index, fresh);
      });
    }
    setState(() {
      adding = swapping = drawing = false;
      foot = knot = null;
    });
    track();
    frame();
    preview();
  }

  void remove() => change(() {
    routine.parts.removeAt(index);
    index = math.max(0, index - 1);
    detail = drawing = false;
    foot = knot = null;
  });

  void move(int from, int to) {
    if (from == to) return;
    change(() {
      final open = part;
      routine.parts.insert(to, routine.parts.removeAt(from));
      index = math.max(0, routine.parts.indexOf(open!));
      drawing = false;
      foot = knot = null;
    });
    frame();
    track();
  }

  Future<void> slideOp(String op) async {
    final p = part;
    if (p == null) return;
    switch (op) {
      case 'Caption':
        final clip = motion.clip(index);
        final value = await editCaption(
          context,
          p.caption,
          name: p.name,
          seconds: clip == null ? 0 : (clip.end - clip.start) / orbit.speed,
        );
        if (mounted && value != null) {
          change(() => p.caption = value.empty ? null : value);
        }
      case 'Replace':
        setState(() => swapping = true);
        if (!wide) await sheet();
      case 'Duplicate':
        change(() {
          final copy = p.copy()..steps.clear();
          // The same way again, from where the first one ends.
          final (from, _) = after(index);
          final c = motion.clip(index);
          if (c != null && copy.way.isNotEmpty) {
            final by = from - motion.root(c.start);
            copy.way = [for (final q in copy.way) onCourt(q + by)];
          }
          index = routine.insert(index, copy);
          drawing = false;
        });
        frame();
        track();
        preview();
      case 'Move earlier':
        move(index, index - 1);
      case 'Move later':
        move(index, index + 1);
      case 'Save as my move':
        await keepPart();
      case 'Reset slide':
        change(() {
          p.set.clear();
          p.edits.clear();
          p.pace.clear();
          p.steps.clear();
        });
      default:
        if (!await confirm(
              context,
              'Delete slide?',
              context.tr('Remove slide {0} from this movement?', index + 1),
            ) ||
            !mounted)
          return;
        remove();
        frame();
    }
  }

  void repair(Trouble t) => change(() {
    switch (t.fix) {
      case 'Move it to the end':
        routine.parts.add(routine.parts.removeAt(t.index - 1));
      case 'Keep dribbling instead':
        final kept = [
          for (final (i, p) in routine.parts.indexed)
            if (i >= t.index || p.skill != 'pickup' && !p.kind.needsHold) p,
        ];
        routine.parts = kept;
      case 'Bring it back onto the court':
        bool out() => Motion(routine).troubles.any((x) => x.fix == t.fix);
        if (!motion.drawn) routine.start = null;
        if (out()) {
          for (final p in routine.parts) {
            p.set.remove('turn');
          }
        }
        // Still too long for the floor: the longest moves become shorter.
        for (int k = 0; k < 12 && out(); k++) {
          for (final p in routine.parts) {
            final o = p.kind.option('distance'), c = p.set['distance'];
            if (o == null || p.way.isNotEmpty || !p.kind.travels(p)) continue;
            Routine.tune(
              p,
              'distance',
              math.max(
                o.low,
                (c ??
                        Motion(
                          routine,
                        ).clip(routine.parts.indexOf(p))?.take.distance.abs() ??
                        o.normal) *
                    .85,
              ),
            );
          }
        }
      default:
        makeRoom(t.index);
    }
  });

  // A finish needs a run-up: what comes before it starts farther away.
  void makeRoom(int finish) {
    if (!motion.drawn) {
      routine.start = null;
      return;
    }
    bool tight() => Motion(routine).troubles.any((x) => x.index == finish);
    final last = routine.parts
        .take(finish)
        .where((p) => p.way.isNotEmpty)
        .lastOrNull;
    for (int k = 0; k < 24 && tight(); k++) {
      Offset out(Offset p) {
        final d = p - rimSpot;
        final way = d.distance < .3 ? const Offset(0, 1) : d / d.distance;
        // Never towards the baseline, there is no room behind it.
        return onCourt(p + Offset(way.dx, math.max(.35, way.dy)) * .35);
      }

      if (last != null && k < 12) {
        last.way = [out(last.way.last)];
      } else {
        routine.start = out(routine.start!);
      }
    }
  }

  // --- What a finger does on the main view ----------------------------------

  /// Finds a mark near a touch: points of the way first, then shoes, then the
  /// other slides.
  _Hold? find(Offset at) {
    if (detail || playing && !drawing) return null;
    final s = sight, reach = context.touch ? 26.0 : 15.0;
    _Hold? best;
    var near = double.infinity;
    void test(String kind, int i, Offset p, [double plus = 0]) {
      final q = s.spot(p);
      if (q == null) return;
      final d = (q - at).distance;
      if (d < reach + plus && d < near) {
        near = d;
        best = (kind: kind, index: i);
      }
    }

    final p = part;
    if (p != null) {
      for (final (i, q) in p.way.indexed) {
        test('point', i, q);
      }
      if (best != null) return best;
      final list = motion.prints(index);
      if (list.isNotEmpty && s.metre(list.first.spot) > 44) {
        for (final f in list) {
          if (f.order == foot)
            test('toe', f.order, f.spot + ahead(f.angle) * .34);
        }
        if (best != null) return best;
        for (final f in list) {
          test('foot', f.order, f.spot, -4);
        }
        if (best != null) return best;
      }
    }
    for (final (i, spot) in _badges(s, motion)) {
      test('end', i, spot);
    }
    if (best != null) return best;
    test('start', 0, motion.root(0));
    if (best != null) return best;
    // The line itself: pulling it bends the way.
    if (p != null && p.way.isNotEmpty) {
      final c = motion.clip(index)!;
      for (double t = c.start; t < c.end; t += .05) {
        test('line', 0, motion.root(t), -5);
      }
    }
    return best;
  }

  void press(Offset at) {
    keys.requestFocus();
    if (posed) return setState(() => grip = hit(at));
    if (detail) return;
    final h = find(at);
    switch (h?.kind) {
      case 'point':
        final last = h!.index == part!.way.length - 1;
        if (drawing && last) return finish();
        setState(() {
          knot = knot == h.index ? null : h.index;
          foot = null;
        });
      case 'foot' || 'toe':
        setState(() {
          foot = foot == h!.index && h.kind == 'foot' ? null : h.index;
          knot = null;
        });
        if (motion.prints(index).where((f) => f.order == foot).firstOrNull
            case final f?) {
          clock.value = (f.t / motion.total).clamp(0, 1);
        }
      case 'end':
        h!.index == index ? null : select(h.index);
      case 'start':
        if (index != 0) select(0);
      default:
        // Close to the player a press starts and stops, as in any video.
        // The floor is for the whole court, where places can be judged.
        if (orbit.focus != 'court') return playing ? pause() : play();
        if (onPlayer(at)) return;
        final to = sight.floor(at);
        if (to == null) return;
        if (Motion.outside(to) > 1.2) return;
        go(to);
    }
  }

  /// Whether a touch is on the body, where the floor behind it is not meant.
  bool onPlayer(Offset at) {
    final p = motion.pose(now), s = sight;
    final a = s.show(p.hips), b = s.show(p.neck), d = b - a;
    final u =
        (((at - a).dx * d.dx + (at - a).dy * d.dy) /
                math.max(1, d.distanceSquared))
            .clamp(0.0, 1.35);
    return (at - (a + d * u)).distance < math.max(5, d.distance * .34);
  }

  void take(ScaleStartDetails d) {
    scaleStart = orbit.zoom;
    holding = false;
    held = null;
    turned = 0;
    if (ink != null) setState(() => ink = null);
    if (d.pointerCount > 1) return;
    if (posed) {
      if (hit(d.localFocalPoint) case final g?) {
        setState(() {
          grip = g;
          holding = true;
        });
      }
      return;
    }
    final h = find(d.localFocalPoint);
    if (h == null) {
      final spot = sight.floor(d.localFocalPoint);
      if (detail || orbit.focus != 'court' || spot == null) return;
      if (Motion.outside(spot) > 1.2) return;
      if (playing) pause();
      return setState(() => ink = [spot]);
    }
    if (playing) pause();
    held = h;
    final s = sight, spot = s.floor(d.localFocalPoint) ?? Offset.zero;
    switch (h.kind) {
      case 'point':
        grab = part!.way[h.index] - spot;
        setState(() => knot = h.index);
      case 'line':
        // A new point where the line was taken.
        final way = part!.way, c = motion.clip(index)!;
        var at = 0, best = double.infinity, time = c.start;
        for (double t = c.start; t < c.end; t += .04) {
          final far = (motion.root(t) - spot).distance;
          if (far < best) {
            best = far;
            time = t;
          }
        }
        for (final (i, p) in way.indexed) {
          var when = c.end, near = double.infinity;
          for (double t = c.start; t < c.end; t += .04) {
            final far = (motion.root(t) - p).distance;
            if (far < near) {
              near = far;
              when = t;
            }
          }
          if (when < time) at = i + 1;
        }
        at = math.min(at, way.length - 1);
        grab = Offset.zero;
        change(() => way.insert(at, onCourt(spot)), drag: true);
        held = (kind: 'point', index: at);
        setState(() => knot = at);
      case 'foot' || 'toe':
        moved = motion.prints(index).firstWhere((f) => f.order == h.index);
        footStart = part!.steps[h.index] ?? const [0, 0, 0];
        grab = spot;
        clock.value = (moved!.t / motion.total).clamp(0, 1);
        setState(() => foot = h.index);
      case 'end':
        if (h.index != index) select(h.index);
        grab = after(h.index).$1 - spot;
      case 'start':
        grab = motion.root(0) - spot;
    }
  }

  void drag(ScaleUpdateDetails d) {
    if (holding) return pull(d.focalPointDelta);
    final h = held;
    if (ink case final line? when d.pointerCount == 1) {
      final spot = sight.floor(d.localFocalPoint);
      if (spot != null && (line.last - spot).distance > .08)
        setState(() => line.add(spot));
      return;
    }
    if (h == null) {
      return setState(() {
        ink = null;
        if (d.pointerCount > 1 && orbit.focus == 'court') {
          // Two fingers move the court.
          final s = sight, c = lensSize.center(Offset.zero);
          final a = s.floor(c), b = s.floor(c - d.focalPointDelta);
          if (a != null && b != null) court.pan += b - a;
          orbit.angle += d.rotation - turned;
          turned = d.rotation;
        } else {
          orbit.angle -= d.focalPointDelta.dx * .012;
          orbit.tilt = (orbit.tilt + d.focalPointDelta.dy * .009).clamp(
            orbit.focus == 'court' ? .3 : .06,
            1.55,
          );
        }
        orbit.zoom = (scaleStart * d.scale).clamp(.65, 3.6);
      });
    }
    final spot = sight.floor(d.localFocalPoint);
    if (spot == null) return;
    switch (h.kind) {
      case 'point':
        change(() => part!.way[h.index] = onCourt(spot + grab), drag: true);
      case 'foot':
        final v = motion.foothold(index, moved!, spot - grab);
        change(
          () => part!.steps[h.index] = [
            footStart[0] + v[0],
            footStart[1] + v[1],
            footStart[2],
          ],
          drag: true,
        );
        // What the legs do not reach is not kept.
        if (motion.landed[(index, h.index)] case final real?)
          part!.steps[h.index] = real;
      case 'toe':
        final v = spot - moved!.spot;
        if (v.distance < .08) return;
        final by = wrap(math.atan2(v.dx, -v.dy) - moved!.angle) / degree;
        change(
          () => part!.steps[h.index] = [
            footStart[0],
            footStart[1],
            (footStart[2] + by * motion.hand(index)).clamp(-60, 60),
          ],
          drag: true,
        );
      case 'end':
        reach(h.index, onCourt(spot + grab));
      case 'start':
        change(() {
          pin();
          routine.start = onCourt(spot + grab);
        }, drag: true);
    }
  }

  void release() {
    if (ink case final line?) {
      ink = null;
      // A press that slipped is still a press.
      (line.last - line.first).distance < .4 && line.length < 6
          ? go(line.last)
          : draw(line);
      return;
    }
    if (held != null) {
      final feet = held!.kind == 'foot' || held!.kind == 'toe';
      held = null;
      dragged = DateTime(0);
      if (!feet && !drawing) frame();
    }
    holding = false;
    if (own) save();
  }

  /// Drags the end of a move that has no way of its own.
  void reach(int i, Offset to) => change(() {
    pin();
    final p = routine.parts[i];
    if (p.kind.follows) {
      p
        // Only the end moves, a curve keeps its other points.
        ..way = [...p.way.take(p.way.length - 1), to]
        ..set.remove('distance')
        ..set.remove('turn');
      return;
    }
    final far = p.kind.option('distance'), way = p.kind.option('turn');
    if (far == null) return;
    for (int pass = 0; pass < 4; pass++) {
      final m = Motion(routine), c = m.clip(i);
      if (c == null) return;
      final from = m.root(c.start), end = m.root(c.end - .001);
      final a = end - from, b = to - from;
      final length = (p.set['distance'] ?? c.take.distance.abs());
      p.set['distance'] = (length + b.distance - a.distance).clamp(
        far.low,
        far.high,
      );
      if (way != null && b.distance > .3 && a.distance > .1) {
        final off = wrap(b.direction - a.direction) / degree * c.sign;
        final now = p.set['turn'] ?? c.take.turn;
        p.set['turn'] = (now + off).clamp(way.low, way.high);
      }
    }
  }, drag: true);

  void dropPoint() => change(() {
    final p = part!, i = knot!;
    if (p.way.length < 2) return;
    p.way.removeAt(i);
    knot = null;
  });

  void openDetail() {
    final list = motion.beats(index);
    if (list.isEmpty) return;
    pause();
    setState(() {
      detail = true;
      drawing = adding = swapping = false;
      foot = knot = null;
      // Close enough to take hold of a foot or a hand.
      before = orbit.copy();
      if (orbit.focus == 'court') {
        orbit
          ..preset('Front')
          ..angle = motion.course(list.first.$1) - motion.aim - .5;
      }
      orbit.zoom = math.max(orbit.zoom, 1.3);
      // Start where the move happens, not at its first touch.
      beat = math.max(0, list.indexWhere((b) => b.$2 == 'Bounce'));
      grip = null;
    });
    seek(list[beat].$1);
  }

  void closeDetail() => setState(() {
    detail = false;
    grip = null;
    if (before case final v?) orbit.cameraFrom(v);
    before = null;
  });

  void toBeat(int i) {
    final list = motion.beats(index);
    setState(() => beat = i.clamp(0, list.length - 1));
    seek(list[beat].$1);
  }

  // Edits are kept for the ball's side, so that a mirrored move keeps them.
  String key(String grip) {
    final n = grip.codeUnitAt(grip.length - 1) - 48;
    if (n != 0 && n != 1) return grip;
    return '${grip.substring(0, grip.length - 1)}${motion.hand(index) > 0 ? n : 1 - n}';
  }

  static String stem(String grip) => grip.replaceAll(RegExp(r'\d$'), '');
  List<double> value(String grip) =>
      part?.edits[beat]?[key(grip)] ?? const [0, 0, 0, 0];
  void put(String grip, int axis, double v, {bool drag = true}) => change(() {
    final next = [...value(grip)]..[axis] = v;
    part!.edit(beat, key(grip), next);
  }, drag: drag);

  /// Where each handle sits right now.
  Map<String, Vector3> handles() {
    final frame = motion.sample(now), p = frame.players.first;
    final list = motion.beats(index);
    final bounce = beat < list.length && list[beat].$2 == 'Bounce';
    final held = motion.holding(now).contains(true);
    return {
      'head': p.neck + p.spine * .2,
      'shoulders': p.neck - p.spine * .04,
      'chest': p.hips + p.spine * .3,
      'hips': p.hips.clone(),
      for (int s = 0; s < 2; s++) ...{
        'elbow$s': p.elbow[s],
        'hand$s': p.hand[s],
        'knee$s': p.knee[s],
        'foot$s': p.foot[s].sole + Vector3(0, .05, 0),
      },
      if (frame.ball case final b? when held) 'ball': b,
      if (frame.ball case final b? when bounce) 'bounce': b,
    };
  }

  String? hit(Offset at) {
    final reach = context.touch ? 30.0 : 20.0;
    String? best;
    var near = reach;
    for (final MapEntry(key: name, value: p) in handles().entries) {
      final d = (court.project(p, now, lensSize) - at).distance;
      // The ball is large, so its own handle gives way to the hand on it.
      final far = name == 'ball' ? d + 5 : d;
      if (far < near) {
        near = far;
        best = name;
      }
    }
    return best;
  }

  void pull(Offset by) {
    final g = grip!, kind = stem(g), at = handles()[g];
    if (at == null) return;
    final v = [...value(g)], s = motion.hand(index);
    final limits = {for (final (i, _, high) in _grips[kind]!.$2) i: high};
    void plus(int i, double d) {
      if (limits[i] case final high?) v[i] = (v[i] + d).clamp(-high, high);
    }

    final floor = kind == 'foot' || kind == 'bounce';
    final d = motion.local(sight.drag(at, by, floor: floor), now, s);
    // Turning follows the pointer, also when the player is seen from the side.
    final turned = d[0].abs() > d[2].abs() ? d[0] : d[2];
    switch (kind) {
      case 'elbow':
        plus(3, d[1] * 230);
      case 'knee':
        plus(3, turned * 130);
      case 'head':
        plus(3, turned * 190);
        plus(1, d[1] * .6);
      case 'shoulders':
        plus(3, turned * 150);
        plus(1, -d[1] * .6);
      default:
        plus(0, d[0]);
        if (!floor) plus(1, d[1]);
        plus(2, d[2]);
    }
    final before = value(g), name = key(g);
    change(() => part!.edit(beat, name, v), drag: true);
    // At the end of a leg or an arm the value stops with the body.
    if (motion.reached[(index, beat, name)] case final real?) {
      part!.edit(beat, name, real);
    } else if (kind == 'hand' || kind == 'ball') {
      final p = motion.sample(now).players.first;
      final far = [
        for (int i = 0; i < 2; i++)
          if (kind == 'ball' ? motion.holding(now)[i] : g.endsWith('$i'))
            (p.hand[i] - p.shoulder[i]).length > .594,
      ].contains(true);
      final step = handles()[g];
      if (far && step != null) {
        final asked = sight.drag(at, by);
        if ((step - at).dot(asked) < asked.length2 * .3)
          setState(() {
            part!.edit(beat, name, before);
            settle(now);
          });
      }
    }
  }

  /// Sideways and turns are shown as the player's own left and right.
  double mirror(String g, int axis) {
    final kind = stem(g);
    return axis == 0 ||
            axis == 3 && kind != 'elbow' ||
            axis == 1 && kind == 'shoulders'
        ? motion.hand(index)
        : 1;
  }

  String amount(BuildContext c, String g, int axis) {
    final v = value(g)[axis] * mirror(g, axis);
    final n = (axis == 3 ? v : v * 100).round();
    final sided =
        axis == 0 ||
        axis == 3 && stem(g) != 'elbow' ||
        axis == 1 && stem(g) == 'shoulders';
    final unit = axis == 3 ? '°' : ' cm';
    return sided && n != 0
        ? '${n.abs()}$unit ${c.tr(n < 0 ? 'L' : 'R')}'
        : '$n$unit';
  }

  Future<void> rename() async {
    final data = await _writeMove(
      context,
      'Rename movement',
      routine.name,
      routine.note,
    );
    if (data == null || !mounted) return;
    change(() {
      if (data.$1.isNotEmpty) routine.name = data.$1;
      routine.note = data.$2;
    });
  }

  Future<void> keepPart() async {
    final p = part!;
    final name = await _askName(
      context,
      'Save as my move',
      p.name.isEmpty ? '${context.tr(p.kind.name)} 2' : p.name,
    );
    if (name == null || !mounted) return;
    final copy = p.copy()..name = name;
    setState(() {
      saved.removeWhere((o) => o.name == name);
      saved.insert(0, copy);
    });
    try {
      widget.library.saveParts(saved);
      change(() => p.name = name);
      say('Saved under My moves.');
    } catch (_) {
      say('Could not save. Check available storage.');
    }
  }

  Future<void> send() async {
    pause();
    flush();
    final answer =
        await _ask(context, context.tr('Share “{0}”', routine.name), const [
          (
            'qr',
            I.qrCode,
            'Share with QR code',
            'The other device scans it. It needs no internet',
          ),
          (
            'file',
            I.fileInput,
            'Share movement',
            'A Playmaker file that another device can open and edit',
          ),
          (
            'mp4',
            I.clapperboard,
            'Share animation',
            'A video anyone can watch, in chat or on a computer',
          ),
        ]);
    if (!mounted || answer == null) return;
    if (answer == 'qr') {
      if (!widget.own) return say(_everywhere);
      return showCode(context, widget.library, [routine]);
    }
    if (answer == 'file') {
      try {
        final path = await widget.library.exportText(
          routine.name,
          jsonEncode(routine),
        );
        if (mounted && path != null) say('Saved to $path');
      } catch (_) {
        if (mounted) say('Could not share this movement.');
      }
      return;
    }
    if (!ready) return say('The 3D view is not ready.');
    final settings = await showDialog<(Orbit, double, Shape)>(
      context: context,
      builder: (_) => FilmDialog(
        (canvas, size, at, ratio, view) =>
            court.paint(canvas, size, at * motion.total, ratio, preview: view),
        motion.total,
        court.recordingView(lensSize),
        clock.value,
        orbit.speed,
        guides: false,
        ready: court.ready,
        cameras: const [
          'Court',
          'Front',
          'Side',
          'Behind',
          'Above',
          'Feet',
          'Hands',
        ],
      ),
    );
    if (!mounted || settings == null) return;
    final captioned = await withCaptions(
      context,
      routine.parts.map((p) => p.caption),
    );
    if (!mounted || captioned == null) return;
    final film = routine.copy(), pan = court.pan, rate = settings.$2;
    await shareFilm(
      context,
      widget.library,
      routine.name,
      shape: settings.$3,
      () {
        final side = Courtside(film, view: settings.$1, speed: rate)..pan = pan;
        if (!captioned) return side;
        return Captioned(side, () => side.captions(rate), (_, _) => true);
      },
    );
  }

  // --- What is on the screen ------------------------------------------------

  Widget header(BuildContext c) {
    final narrow = c.room < 780;
    return Material(
      color: c.colors.surfaceContainer,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: narrow ? 2 : 12, vertical: 5),
        child: Row(
          children: [
            icon(I.arrowLeft, 'Ball Handling', () => Navigator.maybePop(c)),
            Expanded(
              child: InkWell(
                onTap: rename,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      Flexible(child: heading(routine.name, narrow ? 16 : 20)),
                      gap,
                      if (!own && !narrow)
                        quiet(c, c.tr('Ready-made'))
                      else if (!narrow)
                        const Icon(I.pencil, size: 16),
                    ],
                  ),
                ),
              ),
            ),
            icon(
              I.undo2,
              'Undo',
              history.isEmpty ? null : () => restore(history, future),
            ),
            icon(
              I.redo2,
              'Redo',
              future.isEmpty ? null : () => restore(future, history),
            ),
            if (narrow) ...[
              icon(I.timer, 'Practise as a drill', drill),
              icon(I.share2, 'Share', send),
            ] else ...[
              gap,
              OutlinedButton.icon(
                onPressed: drill,
                icon: const Icon(I.timer, size: 16),
                label: Text(c.tr('Drill')),
              ),
              gap,
              OutlinedButton.icon(
                onPressed: send,
                icon: const Icon(I.share2, size: 16),
                label: Text(c.tr('Share')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget cameras(BuildContext c) {
    final far = orbit.focus == 'court';
    return ViewBar(
      court,
      change: changeView,
      look: look,
      restyle: restyle,
      cameras: const {
        'Front': I.user,
        'Side': I.moveRight,
        'Behind': I.rotateCw,
        'Above': I.scan,
        'Feet': I.footprints,
        'Hands': I.hand,
      },
      leading: steps(
        c,
        const ['Court', 'Player'],
        far ? 'Court' : 'Player',
        (v) => look(v == 'Court' ? 'Court' : 'Front'),
      ),
      actions: [
        if (!far)
          IconButton(
            tooltip: c.tr('Path and steps'),
            isSelected: orbit.footprints,
            onPressed: () =>
                changeView(() => orbit.footprints = !orbit.footprints),
            icon: Icon(
              I.footprints,
              size: 19,
              color: orbit.footprints ? c.colors.primary : null,
            ),
          ),
        IconButton(
          tooltip: c.tr('Defender'),
          isSelected: orbit.defender,
          onPressed: () => changeView(() {
            orbit.defender = !orbit.defender;
            if (quiz) quit();
          }),
          icon: Icon(
            I.shield,
            size: 19,
            color: orbit.defender ? c.colors.primary : null,
          ),
        ),
      ],
    );
  }

  /// One line about what a press does now, with its button.
  Widget? hint(BuildContext c) {
    Widget bar(IconData glyph, String text, [List<Widget> more = const []]) =>
        plate(
          c,
          Padding(
            padding: EdgeInsets.fromLTRB(13, 3, more.isEmpty ? 13 : 5, 3),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 34),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(glyph, size: 16, color: c.colors.primary),
                  gap,
                  Flexible(
                    child: Text(
                      c.tr(text),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  ...more,
                ],
              ),
            ),
          ),
        );
    TextButton button(String name, VoidCallback fn) =>
        TextButton(onPressed: fn, child: Text(c.tr(name)));
    if (detail) {
      if (playing || grip != null && posed) return null;
      return bar(
        posed ? I.move : I.pencil,
        posed
            ? 'Drag a dot to change the pose'
            : 'Choose a key moment to change it.',
      );
    }
    if (drawing) {
      return bar(I.route, 'Press further to continue the path', [
        gap,
        FilledButton(onPressed: finish, child: Text(c.tr('Done'))),
      ]);
    }
    if (playing) return null;
    // Only a low screen has no better place for it.
    if (asked != null) return low ? plate(c, question(c)) : null;
    if (knot != null && part != null && knot! < part!.way.length) {
      return part!.way.length < 2
          ? bar(I.move, 'Drag the point to where the slide ends')
          : bar(I.move, 'Drag the point to bend the path', [
              button('Remove point', dropPoint),
            ]);
    }
    if (foot != null) {
      return bar(I.footprints, 'Drag the shoe, or its dot to turn it', [
        if (part?.steps[foot] != null)
          button(
            'Reset',
            () => change(() {
              part!.steps.remove(foot);
            }),
          ),
      ]);
    }
    if (routine.parts.isEmpty) {
      return bar(
        I.mousePointer2,
        'Press where the player should go, or draw the path',
      );
    }
    return null;
  }

  Widget lens(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: ColoredBox(
      color: c.colors.surfaceContainerHigh,
      child: LayoutBuilder(
        builder: (_, box) {
          lensSize = box.biggest;
          final hint = this.hint(c);
          return Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                // With a mouse the right button turns the view.
                onPointerMove: (e) {
                  if (e.buttons != kSecondaryButton) return;
                  changeView(() {
                    orbit.angle -= e.delta.dx * .012;
                    orbit.tilt = (orbit.tilt + e.delta.dy * .009).clamp(
                      orbit.focus == 'court' ? .3 : .06,
                      1.55,
                    );
                  });
                },
                onPointerSignal: (e) {
                  if (e is PointerScrollEvent)
                    changeView(
                      () => orbit.zoom =
                          (orbit.zoom * math.exp(-e.scrollDelta.dy * .0019))
                              .clamp(.65, 3.6),
                    );
                },
                child: MouseRegion(
                  cursor: detail || orbit.focus != 'court'
                      ? SystemMouseCursors.basic
                      : SystemMouseCursors.precise,
                  child: GestureDetector(
                    key: const ValueKey('floor'),
                    behavior: HitTestBehavior.opaque,
                    dragStartBehavior: DragStartBehavior.down,
                    onTapUp: (d) => press(d.localPosition),
                    onScaleStart: take,
                    onScaleEnd: (d) {
                      // A second finger moves the court instead.
                      if (d.pointerCount > 0) ink = null;
                      release();
                    },
                    onScaleUpdate: drag,
                    child: CustomPaint(
                      foregroundPainter: detail
                          ? (posed
                                ? _Handles(
                                    court,
                                    now,
                                    handles(),
                                    grip,
                                    grip == null ? '' : gripName(c, grip!),
                                    {
                                      for (final k
                                          in part?.edits[beat]?.keys ??
                                              const <String>[])
                                        key(k),
                                    },
                                  )
                                : null)
                          : marked
                          ? _Marks(
                              court,
                              clock,
                              index,
                              c.language,
                              live: !playing || drawing,
                              ink: ink,
                              knot: knot,
                              foot: foot,
                              touch: c.touch,
                            )
                          : null,
                      child: ready
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                CloseupView(court, clock),
                                CaptionLayer(
                                  pauses.captions = captions,
                                  Listenable.merge([clock, pauses]),
                                  (_, _) => true,
                                  real: pauses.real,
                                  inset: const EdgeInsets.only(
                                    top: 48,
                                    bottom: 40,
                                  ),
                                ),
                              ],
                            )
                          : Center(
                              child: failed
                                  ? label('This device cannot show 3D')
                                  : const CircularProgressIndicator(),
                            ),
                    ),
                  ),
                ),
              ),
              if (!detail)
                Positioned(left: 8, right: 8, top: 8, child: cameras(c)),
              if (notice != null && !detail)
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      10,
                      box.maxWidth > 636 ? 58 : 104,
                      10,
                      10,
                    ),
                    child: plate(
                      c,
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                        child: Text(
                          c.tr(notice!),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ),
              if (hint != null)
                Align(
                  alignment: detail
                      ? Alignment.topCenter
                      : Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: hint,
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );

  Widget transport(BuildContext c) {
    final clip = motion.clip(index);
    final list = detail ? motion.beats(index) : const <(double, String)>[];
    final from = detail ? (clip?.start ?? 0) : 0.0;
    final to = detail ? (clip?.end ?? motion.total) : motion.total;
    final line = AnimatedBuilder(
      animation: clock,
      builder: (_, _) => Slider(
        value: now.clamp(from, to),
        min: from,
        max: to,
        onChanged: seek,
      ),
    );
    final time = AnimatedBuilder(
      animation: clock,
      builder: (_, _) => SizedBox(
        width: 74,
        child: quiet(
          c,
          '${math.max(0, now - from).toStringAsFixed(1)} / ${(to - from).toStringAsFixed(1)} s',
        ),
      ),
    );
    final button = IconButton.filled(
      style: IconButton.styleFrom(foregroundColor: c.colors.onPrimary),
      tooltip: c.tr(playing ? 'Pause' : 'Play'),
      onPressed: playing ? pause : play,
      icon: Icon(playing ? I.pause : I.play, size: 18),
    );
    final jumps = [
      icon(
        I.skipBack,
        detail ? 'Previous moment' : 'Previous slide',
        () => detail ? toBeat(math.max(0, beat - 1)) : select(index - 1),
      ),
      icon(
        I.skipForward,
        detail ? 'Next moment' : 'Next slide',
        () => detail
            ? toBeat(math.min(list.length - 1, beat + 1))
            : select(index + 1),
      ),
    ];
    final frames = [
      icon(I.chevronLeft, 'One frame back', () => seek(now - 1 / 30)),
      icon(I.chevronRight, 'One frame forward', () => seek(now + 1 / 30)),
    ];
    final options = [
      repeatButton(
        c,
        orbit.loop,
        () => changeView(() => orbit.loop = !orbit.loop),
      ),
      if (routine.parts.any((p) => p.caption != null))
        icon(
          I.captions,
          captioned ? 'Hide captions' : 'Show captions',
          () => setState(() {
            pauses.cancel();
            captioned = !captioned;
          }),
          color: captioned ? c.colors.primary : null,
        ),
      rates(orbit.speed, (v) {
        final going = playing;
        changeView(() => orbit.speed = v);
        if (going) run(until.isFinite ? until : motion.total);
      }, speeds: viewSpeeds),
    ];
    return LayoutBuilder(
      builder: (_, box) => Row(
        children: [
          if (box.maxWidth > 560 || detail && box.maxWidth > 380) jumps.first,
          button,
          if (box.maxWidth > 560 || detail && box.maxWidth > 380) jumps.last,
          Expanded(child: line),
          if (box.maxWidth > 560) time,
          if (box.maxWidth > 560 || detail) ...frames,
          if (!detail || box.maxWidth > 560) ...options,
        ],
      ),
    );
  }

  Widget trouble(BuildContext c) {
    final t = motion.troubles.first;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: warm(c).withValues(alpha: .13),
      ),
      child: Row(
        children: [
          Icon(I.triangleAlert, size: 16, color: warm(c)),
          gap,
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                c.tr(t.text),
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ),
          TextButton(onPressed: () => repair(t), child: Text(c.tr(t.fix))),
        ],
      ),
    );
  }

  Widget sequence(BuildContext c) {
    final parts = routine.parts;
    return SlideStrip(
      scroll: strip,
      count: parts.length,
      index: index,
      id: (i) => parts[i],
      name: (i) =>
          parts[i].name.isEmpty ? c.tr(parts[i].kind.name) : parts[i].name,
      picture: (i) => motion.clip(i) == null
          ? const SizedBox()
          : CustomPaint(
              painter: parts[i].way.isEmpty
                  ? _Glyph.of(
                      Part(parts[i].skill, set: {...parts[i].set}),
                      c.colors.onSurface,
                    )
                  : _Glyph(motion, c.colors.onSurface, i),
            ),
      alarm: (i) =>
          motion.clip(i) == null || motion.troubles.any((t) => t.index == i)
          ? warm(c)
          : null,
      changed: (i) => parts[i].edited,
      pick: select,
      reorder: detail ? null : move,
      add: addSlide,
      empty: 'Your slides line up here',
    );
  }

  /// The view in which places on the floor can be chosen.
  void wholeCourt() {
    if (orbit.focus != 'court') look('Court');
  }

  /// Goes on with the way of this slide, from where it ends now.
  void extend() {
    wholeCourt();
    if (playing) pause();
    if (part!.way.isEmpty) {
      final (to, _) = after(index);
      change(() {
        pin();
        part!
          ..way = [onCourt(to)]
          ..set.remove('distance')
          ..set.remove('turn');
      });
    }
    setState(() {
      drawing = true;
      foot = knot = null;
    });
  }

  void addSlide() {
    finish();
    wholeCourt();
    if (playing) pause();
    if (detail) closeDetail();
    setState(() {
      adding = true;
      swapping = false;
    });
    if (!wide) sheet();
  }

  /// Every move, in groups. A tap makes it the next slide.
  Widget shelf(BuildContext c, {VoidCallback? then}) {
    final groups = <String, List<Part>>{
      if (saved.isNotEmpty) 'My moves': saved,
      // Dribbling on is a press on the floor, so what comes after a run is
      // moves and finishes.
      if (routine.parts.isNotEmpty) ...{
        'Moves': [],
        'Finishes': [],
        'With both hands': [],
      },
      for (final s in catalogue) s.group: [],
    };
    for (final s in catalogue) {
      groups[s.group]!.add(Part(s.id));
    }
    Widget tile(Part p, bool mine) => Tooltip(
      message: c.tr(p.kind.about),
      waitDuration: const Duration(milliseconds: 500),
      child: Material(
        color: c.colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            add(p);
            then?.call();
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 38),
                child: CustomPaint(painter: _Glyph.of(p, c.colors.onSurface)),
              ),
              Positioned(
                left: 6,
                right: 6,
                bottom: 4,
                height: 32,
                child: Center(
                  child: Text(
                    p.name.isEmpty ? c.tr(p.kind.name) : p.name,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (mine)
                Positioned(
                  top: 0,
                  right: 0,
                  child: icon(I.x, 'Remove from My moves', () {
                    _discard(context, widget.library, [
                      () => widget.library.discardPart(p, [
                        for (final o in saved)
                          if (o != p) o,
                      ]),
                    ]);
                    reread();
                  }),
                ),
            ],
          ),
        ),
      ),
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        14 + MediaQuery.viewPaddingOf(c).bottom,
      ),
      children: [
        for (final MapEntry(key: name, value: list) in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
            child: label(name),
          ),
          GridView.extent(
            padding: EdgeInsets.zero,
            maxCrossAxisExtent: 116,
            mainAxisSpacing: 7,
            crossAxisSpacing: 7,
            childAspectRatio: 1.02,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [for (final p in list) tile(p, name == 'My moves')],
          ),
        ],
      ],
    );
  }

  /// The choice of a move, beside the court or in a sheet from below.
  Widget chooser(BuildContext c, {VoidCallback? then}) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(16, then == null ? 14 : 0, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: heading(
                c.tr(
                  swapping
                      ? 'Replace with'
                      : routine.parts.isEmpty
                      ? 'How does it start?'
                      : 'What comes next?',
                ),
                19,
              ),
            ),
            if (then == null && routine.parts.isNotEmpty)
              icon(
                I.x,
                'Cancel',
                () => setState(() => adding = swapping = false),
              ),
          ],
        ),
      ),
      if (!swapping && then == null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
          child: Text(
            c.tr('Press the floor to dribble there, or choose a move.'),
            style: TextStyle(color: c.colors.onSurfaceVariant),
          ),
        ),
      Expanded(child: shelf(c, then: then)),
    ],
  );

  Widget slider(
    BuildContext c,
    String name,
    double v,
    double low,
    double high,
    String text,
    ValueChanged<double> update, {
    int? divisions,
    VoidCallback? type,
  }) => Row(
    children: [
      SizedBox(width: 104 * math.min(1.4, context.letters), child: label(name)),
      Expanded(
        child: Slider(
          value: v.clamp(low, high),
          min: low,
          max: high,
          divisions: divisions,
          onChanged: update,
        ),
      ),
      InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: type,
        child: Container(
          width: 58,
          padding: const EdgeInsets.symmetric(vertical: 5),
          alignment: Alignment.centerRight,
          child: Text(
            text,
            maxLines: 1,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              decoration: type == null ? null : TextDecoration.underline,
              decorationColor: c.colors.outline,
              decorationStyle: TextDecorationStyle.dotted,
            ),
          ),
        ),
      ),
    ],
  );

  Widget setting(BuildContext c, Part p, Option o) {
    final take = motion.clip(index)?.take;
    var v = p.set[o.key] ?? o.normal;
    if (p.set[o.key] == null && take != null) {
      if (o.key == 'distance') v = take.distance.abs();
      if (o.key == 'turn') v = take.turn;
    }
    // Directions are shown as the coach sees them, not for the ball's side.
    final s = motion.hand(index);
    if (o.names.isNotEmpty) {
      final values = o.names.length == 2 ? [-1.0, 1.0] : [-1.0, 0.0, 1.0];
      final at = values.indexWhere((x) => (x - v).abs() < .3);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(flex: 4, child: label(o.label)),
            Flexible(
              flex: 7,
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: steps(
                    c,
                    o.names,
                    at < 0 ? '' : o.names[at],
                    (n) => change(
                      () => Routine.tune(p, o.key, values[o.names.indexOf(n)]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (o.key == 'count') {
      void by(int d) =>
          change(() => Routine.tune(p, o.key, (v + d).clamp(o.low, o.high)));
      return Row(
        children: [
          Expanded(child: label(o.label)),
          icon(I.minus, 'Fewer dribbles', v <= o.low ? null : () => by(-1)),
          SizedBox(
            width: 26,
            child: Text(
              '${v.round()}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          icon(I.plus, 'More dribbles', v >= o.high ? null : () => by(1)),
        ],
      );
    }
    if (o.key == 'turn') {
      final shown = v * s;
      final angle = shown.abs().round();
      return slider(
        c,
        o.label,
        shown,
        -o.high,
        o.high,
        angle < 2 ? c.tr('Straight') : '$angle° ${c.tr(shown < 0 ? 'L' : 'R')}',
        (x) =>
            change(() => p.set['turn'] = (x.abs() < 3 ? 0 : x) * s, drag: true),
      );
    }
    return slider(c, o.label, v, o.low, o.high, switch (o.unit) {
      'm' => '${v.toStringAsFixed(1)} m',
      '%' => '${(v * 100).round()}%',
      _ => '${v.round()}°',
    }, (x) => change(() => Routine.tune(p, o.key, x), drag: true));
  }

  static const _paces = {'Walk': 'walk', 'Jog': 'jog', 'Sprint': 'sprint'};

  /// The selected slide with the few settings that matter most.
  Widget inspector(BuildContext c) {
    final p = part;
    if (p == null) return const SizedBox();
    final travels = p.way.isNotEmpty;
    final main = <Widget>[], rest = <Widget>[];
    if (_paces.containsValue(p.skill)) {
      main.add(
        choice(
          c,
          'Pace',
          [..._paces.keys],
          _paces.entries.firstWhere((e) => e.value == p.skill).key,
          (n) {
            change(() {
              p.skill = _paces[n]!;
              p.set
                ..remove('count')
                ..remove('distance');
              p.steps.clear();
            });
            preview();
          },
        ),
      );
    }
    for (final o in p.kind.options) {
      if (travels && (o.key == 'distance' || o.key == 'turn')) continue;
      // On real places the shot leaves from where the player stands.
      if (motion.drawn && o.key == 'range') continue;
      final first = const {'hand', 'finish', 'way', 'angle', 'range'};
      (first.contains(o.key) || p.skill == 'pass' && o.key == 'height'
              ? main
              : rest)
          .add(setting(c, p, o));
    }
    final open = motion.clip(index) != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: heading(
                '${index + 1}  ${p.name.isEmpty ? c.tr(p.kind.name) : p.name}',
                19,
                2,
              ),
            ),
            choiceMenu('Slide options', I.ellipsis, {
              'Caption': I.captions,
              'Duplicate': I.copy,
              'Replace': I.repeat2,
              if (index > 0) 'Move earlier': I.arrowLeft,
              if (index < routine.parts.length - 1) 'Move later': I.arrowRight,
              'Save as my move': I.bookmarkPlus,
              if (p.edited || p.set.isNotEmpty) 'Reset slide': I.rotateCcw,
              'Delete slide': I.trash2,
            }, slideOp),
          ],
        ),
        Text(
          c.tr(p.kind.about),
          style: TextStyle(color: c.colors.onSurfaceVariant),
        ),
        gap,
        ...main,
        gap,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (p.kind.follows)
              OutlinedButton.icon(
                onPressed: extend,
                icon: const Icon(I.route, size: 16),
                label: Text(c.tr('Continue the path')),
              ),
            if (open && motion.prints(index).isNotEmpty)
              OutlinedButton.icon(
                onPressed: nearFeet,
                icon: const Icon(I.footprints, size: 16),
                label: Text(c.tr('Move the feet')),
              ),
          ],
        ),
        ...defending(c, p),
        const Divider(height: 28),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => more = !more),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Icon(
                  more ? I.chevronDown : I.chevronRight,
                  size: 16,
                  color: c.colors.onSurfaceVariant,
                ),
                gap,
                Expanded(child: label('More settings')),
              ],
            ),
          ),
        ),
        if (more) ...[
          ...rest,
          gap,
          OutlinedButton.icon(
            onPressed: open ? openDetail : null,
            icon: const Icon(I.move3d, size: 17),
            label: Text(c.tr('Adjust by hand')),
          ),
          const SizedBox(height: 6),
          Text(
            c.tr('Place the feet, hands, body and ball at each key moment.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: c.colors.onSurfaceVariant),
          ),
        ],
        const Divider(height: 28),
        Row(
          children: [
            Expanded(child: label('About this movement')),
            icon(I.image, 'Thumbnail', cover),
            icon(I.notebookPen, 'Rename movement', rename),
          ],
        ),
        if (routine.note.isNotEmpty) Text(routine.note),
      ],
    );
  }

  Widget choice(
    BuildContext c,
    String name,
    List<String> names,
    String value,
    ValueChanged<String> pick,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(flex: 4, child: label(name)),
        Flexible(
          flex: 7,
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: steps(c, names, value, pick),
            ),
          ),
        ),
      ],
    ),
  );

  String gripName(BuildContext c, String g) {
    final name = c.tr(_grips[stem(g)]!.$1);
    return g.endsWith('0')
        ? c.tr('{0}, left', name)
        : g.endsWith('1')
        ? c.tr('{0}, right', name)
        : name;
  }

  Future<void> type(String g, int axis, double high, bool angle) async {
    final flip = mirror(g, axis), v = value(g)[axis] * flip;
    final text = await _askName(
      context,
      gripName(context, g),
      (angle ? v : v * 100).toStringAsFixed(1),
      unit: angle ? '°' : 'cm',
    );
    final n = double.tryParse((text ?? '').replaceAll(',', '.'));
    if (n == null || !mounted) return;
    put(g, axis, (angle ? n : n / 100).clamp(-high, high) * flip, drag: false);
  }

  /// One move by hand: its key moments and the part that is selected.
  Widget byHand(BuildContext c) {
    final p = part!, list = motion.beats(index), g = grip;
    final many = {for (final (_, n) in list) n}.length < list.length;
    final pace = p.pace[beat] ?? 1.0;
    final here = p.edits[beat]?.isNotEmpty ?? false;
    final spots = handles();
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: closeDetail,
                  icon: const Icon(I.arrowLeft, size: 16),
                  label: Text(
                    p.name.isEmpty ? c.tr(p.kind.name) : p.name,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            choiceMenu(
              'Reset',
              I.rotateCcw,
              {
                if (g != null) 'Reset this part': null,
                'Reset this moment': null,
                'Reset all changes by hand': null,
              },
              (v) {
                change(() {
                  switch (v) {
                    case 'Reset this part':
                      p.edit(beat, key(g!), null);
                    case 'Reset this moment':
                      p.edits.remove(beat);
                      p.pace.remove(beat);
                    default:
                      p.edits.clear();
                      p.pace.clear();
                  }
                });
              },
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
          child: label('Key moment'),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, (_, name)) in list.indexed) moment(c, i, name, many),
          ],
        ),
        gap,
        if (beat > 0)
          slider(
            c,
            'Time from last',
            pace,
            .5,
            2,
            '${((list[beat].$1 - list[beat - 1].$1)).toStringAsFixed(2)} s',
            (v) => change(
              () =>
                  (v - 1).abs() < .03 ? p.pace.remove(beat) : p.pace[beat] = v,
              drag: true,
            ),
          ),
        const Divider(height: 22),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: label('Body part'),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final name in _grips.keys)
              if (['elbow', 'hand', 'knee', 'foot'].contains(name))
                choiceMenu(
                  _grips[name]!.$1,
                  I.chevronDown,
                  const {'Left': null, 'Right': null},
                  (v) => setState(() => grip = '$name${v == 'Left' ? 0 : 1}'),
                  current: g != null && stem(g) == name
                      ? (g.endsWith('0') ? 'Left' : 'Right')
                      : null,
                  child: tag(
                    c,
                    g != null && stem(g) == name
                        ? gripName(c, g)
                        : c.tr(_grips[name]!.$1),
                    g != null && stem(g) == name,
                    more: true,
                  ),
                )
              else if (spots.containsKey(name))
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => grip = name),
                  child: tag(c, c.tr(_grips[name]!.$1), g == name),
                ),
          ],
        ),
        const SizedBox(height: 12),
        if (g != null && spots.containsKey(g))
          for (final (axis, name, high) in _grips[stem(g)]!.$2)
            if (!(axis == 1 &&
                stem(g) == 'foot' &&
                motion.foot(g.endsWith('0') ? 0 : 1, now).planted))
              slider(
                c,
                name,
                value(g)[axis] * mirror(g, axis),
                -high,
                high,
                amount(c, g, axis),
                (v) => put(g, axis, v * mirror(g, axis)),
                type: () => type(g, axis, high, axis == 3),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  c.tr(
                    'Select a part here or on the player. The rest of the body follows.',
                  ),
                  style: TextStyle(color: c.colors.onSurfaceVariant),
                ),
              ),
        if (here && g == null) ...[
          gap,
          quiet(c, c.tr('This moment has changes by hand.')),
        ],
      ],
    );
  }

  Widget moment(BuildContext c, int i, String name, bool many) {
    final on = i == beat, p = part!;
    final touched = p.edits.containsKey(i) || p.pace.containsKey(i);
    final ink = on ? c.colors.onPrimary : c.colors.onSurface;
    return Material(
      color: on ? c.colors.primary : c.colors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        hoverColor: on ? c.colors.primary : null,
        onTap: () => toBeat(i),
        child: Stack(
          children: [
            Container(
              height: c.touch ? 40 : 34,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    many ? '${i + 1} ${c.tr(name)}' : c.tr(name),
                    style: TextStyle(fontWeight: FontWeight.w600, color: ink),
                  ),
                ],
              ),
            ),
            // Changed by hand. The mark takes no room, so nothing moves.
            if (touched)
              Positioned(
                top: 5,
                right: 5,
                child: CircleAvatar(
                  radius: 2.5,
                  backgroundColor: on ? ink : c.colors.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget tag(BuildContext c, String text, bool on, {bool more = false}) =>
      Container(
        height: c.touch ? 38 : 32,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: on ? c.colors.primaryContainer : null,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: on ? c.colors.primary : c.colors.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: on ? c.colors.onPrimaryContainer : null,
                ),
              ),
            ),
            if (more) ...[
              const SizedBox(width: 5),
              const Icon(I.chevronDown, size: 13),
            ],
          ],
        ),
      );

  Future<void> sheet() async {
    pause();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.colors.surface,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (d) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .62,
        child: chooser(context, then: () => Navigator.pop(d)),
      ),
    );
    if (mounted) setState(() => adding = swapping = false);
  }

  Widget panel(BuildContext c) {
    final choosing = wide && (adding || swapping) || routine.parts.isEmpty;
    return Material(
      color: c.colors.surface,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 150),
        child: KeyedSubtree(
          key: ValueKey((choosing, detail, quiz)),
          // The settings would give the answer away.
          child: quiz
              ? asked != null && !low
                    ? Align(alignment: Alignment.topCenter, child: question(c))
                    : watching(c)
              : detail && part != null
              ? byHand(c)
              : choosing
              ? chooser(c)
              : inspector(c),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Shortcut(
    node: keys,
    bindings: {
      const SingleActivator(LogicalKeyboardKey.space): playing ? pause : play,
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
          detail ? toBeat(math.max(0, beat - 1)) : select(index - 1),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
          detail ? toBeat(beat + 1) : select(index + 1),
      const SingleActivator(LogicalKeyboardKey.comma): () => seek(now - 1 / 30),
      const SingleActivator(LogicalKeyboardKey.period): () =>
          seek(now + 1 / 30),
      if (drawing) const SingleActivator(LogicalKeyboardKey.enter): finish,
      if (!detail && part != null)
        for (final key in [
          LogicalKeyboardKey.delete,
          LogicalKeyboardKey.backspace,
        ])
          SingleActivator(key): () =>
              knot != null && part!.way.length > 1 ? dropPoint() : remove(),
      if (detail || swapping || adding || drawing || foot != null)
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (detail) return closeDetail();
          finish();
          setState(() {
            adding = swapping = false;
            foot = knot = null;
          });
        },
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
          restore(history, future),
      const SingleActivator(
        LogicalKeyboardKey.keyZ,
        control: true,
        shift: true,
      ): () =>
          restore(future, history),
      const SingleActivator(LogicalKeyboardKey.keyY, control: true): () =>
          restore(future, history),
    },
    child: PopScope(
      canPop: !detail,
      onPopInvokedWithResult: (done, _) {
        done ? flush() : closeDetail();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          child: Column(
            children: [
              header(c),
              const Divider(),
              Expanded(child: LayoutBuilder(builder: body)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget body(BuildContext c, BoxConstraints box) {
    wide = box.maxWidth >= 820 && box.maxHeight > 430;
    low = box.maxHeight < 470 && box.maxWidth > 560;
    final below = [
      transport(c),
      if (motion.troubles.isNotEmpty) trouble(c),
      sequence(c),
    ];
    if (low) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
        child: Row(
          children: [
            Expanded(child: lens(c)),
            SizedBox(
              width: box.maxWidth * .44,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                children: [
                  ...below,
                  gap,
                  SizedBox(height: 420, child: panel(c)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final main = Column(
      children: [
        Expanded(child: lens(c)),
        const SizedBox(height: 4),
        ...below,
      ],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 14 : 8, 8, wide ? 14 : 8, 8),
      child: wide
          ? Row(
              children: [
                Expanded(child: main),
                const SizedBox(width: 14),
                SizedBox(width: 326, child: panel(c)),
              ],
            )
          : Column(
              children: [
                Expanded(child: main),
                const SizedBox(height: 6),
                SizedBox(
                  height: math.min(
                    box.maxHeight * (detail ? .4 : .28),
                    math.max(120, box.maxHeight - 340),
                  ),
                  child: panel(c),
                ),
              ],
            ),
    );
  }
}

/// Where each slide ends, for those that lead somewhere.
List<(int, Offset)> _ends(Motion m) {
  final list = <(int, Offset)>[];
  var last = m.root(0);
  for (int i = 0; i < m.routine.parts.length; i++) {
    final c = m.clip(i);
    if (c == null || c.take.shoots) continue;
    final p = m.root(c.end - .001);
    if ((p - last).distance < .4) continue;
    list.add((i, last = p));
  }
  return list;
}

/// Where the number of each slide goes. Close up it steps ahead of the shoes it
/// would cover, and numbers that would share a place stand side by side.
List<(int, Offset)> _badges(Sight s, Motion m) {
  final placed = <(int, Offset)>[];
  for (final (i, p) in _ends(m)) {
    final way = m.course(m.clip(i)!.end - .001), metre = s.metre(p);
    var at = metre < s.area.shortestSide * .16 ? p : p + ahead(way) * .5;
    final aside = ahead(way + math.pi / 2) * (27 / metre);
    bool free(Offset q) {
      final a = s.spot(q);
      return a == null ||
          placed.every((b) {
            final other = s.spot(b.$2);
            return other == null || (other - a).distance > 25;
          });
    }

    for (final k in const [0, 1, -1, 2, -2]) {
      if (!free(at + aside * (k + .0))) continue;
      at += aside * (k + .0);
      break;
    }
    placed.add((i, at));
  }
  return placed;
}

/// Everything that is drawn on the floor of the 3D view: the start, the way,
/// the end of each slide and where the shoes of the selected one land.
class _Marks extends CustomPainter {
  final Courtside court;
  final Animation<double> clock;
  final int selected;
  final Language language;
  final bool live, touch;
  final List<Offset>? ink;
  final int? knot, foot;
  _Marks(
    this.court,
    this.clock,
    this.selected,
    this.language, {
    required this.live,
    required this.touch,
    this.ink,
    this.knot,
    this.foot,
  }) : super(repaint: clock);

  void text(Canvas c, Offset at, String s, double size, [Color color = white]) {
    final t = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: color,
          fontFamily: 'Figtree',
          fontSize: size,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    t.paint(c, at - Offset(t.width / 2, t.height / 2));
    t.dispose();
  }

  @override
  void paint(Canvas c, Size size) {
    final m = court.motion, now = clock.value * m.total;
    if (m.routine.parts.isEmpty && !live && ink == null) return;
    final s = court.sight(now, size);
    c.save();
    c.clipRect(Offset.zero & size);
    c.saveLayer(Offset.zero & size, Paint());
    if (ink case final line?) {
      final path = Path()
        ..addPolygon([for (final p in line) ?s.spot(p)], false);
      for (final (wide, color) in [(9.0, navy), (5.0, white)]) {
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = wide
            ..color = color.withValues(alpha: .85),
        );
      }
    }
    // The way, slide by slide. A thin dark edge keeps it readable on wood.
    final still = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final on in [false, true]) {
      for (final part in m.clips) {
        final mine = part.index == selected;
        if (mine != on || m.routine.parts.isEmpty) continue;
        final path = Path();
        var pen = false;
        for (double t = part.start; ; t += .05) {
          final p = s.spot(m.root(math.min(t, part.end)));
          if (p == null) {
            pen = false;
          } else {
            pen ? path.lineTo(p.dx, p.dy) : path.moveTo(p.dx, p.dy);
            pen = true;
          }
          if (t >= part.end) break;
        }
        final width = on ? 4.5 : 3.0;
        c.drawPath(
          path,
          still
            ..strokeWidth = width + 2.6
            ..color = const Color(0x8a142820),
        );
        c.drawPath(
          path,
          still
            ..strokeWidth = width
            ..color = on ? mint : white.withValues(alpha: .8),
        );
      }
    }
    if (live) shoesOn(c, s, m);
    // The start.
    final start = s.spot(m.root(0));
    if (start != null) {
      final h = m.course(0);
      final tip = s.spot(m.root(0) + ahead(h) * .75);
      if (tip != null && (tip - start).distance > 4) {
        final d = (tip - start) / (tip - start).distance;
        final r = Offset(-d.dy, d.dx);
        c.drawPath(
          Path()..addPolygon([
            start + d * 23,
            start + d * 12 + r * 7,
            start + d * 12 - r * 7,
          ], true),
          fill(white),
        );
      }
      c.drawCircle(start, 9.5, fill(const Color(0x8a142820)));
      c.drawCircle(start, 8.4, fill(white));
      c.drawCircle(start, 5, fill(pine));
    }
    // The ends of the slides, with their numbers.
    for (final (i, p) in _badges(s, m)) {
      final at = s.spot(p);
      if (at == null) continue;
      final on = i == selected, r = on ? 11.5 : 9.5;
      c.drawCircle(at, r + 1.6, fill(on ? white : const Color(0x8a142820)));
      c.drawCircle(at, r, fill(on ? pine : const Color(0xf0fafcfa)));
      text(c, at, '${i + 1}', on ? 12.5 : 11, on ? white : navy);
    }
    final part = selected < m.routine.parts.length
        ? m.routine.parts[selected]
        : null;
    if (live && part != null) {
      for (final (i, p) in part.way.indexed) {
        final at = s.spot(p);
        if (at == null || i == part.way.length - 1 && i != knot) continue;
        if (i == knot)
          c.drawCircle(
            at,
            16,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4
              ..color = white,
          );
        if (i == part.way.length - 1) continue;
        c.drawCircle(at, 7.6, fill(const Color(0x8a142820)));
        c.drawCircle(at, 6.6, fill(white));
        c.drawCircle(at, 4, fill(pine));
      }
    }
    // The player stands in front of the floor: cut the body out.
    body(c, s, m, now);
    c.restore();
    c.restore();
  }

  void shoesOn(Canvas c, Sight s, Motion m) {
    final list = m.prints(selected);
    if (list.isEmpty) return;
    for (final (n, f) in list.indexed) {
      final k = s.metre(f.spot);
      if (k < 20) continue;
      final path = Path(), a = ahead(f.angle), r = ahead(f.angle + math.pi / 2);
      var whole = true;
      for (int j = 0; j < 28; j++) {
        final w = j * math.pi / 14;
        final p = s.spot(
          f.spot +
              a * (.158 * math.cos(w)) +
              r *
                  (.07 *
                      math.sin(w) *
                      (1 +
                          .15 * math.cos(w) -
                          .18 *
                              math.exp(
                                -math.pow((math.cos(w) + .26) / .29, 2),
                              ))),
        );
        if (p == null) {
          whole = false;
          break;
        }
        j == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      if (!whole) continue;
      path.close();
      final on = f.order == foot, color = f.side == 0 ? leftColor : rightColor;
      c.drawPath(path, fill(color.withValues(alpha: on ? 1 : .86)));
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = on ? 3 : (k * .03).clamp(.7, 1.9)
          ..color = white,
      );
      final at = s.spot(f.spot)!;
      if (k > 62) text(c, at, '${n + 1}', (k * .1).clamp(9, 17));
      if (on) {
        final toe = s.spot(f.spot + a * .34);
        if (toe == null) continue;
        c.drawLine(
          s.spot(f.spot + a * .17) ?? at,
          toe,
          Paint()
            ..color = white
            ..strokeWidth = 2,
        );
        c.drawCircle(toe, 7.5, fill(white));
        c.drawCircle(toe, 5.2, fill(color));
      }
    }
  }

  void body(Canvas c, Sight s, Motion m, double t) {
    final frame = m.sample(t), p = frame.players.first;
    void limb(Vector3 a, Vector3 b, double r) {
      if (s.depth(a) < .2 || s.depth(b) < .2) return;
      c.drawLine(
        s.show(a),
        s.show(b),
        Paint()
          ..blendMode = BlendMode.clear
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2 * r * s.scale / s.depth((a + b) * .5),
      );
    }

    for (int i = 0; i < 2; i++) {
      limb(p.hip[i], p.knee[i], .085);
      limb(p.knee[i], p.foot[i].ankle, .06);
      final f = p.foot[i], w = frontOf(f.yaw) * .1;
      limb(
        f.sole - w + Vector3(0, .05, 0),
        f.sole + w + Vector3(0, .05, 0),
        .055,
      );
      limb(p.shoulder[i], p.elbow[i], .052);
      limb(p.elbow[i], p.hand[i], .045);
    }
    limb(p.hips, p.neck, .17);
    limb(p.shoulder[0], p.shoulder[1], .07);
    limb(p.neck + p.spine * .12, p.neck + p.spine * .22, .115);
    if (frame.ball case final b?) limb(b, b + Vector3(0, .001, 0), .121);
  }

  @override
  bool shouldRepaint(_Marks old) => true;
}

/// The dots a coach can drag, on top of the player.
class _Handles extends CustomPainter {
  final Courtside court;
  final double time;
  final Map<String, Vector3> spots;
  final String? selected;
  final String name;
  final Set<String> changed;
  _Handles(
    this.court,
    this.time,
    this.spots,
    this.selected,
    this.name,
    this.changed,
  );
  @override
  void paint(Canvas c, Size size) {
    for (final MapEntry(key: name, value: p) in spots.entries) {
      final at = court.project(p, time, size), on = name == selected;
      final color = name == 'ball' || name == 'bounce'
          ? const Color(0xffd86a2b)
          : name.endsWith('0')
          ? leftColor
          : name.endsWith('1')
          ? rightColor
          : pine;
      final r = on ? 8.0 : 5.5;
      if (on)
        c.drawCircle(
          at,
          15,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = white,
        );
      c.drawCircle(at, r + 2, fill(const Color(0x66142820)));
      c.drawCircle(at, r + 1.4, fill(white));
      c.drawCircle(at, r, fill(color));
      if (changed.contains(name)) c.drawCircle(at, 2, fill(white));
    }
    final spot = spots[selected];
    if (spot == null) return;
    final at = court.project(spot, time, size);
    final text = TextPainter(
      text: TextSpan(
        text: name,
        style: const TextStyle(
          color: white,
          fontFamily: 'Figtree',
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final right = at.dx + 24 + text.width + 18 < size.width;
    final box = Rect.fromLTWH(
      right ? at.dx + 22 : at.dx - 22 - text.width - 16,
      (at.dy - 12).clamp(4, size.height - 28),
      text.width + 16,
      24,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(8)),
      fill(const Color(0xe619302e)),
    );
    text.paint(c, box.topLeft + Offset(8, 12 - text.height / 2));
    text.dispose();
  }

  @override
  bool shouldRepaint(_Handles old) => true;
}

/// Asks for one line of text or one number.
Future<String?> _askName(
  BuildContext c,
  String title,
  String text, {
  String? unit,
}) {
  final field = TextEditingController(text: text)
    ..selection = TextSelection(baseOffset: 0, extentOffset: text.length);
  return showDialog<String>(
    context: c,
    builder: (d) {
      void done() {
        final v = field.text.trim();
        if (v.isNotEmpty) Navigator.pop(d, v);
      }

      return AlertDialog(
        title: heading(d.tr(title), 20),
        content: SizedBox(
          width: 320,
          child: TextField(
            controller: field,
            autofocus: true,
            keyboardType: unit == null
                ? null
                : const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
            decoration: InputDecoration(suffixText: unit),
            onSubmitted: (_) => done(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(d.tr('Cancel')),
          ),
          FilledButton(onPressed: done, child: Text(d.tr('Save'))),
        ],
      );
    },
  );
}
