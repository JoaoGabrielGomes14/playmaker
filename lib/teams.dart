part of 'main.dart';

/// A number as it looks on a shirt.
Widget _shirt(BuildContext c, String number, {bool twice = false}) => Tooltip(
  message: twice ? c.tr('This number is there twice') : '',
  child: Container(
    width: 42,
    height: 34,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: twice ? null : c.colors.primaryContainer,
      border: twice ? Border.all(color: warm(c), width: 2) : null,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      number.isEmpty ? '–' : number,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: twice ? warm(c) : c.colors.onPrimaryContainer,
      ),
    ),
  ),
);

/// Asks for one line of text.
Future<String?> _line(
  BuildContext c,
  String title,
  String hint, {
  String value = '',
  String act = 'Save',
  bool empty = false,
}) {
  final field = TextEditingController(text: value);
  return showDialog<String>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, set) {
        final text = Filed.clean(field.text);
        final fine = empty || text.isNotEmpty;
        void done() => fine ? Navigator.pop(d, text) : null;
        return AlertDialog(
          title: heading(d.tr(title), 20),
          content: SizedBox(
            width: 340,
            child: TextField(
              controller: field,
              autofocus: true,
              maxLength: Filed.longest,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: d.tr(hint),
                counterText: '',
              ),
              onChanged: (_) => set(() {}),
              onSubmitted: (_) => done(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(d.tr('Cancel')),
            ),
            FilledButton(onPressed: fine ? done : null, child: Text(d.tr(act))),
          ],
        );
      },
    ),
  );
}

/// Makes a team and opens it. Gives it back, or null when nothing was made.
Future<Team?> newTeam(BuildContext c, Library lib) async {
  final name = await _line(c, 'New team', 'Name of the team', act: 'Create');
  if (name == null || !c.mounted) return null;
  final team = Team(name);
  try {
    lib.teams.save(team);
  } catch (_) {
    c.message('Could not save. Check available storage.');
    return null;
  }
  await Navigator.push(
    c,
    MaterialPageRoute<void>(builder: (_) => TeamPage(lib, team)),
  );
  return team;
}

/// The teams of the coach.
class Teams extends StatefulWidget {
  final Library library;
  final String query;
  final Widget title;
  const Teams(this.library, {this.query = '', required this.title, super.key});
  @override
  State<Teams> createState() => _Teams();
}

class _Teams extends State<Teams> {
  Library get lib => widget.library;
  late List<Team> all = lib.readTeams();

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

  void reread() => setState(() => all = lib.readTeams());

  Future<void> create() async {
    await newTeam(context, lib);
    if (mounted) reread();
  }

