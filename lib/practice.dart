part of 'main.dart';

Future<Exercise?> _receiveMove(
  BuildContext context,
  Library lib,
  String text,
) async {
  final m = Exercise.decode(text);
  if (m.cover case final bytes?) validateCover(bytes);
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
  int generation = 0;

  // Serialize uncached renders. Navigation invalidates pending writes so
  // a background picture can never overwrite a later edit or deletion.
  Future<void> pictures() async {
    final token = ++generation;
    for (final m in mine.where((m) => m.cover == null)) {
      if (!mounted ||
          token != generation ||
          ModalRoute.of(context)?.isCurrent != true)
        return;
      final before = jsonEncode(m);
      final studio = Studio(m, m.view);
      bool loaded = false;
      try {
        await studio.prepare();
        loaded = true;
        final bytes = await renderCover(studio);
        if (!mounted || token != generation || !mine.contains(m)) return;
        if (!lib.cacheCover(m, before, bytes)) continue;
        setState(() {});
      } catch (_) {
        // Keep the contact diagram when the platform cannot render 3D.
        return;
      } finally {
        if (loaded) studio.dispose();
      }
    }
  }

  String filter = 'All';
  int level = 0;
  static const levels = ['All levels', 'Beginner', 'Intermediate', 'Advanced'];
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    lessons = [for (final m in footworkLessons()) m.speak(context.tr)];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) pictures();
    });
  }

  Future<void> open(Exercise m, bool edit) async {
    generation++;
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => Practice(lib, m, editable: edit)),
    );
    if (mounted) {
      setState(() => mine = lib.readMoves());
      pictures();
    }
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
                      child: m.example != null
                          ? Image.asset(
                              lessonArt(m.example!),
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                            )
                          : m.cover != null
                          ? Image.memory(
                              m.cover!,
                              errorBuilder: (_, _, _) => CustomPaint(
                                painter: _FootMap(
                                  m.steps.last,
                                  m.steps,
                                  c.language,
                                  preview: true,
                                ),
                              ),
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                            )
                          : CustomPaint(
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
                              [
                                c.tr(own ? 'My moves' : m.category),
                                if (m.drill) c.tr('Drill'),
                                if (m.level > 0)
                                  c.tr(levels[m.level])
                                else
                                  c.language.count(
                                    m.steps.length,
                                    slides: true,
                                  ),
                              ].join('  ·  '),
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
    final data =
        [
              if (filter == 'All' || filter == 'My moves') ...mine,
              ...lessons.where(
                (m) =>
                    filter == 'All' ||
                    filter == m.category ||
                    (filter == 'Drills' && m.drill),
              ),
            ]
            .where(
              (m) =>
                  (level == 0 || level == m.level) &&
                  m.name.toLowerCase().contains(widget.query),
            )
            .toList();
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
          child: Row(
            children: [
              picker(
                c,
                'Difficulty',
                levels,
                levels[level],
                (v) => setState(() => level = levels.indexOf(v)),
              ),
              gap,
              steps(
                c,
                {
                  'All',
                  'My moves',
                  'Drills',
                  ...lessons.map((m) => m.category),
                }.toList(),
                filter,
                (s) => setState(() {
                  filter = s;
                  if (s == 'My moves') level = 0;
                }),
              ),
            ],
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
                  builder: (_, box) {
                    final columns = math.max(1, (box.maxWidth / 320).round());
                    final imageWidth =
                        (box.maxWidth - 16 * (columns - 1)) / columns - 12;
                    return GridView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: 54 + 12 + imageWidth * 9 / 16,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 16,
                      ),
                      itemCount: data.length,
                      itemBuilder: (_, i) =>
                          card(data[i], mine.contains(data[i])),
                    );
                  },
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
        final w = math.max(preview ? 18.0 : 5.0, k * .166), h = k * .31;
        final shape = RRect.fromRectAndRadius(
          Rect.fromLTWH(-w / 2, -.01 * k, w, h),
          Radius.circular(w * .46),
        );
        c.drawRRect(
          shape,
          Paint()..color = color.withValues(alpha: active ? 1 : .19),
        );
        if (!preview && active && selected == i && size.width > 80)
          c.drawRRect(
            shape.inflate(4),
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        if (active && size.width > 80) {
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
    if (!preview && size.width > 80) {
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
  final int initial;
  const Practice(
    this.library,
    this.move, {
    super.key,
    this.editable = false,
    this.initial = 0,
  });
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
    index = widget.initial;
    if (index != 0) {
      clock.value = move.at(index) / move.duration;
      track();
    }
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
  void didChangeMetrics() {
    if (ready) studio.fixed = null;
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
    studio.fixed = null;
    pathMode = false;
    // Drawing or adding slides leaves the editor at the final key pose.
    // Preview the movement immediately. Preserve scrubbing within the
    // hold, speed changes during playback and explicit repeat ranges.
    final lastKey =
        !playing &&
        !loop &&
        widget.editable &&
        move.steps.length > 1 &&
        (clock.value * move.duration - move.at(move.steps.length - 1)).abs() <
            1e-6;
    if (loop && (clock.value < range.start || clock.value >= range.end) ||
        clock.value >= 1 ||
        lastKey) {
      clock.value = loop ? range.start : 0;
    }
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
    studio.fixed = null;
    pause();
    clock.value = value.clamp(0, 1);
  }

  void select(int i) {
    seek(move.at(i) / move.duration);
    setState(() => index = i);
    track();
  }

  void changeView(VoidCallback update) {
    studio.fixed = null;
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

  void change(VoidCallback update, {bool drag = false, bool artwork = false}) {
    pause();
    final now = DateTime.now();
    final same =
        drag && (inStroke || now.difference(dragged).inMilliseconds < 700);
    if (!same) {
      history.add((jsonEncode(move), index));
      if (history.length > 80) history.removeAt(0);
    }
    future.clear();
    dragged = drag ? now : DateTime(0);
    if (!artwork) move.refreshCover();
    setState(update);
    clock.value = move.at(index) / move.duration;
    drag ? later() : save();
  }

  void restore(List<(String, int)> from, List<(String, int)> to) {
    if (from.isEmpty || !editing) return;
    studio.fixed = null;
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
    studio.fixed = null;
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

  Future<void> cover() async {
    pause();
    final selected = await _ask(context, context.tr('Thumbnail'), const [
      ('pose', I.camera, 'Use current view', 'Save this moment and camera'),
      ('file', I.image, 'Choose image', 'Crop a picture from this device'),
      ('auto', I.sparkles, 'Automatic', 'Select a frame as the move changes'),
    ]);
    if (!mounted || selected == null) return;
    try {
      if (selected == 'auto') {
        change(() => move.setCover(null), artwork: true);
      } else {
        if (selected == 'pose' && !ready) {
          context.message('The 3D view is not ready.');
          return;
        }
        final data = selected == 'pose'
            ? await renderCover(
                studio,
                time: clock.value * move.duration,
                camera: studio.recordingView(),
              )
            : await chooseCover();
        if (data == null || !mounted) return;
        change(() => move.setCover(data), artwork: true);
      }
      if (mounted) context.message(context.tr('Thumbnail updated'));
    } catch (_) {
      if (mounted) context.message(context.tr('Could not use that image.'));
    }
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
        if (move.cover == null) {
          if (move.example != null && !orbit.mirrored) {
            final art = await rootBundle.load(lessonArt(move.example!));
            move.setCover(
              art.buffer.asUint8List(art.offsetInBytes, art.lengthInBytes),
              custom: false,
            );
          } else if (ready) {
            final data = await renderCover(studio);
            if (!mounted) return;
            move.setCover(data, custom: false);
            if (widget.editable) save();
          }
        }
        if (!mounted) return;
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

  void duplicate({bool add = false}) {
    final copy = move.copy(mirror: orbit.mirrored)
      ..name = '${move.name} ${context.tr('copy')}';
    if (add) {
      final slide = copy.steps[index].copy()
        ..name = ''
        ..note = '';
      if (slide.hold.released) slide.hold = Hold.empty;
      if (slide.hold == Hold.gather) slide.hold = Hold.chest;
      copy.refreshCover();
      copy.steps.insert(index + 1, slide);
    }
    widget.library.saveMove(copy);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => Practice(
          widget.library,
          copy,
          editable: true,
          initial: add ? index + 1 : index,
        ),
      ),
    );
  }

  Widget toolbar(BuildContext c) => SizedBox(
    height: 44,
    child: Row(
      children: [
        if (editing)
          chip(c, 'Draw path', I.route, pathMode, () {
            select(index);
            changeView(() {
              pathMode = !pathMode;
              if (pathMode) {
                orbit.preset('Above');
                orbit.zoom = .78;
              }
            });
          }),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (name, glyph) in [
                  ('Front', I.user),
                  ('Feet', I.footprints),
                  ('Above', I.scan),
                  ('Side', I.moveRight),
                  ('Behind', I.rotateCw),
                ])
                  TextButton.icon(
                    icon: Icon(glyph, size: 15),
                    onPressed: () => changeView(() => orbit.preset(name)),
                    label: Text(c.tr(name)),
                  ),
                icon(
                  I.zoomOut,
                  'Zoom out',
                  () => changeView(
                    () => orbit.zoom = math.max(.65, orbit.zoom / 1.16),
                  ),
                ),
                icon(
                  I.zoomIn,
                  'Zoom in',
                  () => changeView(
                    () => orbit.zoom = math.min(3.6, orbit.zoom * 1.16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  bool pathMode = false, inStroke = false, bodyOpen = false;
  Offset grab = Offset.zero;
  final ink = <Offset>[];
  final stage = GlobalKey();

  FloorView floor() =>
      studio.fixed ??
      FloorView.at(
        move,
        orbit,
        stage.currentContext!.size!,
        Study(move).sample(clock.value * move.duration, defender: false),
      );

  int? hit(FloorView view, Offset point) {
    final gaps = [
      for (final f in m.feet) (view.project(f.toe) - point).distance,
    ];
    return gaps.reduce(math.min) < 25 ? (gaps.first < gaps.last ? 0 : 1) : null;
  }

  void place(Offset point) {
    if (!editing || playing) return;
    final view = floor();
    final selected = hit(view, point);
    if (!pathMode && selected != null) {
      setState(() => side = selected);
      return;
    }
    final world = view.ground(point);
    if (world == null || world.distance > 2.99) return;
    if (pathMode) {
      ink.add(world);
      finishStroke();
      return;
    }
    studio.fixed = view;
    final delta = world - stanceCentre(m);
    if (m.feet.any((s) => (s.toe + delta).distance > 2.99)) return;
    change(() {
      for (final shoe in m.feet) {
        shoe.toe += delta;
        if (index > 0 && shoe.contact == Contact.pivot)
          shoe.contact = Contact.planted;
      }
    });
  }

  void beginStroke(ScaleStartDetails d) {
    scaleStart = orbit.zoom;
    if (!editing || playing || d.pointerCount > 1) {
      studio.fixed = null;
      return;
    }
    final view = floor(), at = d.localFocalPoint;
    final grip = hit(view, at);
    if (grip == null && !pathMode) {
      studio.fixed = null;
      return;
    }
    studio.fixed = view;
    if (!pathMode) {
      side = grip!;
      grab = m.feet[side].toe - (view.ground(at) ?? m.feet[side].toe);
      dragged = DateTime(0);
    }
  }

  void stroke(ScaleUpdateDetails d) {
    final view = studio.fixed;
    if (view != null && d.pointerCount == 1) {
      final p = view.ground(d.localFocalPoint);
      if (p == null) return;
      if (pathMode) {
        if (p.distance < 2.66 &&
            (ink.isEmpty || (ink.last - p).distance > .046)) {
          setState(() => ink.add(p));
        }
        return;
      }
      final other = m.feet[1 - side].toe;
      final delta = p + grab - other;
      if (delta.distance < .17) return;
      final target = other + delta * math.min(1.0, 1.08 / delta.distance);
      if (target.distance > 2.99) return;
      change(() {
        final shoe = m.feet[side];
        if (index > 0 &&
            shoe.contact == Contact.pivot &&
            (target - move.steps[index - 1].feet[side].toe).distance > .002) {
          shoe.contact = Contact.planted;
        }
        shoe.toe = target;
      }, drag: true);
      inStroke = true;
      return;
    }
    setState(() {
      studio.fixed = null;
      orbit.angle -= d.focalPointDelta.dx * .012;
      orbit.tilt = (orbit.tilt + d.focalPointDelta.dy * .009).clamp(.06, 1.55);
      orbit.zoom = (scaleStart * d.scale).clamp(.65, 3.6);
    });
  }

  void finishStroke() {
    final extra = pathMode ? traceSteps(m, ink) : <Moment>[];
    setState(() {
      if (!inStroke) studio.fixed = null;
      inStroke = false;
      ink.clear();
      dragged = DateTime(0);
    });
    if (extra.isNotEmpty) {
      if (move.steps.length + extra.length > 500) {
        context.message('Too many slides');
        return;
      }
      change(() {
        move.steps.insertAll(index + 1, extra);
        index += extra.length;
        pathMode = false;
      });
      track();
    } else if (widget.editable)
      save();
  }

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
          key: stage,
          onTapUp: (d) => place(d.localPosition),
          onScaleEnd: (_) => finishStroke(),
          onScaleStart: beginStroke,
          dragStartBehavior: DragStartBehavior.down,
          onScaleUpdate: stroke,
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
              if (editing && !playing)
                IgnorePointer(
                  child: CustomPaint(
                    key: const ValueKey('floor handles'),
                    painter: _FloorHandles(
                      move,
                      index,
                      side,
                      studio.fixed,
                      pathMode,
                      [...ink],
                    ),
                  ),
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
                  move.refreshCover();
                  if (orbit.mirrored) {
                    editing = false;
                    pathMode = false;
                  }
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
  Widget transport(BuildContext c, {bool stripVisible = true}) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (loop && (stripVisible || MediaQuery.sizeOf(c).height > 310))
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
      if (stripVisible) slides(c),
    ],
  );
  Widget slides(BuildContext c) => SizedBox(
    height: 56,
    child: Row(
      children: [
        Expanded(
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
                    child: Row(
                      children: [
                        SizedBox(
                          width: 36,
                          height: 38,
                          child: CustomPaint(
                            painter: _FootMap(
                              m,
                              [m],
                              c.language,
                              arrow: active
                                  ? c.colors.onPrimary
                                  : c.colors.primary,
                              selected: side,
                              centre: stanceCentre(m),
                              width: 1.04,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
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
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 4),
        Tooltip(
          message: c.tr('Add slide'),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 46),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: move.steps.length >= 500
                ? null
                : !widget.editable || orbit.mirrored
                ? () => duplicate(add: true)
                : () {
                    setState(() => editing = true);
                    append();
                  },
            icon: const Icon(I.plus, size: 20),
            label: MediaQuery.sizeOf(c).width >= 750
                ? Text(c.tr('Add slide'))
                : const SizedBox.shrink(),
          ),
        ),
      ],
    ),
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
      pathMode = false;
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
      if (small) {
        return Column(
          children: [
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(child: lens(c)),
                        transport(c, stripVisible: false),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: math.min(box.maxWidth * .49, 326),
                    child: Column(
                      children: [
                        toolbar(c),
                        toggles(c),
                        Expanded(child: panel(c)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            slides(c),
          ],
        );
      }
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
                      box.maxHeight - (loop ? 330 : 290),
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
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: heading(
                    m.name.isEmpty ? c.tr('Step {0}', index + 1) : m.name,
                    16,
                  ),
                ),
              ),
              icon(I.image, 'Thumbnail', cover),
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
                c.tr(
                  pathMode
                      ? 'Draw an off-ball route on the floor'
                      : 'Tap to move · Drag a toe to step',
                ),
                style: TextStyle(
                  fontSize: 13,
                  color: c.colors.onSurfaceVariant,
                ),
              ),
              gap,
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
              adjust(
                'Time',
                m.seconds,
                .12,
                3,
                (v) => m.seconds = v,
                divisions: 288,
                value: '${m.seconds.toStringAsFixed(2)} s',
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: label('Body'),
                trailing: Icon(
                  bodyOpen ? I.chevronUp : I.chevronDown,
                  size: 18,
                ),
                onTap: () => setState(() => bodyOpen = !bodyOpen),
              ),
              if (bodyOpen) ...[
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
              ],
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

class _FloorHandles extends CustomPainter {
  final Exercise move;
  final int index, side;
  final FloorView? fixed;
  final bool pathMode;
  final List<Offset> ink;
  _FloorHandles(
    this.move,
    this.index,
    this.side,
    this.fixed,
    this.pathMode,
    this.ink,
  );
  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide <= 1) return;
    final m = move.steps[index];
    final view =
        fixed ??
        FloorView.at(
          move,
          move.view,
          size,
          Study(move).sample(move.at(index), defender: false),
        );
    final paint = Paint();
    if (move.steps.length > 1) {
      final route = Path()
        ..addPolygon([
          for (final step in move.steps) view.project(stanceCentre(step)),
        ], false);
      canvas.drawPath(
        route,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0x99ffffff),
      );
      paint.style = PaintingStyle.fill;
    }
    if (pathMode || ink.isNotEmpty) {
      final path = Path();
      final points = [stanceCentre(m), ...ink];
      final line = Track.line(points);
      path.addPolygon(line.samples.map(view.project).toList(), false);
      canvas.drawPath(
        path,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..color = Colors.white
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawPath(
        path,
        paint
          ..strokeWidth = 3
          ..color = const Color(0xff126451),
      );
      paint.style = PaintingStyle.fill;
      for (final p in [points.first, points.last]) {
        canvas.drawCircle(view.project(p), 8, paint..color = Colors.white);
        canvas.drawCircle(
          view.project(p),
          6,
          paint..color = const Color(0xff126451),
        );
      }
    } else {
      for (int i = 0; i < 2; i++) {
        final p = view.project(m.feet[i].toe);
        canvas.drawCircle(p, i == side ? 10 : 7, paint..color = Colors.white);
        canvas.drawCircle(p, i == side ? 8 : 5, paint..color = shoes[i]);
        if (i == side) canvas.drawCircle(p, 3, paint..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_FloorHandles old) => true;
}
