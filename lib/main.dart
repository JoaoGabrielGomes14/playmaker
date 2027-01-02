import 'dart:async';
import 'dart:ui' as ui;
import 'dart:ui' show FramePhase, FrameTiming;
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'beam.dart';
import 'bench.dart';
import 'icons.dart';
import 'language.dart';
import 'caption.dart';
import 'defense.dart';
import 'dose.dart';
import 'mistakes.dart';
import 'model.dart';
import 'several.dart';
import 'arena.dart';
import 'package:vector_math/vector_math.dart' show Vector3;
import 'acting.dart' show Foot;
import 'court_side.dart';
import 'footwork.dart';
import 'handling.dart';
import 'hints.dart';
import 'skills.dart';
import 'drills.dart';
import 'duel.dart';
import 'cover.dart';
import 'studio.dart';
import 'court.dart';
import 'filing.dart';
import 'floors.dart';
import 'formations.dart';
import 'paper.dart';
import 'parcel.dart';
import 'quiz.dart';
import 'names.dart';
import 'plan.dart';
import 'poster.dart';
import 'reports.dart';
import 'roster.dart';
import 'storage.dart';
import 'backup.dart';
import 'footage.dart';
import 'scanner.dart';
import 'screening.dart';
import 'trash.dart';
import 'updates.dart';
import 'version.dart';
import 'video.dart';
import 'whistle.dart';
part 'advice.dart';
part 'animate.dart';
part 'beside.dart';
part 'editor.dart';
part 'folders.dart';
part 'share.dart';
part 'teams.dart';
part 'locker.dart';
part 'planner.dart';
part 'printing.dart';
part 'ways.dart';
part 'marks.dart';
part 'guarding.dart';
part 'practice.dart';
part 'film_dialog.dart';
part 'shelf.dart';
part 'sideline.dart';
part 'stage.dart';
part 'strip.dart';
part 'lineup.dart';
part 'coaching.dart';
part 'compare.dart';
part 'courtsider.dart';
part 'discarded.dart';
part 'drilling.dart';
part 'guide.dart';
part 'handoff.dart';
part 'safety.dart';
part 'trouble.dart';
part 'workshop.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  Bench.start();
  LicenseRegistry.addLicense(licences);
  await begin(args);
}

/// The fonts, icons and QR codes, beside the packages that Flutter lists by itself.
Stream<LicenseEntry> licences() async* {
  for (final (name, file) in const [
    ('Figtree', 'figtree'),
    ('Bricolage Grotesque', 'bricolagegrotesque'),
    ('Lucide', 'icons'),
    ('ZXing-C++', 'zxing'),
    ('QR Code generator library', 'qrcodegen'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      name,
    ], await rootBundle.loadString('assets/$file.LICENSE'));
  }
}

Future<void> begin(List<String> args) async {
  try {
    final library = await Library.open();
    if (Reports.all == null)
      Reports.watch(Reports(Directory('${library.directory.path}/reports')));
    // A play opened from the file manager arrives as a path.
    final path = args.where((a) => File(a).existsSync()).firstOrNull;
    runApp(Playmaker(library, incoming: path == null ? null : contents(path)));
  } catch (e) {
    runApp(Unopened(e, () => begin(args)));
  }
}

/// Shown instead of the app when the saved work cannot be opened.
class Unopened extends StatelessWidget {
  final Object error;
  final VoidCallback again;
  const Unopened(this.error, this.again, {super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appName,
    debugShowCheckedModeBanner: false,
    // The chosen language is among the files that did not open.
    supportedLocales: Language.values.map((l) => l.locale),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: skin(false),
    darkTheme: skin(true),
    home: Builder(
      builder: (c) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    brand(c),
                    const SizedBox(height: 24),
                    heading(c.tr('Your playbook could not be opened'), 22, 3),
                    gap,
                    if (error is BackupFailed) ...[
                      Text(
                        c.tr(
                          'This version first makes a safe copy of your work, and there was not enough space for it. Free some storage and try again.',
                        ),
                      ),
                      gap,
                    ],
                    Text(
                      c.tr(
                        'Nothing was changed or lost. Your saved files are still on this device.',
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: again,
                      child: Text(c.tr('Try again')),
                    ),
                    const SizedBox(height: 24),
                    label('Details'),
                    const SizedBox(height: 4),
                    SelectableText(
                      '$error',
                      style: TextStyle(
                        fontSize: 13,
                        color: c.colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// Unreadable files become empty text, which is reported like any wrong file.
String contents(String path) {
  try {
    return inputFile(path, File(path).readAsStringSync());
  } catch (_) {
    return '';
  }
}

class Playmaker extends StatefulWidget {
  final Library library;
  final String? incoming;
  const Playmaker(this.library, {this.incoming, super.key});
  @override
  State<Playmaker> createState() => _Playmaker();
}

const pine = Color(0xff1b6a4d), mint = Color(0xff79d0a8);
const round = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(9)),
);
const gap = SizedBox(width: 8, height: 8);
ThemeData skin(bool dark) {
  final bg = dark ? const Color(0xff0e1412) : const Color(0xfff3f6f3);
  final panel = dark ? const Color(0xff131a17) : const Color(0xfffafcfa);
  final raised = dark ? const Color(0xff1a2320) : white;
  final ink = dark ? const Color(0xffe7eeea) : const Color(0xff15201b);
  final line = dark ? const Color(0xff243029) : const Color(0xffdde5df);
  final edge = dark ? const Color(0xff35443c) : const Color(0xffc8d3cc);
  final hover = dark ? const Color(0xff1d2723) : const Color(0xffe8eeea);
  final danger = dark ? const Color(0xfff0897b) : const Color(0xffb0372b);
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
        outlineVariant: line,
        outline: edge,
        surfaceContainerHigh: hover,
        error: danger,
        onError: raised,
        onSurfaceVariant: dark
            ? const Color(0xffa6b5ad)
            : const Color(0xff51605a),
        primaryContainer: dark
            ? const Color(0xff1b3429)
            : const Color(0xffd9eae1),
      );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(9),
    borderSide: BorderSide(color: edge),
  );
  final style = TextButton.styleFrom(
    shape: round,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    minimumSize: Size(0, onTouch ? 42 : 36),
    textStyle: const TextStyle(
      fontFamily: 'Figtree',
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
  );
  return ThemeData(
    fontFamily: 'Figtree',
    visualDensity: VisualDensity.standard,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    dividerColor: line,
    hoverColor: hover,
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
        padding: EdgeInsets.zero,
        minimumSize: Size.square(onTouch ? 42 : 34),
        foregroundColor: scheme.onSurfaceVariant,
      ),
    ),
    dividerTheme: DividerThemeData(color: line, space: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: raised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: line),
      ),
      menuPadding: const EdgeInsets.all(5),
      elevation: 6,
      shadowColor: const Color(0x55142820),
      surfaceTintColor: Colors.transparent,
    ),
  );
}

class _Playmaker extends State<Playmaker> {
  // A restored backup may bring another language or theme.
  void refresh() => setState(() {});
  final pages = GlobalKey<NavigatorState>();
  final messages = GlobalKey<ScaffoldMessengerState>();

  /// Says it once until the next start, however much goes wrong.
  bool said = false;
  void trouble() {
    if (said) return;
    said = true;
    // Never while a frame is being made, which is when most things fail.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lang = widget.library.language;
      messages.currentState?.showSnackBar(
        SnackBar(
          content: Text(
            lang.tr('Something went wrong. A report was kept on this device.'),
          ),
          duration: const Duration(seconds: 8),
          persist: false,
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: lang.tr('Read'),
            onPressed: () => pages.currentState?.push(
              MaterialPageRoute(
                builder: (_) => ReportsPage(widget.library, Reports.all!),
              ),
            ),
          ),
        ),
      );
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void initState() {
    super.initState();
    widget.library.changes.addListener(refresh);
    Reports.all?.fresh.addListener(trouble);
  }

