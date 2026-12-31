part of 'main.dart';

/// Runs a practice at the side of the court: a timer that can be read from
/// afar, what is on, what comes next, and a whistle when the time is up.
class Courtsider extends StatefulWidget {
  final Plan plan;
  final Sources from;
  const Courtsider(this.plan, this.from, {super.key});
  @override
  State<Courtsider> createState() => _Courtsider();
}

class _Courtsider extends State<Courtsider>
    with SingleTickerProviderStateMixin {
  late final List<Round> rounds = widget.plan.rounds;
  int index = 0;

  /// What the current round has left, below zero when it runs over. While the
  /// clock runs, [due] says it instead, so that a locked phone loses no time.
  late Duration rest = Duration(minutes: rounds.first.minutes);
  DateTime? due;
  bool sound = true, finished = false;
  Timer? pulse;
  final keys = FocusNode(debugLabel: 'courtside');

  Round get round => rounds[index];
  bool get running => due != null;
  Duration get left => due?.difference(DateTime.now()) ?? rest;

  @override
  void initState() {
    super.initState();
    Awake.hold();
    resume();
  }

  @override
  void dispose() {
    pulse?.cancel();
    keys.dispose();
    Awake.release();
    super.dispose();
  }

  bool warned = false, blown = false;
  void beat() {
    final now = left;
    if (sound && !warned && now <= const Duration(seconds: 10)) {
      warned = true;
      if (now > const Duration(seconds: 1)) Whistle.play(long: false);
    }
    if (!blown && now <= Duration.zero) {
      blown = true;
      // Not an hour later, when a sleeping phone wakes up.
      if (sound && now > const Duration(seconds: -20)) Whistle.play();
    }
    if (mounted) setState(() {});
  }

  void resume() {
    due = DateTime.now().add(rest);
    pulse?.cancel();
    pulse = Timer.periodic(const Duration(milliseconds: 200), (_) => beat());
  }

  void pause() {
    rest = left;
    due = null;
    pulse?.cancel();
  }

  void toggle() => setState(() => running ? pause() : resume());

  void go(int to) {
    if (to < 0) return;
    if (to >= rounds.length) {
      pause();
      if (sound) Whistle.play();
      return setState(() => finished = true);
    }
    final ran = running || finished;
    setState(() {
      finished = false;
      index = to;
      rest = Duration(minutes: round.minutes);
      warned = blown = false;
      due = null;
      if (ran) resume();
    });
  }

  void more(int minutes) => setState(() {
    final extra = Duration(minutes: minutes);
    if (due case final d?) {
      due = d.add(extra);
    } else {
      rest += extra;
    }
    if (left > const Duration(seconds: 10)) warned = false;
    if (left > Duration.zero) blown = false;
  });

  /// Minutes and seconds, with a plus when it runs over.
  static String clock(Duration d) {
    // Rounded up, so that 10 minutes begin with 10:00 and end at 0:00.
    final s = (d.inMilliseconds / 1000).ceil(), n = s.abs();
    return '${s < 0 ? '+' : ''}${n ~/ 60}:${'${n % 60}'.padLeft(2, '0')}';
  }

  Future<void> leave() async {
    if (finished ||
        await confirm(
          context,
          'Stop this practice?',
          'The plan stays as it is.',
          act: 'Stop',
        )) {
      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> show(Activity a) async {
    await widget.from.show(context, a);
    if (mounted) setState(() {});
  }

  Widget button(
    IconData glyph,
    String tip,
    VoidCallback? tap, {
    bool main = false,
  }) => Builder(
    builder: (c) => IconButton(
      tooltip: c.tr(tip),
      onPressed: tap,
      iconSize: main ? 38 : 28,
      style: IconButton.styleFrom(
        fixedSize: Size.square(main ? 84 : 64),
        backgroundColor: main
            ? c.colors.primary
            : c.colors.surfaceContainerHigh,
        foregroundColor: main ? c.colors.onPrimary : c.colors.onSurface,
      ),
      icon: Icon(glyph),
    ),
  );

  Widget activity(BuildContext c, Activity a, double scale) {
    final from = widget.from;
    final can = a.topic != Topic.other && !from.lost(a);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (a.group.isNotEmpty)
                  Text(
                    a.group,
                    style: TextStyle(
                      fontSize: 17 * scale,
                      fontWeight: FontWeight.w700,
                      color: c.colors.primary,
                    ),
                  ),
                heading(from.name(a), 28 * scale, 3),
                if (a.dose case final d?)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      d.told((k, [a]) => c.tr(k, a)),
                      style: TextStyle(
                        fontSize: 18 * scale,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (a.note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(a.note, style: TextStyle(fontSize: 18 * scale)),
                  ),
                if (a.gear.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      c.tr('Bring: {0}', a.gear),
                      style: TextStyle(
                        fontSize: 16 * scale,
                        color: c.colors.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (can) ...[
            const SizedBox(width: 14),
            Semantics(
              button: true,
              label: c.tr(a.dose == null ? 'Look at it' : 'Start the drill'),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => show(a),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 132 * scale,
                      height: 84 * scale,
                      child: activityPicture(c, from, a),
                    ),
                    CircleAvatar(
                      radius: 17 * scale,
                      backgroundColor: c.colors.primary,
                      foregroundColor: c.colors.onPrimary,
                      child: Icon(I.play, size: 17 * scale),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final size = MediaQuery.sizeOf(c), wide = size.width > size.height;
    final time = left, over = time < Duration.zero;
    final total = Duration(minutes: round.minutes);
    final next = index + 1 < rounds.length ? rounds[index + 1] : null;
    final scale = (size.shortestSide / 420).clamp(.8, 1.7);
    // What the rest of the practice takes, from where it is now.
    final ahead =
        (over ? Duration.zero : time) +
        Duration(minutes: widget.plan.minutes - round.end);
    final ends = TimeOfDay.fromDateTime(DateTime.now().add(ahead)).format(c);

    final timer = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: FittedBox(
            child: Text(
              clock(time),
              style: TextStyle(
                fontFamily: 'Bricolage',
                fontSize: 220,
                height: 1.05,
                fontWeight: FontWeight.w700,
                color: over
                    ? c.colors.error
                    : running
                    ? c.colors.onSurface
                    : c.colors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            minHeight: 12,
            value: (1 - time.inMilliseconds / total.inMilliseconds).clamp(
              0.0,
              1.0,
            ),
            color: over ? c.colors.error : c.colors.primary,
            backgroundColor: c.colors.surfaceContainerHigh,
          ),
        ),
        SizedBox(height: 16 * scale),
        FittedBox(
          child: Row(
            children: [
              button(
                I.skipBack,
                'Previous activity',
                index == 0 ? null : () => go(index - 1),
              ),
              const SizedBox(width: 12),
              button(
                running ? I.pause : I.play,
                running ? 'Pause' : 'Go on',
                toggle,
                main: true,
              ),
              const SizedBox(width: 12),
              button(
                next == null ? I.check : I.skipForward,
                next == null ? 'Finish practice' : 'Next activity',
                () => go(index + 1),
              ),
              const SizedBox(width: 20),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(64, 64),
                  backgroundColor: c.colors.surfaceContainerHigh,
                  foregroundColor: c.colors.onSurface,
                  shape: const StadiumBorder(),
                ),
                onPressed: () => more(1),
                child: Text(
                  c.tr('+1 min'),
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final now = ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final a in round.activities) activity(c, a, scale),
        const Divider(height: 28),
        if (next == null)
          Text(
            c.tr('This is the last activity.'),
            style: TextStyle(
              fontSize: 17 * scale,
              color: c.colors.onSurfaceVariant,
            ),
          )
        else
          for (final (i, a) in next.activities.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '${i == 0 ? c.tr('Next') : ' '}: '
                '${widget.from.name(a)}, ${c.tr('{0} min', a.minutes)}'
                '${a.group.isEmpty ? '' : ' (${a.group})'}',
                style: TextStyle(
                  fontSize: 19 * scale,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
      ],
    );
    return Shortcut(
      node: keys,
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): toggle,
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            go(index + 1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            go(index - 1),
        const SingleActivator(LogicalKeyboardKey.escape): leave,
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (gone, _) {
          if (!gone) leave();
        },
        child: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          finished
                              ? widget.plan.name
                              : '${widget.plan.name}  ·  ${index + 1}/${rounds.length}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (!finished) ...[
                        quiet(c, c.tr('Ends at {0}', ends)),
                        gap,
                      ],
                      icon(
                        sound ? I.volume2 : I.volumeX,
                        sound ? 'Sound is on' : 'Sound is off',
                        () => setState(() => sound = !sound),
                      ),
                      icon(I.x, 'Stop', leave),
                    ],
                  ),
                  gap,
                  Expanded(
                    child: finished
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  I.check,
                                  size: 54,
                                  color: c.colors.primary,
                                ),
                                gap,
                                heading(c.tr('Practice finished'), 30, 2),
                                const SizedBox(height: 18),
                                FilledButton(
                                  onPressed: leave,
                                  child: Text(c.tr('Done')),
                                ),
                              ],
                            ),
                          )
                        : wide
                        ? Row(
                            children: [
                              Expanded(flex: 5, child: timer),
                              const SizedBox(width: 28),
                              Expanded(flex: 4, child: now),
                            ],
                          )
                        : Column(
                            children: [
                              Expanded(flex: 5, child: timer),
                              const SizedBox(height: 22),
                              Expanded(flex: 4, child: now),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
