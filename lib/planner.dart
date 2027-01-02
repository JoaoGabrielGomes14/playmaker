part of 'main.dart';

/// Everything a practice can show, found once per page.
class Sources {
  final Library library;
  final String Function(String) tr;
  Sources(this.library, this.tr) {
    refresh();
  }

  /// The ready-made ones by their English names, which plans remember.
  late final readyMoves = {
    for (final m in footworkLessons()) m.name: m.speak(tr),
  };
  late final readyRoutines = {
    for (final r in starters())
      r.name: r
        ..name = tr(r.name)
        ..note = tr(r.note),
  };
  late List<Exercise> moves;
  late List<Routine> routines;
  void refresh() {
    moves = library.moves.read();
    routines = library.movements.read();
  }

  /// The play or move of an activity, or null when it has none or it is gone.
  Item? _work(Activity a) => switch (a.topic) {
    Topic.footwork =>
      a.ready
          ? readyMoves[a.link]
          : moves.where((m) => m.id == a.link).firstOrNull,
    Topic.handling =>
      a.ready
          ? readyRoutines[a.link]
          : routines.where((m) => m.id == a.link).firstOrNull,
    _ => null,
  };
  Filed? of(Activity a) => a.topic == Topic.play
      ? library.plays.where((p) => p.id == a.link).firstOrNull
      : _work(a);

  /// Seconds a ball handling movement takes once, as it is watched.
  double? once(Activity a) => switch (of(a)) {
    final Routine r => Motion(r).total / r.view.speed,
    _ => null,
  };

  /// Its name now, which may have changed since it was added.
  String name(Activity a) => of(a)?.name ?? a.name;
  bool lost(Activity a) => a.topic != Topic.other && of(a) == null;

  /// All that can be added of one kind, own ones first.
  List<Activity> all(Topic topic) => switch (topic) {
    Topic.play => [
      for (final p in [
        ...library.plays,
      ]..sort((a, b) => b.changed.compareTo(a.changed)))
        Activity(p.name, topic: topic, link: p.id),
    ],
    Topic.footwork => [
      for (final m in moves) Activity(m.name, topic: topic, link: m.id),
      for (final e in readyMoves.entries)
        Activity(e.value.name, topic: topic, link: e.key, ready: true),
    ],
    Topic.handling => [
      for (final m in routines)
        Activity(
          m.name,
          topic: topic,
          link: m.id,
          dose: m.dose?.copy(),
          minutes: m.dose?.minutes(Motion(m).total / m.view.speed) ?? 10,
        ),
      for (final e in readyRoutines.entries)
        Activity(e.value.name, topic: topic, link: e.key, ready: true),
    ],
    Topic.other => [
      for (final (name, minutes) in _ideas)
        Activity(tr(name), minutes: minutes),
    ],
  };
  static const _ideas = [
    ('Warm-up', 10),
    ('Form shooting', 10),
    ('Shooting in pairs', 10),
    ('Shell drill', 12),
    ('Scrimmage', 15),
    ('Free throws', 5),
    ('Water break', 3),
    ('Cool-down and talk', 5),
  ];

  Future<void> show(BuildContext c, Activity a) async {
    final Widget page;
    switch (of(a)) {
      case final Play p:
        page = Playback(p, library);
      case final Exercise m:
        page = Practice(library, m, editable: !a.ready);
      case final Routine r when a.dose != null:
        page = Drilling(r, a.dose!);
      case final Routine r:
        page = Workshop(library, r, own: !a.ready);
      default:
        return;
    }
    await Navigator.push(c, MaterialPageRoute(builder: (_) => page));
    refresh();
  }
}

/// A small picture of what an activity shows.
Widget activityPicture(BuildContext c, Sources from, Activity a) {
  Widget glyph(IconData i) => ColoredBox(
    color: c.colors.surfaceContainerHigh,
    child: Center(child: Icon(i, size: 20, color: c.colors.onSurfaceVariant)),
  );
  final work = from.of(a);
  return ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: switch (work) {
      final Play p => IgnorePointer(
        child: diagram(
          Board(p, TransitionPlan(p.slides.first), preview: true, dark: c.dark),
        ),
      ),
      final Work w when a.ready && packagedCover(w) != null => Image.asset(
        packagedCover(w)!,
        fit: BoxFit.cover,
        cacheWidth: 240,
        errorBuilder: (_, _, _) => glyph(I.footprints),
      ),
      final Work w when w.cover != null => Image.memory(
        w.cover!,
        fit: BoxFit.cover,
        cacheWidth: 240,
        errorBuilder: (_, _, _) => glyph(I.footprints),
      ),
      _ => glyph(switch (a.topic) {
        Topic.play => I.bookOpen,
        Topic.footwork => I.footprints,
        Topic.handling => I.hand,
        Topic.other => I.clipboardList,
      }),
    },
  );
}

