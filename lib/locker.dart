part of 'main.dart';

/// The app of a player: plays and moves to watch, and quizzes about them.
/// Nothing in here changes anything the coach made.
class Locker extends StatefulWidget {
  final Library library;
  final String query;

  /// The search field and the menu of the page around it.
  final Widget field;
  final Widget menu;
  final Future<void> Function() open, scan;
  const Locker(
    this.library, {
    required this.query,
    required this.field,
    required this.menu,
    required this.open,
    required this.scan,
    super.key,
  });
  @override
  State<Locker> createState() => _Locker();
}

class _Locker extends State<Locker> {
  Library get lib => widget.library;
  String part = 'Plays', folder = '', number = _anyone;
  static const _anyone = 'Everyone';
  late var scores = lib.readScores();

  /// The questions of a play, made once.
  final _asks = <String, (int, String, List<Question>)>{};
  List<Question> asks(Play p) {
    final old = _asks[p.id];
    if (old != null && old.$1 == p.changed && old.$2 == number) return old.$3;
    final List<Question> list;
    try {
      list = questions(p, only: number == _anyone ? null : number);
    } catch (_) {
      return const [];
    }
    _asks[p.id] = (p.changed, number, list);
    return list;
  }

  void show(Play p) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => Playback(p, lib, sample: true)),
  );

  Future<void> quiz(List<Play> plays, String name) async {
    final all = [for (final p in plays) ...asks(p)];
    if (all.isEmpty) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => QuizPage(lib, name, all)),
    );
    if (mounted) setState(() => scores = lib.readScores());
  }

  Widget card(Play p) {
    final c = context, list = asks(p);
    final known = lib.known(list, scores);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              button: true,
              label: '${p.name}. ${c.tr('Watch')}',
              child: InkWell(
                onTap: () => show(p),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    diagram(
                      Board(
                        p,
                        TransitionPlan(p.slides.first),
                        preview: true,
                        dark: c.dark,
                      ),
                    ),
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: c.colors.surface.withValues(alpha: .92),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(I.play, size: 16, color: c.colors.primary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 58,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      p.name,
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
                      list.isEmpty
                          ? c.tr('No questions')
                          : c.tr('Known: {0} of {1}', known, list.length),
                    ),
                  ],
                ),
              ),
              if (list.isNotEmpty) ...[
                gap,
                known == list.length
                    ? OutlinedButton.icon(
                        onPressed: () => quiz([p], p.name),
                        icon: const Icon(I.check, size: 15),
                        label: Text(c.tr('Quiz')),
                      )
                    : FilledButton.tonal(
                        onPressed: () => quiz([p], p.name),
                        child: Text(c.tr('Quiz')),
                      ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget plays(BuildContext c) {
    final terms = Filed.terms(widget.query);
    final folders = {
      for (final p in lib.plays)
        if (p.folder.isNotEmpty) p.folder,
    }.toList()..sort(byName);
    if (!folders.contains(folder)) folder = '';
    final list = [
      for (final p in lib.plays)
        if ((folder.isEmpty || p.folder == folder) && p.matches(terms)) p,
    ]..sort((a, b) => byName(a.name, b.name));
    final numbers = {
      for (final p in lib.plays)
        for (final x in p.slides.first.items)
          if (x.kind == 'Attack' && x.number.trim().isNotEmpty) x.number,
    }.toList()..sort(byName);
    if (number != _anyone && !numbers.contains(number)) number = _anyone;
    final some = list.any((p) => asks(p).isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilledButton.icon(
                onPressed: some ? () => quiz(list, c.tr('Quiz')) : null,
                icon: const Icon(I.circleQuestionMark, size: 17),
                label: Text(c.tr('Quiz me')),
              ),
              gap,
              if (numbers.length > 1)
                picker(
                  c,
                  'I play',
                  [_anyone, ...numbers],
                  number,
                  (v) => setState(() => number = v),
                ),
              if (folders.isNotEmpty) ...[
                gap,
                picker(
                  c,
                  'Folder',
                  ['All folders', ...folders],
                  folder.isEmpty ? 'All folders' : folder,
                  (v) => setState(() => folder = v == 'All folders' ? '' : v),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Icon(
                          lib.plays.isEmpty ? I.bookOpen : I.search,
                          size: 30,
                          color: c.colors.outline,
                        ),
                        gap,
                        heading(
                          c.tr(
                            lib.plays.isEmpty
                                ? 'No plays yet'
                                : 'No matching plays',
                          ),
                          19,
                          2,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.tr(
                            lib.plays.isEmpty
                                ? 'Open the file your coach sent you.'
                                : 'Try another name',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (lib.plays.isEmpty) ...[
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: widget.open,
                            icon: const Icon(I.folderOpen, size: 17),
                            label: Text(c.tr('Open a file')),
                          ),
                        ],
                      ],
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (_, box) {
                    final columns = math.max(1, (box.maxWidth / 330).round());
                    final width = (box.maxWidth - 18 * (columns - 1)) / columns;
                    return GridView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisExtent: 58 + width * 11.2 / 16.4,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 18,
                      ),
                      itemCount: list.length,
                      itemBuilder: (_, i) => card(list[i]),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext c) {
    final phone = c.compact;
    final parts = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: steps(
        c,
        const ['Plays', 'Footwork', 'Ball Handling'],
        part,
        (v) => setState(() => part = v),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                phone ? 14 : 24,
                phone ? 10 : 14,
                phone ? 14 : 24,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: brand(c),
                          ),
                        ),
                      ),
                      if (!phone) ...[
                        gap,
                        SizedBox(width: 300, child: widget.field),
                      ],
                      widget.menu,
                      gap,
                      OutlinedButton.icon(
                        onPressed: widget.open,
                        icon: const Icon(I.folderOpen, size: 17),
                        label: Text(c.tr('Open a file')),
                      ),
                    ],
                  ),
                  SizedBox(height: phone ? 8 : 16),
                  parts,
                  if (phone) ...[gap, widget.field],
                  const SizedBox(height: 12),
                  Expanded(
                    child: switch (part) {
                      'Footwork' => Footwork(lib, query: widget.query),
                      'Ball Handling' => Handling(lib, query: widget.query),
                      _ => plays(c),
                    },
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

/// One round of questions. Every answer is acted out.
class QuizPage extends StatefulWidget {
  final Library library;
  final String name;
  final List<Question> all;
  const QuizPage(this.library, this.name, this.all, {super.key});
  @override
  State<QuizPage> createState() => _QuizPage();
}

class _QuizPage extends State<QuizPage> with SingleTickerProviderStateMixin {
  late List<Question> list = widget.library.round(widget.all);
  int index = 0;
  final wrong = <Question>[];
  bool finished = false;
  Question get q => list[index];

  /// What was answered, or null while the question is open.
  int? chosen;
  late Movie movie = Movie(q.play);

  /// The slide that moves now. The one before a question leads up to it, and
  /// its own is the answer.
  late int playing = q.slide;
  late final AnimationController clock = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s != AnimationStatus.completed || !mounted) return;
      if (chosen == null && playing < q.slide) {
        playing = q.slide;
        clock.value = 0;
      }
      setState(() {});
    });
  final keys = FocusNode(debugLabel: 'quiz');
  bool get asking => chosen == null && playing == q.slide;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ask());
  }

  @override
  void dispose() {
    clock.dispose();
    keys.dispose();
    super.dispose();
  }

  void run(int slide) {
    playing = slide;
    final start = slide == 0 ? 0.0 : movie.ends[slide - 1];
    final ms = movie.ends[slide] - start;
    clock
      ..value = 0
      ..duration = Duration(milliseconds: ms < 200 ? 200 : ms.round())
      ..forward();
  }

  void ask() {
    if (!mounted) return;
    setState(() {
      chosen = null;
      movie = Movie(q.play);
      clock.value = 0;
      if (q.slide > 0) {
        run(q.slide - 1);
      } else {
        playing = 0;
      }
    });
  }

  void answer(int i) {
    if (!asking || i >= q.answers.length) return;
    final right = i == q.right;
    try {
      widget.library.score(q, right);
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
    setState(() {
      chosen = i;
      if (!right) wrong.add(q);
      run(q.slide);
    });
  }

  void next() {
    if (chosen == null) return;
    if (index == list.length - 1) return setState(() => finished = true);
    index++;
    ask();
  }

  void again([List<Question>? these]) => setState(() {
    list = these == null
        ? widget.library.round(widget.all)
        : (these..shuffle(math.Random()));
    index = 0;
    finished = false;
    wrong.clear();
    ask();
  });

  String called(Piece p) => switch (q.play.names[numberOf(p)]?.name) {
    final name? when name.isNotEmpty => '${p.number} ($name)',
    _ => p.number,
  };

  String get text => switch (q.topic) {
    Ask.place => context.tr('Where does {0} go next?', called(q.who)),
    Ask.ball => context.tr('Who gets the ball from {0}?', called(q.who)),
    Ask.act => context.tr('What does {0} do now?', called(q.who)),
  };

  Color tint(int i) => chosen == null
      ? context.colors.primary
      : i == q.right
      ? const Color(0xff1b7f57)
      : i == chosen
      ? context.colors.error
      : context.colors.outline;

  Widget court(BuildContext c) {
    final p = q.play;
    return LayoutBuilder(
      builder: (_, room) => Center(
        child: AspectRatio(
          aspectRatio: p.full
              ? (room.maxWidth > room.maxHeight ? 29.4 / 16.4 : 16.4 / 29.4)
              : 16.4 / 15.4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: LayoutBuilder(
              builder: (_, box) {
                final view = CourtView(box.biggest, p.full);
                final still = chosen != null && !clock.isAnimating;
                final here = view.screen(
                  movie.plans[q.slide].tracks[q.who.id]!.at(0),
                );
                final ring = view.scale * 1.35;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: diagram(
                        still
                            // The answer, with its lines.
                            ? Board(p, movie.plans[q.slide], dark: c.dark)
                            : Board(
                                p,
                                movie.plans[playing],
                                playing: true,
                                dark: c.dark,
                                live: () => (
                                  movie.plans[playing],
                                  clock.value.clamp(0, .9999),
                                ),
                                repaint: clock,
                              ),
                      ),
                    ),
                    if (asking)
                      Positioned(
                        left: here.dx - ring / 2,
                        top: here.dy - ring / 2,
                        width: ring,
                        height: ring,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xffffa62b),
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (asking || chosen != null)
                      for (final (i, spot) in q.spots.indexed)
                        if (chosen == null || i == q.right || i == chosen)
                          mark(c, i, view.screen(spot), view.scale),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// One place to tap on the court, large enough for a thumb.
  Widget mark(BuildContext c, int i, Offset at, double scale) {
    const touch = 48.0;
    final player = q.topic == Ask.ball;
    // Around a player for a pass, a letter on the floor for a way.
    final size = player ? scale * 1.35 : math.max(24.0, scale * .95);
    if (player && chosen != null) return const SizedBox();
    return Positioned(
      left: at.dx - touch / 2,
      top: at.dy - touch / 2,
      width: touch,
      height: touch,
      // The buttons below say the same to a screen reader.
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: asking ? () => answer(i) : null,
          child: Center(
            child: OverflowBox(
              maxWidth: size,
              maxHeight: size,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: player
                      ? null
                      : tint(i).withValues(alpha: chosen == null ? .9 : .8),
                  border: Border.all(
                    color: player ? tint(i) : white,
                    width: player ? 2.5 : 1.5,
                  ),
                ),
                child: player
                    ? null
                    : Text(
                        q.answers[i],
                        style: TextStyle(
                          color: chosen == null ? c.colors.onPrimary : white,
                          fontWeight: FontWeight.w800,
                          fontSize: size * .52,
                          height: 1,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget question(BuildContext c) {
    final right = chosen == q.right;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        quiet(
          c,
          [
            q.play.name,
            // An option has its own name in the one of the play.
            if (q.play.options.isNotEmpty) c.tr('Main line'),
            c.tr('Slide {0}', q.slide + 1),
          ].join('  ·  '),
        ),
        const SizedBox(height: 4),
        Semantics(
          liveRegion: true,
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 20,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, a) in q.answers.indexed)
              () {
                final name = q.topic == Ask.act ? c.tr(a) : a;
                final shown = chosen != null && (i == q.right || i == chosen);
                final style = OutlinedButton.styleFrom(
                  minimumSize: const Size(54, 46),
                  backgroundColor: shown ? tint(i) : null,
                  foregroundColor: shown ? white : null,
                  disabledBackgroundColor: shown ? tint(i) : null,
                  disabledForegroundColor: shown ? white : null,
                );
                return OutlinedButton(
                  style: style,
                  onPressed: asking ? () => answer(i) : null,
                  child: shown
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(i == q.right ? I.check : I.x, size: 16),
                            const SizedBox(width: 6),
                            Flexible(child: Text(name)),
                          ],
                        )
                      : Text(name),
                );
              }(),
          ],
        ),
        const SizedBox(height: 12),
        // Kept free from the start, so that nothing jumps.
        SizedBox(
          height: 48,
          child: chosen == null
              ? null
              : Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          right
                              ? c.tr('Right!')
                              : c.tr(
                                  'Not quite. The answer: {0}.',
                                  q.topic == Ask.act
                                      ? c.tr(q.answers[q.right])
                                      : q.answers[q.right],
                                ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: right ? c.colors.primary : c.colors.error,
                          ),
                        ),
                      ),
                    ),
                    icon(I.rotateCcw, 'Show it again', () {
                      setState(() => run(q.slide));
                    }),
                    gap,
                    FilledButton(
                      onPressed: next,
                      child: Text(
                        c.tr(index == list.length - 1 ? 'Finish' : 'Next'),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget result(BuildContext c) {
    final good = list.length - wrong.length;
    final again = <String, Play>{for (final q in wrong) q.play.id: q.play};
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            children: [
              Icon(
                wrong.isEmpty ? I.sparkles : I.listChecks,
                size: 34,
                color: c.colors.primary,
              ),
              const SizedBox(height: 12),
              heading(c.tr('{0} of {1} right', good, list.length), 28, 2),
              const SizedBox(height: 8),
              Text(
                c.tr(
                  wrong.isEmpty
                      ? 'You know these. Come back in a few days to keep them.'
                      : 'Watch what was wrong once more, then try again.',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              for (final p in again.values)
                ListTile(
                  leading: Icon(I.play, size: 18, color: c.colors.primary),
                  title: Text(p.name),
                  subtitle: Text(c.tr('Watch')),
                  onTap: () => Navigator.push(
                    c,
                    MaterialPageRoute<void>(
                      builder: (_) => Playback(p, widget.library, sample: true),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  if (wrong.isNotEmpty)
                    FilledButton(
                      onPressed: () => this.again([...wrong]),
                      child: Text(c.tr('Only the wrong ones')),
                    ),
                  OutlinedButton(
                    onPressed: this.again,
                    child: Text(c.tr('Another round')),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: Text(c.tr('Done')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Shortcut(
    node: keys,
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.pop(c),
      const SingleActivator(LogicalKeyboardKey.space): next,
      const SingleActivator(LogicalKeyboardKey.enter): next,
      for (final (i, (letter, digit)) in const [
        (LogicalKeyboardKey.keyA, LogicalKeyboardKey.digit1),
        (LogicalKeyboardKey.keyB, LogicalKeyboardKey.digit2),
        (LogicalKeyboardKey.keyC, LogicalKeyboardKey.digit3),
        (LogicalKeyboardKey.keyD, LogicalKeyboardKey.digit4),
      ].indexed) ...{
        SingleActivator(letter): () => answer(i),
        SingleActivator(digit): () => answer(
          // A number means the player with it.
          q.topic == Ask.ball
              ? switch (q.answers.indexOf('${i + 1}')) {
                  -1 => q.answers.length,
                  final n => n,
                }
              : i,
        ),
      },
      const SingleActivator(LogicalKeyboardKey.digit5): () {
        final n = q.answers.indexOf('5');
        if (q.topic == Ask.ball && n >= 0) answer(n);
      },
    },
    child: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: heading(widget.name, 20)),
                  if (!finished) quiet(c, '${index + 1} / ${list.length}'),
                  gap,
                  icon(I.x, 'Close', () => Navigator.pop(c)),
                ],
              ),
              if (!finished) ...[
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: (index + (chosen == null ? 0 : 1)) / list.length,
                    minHeight: 4,
                    backgroundColor: c.colors.surfaceContainerHigh,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Expanded(
                child: finished
                    ? result(c)
                    : LayoutBuilder(
                        builder: (_, box) {
                          final wide = box.maxWidth > box.maxHeight * 1.15;
                          return wide
                              ? Row(
                                  children: [
                                    Expanded(flex: 3, child: court(c)),
                                    const SizedBox(width: 20),
                                    Expanded(
                                      flex: 2,
                                      child: Center(
                                        child: SingleChildScrollView(
                                          child: question(c),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  children: [
                                    Expanded(child: court(c)),
                                    const SizedBox(height: 12),
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxHeight: box.maxHeight * .6,
                                      ),
                                      child: SingleChildScrollView(
                                        child: question(c),
                                      ),
                                    ),
                                  ],
                                );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A move or movement to watch from any side, step by step, with nothing
/// that changes it.
class Watching extends StatefulWidget {
  final Work work;
  const Watching(this.work, {super.key});
  @override
  State<Watching> createState() => _Watching();
}

class _Watching extends State<Watching>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Orbit orbit = widget.work.view.copy()..loop = false;
  late final Closeup stage = switch (widget.work) {
    final Exercise m => Studio(
      m,
      orbit,
      dark: context.dark,
      language: context.language,
    ),
    final Routine r => Courtside(r, view: orbit, dark: context.dark),
    _ => throw StateError('Nothing to watch'),
  };
  late final double length = stage.length;

  /// When each step starts, its name and what the coach says about it.
  late final List<(double, String, String)> list = switch (widget.work) {
    final Exercise m => [
      for (final (i, s) in m.steps.indexed)
        (
          m.at(i),
          s.name.isEmpty ? context.tr('Step {0}', i + 1) : s.name,
          s.note,
        ),
    ],
    _ => [
      for (final p in (stage as Courtside).motion.clips)
        if (!p.link) (p.start, p.title, ''),
    ],
  };
  late final List<(String, String)> notes = switch (widget.work) {
    final Exercise m => [
      ('When to use it', m.description),
      ('Key point', m.keyPoint),
      ('Common mistake', m.mistake),
    ],
    final Routine r => [('Notes', r.note)],
    _ => const [],
  };
  late final Captions captions = switch (widget.work) {
    final Exercise m => Captions([
      for (final (i, s) in m.steps.indexed)
        (m.at(i), m.at(i) + s.seconds, s.caption),
    ], length),
    _ => (stage as Courtside).captions(1),
  };
  late final clock = AnimationController(vsync: this)..addListener(advance);
  late final pauses = Pauses(captions, clock, () => length, play);
  final keys = FocusNode(debugLabel: 'watching');
  bool ready = false, failed = false, playing = false, loop = true;
  double speed = 1, pinch = 1;
  int index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    speed = orbit.speed;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await stage.prepare(live: true);
        if (!mounted) return stage.dispose();
        setState(() => ready = true);
        play();
        await Future.delayed(const Duration(milliseconds: 600));
        await stage.warm();
        if (mounted) setState(() {});
      } catch (_) {
        if (mounted) setState(() => failed = true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && playing) pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pauses.dispose();
    clock.dispose();
    keys.dispose();
    if (ready) stage.dispose();
    super.dispose();
  }

  void advance() {
    final now = clock.value * length + 1e-6;
    final i = math.max(0, list.lastIndexWhere((s) => s.$1 <= now));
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
    if (!ready) return;
    if (clock.value >= 1) clock.value = 0;
    setState(() => playing = true);
    clock.animateTo(
      1,
      duration: Duration(
        microseconds: math.max(
          1,
          ((1 - clock.value) * length * 1e6 / speed).round(),
        ),
      ),
    );
  }

  void pause() {
    pauses.cancel();
    clock.stop();
    setState(() => playing = false);
  }

  void select(int i) {
    pause();
    clock.value = (list[i.clamp(0, list.length - 1)].$1 / length).clamp(0, 1);
  }

  Future<void> drill() async {
    final r = widget.work as Routine;
    pause();
    final dose = await askDose(context, r.dose ?? Dose(), length / speed);
    if (dose == null || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => Drilling(r, dose)),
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
              if (e is PointerScrollEvent)
                setState(
                  () => orbit.zoom =
                      (orbit.zoom * math.exp(-e.scrollDelta.dy * .0019)).clamp(
                        .65,
                        3.6,
                      ),
                );
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (_) => pinch = orbit.zoom,
              onScaleUpdate: (d) => setState(() {
                orbit.angle -= d.focalPointDelta.dx * .012;
                orbit.tilt = (orbit.tilt + d.focalPointDelta.dy * .009).clamp(
                  .06,
                  1.55,
                );
                if (d.pointerCount > 1)
                  orbit.zoom = (pinch * d.scale).clamp(.65, 3.6);
              }),
              child: ready
                  ? CloseupView(stage, clock)
                  : Center(
                      child: failed
                          ? label('This device cannot show 3D')
                          : const CircularProgressIndicator(),
                    ),
            ),
          ),
          if (captions.any)
            CaptionLayer(
              captions,
              Listenable.merge([clock, pauses]),
              (_, _) => false,
              real: pauses.real,
              inset: const EdgeInsets.only(top: 56),
            ),
          Positioned(
            left: 8,
            right: 8,
            top: 8,
            child: ViewBar(
              stage,
              change: setState,
              look: (name) => setState(() => orbit.preset(name)),
              restyle: (style) => setState(() => orbit.style = style),
              cameras: {
                'Front': I.user,
                'Side': I.moveRight,
                'Behind': I.rotateCw,
                if (widget.work is Exercise) ...{
                  'Above': I.scan,
                  'Feet': I.footprints,
                },
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget words(BuildContext c) => Material(
    color: c.colors.surface,
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(16),
    child: ListView(
      padding: const EdgeInsets.symmetric(vertical: 10),
      children: [
        for (final (i, s) in list.indexed)
          ListTile(
            dense: true,
            selected: i == index,
            selectedTileColor: c.colors.primaryContainer,
            leading: Text(
              '${i + 1}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            minLeadingWidth: 18,
            title: Text(
              s.$2,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
            subtitle: i == index && s.$3.isNotEmpty ? Text(s.$3) : null,
            onTap: () => select(i),
          ),
        for (final (name, body) in notes)
          if (body.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [label(name), const SizedBox(height: 4), Text(body)],
              ),
            ),
      ],
    ),
  );

  Widget controls(BuildContext c) => SizedBox(
    height: 52,
    child: Row(
      children: [
        icon(
          I.skipBack,
          'Previous',
          index > 0 ? () => select(index - 1) : null,
        ),
        IconButton.filled(
          tooltip: c.tr(playing ? 'Pause' : 'Play'),
          onPressed: ready ? (playing ? pause : play) : null,
          style: IconButton.styleFrom(
            backgroundColor: c.colors.primary,
            foregroundColor: c.colors.onPrimary,
          ),
          icon: Icon(playing ? I.pause : I.play, size: 19),
        ),
        icon(
          I.skipForward,
          'Next',
          index < list.length - 1 ? () => select(index + 1) : null,
        ),
        repeatButton(c, loop, () => setState(() => loop = !loop)),
        const Spacer(),
        picker(
          c,
          'Speed',
          const ['0.25×', '0.5×', '1×'],
          speed <= .25
              ? '0.25×'
              : speed < 1
              ? '0.5×'
              : '1×',
          (v) => setState(() {
            speed = double.parse(v.replaceAll('×', ''));
            if (playing) play();
          }),
        ),
        icon(
          I.flipHorizontal2,
          'Mirror',
          widget.work is Exercise
              ? () => setState(() => orbit.mirrored = !orbit.mirrored)
              : null,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext c) => Shortcut(
    node: keys,
    bindings: {
      const SingleActivator(LogicalKeyboardKey.space): () =>
          playing ? pause() : play(),
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
          select(index - 1),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
          select(index + 1),
      const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.pop(c),
    },
    child: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: heading(widget.work.name, 20)),
                  if (widget.work is Routine)
                    TextButton.icon(
                      onPressed: drill,
                      icon: const Icon(I.timer, size: 17),
                      label: Text(c.tr('Drill')),
                    ),
                  icon(I.x, 'Close', () => Navigator.pop(c)),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) => box.maxWidth > box.maxHeight * 1.15
                      ? Row(
                          children: [
                            Expanded(child: lens(c)),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: math.min(320, box.maxWidth * .36),
                              child: words(c),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(flex: 3, child: lens(c)),
                            const SizedBox(height: 10),
                            Expanded(flex: 2, child: words(c)),
                          ],
                        ),
                ),
              ),
              controls(c),
            ],
          ),
        ),
      ),
    ),
  );
}
