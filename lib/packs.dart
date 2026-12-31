part of 'main.dart';

IconData _glyphOf(Scrap kind) => switch (kind) {
  Scrap.move => I.footprints,
  Scrap.routine || Scrap.part => I.hand,
  Scrap.plan => I.clipboardList,
  Scrap.team => I.shirt,
  Scrap.formation => I.users,
  Scrap.play => I.bookOpen,
};

/// How many of each kind, in words: "Plays: 12 · Footwork: 3".
String _tally(BuildContext c, Iterable<Object> things) {
  final count = <Scrap, int>{};
  for (final t in things) {
    final kind = kindOf(keyOf(t));
    count[kind] = (count[kind] ?? 0) + 1;
  }
  const words = {
    Scrap.play: 'Plays',
    Scrap.move: 'Footwork',
    Scrap.routine: 'Ball Handling',
    Scrap.plan: 'Practice',
    Scrap.team: 'Teams',
  };
  return [
    for (final kind in travels)
      if (count[kind] case final n?) '${c.tr(words[kind]!)}: $n',
  ].join('  ·  ');
}

/// The packs a coach makes for others, and the ones that came from others.
class PacksPage extends StatefulWidget {
  final Library library;
  final Future<void> Function() open;
  const PacksPage(this.library, this.open, {super.key});
  @override
  State<PacksPage> createState() => _PacksPage();
}

class _PacksPage extends State<PacksPage> {
  Library get lib => widget.library;
  late List<Recipe> mine;
  late List<Pack> got;
  late Map<String, Object> all;
  @override
  void initState() {
    super.initState();
    read();
  }

  void read() {
    mine = lib.readRecipes();
    got = lib.readPacks();
    all = lib.things();
  }