/// A few small pictures of what a practice holds, in the place where a play
/// or a move has its own.
Widget planPicture(BuildContext c, Sources from, Plan p) {
  final some = [
    for (final a in p.activities)
      if (a.topic != Topic.other && from.of(a) != null) a,
  ].take(3).toList();
  Widget part(Activity a) =>
      SizedBox.expand(child: activityPicture(c, from, a));
  return RepaintBoundary(
    child: switch (some) {
      [] => DecoratedBox(
        decoration: BoxDecoration(
          color: c.colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(10),
        ),
        child: SizedBox.expand(
          child: Icon(I.clipboardList, size: 28, color: c.colors.outline),
        ),
      ),
      [final a] => part(a),
      [final a, final b] => Row(
        children: [
          Expanded(child: part(a)),
          const SizedBox(width: 4),
          Expanded(child: part(b)),
        ],
      ),
      [final a, ...final rest] => Row(
        children: [
          Expanded(flex: 2, child: part(a)),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              children: [
                for (final (i, b) in rest.indexed) ...[
                  if (i > 0) const SizedBox(height: 4),
                  Expanded(child: part(b)),
                ],
              ],
            ),
          ),
        ],
      ),
    },
  );
}

/// The day and the team of a practice, as far as they are known.
String occasion(BuildContext c, Plan p) => [
  if (p.day case final d?)
    d.year == DateTime.now().year
        ? MaterialLocalizations.of(c).formatMediumDate(d)
        : MaterialLocalizations.of(c).formatShortDate(d),
  if (p.team.isNotEmpty) p.team,
].join('  ·  ');

/// The library page of practices.
class Plans extends StatefulWidget {
  final Library library;
  final String query;
  final Widget? title;
  const Plans(this.library, {this.query = '', this.title, super.key});
  @override
  State<Plans> createState() => _Plans();
}

class _Plans extends State<Plans> {
  Library get lib => widget.library;
  late List<Plan> mine = lib.plans.read();
  String filter = 'All';
  final tagged = <String>{};
  String folder = '';
  late final Sources from = Sources(lib, context.tr);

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

  void reread() => setState(() {
    mine = lib.plans.read();
    from.refresh();
  });

  String fresh(String base) {
    final names = {for (final p in mine) p.name};
    var name = base;
    for (int i = 2; names.contains(name); i++) {
      name = '$base $i';
    }
    return name;
  }

