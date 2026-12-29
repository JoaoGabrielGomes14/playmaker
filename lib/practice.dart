part of 'main.dart';

Future<Exercise?> _receiveMove(
  BuildContext context,
  Library lib,
  String text,
) async {
  final m = Exercise.decode(text);
  if (lib.hasMove(m)) {
    final replace = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: heading(d.tr('Update this move?'), 20),
        content: Text(
          d.tr(
            '“{0}” is already on this device. Updating replaces it with the version you just opened.',
            m.name,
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
    if (!replace) m.id = uid();
  }
  lib.saveMove(m);
  return m;
}

Future<(String, String)?> _writeMove(
  BuildContext c,
  String title,
  String name,
  String note, {
  bool slide = false,
}) async {
  final first = TextEditingController(text: name),
      second = TextEditingController(text: note);
  final result = await showDialog<(String, String)>(
    context: c,
    builder: (d) => AlertDialog(
      title: heading(d.tr(title), 20),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              label(slide ? 'Slide name' : 'Name'),
              const SizedBox(height: 6),
              TextField(controller: first, autofocus: true),
              const SizedBox(height: 16),
              label(slide ? 'Note' : 'Description (optional)'),
              const SizedBox(height: 6),
              TextField(controller: second, minLines: 2, maxLines: 4),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: Text(d.tr('Cancel')),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(d, (first.text.trim(), second.text.trim())),
          child: Text(d.tr('Save')),
        ),
      ],
    ),
  );
  return result;
}

/// The lessons and the coach's own moves, as a section of the library.
class Footwork extends StatefulWidget {
  final Library library;
  final String query;
  // What stands before the number of moves, if there is room for it.
  final Widget? title;
  const Footwork(this.library, {this.query = '', this.title, super.key});
  @override
  State<Footwork> createState() => _Footwork();
}