  Future<void> edit(Recipe r) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => PackPage(lib, r)),
    );
    if (mounted) setState(read);
  }

  Future<void> create() async {
    final name = await _line(
      context,
      'New pack',
      'Name of the pack',
      act: 'Create',
    );
    if (name == null || !mounted) return;
    final r = Recipe(name);
    try {
      lib.saveRecipe(r);
    } catch (_) {
      return context.message('Could not save. Check available storage.');
    }
    await edit(r);
  }

  Future<void> remove(Recipe r) async {
    if (!await confirm(
          context,
          'Delete this pack?',
          context.tr(
            'Your plays stay. A pack made anew counts as another one for the people who have “{0}”.',
            r.name,
          ),
        ) ||
        !mounted)
      return;
    try {
      lib.saveRecipes([
        for (final o in mine)
          if (o.id != r.id) o,
      ]);
    } catch (_) {
      context.message('Could not delete. Try again.');
    }
    setState(read);
  }

  Future<void> forget(Pack p) async {
    if (!await confirm(
          context,
          'Forget this pack?',
          context.tr(
            'Everything that came with “{0}” stays. The next version cannot tell any more what you changed, so it asks.',
            p.name,
          ),
          act: 'Forget',
        ) ||
        !mounted)
      return;
    try {
      lib.forgetPack(p.id);
    } catch (_) {
      context.message('Could not delete. Try again.');
    }
    setState(read);
  }

  Widget row(
    IconData glyph,
    String name,
    String info,
    VoidCallback? tap,
    Widget end,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: context.colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: tap,
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
        leading: Icon(glyph, size: 21, color: context.colors.primary),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(info),
        trailing: end,
      ),
    ),
  );

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(c.tr('Club packs'))),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Text(
                c.tr(
                  'One file for the other coaches: folders, plays, moves and practices. When you share it again, they see what is new, and nothing they changed is replaced without asking.',
                ),
                style: TextStyle(color: c.colors.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: create,
                    icon: const Icon(I.plus, size: 17),
                    label: Text(c.tr('New pack')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(c);
                      await widget.open();
                    },
                    icon: const Icon(I.folderOpen, size: 17),
                    label: Text(c.tr('Open a pack')),
                  ),
                ],
              ),
              if (mine.isNotEmpty) ...[
                const SizedBox(height: 22),
                heading(c.tr('Packs you make'), 17),
                const SizedBox(height: 10),
                for (final r in mine)
                  row(
                    I.box,
                    r.name,
                    [
                      c.tr(
                        r.version == 0 ? 'Not shared yet' : 'Version {0}',
                        r.version,
                      ),
                      _tally(c, r.pick(lib, all)),
                    ].where((t) => t.isNotEmpty).join('  ·  '),
                    () => edit(r),
                    icon(I.trash2, 'Delete', () => remove(r)),
                  ),
              ],
              if (got.isNotEmpty) ...[
                const SizedBox(height: 22),
                heading(c.tr('Packs you received'), 17),
                const SizedBox(height: 10),
                for (final p in got)
                  row(
                    I.fileInput,
                    p.name,
                    [
                      c.tr('Version {0}', p.version),
                      _day(c, p.made),
                      _tally(c, p.things.values),
                    ].join('  ·  '),
                    null,
                    icon(I.x, 'Forget', () => forget(p)),
                  ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// What goes into a pack. Every choice is kept at once.
class PackPage extends StatefulWidget {
  final Library library;
  final Recipe recipe;
  const PackPage(this.library, this.recipe, {super.key});
  @override
  State<PackPage> createState() => _PackPage();
}

class _PackPage extends State<PackPage> {
  Library get lib => widget.library;
  Recipe get r => widget.recipe;
  late final note = TextEditingController(text: r.note);
  late final all = lib.things();
  final open = <Scrap>{};
  bool busy = false;

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  void change(VoidCallback act) {
    setState(act);
    try {
      lib.saveRecipe(r);
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  Future<void> rename() async {
    final name = await _line(
      context,
      'Rename',
      'Name of the pack',
      value: r.name,
    );
    if (name != null && mounted) change(() => r.name = name);
  }

  Future<void> send() async {
    setState(() => busy = true);
    try {
      final file = Pack.write(lib, r), now = Pack.essence(file);
      if (now == r.sent) {
        final again = await confirm(
          context,
          'Nothing new in it',
          context.tr(
            'It is the same as version {0}. Share it once more as it is?',
            r.version,
          ),
          act: 'Share',
          grave: false,
        );
        if (!again || !mounted) return;
        file['version'] = r.version;
      }
      final path = await lib.exportText(
        '${r.name} ${file['version']}',
        jsonEncode(file),
      );
      // Closing the window that asks where to is not sharing.
      if (path == null && !handheld || !mounted) return;
      change(() {
        r
          ..version = file['version'] as int
          ..sent = now
          ..note = '';
        note.clear();
      });
      if (path != null) context.message(context.tr('Saved to {0}', path));
    } catch (_) {
      if (mounted)
        context.message('Could not share. Try saving somewhere else.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// The single things of one kind, folded away until they are needed.
  Widget part(Scrap kind, String title) {
    final c = context;
    final list = [
      for (final e in all.entries)
        if (kindOf(e.key) == kind) e,
    ]..sort((a, b) => byName(nameOf(a.value), nameOf(b.value)));
    if (list.isEmpty) return const SizedBox();
    final picked = list.where((e) => r.things.contains(e.key)).length;
    final shown = open.contains(kind);
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          dense: true,
          leading: Icon(_glyphOf(kind), size: 19, color: c.colors.primary),
          title: Text(
            c.tr(title),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
          subtitle: picked == 0 ? null : Text(c.tr('Chosen: {0}', picked)),
          trailing: Icon(shown ? I.chevronUp : I.chevronDown, size: 18),
          onTap: () =>
              setState(() => shown ? open.remove(kind) : open.add(kind)),
        ),
        if (shown)
          for (final e in list)
            () {
              final folder = (e.value as Filed).folder;
              final along = folder.isNotEmpty && r.folders.contains(folder);
              return CheckboxListTile(
                value: along || r.things.contains(e.key),
                dense: true,
                contentPadding: const EdgeInsets.only(left: 38, right: 4),
                title: Text(
                  nameOf(e.value),
                  style: const TextStyle(fontSize: 14.5),
                ),
                subtitle: folder.isEmpty ? null : Text(folder),
                onChanged: along
                    ? null
                    : (on) => change(
                        () =>
                            on! ? r.things.add(e.key) : r.things.remove(e.key),
                      ),
              );
            }(),
      ],
    );
  }

  @override
  Widget build(BuildContext c) {
    final folders = <String, int>{};
    for (final e in all.values) {
      final folder = e is Team ? '' : (e as Filed).folder;
      if (folder.isNotEmpty) folders[folder] = (folders[folder] ?? 0) + 1;
    }
    final inside = r.pick(lib, all);
    final teams = all.values.whereType<Team>().isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    children: [
                      icon(I.arrowLeft, 'Back', () => Navigator.maybePop(c)),
                      Expanded(child: heading(r.name, 20)),
                      icon(I.pencil, 'Rename', rename),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                    children: [
                      if (folders.isNotEmpty) ...[
                        label('Whole folders'),
                        const SizedBox(height: 2),
                        quiet(
                          c,
                          c.tr('What you add to them later comes along too.'),
                          lines: null,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final f in folders.keys.toList()..sort(byName))
                              FilterChip(
                                avatar: const Icon(I.folder, size: 15),
                                label: Text('$f  ${folders[f]}'),
                                selected: r.folders.contains(f),
                                showCheckmark: false,
                                onSelected: (on) => change(
                                  () => on
                                      ? r.folders.add(f)
                                      : r.folders.remove(f),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      label('One by one'),
                      part(Scrap.play, 'Plays'),
                      part(Scrap.move, 'Footwork'),
                      part(Scrap.routine, 'Ball Handling'),
                      part(Scrap.plan, 'Practice'),
                      if (all.values.every((t) => t is Team))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: quiet(
                            c,
                            c.tr('Your plays and moves will be listed here.'),
                            lines: null,
                          ),
                        ),
                      if (teams)
                        SwitchListTile(
                          value: r.names,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          title: Text(c.tr('With teams and names')),
                          subtitle: Text(
                            c.tr(
                              'Everyone who gets the file can read the names of your players.',
                            ),
                          ),
                          onChanged: (v) => change(() => r.names = v),
                        ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: note,
                        maxLines: 3,
                        minLines: 1,
                        maxLength: 500,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText: c.tr('What is new?'),
                          hintText: c.tr('A few words for the other coaches'),
                          counterText: '',
                        ),
                        onChanged: (v) => change(() => r.note = v),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          inside.isEmpty
                              ? c.tr('Choose what goes in.')
                              : _tally(c, inside),
                          maxLines: 3,
                        ),
                      ),
                      gap,
                      Expanded(
                        flex: 3,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            onPressed: inside.isEmpty || busy ? null : send,
                            icon: const Icon(I.share2, size: 17),
                            label: Text(
                              c.tr('Share version {0}', r.version + 1),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows what a pack would do here, and does it when asked. Gives true once
/// something came in.
Future<bool> openPack(BuildContext c, Library lib, Object? data) async {
  final Receiving plan;
  try {
    plan = Receiving(lib, Pack.parse(data));
  } catch (_) {
    c.message('This pack could not be read.');
    return false;
  }
  return await Navigator.push<bool>(
        c,
        MaterialPageRoute(builder: (_) => PackArrival(plan)),
      ) ??
      false;
}

class PackArrival extends StatefulWidget {
  final Receiving plan;
  const PackArrival(this.plan, {super.key});
  @override
  State<PackArrival> createState() => _PackArrival();
}

class _PackArrival extends State<PackArrival> {
  Receiving get plan => widget.plan;
  Library get lib => plan.library;

  void apply() {
    try {
      plan.apply();
    } catch (_) {
      lib.changes.value++;
      context.message(
        'Not everything could be added. Free some space and open the pack again.',
      );
      return Navigator.pop(context, true);
    }
    context.message(context.tr('“{0}” is in your library.', plan.pack.name));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext c) {
    final pack = plan.pack;
    final known = plan.of(Meet.same).length + plan.of(Meet.mine).length;
    final any = plan.all.any(
      (a) => switch (a.meet) {
        Meet.fresh || Meet.newer || Meet.clash => true,
        Meet.dropped => a.again,
        _ => false,
      },
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    children: [
                      icon(I.x, 'Close', () => Navigator.maybePop(c)),
                      Expanded(child: heading(pack.name, 20)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 14, 20),
                    children: [
                      quiet(
                        c,
                        [
                          c.tr('Version {0}', pack.version),
                          _day(c, pack.made),
                          if (plan.known case final k?)
                            c.tr('You have version {0}', k.version),
                        ].join('  ·  '),
                      ),
                      if (plan.older)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Row(
                            children: [
                              Icon(I.triangleAlert, size: 18, color: warm(c)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  c.tr(
                                    'This file is older than the version you have.',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (pack.note.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 12, right: 6),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: c.colors.surfaceContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(pack.note),
                        ),
                      if (pack.damaged > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            c.tr('Could not be read: {0}', pack.damaged),
                          ),
                        ),
                      ..._arrivals(
                        c,
                        lib,
                        plan.of(Meet.clash),
                        I.gitBranch,
                        'Changed by both: {0}',
                        'You changed these, and so did the pack. Choose for each.',
                        below: (a) => _choice(c, lib, a, setState),
                      ),
                      ..._arrivals(
                        c,
                        lib,
                        plan.of(Meet.fresh),
                        I.plus,
                        'New: {0}',
                        'They are added to your library.',
                      ),
                      ..._arrivals(
                        c,
                        lib,
                        plan.of(Meet.newer),
                        I.sparkles,
                        'Updated: {0}',
                        'You did not change these. The versions you have go to the trash for 30 days.',
                      ),
                      ..._arrivals(
                        c,
                        lib,
                        plan.of(Meet.dropped),
                        I.trash2,
                        'You deleted: {0}',
                        'They stay away unless you want them back.',
                        below: (a) => _again(c, a, setState),
                      ),
                      ..._arrivals(
                        c,
                        lib,
                        plan.of(Meet.gone),
                        I.eyeOff,
                        'No longer in the pack: {0}',
                        'Yours stay as they are.',
                      ),
                      if (known > 0) ...[
                        const SizedBox(height: 18),
                        quiet(c, c.tr('Nothing to do for: {0}', known)),
                      ],
                    ],
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: any
                      ? SizedBox(
                          width: double.infinity,
                          child: OverflowBar(
                            alignment: MainAxisAlignment.end,
                            overflowAlignment: OverflowBarAlignment.end,
                            spacing: 8,
                            overflowSpacing: 6,
                            children: [
                              TextButton(
                                onPressed: () => Navigator.pop(c),
                                child: Text(c.tr('Not now')),
                              ),
                              FilledButton(
                                onPressed: apply,
                                child: Text(
                                  c.tr(
                                    plan.known == null
                                        ? 'Add to my library'
                                        : 'Update my library',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: Text(
                                c.tr('Everything in it is already here.'),
                              ),
                            ),
                            gap,
                            FilledButton(
                              onPressed: apply,
                              child: Text(c.tr('Done')),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _watch(BuildContext c, Library lib, Object? thing) => thing is Play
    ? icon(I.play, 'Watch', () => showMovie(c, thing, lib))
    : const SizedBox();

/// One thing that arrives, with what is different about it.
Widget _arrival(BuildContext c, Library lib, Arrival a, {Widget? below}) {
  final there = a.there;
  final said = a.here == null || there == null || a.meet == Meet.gone
      ? ''
      : (a.meet == Meet.mine
                ? differences(there, a.here!)
                : differences(a.here!, there))
            .map((d) => c.tr(d.$1, d.$2.firstOrNull, d.$2.elementAtOrNull(1)))
            .join(' · ');
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              _glyphOf(kindOf(a.key)),
              size: 18,
              color: c.colors.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.name,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  if (a.meet == Meet.newer ||
                      a.meet == Meet.clash ||
                      a.meet == Meet.mine)
                    quiet(c, said.isEmpty ? c.tr('Small changes') : said),
                  // Who it is from, in a library that several share.
                  if (a case Shared(:final from?) when a.meet != Meet.mine)
                    quiet(
                      c,
                      [
                        if (from.by.isNotEmpty) from.by,
                        _day(c, from.at),
                      ].join('  ·  '),
                    ),
                ],
              ),
            ),
            if (there != null && a.meet != Meet.clash)
              _watch(c, lib, a.shown)
            else
              const SizedBox(height: 40),
          ],
        ),
        ?below,
      ],
    ),
  );
}

/// Everything that stands in the same way to what is here.
Iterable<Widget> _arrivals(
  BuildContext c,
  Library lib,
  Iterable<Arrival> all,
  IconData glyph,
  String title,
  String info, {
  Widget Function(Arrival a)? below,
}) sync* {
  final list = all.toList();
  if (list.isEmpty) return;
  yield Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(glyph, size: 20, color: c.colors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading(c.tr(title, list.length), 16, 2),
              Text(
                c.tr(info),
                style: TextStyle(
                  fontSize: 13,
                  color: c.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  for (final a in list) {
    yield Padding(
      padding: const EdgeInsets.only(left: 30),
      child: _arrival(c, lib, a, below: below?.call(a)),
    );
  }
}

const _picks = {
  Pick.both: 'Keep both',
  Pick.theirs: 'Use the new one',
  Pick.mine: 'Keep mine',
};

/// Both can be watched before one is chosen.
Widget _choice(
  BuildContext c,
  Library lib,
  Arrival a,
  void Function(VoidCallback) change,
) => Padding(
  padding: const EdgeInsets.fromLTRB(30, 6, 0, 10),
  child: Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (thing, name) in [
        (a.here, 'Watch yours'),
        (a.there, 'Watch the new one'),
      ])
        if (thing case final Play p)
          OutlinedButton.icon(
            onPressed: () => showMovie(c, p, lib),
            icon: const Icon(I.play, size: 14),
            label: Text(c.tr(name)),
          ),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: steps(
          c,
          [..._picks.values],
          _picks[a.pick]!,
          (v) => change(
            () => a.pick = _picks.entries.firstWhere((e) => e.value == v).key,
          ),
        ),
      ),
    ],
  ),
);

Widget _again(BuildContext c, Arrival a, void Function(VoidCallback) change) =>
    Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 20),
        child: chip(
          c,
          'Bring back',
          a.again ? I.check : I.undo2,
          a.again,
          () => change(() => a.again = !a.again),
        ),
      ),
    );