  /// A practice from nothing or from a pattern.
  Future<void> create() async {
    final own = mine.where((p) => p.template).toList(), ready = patterns();
    final from = await showDialog<Plan>(
      context: context,
      builder: (d) {
        Widget row(Plan p, String name, String info, IconData glyph) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: d.colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.pop(d, p),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Icon(glyph, size: 20, color: d.colors.primary),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          quiet(d, info),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        String size(Plan p) => d.tr('{0} min', p.minutes);
        return AlertDialog(
          title: heading(d.tr('New practice'), 20),
          contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  row(
                    Plan(''),
                    d.tr('Empty practice'),
                    d.tr('Put it together yourself'),
                    I.plus,
                  ),
                  for (final p in own) row(p, p.name, size(p), I.star),
                  for (final p in ready)
                    row(p, d.tr(p.name), size(p), I.clipboardList),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(d.tr('Cancel')),
            ),
          ],
        );
      },
    );
    if (from == null || !mounted) return;
    final Plan plan;
    if (from.name.isEmpty) {
      plan = Plan(fresh(context.tr('New practice')));
    } else {
      plan = from.copy()
        ..template = false
        ..day = null;
      if (ready.contains(from)) {
        plan.name = context.tr(from.name);
        for (final a in plan.activities) {
          a
            ..name = context.tr(a.name)
            ..note = a.note.isEmpty ? '' : context.tr(a.note)
            ..gear = a.gear.isEmpty ? '' : context.tr(a.gear);
        }
      }
      plan.name = fresh(plan.name);
    }
    keep(plan..folder = folder);
  }

  void keep(Plan p) {
    try {
      lib.plans.save(p);
    } catch (_) {
      return context.message('Could not save. Check available storage.');
    }
    open(p);
  }

  Future<void> open(Plan p) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => Planner(lib, p)),
    );
    if (mounted) reread();
  }

  Future<void> act(String action, Plan p) async {
    try {
      switch (action) {
        case 'Duplicate':
          keep(twinOf(p, fresh('${p.name} ${context.tr('copy')}')));
        case 'Use as a template' || 'Not a template':
          p.template = !p.template;
          lib.plans.refile(p);
          reread();
        case 'Folder and tags':
          if (await fileAway(context, lib, [
                p,
              ], TagRow.used([...lib.plays, ...mine])) &&
              mounted)
            reread();
        case 'Share':
          await sharePlan(context, lib, p);
        case 'Print':
          await printPlan(context, lib, p);
        case 'Delete':
          _discard(context, lib, [() => lib.discardWork(p)]);
          reread();
      }
    } catch (_) {
      if (mounted) context.message('Could not save. Check available storage.');
    }
  }

  Future<void> fill() async {
    if (await fillFolder(context, lib, folder, part: 'Practice') && mounted)
      reread();
  }

  Widget card(Plan p) {
    final c = context, when = occasion(context, p);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => open(p),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              Expanded(child: ExcludeSemantics(child: planPicture(c, from, p))),
              SizedBox(
                height: 14 + 40 * c.letters,
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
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
                              [
                                c.tr('{0} min', p.minutes),
                                if (when.isNotEmpty) when,
                                if (p.template) c.tr('Template'),
                              ].join('  ·  '),
                            ),
                          ],
                        ),
                      ),
                      choiceMenu('Practice options', I.ellipsis, {
                        'Duplicate': I.copy,
                        p.template ? 'Not a template' : 'Use as a template':
                            I.star,
                        'Folder and tags': I.folder,
                        'Share': I.share2,
                        'Print': I.printer,
                        'Delete': I.trash2,
                      }, (v) => act(v, p)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The folders, always in sight, and the way to make one.
  Widget shelves(BuildContext c) {
    final names = Filed.tidy([
      ...lib.folders,
      for (final p in mine) p.folder,
    ], limit: false)..sort(byName);
    if (folder.isNotEmpty && !names.contains(folder)) folder = '';
    final templates = mine.any((p) => p.template);
    if (!templates) filter = 'All';
    Widget one(String text, IconData glyph, bool on, VoidCallback tap) =>
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: FilterChip(
            label: Text(text),
            avatar: Icon(glyph, size: 15),
            showCheckmark: false,
            selected: on,
            onSelected: (_) => setState(tap),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (names.isNotEmpty)
            one(
              c.tr('All folders'),
              I.clipboardList,
              folder.isEmpty && filter == 'All',
              () {
                folder = '';
                filter = 'All';
              },
            ),
          for (final f in names)
            one(f, I.folder, folder == f, () => folder = folder == f ? '' : f),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ActionChip(
              avatar: const Icon(I.folderPlus, size: 15),
              label: Text(c.tr('New folder')),
              onPressed: () async {
                final name = await newFolder(context, lib);
                if (name != null && mounted) setState(() => folder = name);
              },
            ),
          ),
          if (templates)
            one(
              c.tr('Templates'),
              I.star,
              filter != 'All',
              () => filter = filter == 'All' ? 'Templates' : 'All',
            ),
          TagRow(mine, tagged, () => setState(() {})),
        ],
      ),
    );
  }

  Widget empty(BuildContext c) {
    final searching = widget.query.isNotEmpty;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              searching ? I.search : I.clipboardList,
              size: 30,
              color: c.colors.outline,
            ),
            gap,
            heading(
              c.tr(searching ? 'No matching practices' : 'No practices yet'),
              19,
            ),
            const SizedBox(height: 4),
            Text(
              c.tr(
                searching
                    ? 'Try another name'
                    : 'Plan a session with your plays, moves and own activities, then run it with a timer.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(color: c.colors.onSurfaceVariant),
            ),
            if (!searching) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: create,
                icon: const Icon(I.plus, size: 16),
                label: Text(c.tr('New practice')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final row = shelves(c);
    final terms = Filed.terms(widget.query);
    final data = [
      for (final p in mine)
        if ((filter == 'All' || p.template) &&
            (folder.isEmpty || p.folder == folder) &&
            TagRow.passes(p, tagged) &&
            p.matches(terms))
          p,
    ];
    final bare = folder.isNotEmpty && !mine.any((p) => p.folder == folder);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.title case final title?) ...[
          title,
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(child: row),
            if (folder.isNotEmpty) ...[
              gap,
              if (!bare && !c.compact) ...[FillButton(fill), gap],
              folderMenu(
                c,
                lib,
                folder,
                (name) => setState(() => folder = name ?? ''),
              ),
            ],
          ],
        ),
        if (folder.isNotEmpty && !bare && c.compact) ...[
          gap,
          SizedBox(width: double.infinity, child: FillButton(fill)),
        ],
        const SizedBox(height: 12),
        Expanded(
          child: bare
              ? EmptyFolder(fill)
              : data.isEmpty
              ? empty(c)
              : LayoutBuilder(
                  builder: (_, box) {
                    final count = math.max(1, (box.maxWidth / 300).round());
                    return GridView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: count,
                        mainAxisExtent:
                            ((box.maxWidth - (count - 1) * 16) / count * .42)
                                .clamp(110, 170) +
                            26 +
                            40 * c.letters,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 16,
                      ),
                      itemCount: data.length,
                      itemBuilder: (_, i) => card(data[i]),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

Future<void> sharePlan(BuildContext c, Library lib, Plan p) async {
  try {
    final path = await lib.exportText(p.name, lib.bundlePlan(p));
    if (path != null && c.mounted) c.message(c.tr('Saved to {0}', path));
  } catch (_) {
    if (c.mounted) c.message('Could not share. Try saving somewhere else.');
  }
}

/// The same practice once more, for another day.
Plan twinOf(Plan p, String name) => p.copy()
  ..name = name
  ..template = false
  ..day = null;

/// Name, day, team and notes of a practice. False when nothing was changed.
Future<bool> editPlan(BuildContext c, Library lib, Plan p) async {
  final name = TextEditingController(text: p.name),
      note = TextEditingController(text: p.note),
      team = TextEditingController(text: p.team);
  var day = p.day;
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, update) {
        final gear = p.gear;
        return AlertDialog(
          title: heading(d.tr('Practice details'), 20),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  label('Name'),
                  const SizedBox(height: 6),
                  TextField(controller: name),
                  const SizedBox(height: 14),
                  label('Day'),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerLeft,
                          ),
                          onPressed: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: d,
                              initialDate: day ?? now,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(now.year + 10, 12, 31),
                            );
                            if (picked != null && d.mounted)
                              update(() => day = picked);
                          },
                          child: Text(
                            day == null
                                ? d.tr('Choose a day')
                                : MaterialLocalizations.of(
                                    d,
                                  ).formatFullDate(day!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (day != null)
                        icon(I.x, 'Clear', () => update(() => day = null)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  label('Team'),
                  const SizedBox(height: 6),
                  TextField(
                    controller: team,
                    maxLength: Filed.longest,
                    decoration: const InputDecoration(counterText: ''),
                  ),
                  if (lib.teams.read() case final all when all.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final t in all)
                          ActionChip(
                            label: Text(t.name),
                            onPressed: () => update(() => team.text = t.name),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  label('Notes'),
                  const SizedBox(height: 6),
                  TextField(controller: note, minLines: 2, maxLines: 5),
                  if (gear.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    quiet(d, d.tr('Bring: {0}', gear.join(', ')), lines: null),
                  ],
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
              onPressed: () => Navigator.pop(d, true),
              child: Text(d.tr('Save')),
            ),
          ],
        );
      },
    ),
  );
  if (ok != true) return false;
  if (name.text.trim().isNotEmpty) p.name = name.text.trim();
  p
    ..note = note.text.trim()
    ..team = Filed.clean(team.text)
    ..day = day;
  return true;
}