  @override
  void dispose() {
    widget.library.changes.removeListener(refresh);
    Reports.all?.fresh.removeListener(trouble);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: pages,
    scaffoldMessengerKey: messages,
    locale: widget.library.language.locale,
    supportedLocales: Language.values.map((l) => l.locale),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    title: appName,
    debugShowCheckedModeBanner: false,
    theme: skin(false),
    darkTheme: skin(true),
    themeMode: ThemeMode.values[widget.library.theme],
    home: Home(
      widget.library,
      onLanguage: (value) => setState(() => widget.library.setLanguage(value)),
      incoming: widget.incoming,
      theme: (mode) => setState(() => widget.library.setTheme(mode)),
    ),
  );
}

extension Design on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  bool get dark => colors.brightness == Brightness.dark;

  /// How much larger than usual the system wants its letters, at least 1.
  double get letters =>
      math.max(1, MediaQuery.textScalerOf(this).scale(14) / 14);

  /// The width as the letters see it: with large ones a page has less room.
  double get room => MediaQuery.sizeOf(this).width / letters;
  bool get compact => room < 650;
  bool get touch => onTouch;

  /// Says [text] at the bottom, in the language of the app. An [act] can be
  /// taken back or added for a while.
  void message(String text, {String? act, VoidCallback? tap}) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(tr(text)),
          duration: Duration(seconds: act == null ? 3 : 8),
          persist: false,
          action: act == null
              ? null
              : SnackBarAction(label: tr(act), onPressed: tap!),
          behavior: SnackBarBehavior.floating,
          // Beside the sidebar rather than over it.
          width: MediaQuery.sizeOf(this).width >= 650 ? 460 : null,
        ),
      );
  }
}

Widget heading(String s, [double size = 24, int lines = 1]) => Text(
  s,
  overflow: TextOverflow.ellipsis,
  maxLines: lines,
  style: TextStyle(
    fontFamily: 'Bricolage',
    fontSize: size,
    letterSpacing: -size * .018,
    fontWeight: FontWeight.w700,
  ),
);

/// A small grey text on one line, or on as many as a whole sentence needs.
Widget quiet(BuildContext c, String text, {int? lines = 1}) => Text(
  text,
  style: TextStyle(fontSize: 13, color: c.colors.onSurfaceVariant),
  maxLines: lines,
  overflow: lines == null ? null : TextOverflow.ellipsis,
);
Widget icon(IconData data, String tip, VoidCallback? fn, {Color? color}) =>
    Builder(
      builder: (c) => IconButton(
        tooltip: c.tr(tip),
        onPressed: fn,
        icon: Icon(data, size: 19, color: color),
      ),
    );
// Alcove's choice of one among a few.
Widget steps(
  BuildContext c,
  List<String> labels,
  String value,
  ValueChanged<String> pick, {
  double pad = 11,
}) => Container(
  padding: const EdgeInsets.all(3),
  decoration: BoxDecoration(
    color: c.colors.surfaceContainerHigh,
    borderRadius: BorderRadius.circular(10),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final label in labels)
        Semantics(
          button: true,
          selected: label == value,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: label == value ? null : () => pick(label),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              height: c.touch ? 40 : 30,
              constraints: const BoxConstraints(minWidth: 40),
              padding: EdgeInsets.symmetric(horizontal: pad),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: label == value ? c.colors.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                c.tr(label),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: label == value
                      ? c.colors.onPrimary
                      : c.colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
    ],
  ),
);

/// Keyboard shortcuts that stay out of the way while someone is typing.
class Shortcut extends StatelessWidget {
  final FocusNode node;
  final Map<SingleActivator, VoidCallback> bindings;
  final Widget child;
  const Shortcut({
    required this.node,
    required this.bindings,
    required this.child,
    super.key,
  });
  @override
  Widget build(BuildContext context) => Focus(
    focusNode: node,
    autofocus: true,
    onKeyEvent: (_, event) {
      final at = FocusManager.instance.primaryFocus?.context;
      if (at?.findAncestorWidgetOfExactType<EditableText>() != null)
        return KeyEventResult.ignored;
      for (final e in bindings.entries) {
        if (e.key.accepts(event, HardwareKeyboard.instance)) {
          e.value();
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    },
    child: child,
  );
}

Widget choiceMenu(
  String tip,
  IconData glyph,
  Map<String, IconData?> items,
  ValueChanged<String> select, {
  Widget? child,
  String? current,
  Set<String> on = const {},
}) => Builder(
  builder: (c) => PopupMenuButton<String>(
    tooltip: c.tr(tip),
    icon: child == null ? Icon(glyph, size: 19) : null,
    position: PopupMenuPosition.under,
    onSelected: select,
    itemBuilder: (context) => [
      for (final e in items.entries)
        PopupMenuItem(
          value: e.key,
          height: context.touch ? 46 : 36,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Row(
            children: [
              if (e.value != null) ...[
                Icon(
                  e.value,
                  size: 16,
                  color: e.key.startsWith('Delete')
                      ? context.colors.error
                      : context.colors.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  context.tr(e.key),
                  style: TextStyle(
                    fontFamily: 'Figtree',
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: e.key.startsWith('Delete')
                        ? context.colors.error
                        : context.colors.onSurface,
                  ),
                ),
              ),
              if (e.key == current || on.contains(e.key))
                Icon(I.check, size: 16, color: context.colors.primary),
            ],
          ),
        ),
    ],
    child: child,
  ),
);

/// One of several values, shown on a button that opens the list.
Widget picker(
  BuildContext c,
  String tip,
  List<String> items,
  String value,
  ValueChanged<String> pick,
) => choiceMenu(
  tip,
  I.chevronDown,
  {for (final item in items) item: null},
  pick,
  current: value,
  child: Container(
    height: c.touch ? 42 : 36,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: c.colors.outlineVariant),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            c.tr(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        gap,
        const Icon(I.chevronDown, size: 15),
      ],
    ),
  ),
);

/// A setting that is on or off, in a row of others.
Widget chip(
  BuildContext c,
  String name,
  IconData glyph,
  bool on,
  VoidCallback tap,
) => Semantics(
  toggled: on,
  child: TextButton.icon(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      backgroundColor: on ? c.colors.primaryContainer : null,
      foregroundColor: on
          ? c.colors.onPrimaryContainer
          : c.colors.onSurfaceVariant,
    ),
    onPressed: tap,
    icon: Icon(glyph, size: 16),
    label: Text(c.tr(name)),
  ),
);
Color warm(BuildContext c) =>
    c.dark ? const Color(0xffeaac6c) : const Color(0xffb8641b);

// Alcove's arch, with a basketball resting inside.
class Mark extends CustomPainter {
  final Color arch, inside;
  Mark(this.arch, this.inside);
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 32);
    Path door(double x, double top, double r) => Path()
      ..moveTo(x, 30)
      ..lineTo(x, top + r)
      ..arcToPoint(Offset(32 - x, top + r), radius: Radius.circular(r))
      ..lineTo(32 - x, 30)
      ..close();
    c.drawPath(door(3, 3, 13), fill(arch));
    c.drawPath(door(7.5, 7.5, 8.5), fill(inside));
    c.translate(16, 22.6);
    c.rotate(-.45);
    c.scale(23);
    ball(c, Offset.zero);
  }

  @override
  bool shouldRepaint(Mark old) => old.arch != arch || old.inside != inside;
}

Widget brand(BuildContext c) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    CustomPaint(
      size: const Size.square(28),
      painter: Mark(c.colors.primary, Theme.of(c).scaffoldBackgroundColor),
    ),
    gap,
    heading('Playmaker', 21),
    if (beta) ...[
      gap,
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: const Color(0xffffb562),
          borderRadius: BorderRadius.circular(5),
        ),
        child: const Text(
          'BETA',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: Color(0xff0e3f2d),
          ),
        ),
      ),
    ],
  ],
);
Future<bool> confirm(
  BuildContext c,
  String title,
  String info, {
  String act = 'Delete',
  bool grave = true,
}) async =>
    await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: heading(c.tr(title), 20, 3),
        content: Text(c.tr(info)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(c.tr('Cancel')),
          ),
          FilledButton(
            style: grave
                ? FilledButton.styleFrom(
                    backgroundColor: d.colors.error,
                    foregroundColor: d.colors.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(d, true),
            child: Text(c.tr(act)),
          ),
        ],
      ),
    ) ??
    false;
