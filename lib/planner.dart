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

/// How a practice divides its time, one stripe for each part.
class TimeBar extends StatelessWidget {
  final Plan plan;
  final double height;
  const TimeBar(this.plan, {this.height = 8, super.key});
  static Color color(BuildContext c, Topic t) => switch (t) {
    Topic.play => c.colors.primary,
    Topic.footwork => const Color(0xff3f7fd0),
    Topic.handling => const Color(0xffd98a35),
    Topic.other => c.colors.outline,
  };
  @override
  Widget build(BuildContext c) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: plan.activities.isEmpty
            ? ColoredBox(color: c.colors.surfaceContainerHigh)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, r) in plan.rounds.indexed) ...[
                    if (i > 0) const SizedBox(width: 2),
                    Expanded(
                      flex: r.minutes,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final a in r.activities)
                            Expanded(
                              child: ColoredBox(color: color(c, a.topic)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
      ),
    ),
  );
}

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

  void reread() => setState(() => mine = lib.plans.read());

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
      plan = from.copy()..template = false;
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
          keep(p.copy()..name = fresh('${p.name} ${context.tr('copy')}'));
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

  Widget card(Plan p) {
    final c = context;
    return Material(
      color: c.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => open(p),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 6, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  choiceMenu('Practice options', I.ellipsis, {
                    'Duplicate': I.copy,
                    p.template ? 'Not a template' : 'Use as a template': I.star,
                    'Folder and tags': I.folder,
                    'Share': I.share2,
                    'Print': I.printer,
                    'Delete': I.trash2,
                  }, (v) => act(v, p)),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: quiet(
                  c,
                  [
                    c.tr('{0} min', p.minutes),
                    c.tr('Activities: {0}', p.activities.length),
                    if (p.template) c.tr('Template'),
                    if (p.folder.isNotEmpty) p.folder,
                    ...p.tags,
                  ].join('  ·  '),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: TimeBar(p),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final terms = Filed.terms(widget.query);
    final folders = {for (final p in mine) p.folder}..remove('');
    if (!folders.contains(folder)) folder = '';
    final data = [
      for (final p in mine)
        if ((filter == 'All' || p.template) &&
            (folder.isEmpty || p.folder == folder) &&
            TagRow.passes(p, tagged) &&
            p.matches(terms))
          p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.title case final title?) ...[
          Row(
            children: [
              Flexible(child: title),
              gap,
              quiet(c, '${data.length}'),
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (mine.any(
          (p) => p.template || p.folder.isNotEmpty || p.tags.isNotEmpty,
        )) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                steps(
                  c,
                  const ['All', 'Templates'],
                  filter,
                  (v) => setState(() => filter = v),
                ),
                gap,
                for (final f in folders.toList()..sort(byName)) ...[
                  FilterChip(
                    label: Text(f),
                    avatar: const Icon(I.folder, size: 15),
                    showCheckmark: false,
                    selected: folder == f,
                    onSelected: (on) => setState(() => folder = on ? f : ''),
                  ),
                  gap,
                ],
                TagRow(mine, tagged, () => setState(() {})),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        Expanded(
          child: data.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.query.isEmpty ? I.clipboardList : I.search,
                          size: 30,
                          color: c.colors.outline,
                        ),
                        gap,
                        heading(
                          c.tr(
                            widget.query.isEmpty
                                ? 'No practices yet'
                                : 'No matching practices',
                          ),
                          19,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c.tr(
                            widget.query.isEmpty
                                ? 'Plan a session with your plays, moves and own activities, then run it with a timer.'
                                : 'Try another name',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.colors.onSurfaceVariant),
                        ),
                        if (widget.query.isEmpty) ...[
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
                )
              : GridView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 440,
                    mainAxisExtent: 116,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 14,
                  ),
                  itemCount: data.length,
                  itemBuilder: (_, i) => card(data[i]),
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

/// Asks for everything about one activity. False when nothing was changed.
Future<bool> editActivity(
  BuildContext c,
  Activity a, {
  required String name,
  required bool first,
  double? once,
  bool fresh = false,
}) async {
  final title = TextEditingController(text: name),
      note = TextEditingController(text: a.note),
      gear = TextEditingController(text: a.gear),
      group = TextEditingController(text: a.group);
  var minutes = a.minutes, along = a.along;
  var dose = a.dose?.copy();
  final custom = a.topic == Topic.other;
  final ok = await showDialog<bool>(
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
          title: heading(
            custom ? d.tr(fresh ? 'New activity' : 'Activity') : name,
            20,
            2,
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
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
              onPressed: () => Navigator.pop(d, true),
              child: Text(d.tr(fresh ? 'Add' : 'Save')),
            ),
          ],
        );
      },
    ),
  );
  if (ok != true) return false;
  if (custom && title.text.trim().isNotEmpty) a.name = title.text.trim();
  a
    ..minutes = minutes
    ..along = along && !first
    ..dose = dose
    ..note = note.text.trim()
    ..gear = gear.text.trim()
    ..group = group.text.trim();
  return true;
}

/// Minutes with a button on each side. Holding one goes on.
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

/// Where a practice is put together: the library on one side, the session on
/// the other. On a phone the library opens from the button below.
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

  Future<void> addOwn() async {
    final a = Activity(context.tr('Activity'));
    if (await editActivity(
          context,
          a,
          name: '',
          first: plan.activities.isEmpty,
          fresh: true,
        ) &&
        mounted)
      add(a);
  }

  Future<void> edit(int i) async {
    final a = plan.activities[i], copy = a.copy();
    if (await editActivity(
          context,
          copy,
          name: from.name(a),
          first: i == 0,
          once: from.once(a),
        ) &&
        mounted)
      change(() => plan.activities[i] = copy);
  }

  Future<void> rename() async {
    final data = await _writeMove(
      context,
      'Practice details',
      plan.name,
      plan.note,
    );
    if (data == null || !mounted) return;
    change(() {
      if (data.$1.isNotEmpty) plan.name = data.$1;
      plan.note = data.$2;
    });
  }

  Future<void> run() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => Courtsider(plan, from)),
  );

  Future<void> show(Activity a) async {
    await from.show(context, a);
    if (mounted) setState(() {});
  }

  void act(String action, int i) {
    final a = plan.activities[i];
    switch (action) {
      case 'Look at it':
        show(a);
      case 'Change':
        edit(i);
      case 'Duplicate':
        change(() => plan.activities.insert(i + 1, a.copy()));
      case 'At the same time as the one before':
        change(() => a.along = !a.along);
      case 'Delete':
        change(() {
          plan.activities.removeAt(i);
          plan.settle();
        });
    }
  }

  Widget row(BuildContext c, int i, int start, bool wide) {
    final a = plan.activities[i], lost = from.lost(a);
    final info = [
      if (a.dose case final d?) d.told((k, [a]) => c.tr(k, a)),
      if (a.group.isNotEmpty) a.group,
      if (a.gear.isNotEmpty) a.gear,
      if (a.note.isNotEmpty) a.note,
    ].join('  ·  ');
    return Padding(
      padding: EdgeInsets.only(left: a.along ? 26 : 0, bottom: 8),
      child: Material(
        color: c.colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => edit(i),
          child: IntrinsicHeight(
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: i,
                  child: Semantics(
                    label: c.tr('Change the order'),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: Container(
                        width: 36,
                        color: Colors.transparent,
                        alignment: Alignment.center,
                        child: Icon(
                          I.gripVertical,
                          size: 18,
                          color: c.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 38 * math.min(1.5, c.letters),
                  child: Text(
                    a.along ? '=' : "$start'",
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: c.colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                gap,
                SizedBox(
                  width: wide ? 72 : 52,
                  height: wide ? 46 : 40,
                  child: activityPicture(c, from, a),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          from.name(a),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (lost)
                          Text(
                            c.tr('No longer in your library'),
                            style: TextStyle(
                              fontSize: 13,
                              color: c.colors.error,
                            ),
                          )
                        else if (info.isNotEmpty)
                          quiet(c, info),
                        if (!wide) quiet(c, c.tr('{0} min', a.minutes)),
                      ],
                    ),
                  ),
                ),
                if (wide)
                  Minutes(a.minutes, (v) => change(() => a.minutes = v)),
                choiceMenu(
                  'Activity options',
                  I.ellipsis,
                  {
                    if (a.topic != Topic.other && !lost) 'Look at it': I.play,
                    'Change': I.pencil,
                    'Duplicate': I.copy,
                    if (i > 0) 'At the same time as the one before': I.users,
                    'Delete': I.trash2,
                  },
                  (v) => act(v, i),
                  on: {if (a.along) 'At the same time as the one before'},
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Takes what is dragged from the library and shows where it will go.
  Widget target(int at, Widget child) => DragTarget<Activity>(
    onAcceptWithDetails: (d) => add(d.data, at),
    builder: (c, over, _) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: over.isEmpty ? 0 : 6,
          margin: EdgeInsets.only(bottom: over.isEmpty ? 0 : 8),
          decoration: BoxDecoration(
            color: c.colors.primary,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        child,
      ],
    ),
  );

  Widget session(BuildContext c, bool wide) {
    final starts = <int>[];
    for (final r in plan.rounds) {
      starts.addAll([for (final _ in r.activities) r.start]);
    }
    final gear = plan.gear;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            heading(c.tr('{0} min', plan.minutes), 26),
            const SizedBox(width: 12),
            Expanded(
              child: quiet(c, c.tr('Activities: {0}', plan.activities.length)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TimeBar(plan, height: 10),
        if (plan.note.isNotEmpty || gear.isNotEmpty) const SizedBox(height: 10),
        if (plan.note.isNotEmpty)
          Text(plan.note, maxLines: 3, overflow: TextOverflow.ellipsis),
        if (gear.isNotEmpty) quiet(c, c.tr('Bring: {0}', gear.join(', '))),
        const SizedBox(height: 14),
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
                      border: Border.all(color: c.colors.outlineVariant),
                    ),
                    padding: const EdgeInsets.all(24),
                    alignment: Alignment.center,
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
                            wide
                                ? 'Drag plays, moves and activities here, or click them.'
                                : 'Add plays, moves and activities with “[Add]”.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : ReorderableListView.builder(
                  scrollController: scroll,
                  buildDefaultDragHandles: false,
                  itemCount: plan.activities.length,
                  onReorderItem: (a, b) => change(() => plan.move(a, b)),
                  footer: DragTarget<Activity>(
                    onAcceptWithDetails: (d) => add(d.data),
                    builder: (c, over, _) => Container(
                      height: 96,
                      alignment: Alignment.topCenter,
                      child: over.isEmpty
                          ? null
                          : Container(
                              height: 6,
                              decoration: BoxDecoration(
                                color: c.colors.primary,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                    ),
                  ),
                  itemBuilder: (c, i) => KeyedSubtree(
                    key: ObjectKey(plan.activities[i]),
                    child: target(i, row(c, i, starts[i], wide)),
                  ),
                ),
        ),
      ],
    );
  }

  Future<void> browseLibrary() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (d) => SizedBox(
      height: MediaQuery.sizeOf(d).height * .8,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Shelfful(from, add, addOwn, drag: false),
      ),
    ),
  );

  @override
  Widget build(BuildContext c) {
    final wide = MediaQuery.sizeOf(c).width >= 860;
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
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: rename,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 9,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(child: heading(plan.name, 18)),
                                gap,
                                const Icon(I.pencil, size: 15),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    icon(I.undo2, 'Undo', past.isEmpty ? null : undo),
                    icon(I.redo2, 'Redo', future.isEmpty ? null : redo),
                    icon(
                      I.share2,
                      'Share',
                      () => sharePlan(context, lib, plan),
                    ),
                    icon(
                      I.printer,
                      'Print',
                      plan.activities.isEmpty
                          ? null
                          : () => printPlan(context, lib, plan),
                    ),
                    if (wide) ...[
                      gap,
                      FilledButton.icon(
                        onPressed: plan.activities.isEmpty ? null : run,
                        icon: const Icon(I.play, size: 16),
                        label: Text(c.tr('Start practice')),
                      ),
                      gap,
                    ],
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            width: 340,
                            color: c.colors.surfaceContainer,
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                            child: Shelfful(from, add, addOwn, drag: true),
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 860,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    24,
                                    18,
                                    24,
                                    0,
                                  ),
                                  child: session(c, true),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                        child: session(c, false),
                      ),
              ),
              if (!wide) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: browseLibrary,
                          icon: const Icon(I.plus, size: 18),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(c.tr('Add')),
                          ),
                        ),
                      ),
                      gap,
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: plan.activities.isEmpty ? null : run,
                          icon: const Icon(I.play, size: 18),
                          label: Text(
                            c.tr('Start'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
  final VoidCallback own;
  final bool drag;
  const Shelfful(
    this.from,
    this.add,
    this.own, {
    required this.drag,
    super.key,
  });
  @override
  State<Shelfful> createState() => _Shelfful();
}

class _Shelfful extends State<Shelfful> {
  Topic topic = Topic.play;
  final search = TextEditingController();

  /// Said on the row itself, since the plan is hidden behind on a phone.
  final added = <String, int>{};
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void add(Activity a) {
    widget.add(a);
    setState(() => added.update(a.name, (n) => n + 1, ifAbsent: () => 1));
  }

  @override
  Widget build(BuildContext c) {
    const names = {
      'Plays': Topic.play,
      'Footwork': Topic.footwork,
      'Ball Handling': Topic.handling,
      'Activities': Topic.other,
    };
    final terms = Filed.terms(search.text);
    final list = [
      for (final a in widget.from.all(topic))
        if (switch (widget.from.of(a)) {
          final Filed w => w.matches(terms),
          _ => terms.every(a.name.toLowerCase().contains),
        })
          a,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
        const SizedBox(height: 10),
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: c.tr('Search'),
            prefixIcon: const Icon(I.search, size: 18),
            constraints: const BoxConstraints(maxHeight: 42),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const SizedBox(height: 10),
        if (topic == Topic.other)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              onPressed: widget.own,
              icon: const Icon(I.plus, size: 16),
              label: Text(c.tr('New activity')),
            ),
          ),
        Expanded(
          child: list.isEmpty
              ? Center(child: quiet(c, c.tr('Nothing found')))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 20),
                  itemExtent: 60,
                  itemCount: list.length,
                  itemBuilder: (c, i) {
                    final a = list[i];
                    final row = Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => add(a),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 72,
                                height: 46,
                                child: activityPicture(c, widget.from, a),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  a.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (added[a.name] case final n?) quiet(c, '×$n'),
                              gap,
                              Icon(I.plus, size: 18, color: c.colors.primary),
                              const SizedBox(width: 4),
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
                        ? LongPressDraggable<Activity>(
                            data: a,
                            feedback: feedback,
                            child: row,
                          )
                        : Draggable<Activity>(
                            data: a,
                            affinity: Axis.horizontal,
                            feedback: feedback,
                            child: row,
                          );
                  },
                ),
        ),
      ],
    );
  }
}
