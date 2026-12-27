import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart' as lucide;
import 'model.dart';
import 'court.dart';
import 'storage.dart';
part 'editor.dart';

typedef I = lucide.LucideIcons;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    runApp(Playmaker(await Library.open()));
  } catch (e) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SelectableText(
              'Could not open your playbook. Saved files have been preserved.\n$e',
            ),
          ),
        ),
      ),
    );
  }
}

class Playmaker extends StatefulWidget {
  final Library library;
  const Playmaker(this.library, {super.key});
  @override
  State<Playmaker> createState() => _Playmaker();
}

const pine = Color(0xff1b6a4d), mint = Color(0xff79d0a8);
const round = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(10)),
);
const gap = SizedBox(width: 8, height: 8);
ThemeData skin(bool dark) {
  final bg = dark ? const Color(0xff0e1412) : const Color(0xfff3f6f3);
  final panel = dark ? const Color(0xff131a17) : const Color(0xfffafcfa);
  final raised = dark ? const Color(0xff1a2320) : white;
  final ink = dark ? const Color(0xffe7eeea) : const Color(0xff15201b);
  final edge = dark ? const Color(0xff35443c) : const Color(0xffd5dfd8);
  final accent = dark ? mint : pine;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: pine,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: accent,
        onPrimary: dark ? const Color(0xff0a1d15) : white,
        surface: raised,
        surfaceContainer: panel,
        onSurface: ink,
        outlineVariant: edge,
        onSurfaceVariant: dark
            ? const Color(0xffa6b5ad)
            : const Color(0xff51605a),
        primaryContainer: dark
            ? const Color(0xff1b3429)
            : const Color(0xffd9eae1),
      );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: edge),
  );
  final style = TextButton.styleFrom(
    shape: round,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    minimumSize: const Size(0, 40),
    textStyle: const TextStyle(
      fontFamily: 'Figtree',
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
  );
  return ThemeData(
    fontFamily: 'Figtree',
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    dividerColor: edge,
    hoverColor: accent.withValues(alpha: .07),
    splashFactory: NoSplash.splashFactory,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: raised,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: accent, width: 2),
      ),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    ),
    filledButtonTheme: FilledButtonThemeData(style: style),
    textButtonTheme: TextButtonThemeData(style: style),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: style.copyWith(
        side: WidgetStatePropertyAll(BorderSide(color: edge)),
        foregroundColor: WidgetStatePropertyAll(ink),
        backgroundColor: WidgetStatePropertyAll(raised),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        shape: round,
        iconSize: 19,
        foregroundColor: scheme.onSurfaceVariant,
      ),
    ),
    dividerTheme: DividerThemeData(color: edge, space: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: raised,
      shape: round,
      elevation: 5,
      surfaceTintColor: Colors.transparent,
    ),
  );
}

class _Playmaker extends State<Playmaker> {
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Playmaker',
    debugShowCheckedModeBanner: false,
    theme: skin(false),
    darkTheme: skin(true),
    themeMode: ThemeMode.values[widget.library.theme],
    home: Home(
      widget.library,
      (mode) => setState(() {
        widget.library.theme = mode;
        widget.library.write('appearance', '$mode');
      }),
    ),
  );
}

extension Design on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  bool get dark => colors.brightness == Brightness.dark;
  bool get compact => MediaQuery.sizeOf(this).width < 650;
  void message(String text) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}

Widget heading(String s, [double size = 24]) => Text(
  s,
  overflow: TextOverflow.ellipsis,
  maxLines: 1,
  style: TextStyle(
    fontFamily: 'Bricolage',
    fontSize: size,
    letterSpacing: -size * .018,
    fontWeight: FontWeight.w700,
  ),
);
Widget quiet(BuildContext c, String text) => Text(
  text,
  style: TextStyle(fontSize: 13, color: c.colors.onSurfaceVariant),
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
);
Widget icon(IconData data, String tip, VoidCallback? fn, {Color? color}) =>
    IconButton(
      tooltip: tip,
      onPressed: fn,
      icon: Icon(data, size: 19, color: color),
    );
