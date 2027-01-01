part of 'main.dart';

/// Tags that most coaches need, offered until there are own ones.
const _firstTags = [
  'Against zone',
  'Against man',
  'Press',
  'Inbounds',
  'Last 10 seconds',
];

/// Puts plays, moves or movements into a folder and gives them tags.
/// Gives true when something changed.
Future<bool> fileAway(
  BuildContext c,
  Library lib,
  List<Filed> items,
  Iterable<String> known,
) async {
  final folders = lib.folders;
  final common = items.first.folder;
  // Null while they are in different folders and none is chosen.
  String? folder = items.every((w) => w.folder == common) ? common : null;
  if (common.isNotEmpty && folder != null && !folders.contains(common))
    folders.add(common);
  final before = folder;
  final tags = Filed.tidy([
    ...known,
    for (final w in items) ...w.tags,
    if (known.isEmpty)
      for (final t in _firstTags) c.tr(t),
  ], limit: false)..sort(byName);
  // On all of them, on none, or as it is where they differ.
  final state = <String, bool?>{
    for (final t in tags)
      t: items.every((w) => w.tagged(t))
          ? true
          : items.any((w) => w.tagged(t))
          ? null
          : false,
  };
  final first = {...state};
  final entry = TextEditingController();
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, update) {
        void add() {
          final name = Filed.clean(entry.text);
          entry.clear();
          if (name.isEmpty) return;
          final same = tags
              .where((t) => t.toLowerCase() == name.toLowerCase())
              .firstOrNull;
          update(() {
            if (same == null) tags.add(name);
            state[same ?? name] = true;
          });
        }

        return AlertDialog(
          title: heading(
            items.length == 1
                ? items.single.name
                : d.tr('{0} selected', items.length),
            20,
            2,
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  label('Folder'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final f in ['', ...folders])
                        ChoiceChip(
                          label: Text(f.isEmpty ? d.tr('No folder') : f),
                          selected: folder == f,
                          onSelected: (_) => update(() => folder = f),
                        ),
                      ActionChip(
                        avatar: const Icon(I.folderPlus, size: 16),
                        label: Text(d.tr('New folder')),
                        onPressed: () async {
                          final name = Filed.clean(
                            await _askName(d, 'New folder', '') ?? '',
                          );
                          if (name.isEmpty || !d.mounted) return;
                          update(() {
                            folder =
                                folders
                                    .where(
                                      (f) =>
                                          f.toLowerCase() == name.toLowerCase(),
                                    )
                                    .firstOrNull ??
                                name;
                            if (!folders.contains(folder)) folders.add(folder!);
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  label('Tags'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in tags)
                        FilterChip(
                          label: Text(t),
                          selected: state[t] ?? false,
                          // Some of them have it: a line instead of a check.
                          avatar: state[t] == null
                              ? const Icon(I.minus, size: 15)
                              : null,
                          onSelected: (_) =>
                              update(() => state[t] = !(state[t] ?? false)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: entry,
                          maxLength: Filed.longest,
                          onSubmitted: (_) => add(),
                          decoration: InputDecoration(
                            hintText: d.tr('Another tag, such as U16'),
                            counterText: '',
                          ),
                        ),
                      ),
                      icon(I.plus, 'Add tag', add),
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
            FilledButton(
              onPressed: () {
                // A tag still in the field was meant too.
                add();
                Navigator.pop(d, true);
              },
              child: Text(d.tr('Save')),
            ),
          ],
        );
      },
    ),
  );
  if (ok != true) return false;
  try {
    if (folder case final f? when f != before && f.isNotEmpty) lib.addFolder(f);
    for (final w in items) {
      final old = jsonEncode(w.filing);
      if (folder case final f? when f != before) w.folder = f;
      for (final MapEntry(key: t, value: on) in state.entries) {
        if (on == null || on == first[t]) continue;
        w.tags = on
            ? Filed.tidy([...w.tags, t])
            : [
                for (final o in w.tags)
                  if (o.toLowerCase() != t.toLowerCase()) o,
              ];
      }
      if (jsonEncode(w.filing) != old) lib.refile(w);
    }
  } catch (_) {
    if (c.mounted) c.message('Could not save. Check available storage.');
  }
  return true;
}

/// Asks for the name of a folder and makes it. Gives its name.
Future<String?> newFolder(BuildContext c, Library lib) async {
  final name = Filed.clean(await _askName(c, 'New folder', '') ?? '');
  if (name.isEmpty || !c.mounted) return null;
  try {
    lib.addFolder(name);
  } catch (_) {
    c.message('Could not save. Check available storage.');
    return null;
  }
  return lib.folders.firstWhere((f) => f.toLowerCase() == name.toLowerCase());
}

/// Shows what is not in [folder] yet and moves the chosen ones into it.
/// Gives true when something changed.
Future<bool> fillFolder(
  BuildContext c,
  Library lib,
  String folder,
  Iterable<Filed> items,
) async {
  final others = [
    for (final w in items)
      if (w.folder != folder) w,
  ];
  final chosen = <Filed>{};
  var query = '';
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, update) {
        final terms = Filed.terms(query);
        final shown = others.where((w) => w.matches(terms)).toList();
        return AlertDialog(
          title: heading(d.tr('Add to “{0}”', folder), 20, 2),
          contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
          content: SizedBox(
            width: 440,
            height: math.min(
              MediaQuery.sizeOf(d).height * .6,
              68 + others.length * 60,
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: TextField(
                    onChanged: (v) => update(() => query = v),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(I.search, size: 18),
                      hintText: d.tr('Search'),
                    ),
                  ),
                ),
                gap,
                Expanded(
                  child: shown.isEmpty
                      ? Center(child: quiet(d, d.tr('Try another name')))
                      : Material(
                          type: MaterialType.transparency,
                          child: ListView.builder(
                            itemCount: shown.length,
                            itemBuilder: (_, i) {
                              final w = shown[i];
                              return CheckboxListTile(
                                value: chosen.contains(w),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                title: Text(
                                  w.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                // It can be in one folder only.
                                subtitle: w.folder.isEmpty
                                    ? null
                                    : quiet(
                                        d,
                                        d.tr('Moves here from “{0}”', w.folder),
                                      ),
                                onChanged: (on) => update(
                                  () => on! ? chosen.add(w) : chosen.remove(w),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(d.tr('Cancel')),
            ),
            FilledButton(
              onPressed: chosen.isEmpty ? null : () => Navigator.pop(d, true),
              child: Text(
                chosen.isEmpty
                    ? d.tr('Add')
                    : '${d.tr('Add')}  ${chosen.length}',
              ),
            ),
          ],
        );
      },
    ),
  );
  if (ok != true) return false;
  try {
    for (final w in others.where(chosen.contains)) {
      final before = w.folder;
      try {
        lib.refile(w..folder = folder);
      } catch (_) {
        w.folder = before;
        rethrow;
      }
    }
  } catch (_) {
    if (c.mounted) c.message('Could not save. Check available storage.');
  }
  return true;
}

/// What an empty folder offers as long as there is something to put in.
class FillHint extends StatelessWidget {
  final VoidCallback fill;
  const FillHint(this.fill, {super.key});
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: FilledButton.icon(
      onPressed: fill,
      icon: const Icon(I.folderPlus, size: 17),
      label: Text(c.tr('Add to this folder')),
    ),
  );
}

/// What a folder itself can do. Gives its new name through [done], or null
/// once it is gone.
Widget folderMenu(
  BuildContext c,
  Library lib,
  String folder,
  ValueChanged<String?> done, {
  VoidCallback? fill,
}) => choiceMenu(
  'Folder options',
  I.ellipsis,
  {
    if (fill != null) 'Add to this folder': I.plus,
    if (lib.plays.any((p) => p.folder == folder)) 'Print folder': I.printer,
    'Rename folder': I.pencil,
    'Remove folder': I.trash2,
  },
  (action) async {
    if (action == 'Add to this folder') return fill!();
    try {
      if (action == 'Print folder') {
        return await printPlays(
          c,
          lib,
          [
            for (final p in lib.plays)
              if (p.folder == folder) p,
          ]..sort((a, b) => a.name.compareTo(b.name)),
          folder,
        );
      }
      if (action == 'Rename folder') {
        final name = Filed.clean(
          await _askName(c, 'Rename folder', folder) ?? '',
        );
        if (name.isEmpty || name == folder || !c.mounted) return;
        lib.renameFolder(folder, name);
        done(
          lib.folders.firstWhere((f) => f.toLowerCase() == name.toLowerCase()),
        );
      } else {
        final ok = await confirm(
          c,
          c.tr('Remove the folder “{0}”?', folder),
          'What is in it stays in your library.',
          act: 'Remove',
        );
        if (!ok || !c.mounted) return;
        lib.renameFolder(folder, '');
        done(null);
      }
    } catch (_) {
      if (c.mounted) c.message('Could not save. Check available storage.');
    }
  },
);

/// The tags in use, to see only what has all the chosen ones.
class TagRow extends StatelessWidget {
  final Iterable<Filed> items;
  final Set<String> chosen;
  final VoidCallback changed;
  const TagRow(this.items, this.chosen, this.changed, {super.key});

  static List<String> used(Iterable<Filed> items) =>
      Filed.tidy([for (final w in items) ...w.tags], limit: false)
        ..sort(byName);

  static bool passes(Filed w, Set<String> chosen) => chosen.every(w.tagged);

  @override
  Widget build(BuildContext c) {
    // A chosen one stays in sight, even when nothing has it any more.
    final tags = Filed.tidy([...chosen, ...used(items)], limit: false)
      ..sort(byName);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final t in tags)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterChip(
              label: Text(t),
              avatar: chosen.contains(t) ? null : const Icon(I.tag, size: 14),
              selected: chosen.contains(t),
              visualDensity: VisualDensity.compact,
              onSelected: (on) {
                on ? chosen.add(t) : chosen.remove(t);
                changed();
              },
            ),
          ),
      ],
    );
  }
}