/// Everything about one activity, which its row does not say. Gives what the
/// coach chose: 'Save', 'Duplicate', 'Delete' or 'Look at it', or null.
Future<String?> editActivity(
  BuildContext c,
  Activity a, {
  required String name,
  required bool first,
  Widget? picture,
  double? once,
  bool fresh = false,
  bool look = false,
}) async {
  final title = TextEditingController(text: name),
      note = TextEditingController(text: a.note),
      gear = TextEditingController(text: a.gear),
      group = TextEditingController(text: a.group);
  var minutes = a.minutes, along = a.along;
  var dose = a.dose?.copy();
  final custom = a.topic == Topic.other;
  final done = await showDialog<String>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, update) {
        Widget field(
          String name,
          TextEditingController text, [
          int lines = 1,
        ]) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(name),
              const SizedBox(height: 6),
              TextField(
                controller: text,
                minLines: lines,
                maxLines: lines == 1 ? 1 : 5,
              ),
            ],
          ),
        );
        return AlertDialog(
          title: Row(
            children: [
              Expanded(
                child: heading(
                  custom ? d.tr(fresh ? 'New activity' : 'Activity') : name,
                  20,
                  2,
                ),
              ),
              if (!fresh) ...[
                icon(I.copy, 'Duplicate', () => Navigator.pop(d, 'Duplicate')),
                icon(
                  I.trash2,
                  'Delete',
                  () => Navigator.pop(d, 'Delete'),
                  color: d.colors.error,
                ),
              ],
            ],
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (look && picture != null) ...[
                    Semantics(
                      button: true,
                      label: d.tr('Look at it'),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => Navigator.pop(d, 'Look at it'),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              height: 150,
                              width: double.infinity,
                              child: picture,
                            ),
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: d.colors.primary,
                              foregroundColor: d.colors.onPrimary,
                              child: const Icon(I.play, size: 19),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (custom) field('Name', title),
                  Row(
                    children: [
                      Expanded(child: label('Minutes')),
                      Minutes(minutes, (v) => update(() => minutes = v)),
                    ],
                  ),
                  if (once != null) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: dose != null,
                      onChanged: (v) => update(() {
                        dose = v ? a.dose?.copy() ?? Dose() : null;
                        minutes = dose?.minutes(once) ?? a.minutes;
                      }),
                      title: Text(d.tr('Run it as a drill')),
                    ),
                    if (dose case final dose?)
                      DoseForm(
                        dose,
                        once,
                        () => update(() => minutes = dose.minutes(once)),
                      ),
                  ],
                  const SizedBox(height: 14),
                  field('Notes', note, 2),
                  field('Equipment', gear),
                  field('Group', group),
                  if (!first)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: along,
                      onChanged: (v) => update(() => along = v),
                      title: Text(d.tr('At the same time as the one before')),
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
              onPressed: () => Navigator.pop(d, 'Save'),
              child: Text(d.tr(fresh ? 'Add' : 'Save')),
            ),
          ],
        );
      },
    ),
  );
  // What was typed is kept with a copy too, and when it is only looked at.
  if (done == null || done == 'Delete') return done;
  if (custom && title.text.trim().isNotEmpty) a.name = title.text.trim();
  a
    ..minutes = minutes
    ..along = along && !first
    ..dose = dose
    ..note = note.text.trim()
    ..gear = gear.text.trim()
    ..group = group.text.trim();
  return done;
}