Widget label(String text) => Builder(
  builder: (c) =>
      Text(c.tr(text), style: const TextStyle(fontWeight: FontWeight.w600)),
);

/// The look of one play, or of every play still to come.
class Looks extends StatefulWidget {
  final Look look;
  final Library library;
  // Side by side where there is room, so that nothing hides below the fold.
  final bool wide;
  const Looks(this.look, this.library, {this.wide = false, super.key});
  @override
  State<Looks> createState() => _Looks();
}

class _Looks extends State<Looks> {
  Look get look => widget.look;
  // A picture stays on offer after another floor is tried.
  late String own = Floors.boards.containsKey(look.floor) ? '' : look.floor;
  bool busy = false;
  Future<void> pick() async {
    setState(() => busy = true);
    try {
      final name = await widget.library.picture();
      if (name != null) own = look.floor = name;
    } catch (_) {
      if (mounted) context.message('This picture could not be opened.');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext c) {
    final sample = look.copy();
    Widget choice(String name, String floor, VoidCallback? tap) {
      final empty = name == 'Your picture' && own.isEmpty;
      final on = look.floor == floor && !empty;
      return Semantics(
        button: true,
        selected: on,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: tap,
          child: SizedBox(
            width: 92,
            child: Column(
              children: [
                Container(
                  height: 60,
                  clipBehavior: Clip.antiAlias,
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      width: on ? 2.5 : 1,
                      color: on ? c.colors.primary : c.colors.outlineVariant,
                    ),
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    color: c.colors.surfaceContainerHigh,
                  ),
                  child: empty
                      ? Center(
                          child: Icon(
                            busy ? I.hourglass : I.imagePlus,
                            size: 20,
                            color: c.colors.onSurfaceVariant,
                          ),
                        )
                      : SizedBox.expand(
                          child: CustomPaint(
                            painter: Floor(
                              sample.copy()..floor = floor,
                              false,
                              true,
                              c.dark,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 4),
                Text(
                  c.tr(name),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                    color: on ? c.colors.primary : c.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    void changed() => setState(() {});
    final floor = [
      label('Floor'),
      gap,
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          choice('Plain color', '', () => setState(() => look.floor = '')),
          choice(
            'Wood',
            Floors.wood,
            () => setState(() => look.floor = Floors.wood),
          ),
          choice(
            'FIBA',
            Floors.fiba,
            () => setState(() => look.floor = Floors.fiba),
          ),
          choice(
            'Your picture',
            own,
            busy
                ? null
                : own.isEmpty || look.floor == own
                ? pick
                : () => setState(() => look.floor = own),
          ),
        ],
      ),
      if (own.isNotEmpty && look.floor == own)
        TextButton.icon(
          onPressed: busy ? null : pick,
          icon: const Icon(I.imagePlus, size: 16),
          label: Text(c.tr('Choose another picture')),
        ),
      if (look.floor.isEmpty) ...[
        const SizedBox(height: 16),
        label('Court color'),
        gap,
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (int i = 0; i < surfaces.length; i++)
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  look.tone = i;
                  changed();
                },
                child: CircleAvatar(
                  radius: 19,
                  backgroundColor: Color(surfaces[i][0]),
                  child: look.tone == i
                      ? const Icon(I.check, size: 18, color: pine)
                      : null,
                ),
              ),
          ],
        ),
      ],
    ];
    final players = [
      label('Arms'),
      for (final (name, on, set) in [
        ('Attackers', look.attackArms, (bool v) => look.attackArms = v),
        ('Defenders', look.defenseArms, (bool v) => look.defenseArms = v),
      ])
        toggle(name, on, set),
      const SizedBox(height: 16),
      label('3D animation'),
      gap,
      Styles(look.style, (v) => setState(() => look.style = v)),
      const SizedBox(height: 6),
      toggle('Players in uniform', look.uniforms, (v) => look.uniforms = v),
      toggle('Stands and fans', look.fans, (v) => look.fans = v),
      toggle('Energy wall on screens', look.wall, (v) => look.wall = v),
    ];
    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
    if (!widget.wide)
      return column([...floor, const SizedBox(height: 16), ...players]);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: column(floor)),
        const SizedBox(width: 32),
        Expanded(child: column(players)),
      ],
    );
  }

  Widget toggle(String name, bool on, ValueChanged<bool> set) => MergeSemantics(
    child: Row(
      children: [
        Expanded(child: Text(context.tr(name))),
        Switch(
          value: on,
          onChanged: (v) {
            setState(() => set(v));
          },
        ),
      ],
    ),
  );
}

Future<Look?> defaults(BuildContext c, Library library) {
  final look = library.look.copy();
  final wide = MediaQuery.sizeOf(c).width >= 760;
  return showDialog<Look>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (c, update) => AlertDialog(
        insetPadding: const EdgeInsets.all(16),
        title: heading(c.tr('Defaults for new plays'), 20, 3),
        content: SizedBox(
          width: wide ? 660 : 380,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.tr('Plays you already have keep their own look.'),
                  style: TextStyle(color: c.colors.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                Looks(look, library, wide: wide),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(c.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, look),
            child: Text(c.tr('Save')),
          ),
        ],
      ),
    ),
  );
}

/// Whether a play still has the name it was created with.
bool untitled(BuildContext c, String name) =>
    RegExp('^${RegExp.escape(c.tr('Untitled'))}( \\d+)?\$').hasMatch(name);