/// What to do with everything that is selected.
class SelectBar extends StatelessWidget {
  final int count, all;
  final VoidCallback close, every, file, delete;
  final VoidCallback? share, print;
  const SelectBar({
    required this.count,
    required this.all,
    required this.close,
    required this.every,
    required this.file,
    required this.delete,
    this.share,
    this.print,
    super.key,
  });
  @override
  Widget build(BuildContext c) {
    final some = count > 0;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: c.colors.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          icon(I.x, 'Stop selecting', close),
          Expanded(
            child: Text(
              c.tr('{0} selected', count),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          icon(
            I.listChecks,
            count == all && some ? 'Select none' : 'Select all',
            all == 0 ? null : every,
          ),
          icon(I.folder, 'Folder and tags', some ? file : null),
          if (share case final share?)
            icon(I.share2, 'Share', some ? share : null),
          // The narrowest phones have no room for one more.
          if (print case final print? when MediaQuery.sizeOf(c).width >= 380)
            icon(I.printer, 'Print', some ? print : null),
          icon(
            I.trash2,
            'Delete',
            some ? delete : null,
            color: some ? c.colors.error : null,
          ),
        ],
      ),
    );
  }
}

/// The mark on a card while several are being selected.
class _Picked extends StatelessWidget {
  final bool? on;
  final Widget child;
  const _Picked(this.on, this.child);
  @override
  Widget build(BuildContext c) {
    final on = this.on;
    if (on == null) return child;
    return Semantics(
      selected: on,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          Positioned(
            left: 8,
            top: 8,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? c.colors.primary : c.colors.surface,
                border: Border.all(
                  color: on ? c.colors.primary : c.colors.outline,
                  width: 2,
                ),
              ),
              child: on
                  ? Icon(I.check, size: 16, color: c.colors.onPrimary)
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