/// Minutes with a button on each side.
class Minutes extends StatelessWidget {
  final int value;
  final ValueChanged<int> set;
  const Minutes(this.value, this.set, {super.key});
  @override
  Widget build(BuildContext c) {
    // Fine steps for the short ones, fives for the rest.
    int next(int way) {
      if (value + (way < 0 ? -1 : 0) < 10) return value + way;
      return way > 0 ? (value ~/ 5 + 1) * 5 : ((value - 1) ~/ 5) * 5;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon(I.minus, 'Less time', value > 1 ? () => set(next(-1)) : null),
        SizedBox(
          width: 56,
          child: Text(
            c.tr('{0} min', value),
            textAlign: TextAlign.center,
            maxLines: 1,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        icon(
          I.plus,
          'More time',
          value < Activity.longest ? () => set(next(1)) : null,
        ),
      ],
    );
  }
}

/// The minutes on a row. A tap opens the usual ones, so that any time is two
/// taps away.
class QuickMinutes extends StatefulWidget {
  final int value;
  final ValueChanged<int> set;
  const QuickMinutes(this.value, this.set, {super.key});
  @override
  State<QuickMinutes> createState() => _QuickMinutes();
}

class _QuickMinutes extends State<QuickMinutes> {
  static const usual = [3, 5, 8, 10, 12, 15, 20, 30];
  final menu = MenuController();
  @override
  Widget build(BuildContext c) => MenuAnchor(
    controller: menu,
    alignmentOffset: const Offset(0, 4),
    menuChildren: [
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        child: SizedBox(
          width: 212,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final n in usual)
                    SizedBox(
                      width: 50,
                      height: 44,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: n == widget.value
                              ? c.colors.primaryContainer
                              : c.colors.surfaceContainerHigh,
                          foregroundColor: c.colors.onSurface,
                        ),
                        onPressed: () {
                          menu.close();
                          widget.set(n);
                        },
                        child: Text(
                          '$n',
                          textScaler: TextScaler.noScaling,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(child: Minutes(widget.value, widget.set)),
            ],
          ),
        ),
      ),
    ],
    builder: (c, menu, _) => Tooltip(
      message: c.tr('Minutes'),
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(76, 44),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          foregroundColor: c.colors.onSurface,
        ),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        child: Text(
          c.tr('{0} min', widget.value),
          maxLines: 1,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
    ),
  );
}

/// Drags a whole row: at once with a mouse, after a hold with a finger, so
/// that a swipe still scrolls and a click with a small slip is still a click.
class _Grab extends StatelessWidget {
  final int index;
  final Widget child;
  const _Grab(this.index, this.child);
  @override
  Widget build(BuildContext c) => Listener(
    onPointerDown: (e) =>
        SliverReorderableList.maybeOf(c)?.startItemDragReorder(
          index: index,
          event: e,
          recognizer: e.kind == PointerDeviceKind.mouse
              ? _Pull(debugOwner: this)
              : DelayedMultiDragGestureRecognizer(
                  debugOwner: this,
                  delay: const Duration(milliseconds: 300),
                ),
        ),
    child: child,
  );
}

class _Pull extends MultiDragGestureRecognizer {
  _Pull({super.debugOwner})
    : super(allowedButtonsFilter: (b) => b == kPrimaryButton);
  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent e) =>
      _PullState(e.position, e.kind, gestureSettings);
  @override
  String get debugDescription => 'row drag';
}

class _PullState extends MultiDragPointerState {
  _PullState(super.position, super.kind, super.gestureSettings);
  @override
  void checkForResolutionAfterMove() {
    if (pendingDelta!.distance > 6) resolve(GestureDisposition.accepted);
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) =>
      starter(initialPosition);
}

/// Where a practice is put together: one list, and the library beside it only
/// while something is being added.
class Planner extends StatefulWidget {
  final Library library;
  final Plan plan;
  const Planner(this.library, this.plan, {super.key});
  @override
  State<Planner> createState() => _Planner();
}

