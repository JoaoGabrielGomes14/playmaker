part of 'main.dart';

/// A number with a button on each side.
Widget stepper(
  BuildContext c,
  String name,
  String text,
  VoidCallback? less,
  VoidCallback? more,
) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 2),
  child: Row(
    children: [
      Expanded(child: label(name)),
      icon(I.minus, 'Less', less),
      SizedBox(
        width: 64,
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 1,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
      icon(I.plus, 'More', more),
    ],
  ),
);

/// Sets, repetitions or time, rest and hands.
class DoseForm extends StatelessWidget {
  final Dose dose;

  /// Seconds the movement takes once.
  final double once;
  final VoidCallback changed;
  const DoseForm(this.dose, this.once, this.changed, {super.key});

  @override
  Widget build(BuildContext c) {
    Widget number(
      String name,
      String text,
      int value,
      int low,
      int high,
      ValueChanged<int> set, [
      int by = 1,
    ]) {
      void to(int v) {
        set(v.clamp(low, high));
        changed();
      }

      return stepper(
        c,
        name,
        text,
        value > low ? () => to(((value - 1) ~/ by) * by) : null,
        value < high ? () => to((value ~/ by + 1) * by) : null,
      );
    }

    Widget pick(
      String name,
      List<String> names,
      String value,
      ValueChanged<String> set,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(flex: 4, child: label(name)),
          Flexible(
            flex: 9,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: steps(c, names, value, (v) {
                  set(v);
                  changed();
                }),
              ),
            ),
          ),
        ],
      ),
    );
    final d = dose;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        number(
          'Sets',
          '${d.sets}',
          d.sets,
          1,
          Dose.most.sets,
          (v) => d.sets = v,
        ),
        pick(
          'Count',
          const ['Repetitions', 'Time'],
          d.timed ? 'Time' : 'Repetitions',
          (v) => d.timed = v == 'Time',
        ),
        if (d.timed)
          number(
            'Time per set',
            c.tr('{0} s', d.seconds),
            d.seconds,
            5,
            Dose.most.seconds,
            (v) => d.seconds = v,
            5,
          )
        else
          number(
            'Repetitions per set',
            '${d.reps}',
            d.reps,
            1,
            Dose.most.reps,
            (v) => d.reps = v,
          ),
        number(
          'Rest',
          c.tr('{0} s', d.rest),
          d.rest,
          0,
          Dose.most.rest,
          (v) => d.rest = v,
          5,
        ),
        pick(
          'Starting hand',
          [for (final h in Hands.values) h.label],
          d.hands.label,
          (v) => d.hands = Hands.values.firstWhere((h) => h.label == v),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: quiet(c, c.tr('Takes about {0} min', d.minutes(once))),
        ),
      ],
    );
  }
}

/// Asks how much, then starts.
Future<Dose?> askDose(BuildContext c, Dose from, double once) {
  final dose = from.copy();
  return showDialog<Dose>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, update) => AlertDialog(
        title: heading(d.tr('Practise as a drill'), 20, 2),
        contentPadding: const EdgeInsets.fromLTRB(22, 14, 16, 4),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: DoseForm(dose, once, () => update(() {})),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(d.tr('Cancel')),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(d, dose),
            icon: const Icon(I.play, size: 16),
            label: Text(d.tr('Start')),
          ),
        ],
      ),
    ),
  );
}

/// Runs a drill: the movement again and again to follow, the count, the rest
/// and a whistle, to be read from the floor.
class Drilling extends StatefulWidget {
  final Routine routine;
  final Dose dose;
  const Drilling(this.routine, this.dose, {super.key});
  @override
  State<Drilling> createState() => _Drilling();
}

