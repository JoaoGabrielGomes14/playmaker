part of 'main.dart';

/// White, black and strong colors, to be read in bright sunlight.
ThemeData _sunny() {
  final t = skin(false);
  return t.copyWith(
    scaffoldBackgroundColor: white,
    colorScheme: t.colorScheme.copyWith(
      surface: white,
      onSurface: const Color(0xff000000),
      onSurfaceVariant: const Color(0xff2c3833),
      surfaceContainerHigh: const Color(0xffe3e9e5),
      outlineVariant: const Color(0xff7b8a82),
    ),
  );
}

/// The way to a board during a game or practice: one more tap opens a blank
/// one or a starred play.
class Sideline extends StatefulWidget {
  final Library library;
  const Sideline(this.library, {super.key});
  @override
  State<Sideline> createState() => _Sideline();
}

class _Sideline extends State<Sideline> {
  Library get lib => widget.library;

  Future<void> open(Play? play, {bool full = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Slate(
          lib,
          play: play,
          full: full,
          saved: () {
            // It can still be saved after the board is closed.
            if (mounted) setState(() {});
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget card(
    BuildContext c,
    Play p,
    String title,
    VoidCallback tap, {
    bool star = false,
  }) => Material(
    color: white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: c.colors.outlineVariant, width: 1.5),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: tap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: IgnorePointer(
              child: diagram(
                Board(p, TransitionPlan(p.slides.first), preview: true),
                finish: Finish.sunny,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              children: [
                if (star) ...[
                  Icon(I.star, size: 17, color: warm(c)),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// Small enough that the starred plays show without scrolling.
  Widget grid(List<Widget> cards) {
    final screen = MediaQuery.sizeOf(context);
    final wanted = screen.height < 500 ? 180 : 250;
    return SliverGrid.count(
      crossAxisCount: math.max(2, (screen.width / wanted).round()),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.12,
      children: cards,
    );
  }

  @override
  Widget build(BuildContext context) {
    final recent = [...lib.plays]
      ..sort((a, b) => b.changed.compareTo(a.changed));
    final starred = [
      for (final p in recent)
        if (p.star) p,
    ];
    final rest = [
      for (final p in recent)
        if (!p.star) p,
    ].take(6);
    Widget title(BuildContext c, String text) => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
        child: heading(c.tr(text), 20),
      ),
    );
    return Theme(
      data: _sunny(),
      child: Builder(
        builder: (c) => CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.pop(c),
          },
          child: FocusScope(
            autofocus: true,
            child: Scaffold(
              body: SafeArea(
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                children: [
                                  BigButton(
                                    I.arrowLeft,
                                    'Back',
                                    () => Navigator.pop(c),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: heading(c.tr('Courtside'), 26),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          grid([
                            for (final full in [false, true])
                              card(
                                c,
                                Play('-')..full = full,
                                c.tr(full ? 'Full court' : 'Blank board'),
                                () => open(null, full: full),
                              ),
                          ]),
                          title(c, 'Starred'),
                          if (starred.isEmpty)
                            SliverToBoxAdapter(
                              child: Text(
                                c.tr(
                                  'Star a play in the library to find it here.',
                                ),
                                style: const TextStyle(fontSize: 16),
                              ),
                            )
                          else
                            grid([
                              for (final p in starred)
                                card(c, p, p.name, () => open(p), star: true),
                            ]),
                          if (rest.isNotEmpty) ...[
                            title(c, 'Last edited'),
                            grid([
                              for (final p in rest)
                                card(c, p, p.name, () => open(p)),
                            ]),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The board itself: one finger draws at once. It works on a copy, so the play
/// it came from never changes.
class Slate extends StatefulWidget {
  final Library library;
  final Play? play;
  final bool full;
  final VoidCallback? saved;
  const Slate(
    this.library, {
    this.play,
    this.full = false,
    this.saved,
    super.key,
  });
  @override
  State<Slate> createState() => _Slate();
}

class _Slate extends State<Slate> {
  static const colors = [0xff000000, 0xffd90429, 0xff0047d6];
  late final Play play = switch (widget.play) {
    final p? => Play.parse(jsonDecode(jsonEncode(p))),
    null => Play('-', look: widget.library.look.copy())..full = widget.full,
  };

  /// How the play looks in the library. Here it is black on white.
  late final Look look = play.look.copy();
  final wake = ValueNotifier(0);
  final past = <VoidCallback>[];
  int index = 0, color = colors.first;
  bool moving = false, changed = false;
  Play? kept;
  Object? held;
  VoidCallback? back;
  late TransitionPlan plan = TransitionPlan(slide);
  Branch? way;
  List<Stage> get path => play.path(way);
  Stage get slide => path[index];

  @override
  void initState() {
    super.initState();
    play.look
      ..floor = ''
      ..tone = 0;
    Awake.hold();
  }

  @override
  void dispose() {
    Awake.release();
    wake.dispose();
    super.dispose();
  }

  void redraw() => wake.value++;

  void go(int by) {
    final to = index + by;
    if (to < 0 || to >= path.length) return;
    setState(() {
      index = to;
      plan = TransitionPlan(slide);
    });
  }

  /// Shows the slide where something happened, and takes it back.
  void remember(void Function(Stage s) undo) {
    final at = index, then = way == null ? -1 : play.options.indexOf(way!);
    past.add(() {
      way = then < 0 ? null : play.options[then];
      index = at;
      undo(slide);
      plan = TransitionPlan(slide);
    });
    changed = true;
  }

  void undo() {
    if (past.isEmpty) return;
    setState(() => past.removeLast()());
    redraw();
  }

  void clear() {
    final old = slide.ink;
    if (old.isEmpty) return;
    setState(() {
      slide.ink = [];
      remember((s) => s.ink = old);
    });
    redraw();
  }

  CourtView view(Size size) => CourtView(size, play.full);

  void begin(Offset p) {
    if (moving) return grab(p);
    slide.ink.add(Scribble(color, [p]));
    // Undo and clear wake up with the first line.
    setState(() => remember((s) => s.ink.removeLast()));
    redraw();
  }

  void extend(Offset p) {
    if (moving) return drag(p);
    final line = slide.ink.last.points;
    // Closer points than this only make the file larger.
    if ((line.last - p).distance < .04) return;
    line.add(p);
    redraw();
  }

  void cancel() {
    if (moving && held == null) return;
    held = null;
    undo();
  }

  void grab(Offset p) {
    var best = 1.1;
    held = null;
    if (slide.loose case final b? when slide.owner == null) {
      if ((b - p).distance < best) {
        best = (b - p).distance;
        held = 'ball';
      }
    }
    for (final item in slide.items) {
      final d = (item.pos - p).distance;
      if (d >= best) continue;
      best = d;
      held = item;
    }
    if (held == null) return;
    // Later slides follow whoever is moved, so all of them are remembered.
    final before = jsonEncode(play);
    setState(
      () => remember((_) {
        final old = Play.decode(before);
        final at = way == null ? -1 : play.options.indexOf(way!);
        play
          ..slides = old.slides
          ..options = old.options;
        way = at < 0 ? null : play.options[at];
      }),
    );
  }

  void drag(Offset p) {
    final to = Offset(
      p.dx.clamp(-.45, 15.45),
      p.dy.clamp(-.45, (play.full ? 28 : 14) + .45),
    );
    switch (held) {
      case final Piece item:
        item
          ..pos = to
          ..manual = true;
      case 'ball':
        slide
          ..loose = to
          ..manualBall = true;
      default:
        return;
    }
    play.propagate(index, way);
    plan = TransitionPlan(slide);
    redraw();
  }

  /// Players to move about, as the magnets of a board.
  void players() => setState(() {
    moving = !moving;
    if (!moving || slide.items.isNotEmpty) return;
    final old = slide.loose;
    const spots = [
      Offset(7.5, 9.6),
      Offset(1.8, 6.6),
      Offset(13.2, 6.6),
      Offset(4.4, 2.6),
      Offset(10.6, 2.6),
    ];
    remember(
      (s) => s
        ..items = []
        ..loose = old,
    );
    for (final (i, at) in spots.indexed) {
      final toBasket = const Offset(7.5, 1.575) - at;
      slide.items
        ..add(Piece('Attack', at, number: '${i + 1}'))
        ..add(
          Piece(
            'Defense',
            at + toBasket / toBasket.distance * 1.35,
            number: '${i + 1}',
            angle: bearingOf(-toBasket) * 180 / math.pi,
          ),
        );
    }
    slide.loose = const Offset(7.5, 11.2);
    plan = TransitionPlan(slide);
  });

  /// Kept only when the coach asks: as a play of its own. [context] may be the
  /// page below, when the board is already closed.
  void keep(BuildContext context) {
    final lib = widget.library;
    final now = DateTime.now(), l = MaterialLocalizations.of(context);
    final when =
        '${l.formatShortMonthDay(now)}, '
        '${l.formatTimeOfDay(TimeOfDay.fromDateTime(now), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}';
    try {
      final copy = Play.parse(jsonDecode(jsonEncode(play)))
        ..look = look.copy()
        ..star = false;
      final old = kept == null ? null : lib.twin(kept!);
      if (old != null) {
        old
          ..slides = copy.slides
          ..options = copy.options;
        lib.save(old);
      } else {
        copy.name = '${widget.play?.name ?? context.tr('Courtside')} · $when';
        lib.add(copy);
        kept = copy;
      }
      changed = false;
      widget.saved?.call();
      context.message('Saved in your plays.');
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  void leave() => Navigator.of(context).pop();

  void gone() {
    if (!changed) return;
    // No question to answer in the middle of a game, and nothing lost by a
    // wrong touch either.
    final below = Navigator.of(context).context;
    context.message(
      'The board was not saved.',
      act: 'Save',
      tap: () {
        if (below.mounted) keep(below);
      },
    );
  }

  Widget tools(BuildContext c, List<Widget> all, bool side) => Flex(
    direction: side ? Axis.vertical : Axis.horizontal,
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: all,
  );

  @override
  Widget build(BuildContext context) => Theme(
    data: _sunny(),
    child: Builder(
      builder: (c) => PopScope(
        onPopInvokedWithResult: (left, _) {
          if (left) gone();
        },
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): leave,
            const SingleActivator(LogicalKeyboardKey.arrowRight): () => go(1),
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () => go(-1),
            const SingleActivator(LogicalKeyboardKey.keyZ, control: true): undo,
            const SingleActivator(LogicalKeyboardKey.delete): clear,
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              body: SafeArea(
                minimum: const EdgeInsets.all(8),
                child: LayoutBuilder(
                  builder: (_, box) {
                    final side = box.maxWidth > box.maxHeight;
                    final size = ((side ? box.maxHeight : box.maxWidth) / 5 - 7)
                        .clamp(48.0, 68.0);
                    BigButton big(
                      IconData i,
                      String tip,
                      VoidCallback? tap, {
                      bool on = false,
                    }) => BigButton(i, tip, tap, on: on, size: size);
                    final many = path.length > 1;
                    final first = [
                      big(I.x, 'Close', leave),
                      big(
                        I.save,
                        'Save as a play',
                        changed ? () => setState(() => keep(c)) : null,
                      ),
                      if (many) ...[
                        big(
                          I.chevronLeft,
                          'Previous slide',
                          index == 0 ? null : () => go(-1),
                        ),
                        big(
                          I.chevronRight,
                          'Next slide',
                          index == path.length - 1 ? null : () => go(1),
                        ),
                      ],
                      big(I.users, 'Move players', players, on: moving),
                    ];
                    final second = [
                      for (final (i, n) in colors.indexed)
                        Semantics(
                          button: true,
                          selected: !moving && color == n,
                          label: '${c.tr('Color')} ${i + 1}',
                          child: InkResponse(
                            radius: size / 2,
                            onTap: () => setState(() {
                              color = n;
                              moving = false;
                            }),
                            child: Container(
                              width: size,
                              height: size,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: !moving && color == n
                                      ? const Color(0xff000000)
                                      : Colors.transparent,
                                  width: 3.5,
                                ),
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(n),
                                ),
                              ),
                            ),
                          ),
                        ),
                      big(I.undo2, 'Undo', past.isEmpty ? null : undo),
                      big(
                        I.eraser,
                        'Clear the drawing',
                        slide.ink.isEmpty ? null : clear,
                      ),
                    ];
                    final board = Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: LayoutBuilder(
                              builder: (_, box) {
                                final court = view(box.biggest);
                                return MouseRegion(
                                  cursor: moving
                                      ? SystemMouseCursors.grab
                                      : SystemMouseCursors.precise,
                                  child: Pen(
                                    begin: (p) => begin(court.local(p)),
                                    extend: (p) => extend(court.local(p)),
                                    cancel: cancel,
                                    end: () => held = null,
                                    child: diagram(
                                      Board(
                                        play,
                                        plan,
                                        live: () => (plan, 0),
                                        repaint: wake,
                                      ),
                                      finish: Finish.sunny,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          if (many)
                            Positioned(
                              right: 6,
                              top: 2,
                              child: IgnorePointer(
                                child: Text(
                                  '${index + 1}/${path.length}',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                    const space = SizedBox.square(dimension: 8);
                    final court = play.options.isEmpty
                        ? board
                        : Expanded(
                            child: Column(
                              children: [
                                Ways(
                                  play,
                                  way,
                                  (to) => setState(() {
                                    index = to?.after ?? way?.after ?? 0;
                                    way = to;
                                    plan = TransitionPlan(slide);
                                  }),
                                  large: true,
                                ),
                                board,
                              ],
                            ),
                          );
                    return side
                        ? Row(
                            children: [
                              tools(c, first, true),
                              space,
                              court,
                              space,
                              tools(c, second, true),
                            ],
                          )
                        : Column(
                            children: [
                              court,
                              space,
                              tools(c, second, false),
                              space,
                              tools(c, first, false),
                            ],
                          );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
