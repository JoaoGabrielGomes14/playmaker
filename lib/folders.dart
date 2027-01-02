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

/// Everything that can go into a folder from its own page.
const _foldered = ['Plays', 'Footwork', 'Ball Handling', 'Practice'];

/// Shows what is not in [folder] yet, by kind, and puts the chosen ones in.
/// Ready-made moves stay where they are: a copy goes into the folder.
/// Gives true when something changed.
Future<bool> fillFolder(
  BuildContext c,
  Library lib,
  String folder, {
  String part = 'Plays',
}) async {
  Iterable<T> others<T extends Filed>(Iterable<T> all) =>
      all.where((w) => w.folder != folder);
  final ready = <Filed>{
    for (final m in footworkLessons()) m.speak(c.tr),
    for (final r in starters())
      r
        ..name = c.tr(r.name)
        ..note = c.tr(r.note),
  };
  final all = <String, List<Filed>>{
    'Plays': others(lib.plays).toList()
      ..sort((a, b) => b.changed.compareTo(a.changed)),
    'Footwork': [...others(lib.moves.read()), ...ready.whereType<Exercise>()],
    'Ball Handling': [
      ...others(lib.movements.read()),
      ...ready.whereType<Routine>(),
    ],
    'Practice': others(lib.plans.read()).toList(),
  };
  final from = Sources(lib, c.tr);
  final chosen = <Filed>{};
  final entry = TextEditingController();
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, update) {
        final terms = Filed.terms(entry.text);
        final shown = all[part]!.where((w) => w.matches(terms)).toList();
        final wide = d.room >= 380;
        return AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          title: heading(d.tr('Add to “{0}”', folder), 20, 2),
          contentPadding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
          content: SizedBox(
            width: 480,
            height: MediaQuery.sizeOf(d).height * .62,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: steps(
                            d,
                            _foldered,
                            part,
                            (v) => update(() => part = v),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: entry,
                          onChanged: (_) => update(() {}),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(I.search, size: 18),
                            hintText: d.tr('Search'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (shown.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: quiet(
                          d,
                          d.tr(
                            terms.isEmpty
                                ? 'They are all in this folder.'
                                : 'Try another name',
                          ),
                          lines: null,
                        ),
                      ),
                    ),
                  ),
                SliverList.builder(
                  itemCount: shown.length,
                  itemBuilder: (_, i) {
                    final w = shown[i];
                    return Material(
                      type: MaterialType.transparency,
                      child: CheckboxListTile(
                        key: ObjectKey(w),
                        value: chosen.contains(w),
                        controlAffinity: ListTileControlAffinity.leading,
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
                        subtitle: ready.contains(w)
                            ? quiet(d, d.tr('Ready-made, adds a copy'))
                            // It can be in one folder only.
                            : w.folder.isNotEmpty
                            ? quiet(d, d.tr('Moves here from “{0}”', w.folder))
                            : null,
                        secondary: wide
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: SizedBox(
                                  width: 76,
                                  height: 46,
                                  child: ExcludeSemantics(
                                    child: _small(d, w, from),
                                  ),
                                ),
                              )
                            : null,
                        onChanged: (on) => update(
                          () => on! ? chosen.add(w) : chosen.remove(w),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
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
    for (final w in all.values.expand((l) => l).where(chosen.contains)) {
      if (w is Work && ready.contains(w)) {
        final copy = switch (w) {
          final Exercise e => e.copy(),
          final Routine r => r.copy(),
          _ => throw ArgumentError('Not a ready-made one'),
        };
        // Its own picture, as long as nothing in it changes.
        final art = await rootBundle.load(packagedCover(w)!);
        final bytes = art.buffer.asUint8List(
          art.offsetInBytes,
          art.lengthInBytes,
        );
        validateCover(bytes);
        copy
          ..folder = folder
          ..view.style = lib.look.style
          ..setCover(bytes, custom: false);
        switch (copy) {
          case final Exercise e:
            lib.moves.save(e);
          case final Routine r:
            lib.movements.save(r);
        }
        continue;
      }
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

/// The picture of a move or movement: its own, the packaged one or a drawing.
Widget workPicture(BuildContext c, Work w) {
  Widget sketch() => CustomPaint(
    painter: switch (w) {
      final Exercise e => _FootMap(
        e.steps.last,
        e.steps,
        c.language,
        preview: true,
      ),
      final Routine r => PathMap(Motion(r), c.dark),
      _ => null,
    },
  );
  final own = w.cover, packaged = packagedCover(w);
  return ColoredBox(
    color: c.colors.surfaceContainerHigh,
    child: SizedBox.expand(
      child: own != null
          ? Image.memory(
              own,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => sketch(),
            )
          : packaged != null
          ? Image.asset(
              packaged,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => sketch(),
            )
          : sketch(),
    ),
  );
}

Widget _small(BuildContext c, Filed w, Sources from) => switch (w) {
  final Plan p => planPicture(c, from, p),
  final Play p => diagram(
    Board(p, TransitionPlan(p.slides.first), preview: true, dark: c.dark),
  ),
  final Work w => workPicture(c, w),
  _ => const SizedBox.shrink(),
};

/// The button that fills a folder, always with its name on it.
class FillButton extends StatelessWidget {
  final VoidCallback fill;
  const FillButton(this.fill, {super.key});
  @override
  Widget build(BuildContext c) => FilledButton.icon(
    onPressed: fill,
    icon: const Icon(I.folderPlus, size: 17),
    label: Text(
      c.tr('Add to this folder'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}

/// What an empty folder says.
class EmptyFolder extends StatelessWidget {
  final VoidCallback fill;
  const EmptyFolder(this.fill, {super.key});
  @override
  Widget build(BuildContext c) => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(I.folderOpen, size: 30, color: c.colors.outline),
          gap,
          heading(c.tr('This folder is empty'), 19, 2),
          const SizedBox(height: 4),
          Text(
            c.tr('Put plays, moves and practices in it.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: c.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          FillButton(fill),
        ],
      ),
    ),
  );
}

/// A move, a movement or a practice on the page of its folder.
class FolderCard extends StatelessWidget {
  final Library library;
  final Item work;
  final Sources from;
  final bool list;

  /// Called once something about it may have changed.
  final VoidCallback changed;
  const FolderCard(
    this.library,
    this.work, {
    required this.from,
    required this.list,
    required this.changed,
    super.key,
  });

  Future<void> open(BuildContext c) async {
    await Navigator.push(
      c,
      MaterialPageRoute<void>(
        builder: (_) => switch (work) {
          final Exercise e => Practice(library, e, editable: true),
          final Routine r => Workshop(library, r, own: true),
          final Plan p => Planner(library, p),
          _ => throw ArgumentError('Not a move'),
        },
      ),
    );
    changed();
  }

  Future<void> act(BuildContext c, String action) async {
    switch (action) {
      case 'Take out of this folder':
        takeOut(c, library, work);
      case 'Folder and tags':
        await fileAway(
          c,
          library,
          [work],
          TagRow.used([
            ...library.plays,
            ...library.moves.read(),
            ...library.movements.read(),
            ...library.plans.read(),
          ]),
        );
      case 'Delete':
        _discard(c, library, [() => library.discardWork(work)]);
    }
    changed();
  }

  @override
  Widget build(BuildContext c) {
    final art = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: switch (work) {
        final Work w => workPicture(c, w),
        final Plan p => planPicture(c, from, p),
        _ => const SizedBox.shrink(),
      },
    );
    final info = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                work.name,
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
                  ...switch (work) {
                    final Plan p => [
                      c.tr('{0} min', p.minutes),
                      if (occasion(c, p) case final day when day.isNotEmpty)
                        day,
                    ],
                    Exercise() => [c.tr('Footwork')],
                    _ => [c.tr('Ball Handling')],
                  },
                  ...work.tags,
                ].join('  ·  '),
              ),
            ],
          ),
        ),
        choiceMenu(
          switch (work) {
            Plan() => 'Practice options',
            Exercise() => 'Move options',
            _ => 'Movement options',
          },
          I.ellipsis,
          const {
            'Take out of this folder': I.x,
            'Folder and tags': I.folder,
            'Delete': I.trash2,
          },
          (v) => act(c, v),
        ),
      ],
    );
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => open(c),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: list
              ? Row(
                  children: [
                    SizedBox(width: c.compact ? 96 : 130, child: art),
                    const SizedBox(width: 12),
                    Expanded(child: info),
                  ],
                )
              : Column(
                  children: [
                    Expanded(child: art),
                    SizedBox(
                      height: 14 + 40 * c.letters,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: info,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Leaves it in the library, outside every folder.
void takeOut(BuildContext c, Library lib, Filed w) {
  final before = w.folder;
  try {
    lib.refile(w..folder = '');
  } catch (_) {
    w.folder = before;
    c.message('Could not save. Check available storage.');
  }
}

/// What a folder itself can do. Gives its new name through [done], or null
/// once it is gone.
Widget folderMenu(
  BuildContext c,
  Library lib,
  String folder,
  ValueChanged<String?> done,
) => choiceMenu(
  'Folder options',
  I.ellipsis,
  {
    if (lib.plays.any((p) => p.folder == folder)) 'Print folder': I.printer,
    'Rename folder': I.pencil,
    'Remove folder': I.trash2,
  },
  (action) async {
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