class _Planner extends State<Planner> {
  Library get lib => widget.library;
  Plan get plan => widget.plan;
  late final Sources from = Sources(lib, context.tr);
  final past = <String>[], future = <String>[];
  late String last;
  final keys = FocusNode(debugLabel: 'planner');
  final scroll = ScrollController();

  /// The library stands beside the list, which needs some width.
  bool adding = false;

  @override
  void initState() {
    super.initState();
    last = jsonEncode(plan);
  }

  @override
  void dispose() {
    keys.dispose();
    scroll.dispose();
    super.dispose();
  }

  /// Every change is saved at once and can be undone.
  void change(VoidCallback act) {
    setState(act);
    final now = jsonEncode(plan);
    if (now == last) return;
    past.add(last);
    if (past.length > 100) past.removeAt(0);
    future.clear();
    last = now;
    save();
  }

  void save() {
    try {
      lib.plans.save(plan);
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  void travel(List<String> back, List<String> ahead) {
    if (back.isEmpty) return;
    ahead.add(last);
    last = back.removeLast();
    final p = Plan.decode(last);
    setState(() {
      plan
        ..name = p.name
        ..note = p.note
        ..day = p.day
        ..team = p.team
        ..template = p.template
        ..activities = p.activities;
    });
    save();
  }

  void undo() => travel(past, future);
  void redo() => travel(future, past);

  void add(Activity a, [int? at]) {
    if (plan.activities.length >= Plan.most)
      return context.message('A practice holds up to 100 activities.');
    change(() {
      plan.activities.insert(at ?? plan.activities.length, a.copy());
      plan.settle();
    });
    if (at == null)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients)
          scroll.animateTo(
            scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
      });
  }

  Future<void> addOwn([String name = '']) async {
    if (name.isNotEmpty) return add(Activity(name));
    final a = Activity(context.tr('Activity'));
    if (await editActivity(
              context,
              a,
              name: '',
              first: plan.activities.isEmpty,
              fresh: true,
            ) !=
            null &&
        mounted)
      add(a);
  }

  Future<void> edit(int i) async {
    final a = plan.activities[i], copy = a.copy();
    final done = await editActivity(
      context,
      copy,
      name: from.name(a),
      first: i == 0,
      once: from.once(a),
      picture: activityPicture(context, from, a),
      look: a.topic != Topic.other && !from.lost(a),
    );
    if (done == null || !mounted) return;
    change(() {
      switch (done) {
        case 'Delete':
          plan.activities.removeAt(i);
          plan.settle();
        case 'Duplicate':
          plan.activities
            ..[i] = copy
            ..insert(i + 1, copy.copy());
        default:
          plan.activities[i] = copy;
      }
    });
    if (done == 'Look at it') {
      await from.show(context, copy);
      if (mounted) setState(() {});
    }
  }

  Future<void> details() async {
    final copy = Plan.decode(jsonEncode(plan));
    if (!await editPlan(context, lib, copy) || !mounted) return;
    change(
      () => plan
        ..name = copy.name
        ..note = copy.note
        ..day = copy.day
        ..team = copy.team,
    );
  }