class _Drilling extends State<Drilling>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  /// The movement for each hand, the right one first.
  late final sides = () {
    final r = widget.routine.copy();
    return r.leftHanded ? [r.mirrored(), r] : [r, r.mirrored()];
  }();
  late final Courtside court = Courtside(
    sides[bouts.first.left ? 1 : 0],
    view: () {
      final v = widget.routine.view.copy()..loop = false;
      if (v.focus == 'court') v.preset('Behind');
      return v;
    }(),
    dark: context.dark,
  );
  late final double length = Motion(sides.first).total;
  double get once => length / rate;
  late double rate = widget.routine.view.speed;
  late List<Bout> bouts = widget.dose.bouts(once);
  int index = 0;
  Bout get bout => bouts[index];

  /// How far the stretch is, and the movement within it.
  late final time = AnimationController(vsync: this)
    ..addListener(beat)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) go(index + 1);
    });
  late final clock = AnimationController(vsync: this);
  bool ready = false, failed = false, running = true, finished = false;
  bool sound = true;
  int warned = 0;
  final keys = FocusNode(debugLabel: 'drill');

  double get left => bout.seconds * (1 - time.value);

  /// Repetitions that are done.
  int get done => widget.dose.timed || !bout.works
      ? 0
      : (time.value * widget.dose.reps + 1e-6).floor();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Awake.hold();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await court.prepare(live: true);
        if (!mounted) return court.dispose();
        setState(() => ready = true);
      } catch (_) {
        if (mounted) setState(() => failed = true);
      }
      // The count works without a picture too.
      if (mounted && running && !finished) begin();
      await Future.delayed(const Duration(milliseconds: 600));
      if (ready && mounted) await court.warm();
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Nobody follows a drill that is not on the screen.
    if (state == AppLifecycleState.paused && running) toggle();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Awake.release();
    keys.dispose();
    time.dispose();
    clock.dispose();
    if (ready) court.dispose();
    super.dispose();
  }

  void beat() {
    if (bout.works || !sound || !running) return;
    // Three beeps before it goes on.
    final n = left.ceil();
    if (n <= 3 && n >= 1 && warned != n && bout.seconds > 3) {
      warned = n;
      Whistle.play(long: false);
    }
  }

  /// Runs the stretch from where it is.
  void begin() {
    time.duration = Duration(microseconds: (bout.seconds * 1e6).round());
    time.forward();
    if (bout.works) {
      clock.repeat(period: Duration(microseconds: (once * 1e6).round()));
    }
  }

  void go(int to) {
    if (to < 0 || finished && to >= bouts.length) return;
    clock.stop();
    if (to >= bouts.length) {
      time.stop();
      if (sound) Whistle.play();
      return setState(() {
        finished = true;
        running = false;
      });
    }
    final before = finished ? null : bout;
    setState(() {
      finished = false;
      index = to;
      warned = 0;
      final side = sides[bout.left ? 1 : 0];
      if (court.routine != side) {
        court
          ..routine = side
          ..refresh();
      }
    });
    time.value = 0;
    clock.value = 0;
    if (sound && running && (bout.works || before != null && before.works)) {
      Whistle.play();
    }
    if (running) begin();
  }

  void toggle() {
    if (finished) return again();
    setState(() => running = !running);
    if (running) return begin();
    time.stop();
    clock.stop();
  }

  /// From one work stretch to another, over the pauses.
  void jump(int way) {
    if (finished) return;
    var to = index + way;
    // Back goes to the start of this one first.
    if (way < 0 && bout.works && time.value * bout.seconds > 2) to = index;
    while (to > 0 && to < bouts.length && !bouts[to].works) {
      to += way;
    }
    if (to >= 0) go(to);
  }

  void again() {
    running = true;
    go(0);
  }

  void pace(double to) {
    final at = time.value;
    setState(() {
      rate = to;
      bouts = widget.dose.bouts(once);
    });
    if (!running) return;
    time
      ..stop()
      ..value = at;
    clock.stop();
    begin();
  }

  String hand(BuildContext c) => c.tr(bout.left ? 'Left hand' : 'Right hand');

  static String span(double seconds) {
    final s = math.max(0, seconds).ceil();
    return s < 60 ? '$s' : '${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')}';
  }

  /// The number that is read from the floor.
  Widget figure(BuildContext c) => AnimatedBuilder(
    animation: time,
    builder: (_, _) {
      final d = widget.dose, reps = bout.works && !d.timed;
      final big = TextStyle(
        fontFamily: 'Bricolage',
        fontSize: 120,
        height: 1,
        fontWeight: FontWeight.w700,
        color: bout.works ? c.colors.onSurface : c.colors.primary,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
      return Semantics(
        label: reps
            ? c.tr('{0} of {1} repetitions', done, d.reps)
            : c.tr('{0} s', left.ceil()),
        excludeSemantics: true,
        child: FittedBox(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: reps ? '${math.min(d.reps, done + 1)}' : span(left),
                ),
                if (reps)
                  TextSpan(
                    text: ' / ${d.reps}',
                    style: TextStyle(
                      fontSize: 58,
                      color: c.colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            style: big,
          ),
        ),
      );
    },
  );

  Widget board(BuildContext c) {
    final d = widget.dose;
    if (finished) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(I.check, size: 46, color: c.colors.primary),
              gap,
              heading(c.tr('Drill finished'), 26, 2),
              const SizedBox(height: 4),
              Text(d.told((k, [a]) => c.tr(k, a)), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: again,
                    icon: const Icon(I.rotateCcw, size: 16),
                    label: Text(c.tr('Again')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(c.tr('Done')),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    final what = switch (bout.spell) {
      Spell.ready => 'Get ready',
      Spell.rest => 'Rest',
      Spell.change => 'Change hands',
      Spell.work => null,
    };
    Widget button(
      IconData glyph,
      String tip,
      VoidCallback? tap, {
      bool main = false,
    }) => IconButton(
      tooltip: c.tr(tip),
      onPressed: tap,
      iconSize: main ? 30 : 22,
      style: IconButton.styleFrom(
        fixedSize: Size.square(main ? 68 : 52),
        backgroundColor: main
            ? c.colors.primary
            : c.colors.surfaceContainerHigh,
        foregroundColor: main ? c.colors.onPrimary : c.colors.onSurface,
      ),
      icon: Icon(glyph),
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: heading(
            [
              c.tr('Set {0} of {1}', bout.set + 1, d.sets),
              hand(c),
            ].join('  ·  '),
            21,
          ),
        ),
        Text(
          what == null ? '' : c.tr(what),
          maxLines: 1,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: c.colors.primary,
          ),
        ),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 170),
            child: figure(c),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: time,
          builder: (_, _) => ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              minHeight: 9,
              value: bout.works ? time.value : 1 - time.value,
              color: c.colors.primary,
              backgroundColor: c.colors.surfaceContainerHigh,
            ),
          ),
        ),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              button(I.skipBack, 'Previous set', () => jump(-1)),
              const SizedBox(width: 12),
              button(
                running ? I.pause : I.play,
                running ? 'Pause' : 'Go on',
                toggle,
                main: true,
              ),
              const SizedBox(width: 12),
              button(I.skipForward, 'Next set', () => jump(1)),
            ],
          ),
        ),
      ],
    );
  }

  Widget picture(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: ColoredBox(
      color: c.colors.surfaceContainerHigh,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ready)
            CloseupView(court, clock)
          else
            Center(
              child: failed
                  ? label('This device cannot show 3D')
                  : const CircularProgressIndicator(),
            ),
          Positioned(
            left: 8,
            right: 8,
            top: 8,
            child: ViewBar(
              court,
              change: setState,
              look: (v) => setState(() => court.view.preset(v)),
              restyle: (v) => setState(() => court.view.style = v),
              cameras: const {
                'Front': I.user,
                'Side': I.moveRight,
                'Behind': I.rotateCw,
                'Above': I.scan,
                'Feet': I.footprints,
                'Hands': I.hand,
              },
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext c) => Shortcut(
    node: keys,
    bindings: {
      const SingleActivator(LogicalKeyboardKey.space): toggle,
      const SingleActivator(LogicalKeyboardKey.arrowRight): () => jump(1),
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () => jump(-1),
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          Navigator.maybePop(context),
    },
    child: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: Column(
            children: [
              Row(
                children: [
                  icon(I.arrowLeft, 'Back', () => Navigator.maybePop(context)),
                  Expanded(child: heading(widget.routine.name, 18)),
                  rates(rate, pace, speeds: viewSpeeds),
                  icon(
                    sound ? I.volume2 : I.volumeX,
                    sound ? 'Sound is on' : 'Sound is off',
                    () => setState(() => sound = !sound),
                  ),
                ],
              ),
              gap,
              Expanded(
                child: LayoutBuilder(
                  builder: (c, box) => box.maxWidth > box.maxHeight * 1.1
                      ? Row(
                          children: [
                            Expanded(flex: 13, child: picture(c)),
                            const SizedBox(width: 18),
                            Expanded(flex: 8, child: board(c)),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(flex: 11, child: picture(c)),
                            const SizedBox(height: 14),
                            Expanded(flex: 9, child: board(c)),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