  Future<void> open(Team t) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => TeamPage(lib, t)),
    );
    if (mounted) reread();
  }

  Future<void> act(String action, Team t) async {
    if (action == 'Delete') {
      _discard(context, lib, [
        () {
          final s = lib.discardWork(t);
          lib.nameAll();
          return s;
        },
      ]);
      return reread();
    }
    final name = await _line(
      context,
      'Rename',
      'Name of the team',
      value: t.name,
    );
    if (name == null || !mounted) return;
    try {
      lib.teams.save(t..name = name);
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
    reread();
  }

  Widget card(Team t) {
    final c = context;
    final names = [for (final m in t.mates) m.name].join(', ');
    return Material(
      color: c.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => open(t),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 6, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  choiceMenu('Team options', I.ellipsis, {
                    'Rename': I.pencil,
                    'Delete': I.trash2,
                  }, (v) => act(v, t)),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: quiet(c, c.tr('Players: {0}', t.mates.length)),
              ),
              const Spacer(),
              Text(
                names,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.colors.onSurfaceVariant),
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
    final data = [
      for (final t in all)
        if (t.matches(terms)) t,
    ];
    final none = widget.query.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(child: widget.title),
            gap,
            quiet(c, '${data.length}'),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: data.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          none ? I.shirt : I.search,
                          size: 30,
                          color: c.colors.outline,
                        ),
                        gap,
                        heading(
                          c.tr(none ? 'No teams yet' : 'No matching teams'),
                          19,
                        ),
                        const SizedBox(height: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Text(
                            c.tr(
                              none
                                  ? 'Add your players once, then see their names in your plays. They stay on this device.'
                                  : 'Try another name',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: c.colors.onSurfaceVariant),
                          ),
                        ),
                        if (none) ...[
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: create,
                            icon: const Icon(I.plus, size: 16),
                            label: Text(c.tr('New team')),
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
                    mainAxisExtent: 122,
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

/// The players of one team. Every change is saved at once.
class TeamPage extends StatefulWidget {
  final Library library;
  final Team team;
  const TeamPage(this.library, this.team, {super.key});
  @override
  State<TeamPage> createState() => _TeamPage();
}

class _TeamPage extends State<TeamPage> {
  Team get team => widget.team;
  final field = TextEditingController(), focus = FocusNode();

  @override
  void dispose() {
    field.dispose();
    focus.dispose();
    super.dispose();
  }

  void change(VoidCallback act) {
    setState(act);
    try {
      widget.library.teams.save(team);
      widget.library.nameAll();
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  /// One player for each line, so a whole list can be pasted.
  void add(String text) {
    final found = [
      for (final line in const LineSplitter().convert(text)) ?Mate.typed(line),
    ];
    field.clear();
    focus.requestFocus();
    if (found.isEmpty) return;
    final room = Team.most - team.mates.length;
    if (found.length > room)
      context.message(
        context.tr('A team has room for {0} players.', Team.most),
      );
    change(() => team.mates.addAll(found.take(math.max(0, room))));
  }

  Future<void> edit(Mate m) async {
    final name = TextEditingController(text: m.name),
        number = TextEditingController(text: m.number);
    var position = m.position;
    final keep = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          final fine = Mate.tidyName(name.text).isNotEmpty;
          return AlertDialog(
            title: heading(d.tr('Player'), 20),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: name,
                            autofocus: true,
                            maxLength: Mate.longest,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: d.tr('Name'),
                              counterText: '',
                            ),
                            onChanged: (_) => set(() {}),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 92,
                          child: TextField(
                            controller: number,
                            maxLength: 3,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: d.tr('Number'),
                              counterText: '',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    quiet(d, d.tr('Playing position')),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (i, p) in Mate.positions.indexed)
                          ChoiceChip(
                            label: Text('${i + 1}  ${d.tr(p)}'),
                            selected: position == p,
                            showCheckmark: false,
                            onSelected: (on) =>
                                set(() => position = on ? p : ''),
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
              FilledButton(
                onPressed: fine ? () => Navigator.pop(d, true) : null,
                child: Text(d.tr('Save')),
              ),
            ],
          );
        },
      ),
    );
    if (keep != true || !mounted) return;
    change(
      () => m
        ..name = Mate.tidyName(name.text)
        ..number = Mate.tidyNumber(number.text)
        ..position = position,
    );
  }

  void remove(Mate m) {
    final at = team.mates.indexOf(m);
    change(() => team.mates.removeAt(at));
    context.message(
      context.tr('{0} is no longer in the team.', m.name),
      act: 'Undo',
      tap: () {
        void back() => team.mates.insert(math.min(at, team.mates.length), m);
        if (mounted) return change(back);
        // The page was left meanwhile.
        back();
        try {
          widget.library.teams.save(team);
          widget.library.nameAll();
          widget.library.changes.value++;
        } catch (_) {
          // Nothing left to say it on.
        }
      },
    );
  }

  void sort(String by) => change(() {
    int number(Mate m) => int.tryParse(m.number) ?? 1000;
    team.mates.sort(
      (a, b) => by == 'By number' && number(a) != number(b)
          ? number(a) - number(b)
          : byName(a.name, b.name),
    );
  });

  @override
  Widget build(BuildContext c) {
    final used = <String, int>{};
    for (final m in team.mates) {
      used[m.number] = (used[m.number] ?? 0) + 1;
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
                      icon(I.arrowLeft, 'Teams', () => Navigator.maybePop(c)),
                      Expanded(child: heading(team.name, 20)),
                      quiet(c, c.tr('Players: {0}', team.mates.length)),
                      if (team.mates.length > 1)
                        choiceMenu('Sort', I.arrowDownWideNarrow, const {
                          'By number': null,
                          'By name': null,
                        }, sort)
                      else
                        gap,
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: field,
                          focusNode: focus,
                          autofocus: team.mates.isEmpty,
                          minLines: 1,
                          maxLines: 2,
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.done,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: c.tr('Add a player'),
                            hintText: c.tr('Name, or number and name'),
                            helperText: c.tr('A whole list can be pasted'),
                          ),
                          onChanged: (v) =>
                              v.contains('\n') ? add(v) : setState(() {}),
                          onSubmitted: add,
                          onEditingComplete: () {},
                        ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: IconButton.filled(
                          tooltip: c.tr('Add a player'),
                          onPressed: Mate.typed(field.text) == null
                              ? null
                              : () => add(field.text),
                          icon: const Icon(I.plus, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 24),
                    itemCount: team.mates.length,
                    itemBuilder: (_, i) {
                      final m = team.mates[i];
                      return ListTile(
                        key: ValueKey(m.id),
                        contentPadding: const EdgeInsets.only(left: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onTap: () => edit(m),
                        leading: _shirt(
                          c,
                          m.number,
                          twice: m.number.isNotEmpty && used[m.number]! > 1,
                        ),
                        title: Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: m.position.isEmpty
                            ? null
                            : Text(c.tr(m.position)),
                        trailing: icon(
                          I.x,
                          'Take out of the team',
                          () => remove(m),
                        ),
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
}

/// Who plays each number of a play. Every choice is kept at once.
Future<void> castPlayers(BuildContext c, Library lib, Play play) =>
    showDialog<void>(context: c, builder: (_) => CastDialog(lib, play));

class CastDialog extends StatefulWidget {
  final Library library;
  final Play play;
  const CastDialog(this.library, this.play, {super.key});
  @override
  State<CastDialog> createState() => _CastDialog();
}

class _CastDialog extends State<CastDialog> {
  Library get lib => widget.library;
  late var cast = lib.castOf(widget.play) ?? Cast();
  late final numbers = numbersIn(widget.play);
  List<Team> teams = [];
  Team? team;

  @override
  void initState() {
    super.initState();
    read();
  }

  void read() {
    teams = lib.readTeams();
    team =
        teams.where((t) => t.id == cast.team).firstOrNull ?? teams.firstOrNull;
  }

  void change(VoidCallback act) {
    setState(act);
    try {
      lib.cast(widget.play, cast);
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  /// What stands in the row of [number].
  String shown(String number) {
    final who = cast.who[number];
    if (who == null) return '';
    if (who.mate.isEmpty) return who.name;
    for (final t in teams) {
      for (final m in t.mates) {
        if (m.id == who.mate) return m.name;
      }
    }
    return '';
  }

  void give(String number, Who? who) => change(() {
    // Nobody can be in two places.
    if (who != null && who.mate.isNotEmpty)
      cast.who.removeWhere((_, w) => w.mate == who.mate);
    who == null ? cast.who.remove(number) : cast.who[number] = who;
    if (team case final t?) cast.team = t.id;
  });

  void fill() {
    final free = numbers.where((n) => shown(n).isEmpty);
    final wanted = [
      for (final n in free)
        if (!n.startsWith('x')) n,
    ];
    final busy = {for (final w in cast.who.values) w.mate};
    final found = team!.suggest(
      wanted.isEmpty ? [...free.map((n) => n.substring(1))] : wanted,
      busy,
    );
    change(() {
      for (final e in found.entries) {
        cast.who[wanted.isEmpty ? 'x${e.key}' : e.key] = Who.mate(e.value);
      }
      cast.team = team!.id;
    });
  }

  Future<void> choose(String number, String v) async {
    if (v == '-') return give(number, null);
    if (v != '+') return give(number, Who.mate(v));
    final name = await _line(context, 'Another name', 'Name');
    if (name != null && mounted) give(number, Who.called(Mate.tidyName(name)));
  }

  Widget row(String number) {
    final c = context, name = shown(number), defense = number.startsWith('x');
    final taken = {
      for (final e in cast.who.entries)
        if (e.key != number) e.value.mate: e.key,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: PopupMenuButton<String>(
        tooltip: c.tr('Who plays {0}?', number),
        position: PopupMenuPosition.under,
        onSelected: (v) => choose(number, v),
        itemBuilder: (_) => [
          for (final m in team?.mates ?? const <Mate>[])
            PopupMenuItem(
              value: m.id,
              child: Row(
                children: [
                  SizedBox(
                    width: 34,
                    child: Text(
                      m.number,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Expanded(
                    child: Text(m.name, overflow: TextOverflow.ellipsis),
                  ),
                  if (taken[m.id] case final other?) quiet(c, '($other)'),
                ],
              ),
            ),
          if (team?.mates.isNotEmpty ?? false) const PopupMenuDivider(),
          PopupMenuItem(value: '+', child: Text(c.tr('Another name'))),
          if (name.isNotEmpty)
            PopupMenuItem(value: '-', child: Text(c.tr('Nobody'))),
        ],
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.colors.outlineVariant),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: defense ? red : blue,
                child: Text(
                  number,
                  style: const TextStyle(
                    color: white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name.isEmpty ? c.tr('Nobody yet') : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: name.isEmpty
                      ? TextStyle(color: c.colors.onSurfaceVariant)
                      : const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const Icon(I.chevronDown, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final some = numbers.any((n) => shown(n).isNotEmpty);
    final open = numbers.any((n) => shown(n).isEmpty);
    return AlertDialog(
      title: heading(c.tr('Who plays?'), 20),
      contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (numbers.isEmpty)
                Text(c.tr('Put players on the court first.'))
              else ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (teams.length > 1)
                      PopupMenuButton<Team>(
                        tooltip: c.tr('Team'),
                        position: PopupMenuPosition.under,
                        initialValue: team,
                        onSelected: (t) => setState(() => team = t),
                        itemBuilder: (_) => [
                          for (final t in teams)
                            PopupMenuItem(value: t, child: Text(t.name)),
                        ],
                        child: Chip(
                          label: Text(team!.name),
                          avatar: const Icon(I.shirt, size: 15),
                        ),
                      )
                    else if (team != null)
                      Chip(
                        label: Text(team!.name),
                        avatar: const Icon(I.shirt, size: 15),
                      ),
                    if (team == null)
                      OutlinedButton.icon(
                        onPressed: () async {
                          await newTeam(context, lib);
                          if (mounted) setState(read);
                        },
                        icon: const Icon(I.plus, size: 16),
                        label: Text(c.tr('New team')),
                      )
                    else if (open && team!.mates.isNotEmpty)
                      TextButton.icon(
                        onPressed: fill,
                        icon: const Icon(I.sparkles, size: 16),
                        label: Text(c.tr('Fill in')),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final n in numbers) row(n),
                const SizedBox(height: 6),
                SwitchListTile(
                  value: cast.names,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(c.tr('Show the names')),
                  onChanged: some ? (v) => change(() => cast.names = v) : null,
                ),
                SwitchListTile(
                  value: cast.shirts,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(c.tr('Show their shirt numbers')),
                  onChanged: some ? (v) => change(() => cast.shirts = v) : null,
                ),
                quiet(
                  c,
                  c.tr('Names stay on this device unless you share them.'),
                  lines: null,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (some)
          TextButton(
            onPressed: () => change(() => cast.who.clear()),
            child: Text(c.tr('Take everyone out')),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(c),
          child: Text(c.tr('Done')),
        ),
      ],
    );
  }
}

/// Asks whether the names of the players go along, only where there are any.
/// They may be children, so nothing is decided for the coach. Gives null when
/// cancelled.
Future<bool?> withNames(BuildContext c, Iterable<Play> plays) async {
  if (plays.every((p) => p.names.isEmpty)) return false;
  final answer = await _ask(c, c.tr('The names of your players'), const [
    (
      'without',
      I.eyeOff,
      'Without names',
      'Only the numbers of the play, as for someone outside the team',
    ),
    ('with', I.shirt, 'With names', 'Everyone who gets it can read them'),
  ]);
  return answer == null ? null : answer == 'with';
}
