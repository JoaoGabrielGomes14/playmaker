part of 'main.dart';

/// Moves things to the trash and offers to take them back.
void _discard(BuildContext c, Library lib, List<Scrapped Function()> acts) {
  final gone = <Scrapped>[];
  try {
    for (final act in acts) {
      gone.add(act());
    }
  } catch (_) {
    if (gone.isEmpty) return c.message('Could not delete. Try again.');
  }
  // The page may be gone by the time Undo is pressed, the messages are not.
  final messages = ScaffoldMessenger.of(c), language = c.language;
  messages
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          gone.length == 1
              ? language.tr('“{0}” is in the trash.', gone.single.name)
              : language.tr('{0} are in the trash.', gone.length),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        duration: const Duration(seconds: 8),
        persist: false,
        behavior: SnackBarBehavior.floating,
        width: MediaQuery.sizeOf(c).width >= 650 ? 460 : null,
        action: SnackBarAction(
          label: language.tr('Undo'),
          onPressed: () {
            try {
              // The other way round, so everything ends up where it was.
              lib.restoreAll(gone.reversed);
            } catch (_) {
              messages.showSnackBar(
                SnackBar(
                  content: Text(
                    language.tr('Could not restore. Check available storage.'),
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
        ),
      ),
    );
}

/// What was deleted in all three sections, for 30 days.
class TrashShelf extends StatefulWidget {
  final Library library;
  final String query;
  final Widget title;
  const TrashShelf(
    this.library, {
    required this.query,
    required this.title,
    super.key,
  });
  @override
  State<TrashShelf> createState() => _TrashShelf();
}

class _TrashShelf extends State<TrashShelf> {
  Library get lib => widget.library;
  late List<Scrapped> all = lib.trash();

  @override
  void initState() {
    super.initState();
    lib.changes.addListener(reread);
  }

  @override
  void dispose() {
    lib.changes.removeListener(reread);
    super.dispose();
  }

  void reread() => setState(() => all = lib.trash());

  void restore(Scrapped s) {
    try {
      lib.restore(s);
      context.message(context.tr('“{0}” is back.', s.name));
    } catch (_) {
      context.message('Could not restore. Check available storage.');
    }
  }

  void erase(List<Scrapped> list) {
    // Its Undo would have nothing left to bring back.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    try {
      list.forEach(lib.erase);
    } catch (_) {
      context.message('Could not delete. Try again.');
    }
    reread();
  }

  String called(Scrapped s) =>
      s.content == null ? context.tr('Damaged file') : s.name;

  /// A small picture of what it was.
  Widget picture(Scrapped s) {
    final c = context;
    final Widget art = switch (s.content) {
      final Play p => diagram(
        Board(p, TransitionPlan(p.slides.first), preview: true, dark: c.dark),
      ),
      Work(:final cover?) => Image.memory(
        cover,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox(),
      ),
      final Part p => Padding(
        padding: const EdgeInsets.all(8),
        child: CustomPaint(painter: _Glyph.of(p, c.colors.onSurface)),
      ),
      final Formation f => _lineup(c, f, Play('Sample', look: lib.look.copy())),
      _ => Icon(switch (s.kind) {
        Scrap.move => I.footprints,
        Scrap.routine || Scrap.part => I.hand,
        _ => I.trash2,
      }, color: c.colors.onSurfaceVariant),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        color: c.colors.surfaceContainerHigh,
        child: SizedBox(
          width: c.compact ? 76 : 104,
          height: c.compact ? 58 : 72,
          child: art,
        ),
      ),
    );
  }

  Widget row(Scrapped s) {
    final c = context, left = s.left(DateTime.now());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          picture(s),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  called(s),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                quiet(c, c.tr(s.kind.label)),
                quiet(c, c.tr('Days left: {0}', left)),
              ],
            ),
          ),
          gap,
          if (s.content != null)
            c.compact
                ? icon(I.undo2, 'Restore', () => restore(s))
                : OutlinedButton.icon(
                    onPressed: () => restore(s),
                    icon: const Icon(I.undo2, size: 16),
                    label: Text(c.tr('Restore')),
                  ),
          icon(I.trash2, 'Delete forever', () async {
            if (await confirm(
              context,
              context.tr('Delete “{0}” forever?', called(s)),
              'This cannot be undone.',
            ))
              erase([s]);
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final data = [
      for (final s in all)
        if (called(s).toLowerCase().contains(widget.query)) s,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: widget.title,
              ),
            ),
            if (all.isNotEmpty) ...[
              gap,
              OutlinedButton(
                onPressed: () async {
                  if (await confirm(
                    context,
                    'Empty the trash?',
                    context.tr(
                      'Everything in it is deleted forever: {0}.',
                      all.length,
                    ),
                  ))
                    erase(all);
                },
                child: Text(c.tr('Empty trash')),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(
          c.tr('What you delete stays here for 30 days.'),
          style: TextStyle(fontSize: 13, color: c.colors.onSurfaceVariant),
        ),
        gap,
        Expanded(
          child: data.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.query.isEmpty ? I.trash2 : I.search,
                          size: 30,
                          color: c.colors.onSurfaceVariant,
                        ),
                        gap,
                        heading(
                          c.tr(
                            widget.query.isEmpty
                                ? 'The trash is empty'
                                : 'Nothing found',
                          ),
                          18,
                          2,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: data.length,
                  // Near its buttons, also in a wide window.
                  itemBuilder: (_, i) => Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: row(data[i]),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
