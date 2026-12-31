part of 'main.dart';

/// The main line of a play and its options, side by side, to choose one.
/// Shown only for plays that have options.
class Ways extends StatefulWidget {
  final Play play;
  final Branch? now;
  final ValueChanged<Branch?> pick;

  /// Every way one after another. Null where that is not offered.
  final VoidCallback? all;
  final bool everything, large;

  /// What belongs to the chosen option, such as renaming it.
  final Widget? menu;
  final VoidCallback? add;
  const Ways(
    this.play,
    this.now,
    this.pick, {
    this.all,
    this.everything = false,
    this.large = false,
    this.menu,
    this.add,
    super.key,
  });
  @override
  State<Ways> createState() => _Ways();
}

class _Ways extends State<Ways> {
  final _chosen = GlobalKey();

  /// The chosen one is always in sight.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_chosen.currentContext case final at? when at.mounted) {
      // Moves only as far as needed, or not at all.
      for (final policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        Scrollable.ensureVisible(at, alignmentPolicy: policy);
      }
    }
  });

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(Ways old) {
    super.didUpdateWidget(old);
    if (old.now != widget.now || old.everything != widget.everything) _reveal();
  }

  @override
  Widget build(BuildContext c) {
    final Ways(:play, :now, :pick, :everything, :large) = widget;
    Widget chip(
      String text,
      bool on,
      VoidCallback tap, {
      bool chosen = false,
      IconData? glyph,
      String? tip,
    }) => Padding(
      key: chosen ? _chosen : null,
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        avatar: glyph == null
            ? null
            : Icon(
                glyph,
                size: large ? 18 : 15,
                color: on ? c.colors.onPrimaryContainer : c.colors.primary,
              ),
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: large ? 17 : 13.5),
          ),
        ),
        tooltip: tip,
        selected: on,
        showCheckmark: false,
        visualDensity: large || c.touch
            ? VisualDensity.standard
            : VisualDensity.compact,
        onSelected: (_) => tap(),
      ),
    );
    final row = SizedBox(
      height: large || c.touch ? 48 : 40,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  if (widget.all case final all?)
                    chip(
                      c.tr('One after another'),
                      everything,
                      all,
                      glyph: I.listVideo,
                    ),
                  chip(
                    c.tr('Main line'),
                    now == null,
                    () => pick(null),
                    chosen: now == null,
                  ),
                  for (final o in play.options)
                    chip(
                      o.name,
                      now == o,
                      () => pick(o),
                      chosen: now == o,
                      glyph: I.gitBranch,
                      tip: c.tr('After slide {0}', o.after + 1),
                    ),
                ],
              ),
            ),
          ),
          if (now != null) ?widget.menu,
          if (widget.add != null) icon(I.plus, 'Add an option', widget.add),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (_, box) => box.maxWidth < 220 ? _narrow(c) : row,
    );
  }

  /// One button with the list, where there is no room for them side by side.
  Widget _narrow(BuildContext c) {
    final Ways(:play, :now, :pick) = widget;
    PopupMenuItem<int> item(int i, String name) => PopupMenuItem(
      value: i,
      child: Row(
        children: [
          Expanded(child: Text(name)),
          if (i == (now == null ? -1 : play.options.indexOf(now)))
            const Icon(I.check, size: 16),
        ],
      ),
    );
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: PopupMenuButton<int>(
              tooltip: c.tr('Options in a play'),
              onSelected: (i) => pick(i < 0 ? null : play.options[i]),
              itemBuilder: (_) => [
                item(-1, c.tr('Main line')),
                for (final (i, o) in play.options.indexed) item(i, o.name),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  children: [
                    Icon(I.gitBranch, size: 15, color: c.colors.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        now?.name ?? c.tr('Main line'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(I.chevronDown, size: 15),
                  ],
                ),
              ),
            ),
          ),
          if (now != null) ?widget.menu,
        ],
      ),
    );
  }
}

/// Asks what a new option is called. The usual reads are one tap away.
Future<String?> askOption(BuildContext context, int after) {
  final field = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (d) {
      void done() {
        final v = field.text.trim();
        if (v.isNotEmpty) Navigator.pop(d, v);
      }

      return AlertDialog(
        title: heading(d.tr('Add an option'), 20, 3),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.tr(
                    'Another way to go on after slide {0}. The main line stays as it is.',
                    after + 1,
                  ),
                  style: TextStyle(color: d.colors.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: field,
                  autofocus: true,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    labelText: d.tr('When does it happen?'),
                    counterText: '',
                  ),
                  onSubmitted: (_) => done(),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final read in const [
                      'If they switch',
                      'If they go under',
                      'If they trap',
                      'If help comes',
                      'If the pass is denied',
                    ])
                      ActionChip(
                        label: Text(d.tr(read)),
                        onPressed: () => Navigator.pop(d, d.tr(read)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(d.tr('Cancel')),
          ),
          FilledButton(onPressed: done, child: Text(d.tr('Add'))),
        ],
      );
    },
  );
}