class _Footwork extends State<Footwork> {
  Library get lib => widget.library;
  late List<Exercise> lessons;
  late List<Exercise> mine = lib.readMoves();
  String filter = 'All';
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    lessons = [for (final m in curriculum()) m.speak(context.tr)];
  }

  Future<void> open(Exercise m, bool edit) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => Practice(lib, m, editable: edit)),
    );
    if (mounted) setState(() => mine = lib.readMoves());
  }

  void keep(Exercise m) {
    try {
      lib.saveMove(m);
    } catch (_) {
      return context.message('Could not save. Check available storage.');
    }
    open(m, true);
  }

  Future<void> create() async {
    final data = await _writeMove(context, 'New move', '', '');
    if (data == null || !mounted) return;
    keep(
      Exercise(data.$1.isEmpty ? context.tr('New move') : data.$1, [
        Moment('', Shoe(-.23, 0, -8), Shoe(.23, 0, 8)),
      ], description: data.$2),
    );
  }

  Widget card(Exercise m, bool own) {
    final c = context;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => open(m, own),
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
                        painter: _FootMap(
                          m.steps.last,
                          m.steps,
                          c.language,
                          preview: true,
                        ),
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
                              m.name,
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
                              '${c.language.count(m.steps.length, slides: true)}  ·  ${c.tr(own ? 'My moves' : m.category)}',
                            ),
                          ],
                        ),
                      ),
                      choiceMenu(
                        'Move options',
                        I.ellipsis,
                        {
                          own ? 'Duplicate' : 'Copy & edit': I.copy,
                          if (own) 'Delete': I.trash2,
                        },
                        (action) async {
                          if (action != 'Delete') {
                            keep(m.copy()..name = '${m.name} ${c.tr('copy')}');
                          } else if (await confirm(
                                c,
                                'Delete move?',
                                c.tr('Remove “{0}” from this device?', m.name),
                              ) &&
                              mounted) {
                            lib.deleteMove(m);
                            setState(() => mine.remove(m));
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
      if (filter == 'All' || filter == 'My moves') ...mine,
      ...lessons.where((m) => filter == 'All' || filter == m.category),
    ].where((m) => m.name.toLowerCase().contains(widget.query)).toList();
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
            {'All', 'My moves', ...lessons.map((m) => m.category)}.toList(),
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
                        widget.query.isEmpty ? I.footprints : I.search,
                        size: 30,
                        color: c.colors.outline,
                      ),
                      gap,
                      heading(
                        c.tr(
                          widget.query.isEmpty
                              ? 'No moves of your own yet'
                              : 'No matching moves',
                        ),
                        19,
                      ),
                      const SizedBox(height: 4),
                      quiet(
                        c,
                        c.tr(
                          widget.query.isEmpty
                              ? 'New move starts one, or copy a lesson'
                              : 'Try another name',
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

/// The same overhead metres in the library and on the placement pad.
class _FootMap extends CustomPainter {
  final Moment moment;
  final List<Moment> sequence;
  final Language language;
  final Color arrow;
  final bool preview;
  final int selected;
  final Offset centre;
  final double width;
  _FootMap(
    this.moment,
    this.sequence,
    this.language, {
    this.arrow = pine,
    this.preview = false,
    this.selected = 0,
    this.centre = Offset.zero,
    this.width = 2,
  });
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.clipRect(Offset.zero & size);
    final mid = size.center(Offset.zero);
    final points = sequence.expand((s) => s.feet).map((f) => f.toe);
    final bounds = points.fold<Rect?>(
      null,
      (b, p) => b == null
          ? Rect.fromPoints(p, p)
          : b.expandToInclude(Rect.fromPoints(p, p)),
    )!;
    final focus = preview ? bounds.center + const Offset(0, .1) : centre;
    final k = preview
        ? math.min(
            size.width / (bounds.width + 1.6),
            size.height / (bounds.height + .75),
          )
        : size.shortestSide / width;
    Offset at(Offset p) => mid + (p - focus) * k;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x28568879);
    final grid = k * .25;
    for (double x = at(Offset.zero).dx % grid; x < size.width; x += grid) {
      c.drawLine(Offset(x, 0), Offset(x, size.height), pen);
    }
    for (double y = at(Offset.zero).dy % grid; y < size.height; y += grid) {
      c.drawLine(Offset(0, y), Offset(size.width, y), pen);
    }
    for (int i = 0; i < 2; i++) {
      final color = shoes[i];
      final path = Path();
      for (final (j, m) in sequence.indexed) {
        final v = at(m.feet[i].toe);
        if (j == 0) {
          path.moveTo(v.dx, v.dy);
        } else {
          path.lineTo(v.dx, v.dy);
        }
      }
      c.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: .5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      for (final m in [...sequence.where((m) => m != moment), moment]) {
        final foot = m.feet[i], active = m == moment;
        final spot = at(foot.toe);
        c.save();
        c.translate(spot.dx, spot.dy);
        c.rotate(foot.angle * degree);
        final w = math.max(18.0, k * .166), h = k * .31;
        final shape = RRect.fromRectAndRadius(
          Rect.fromLTWH(-w / 2, -.01 * k, w, h),
          Radius.circular(w * .46),
        );
        c.drawRRect(
          shape,
          Paint()..color = color.withValues(alpha: active ? 1 : .19),
        );
        if (!preview && active && selected == i)
          c.drawRRect(
            shape.inflate(4),
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        if (active) {
          c.drawCircle(Offset(0, h * .14), 3, fill(white));
          final text = TextPainter(
            text: TextSpan(
              text: language.tr(i == 0 ? 'L' : 'R'),
              style: const TextStyle(
                color: white,
                fontFamily: 'Figtree',
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          text.paint(c, Offset(-text.width / 2, h * .57 - text.height / 2));
          text.dispose();
        }
        c.restore();
      }
    }
    if (!preview) {
      final start = at(
        Offset.lerp(moment.feet.first.toe, moment.feet.last.toe, .5)!,
      );
      final f = ahead(moment.yaw * degree), r = Offset(-f.dy, f.dx);
      c.drawPath(
        Path()
          ..moveTo(start.dx, start.dy)
          ..relativeLineTo(f.dx * 32, f.dy * 32),
        Paint()
          ..color = arrow
          ..strokeWidth = 3,
      );
      final tip = start + f * 41;
      c.drawPath(
        Path()
          ..addPolygon([tip, tip - f * 12 + r * 7, tip - f * 12 - r * 7], true),
        fill(arrow),
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_FootMap old) => true;
}

/// What each [Hold] is called.
const holds = [
  'Chest',
  'Hip',
  'Shot fake',
  'Sweep',
  'Hook',
  'Release',
  'No ball',
  'Gather',
  'Set shot',
  'Guard',
  'Layup release',
];

class Practice extends StatefulWidget {
  final Library library;
  final Exercise move;
  final bool editable;
  const Practice(this.library, this.move, {super.key, this.editable = false});
  @override
  State<Practice> createState() => _Practice();
}

class _Practice extends State<Practice>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final clock = AnimationController(vsync: this)..addListener(advance);
  Orbit get orbit => move.view;
  late final studio = Studio(
    move,
    orbit,
    language: context.language,
    dark: context.dark,
  );
  final keys = FocusNode(debugLabel: 'footwork');
  final history = <(String, int)>[], future = <(String, int)>[];
  Timer? saving;
  DateTime dragged = DateTime(0);
  Exercise get move => widget.move;
  int index = 0, side = 0;
  double get speed => orbit.speed;
  bool get loop => orbit.loop;
  double scaleStart = 1;
  bool ready = false, failed = false, playing = false, editing = false;
  RangeValues get range => RangeValues(orbit.start, orbit.end);
  Moment get m => move.steps[index];
  final strip = ScrollController();
  @override
  void initState() {
    super.initState();
    editing = widget.editable && !orbit.mirrored;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  void load() {
    studio
        .prepare(live: true)
        .then((_) {
          if (!mounted) {
            studio.dispose();
            return;
          }
          setState(() => ready = true);
        })
        .catchError((Object error) {
          if (mounted) setState(() => failed = true);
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
    if (ready) studio.dispose();
    super.dispose();
  }

  void advance() {
    if (!mounted) return;
    final i = move.index(move.duration * clock.value);
    if (i != index) {
      setState(() => index = i);
      track();
    }
    if (playing && clock.value >= (loop ? range.end : 1) - .000001) {
      if (loop) {
        clock.value = range.start;
        play();
      } else {
        setState(() => playing = false);
      }
    }
  }

  void track() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !strip.hasClients) return;
      strip.animateTo(
        (index * 124.0 - strip.position.viewportDimension * .35).clamp(
          0,
          strip.position.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOut,
      );
    });
  }

  void play() {
    if (loop && (clock.value < range.start || clock.value >= range.end) ||
        clock.value >= 1)
      clock.value = loop ? range.start : 0;
    final end = loop ? range.end : 1.0;
    setState(() => playing = true);
    clock.animateTo(
      end,
      duration: Duration(
        microseconds: ((end - clock.value) * move.duration * 1000000 / speed)
            .round(),
      ),
    );
  }

  void pause() {
    clock.stop();
    setState(() => playing = false);
  }

  void seek(double value) {
    pause();
    clock.value = value.clamp(0, 1);
  }

  void select(int i) {
    seek(move.at(i) / move.duration);
    setState(() => index = i);
    track();
  }

  void changeView(VoidCallback update) {
    setState(update);
    if (widget.editable) later();
  }

  // Dragging changes a move many times a second. One write is enough.
  void later() {
    saving?.cancel();
    saving = Timer(const Duration(milliseconds: 400), save);
  }

  void flush() {
    if (saving?.isActive ?? false) save();
  }

  void save() {
    saving?.cancel();
    try {
      widget.library.saveMove(move);
    } catch (_) {
      if (mounted) context.message('Could not save this move.');
    }
  }

  void change(VoidCallback update, {bool drag = false}) {
    pause();
    final now = DateTime.now();
    final same = drag && now.difference(dragged).inMilliseconds < 700;
    if (!same) {
      history.add((jsonEncode(move), index));
      if (history.length > 80) history.removeAt(0);
    }
    future.clear();
    dragged = drag ? now : DateTime(0);
    setState(update);
    clock.value = move.at(index) / move.duration;
    drag ? later() : save();
  }

  void restore(List<(String, int)> from, List<(String, int)> to) {
    if (from.isEmpty || !editing) return;
    to.add((jsonEncode(move), index));
    final (data, i) = from.removeLast();
    pause();
    dragged = DateTime(0);
    setState(() {
      move.restore(Exercise.decode(data));
      index = math.min(i, move.steps.length - 1);
    });
    clock.value = move.at(index) / move.duration;
    save();
    track();
  }

  void append() {
    if (move.steps.length >= 500) return;
    final copy = m.copy()
      ..name = ''
      ..note = '';
    if (copy.hold.released) copy.hold = Hold.empty;
    if (copy.hold == Hold.gather) copy.hold = Hold.chest;
    change(() {
      move.steps.insert(index + 1, copy);
      index++;
    });
    track();
  }

  Future<void> rename(bool slide) async {
    final item = m;
    final result = await _writeMove(
      context,
      slide ? 'Slide notes' : 'Move details',
      slide ? item.name : move.name,
      slide ? item.note : move.description,
      slide: slide,
    );
    if (!mounted || result == null) return;
    change(() {
      if (slide) {
        item.name = result.$1;
        item.note = result.$2;
      } else {
        if (result.$1.isNotEmpty) move.name = result.$1;
        move.description = result.$2;
      }
    });
  }

  Future<void> send() async {
    pause();
    flush();
    final language = context.language;
    final answer = await _ask(context, move.name, const [
      ('move', I.fileInput, 'Share move', 'An editable Playmaker file'),
      (
        'mp4',
        I.clapperboard,
        'Share animation',
        'Preview the camera, speed and guides',
      ),
    ]);
    if (!mounted || answer == null) return;
    if (answer == 'mp4') {
      if (!ready) {
        context.message('The 3D view is not ready.');
        return;
      }
      final settings = await showDialog<(Orbit, double)>(
        context: context,
        builder: (_) => FootworkExport(
          (canvas, size, at, ratio, view) => studio.paint(
            canvas,
            size,
            at * move.duration,
            ratio,
            preview: view,
          ),
          move.duration,
          studio.recordingView(),
          clock.value,
          speed,
        ),
      );
      if (!mounted || settings == null) return;
      await shareFilm(
        context,
        widget.library,
        move.name,
        () => Studio(move, settings.$1, speed: settings.$2, language: language),
      );
    } else {
      try {
        final path = await widget.library.exportText(
          move.name,
          move.bundle(),
          suffix: 'footwork',
        );
        if (mounted && path != null) context.message('Saved to $path');
      } catch (_) {
        if (mounted) context.message('Could not share this move.');
      }
    }
  }

  void duplicate() {
    final copy = move.copy(mirror: orbit.mirrored)
      ..name = '${move.name} ${context.tr('copy')}';
    widget.library.saveMove(copy);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => Practice(widget.library, copy, editable: true),
      ),
    );
  }

  Widget toolbar(BuildContext c) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (final (name, glyph) in [
          ('Front', I.user),
          ('Feet', I.footprints),
          ('Side', I.moveRight),
          ('Behind', I.rotateCw),
          ('Above', I.scan),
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
  Widget lens(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: ColoredBox(
      color: c.colors.surfaceContainerHigh,
      child: Listener(
        onPointerSignal: (e) {
          if (e is PointerScrollEvent)
            changeView(
              () => orbit.zoom =
                  (orbit.zoom * math.exp(-e.scrollDelta.dy * .0019)).clamp(
                    .65,
                    3.6,
                  ),
            );
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleEnd: (_) {
            if (widget.editable) save();
          },
          onScaleStart: (_) => scaleStart = orbit.zoom,
          onScaleUpdate: (d) => setState(() {
            orbit.angle -= d.focalPointDelta.dx * .012;
            orbit.tilt = (orbit.tilt + d.focalPointDelta.dy * .009).clamp(
              .06,
              1.55,
            );
            orbit.zoom = (scaleStart * d.scale).clamp(.65, 3.6);
          }),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (ready)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: StudyLens(
                      studio,
                      clock,
                      math.min(2, MediaQuery.devicePixelRatioOf(c)),
                    ),
                  ),
                )
              else
                Center(
                  child: failed
                      ? label('This device cannot show 3D')
                      : const CircularProgressIndicator(),
                ),
            ],
          ),
        ),
      ),
    ),
  );
  Widget toggles(BuildContext c) => SizedBox(
    height: 42,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        for (final (name, glyph, active, tap)
            in <(String, IconData, bool, VoidCallback)>[
              (
                'Guides',
                I.compass,
                orbit.guides,
                () => orbit.guides = !orbit.guides,
              ),
              (
                'Defender',
                I.shield,
                orbit.defender,
                () => orbit.defender = !orbit.defender,
              ),
              (
                'Mirror',
                I.flipHorizontal2,
                orbit.mirrored,
                () {
                  orbit.mirrored = !orbit.mirrored;
                  if (orbit.mirrored) editing = false;
                },
              ),
              (
                'Repeat',
                I.repeat,
                loop,
                () {
                  pause();
                  orbit.loop = !loop;
                },
              ),
              (
                'Footprints',
                I.footprints,
                orbit.footprints,
                () => orbit.footprints = !orbit.footprints,
              ),
            ])
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: chip(c, name, glyph, active, () => changeView(tap)),
          ),
      ],
    ),
  );
  Widget transport(BuildContext c) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (loop)
        Row(
          children: [
            label('Repeat'),
            Expanded(
              child: RangeSlider(
                values: range,
                onChanged: (r) {
                  if (r.end - r.start > .025) {
                    pause();
                    changeView(() {
                      orbit
                        ..start = r.start
                        ..end = r.end;
                    });
                    seek(r.start);
                  }
                },
              ),
            ),
          ],
        ),
      Row(
        children: [
          icon(
            I.skipBack,
            'Previous step',
            () => select(math.max(0, index - 1)),
          ),
          IconButton.filled(
            style: IconButton.styleFrom(foregroundColor: c.colors.onPrimary),
            tooltip: c.tr(playing ? 'Pause' : 'Play'),
            onPressed: playing ? pause : play,
            icon: Icon(playing ? I.pause : I.play, size: 18),
          ),
          icon(
            I.skipForward,
            'Next step',
            () => select(math.min(move.steps.length - 1, index + 1)),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: clock,
              builder: (_, child) =>
                  Slider(value: clock.value, onChanged: seek),
            ),
          ),
          rates(speed, (v) {
            changeView(() => orbit.speed = v);
            if (playing) play();
          }, speeds: viewSpeeds),
        ],
      ),
      SizedBox(
        height: 50,
        child: ListView.builder(
          controller: strip,
          scrollDirection: Axis.horizontal,
          itemCount: move.steps.length,
          itemExtent: 124,
          itemBuilder: (_, i) {
            final active = index == i, m = move.steps[i];
            return Padding(
              padding: const EdgeInsets.fromLTRB(0, 3, 6, 3),
              child: Material(
                color: active ? c.colors.primary : c.colors.surface,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  hoverColor: active ? c.colors.primary : null,
                  onTap: () => select(i),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      child: Text(
                        '${i + 1}  ${m.name.isEmpty ? '${m.seconds.toStringAsFixed(2)} s' : m.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: active
                              ? c.colors.onPrimary
                              : c.colors.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
  Widget notes(BuildContext c) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      quiet(
        c,
        '${index + 1} / ${move.steps.length}    ·    ${m.seconds.toStringAsFixed(2)} s',
      ),
      gap,
      heading(m.name.isEmpty ? c.tr('Step {0}', index + 1) : m.name, 21, 2),
      if (m.note.isNotEmpty) ...[gap, Text(m.note)],
      const Divider(height: 28),
      for (final (name, body) in [
        ('When to use it', move.description),
        ('Key point', move.keyPoint),
        ('Common mistake', move.mistake),
      ])
        if (body.isNotEmpty) ...[
          label(name),
          gap,
          Text(body),
          const SizedBox(height: 18),
        ],
      Text(
        c.tr('Drag to orbit · Pinch or scroll to zoom'),
        style: TextStyle(fontSize: 13, color: c.colors.onSurfaceVariant),
      ),
    ],
  );
  Widget panel(BuildContext c) => Material(
    color: c.colors.surface,
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(16),
    child: editing ? controls(c) : notes(c),
  );
  @override
  Widget build(BuildContext c) {
    return Shortcut(
      node: keys,
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): playing ? pause : play,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            select(math.max(0, index - 1)),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            select(math.min(move.steps.length - 1, index + 1)),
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
        onPopInvokedWithResult: (_, _) => flush(),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: SafeArea(
            child: Column(
              children: [
                header(c),
                const Divider(),
                const SizedBox(height: 4),
                Expanded(child: body(c)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // The same bar as in the play designer.
  Widget header(BuildContext c) {
    final own = widget.editable, narrow = MediaQuery.sizeOf(c).width < 780;
    final title = heading(move.name, narrow ? 16 : 20);
    void turn(String mode) => changeView(() {
      editing = mode == 'Edit';
      if (editing) {
        orbit.mirrored = false;
        select(index);
      }
    });
    return Material(
      color: c.colors.surfaceContainer,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: narrow ? 2 : 12, vertical: 5),
        child: Row(
          children: [
            icon(I.arrowLeft, 'Footwork', () => Navigator.maybePop(c)),
            Expanded(
              child: own
                  ? InkWell(
                      onTap: () => rename(false),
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
                'Move details': I.pencil,
                'Share': I.share2,
              }, (v) => v == 'Share' ? send() : rename(false))
            else
              icon(I.share2, 'Share', send),
          ],
        ),
      ),
    );
  }

  Widget body(BuildContext c) => LayoutBuilder(
    builder: (_, box) {
      final wide = box.maxWidth >= 820 && box.maxHeight > 430;
      final small = box.maxHeight < 470;
      final main = Column(
        children: [
          if (!small) toolbar(c),
          Expanded(child: lens(c)),
          gap,
          toggles(c),
          transport(c),
        ],
      );
      if (small)
        return Row(
          children: [
            Expanded(child: lens(c)),
            SizedBox(
              width: box.maxWidth * .49,
              child: ListView(
                children: [
                  toolbar(c),
                  toggles(c),
                  transport(c),
                  SizedBox(height: 480, child: panel(c)),
                ],
              ),
            ),
          ],
        );
      return Padding(
        padding: EdgeInsets.fromLTRB(wide ? 22 : 10, 4, wide ? 22 : 10, 10),
        child: wide
            ? Row(
                children: [
                  Expanded(child: main),
                  const SizedBox(width: 18),
                  SizedBox(width: 326, child: panel(c)),
                ],
              )
            : Column(
                children: [
                  Expanded(child: main),
                  gap,
                  SizedBox(
                    height: math.min(
                      box.maxHeight * (editing ? .40 : .24),
                      box.maxHeight - (loop ? 360 : 320),
                    ),
                    child: panel(c),
                  ),
                ],
              ),
      );
    },
  );

  Future<void> precision() async {
    pause();
    final step = m;
    final values = <String, double>{
      for (final (i, foot) in step.feet.indexed) ...{
        '${i == 0 ? 'L' : 'R'} x (cm)': foot.toe.dx * 100,
        '${i == 0 ? 'L' : 'R'} up (cm)': -foot.toe.dy * 100,
        '${i == 0 ? 'L' : 'R'} °': foot.angle,
      },
      'Body °': m.yaw,
      'Turn °': m.twist,
      'Right %': m.weight * 100,
      'Bend %': m.bend * 100,
      'Lift (cm)': m.rise * 100,
      'Time (s)': m.seconds,
    };
    final fields = [
      for (final entry in values.entries)
        TextEditingController(text: entry.value.toStringAsFixed(2)),
    ];
    String? error;
    final updated = await showDialog<Moment>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (c, redraw) => AlertDialog(
          title: heading(c.tr('Precise values'), 20),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    c.tr(
                      'Toe marks from the starting centre. Positive x goes right and up goes toward the basket.',
                    ),
                  ),
                  for (final row in [0, 3, 6, 9])
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Row(
                        children: [
                          for (int k = row; k < row + 3; k++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: TextField(
                                  controller: fields[k],
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: k < 6
                                        ? '${c.tr(k < 3 ? 'L' : 'R')} ${const ['x (cm)', '↑ (cm)', '°'][k % 3]}'
                                        : c.tr(values.keys.elementAt(k)),
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (error != null)
                    Text(c.tr(error!), style: TextStyle(color: c.colors.error)),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(c.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () {
                try {
                  final n = fields
                      .map((f) => double.parse(f.text.replaceAll(',', '.')))
                      .toList();
                  final out = step.copy()
                    ..yaw = n[6]
                    ..twist = n[7]
                    ..weight = n[8] / 100
                    ..bend = n[9] / 100
                    ..rise = n[10] / 100
                    ..seconds = n[11];
                  for (final i in [0, 1]) {
                    out.feet[i]
                      ..toe = Offset(n[i * 3] / 100, -n[i * 3 + 1] / 100)
                      ..angle = n[i * 3 + 2];
                  }
                  final gap = (out.feet.first.toe - out.feet.last.toe).distance;
                  if (gap < .15 || gap > 1.05)
                    throw const FormatException(
                      'Keep the toe marks 15–105 cm apart.',
                    );
                  Exercise.decode(jsonEncode(Exercise('Check', [out])));
                  Navigator.pop(d, out);
                } on FormatException catch (e) {
                  redraw(() => error = e.message);
                }
              },
              child: Text(c.tr('Apply')),
            ),
          ],
        ),
      ),
    );
    if (mounted && updated != null) change(() => move.steps[index] = updated);
  }

  Widget controls(BuildContext c) {
    final shoe = m.feet[side];
    final hint = stanceHint(m) ?? travelHint(move, index);
    Widget adjust(
      String name,
      double v,
      double low,
      double high,
      ValueChanged<double> update, {
      String? value,
      int? divisions,
    }) {
      return Row(
        children: [
          SizedBox(width: 92, child: label(name)),
          Expanded(
            child: Slider(
              value: v.clamp(low, high),
              min: low,
              max: high,
              divisions: divisions,
              onChanged: (d) => change(() => update(d), drag: true),
            ),
          ),
          Text(value ?? '${v.round()}°'),
        ],
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: append,
                  icon: const Icon(I.plus, size: 16),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(c.tr('Add slide')),
                  ),
                ),
              ),
              icon(I.slidersHorizontal, 'Precise values', precision),
              icon(I.notebookPen, 'Slide notes', () => rename(true)),
              icon(
                I.trash2,
                'Delete slide',
                move.steps.length < 2
                    ? null
                    : () => change(() {
                        move.steps.removeAt(index);
                        index = math.min(index, move.steps.length - 1);
                      }),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(13, 0, 13, 16),
            children: [
              Text(
                c.tr('Drag a shoe or tap to place it · Basket ↑'),
                style: TextStyle(
                  fontSize: 13,
                  color: c.colors.onSurfaceVariant,
                ),
              ),
              gap,
              _Pad(
                key: ValueKey(m),
                m: m,
                prev: index == 0 ? null : move.steps[index - 1],
                side: side,
                select: (i) => setState(() => side = i),
                update: (i, p) => change(() {
                  final foot = m.feet[i];
                  // A dragged anchor is a new step. Selecting Pivot again
                  // locks the shoe back onto its previous mark.
                  if (index > 0 &&
                      foot.contact == Contact.pivot &&
                      (p - move.steps[index - 1].feet[i].toe).distance > .002) {
                    foot.contact = Contact.planted;
                  }
                  foot.toe = p;
                }, drag: true),
              ),
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    c.tr(hint),
                    style: TextStyle(color: c.colors.error, fontSize: 13),
                  ),
                ),
              gap,
              Center(
                child: steps(
                  c,
                  ['Left', 'Right'],
                  side == 0 ? 'Left' : 'Right',
                  (v) => setState(() => side = v == 'Left' ? 0 : 1),
                ),
              ),
              gap,
              Center(
                child: FittedBox(
                  child: steps(
                    c,
                    ['Planted', 'Pivot', 'Lifted'],
                    ['Planted', 'Pivot', 'Lifted'][shoe.contact.index],
                    (v) => change(() {
                      shoe.contact = Contact.values.byName(v.toLowerCase());
                      if (shoe.contact == Contact.pivot && index > 0) {
                        final mark = move.steps[index - 1].feet[side].toe;
                        if ((mark - m.feet[1 - side].toe).distance < 1.1)
                          shoe.toe = mark;
                      }
                    }),
                  ),
                ),
              ),
              adjust(
                'Foot angle',
                shoe.angle,
                -180,
                180,
                (v) => shoe.angle = v,
                divisions: 360,
              ),
              if (shoe.lifted)
                adjust(
                  'Lift',
                  m.rise,
                  .03,
                  .4,
                  (v) => m.rise = v,
                  value: '${(m.rise * 100).round()} cm',
                ),
              const Divider(),
              label('Body'),
              adjust(
                'Weight',
                m.weight,
                0,
                1,
                (v) => m.weight = v,
                value: '${(m.weight * 100).round()}% ${c.tr('R')}',
              ),
              adjust(
                'Facing',
                m.yaw,
                -180,
                180,
                (v) => m.yaw = v,
                divisions: 360,
              ),
              adjust(
                'Stance',
                m.bend,
                0,
                1,
                (v) => m.bend = v,
                value: c.tr(
                  m.bend > .62
                      ? 'Low'
                      : m.bend < .3
                      ? 'Tall'
                      : 'Set',
                ),
              ),
              adjust(
                'Shoulders',
                m.twist,
                -70,
                70,
                (v) => m.twist = v,
                divisions: 140,
              ),
              const Divider(),
              Row(
                children: [
                  label('Ball'),
                  const Spacer(),
                  picker(
                    c,
                    'Ball',
                    holds,
                    holds[m.hold.index],
                    (v) => change(() => m.hold = Hold.values[holds.indexOf(v)]),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: label('Shooting hand')),
                  steps(
                    c,
                    ['Left', 'Right'],
                    move.rightHanded ? 'Right' : 'Left',
                    (v) => change(() => move.rightHanded = v == 'Right'),
                  ),
                ],
              ),
              adjust(
                'Time',
                m.seconds,
                .12,
                3,
                (v) => m.seconds = v,
                divisions: 288,
                value: '${m.seconds.toStringAsFixed(2)} s',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class StudyLens extends CustomPainter {
  final Studio studio;
  final AnimationController clock;
  final double ratio;
  StudyLens(this.studio, this.clock, this.ratio) : super(repaint: clock);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide > 1)
      studio.paint(canvas, size, clock.value * studio.move.duration, ratio);
  }

  @override
  bool shouldRepaint(StudyLens old) => true;
}

class _Pad extends StatefulWidget {
  final Moment m;
  final Moment? prev;
  final int side;
  final ValueChanged<int> select;
  final void Function(int, Offset) update;
  const _Pad({
    super.key,
    required this.m,
    required this.prev,
    required this.side,
    required this.select,
    required this.update,
  });
  @override
  State<_Pad> createState() => _PadState();
}

class _PadState extends State<_Pad> {
  late final centre = Offset.lerp(
    widget.m.feet.first.toe,
    widget.m.feet.last.toe,
    .5,
  )!;
  Offset grab = Offset.zero;
  int? dragging;
  int? pointer;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final size = Size(box.maxWidth, 204), k = size.shortestSide / 1.94;
      final feet = widget.m.feet;
      Offset at(Offset p) => centre + (p - size.center(Offset.zero)) / k;
      void position(int i, Offset p) {
        final point = at(p) + grab, other = feet[1 - i].toe;
        final delta = point - other;
        if (delta.distance < .17) return;
        final target = other + delta * math.min(1.0, 1.015 / delta.distance);
        if (target.distance <= 2.9) widget.update(i, target);
      }

      int? hit(Offset p) {
        final d = [
          for (final f in feet)
            (at(p) - f.toe + ahead(f.angle * degree) * .12).distance,
        ];
        return d.reduce(math.min) < .22 ? (d.first < d.last ? 0 : 1) : null;
      }

      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: context.colors.surfaceContainerHigh,
          child: RawGestureDetector(
            key: const ValueKey('foot pad'),
            gestures: {
              _ShoeDrag: GestureRecognizerFactoryWithHandlers<_ShoeDrag>(
                () => _ShoeDrag(),
                (g) => g.hit = hit,
              ),
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    () => TapGestureRecognizer(),
                    (g) => g.onTapUp = (d) {
                      if (hit(d.localPosition) == null) {
                        grab = Offset.zero;
                        position(widget.side, d.localPosition);
                      }
                    },
                  ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (d) {
                if (pointer != null) return;
                final i = hit(d.localPosition);
                if (i == null) return;
                pointer = d.pointer;
                dragging = i;
                grab = feet[i].toe - at(d.localPosition);
                widget.select(i);
              },
              onPointerMove: (d) {
                if (pointer == d.pointer) position(dragging!, d.localPosition);
              },
              onPointerUp: (d) {
                if (pointer == d.pointer) pointer = null;
              },
              onPointerCancel: (d) {
                if (pointer == d.pointer) pointer = null;
              },
              child: CustomPaint(
                size: size,
                painter: _FootMap(
                  widget.m,
                  [?widget.prev, widget.m],
                  context.language,
                  arrow: context.colors.primary,
                  selected: widget.side,
                  centre: centre,
                  width: 1.94,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

// Only a drag that began on a shoe takes priority over scrolling the panel.
class _ShoeDrag extends EagerGestureRecognizer {
  late int? Function(Offset) hit;
  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      hit(event.localPosition) != null && super.isPointerAllowed(event);
}
