part of 'main.dart';

/// Every move there is but [except], and the usual mistakes.
Future<Exercise?> chooseMove(
  BuildContext context,
  Library library,
  Exercise except,
) {
  final own = [
    for (final m in library.moves.read())
      if (m.id != except.id) m,
  ];
  final ready = [for (final m in footworkLessons()) m.speak(context.tr)];
  final wrong = [
    for (int i = 0; i < mistakes; i++) mistakeOf(i)!.speak(context.tr),
  ];
  return showDialog<Exercise>(
    context: context,
    builder: (d) => AlertDialog(
      title: heading(d.tr('Compare with'), 20, 3),
      contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      content: SizedBox(
        width: 380,
        height: 460,
        child: ListView(
          children: [
            for (final (name, moves) in [
              ('My moves', own),
              ('Lessons', ready),
              ('Common mistakes', wrong),
            ])
              if (moves.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: label(name),
                ),
                for (final (i, m) in moves.indexed)
                  if (m.example == null || m.example != except.example)
                    ListTile(
                      dense: true,
                      title: Text(m.name),
                      subtitle: moves == wrong ? Text(ready[i].name) : null,
                      onTap: () => Navigator.pop(d, m),
                    ),
              ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: Text(d.tr('Cancel')),
        ),
      ],
    ),
  );
}

/// Two moves side by side, step by step.
class Compare extends StatefulWidget {
  final Library library;
  final Exercise move, other;

  /// Whether [other] is [move] done wrong.
  final bool wrong;
  final Studio? host;
  const Compare(
    this.library,
    this.move,
    this.other, {
    this.wrong = false,
    this.host,
    super.key,
  });
  @override
  State<Compare> createState() => _Compare();
}

class _Compare extends State<Compare>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final clock = AnimationController(vsync: this)..addListener(advance);
  late final Orbit orbit = widget.move.view.copy()
    ..defender = false
    ..loop = false;

  /// The loaded scenes: those of the page before, or its own.
  late final stage =
      widget.host ?? Studio(widget.move, orbit, dark: context.dark);
  late Exercise other = widget.other;
  late bool wrong = widget.wrong;
  late Duel duel = make();
  bool ready = false, failed = false, playing = false, loop = false;
  double scaleStart = 1;
  int index = 0;

  Duel make({bool together = true}) => Duel(
    widget.move,
    other,
    orbit,
    wrong: wrong,
    together: together,
    host: stage,
    language: context.language,
    dark: context.dark,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ready = widget.host != null;
    if (!ready) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          await stage.prepare(live: true);
          if (!mounted) return stage.dispose();
          setState(() => ready = true);
          await stage.warm();
          if (mounted) setState(() {});
        } catch (_) {
          if (mounted) setState(() => failed = true);
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && playing) pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock.dispose();
    if (ready && widget.host == null) stage.dispose();
    super.dispose();
  }

  void advance() {
    final i = duel.step(clock.value * duel.length);
    if (i != index) setState(() => index = i);
    if (!playing || clock.value < 1 - 1e-6) return;
    if (loop) {
      clock.value = 0;
      play();
    } else {
      setState(() => playing = false);
    }
  }

  void play() {
    if (clock.value >= 1) clock.value = 0;
    setState(() => playing = true);
    clock.animateTo(
      1,
      duration: Duration(
        microseconds: ((1 - clock.value) * duel.length * 1e6 / orbit.speed)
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

  /// To the start of step [i], as the longer of both counts it.
  void select(int i) {
    i = i.clamp(0, duel.count - 1);
    if (duel.together) return seek(duel.start(i) / duel.length);
    final long = duel.left.duration >= duel.right.duration
        ? duel.left
        : duel.right;
    seek(long.at(math.min(i, long.steps.length - 1)) / duel.length);
  }

  void swap(Duel next) {
    final step = index;
    pause();
    setState(() => duel = next);
    select(step);
  }

  Future<void> choose() async {
    pause();
    final m = await chooseMove(context, widget.library, widget.move);
    if (!mounted || m == null) return;
    other = m;
    // Back to the usual mistake of this lesson.
    final usual = mistakeOf(widget.move.example)?.speak(context.tr);
    wrong = usual?.name == m.name;
    swap(make(together: duel.together));
  }

  Future<void> send() async {
    pause();
    if (!ready) return context.message('The 3D view is not ready.');
    final settings = await showDialog<(Orbit, double, Shape)>(
      context: context,
      builder: (_) => FilmDialog(
        (canvas, size, at, ratio, view) =>
            duel.paint(canvas, size, at * duel.length, ratio, preview: view),
        duel.length,
        orbit.copy(),
        clock.value,
        orbit.speed,
        ready: duel.ready,
      ),
    );
    if (!mounted || settings == null) return;
    final now = duel, language = context.language;
    await shareFilm(
      context,
      widget.library,
      '${now.left.name} – ${now.right.name}',
      shape: settings.$3,
      () => Duel(
        now.left,
        now.right,
        settings.$1,
        wrong: now.wrong,
        together: now.together,
        speed: settings.$2,
        language: language,
      ),
    );
  }

  Widget lens(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: ColoredBox(
      color: c.colors.surfaceContainerHigh,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            onPointerSignal: (e) {
              if (e is PointerScrollEvent) {
                setState(
                  () => orbit.zoom =
                      (orbit.zoom * math.exp(-e.scrollDelta.dy * .0019)).clamp(
                        .65,
                        3.6,
                      ),
                );
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (_) => scaleStart = orbit.zoom,
              onScaleUpdate: (d) => setState(() {
                orbit.angle -= d.focalPointDelta.dx * .012;
                orbit.tilt = (orbit.tilt + d.focalPointDelta.dy * .009).clamp(
                  .06,
                  1.55,
                );
                if (d.pointerCount > 1) {
                  orbit.zoom = (scaleStart * d.scale).clamp(.65, 3.6);
                }
              }),
              child: ready
                  ? CloseupView(duel, clock)
                  : Center(
                      child: failed
                          ? label('This device cannot show 3D')
                          : const CircularProgressIndicator(),
                    ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            top: 8,
            child: ViewBar(
              duel,
              change: setState,
              look: (name) => setState(() => orbit.preset(name)),
              restyle: (style) => setState(() => orbit.style = style),
              cameras: const {
                'Front': I.user,
                'Side': I.moveRight,
                'Behind': I.rotateCw,
                'Above': I.scan,
                'Feet': I.footprints,
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget controls(BuildContext c) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        height: 42,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final (name, glyph, on, tap)
                in <(String, IconData, bool, VoidCallback)>[
                  (
                    'Step by step',
                    I.listChecks,
                    duel.together,
                    () => swap(make(together: !duel.together)),
                  ),
                  ('Another move', I.columns2, false, choose),
                  (
                    'Guides',
                    I.compass,
                    orbit.guides,
                    () => setState(() => orbit.guides = !orbit.guides),
                  ),
                  (
                    'Mirror',
                    I.flipHorizontal2,
                    orbit.mirrored,
                    () => setState(() => orbit.mirrored = !orbit.mirrored),
                  ),
                ])
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: chip(c, name, glyph, on, tap),
              ),
          ],
        ),
      ),
      Row(
        children: [
          icon(I.skipBack, 'Previous step', () => select(index - 1)),
          IconButton.filled(
            style: IconButton.styleFrom(foregroundColor: c.colors.onPrimary),
            tooltip: c.tr(playing ? 'Pause' : 'Play'),
            onPressed: playing ? pause : play,
            icon: Icon(playing ? I.pause : I.play, size: 18),
          ),
          icon(I.skipForward, 'Next step', () => select(index + 1)),
          Expanded(
            child: AnimatedBuilder(
              animation: clock,
              builder: (_, _) => Slider(value: clock.value, onChanged: seek),
            ),
          ),
          repeatButton(c, loop, () => setState(() => loop = !loop)),
          rates(orbit.speed, (v) {
            setState(() => orbit.speed = v);
            if (playing) play();
          }, speeds: viewSpeeds),
        ],
      ),
    ],
  );

  Widget note(BuildContext c, Exercise m) {
    final done = index >= m.steps.length;
    final step = m.steps[math.min(index, m.steps.length - 1)];
    final slip = travel(m), bad = wrong && m == other;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          m.name,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: bad ? c.colors.error : c.colors.primary,
          ),
        ),
        const SizedBox(height: 4),
        if (bad && m.description.isNotEmpty) ...[
          Text(m.description),
          const SizedBox(height: 4),
        ],
        Text(
          done
              ? c.tr('Finished')
              : [
                  step.name.isEmpty ? c.tr('Step {0}', index + 1) : step.name,
                  if (step.note.isNotEmpty) step.note,
                ].join(' · '),
          style: TextStyle(color: c.colors.onSurfaceVariant),
        ),
        if (slip != null && index == slip.step) ...[
          const SizedBox(height: 4),
          Text(c.tr(slip.text), style: TextStyle(color: c.colors.error)),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Material(
            color: c.colors.surfaceContainer,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: Row(
                children: [
                  icon(I.arrowLeft, 'Back', () => Navigator.maybePop(c)),
                  Expanded(child: heading(c.tr('Compare'), 18)),
                  icon(I.share2, 'Share animation', send),
                ],
              ),
            ),
          ),
          const Divider(),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) {
                final low = box.maxHeight < 430;
                final notes = SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: low
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            note(c, widget.move),
                            const SizedBox(height: 12),
                            note(c, other),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: note(c, widget.move)),
                            const SizedBox(width: 16),
                            Expanded(child: note(c, other)),
                          ],
                        ),
                );
                return Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  child: low
                      ? Row(
                          children: [
                            Expanded(child: lens(c)),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: math.min(box.maxWidth * .42, 330),
                              child: Column(
                                children: [
                                  controls(c),
                                  Expanded(child: notes),
                                ],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(child: lens(c)),
                            gap,
                            controls(c),
                            SizedBox(
                              height: math.min(170, box.maxHeight * .24),
                              child: notes,
                            ),
                          ],
                        ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
