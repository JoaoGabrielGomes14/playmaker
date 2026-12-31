part of 'main.dart';

/// The library several coaches share through a folder they sync themselves.
class ClubPage extends StatefulWidget {
  final Library library;
  const ClubPage(this.library, {super.key});
  @override
  State<ClubPage> createState() => _ClubPage();
}

class _ClubPage extends State<ClubPage> {
  Library get lib => widget.library;
  late Club? club = Club.joined(lib);
  late final me = TextEditingController(text: club?.me ?? '');
  bool busy = false, failed = false, looked = false, open = false;

  @override
  void initState() {
    super.initState();
    if (club != null) look();
  }

  @override
  void dispose() {
    me.dispose();
    super.dispose();
  }

  /// Does [act] while the page waits. Says [trouble] when it fails.
  Future<bool> during(Future<void> Function() act, [String? trouble]) async {
    setState(() => busy = true);
    try {
      await act();
      return true;
    } catch (_) {
      if (mounted && trouble != null) context.message(trouble);
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> look() async {
    final fine = await during(club!.look);
    if (mounted)
      setState(() {
        failed = !fine;
        looked = looked || fine;
      });
  }

  Future<void> join() async {
    try {
      final depot = await Depot.choose(
        () => FilePicker.platform.getDirectoryPath(
          dialogTitle: context.tr('Choose the folder'),
        ),
      );
      if (depot == null || !mounted) return;
      final fresh = Club(lib, depot, me: Filed.clean(me.text));
      // Whatever goes wrong shows before this device belongs to it.
      await fresh.look();
      fresh.keep();
      if (mounted)
        setState(() {
          club = fresh;
          looked = true;
          failed = false;
        });
    } catch (_) {
      if (mounted) context.message('This folder cannot be used.');
    }
  }

  Future<void> leave() async {
    if (!await confirm(
          context,
          'Leave the club library?',
          'Everything stays here and in the folder. This device only stops comparing them.',
          act: 'Leave',
        ) ||
        !mounted)
      return;
    try {
      club!.leave();
      setState(() => club = null);
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  Future<void> rename() async {
    final name = await _line(
      context,
      'Your name for the others',
      'Name',
      value: club!.me,
      empty: true,
    );
    if (name == null || !mounted) return;
    setState(() => club!.me = name);
    try {
      club!.keep();
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  Future<void> add() async {
    final inside = {
      for (final a in club!.all)
        if (a.meet != Meet.gone) a.key,
    };
    final list = await Navigator.push<List<Object>>(
      context,
      MaterialPageRoute(builder: (_) => ThingsPage(lib, inside)),
    );
    if (list == null || list.isEmpty || !mounted) return;
    if (list.any((t) => t is Team) &&
        (!await confirm(
              context,
              'Share the names of your players?',
              'Everyone who can open the folder can read them.',
              act: 'Share',
              grave: false,
            ) ||
            !mounted))
      return;
    await during(
      () => club!.add(list),
      'Not everything could be written to the folder. Look again later.',
    );
  }

  Future<void> remove(Shared a) async {
    if (!await confirm(
          context,
          'Take it out of the club library?',
          context.tr(
            '“{0}” is taken out for everyone. Those who have it keep it.',
            a.name,
          ),
          act: 'Take out',
        ) ||
        !mounted)
      return;
    await during(
      () => club!.remove(a),
      'Not everything could be written to the folder. Look again later.',
    );
  }

  Future<void> apply() async {
    final fine = await during(
      club!.apply,
      'Not everything worked. What was done stays. Look again later.',
    );
    if (fine && mounted) context.message('You and the club have the same now.');
  }

  Widget start(BuildContext c) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    children: [
      Text(
        c.tr(
          'Several coaches use one library, through a folder you already share with a service of your choice, such as Nextcloud, Syncthing or Dropbox. Playmaker has no server and sees nothing of it.',
        ),
      ),
      const SizedBox(height: 14),
      for (final (glyph, text) in const [
        (
          I.folderOpen,
          'Every coach chooses the same shared folder. An empty one is best.',
        ),
        (
          I.gitBranch,
          'If two of you change the same play, nothing is lost: you see both and decide.',
        ),
        (
          I.users,
          'Everyone who can open the folder can see and change what is in it.',
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Icon(glyph, size: 20, color: c.colors.primary),
              const SizedBox(width: 14),
              Expanded(child: Text(c.tr(text))),
            ],
          ),
        ),
      const SizedBox(height: 8),
      TextField(
        controller: me,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: c.tr('Your name for the others'),
          helperText: c.tr('Optional. It stands next to what you change.'),
          helperMaxLines: 3,
          counterText: '',
        ),
      ),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: join,
          icon: const Icon(I.folderOpen, size: 17),
          label: Text(c.tr('Choose the folder')),
        ),
      ),
      if (Platform.isAndroid) ...[
        const SizedBox(height: 14),
        Text(
          c.tr(
            'Some services do not offer their folders to other apps. A club pack works with all of them.',
          ),
          style: TextStyle(fontSize: 13, color: c.colors.onSurfaceVariant),
        ),
      ],
    ],
  );

  Widget state(BuildContext c, Club club) {
    final mine = club.of(Meet.mine);
    final inside = [
      for (final a in club.all)
        if (a.meet != Meet.gone && a.meet != Meet.fresh) a,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 14, 24),
      children: [
        Row(
          children: [
            Icon(I.folder, size: 18, color: c.colors.onSurfaceVariant),
            gap,
            Expanded(
              child: Text(
                club.depot.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        if (failed)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Row(
              children: [
                Icon(I.triangleAlert, size: 18, color: warm(c)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    c.tr(
                      'The folder cannot be read now. Nothing was changed. Check that it is still there, then look again.',
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (club.arriving > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(c.tr('Still arriving: {0}', club.arriving)),
          ),
        if (club.missing > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              c.tr(
                'Not in the folder at the moment: {0}. Yours stay as they are.',
                club.missing,
              ),
            ),
          ),
        ..._arrivals(
          c,
          lib,
          club.of(Meet.clash),
          I.gitBranch,
          'Changed by both: {0}',
          'You changed these, and so did someone else. Choose for each.',
          below: (a) => _choice(c, lib, a, setState),
        ),
        ..._arrivals(
          c,
          lib,
          club.of(Meet.fresh),
          I.plus,
          'New: {0}',
          'They are added to your library.',
        ),
        ..._arrivals(
          c,
          lib,
          club.of(Meet.newer),
          I.sparkles,
          'Updated: {0}',
          'You did not change these. The versions you have go to the trash for 30 days.',
        ),
        ..._arrivals(
          c,
          lib,
          mine,
          I.arrowUp,
          'Changed by you: {0}',
          'The others get your version.',
        ),
        ..._arrivals(
          c,
          lib,
          club.of(Meet.gone),
          I.eyeOff,
          'No longer in the club library: {0}',
          'Yours stay as they are.',
        ),
        if (looked && club.nothing && !failed)
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: Row(
              children: [
                Icon(I.check, size: 20, color: c.colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    c.tr(
                      club.all.isEmpty
                          ? 'Nothing is in it yet. Add plays, moves or practices.'
                          : 'You and the club have the same.',
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (inside.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: heading(
              c.tr('In the club library: {0}', inside.length),
              16,
              2,
            ),
            trailing: Icon(open ? I.chevronUp : I.chevronDown, size: 18),
            onTap: () => setState(() => open = !open),
          ),
          if (open)
            for (final a in inside)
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
                        Text(a.name),
                        if (a.meet == Meet.dropped)
                          quiet(
                            c,
                            c.tr(
                              a.again
                                  ? 'Comes back with the next update.'
                                  : 'You deleted yours.',
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (a.meet == Meet.dropped)
                    icon(
                      a.again ? I.check : I.undo2,
                      'Bring back',
                      () => setState(() => a.again = !a.again),
                    ),
                  icon(I.x, 'Take out', busy ? null : () => remove(a)),
                ],
              ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext c) {
    final now = club;
    final back = now?.of(Meet.dropped).any((a) => a.again) ?? false;
    final ready = now != null && looked && (!now.nothing || back);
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
                      Expanded(child: heading(c.tr('Club library'), 20)),
                      if (now != null) ...[
                        if (busy)
                          const Padding(
                            padding: EdgeInsets.all(11),
                            child: SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        else
                          icon(I.rotateCw, 'Look again', look),
                        choiceMenu(
                          'Options',
                          I.ellipsis,
                          {
                            'Your name for the others': I.user,
                            'Leave the club library': I.x,
                          },
                          (v) => v == 'Leave the club library'
                              ? leave()
                              : rename(),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(child: now == null ? start(c) : state(c, now)),
                if (now != null) ...[
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: OverflowBar(
                        alignment: MainAxisAlignment.end,
                        overflowAlignment: OverflowBarAlignment.end,
                        spacing: 8,
                        overflowSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: busy || !looked || failed ? null : add,
                            icon: const Icon(I.plus, size: 17),
                            label: Text(c.tr('Add to the club')),
                          ),
                          FilledButton.icon(
                            onPressed: ready && !busy && !failed ? apply : null,
                            icon: const Icon(I.repeat, size: 17),
                            label: Text(c.tr('Bring both up to date')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chooses plays, moves and practices, one by one or by folder.
class ThingsPage extends StatefulWidget {
  final Library library;

  /// What is there already and not offered again.
  final Set<String> without;
  const ThingsPage(this.library, this.without, {super.key});
  @override
  State<ThingsPage> createState() => _ThingsPage();
}

class _ThingsPage extends State<ThingsPage> {
  late final all = {
    for (final e in widget.library.things().entries)
      if (!widget.without.contains(e.key)) e.key: e.value,
  };
  final chosen = <String>{};

  @override
  Widget build(BuildContext c) {
    final folders = <String, List<String>>{};
    for (final e in all.entries) {
      if (e.value case final Filed f when f is! Team && f.folder.isNotEmpty)
        (folders[f.folder] ??= []).add(e.key);
    }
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
                      Expanded(child: heading(c.tr('Add to the club'), 20)),
                      FilledButton(
                        onPressed: chosen.isEmpty
                            ? null
                            : () => Navigator.pop(c, [
                                for (final k in chosen) all[k]!,
                              ]),
                        child: Text('${c.tr('Add')}  ${chosen.length}'),
                      ),
                      gap,
                    ],
                  ),
                ),
                Expanded(
                  child: all.isEmpty
                      ? Center(
                          child: Text(c.tr('Everything is in it already.')),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          children: [
                            if (folders.isNotEmpty) ...[
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final f
                                      in folders.keys.toList()..sort(byName))
                                    FilterChip(
                                      avatar: const Icon(I.folder, size: 15),
                                      showCheckmark: false,
                                      label: Text('$f  ${folders[f]!.length}'),
                                      selected: chosen.containsAll(folders[f]!),
                                      onSelected: (on) => setState(
                                        () => on
                                            ? chosen.addAll(folders[f]!)
                                            : chosen.removeAll(folders[f]!),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                            ],
                            for (final kind in travels)
                              for (final e
                                  in [
                                    for (final e in all.entries)
                                      if (kindOf(e.key) == kind) e,
                                  ]..sort(
                                    (a, b) => byName(
                                      nameOf(a.value),
                                      nameOf(b.value),
                                    ),
                                  ))
                                CheckboxListTile(
                                  value: chosen.contains(e.key),
                                  dense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  secondary: Icon(
                                    _glyphOf(kind),
                                    size: 18,
                                    color: c.colors.primary,
                                  ),
                                  title: Text(
                                    nameOf(e.value),
                                    style: const TextStyle(fontSize: 14.5),
                                  ),
                                  onChanged: (on) => setState(
                                    () => on!
                                        ? chosen.add(e.key)
                                        : chosen.remove(e.key),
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