Widget choiceMenu(
  String tip,
  IconData glyph,
  Map<String, IconData> items,
  ValueChanged<String> select,
) => PopupMenuButton<String>(
  tooltip: tip,
  icon: Icon(glyph, size: 20),
  onSelected: select,
  itemBuilder: (context) => [
    for (final e in items.entries)
      PopupMenuItem(
        value: e.key,
        child: Row(children: [Icon(e.value, size: 17), gap, Text(e.key)]),
      ),
  ],
);
Widget brand(BuildContext c) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Container(
      width: 26,
      height: 28,
      decoration: BoxDecoration(
        color: c.colors.primary,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
      ),
      alignment: Alignment.center,
      child: Icon(I.volleyball, color: c.colors.onPrimary, size: 19),
    ),
    gap,
    heading('Playmaker', 21),
  ],
);
Future<bool> confirm(BuildContext c, String title, String info) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: heading(title, 20),
        content: Text(info),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: d.colors.error),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;
Future<({String name, String notes, int tone})?> details(
  BuildContext c, {
  Play? play,
  Stage? stage,
}) {
  String name = stage?.name ?? play?.name ?? '',
      notes = stage?.description ?? play?.description ?? '';
  int tone = play?.tone ?? 0;
  return showDialog<({String name, String notes, int tone})>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (c, update) {
        void submit() {
          if (name.trim().isNotEmpty || stage != null)
            Navigator.pop(c, (
              name: name.trim(),
              notes: notes.trim(),
              tone: tone,
            ));
        }

        return AlertDialog(
          insetPadding: const EdgeInsets.all(16),
          title: heading(
            stage != null
                ? 'Slide notes'
                : play == null
                ? 'New play'
                : 'Edit play',
            21,
          ),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    autofocus: true,
                    initialValue: name,
                    decoration: InputDecoration(
                      labelText: stage != null
                          ? 'Name (optional)'
                          : 'Play name',
                    ),
                    onChanged: (v) => update(() => name = v),
                    onFieldSubmitted: (_) => submit(),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    initialValue: notes,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                    ),
                    onChanged: (v) => notes = v,
                  ),
                  if (stage == null) ...[
                    const SizedBox(height: 16),
                    const Text('Court color'),
                    gap,
                    Wrap(
                      spacing: 6,
                      children: [
                        for (int i = 0; i < surfaces.length; i++)
                          InkWell(
                            onTap: () => update(() => tone = i),
                            child: CircleAvatar(
                              radius: 19,
                              backgroundColor: Color(surfaces[i][0]),
                              child: tone == i
                                  ? const Icon(I.check, size: 18, color: pine)
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: stage == null && name.trim().isEmpty ? null : submit,
              child: Text(
                stage == null && play == null ? 'Create play' : 'Save',
              ),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> exportPlay(BuildContext c, Library library, Play play) async {
  try {
    if (await library.export(play) && c.mounted)
      c.message('File saved. Send it to your device and choose Import.');
  } catch (e) {
    if (c.mounted)
      c.message('Export failed. Check the destination and try again.');
  }
}

class Home extends StatefulWidget {
  final Library library;
  final ValueChanged<int> theme;
  const Home(this.library, this.theme, {super.key});
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> {
  Library get lib => widget.library;
  final search = TextEditingController(), focus = FocusNode();
  bool list = false;
  String section = 'All plays', sort = 'Last edited';
  @override
  void dispose() {
    search.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> open(Play p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => Editor(p, lib)),
    );
    if (mounted) setState(() {});
  }

  void store(Play p) {
    try {
      lib.save(p, touch: false);
    } catch (e) {
      context.message('Save failed. Check available storage.');
    }
    setState(() {});
  }

  Future<void> create() async {
    final data = await details(context);
    if (data == null || !mounted) return;
    final p = Play(data.name, description: data.notes, tone: data.tone);
    lib.add(p);
    section = 'All plays';
    search.clear();
    open(p);
  }

  Future<void> import() async {
    try {
      final p = await lib.importPlay();
      if (mounted && p != null) {
        section = 'All plays';
        search.clear();
        open(p);
      }
    } catch (e) {
      if (mounted)
        context.message(
          'Cannot open this file. Choose a Playmaker .play.json export.',
        );
    }
  }

  Future<void> option(Play p, String value) async {
    switch (value) {
      case 'Edit play':
        final r = await details(context, play: p);
        if (r == null) return;
        p.name = r.name;
        p.description = r.notes;
        p.tone = r.tone;
        store(p);
      case 'Duplicate':
        final copy = Play.decode(jsonEncode(p))..name = '${p.name} copy';
        lib.add(copy);
        setState(() {});
      case 'Delete':
        if (await confirm(
          context,
          'Delete play?',
          'Remove “${p.name}” from this device?',
        )) {
          lib.delete(p);
          setState(() {});
        }
      case 'Export play':
        await exportPlay(context, lib, p);
      case 'Play animation':
        showMovie(context, p, lib);
    }
  }

  Widget appearance() => choiceMenu('Appearance', I.sunMoon, {
    'System': I.monitor,
    'Light': I.sun,
    'Dark': I.moon,
  }, (v) => widget.theme(['System', 'Light', 'Dark'].indexOf(v)));
  Widget tile(Play p) {
    final c = context;
    final art = ClipRRect(
      borderRadius: BorderRadius.circular(11),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: Board(
                p,
                TransitionPlan(p.slides.first),
                preview: true,
                dark: c.dark,
              ),
            ),
          ),
          if (!list)
            Positioned(
              top: 6,
              right: 6,
              child: Material(
                color: c.colors.surface.withValues(alpha: .92),
                borderRadius: BorderRadius.circular(10),
                child: star(p),
              ),
            ),
        ],
      ),
    );
    final info = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              heading(p.name, 17),
              const SizedBox(height: 3),
              quiet(
                c,
                '${p.slides.length} slide${p.slides.length == 1 ? '' : 's'}  ·  ${p.full ? 'Full' : 'Half'} court',
              ),
              if (list && p.description.isNotEmpty) quiet(c, p.description),
            ],
          ),
        ),
        if (list) star(p),
        choiceMenu('Play options', I.ellipsis, {
          'Play animation': I.play,
          'Edit play': I.pencil,
          'Duplicate': I.copy,
          'Export play': I.download,
          'Delete': I.trash2,
        }, (v) => option(p, v)),
      ],
    );
    return Material(
      color: c.colors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: c.colors.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => open(p),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: list
              ? Row(
                  children: [
                    SizedBox(width: c.compact ? 82 : 140, child: art),
                    gap,
                    Expanded(child: info),
                  ],
                )
              : Column(
                  children: [
                    Expanded(child: art),
                    SizedBox(
                      height: 64,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 9),
                        child: info,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget star(Play p) => icon(I.star, p.star ? 'Unstar' : 'Star', () {
    p.star = !p.star;
    store(p);
  }, color: p.star ? const Color(0xffcc790e) : null);
  Widget sidebar() {
    final c = context;
    return Container(
      width: 212,
      color: c.colors.surfaceContainer,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 10, bottom: 28),
            child: brand(c),
          ),
          for (final e in {
            'All plays': I.bookOpen,
            'Starred': I.star,
            'Half court': I.panelTop,
            'Full court': I.columns2,
          }.entries) ...[
            if (e.key == 'Half court') const Divider(height: 25),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: TextButton(
                onPressed: () => setState(() => section = e.key),
                style: TextButton.styleFrom(
                  backgroundColor: section == e.key
                      ? c.colors.primaryContainer
                      : null,
                  foregroundColor: section == e.key
                      ? c.colors.primary
                      : c.colors.onSurfaceVariant,
                ),
                child: Row(
                  children: [Icon(e.value, size: 17), gap, Text(e.key)],
                ),
              ),
            ),
          ],
          const Spacer(),
          Row(children: [appearance(), const Text('Appearance')]),
          gap,
          Padding(
            padding: const EdgeInsets.only(left: 10),
            child: quiet(c, 'Saved on this device'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final w = MediaQuery.sizeOf(c).width,
        rail = w >= 950,
        phone = c.compact,
        query = search.text.toLowerCase();
    final data =
        lib.plays
            .where(
              (p) =>
                  (section == 'All plays' ||
                      section == 'Starred' && p.star ||
                      section == (p.full ? 'Full court' : 'Half court')) &&
                  '${p.name} ${p.description}'.toLowerCase().contains(query),
            )
            .toList()
          ..sort(
            (a, b) => sort == 'Name'
                ? a.name.compareTo(b.name)
                : sort == 'Most slides'
                ? b.slides.length.compareTo(a.slides.length)
                : a.changed == b.changed
                ? a.tone.compareTo(b.tone)
                : b.changed.compareTo(a.changed),
          );
    final add = FilledButton.icon(
      onPressed: create,
      icon: const Icon(I.plus, size: 18),
      label: const Text('New play'),
    );
    final load = OutlinedButton.icon(
      onPressed: import,
      icon: const Icon(I.upload, size: 17),
      label: const Text('Import'),
    );
    final field = TextField(
      controller: search,
      focusNode: focus,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Search plays',
        prefixIcon: const Icon(I.search, size: 18),
        suffixIcon: query.isEmpty
            ? null
            : icon(I.x, 'Clear', () => setState(search.clear)),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): create,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            focus.requestFocus,
      },
      child: Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              if (rail) ...[sidebar(), const VerticalDivider(width: 1)],
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    phone ? 14 : 28,
                    phone ? 10 : 22,
                    phone ? 14 : 28,
                    0,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          if (!rail) ...[
                            if (phone)
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: brand(c),
                                  ),
                                ),
                              )
                            else
                              brand(c),
                            if (!phone) gap,
                          ],
                          if (!phone)
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 510,
                                  ),
                                  child: field,
                                ),
                              ),
                            )
                          else
                            const SizedBox.shrink(),
                          if (!rail) appearance(),
                          if (!phone) ...[gap, load],
                          gap,
                          add,
                        ],
                      ),
                      if (phone) ...[
                        gap,
                        Row(
                          children: [
                            Expanded(child: field),
                            gap,
                            load,
                          ],
                        ),
                      ],
                      SizedBox(height: phone ? 8 : 20),
                      Row(
                        children: [
                          if (rail)
                            heading(section)
                          else
                            PopupMenuButton<String>(
                              onSelected: (v) => setState(() => section = v),
                              itemBuilder: (_) => [
                                for (final t in [
                                  'All plays',
                                  'Starred',
                                  'Half court',
                                  'Full court',
                                ])
                                  PopupMenuItem(value: t, child: Text(t)),
                              ],
                              child: Row(
                                children: [
                                  heading(section, 20),
                                  const Icon(I.chevronDown, size: 17),
                                ],
                              ),
                            ),
                          gap,
                          quiet(c, '${data.length}'),
                          const Spacer(),
                          if (!phone) quiet(c, sort),
                          choiceMenu('Sort plays', I.arrowDownWideNarrow, {
                            'Last edited': I.clock,
                            'Name': I.letterText,
                            'Most slides': I.layers,
                          }, (v) => setState(() => sort = v)),
                          icon(
                            list ? I.layoutGrid : I.list,
                            list ? 'Grid view' : 'List view',
                            () => setState(() => list = !list),
                          ),
                        ],
                      ),
                      gap,
                      Expanded(
                        child: data.isEmpty
                            ? Center(
                                child: heading(
                                  query.isNotEmpty
                                      ? 'No matching plays'
                                      : 'No plays here yet',
                                  18,
                                ),
                              )
                            : LayoutBuilder(
                                builder: (_, box) {
                                  final count = list
                                      ? 1
                                      : math.max(
                                          1,
                                          (box.maxWidth / 320).round(),
                                        );
                                  final height = list
                                      ? 100.0
                                      : ((box.maxWidth - (count - 1) * 16) /
                                                    count *
                                                    .63 +
                                                76)
                                            .clamp(230, 355)
                                            .toDouble();
                                  return GridView.builder(
                                    padding: const EdgeInsets.only(bottom: 24),
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: count,
                                          mainAxisExtent: height,
                                          mainAxisSpacing: 16,
                                          crossAxisSpacing: 16,
                                        ),
                                    itemCount: data.length,
                                    itemBuilder: (_, i) => tile(data[i]),
                                  );
                                },
                              ),
                      ),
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
}