Future<({String name, String notes, Look look})?> details(
  BuildContext c, {
  Play? play,
  Stage? stage,
  Library? library,
}) {
  String name = stage?.name ?? play?.name ?? '',
      notes = stage?.description ?? play?.description ?? '';
  final look = (play?.look ?? library?.look ?? Look()).copy();
  // A name nobody chose is replaced by typing the first one.
  final first = TextEditingController(text: name);
  if (play != null && untitled(c, name))
    first.selection = TextSelection(baseOffset: 0, extentOffset: name.length);
  return showDialog<({String name, String notes, Look look})>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (c, update) {
        void submit() {
          if (name.trim().isNotEmpty || stage != null)
            Navigator.pop(c, (
              name: name.trim(),
              notes: notes.trim(),
              look: look,
            ));
        }

        // A keyboard on a sideways phone leaves little room: drop the title.
        final media = MediaQuery.of(c);
        final tight = media.size.height - media.viewInsets.bottom < 330;
        final wide = stage == null && media.size.width >= 760;
        Widget labelled(String label, Widget field) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.tr(label),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            field,
          ],
        );
        return AlertDialog(
          insetPadding: EdgeInsets.all(tight ? 6 : 16),
          contentPadding: tight
              ? const EdgeInsets.fromLTRB(20, 12, 20, 0)
              : null,
          actionsPadding: tight
              ? const EdgeInsets.fromLTRB(20, 4, 20, 8)
              : null,
          title: tight
              ? null
              : heading(
                  stage != null ? c.tr('Slide notes') : c.tr('Edit play'),
                  21,
                ),
          content: SizedBox(
            width: wide
                ? 660
                : tight
                ? 520
                : 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  labelled(
                    stage != null ? 'Name (optional)' : 'Name',
                    TextFormField(
                      autofocus: true,
                      controller: first,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (v) => update(() => name = v),
                      onFieldSubmitted: (_) => submit(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  labelled(
                    'Description (optional)',
                    TextFormField(
                      initialValue: notes,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (v) => notes = v,
                    ),
                  ),
                  if (stage == null) ...[
                    const SizedBox(height: 16),
                    Looks(look, library!, wide: wide),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(c.tr('Cancel')),
            ),
            FilledButton(
              onPressed: stage == null && name.trim().isEmpty ? null : submit,
              child: Text(c.tr('Save')),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> sharePlays(
  BuildContext c,
  Library library,
  List<Play> plays,
) async {
  final named = await withNames(c, plays);
  if (named == null || !c.mounted) return;
  try {
    final path = await library.export(
      plays,
      named ? library.casting(plays) : null,
    );
    if (path == null || !c.mounted) return;
    await showDialog<void>(
      context: c,
      builder: (d) => AlertDialog(
        title: heading(c.tr('Ready for your phone'), 20, 3),
        content: SizedBox(
          width: 380,
          child: Text(
            c.tr('Saved as {0}', path) +
                '\n\n' +
                c.tr(
                  'Send this file to your phone by email, chat or cable. Tap it there and choose Playmaker.',
                ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(d),
            child: Text(c.tr('Done')),
          ),
        ],
      ),
    );
  } catch (e) {
    if (c.mounted) c.message('Could not share. Try saving somewhere else.');
  }
}

/// Ends the selection of the Footwork or Ball Handling page, while it has one.
VoidCallback? _unpick;

class Home extends StatefulWidget {
  final Library library;
  final ValueChanged<Language> onLanguage;
  final ValueChanged<int> theme;
  final String? incoming;
  const Home(
    this.library, {
    required this.theme,
    required this.onLanguage,
    this.incoming,
    super.key,
  });
  @override
  State<Home> createState() => _Home();
}

class _Home extends State<Home> with WidgetsBindingObserver {
  Library get lib => widget.library;
  @override
  void initState() {
    super.initState();
    lib.changes.addListener(refresh);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (lib.damaged > 0)
        context.message(
          lib.damaged == 1
              ? 'One saved play could not be read. Its file is kept.'
              : context.tr(
                  '{0} saved plays could not be read. Their files are kept.',
                  lib.damaged,
                ),
        );
      if (lib.greet) await greet();
      if (!mounted) return;
      remind();
      look();
      if (widget.incoming != null) {
        receive(widget.incoming!);
      } else if (lib.unseen.contains('welcome')) {
        final start = await welcome(context, lib, widget.onLanguage);
        lib.saw('welcome');
        if (start && mounted) await begin(guided: true);
      }
      if (handheld) {
        files.setMethodCallHandler((_) => take());
        take();
      }
    });
  }

  /// Says once that a beta is an app of its own, and how plays get here.
  Future<void> greet() async {
    lib.greet = false;
    final copy = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: heading(d.tr('Welcome to the beta'), 20, 3),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.tr(
                    'Playmaker Beta has its own library. Nothing you do here changes your normal Playmaker.',
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  d.told(
                    'To try it with your own plays, open your normal Playmaker, choose “[Options]” and “[Share all plays]”, then import that file here.',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(d.tr('Import a copy')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d),
            child: Text(d.tr('Start')),
          ),
        ],
      ),
    );
    try {
      lib.write('greeted', '');
    } catch (_) {
      // It is only shown once more.
    }
    if (copy == true && mounted) await import();
  }

  // Another window may have changed the playbook meanwhile.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !handheld &&
        (ModalRoute.of(context)?.isCurrent ?? false))
      setState(lib.load);
  }

  Future<void> take() async {
    final data = await files.invokeMapMethod<String, String>('take');
    if (data == null || !mounted) return;
    final String text;
    try {
      text = inputFile(data['name']!, data['text']!);
    } on FormatException {
      context.message('Choose a Playmaker footwork file.');
      return;
    }
    Navigator.popUntil(context, (route) => route.isFirst);
    await receive(text);
  }

  final footwork = GlobalKey<_Footwork>();
  final handling = GlobalKey<_Handling>();
  bool get moves => section == 'Footwork';
  bool get ballwork => section == 'Ball Handling';
  bool get coaching => section == 'Coaching plays';
  bool get binned => section == 'Trash';
  bool get planning => section == 'Practice';
  bool get rostering => section == 'Teams';
  final squads = GlobalKey<_Teams>();
  final sessions = GlobalKey<_Plans>();
  void refresh() => setState(gather);

  /// A newer version, once one was found.
  Release? release;
  Future<void> look() async {
    if (!lib.live) return;
    final found = await lib.update();
    if (mounted && found?.version != release?.version)
      setState(() => release = found);
  }

  /// Whether to show the line about a backup. Looked up only now and then.
  bool reminding = false;
  void remind() {
    if (!mounted) return;
    try {
      final value = lib.remind();
      if (value != reminding) setState(() => reminding = value);
    } catch (_) {
      // Without space for the note, nothing is lost.
    }
  }

  void enter(String name) {
    // Otherwise the keyboard would come back with every return from a play.
    focus.unfocus();
    setState(() {
      section = name;
      folder = '';
      tagged.clear();
      picked = null;
      search.clear();
    });
    if (_intros.containsKey(name) && !lib.player) introduce(context, lib, name);
  }

  Future<void> receive(String text) async {
    try {
      final data = jsonDecode(text);
      if (Backup.recognizes(data)) {
        if (await restoreBackup(context, lib, data) && mounted) {
          enter('All plays');
          remind();
        }
        return;
      }
      if (data is Map && data.containsKey('practice')) {
        final plan = lib.receivePlan(text);
        enter('Practice');
        await WidgetsBinding.instance.endOfFrame;
        await sessions.currentState?.open(plan);
        return;
      }
      if (data is Map && data.containsKey('handling')) {
        final routine = await _receive(
          context,
          lib.movements,
          text,
          'Update this movement?',
        );
        if (!mounted || routine == null) return;
        enter('Ball Handling');
        await WidgetsBinding.instance.endOfFrame;
        await handling.currentState?.open(routine, true);
        return;
      }
      if (data is Map && data.containsKey('footwork')) {
        final move = await _receive(
          context,
          lib.moves,
          text,
          'Update this move?',
        );
        if (!mounted || move == null) return;
        enter('Footwork');
        await WidgetsBinding.instance.endOfFrame;
        await footwork.currentState?.open(move, true);
        return;
      }
    } catch (_) {
      context.message('This file could not be opened.');
      return;
    }
    final List<Play> found;
    try {
      found = Play.decodeAll(text);
    } catch (_) {
      context.message('This is not a Playmaker file.');
      return;
    }
    final known = found.where((p) => lib.twin(p) != null).length;
    var replace = false;
    if (known > 0) {
      final answer = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: heading(
            found.length == 1
                ? d.tr('Update this play?')
                : d.tr('Update your plays?'),
            20,
          ),
          content: Text(
            found.length == 1
                ? d.tr(
                    '“{0}” is already on this device. Updating replaces it with the version you just opened.',
                    found.single.name,
                  )
                : d.tr(
                    '{0} of these {1} plays are already on this device. Updating replaces them with the versions you just opened.',
                    known,
                    found.length,
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(context.tr('Cancel')),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(d, false),
              child: Text(context.tr('Keep both')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(context.tr('Update')),
            ),
          ],
        ),
      );
      if (answer == null || !mounted) return;
      replace = answer;
    }
    try {
      for (final p in found.reversed) {
        lib.receive(p, replace: replace);
      }
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
    setState(() {
      section = 'All plays';
      search.clear();
    });
    if (found.length == 1) {
      open(found.single);
    } else {
      context.message(context.tr('{0} plays added.', found.length));
    }
  }

  final search = TextEditingController(), focus = FocusNode();
  bool list = false;
  String section = 'All plays', sort = 'Last edited';
  @override
  void dispose() {
    lib.changes.removeListener(refresh);
    WidgetsBinding.instance.removeObserver(this);
    search.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> open(Play p, {bool guided = false}) async {
    focus.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => lib.player
            ? Playback(p, lib, sample: true)
            : Editor(p, lib, guided: guided),
      ),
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
    if (moves) return footwork.currentState?.create();
    if (ballwork) return handling.currentState?.create();
    if (planning) return sessions.currentState?.create();
    if (rostering) return squads.currentState?.create();
    return begin();
  }

  Future<void> handOver() async {
    focus.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HandoffPage(lib)),
    );
  }

  /// Scans, and shows what was added where it is kept now.
  Future<void> scan() async {
    focus.unfocus();
    final got = await Navigator.push<Parcel>(
      context,
      MaterialPageRoute(builder: (_) => ScanPage(lib, import)),
    );
    if (got == null || !mounted) return;
    if (!lib.player) {
      enter(
        got.plays.isNotEmpty
            ? 'All plays'
            : got.moves.isNotEmpty
            ? 'Footwork'
            : 'Ball Handling',
      );
    }
    context.message(
      got.length == 1
          ? context.tr('“{0}” was added.', got.all.single.name)
          : context.tr('Added: {0}', got.length),
    );
  }

  /// The two ways of a QR code, where there is no sidebar.
  Widget qr() {
    Widget one(IconData glyph, String name, VoidCallback tap) => Expanded(
      child: FilledButton.tonalIcon(
        onPressed: tap,
        style: const ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(0, 42)),
          padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
        ),
        icon: Icon(glyph, size: 18),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(context.tr(name))),
      ),
    );
    return Row(
      children: [
        one(I.qrCode, 'Share with QR code', handOver),
        gap,
        one(I.scanQrCode, 'Scan QR code', scan),
      ],
    );
  }

  Future<void> courtside() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => Sideline(lib)),
    );
    if (mounted) setState(() {});
  }

  /// One tap: the court opens at once, and the name can wait.
  Future<void> begin({bool guided = false}) async {
    final names = {for (final p in lib.plays) p.name};
    final plain = context.tr(guided ? 'My first play' : 'Untitled');
    var name = plain;
    for (int n = 2; names.contains(name); n++) {
      name = '$plain $n';
    }
    // It belongs to the folder that is open.
    final p = Play(name, look: lib.look.copy())..folder = guided ? '' : folder;
    try {
      lib.add(p);
    } catch (_) {
      context.message('Could not save. Check available storage.');
      return;
    }
    section = 'All plays';
    if (guided) folder = '';
    tagged.clear();
    picked = null;
    search.clear();
    await open(p, guided: guided);
    // Opened and left without a single mark: nothing worth keeping.
    final left = lib.twin(p);
    if (left == null || left.name != name || !left.blank || !mounted) return;
    lib.delete(left);
    setState(() {});
  }

  Future<void> import() async {
    try {
      final text = await lib.pick();
      if (mounted && text != null) await receive(text);
    } catch (e) {
      if (mounted) context.message('This is not a Playmaker file.');
    }
  }

  /// The folder that is open, or empty, and the tags everything must have.
  String folder = '';
  final tagged = <String>{};

  /// The plays being selected, or null when that is not going on.
  Set<Play>? picked;
  void pick(Play p) => setState(() {
    final set = picked ??= {};
    if (!set.remove(p)) set.add(p);
  });

  Future<void> fileMany(List<Play> list) async {
    final changed = await fileAway(context, lib, list, TagRow.used(lib.plays));
    if (mounted && changed) setState(() => picked = null);
  }

  Future<void> fill() async {
    final changed = await fillFolder(context, lib, folder);
    if (mounted && changed) setState(gather);
  }

  void openFolder(String name) {
    enter('All plays');
    setState(() {
      folder = name;
      gather();
    });
  }

  /// The moves, movements and practices in the open folder.
  List<Item> works = const [];
  Sources? _from;
  Sources get from => _from ??= Sources(lib, context.tr);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The names of the ready-made moves follow the language.
    _from = null;
  }

  void gather() => works = folder.isEmpty
      ? const []
      : [
          for (final m in lib.moves.read())
            if (m.folder == folder) m,
          for (final r in lib.movements.read())
            if (r.folder == folder) r,
          for (final p in lib.plans.read())
            if (p.folder == folder) p,
        ];

  /// Ends a selection, if there is one.
  bool unpick() {
    if (_unpick case final end?) {
      end();
      return true;
    }
    if (picked == null) return false;
    setState(() => picked = null);
    return true;
  }

  Future<void> addFolder() async {
    final name = await newFolder(context, lib);
    if (name != null && mounted) openFolder(name);
  }

  Future<void> option(Play p, String value) async {
    switch (value) {
      case 'Edit play':
        final r = await details(context, play: p, library: lib);
        if (r == null) return;
        p.name = r.name;
        p.description = r.notes;
        p.look = r.look;
        store(p);
      case 'Duplicate':
        final copy = Play.parse(p.toJson())
          ..name = '${p.name} ${context.tr('copy')}';
        lib.add(copy);
        if (lib.castOf(p) case final cast?) lib.cast(copy, cast);
        setState(() {});
      case 'Delete':
        _discard(context, lib, [() => lib.discard(p)]);
        setState(() {});
      case 'Who plays?':
        await castPlayers(context, lib, p);
      case 'Take out of this folder':
        setState(() => takeOut(context, lib, p));
      case 'Folder and tags':
        await fileMany([p]);
      case 'Share':
        await share(context, lib, p);
      case 'Print':
        await printPlays(context, lib, [p], p.name);
      case 'Play animation':
        showMovie(context, p, lib);
      case 'Present':
        showMovie(context, p, lib, staged: true);
    }
  }

  Future<void> prefer() async {
    final look = await defaults(context, lib);
    if (look == null || !mounted) return;
    try {
      lib.prefer(look);
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  Future<void> chooseLanguage() async {
    final value = await Navigator.push<Language>(
      context,
      MaterialPageRoute(
        builder: (c) => Scaffold(
          appBar: AppBar(title: Text(c.tr('Language'))),
          body: SafeArea(
            child: ListView(
              children: [
                for (final option in Language.values)
                  ListTile(
                    title: Text(option.label, locale: option.locale),
                    selected: option == lib.language,
                    trailing: option == lib.language
                        ? const Icon(I.check)
                        : null,
                    onTap: () => Navigator.pop(c, option),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || value == null || value == lib.language) return;
    try {
      widget.onLanguage(value);
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
  }

  void toggleHints() {
    try {
      lib.givesHints = !lib.givesHints;
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
    setState(() {});
  }

  void toggleUpdates() {
    try {
      lib.checksUpdates = !lib.checksUpdates;
    } catch (_) {
      context.message('Could not save. Check available storage.');
    }
    setState(() => release = null);
    look();
  }

  Future<void> about() => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: heading(c.tr('About'), 20, 3),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(appName),
          quiet(c, version),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => browse('${Release.home}releases'),
            child: Text(c.tr('All versions')),
          ),
          gap,
          Text(c.tr('Made by')),
          const SelectableText('João Gabriel Bexiga Gomes'),
          gap,
          const SelectableText('GitHub: JoaoGabrielGomes14'),
          gap,
          Text(c.tr('Movement data')),
          const SelectableText(
            'mocap.cs.cmu.edu\nCreated with funding from NSF EIA-0196217',
          ),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => showLicensePage(
              context: c,
              applicationName: appName,
              applicationVersion: version,
            ),
            child: Text(c.tr('Licences')),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: Text(c.tr('Done')),
        ),
      ],
    ),
  );

  /// As a printed playbook is looked through.
  List<Play> ordered(Iterable<Play> plays) =>
      [...plays]..sort((a, b) => a.name.compareTo(b.name));

  /// Turns this device into one for a player, or back into a coach's.
  Future<void> playerMode(bool on) async {
    if (!await confirm(
          context,
          on ? 'Turn on player mode?' : 'Leave player mode?',
          on
              ? context.told(
                  'For a player’s phone: plays and moves to watch, and quizzes about your plays. Nothing can be changed. To leave it, choose “[Leave player mode]” under “[Options]”.',
                )
              : 'You can change plays and moves again.',
          act: on ? 'Turn on' : 'Leave',
          grave: false,
        ) ||
        !mounted)
      return;
    unpick();
    try {
      lib.player = on;
    } catch (_) {
      return context.message('Could not save. Check available storage.');
    }
    enter('All plays');
  }

  Future<void> forgetQuiz() async {
    if (!await confirm(
          context,
          'Start the quizzes over?',
          'What you know so far is forgotten. The plays stay.',
          act: 'Start over',
        ) ||
        !mounted)
      return;
    lib.forgetScores();
    lib.changes.value++;
  }

  /// What a player needs of the options.
  Widget few() => choiceMenu(
    'Options',
    I.settings,
    {
      'System theme': I.monitor,
      'Light': I.sun,
      'Dark': I.moon,
      'Language': I.languages,
      'Start the quizzes over': I.rotateCcw,
      'About': I.info,
      'Leave player mode': I.user,
    },
    (v) => switch (v) {
      'Language' => chooseLanguage(),
      'About' => about(),
      'Start the quizzes over' => forgetQuiz(),
      'Leave player mode' => playerMode(false),
      _ => widget.theme(['System theme', 'Light', 'Dark'].indexOf(v)),
    },
    current: ['System theme', 'Light', 'Dark'][lib.theme],
  );

  Widget settings({Widget? child}) => choiceMenu(
    'Options',
    I.settings,
    {
      if (lib.plays.isNotEmpty) ...{
        'Share all plays': I.share2,
        'Print all plays': I.printer,
      },
      'System theme': I.monitor,
      'Light': I.sun,
      'Dark': I.moon,
      'Defaults for new plays': I.slidersHorizontal,
      'Language': I.languages,
      'Player mode': I.user,
      'Backup': I.shield,
      // The sidebar has a place of its own for it.
      if (child == null) ...{'Teams': I.shirt, 'Trash': I.trash2},
      'Tell me about new versions': lib.checksUpdates ? I.check : null,
      'Hints while drawing': lib.givesHints ? I.check : null,
      'How it works': I.circleQuestionMark,
      if (Reports.all?.read().isNotEmpty ?? false)
        'Error reports': I.triangleAlert,
      'About': I.info,
    },
    (v) => v == 'Error reports'
        ? Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ReportsPage(lib, Reports.all!)),
          )
        : v == 'Hints while drawing'
        ? toggleHints()
        : v == 'Tell me about new versions'
        ? toggleUpdates()
        : v == 'Backup'
        ? backups(context, lib, import).then((_) => remind())
        : v == 'Player mode'
        ? playerMode(true)
        : v == 'Trash' || v == 'Teams'
        ? enter(v)
        : v == 'Language'
        ? chooseLanguage()
        : v == 'About'
        ? about()
        : v == 'Share all plays'
        ? sharePlays(context, lib, lib.plays)
        : v == 'Print all plays'
        ? printPlays(context, lib, ordered(lib.plays), context.tr('Playbook'))
        : v == 'Defaults for new plays'
        ? prefer()
        : v == 'How it works'
        ? Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => HelpPage(() => begin(guided: true)),
            ),
          )
        : widget.theme(['System theme', 'Light', 'Dark'].indexOf(v)),
    current: ['System theme', 'Light', 'Dark'][lib.theme],
    child: child,
  );
  Widget tile(Play p, List<String> terms) {
    final c = context;
    // Why it is here, when the search found it in its notes.
    final note = p.found(terms);
    final art = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: diagram(
        Board(p, TransitionPlan(p.slides.first), preview: true, dark: c.dark),
      ),
    );
    final info = Row(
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
                note ??
                    [
                      c.language.count(p.slides.length, slides: true),
                      if (p.options.isNotEmpty)
                        c.tr('Options: {0}', p.options.length),
                      if (p.folder.isNotEmpty && folder.isEmpty)
                        p.folder
                      else
                        c.tr(p.full ? 'Full court' : 'Half court'),
                      ...p.tags,
                    ].join('  ·  '),
              ),
              if (list && p.description.isNotEmpty) quiet(c, p.description),
            ],
          ),
        ),
        star(p),
        choiceMenu('Play options', I.ellipsis, {
          'Play animation': I.play,
          'Present': I.maximize,
          'Edit play': I.pencil,
          'Who plays?': I.shirt,
          'Folder and tags': I.folder,
          if (folder.isNotEmpty) 'Take out of this folder': I.x,
          'Duplicate': I.copy,
          'Share': I.share2,
          'Print': I.printer,
          'Delete': I.trash2,
        }, (v) => option(p, v)),
      ],
    );
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => picked == null ? open(p) : pick(p),
        // The way to select several that every phone knows.
        onLongPress: () => pick(p),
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

  /// The way to the coaching plays, where a coach looks for more plays.
  Widget more() {
    final c = context;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => enter('Coaching plays'),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!list) ...[
                    Icon(I.sparkles, size: 26, color: c.colors.primary),
                    gap,
                  ],
                  Text(
                    c.tr('Ten coaching plays'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    c.tr('Man, zone, press and inbounds. Watch and add them.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: c.colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget star(Play p) => icon(I.star, p.star ? 'Unstar' : 'Star', () {
    p.star = !p.star;
    store(p);
  }, color: p.star ? warm(context) : null);
  Widget entry(
    IconData glyph,
    String label, {
    bool on = false,
    // A name the coach gave is never translated.
    bool own = false,
    VoidCallback? tap,
  }) {
    final color = on ? context.colors.primary : context.colors.onSurfaceVariant;
    final row = Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          Icon(glyph, size: 17, color: color),
          const SizedBox(width: 11),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                own ? label : context.tr(label),
                style: TextStyle(
                  color: color,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (tap == null) return row;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: on ? context.colors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: tap,
          child: row,
        ),
      ),
    );
  }

  Widget sidebar() {
    final c = context;
    final slides = lib.plays.fold(0, (n, p) => n + p.slides.length);
    return Container(
      width: 226,
      color: c.colors.surfaceContainer,
      // It scrolls where the window is too low for all of it.
      child: LayoutBuilder(
        builder: (_, box) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, box.maxHeight - 28),
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 2, 8, 18),
                    child: FittedBox(fit: BoxFit.scaleDown, child: brand(c)),
                  ),
                  for (final e in {
                    'All plays': I.bookOpen,
                    'Starred': I.star,
                    'Half court': I.panelTop,
                    'Full court': I.columns2,
                  }.entries) ...[
                    if (e.key == 'Half court')
                      const Divider(height: 15, indent: 10, endIndent: 10),
                    entry(
                      e.value,
                      e.key,
                      on: section == e.key && folder.isEmpty,
                      tap: () => enter(e.key),
                    ),
                  ],
                  entry(
                    I.sparkles,
                    'Coaching plays',
                    on: coaching,
                    tap: () => enter('Coaching plays'),
                  ),
                  const Divider(height: 15, indent: 10, endIndent: 10),
                  for (final f in lib.folders)
                    entry(
                      I.folder,
                      f,
                      own: true,
                      on: folder == f,
                      tap: () => openFolder(f),
                    ),
                  entry(I.folderPlus, 'New folder', tap: addFolder),
                  const Divider(height: 15, indent: 10, endIndent: 10),
                  entry(
                    I.footprints,
                    'Footwork',
                    on: moves,
                    tap: () => enter('Footwork'),
                  ),
                  entry(
                    I.hand,
                    'Ball Handling',
                    on: ballwork,
                    tap: () => enter('Ball Handling'),
                  ),
                  entry(
                    I.clipboardList,
                    'Practice',
                    on: planning,
                    tap: () => enter('Practice'),
                  ),
                  entry(I.clipboardEdit, 'Courtside', tap: courtside),
                  entry(
                    I.shirt,
                    'Teams',
                    on: rostering,
                    tap: () => enter('Teams'),
                  ),
                  const Divider(height: 15, indent: 10, endIndent: 10),
                  entry(I.qrCode, 'Share with QR code', tap: handOver),
                  entry(I.scanQrCode, 'Scan QR code', tap: scan),
                  const Divider(height: 15, indent: 10, endIndent: 10),
                  entry(
                    I.trash2,
                    'Trash',
                    on: binned,
                    tap: () => enter('Trash'),
                  ),
                  const Spacer(),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                    decoration: BoxDecoration(
                      color: Theme.of(c).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.colors.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.tr('Saved on this device'),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        quiet(
                          c,
                          '${c.language.count(lib.plays.length)}, ${c.language.count(slides, slides: true)}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  settings(child: entry(I.settings, 'Options')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final rail = c.room >= 950,
        phone = c.compact,
        query = search.text.toLowerCase(),
        terms = Filed.terms(query);
    final data =
        lib.plays
            .where(
              (p) =>
                  (section == 'All plays' ||
                      section == 'Starred' && p.star ||
                      section == (p.full ? 'Full court' : 'Half court')) &&
                  (folder.isEmpty || p.folder == folder) &&
                  TagRow.passes(p, tagged) &&
                  p.matches(terms),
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
    // What went away meanwhile cannot stay selected.
    picked?.retainAll(data.toSet());
    final inside = <Filed>[
      for (final p in lib.plays)
        if (folder.isEmpty || p.folder == folder) p,
      if (folder.isNotEmpty) ...works,
    ];
    // Selecting several is about plays.
    final others = [
      if (folder.isNotEmpty && picked == null)
        for (final w in works)
          if (TagRow.passes(w, tagged) && w.matches(terms)) w,
    ];
    if (sort == 'Name') others.sort((a, b) => a.name.compareTo(b.name));
    final labels = inside.any((p) => p.tags.isNotEmpty) || tagged.isNotEmpty;
    // Until the coach has them all, the last card leads to the coaching plays.
    final offer =
        section == 'All plays' &&
        folder.isEmpty &&
        tagged.isEmpty &&
        picked == null &&
        query.isEmpty &&
        lib.plays.where((p) => p.id.startsWith('clinic-')).length <
            Coaching.files.length;
    final tall = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 42)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    OutlineInputBorder rim(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    final add = FilledButton.icon(
      onPressed: create,
      style: tall,
      icon: const Icon(I.plus, size: 18),
      label: Text(
        c.tr(
          planning
              ? 'New practice'
              : ballwork
              ? 'New movement'
              : moves
              ? 'New move'
              : rostering
              ? 'New team'
              : 'New play',
        ),
      ),
    );
    final load = OutlinedButton.icon(
      onPressed: import,
      style: tall,
      icon: const Icon(I.folderOpen, size: 17),
      label: Text(c.tr('Import')),
    );
    final field = TextField(
      controller: search,
      focusNode: focus,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: c.tr(
          lib.player
              ? 'Search'
              : planning
              ? 'Search practices'
              : ballwork
              ? 'Search movements'
              : moves
              ? 'Search moves'
              : rostering
              ? 'Search teams'
              : binned
              ? 'Search the trash'
              : 'Search plays',
        ),
        hintStyle: TextStyle(color: c.colors.onSurfaceVariant),
        constraints: BoxConstraints(
          minHeight: 22 + 20 * c.letters,
          maxHeight: 22 + 20 * c.letters,
        ),
        contentPadding: EdgeInsets.zero,
        enabledBorder: rim(c.colors.outlineVariant),
        focusedBorder: rim(c.colors.primary, 2),
        prefixIcon: const Icon(I.search, size: 18),
        suffixIcon: query.isEmpty
            ? rail && !c.touch
                  ? Padding(
                      padding: const EdgeInsets.only(right: 13),
                      child: Center(widthFactor: 1, child: quiet(c, 'Ctrl F')),
                    )
                  : null
            : icon(I.x, 'Clear', () => setState(search.clear)),
      ),
    );
    if (lib.player) {
      return Locker(
        lib,
        query: query,
        field: field,
        menu: few(),
        open: import,
        scan: scan,
        key: ValueKey(lib.changes.value),
      );
    }
    // Without a sidebar, this is the way between the sections.
    final part = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: steps(
        c,
        const ['Plays', 'Footwork', 'Ball Handling', 'Practice'],
        moves || ballwork || planning || binned || rostering
            ? section
            : 'Plays',
        (v) => enter(v == 'Plays' ? 'All plays' : v),
        pad: phone ? 8 : 11,
      ),
    );
    // The name of what is shown. Without a sidebar it also opens the rest.
    final Widget place = rail
        ? heading(folder.isEmpty ? c.tr(section) : folder, 26)
        : PopupMenuButton<String>(
            // A folder comes with a slash before its name, which no section has.
            onSelected: (v) => v == '/'
                ? addFolder()
                : v.startsWith('/')
                ? openFolder(v.substring(1))
                : enter(v),
            itemBuilder: (_) => [
              for (final t in [
                'All plays',
                'Starred',
                'Half court',
                'Full court',
                'Coaching plays',
                'Teams',
                'Trash',
              ])
                PopupMenuItem(value: t, child: Text(c.tr(t))),
              const PopupMenuDivider(),
              for (final f in lib.folders)
                PopupMenuItem(
                  value: '/$f',
                  child: Row(
                    children: [
                      const Icon(I.folder, size: 17),
                      gap,
                      Flexible(child: Text(f, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: '/',
                child: Row(
                  children: [
                    const Icon(I.folderPlus, size: 17),
                    gap,
                    Flexible(child: Text(c.tr('New folder'))),
                  ],
                ),
              ),
            ],
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!rail && !phone) ...[Flexible(child: part), gap, gap],
                  // The switch gets what this name leaves.
                  if (!rail && !phone)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: heading(
                        folder.isEmpty ? c.tr(section) : folder,
                        20,
                      ),
                    )
                  else
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: heading(
                          folder.isEmpty ? c.tr(section) : folder,
                          20,
                        ),
                      ),
                    ),
                  const Icon(I.chevronDown, size: 17),
                ],
              ),
            ),
          );
    final low = MediaQuery.sizeOf(c).height < 480;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): unpick,
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): create,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            focus.requestFocus,
      },
      // Back leads to all the plays first, and only from there out of the app.
      child: PopScope(
        canPop: section == 'All plays' && folder.isEmpty && picked == null,
        onPopInvokedWithResult: (left, _) {
          if (!left && !unpick()) enter('All plays');
        },
        // Whatever is closed or goes away, the shortcuts still reach the page.
        child: FocusScope(
          autofocus: true,
          child: Scaffold(
            body: SafeArea(
              child: Row(
                children: [
                  if (rail) ...[sidebar(), const VerticalDivider(width: 1)],
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        phone ? 14 : 24,
                        phone ? 10 : 14,
                        phone ? 14 : 24,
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
                                        maxWidth: 680,
                                      ),
                                      child: field,
                                    ),
                                  ),
                                )
                              else
                                const SizedBox.shrink(),

                              if (!rail) ...[
                                if (!phone)
                                  icon(I.clipboardEdit, 'Courtside', courtside),
                                settings(),
                              ],
                              // A phone on its side has no height to spare.
                              if (!rail && !phone && low) ...[
                                icon(I.qrCode, 'Share with QR code', handOver),
                                icon(I.scanQrCode, 'Scan QR code', scan),
                              ],
                              if (!phone) ...[gap, load],
                              gap,
                              // Long words in large letters give way.
                              if (phone &&
                                  c.letters > 1.2 &&
                                  MediaQuery.sizeOf(c).width < 650)
                                Flexible(
                                  flex: 2,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: add,
                                  ),
                                )
                              else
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
                          if (!rail &&
                              (phone || !low) &&
                              picked == null &&
                              !planning &&
                              !rostering &&
                              !binned &&
                              !coaching) ...[
                            SizedBox(height: phone ? 8 : 12),
                            qr(),
                          ],
                          SizedBox(height: phone ? 8 : 20),
                          if (phone)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: part,
                                    ),
                                  ),
                                  gap,
                                  IconButton.filledTonal(
                                    tooltip: c.tr('Courtside'),
                                    onPressed: courtside,
                                    icon: const Icon(I.clipboardEdit, size: 20),
                                  ),
                                ],
                              ),
                            ),
                          if (planning)
                            Expanded(
                              child: Plans(
                                lib,
                                query: query,
                                title: rail
                                    ? heading(c.tr(section), 26)
                                    : phone
                                    ? null
                                    : part,
                                key: sessions,
                              ),
                            )
                          else if (ballwork)
                            Expanded(
                              child: Handling(
                                lib,
                                query: query,
                                title: rail
                                    ? heading(c.tr(section), 26)
                                    : phone
                                    ? null
                                    : part,
                                key: handling,
                              ),
                            )
                          else if (moves)
                            Expanded(
                              child: Footwork(
                                lib,
                                query: query,
                                title: rail
                                    ? heading(c.tr(section), 26)
                                    : phone
                                    ? null
                                    : part,
                                key: footwork,
                              ),
                            )
                          else if (rostering)
                            Expanded(
                              child: Teams(
                                lib,
                                query: query,
                                title: place,
                                key: squads,
                              ),
                            )
                          else if (binned)
                            Expanded(
                              child: TrashShelf(
                                lib,
                                query: query,
                                title: place,
                              ),
                            )
                          else if (coaching)
                            Expanded(
                              child: CoachingShelf(
                                lib,
                                query: query,
                                title: Align(
                                  alignment: Alignment.centerLeft,
                                  child: place,
                                ),
                                open: open,
                              ),
                            )
                          else ...[
                            if (reminding)
                              NoteLine(
                                I.shield,
                                switch (lib.backedUp) {
                                  null => c.tr(
                                    'Your plays have no backup yet.',
                                  ),
                                  final last => c.tr(
                                    'Last backup: {0}',
                                    _day(c, last),
                                  ),
                                },
                                'Back up',
                                () async {
                                  await _backUp(c, lib);
                                  remind();
                                },
                                () {
                                  try {
                                    lib.remindLater();
                                  } catch (_) {
                                    // It only comes back sooner.
                                  }
                                  remind();
                                },
                              )
                            else if (release case final r?)
                              NoteLine(
                                I.sparkles,
                                c.tr('Playmaker {0} is here.', r.version),
                                'See what is new',
                                () async {
                                  if (!await browse(r.page) && mounted)
                                    context.message(r.page);
                                },
                                () {
                                  try {
                                    lib.skipUpdate(r);
                                  } catch (_) {
                                    // It only comes back.
                                  }
                                  setState(() => release = null);
                                },
                              ),
                            if (picked case final some?)
                              SelectBar(
                                count: some.length,
                                all: data.length,
                                close: () => setState(() => picked = null),
                                every: () => setState(
                                  () => some.length == data.length
                                      ? some.clear()
                                      : some.addAll(data),
                                ),
                                file: () => fileMany(
                                  data.where(some.contains).toList(),
                                ),
                                print: () => printPlays(
                                  context,
                                  lib,
                                  data.where(some.contains).toList(),
                                  context.tr('Playbook'),
                                ),
                                share: () => sharePlays(
                                  context,
                                  lib,
                                  data.where(some.contains).toList(),
                                ),
                                delete: () {
                                  _discard(context, lib, [
                                    for (final p in data.where(some.contains))
                                      () => lib.discard(p),
                                  ]);
                                  setState(() => picked = null);
                                },
                              )
                            else
                              Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Flexible(child: place),
                                        gap,
                                        quiet(
                                          c,
                                          '${data.length + others.length}',
                                        ),
                                        if (folder.isNotEmpty)
                                          folderMenu(
                                            c,
                                            lib,
                                            folder,
                                            (name) => setState(() {
                                              folder = name ?? '';
                                              gather();
                                            }),
                                          ),
                                        if (folder.isNotEmpty &&
                                            inside.isNotEmpty &&
                                            !phone) ...[
                                          gap,
                                          Flexible(child: FillButton(fill)),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (data.length > 1)
                                    icon(
                                      I.listChecks,
                                      'Select several',
                                      () => setState(() => picked = {}),
                                    ),
                                  choiceMenu(
                                    'Sort plays',
                                    I.arrowDownWideNarrow,
                                    {
                                      'Last edited': I.clock,
                                      'Name': I.letterText,
                                      'Most slides': I.layers,
                                    },
                                    (v) => setState(() => sort = v),
                                    current: sort,
                                    child: Container(
                                      height: 40,
                                      constraints: const BoxConstraints(
                                        minWidth: 40,
                                      ),
                                      child: Row(
                                        children: [
                                          gap,
                                          Icon(
                                            I.arrowDownWideNarrow,
                                            size: 17,
                                            color: c.colors.onSurfaceVariant,
                                          ),
                                          if (!phone) ...[
                                            gap,
                                            Text(
                                              c.tr(sort),
                                              style: TextStyle(
                                                color:
                                                    c.colors.onSurfaceVariant,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                          gap,
                                        ],
                                      ),
                                    ),
                                  ),
                                  for (final (glyph, label, on) in [
                                    (I.layoutGrid, 'Grid view', !list),
                                    (I.list, 'List view', list),
                                  ])
                                    IconButton(
                                      tooltip: c.tr(label),
                                      isSelected: on,
                                      style: IconButton.styleFrom(
                                        backgroundColor: on
                                            ? c.colors.primaryContainer
                                            : null,
                                        foregroundColor: on
                                            ? c.colors.primary
                                            : c.colors.onSurfaceVariant,
                                      ),
                                      onPressed: () => setState(
                                        () => list = label == 'List view',
                                      ),
                                      icon: Icon(glyph, size: 18),
                                    ),
                                ],
                              ),
                            if (phone &&
                                folder.isNotEmpty &&
                                inside.isNotEmpty &&
                                picked == null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: FillButton(fill),
                                ),
                              ),
                            if (labels)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: TagRow(
                                      inside,
                                      tagged,
                                      () => setState(() {}),
                                    ),
                                  ),
                                ),
                              ),
                            gap,
                            Expanded(
                              child: folder.isNotEmpty && inside.isEmpty
                                  ? EmptyFolder(fill)
                                  : data.isEmpty && others.isEmpty
                                  ? Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            query.isNotEmpty
                                                ? I.search
                                                : I.bookOpen,
                                            size: 30,
                                            color: c.colors.outline,
                                          ),
                                          gap,
                                          heading(
                                            query.isNotEmpty
                                                ? c.tr('No matching plays')
                                                : c.tr('No plays here yet'),
                                            19,
                                          ),
                                          const SizedBox(height: 4),
                                          quiet(
                                            c,
                                            query.isNotEmpty
                                                ? c.tr('Try another name')
                                                : c.tr('New play starts one'),
                                          ),
                                          if (query.isEmpty) ...[
                                            const SizedBox(height: 14),
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  enter('Coaching plays'),
                                              icon: const Icon(
                                                I.sparkles,
                                                size: 16,
                                              ),
                                              label: Text(
                                                c.tr('See the coaching plays'),
                                              ),
                                            ),
                                          ],
                                        ],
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
                                            ? 60 + 40 * c.letters
                                            : ((box.maxWidth -
                                                                  (count - 1) *
                                                                      16) /
                                                              count *
                                                              .63 +
                                                          76)
                                                      .clamp(230, 355) +
                                                  40 * (c.letters - 1);
                                        final cells =
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                              crossAxisCount: count,
                                              mainAxisExtent: height,
                                              mainAxisSpacing: 8,
                                              crossAxisSpacing: 16,
                                            );
                                        if (others.isNotEmpty)
                                          return CustomScrollView(
                                            slivers: [
                                              for (final (name, cards) in [
                                                (
                                                  'Plays',
                                                  [
                                                    for (final p in data)
                                                      tile(p, terms),
                                                  ],
                                                ),
                                                for (final name
                                                    in _foldered.skip(1))
                                                  (
                                                    name,
                                                    [
                                                      for (final w in others)
                                                        if (name ==
                                                            switch (w) {
                                                              Exercise() =>
                                                                'Footwork',
                                                              Plan() =>
                                                                'Practice',
                                                              _ =>
                                                                'Ball Handling',
                                                            })
                                                          FolderCard(
                                                            lib,
                                                            w,
                                                            from: from,
                                                            list: list,
                                                            changed: () {
                                                              if (mounted)
                                                                setState(
                                                                  gather,
                                                                );
                                                            },
                                                            key: ValueKey(w.id),
                                                          ),
                                                    ],
                                                  ),
                                              ])
                                                if (cards.isNotEmpty) ...[
                                                  SliverToBoxAdapter(
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.fromLTRB(
                                                            6,
                                                            6,
                                                            6,
                                                            8,
                                                          ),
                                                      child: label(name),
                                                    ),
                                                  ),
                                                  SliverGrid(
                                                    gridDelegate: cells,
                                                    delegate:
                                                        SliverChildListDelegate(
                                                          cards,
                                                        ),
                                                  ),
                                                ],
                                              const SliverToBoxAdapter(
                                                child: SizedBox(height: 24),
                                              ),
                                            ],
                                          );
                                        return GridView.builder(
                                          padding: const EdgeInsets.only(
                                            bottom: 24,
                                          ),
                                          gridDelegate: cells,
                                          itemCount:
                                              data.length + (offer ? 1 : 0),
                                          itemBuilder: (_, i) => i < data.length
                                              ? _Picked(
                                                  picked?.contains(data[i]),
                                                  tile(data[i], terms),
                                                )
                                              : more(),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
