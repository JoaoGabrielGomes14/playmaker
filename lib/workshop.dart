part of 'main.dart';

const _left = Color(0xff087c76), _rightHand = Color(0xffc65929);

/// Opens a movement that came from a file.
Future<Routine?> _receiveRoutine(
  BuildContext context,
  Library lib,
  String text,
) async {
  final r = Routine.decode(text);
  if (lib.hasRoutine(r)) {
    final replace = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: heading(d.tr('Update this movement?'), 20),
        content: Text(
          d.tr(
            '“{0}” is already on this device. Updating replaces it with the version you just opened.',
            r.name,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(d.tr('Cancel')),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(d.tr('Keep both')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(d.tr('Update')),
          ),
        ],
      ),
    );
    if (!context.mounted || replace == null) return null;
    if (!replace) r.id = uid();
  }
  lib.saveRoutine(r);
  return r;
}

/// Ready-made movements and the coach's own, as a section of the library.
class Handling extends StatefulWidget {
  final Library library;
  final String query;
  final Widget? title;
  const Handling(this.library, {this.query = '', this.title, super.key});
  @override
  State<Handling> createState() => _Handling();
}

class _Handling extends State<Handling> {
  Library get lib => widget.library;
  late List<Routine> ready;
  late List<Routine> mine = lib.readRoutines();
  final paths = <Routine, Motion>{};
  String filter = 'All';
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ready = [
      for (final r in starters())
        r
          ..name = context.tr(r.name)
          ..note = context.tr(r.note),
    ];
  }

  Future<void> open(Routine r, bool edit) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => Workshop(lib, r, editable: edit)),
    );
    if (mounted)
      setState(() {
        paths.clear();
        mine = lib.readRoutines();
      });
  }

  void keep(Routine r) {
    try {
      lib.saveRoutine(r);
    } catch (_) {
      return context.message('Could not save. Check available storage.');
    }
    open(r, true);
  }

  // Building starts right away. A name can wait.
  void create() {
    final base = context.tr('New movement');
    final names = {for (final r in lib.readRoutines()) r.name};
    var name = base;
    for (int i = 2; names.contains(name); i++) {
      name = '$base $i';
    }
    keep(Routine(name, []));
  }

  Widget card(Routine r, bool own) {
    final c = context;
    final names = [
      for (final p in r.parts) p.name.isEmpty ? c.tr(p.kind.name) : p.name,
    ];
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => open(r, own),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ColoredBox(
                    color: c.colors.surfaceContainerHigh,
                    child: SizedBox.expand(
                      child: CustomPaint(
                        painter: PathMap(paths[r] ??= Motion(r), c.dark),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 54,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              r.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 1),
                            quiet(
                              c,
                              names.isEmpty
                                  ? c.tr('No moves yet')
                                  : names.join('  ·  '),
                            ),
                          ],
                        ),
                      ),
                      choiceMenu(
                        'Movement options',
                        I.ellipsis,
                        {
                          own ? 'Duplicate' : 'Copy & edit': I.copy,
                          if (own) 'Rename': I.pencil,
                          if (own) 'Delete': I.trash2,
                        },
                        (action) async {
                          if (action == 'Rename') {
                            final data = await _writeMove(
                              c,
                              'Rename movement',
                              r.name,
                              r.note,
                            );
                            if (data == null || !mounted) return;
                            setState(() {
                              if (data.$1.isNotEmpty) r.name = data.$1;
                              r.note = data.$2;
                            });
                            lib.saveRoutine(r);
                          } else if (action != 'Delete') {
                            keep(r.copy()..name = '${r.name} ${c.tr('copy')}');
                          } else if (await confirm(
                                c,
                                'Delete movement?',
                                c.tr('Remove “{0}” from this device?', r.name),
                              ) &&
                              mounted) {
                            lib.deleteRoutine(r);
                            setState(() => mine.remove(r));
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final data = [
      if (filter != 'Ready-made') ...mine,
      if (filter != 'My movements') ...ready,
    ].where((r) => r.name.toLowerCase().contains(widget.query)).toList();
    final searching = widget.query.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.title case final title?) ...[
          Row(
            children: [
              Flexible(child: title),
              gap,
              quiet(c, '${data.length}'),
            ],
          ),
          const SizedBox(height: 10),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: steps(
            c,
            const ['All', 'My movements', 'Ready-made'],
            filter,
            (s) => setState(() => filter = s),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: data.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        searching ? I.search : I.hand,
                        size: 30,
                        color: c.colors.outline,
                      ),
                      gap,
                      heading(
                        c.tr(
                          searching
                              ? 'No matching movements'
                              : 'No movements of your own yet',
                        ),
                        19,
                      ),
                      const SizedBox(height: 4),
                      quiet(
                        c,
                        c.tr(
                          searching
                              ? 'Try another name'
                              : 'New movement starts one, or copy a ready-made one',
                        ),
                      ),
                    ],
                  ),
                )
              : LayoutBuilder(
                  builder: (_, box) => GridView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: math.max(1, (box.maxWidth / 320).round()),
                      mainAxisExtent: 236,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 16,
                    ),
                    itemCount: data.length,
                    itemBuilder: (_, i) =>
                        card(data[i], mine.contains(data[i])),
                  ),
                ),
        ),
      ],
    );
  }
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
    final teal = dark ? const Color(0xff27aba2) : _left;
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
          ..color = (part.sign > 0 ? _rightHand : teal).withValues(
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
        part.sign * (part.take.switches ? -1 : 1) > 0 ? _rightHand : teal,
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
  _Glyph(this.motion, this.ink);
  static final _known = <String, Motion>{};
  factory _Glyph.of(Part p, Color ink) =>
      _Glyph(_known[jsonEncode(p)] ??= Motion(Routine('-', [p.copy()])), ink);
  @override
  void paint(Canvas c, Size size) {
    final m = motion, clip = m.clips.where((c) => !c.link).first;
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
            s == 0 ? _left : _rightHand,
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
  bool shouldRepaint(_Glyph old) => old.motion != motion || old.ink != ink;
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

class Workshop extends StatefulWidget {
  final Library library;
  final Routine routine;
  final bool editable;
  const Workshop(
    this.library,
    this.routine, {
    super.key,
    this.editable = false,
  });
  @override
  State<Workshop> createState() => _Workshop();
}

class _Workshop extends State<Workshop>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final clock = AnimationController(vsync: this)..addListener(advance);
  Routine get routine => widget.routine;
  Orbit get orbit => routine.view;
  late final court = Courtside(routine, dark: context.dark);
  Motion get motion => court.motion;
  final keys = FocusNode(debugLabel: 'ball handling');
  final strip = ScrollController();
  final history = <(String, int)>[], future = <(String, int)>[];
  late List<Part> saved = widget.library.readParts();
  Timer? saving;
  DateTime dragged = DateTime(0);
  bool ready = false, failed = false, playing = false, editing = false;

  /// Editing by hand, a replacement being chosen, and the map being open.
  bool detail = false, swapping = false;
  late bool map = MediaQuery.sizeOf(context).shortestSide > 560;
  int index = 0, beat = 0;
  String? grip;
  // How far the camera was before the close look.
  double? far;
  Size lensSize = const Size(16, 9);
  double scaleStart = 1;
  bool holding = false;
  Part? get part => index < routine.parts.length ? routine.parts[index] : null;
  double get now => clock.value * motion.total;

  /// Whether the player stands exactly at the selected key moment.
  bool get posed {
    final list = motion.beats(index);
    return detail &&
        !playing &&
        beat < list.length &&
        (list[beat].$1 - now).abs() < .012;
  }

  @override
  void initState() {
    super.initState();
    editing = widget.editable;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await court.prepare(live: true);
        if (!mounted) return court.dispose();
        setState(() => ready = true);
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
    WidgetsBinding.instance.removeObserver(this);
    flush();
    keys.dispose();
    clock.dispose();
    strip.dispose();
    if (ready) court.dispose();
    super.dispose();
  }

  void advance() {
    if (!mounted) return;
    final i = motion.at(now);
    if (playing && i != index) {
      setState(() => index = i);
      track();
    }
    if (playing && clock.value >= 1) {
      if (orbit.loop) {
        clock.value = 0;
        play();
      } else {
        setState(() => playing = false);
      }
    }
  }

  void track() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !strip.hasClients) return;
    strip.animateTo(
      (index * 132.0 - strip.position.viewportDimension * .35).clamp(
        0,
        strip.position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 170),
      curve: Curves.easeOut,
    );
  });

  void play() {
    if (detail) {
      // By hand, only the move itself plays, over and over in context.
      final c = motion.clip(index);
      if (c != null && (now < c.start - .01 || now >= c.end - .02))
        clock.value = c.start / motion.total;
    } else if (clock.value >= 1) {
      clock.value = 0;
    }
    final end = detail
        ? (motion.clip(index)?.end ?? motion.total) / motion.total
        : 1.0;
    setState(() => playing = true);
    clock
        .animateTo(
          end,
          duration: Duration(
            microseconds:
                ((end - clock.value) * motion.total * 1e6 / orbit.speed)
                    .round(),
          ),
        )
        .whenComplete(() {
          if (mounted && playing && clock.value >= end - 1e-6 && detail)
            setState(() => playing = false);
        });
  }

  void pause() {
    clock.stop();
    setState(() => playing = false);
  }

  void seek(double seconds) {
    clock.stop();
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
    });
    track();
  }

  void changeView(VoidCallback update) {
    setState(update);
    if (widget.editable) later();
  }

  void later() {
    saving?.cancel();
    saving = Timer(const Duration(milliseconds: 400), save);
  }

  void flush() {
    if (saving?.isActive ?? false) save();
  }

  void save() {
    saving?.cancel();
    if (!widget.editable) return;
    try {
      widget.library.saveRoutine(routine);
    } catch (_) {
      if (mounted) context.message('Could not save this movement.');
    }
  }

  /// Every edit goes through here: one step of undo, one new solution.
  void change(VoidCallback update, {bool drag = false}) {
    clock.stop();
    final time = DateTime.now();
    final same = drag && time.difference(dragged).inMilliseconds < 700;
    if (!same) {
      history.add((jsonEncode(routine), index));
      if (history.length > 80) history.removeAt(0);
    }
    future.clear();
    dragged = drag ? time : DateTime(0);
    final at = now;
    setState(() {
      playing = false;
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
    if (from.isEmpty || !editing) return;
    to.add((jsonEncode(routine), index));
    final (data, i) = from.removeLast();
    clock.stop();
    dragged = DateTime(0);
    final at = now;
    setState(() {
      playing = false;
      routine.restore(Routine.decode(data));
      index = i;
      settle(at);
    });
    save();
    track();
  }

  void add(Part p) {
    final fresh = p.copy();
    if (swapping && part != null) {
      change(() {
        final hand = part!.set['hand'];
        if (hand != null && fresh.kind.option('hand') != null)
          fresh.set['hand'] = hand;
        routine.parts[index] = fresh;
        swapping = false;
      });
    } else {
      change(() => index = routine.insert(index, fresh));
    }
    select(index);
  }

  void remove(int i) => change(() {
    routine.parts.removeAt(i);
    if (index >= i) index = math.max(0, index - 1);
    detail = false;
  });

  void move(int from, int to) => change(() {
    final p = routine.parts.removeAt(from);
    routine.parts.insert(to, p);
    index = to;
  });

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
        routine.start = null;
        if (out()) {
          for (final p in routine.parts) {
            p.set.remove('turn');
          }
        }
        // Still too long for the floor: the longest moves become shorter.
        for (int k = 0; k < 12 && out(); k++) {
          for (final p in routine.parts) {
            final o = p.kind.option('distance'), c = p.set['distance'];
            if (o == null || !p.kind.travels(p)) continue;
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
        routine.start = null;
    }
  });

  void openDetail() {
    final list = motion.beats(index);
    if (list.isEmpty) return;
    pause();
    setState(() {
      detail = true;
      swapping = false;
      // Close enough to take hold of a foot or a hand.
      far = orbit.zoom;
      orbit.zoom = math.max(orbit.zoom, 1.3);
      // Start where the move happens, not at its first touch.
      final bounce = list.indexWhere((b) => b.$2 == 'Bounce');
      beat = math.max(0, bounce);
      grip = null;
    });
    seek(list[beat].$1);
  }

  void closeDetail() => setState(() {
    detail = false;
    grip = null;
    if (far case final z?) orbit.zoom = z;
    far = null;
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
    final d = motion.local(
      court.drag(at, by, now, lensSize, floor: floor),
      now,
      s,
    );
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
        final asked = court.drag(at, by, now, lensSize);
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

  // Dragging the end of a move on the map sets its distance and direction.
  void reach(int i, Offset to) => change(() {
    pin();
    final p = routine.parts[i], far = p.kind.option('distance')!;
    final way = p.kind.option('turn');
    for (int pass = 0; pass < 4; pass++) {
      final m = Motion(routine), c = m.clip(i);
      if (c == null) return;
      final from = m.root(c.start), end = m.root(c.end - .001);
      final a = end - from, b = to - from;
      final back = p.skill == 'retreat';
      final length = (p.set['distance'] ?? c.take.distance.abs());
      Routine.tune(
        p,
        'distance',
        (length + b.distance - a.distance).clamp(far.low, far.high),
      );
      if (way != null && b.distance > .3 && a.distance > .1) {
        final off = wrap(b.direction - a.direction) / degree * c.sign;
        final now = p.set['turn'] ?? c.take.turn;
        p.set['turn'] = (now + off * (back ? .6 : 1)).clamp(way.low, way.high);
      }
    }
  }, drag: true);
  void pin() {
    if (routine.start != null) return;
    routine
      ..start = motion.begin
      ..facing = wrap(motion.heading) / degree;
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
      context.message('Saved under My moves.');
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  Future<void> send() async {
    pause();
    flush();
    final answer = await _ask(context, routine.name, const [
      (
        'mp4',
        I.clapperboard,
        'Share animation',
        'A video anyone can watch, in chat or on a computer',
      ),
      (
        'file',
        I.fileInput,
        'Share movement',
        'A Playmaker file that another device can open and edit',
      ),
    ]);
    if (!mounted || answer == null) return;
    if (answer == 'file') {
      try {
        final path = await widget.library.exportText(
          routine.name,
          jsonEncode(routine),
        );
        if (mounted && path != null) context.message('Saved to $path');
      } catch (_) {
        if (mounted) context.message('Could not share this movement.');
      }
      return;
    }
    if (!ready) return context.message('The 3D view is not ready.');
    final settings = await showDialog<(Orbit, double)>(
      context: context,
      builder: (_) => FootworkExport(
        (canvas, size, at, ratio, view) =>
            court.paint(canvas, size, at * motion.total, ratio, preview: view),
        motion.total,
        court.recordingView(lensSize),
        clock.value,
        orbit.speed,
        guides: false,
        cameras: const ['Front', 'Side', 'Behind', 'Above', 'Feet', 'Hands'],
      ),
    );
    if (!mounted || settings == null) return;
    final film = routine.copy();
    await shareFilm(
      context,
      widget.library,
      routine.name,
      () => Courtside(film, view: settings.$1, speed: settings.$2),
    );
  }

  void duplicate() {
    final copy = routine.copy()..name = '${routine.name} ${context.tr('copy')}';
    widget.library.saveRoutine(copy);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => Workshop(widget.library, copy, editable: true),
      ),
    );
  }

  // --- What is on the screen ------------------------------------------------

  Widget header(BuildContext c) {
    final own = widget.editable, narrow = MediaQuery.sizeOf(c).width < 780;
    final title = heading(routine.name, narrow ? 16 : 20);
    void turn(String mode) => setState(() {
      editing = mode == 'Edit';
      detail = swapping = false;
    });
    return Material(
      color: c.colors.surfaceContainer,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: narrow ? 2 : 12, vertical: 5),
        child: Row(
          children: [
            icon(I.arrowLeft, 'Ball Handling', () => Navigator.maybePop(c)),
            Expanded(
              child: own
                  ? InkWell(
                      onTap: rename,
                      child: Row(
                        children: [
                          Flexible(child: title),
                          gap,
                          if (!narrow) const Icon(I.pencil, size: 16),
                        ],
                      ),
                    )
                  : title,
            ),
            if (editing) ...[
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
            ],
            if (own && narrow)
              TextButton(
                onPressed: () => turn(editing ? 'Watch' : 'Edit'),
                child: Text(c.tr(editing ? 'Watch' : 'Edit')),
              )
            else if (own) ...[
              gap,
              steps(
                c,
                const ['Watch', 'Edit'],
                editing ? 'Edit' : 'Watch',
                turn,
              ),
              gap,
            ] else
              TextButton.icon(
                onPressed: duplicate,
                icon: const Icon(I.copy, size: 16),
                label: Text(c.tr('Copy & edit')),
              ),
            if (!narrow) ...[
              if (!own) gap,
              OutlinedButton.icon(
                onPressed: send,
                icon: const Icon(I.share2, size: 16),
                label: Text(c.tr('Share')),
              ),
            ] else if (own)
              choiceMenu('More', I.ellipsis, const {
                'Rename movement': I.pencil,
                'Share': I.share2,
              }, (v) => v == 'Share' ? send() : rename())
            else
              icon(I.share2, 'Share', send),
          ],
        ),
      ),
    );
  }

  Widget cameras(BuildContext c) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (final (name, glyph) in [
          ('Front', I.user),
          ('Side', I.moveRight),
          ('Behind', I.rotateCw),
          ('Above', I.scan),
          ('Feet', I.footprints),
          ('Hands', I.hand),
        ])
          TextButton.icon(
            icon: Icon(glyph, size: 15),
            onPressed: () => changeView(() => orbit.preset(name)),
            label: Text(c.tr(name)),
          ),
        icon(
          I.zoomOut,
          'Zoom out',
          () => changeView(() => orbit.zoom = math.max(.65, orbit.zoom / 1.16)),
        ),
        icon(
          I.zoomIn,
          'Zoom in',
          () => changeView(() => orbit.zoom = math.min(3.6, orbit.zoom * 1.16)),
        ),
      ],
    ),
  );

  Widget lens(BuildContext c, {bool small = false}) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: ColoredBox(
      color: c.colors.surfaceContainerHigh,
      child: LayoutBuilder(
        builder: (_, box) {
          lensSize = box.biggest;
          return Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                onPointerSignal: (e) {
                  if (e is PointerScrollEvent)
                    changeView(
                      () => orbit.zoom =
                          (orbit.zoom * math.exp(-e.scrollDelta.dy * .0019))
                              .clamp(.65, 3.6),
                    );
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onTapUp: posed
                      ? (d) => setState(() => grip = hit(d.localPosition))
                      : null,
                  onScaleStart: (d) {
                    scaleStart = orbit.zoom;
                    holding = false;
                    if (!posed || d.pointerCount > 1) return;
                    if (hit(d.localFocalPoint) case final g?) {
                      setState(() {
                        grip = g;
                        holding = true;
                      });
                    }
                  },
                  onScaleEnd: (_) {
                    holding = false;
                    if (widget.editable) save();
                  },
                  onScaleUpdate: (d) {
                    if (holding) return pull(d.focalPointDelta);
                    setState(() {
                      orbit.angle -= d.focalPointDelta.dx * .012;
                      orbit.tilt = (orbit.tilt + d.focalPointDelta.dy * .009)
                          .clamp(.06, 1.55);
                      orbit.zoom = (scaleStart * d.scale).clamp(.65, 3.6);
                    });
                  },
                  child: ready
                      ? RepaintBoundary(
                          child: CustomPaint(
                            painter: _CourtLens(
                              court,
                              clock,
                              math.min(2, MediaQuery.devicePixelRatioOf(c)),
                            ),
                            foregroundPainter: posed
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
                                : null,
                          ),
                        )
                      : Center(
                          child: failed
                              ? label('This device cannot show 3D')
                              : const CircularProgressIndicator(),
                        ),
                ),
              ),
              if (ready && routine.parts.isEmpty)
                Align(
                  alignment: const Alignment(0, .9),
                  child: note(
                    c,
                    I.plus,
                    'Choose a first move. Each one follows on from the last.',
                  ),
                ),
              if (ready && detail && !playing && (grip == null || !posed))
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: note(
                      c,
                      posed ? I.move : I.pencil,
                      posed
                          ? 'Drag a dot to change the pose'
                          : 'Choose a key moment to change it.',
                    ),
                  ),
                ),
              if (ready &&
                  !detail &&
                  !small &&
                  !mapBeside &&
                  routine.parts.isNotEmpty)
                Positioned(left: 10, bottom: 10, child: pathCard(c)),
            ],
          );
        },
      ),
    ),
  );

  Widget note(BuildContext c, IconData glyph, String text) => IgnorePointer(
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: c.colors.surface.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.colors.outlineVariant),
      ),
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
        ],
      ),
    ),
  );

  /// The path from above, small in a corner. Its dots can be dragged.
  Widget pathCard(BuildContext c, {Size? full}) {
    final size = full ?? const Size(148, 116);
    final map = this.map || full != null;
    final top = full != null
        ? Padding(
            padding: const EdgeInsets.only(left: 16),
            child: SizedBox(
              height: 42,
              child: Align(
                alignment: Alignment.centerLeft,
                child: label('Path'),
              ),
            ),
          )
        : TextButton.icon(
            onPressed: () => setState(() => this.map = !map),
            icon: Icon(map ? I.chevronDown : I.route, size: 15),
            label: Text(c.tr('Path')),
          );
    return Container(
      decoration: BoxDecoration(
        color: c.colors.surface.withValues(alpha: full == null ? .95 : 1),
        borderRadius: BorderRadius.circular(full == null ? 12 : 16),
        border: full == null
            ? Border.all(color: c.colors.outlineVariant)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: map ? size.width : null,
            child: Row(
              mainAxisSize: map ? MainAxisSize.max : MainAxisSize.min,
              children: [
                top,
                if (map) const Spacer(),
                if (map && editing && routine.start != null)
                  icon(
                    I.rotateCcw,
                    'Place the path automatically',
                    () => change(() => routine.start = null),
                  ),
              ],
            ),
          ),
          if (map)
            _MapPad(
              size: size,
              motion: motion,
              selected: index,
              clock: clock,
              editable: editing,
              parts: routine.parts,
              pick: (i) => select(i),
              reach: reach,
              start: (p) => change(() {
                pin();
                routine.start = Offset(
                  p.dx.clamp(.5, 14.5),
                  p.dy.clamp(1.5, 26.5),
                );
              }, drag: true),
              face: (a) => change(() {
                pin();
                routine.facing = a / degree;
              }, drag: true),
              done: save,
            ),
        ],
      ),
    );
  }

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
    final moving = [
      icon(
        I.skipBack,
        detail ? 'Previous moment' : 'Previous move',
        () => detail ? toBeat(math.max(0, beat - 1)) : select(index - 1),
      ),
      IconButton.filled(
        style: IconButton.styleFrom(foregroundColor: c.colors.onPrimary),
        tooltip: c.tr(playing ? 'Pause' : 'Play'),
        onPressed: playing ? pause : play,
        icon: Icon(playing ? I.pause : I.play, size: 18),
      ),
      icon(
        I.skipForward,
        detail ? 'Next moment' : 'Next move',
        () => detail
            ? toBeat(math.min(list.length - 1, beat + 1))
            : select(index + 1),
      ),
    ];
    final options = [
      icon(I.chevronLeft, 'One frame back', () => seek(now - 1 / 30)),
      icon(I.chevronRight, 'One frame forward', () => seek(now + 1 / 30)),
      IconButton(
        tooltip: c.tr('Repeat'),
        isSelected: orbit.loop,
        style: IconButton.styleFrom(
          backgroundColor: orbit.loop ? c.colors.primaryContainer : null,
          foregroundColor: orbit.loop
              ? c.colors.primary
              : c.colors.onSurfaceVariant,
        ),
        onPressed: () => changeView(() => orbit.loop = !orbit.loop),
        icon: const Icon(I.repeat, size: 18),
      ),
      rates(orbit.speed, (v) {
        final going = playing;
        changeView(() => orbit.speed = v);
        if (going) play();
      }, speeds: viewSpeeds),
    ];
    return LayoutBuilder(
      builder: (_, box) => box.maxWidth < 520
          // On a phone the timeline gets the whole width.
          ? Column(
              children: [
                SizedBox(height: 34, child: line),
                Row(
                  children: [
                    // The smallest phones skip with the row of moves.
                    if (box.maxWidth < 340) moving[1] else ...moving,
                    const Spacer(),
                    if (box.maxWidth > 430) time,
                    ...options,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                ...moving,
                Expanded(child: line),
                time,
                ...options,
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
          if (editing)
            TextButton(onPressed: () => repair(t), child: Text(c.tr(t.fix))),
        ],
      ),
    );
  }

  /// The movement as a row of moves. Anything the app adds stands between.
  Widget sequence(BuildContext c, {VoidCallback? add}) {
    final parts = routine.parts;
    Widget card(int i) {
      final p = parts[i], on = i == index, clip = motion.clip(i);
      final link = motion.clips
          .where((k) => k.link && k.index == i && k.title != 'Slow down')
          .firstOrNull;
      final bad = motion.troubles.any((t) => t.index == i) || clip == null;
      final ink = on ? c.colors.onPrimary : c.colors.onSurface;
      final face = Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (link != null)
              Tooltip(
                message: c.tr('Added to connect the moves'),
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: quiet(c, '+ ${c.tr(link.title)}'),
                ),
              ),
            Material(
              color: on ? c.colors.primary : c.colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                  color: bad ? warm(c) : Colors.transparent,
                  width: 1.5,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                hoverColor: on ? c.colors.primary : null,
                onTap: () => select(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        p.name.isEmpty ? c.tr(p.kind.name) : p.name,
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.only(right: 5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: on
                                  ? Border.all(color: ink, width: .8)
                                  : null,
                              color: motion.hand(i) > 0 ? _rightHand : _left,
                            ),
                          ),
                          Text(
                            clip == null
                                ? '–'
                                : '${clip.take.seconds.toStringAsFixed(1)} s',
                            style: TextStyle(
                              fontSize: 12,
                              color: ink.withValues(alpha: .75),
                            ),
                          ),
                          if (p.edited) ...[
                            const SizedBox(width: 5),
                            Icon(
                              I.pencil,
                              size: 11,
                              color: ink.withValues(alpha: .75),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      final item = SizedBox(height: 50, child: face);
      if (!editing || detail)
        return KeyedSubtree(key: ObjectKey(p), child: item);
      return c.touch
          ? ReorderableDelayedDragStartListener(
              key: ObjectKey(p),
              index: i,
              child: item,
            )
          : ReorderableDragStartListener(
              key: ObjectKey(p),
              index: i,
              child: MouseRegion(cursor: SystemMouseCursors.grab, child: item),
            );
    }

    return SizedBox(
      height: 54,
      child: Row(
        children: [
          Expanded(
            child: parts.isEmpty
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: quiet(c, c.tr('Your moves will line up here')),
                  )
                : ReorderableListView.builder(
                    scrollController: strip,
                    scrollDirection: Axis.horizontal,
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    proxyDecorator: (child, _, _) => Material(
                      color: Colors.transparent,
                      elevation: 5,
                      shadowColor: const Color(0x55142820),
                      borderRadius: BorderRadius.circular(10),
                      child: child,
                    ),
                    onReorderItem: move,
                    itemCount: parts.length,
                    itemBuilder: (_, i) => card(i),
                  ),
          ),
          if (add != null) ...[
            gap,
            FilledButton.icon(
              onPressed: add,
              icon: const Icon(I.plus, size: 17),
              label: Text(c.tr('Add')),
            ),
          ],
        ],
      ),
    );
  }

  /// Every move, in groups. A tap adds it to the movement.
  Widget shelf(BuildContext c, {VoidCallback? then}) {
    final groups = <String, List<Part>>{
      if (saved.isNotEmpty) 'My moves': saved,
      for (final s in catalogue) s.group: [],
    };
    for (final s in catalogue) {
      groups[s.group]!.add(Part(s.id));
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(
        8,
        0,
        8,
        14 + MediaQuery.viewPaddingOf(c).bottom,
      ),
      children: [
        for (final MapEntry(key: name, value: list) in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
            child: label(name),
          ),
          for (final p in list)
            Tooltip(
              message: c.tr(p.kind.about),
              waitDuration: const Duration(milliseconds: 500),
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () {
                  add(p);
                  then?.call();
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 2, 4),
                  child: Row(
                    children: [
                      Container(
                        width: 50,
                        height: 44,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: c.colors.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: CustomPaint(
                          painter: _Glyph.of(p, c.colors.onSurface),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          p.name.isEmpty ? c.tr(p.kind.name) : p.name,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                      if (name == 'My moves')
                        icon(I.x, 'Remove from My moves', () {
                          setState(() => saved.remove(p));
                          widget.library.saveParts(saved);
                        }),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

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
      SizedBox(width: 104, child: label(name)),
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

  /// The selected move with its few simple settings.
  Widget inspector(BuildContext c) {
    final p = part;
    if (p == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          heading(c.tr('Build a movement'), 19),
          gap,
          for (final (n, text) in const [
            'Choose moves from the list. They connect on their own.',
            'Select a move to change its hand, speed or direction.',
            'Finish with a layup or a shot, then press Play.',
          ].indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${n + 1}',
                    style: TextStyle(
                      color: c.colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(child: Text(c.tr(text))),
                ],
              ),
            ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: heading(
                p.name.isEmpty ? c.tr(p.kind.name) : p.name,
                19,
                2,
              ),
            ),
            choiceMenu(
              'Move options',
              I.ellipsis,
              {
                'Replace': I.repeat2,
                'Duplicate': I.copy,
                'Save as my move': I.bookmarkPlus,
                if (p.edited || p.set.isNotEmpty) 'Reset move': I.rotateCcw,
                'Delete': I.trash2,
              },
              (v) {
                switch (v) {
                  case 'Replace':
                    setState(() => swapping = true);
                    if (!shelfVisible) sheet(c);
                  case 'Duplicate':
                    change(() => index = routine.insert(index, p.copy()));
                    select(index);
                  case 'Save as my move':
                    keepPart();
                  case 'Reset move':
                    change(() {
                      p.set.clear();
                      p.edits.clear();
                      p.pace.clear();
                    });
                  default:
                    remove(index);
                }
              },
            ),
          ],
        ),
        Text(
          c.tr(p.kind.about),
          style: TextStyle(color: c.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        for (final o in p.kind.options)
          // Only the first move can start the ball in another hand freely.
          setting(c, p, o),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: motion.clip(index) == null ? null : openDetail,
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
    );
  }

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
            Text(
              text,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: on ? c.colors.onPrimaryContainer : null,
              ),
            ),
            if (more) ...[
              const SizedBox(width: 5),
              const Icon(I.chevronDown, size: 13),
            ],
          ],
        ),
      );

  /// What a viewer reads next to the animation.
  Widget reading(BuildContext c) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      if (part case final p?) ...[
        quiet(c, '${index + 1} / ${routine.parts.length}'),
        gap,
        heading(p.name.isEmpty ? c.tr(p.kind.name) : p.name, 21, 2),
        gap,
        Text(c.tr(p.kind.about)),
        const Divider(height: 28),
      ],
      if (routine.note.isNotEmpty) ...[
        label('About this movement'),
        gap,
        Text(routine.note),
        const SizedBox(height: 18),
      ],
      Text(
        c.tr('Drag to orbit · Pinch or scroll to zoom'),
        style: TextStyle(fontSize: 13, color: c.colors.onSurfaceVariant),
      ),
    ],
  );

  bool shelfVisible = false, mapBeside = false;
  Future<void> sheet(BuildContext c) async {
    pause();
    await showModalBottomSheet<void>(
      context: c,
      backgroundColor: c.colors.surface,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (d) => SizedBox(
        height: MediaQuery.sizeOf(c).height * .72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: heading(
                c.tr(swapping ? 'Replace with' : 'Add a move'),
                19,
              ),
            ),
            Expanded(child: shelf(c, then: () => Navigator.pop(d))),
          ],
        ),
      ),
    );
    if (mounted) setState(() => swapping = false);
  }

  Widget panel(BuildContext c, Widget child, {Key? key}) => Material(
    key: key,
    color: c.colors.surface,
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(16),
    child: child,
  );

  Widget side(BuildContext c) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 160),
    child: panel(
      c,
      !editing
          ? reading(c)
          : detail && part != null
          ? byHand(c)
          : inspector(c),
      key: ValueKey((editing, detail)),
    ),
  );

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
      if (editing && !detail && part != null)
        const SingleActivator(LogicalKeyboardKey.delete): () => remove(index),
      if (detail || swapping)
        const SingleActivator(LogicalKeyboardKey.escape): () => setState(() {
          if (detail) closeDetail();
          swapping = false;
        }),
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
              const SizedBox(height: 4),
              Expanded(child: LayoutBuilder(builder: body)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget body(BuildContext c, BoxConstraints box) {
    final wide = box.maxWidth >= 820 && box.maxHeight > 430;
    final low = box.maxHeight < 470;
    shelfVisible = wide && box.maxWidth >= 1040;
    mapBeside = wide && box.maxHeight > 600;
    final adding = editing && !shelfVisible && !detail ? () => sheet(c) : null;
    final bad = motion.troubles.isNotEmpty;
    if (low) {
      return Row(
        children: [
          Expanded(child: lens(c, small: true)),
          SizedBox(
            width: box.maxWidth * .49,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                cameras(c),
                transport(c),
                if (bad) trouble(c),
                sequence(c, add: adding),
                SizedBox(height: 420, child: side(c)),
              ],
            ),
          ),
        ],
      );
    }
    final main = Column(
      children: [
        cameras(c),
        Expanded(child: lens(c)),
        transport(c),
        if (bad) trouble(c),
        sequence(c, add: adding),
      ],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 16 : 10, 4, wide ? 16 : 10, 10),
      child: wide
          ? Row(
              children: [
                if (editing && shelfVisible && !detail) ...[
                  SizedBox(
                    width: 226,
                    child: panel(
                      c,
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 6, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: heading(
                                    c.tr(
                                      swapping ? 'Replace with' : 'Add a move',
                                    ),
                                    17,
                                  ),
                                ),
                                if (swapping)
                                  icon(
                                    I.x,
                                    'Cancel',
                                    () => setState(() => swapping = false),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(child: shelf(c)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(child: main),
                const SizedBox(width: 14),
                SizedBox(
                  width: 326,
                  child: Column(
                    children: [
                      Expanded(child: side(c)),
                      if (mapBeside && !detail && routine.parts.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        pathCard(c, full: const Size(326, 206)),
                      ],
                    ],
                  ),
                ),
              ],
            )
          : Column(
              children: [
                Expanded(child: main),
                gap,
                SizedBox(
                  height: math.min(
                    box.maxHeight * (editing ? .38 : .22),
                    math.max(120, box.maxHeight - 330),
                  ),
                  child: side(c),
                ),
              ],
            ),
    );
  }
}

class _CourtLens extends CustomPainter {
  final Courtside court;
  final AnimationController clock;
  final double ratio;
  _CourtLens(this.court, this.clock, this.ratio)
    : super(repaint: Listenable.merge([clock, court.wake]));
  @override
  void paint(Canvas canvas, Size size) =>
      court.paint(canvas, size, clock.value * court.motion.total, ratio);
  @override
  bool shouldRepaint(_CourtLens old) => true;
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
          ? _left
          : name.endsWith('1')
          ? _rightHand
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

/// The path map as something to touch: the start, its direction, and the end
/// of every move that travels.
class _MapPad extends StatefulWidget {
  final Size size;
  final Motion motion;
  final int selected;
  final Animation<double> clock;
  final bool editable;
  final List<Part> parts;
  final ValueChanged<int> pick;
  final void Function(int, Offset) reach;
  final ValueChanged<Offset> start;
  final ValueChanged<double> face;
  final VoidCallback done;
  const _MapPad({
    required this.size,
    required this.motion,
    required this.selected,
    required this.clock,
    required this.editable,
    required this.parts,
    required this.pick,
    required this.reach,
    required this.start,
    required this.face,
    required this.done,
  });
  @override
  State<_MapPad> createState() => _MapPadState();
}

class _MapPadState extends State<_MapPad> {
  // -1 is the start, -2 its direction.
  int? held;
  // The view stays still while something is dragged across it.
  Rect? frozen;
  Rect get area => frozen ?? PathMap.area(widget.motion, widget.size);
  Offset show(Offset p) => PathMap.show(p, area, widget.size);
  Offset real(Offset p) =>
      area.topLeft +
      Offset(
        p.dx / widget.size.width * area.width,
        p.dy / widget.size.height * area.height,
      );

  int? find(Offset at) {
    final m = widget.motion, start = show(m.begin);
    final way = Offset(math.sin(m.heading), -math.cos(m.heading));
    int? best;
    var near = context.touch ? 26.0 : 16.0;
    void test(int i, Offset p) {
      final d = (p - at).distance;
      if (d < near) {
        near = d;
        best = i;
      }
    }

    test(-2, start + way * 30);
    test(-1, start);
    for (final (i, p) in widget.parts.indexed) {
      final c = m.clip(i);
      if (c != null && p.kind.option('distance') != null)
        test(i, show(m.root(c.end)));
    }
    return best;
  }

  @override
  Widget build(BuildContext c) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onTapUp: (d) {
      final i = find(d.localPosition);
      if (i != null && i >= 0) widget.pick(i);
    },
    onPanStart: (d) {
      if (!widget.editable) return;
      frozen = PathMap.area(widget.motion, widget.size);
      held = find(d.localPosition);
      if (held case final i? when i >= 0) widget.pick(i);
    },
    onPanUpdate: (d) {
      final i = held, to = real(d.localPosition);
      if (i == null) return;
      if (i == -1) return widget.start(to);
      if (i == -2) {
        final v = to - widget.motion.begin;
        if (v.distance > .1) widget.face(math.atan2(v.dx, -v.dy));
        return;
      }
      widget.reach(i, to);
    },
    onPanEnd: (_) {
      setState(() => held = frozen = null);
      widget.done();
    },
    child: CustomPaint(
      size: widget.size,
      painter: PathMap(
        widget.motion,
        c.dark,
        selected: widget.selected,
        clock: widget.clock,
        frame: frozen,
      ),
    ),
  );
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