  Future<void> act(String action) async {
    switch (action) {
      case 'Practice details':
        await details();
      case 'Redo':
        redo();
      case 'Print':
        await printPlan(context, lib, plan);
      case 'Share':
        await sharePlan(context, lib, plan);
      case 'Use as a template' || 'Not a template':
        change(() => plan.template = !plan.template);
      case 'Folder and tags':
        if (await fileAway(context, lib, [
              plan,
            ], TagRow.used([...lib.plays, ...lib.plans.read()])) &&
            mounted)
          setState(() => last = jsonEncode(plan));
      case 'Duplicate':
        final copy = twinOf(plan, '${plan.name} ${context.tr('copy')}');
        try {
          lib.plans.save(copy);
        } catch (_) {
          return context.message('Could not save. Check available storage.');
        }
        await Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(builder: (_) => Planner(lib, copy)),
        );
    }
  }

  Future<void> run() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => Courtsider(plan, from)),
  );

  Widget row(BuildContext c, int i) {
    final a = plan.activities[i], lost = from.lost(a);
    return Padding(
      // What runs at the same time hangs from the one before.
      padding: EdgeInsets.only(left: a.along ? 28 : 0),
      child: _Grab(
        i,
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => edit(i),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 66),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 2, 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 78,
                      height: 50,
                      child: activityPicture(c, from, a),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Semantics(
                        hint: a.along
                            ? c.tr('At the same time as the one before')
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              from.name(a),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (lost)
                              Text(
                                c.tr('No longer in your library'),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: c.colors.error,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    QuickMinutes(a.minutes, (v) => change(() => a.minutes = v)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget marker(BuildContext c, bool on) => AnimatedContainer(
    duration: const Duration(milliseconds: 120),
    height: on ? 6 : 0,
    margin: EdgeInsets.only(bottom: on ? 8 : 0),
    decoration: BoxDecoration(
      color: c.colors.primary,
      borderRadius: BorderRadius.circular(3),
    ),
  );

  /// Takes what is dragged from the library and shows where it will go.
  Widget target(int at, Widget child) => DragTarget<Activity>(
    onAcceptWithDetails: (d) => add(d.data, at),
    builder: (c, over, _) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [marker(c, over.isNotEmpty), child],
    ),
  );

  Widget addButton(BuildContext c, double height) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(minimumSize: Size(0, height)),
    onPressed: browse,
    icon: const Icon(I.plus, size: 18),
    label: FittedBox(fit: BoxFit.scaleDown, child: Text(c.tr('Add'))),
  );
  Widget startButton(BuildContext c, double height) => FilledButton.icon(
    style: FilledButton.styleFrom(minimumSize: Size(0, height)),
    onPressed: plan.activities.isEmpty ? null : run,
    icon: const Icon(I.play, size: 18),
    label: Text(c.tr('Start'), maxLines: 1, overflow: TextOverflow.ellipsis),
  );

  Widget session(BuildContext c, bool wide) {
    final when = occasion(c, plan);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  heading(c.tr('{0} min', plan.minutes), 30),
                  if (when.isNotEmpty) quiet(c, when),
                ],
              ),
            ),
            if (wide) ...[
              if (!adding) ...[addButton(c, 44), gap],
              startButton(c, 44),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: plan.activities.isEmpty
              ? DragTarget<Activity>(
                  onAcceptWithDetails: (d) => add(d.data),
                  builder: (c, over, _) => Container(
                    decoration: BoxDecoration(
                      color: over.isEmpty
                          ? null
                          : c.colors.primaryContainer.withValues(alpha: .4),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(24),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            I.clipboardList,
                            size: 30,
                            color: c.colors.outline,
                          ),
                          gap,
                          Text(
                            c.told(
                              'Add plays, moves and activities with “[Add]”.',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ReorderableListView.builder(
                  scrollController: scroll,
                  buildDefaultDragHandles: false,
                  itemCount: plan.activities.length,
                  onReorderItem: (a, b) => change(() => plan.move(a, b)),
                  proxyDecorator: (child, _, _) => Material(
                    color: c.colors.surface,
                    elevation: 5,
                    borderRadius: BorderRadius.circular(12),
                    child: child,
                  ),
                  footer: DragTarget<Activity>(
                    onAcceptWithDetails: (d) => add(d.data),
                    builder: (c, over, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        marker(c, over.isNotEmpty),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 14, 8, 40),
                          child: quiet(
                            c,
                            plan.activities.length < 2
                                ? ''
                                : c.tr(
                                    c.touch
                                        ? 'Hold an activity and drag it to change the order.'
                                        : 'Drag an activity to change the order.',
                                  ),
                            lines: null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  itemBuilder: (c, i) => KeyedSubtree(
                    key: ObjectKey(plan.activities[i]),
                    child: target(i, row(c, i)),
                  ),
                ),
        ),
      ],
    );
  }

  bool get wide => MediaQuery.sizeOf(context).width >= 860;

  void browse() {
    if (wide) return setState(() => adding = true);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (d) => SizedBox(
        height: MediaQuery.sizeOf(d).height * .88,
        child: Padding(
          // The keyboard covers the list otherwise.
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.viewInsetsOf(d).bottom,
          ),
          child: Shelfful(
            from,
            add,
            addOwn,
            close: () => Navigator.pop(d),
            drag: false,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final wide = this.wide;
    return Shortcut(
      node: keys,
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): undo,
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): redo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): redo,
        const SingleActivator(LogicalKeyboardKey.escape): () => wide && adding
            ? setState(() => adding = false)
            : Navigator.maybePop(c),
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Row(
                  children: [
                    icon(I.arrowLeft, 'Practice', () => Navigator.maybePop(c)),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Tooltip(
                          message: c.tr('Practice details'),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: details,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 9,
                              ),
                              child: heading(plan.name, 18),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Only once there is something to take back.
                    if (past.isNotEmpty) icon(I.undo2, 'Undo', undo),
                    choiceMenu('Practice options', I.ellipsis, {
                      'Practice details': I.pencil,
                      if (future.isNotEmpty) 'Redo': I.redo2,
                      if (plan.activities.isNotEmpty) 'Print': I.printer,
                      'Share': I.share2,
                      'Duplicate': I.copy,
                      plan.template ? 'Not a template' : 'Use as a template':
                          I.star,
                      'Folder and tags': I.folder,
                    }, act),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              wide ? 24 : 14,
                              wide ? 10 : 2,
                              wide ? 24 : 14,
                              0,
                            ),
                            child: session(c, wide),
                          ),
                        ),
                      ),
                    ),
                    if (wide && adding)
                      Container(
                        width: 360,
                        decoration: BoxDecoration(
                          color: c.colors.surfaceContainer,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(16),
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                        child: Shelfful(
                          from,
                          add,
                          addOwn,
                          close: () => setState(() => adding = false),
                          drag: true,
                        ),
                      ),
                  ],
                ),
              ),
              if (!wide)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  child: Row(
                    children: [
                      Expanded(child: addButton(c, 52)),
                      gap,
                      Expanded(flex: 2, child: startButton(c, 52)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// All that can go into a practice, to click or to drag.
class Shelfful extends StatefulWidget {
  final Sources from;
  final void Function(Activity) add;

  /// Makes an activity with this name, or asks for everything about it.
  final void Function([String name]) own;
  final VoidCallback close;
  final bool drag;
  const Shelfful(
    this.from,
    this.add,
    this.own, {
    required this.close,
    required this.drag,
    super.key,
  });
  @override
  State<Shelfful> createState() => _Shelfful();
}

class _Shelfful extends State<Shelfful> {
  Topic topic = Topic.other;
  final search = TextEditingController();

  /// Found once, and again when the library may have changed.
  late final all = {for (final t in Topic.values) t: widget.from.all(t)};

  /// Said on the row itself, since the plan is hidden behind on a phone.
  final added = <String, int>{};
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void mark(String name) =>
      setState(() => added.update(name, (n) => n + 1, ifAbsent: () => 1));

  void add(Activity a) {
    widget.add(a);
    mark(a.name);
  }

  /// What was typed becomes an activity of its own.
  void write() {
    final name = search.text.trim();
    if (name.isEmpty) return;
    widget.own(name);
    setState(search.clear);
    mark(name);
  }

  Widget line(BuildContext c, Activity a) {
    final row = Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => add(a),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              if (a.topic != Topic.other) ...[
                SizedBox(
                  width: 72,
                  height: 46,
                  child: activityPicture(c, widget.from, a),
                ),
                const SizedBox(width: 12),
              ] else
                const SizedBox(width: 6),
              Expanded(
                child: Text(
                  a.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              if (added[a.name] case final n?) ...[
                Icon(I.check, size: 16, color: c.colors.primary),
                if (n > 1) quiet(c, ' ×$n'),
                gap,
              ],
              quiet(c, c.tr('{0} min', a.minutes)),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
    if (!widget.drag) return row;
    final feedback = Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(width: 300, height: 60, child: row),
    );
    // On a tablet a finger scrolls first and drags after a hold.
    return c.touch
        ? LongPressDraggable<Activity>(data: a, feedback: feedback, child: row)
        : Draggable<Activity>(
            data: a,
            affinity: Axis.horizontal,
            feedback: feedback,
            child: row,
          );
  }

  @override
  Widget build(BuildContext c) {
    const names = {
      'Activities': Topic.other,
      'Plays': Topic.play,
      'Footwork': Topic.footwork,
      'Ball Handling': Topic.handling,
    };
    final typed = search.text.trim();
    final terms = Filed.terms(typed);
    // A search looks through everything at once.
    final list = [
      for (final t in terms.isEmpty ? [topic] : names.values)
        for (final a in all[t]!)
          if (terms.isEmpty ||
              switch (widget.from.of(a)) {
                final Filed w => w.matches(terms),
                _ => terms.every(a.name.toLowerCase().contains),
              })
            a,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: heading(c.tr('Add'), 20)),
            TextButton(onPressed: widget.close, child: Text(c.tr('Done'))),
          ],
        ),
        gap,
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => list.length == 1 ? add(list.single) : write(),
          decoration: InputDecoration(
            hintText: c.tr('Search or write a new activity'),
            prefixIcon: const Icon(I.search, size: 18),
            suffixIcon: typed.isEmpty
                ? null
                : icon(I.x, 'Clear', () => setState(search.clear)),
            constraints: BoxConstraints(maxHeight: 24 + 20 * c.letters),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const SizedBox(height: 10),
        if (typed.isEmpty)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: steps(
              c,
              names.keys.toList(),
              names.keys.firstWhere((k) => names[k] == topic),
              (v) => setState(() => topic = names[v]!),
            ),
          ),
        gap,
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 20),
            itemExtent: 36 + 24 * c.letters,
            itemCount: list.length + 1,
            itemBuilder: (c, i) {
              // An own one comes after the ready-made ones, and last in a
              // search, where it says what was typed.
              if (i == list.length) {
                if (typed.isEmpty && topic != Topic.other)
                  return const SizedBox.shrink();
                return Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: typed.isEmpty ? () => widget.own() : write,
                    icon: const Icon(I.plus, size: 18),
                    label: Text(
                      typed.isEmpty
                          ? c.tr('New activity')
                          : c.tr('Add “{0}” as an activity', typed),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                );
              }
              return line(c, list[i]);
            },
          ),
        ),
      ],
    );
  }
}
