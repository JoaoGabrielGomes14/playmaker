part of 'main.dart';

/// What the coach prints on, kept for the next time.
class _Printer {
  final Paper paper;
  final bool mono;
  const _Printer(this.paper, this.mono);
  static _Printer read(Library lib) {
    try {
      final j = jsonDecode(lib.file('printer').readAsStringSync()) as Map;
      return _Printer(Paper.values.byName(j['paper']), j['mono'] == true);
    } catch (_) {
      final here = WidgetsBinding.instance.platformDispatcher.locale;
      return _Printer(Paper.of(here.countryCode), false);
    }
  }

  void write(Library lib) {
    try {
      lib.write('printer', jsonEncode({'paper': paper.name, 'mono': mono}));
    } on FileSystemException {
      // It is only asked again.
    }
  }
}

Future<void> printPlays(
  BuildContext c,
  Library lib,
  List<Play> plays,
  String title,
) => Navigator.push(
  c,
  MaterialPageRoute(builder: (_) => PrintPage(lib, title, plays: plays)),
);

Future<void> printPlan(BuildContext c, Library lib, Plan plan) =>
    Navigator.push(
      c,
      MaterialPageRoute(builder: (_) => PrintPage(lib, plan.name, plan: plan)),
    );

/// The pages as they will be on paper, and how to print them.
class PrintPage extends StatefulWidget {
  final Library library;
  final String title;
  final List<Play> plays;
  final Plan? plan;
  const PrintPage(
    this.library,
    this.title, {
    this.plays = const [],
    this.plan,
    super.key,
  });
  @override
  State<PrintPage> createState() => _PrintPage();
}

class _PrintPage extends State<PrintPage> {
  Library get lib => widget.library;
  late var printer = _Printer.read(lib);
  late final from = widget.plan == null ? null : Sources(lib, context.tr);
  bool small = false, along = false;

  /// The names of the players are only printed when asked for.
  bool names = false;
  Play shown(Play p) => names ? p : p.unnamed;
  late final List<Play> plays = widget.plan == null
      ? widget.plays
      : [for (final a in widget.plan!.activities) ?picture(a)];
  late Press press;
  double? done;
  bool stop = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    lay();
  }

  Play? picture(Activity a) => switch (from?.of(a)) {
    final Play p => shown(p),
    _ => null,
  };

  void lay() {
    press = Press(printer.paper, context.tr, mono: printer.mono);
    if (widget.plan case final plan?) {
      press.practice(plan, from!.name, picture, plays: along);
    } else if (small) {
      press.cards([...widget.plays.map(shown)], widget.title);
    } else {
      press.book(
        [...widget.plays.map(shown)],
        widget.title,
        context.language.count(widget.plays.length),
      );
    }
  }

  void choose({Paper? paper, bool? mono}) => setState(() {
    printer = _Printer(paper ?? printer.paper, mono ?? printer.mono)
      ..write(lib);
    lay();
  });

  /// Makes the file, and gives null when it was stopped or failed.
  Future<File?> make() async {
    setState(() {
      done = 0;
      stop = false;
    });
    File? file;
    try {
      final folder = await Directory.systemTemp.createTemp('playmaker-print');
      file = File('${folder.path}/${Library.fileName(widget.title)}.pdf');
      final whole = await Pdf.write(
        file,
        press.sheets,
        printer.paper,
        title: widget.title,
        mono: printer.mono,
        progress: (v) {
          if (mounted) setState(() => done = v);
          return mounted && !stop;
        },
      );
      if (!whole) {
        folder.deleteSync(recursive: true);
        file = null;
      }
    } catch (_) {
      file = null;
      if (mounted) context.message('Could not save. Check available storage.');
    }
    if (mounted) setState(() => done = null);
    return mounted ? file : null;
  }

  Future<void> save() async {
    String? path;
    try {
      if (!Platform.isAndroid) {
        path = await lib.savePath(widget.title, 'pdf');
        if (path == null || !mounted) return;
      }
      final file = await make();
      if (file == null) return;
      await lib.deliver(file, widget.title, path, 'pdf');
      if (mounted && path != null) context.message('Saved.');
    } catch (_) {
      if (mounted) context.message('Could not save. Check available storage.');
    }
  }

  Future<void> send() async {
    final file = await make();
    if (file == null) return;
    if (!await openPrinter(file, widget.title, printer.paper) && mounted) {
      context.message(
        'Could not open it. Save the PDF and print it from there.',
      );
    }
  }

  Widget options(BuildContext c) {
    Widget pick(List<String> all, String now, ValueChanged<String> set) =>
        FittedBox(fit: BoxFit.scaleDown, child: steps(c, all, now, set));
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if (widget.plan == null)
          pick(
            const ['One play per page', 'Small cards'],
            small ? 'Small cards' : 'One play per page',
            (v) => setState(() {
              small = v == 'Small cards';
              lay();
            }),
          ),
        pick(
          [for (final p in Paper.values) p.label],
          printer.paper.label,
          (v) => choose(paper: Paper.values.firstWhere((p) => p.label == v)),
        ),
        pick(
          const ['In color', 'Black and white'],
          printer.mono ? 'Black and white' : 'In color',
          (v) => choose(mono: v == 'Black and white'),
        ),
        if (plays.any((p) => Names.all.of(p.id).isNotEmpty))
          chip(
            c,
            'With names',
            I.shirt,
            names,
            () => setState(() {
              names = !names;
              lay();
            }),
          ),
        if (widget.plan case final plan?
            when plan.activities.any((a) => picture(a) != null))
          chip(
            c,
            'Add its plays',
            I.bookOpen,
            along,
            () => setState(() {
              along = !along;
              lay();
            }),
          ),
      ],
    );
  }

  static const tight = ButtonStyle(
    padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
  );
  Widget buttons(BuildContext c) => done == null
      ? Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: save,
                style: tight,
                icon: Icon(Platform.isAndroid ? I.share2 : I.save, size: 17),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    c.tr(Platform.isAndroid ? 'Share PDF' : 'Save PDF'),
                  ),
                ),
              ),
            ),
            gap,
            Expanded(
              child: FilledButton.icon(
                onPressed: send,
                style: tight,
                icon: const Icon(I.printer, size: 17),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(c.tr('Print')),
                ),
              ),
            ),
          ],
        )
      : Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(value: done, minHeight: 8),
              ),
            ),
            gap,
            TextButton(
              onPressed: () => stop = true,
              child: Text(c.tr('Cancel')),
            ),
          ],
        );

  Widget pages(BuildContext c) => ColoredBox(
    color: c.colors.surfaceContainerHigh,
    child: ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
      itemCount: press.sheets.length,
      itemBuilder: (_, i) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: AspectRatio(
              aspectRatio: press.size.aspectRatio,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: white,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _SheetPainter(press.sheets[i], press.size),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          Navigator.pop(context),
      const SingleActivator(LogicalKeyboardKey.keyP, control: true): () {
        if (done == null) send();
      },
    },
    child: FocusScope(
      autofocus: true,
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (c, box) {
              final head = Row(
                children: [
                  icon(I.arrowLeft, 'Back', () => Navigator.pop(c)),
                  Expanded(child: heading(widget.title, 19)),
                ],
              );
              if (box.maxWidth > 760) {
                return Row(
                  children: [
                    SizedBox(
                      width: 330,
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: head,
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                              child: Align(
                                alignment: Alignment.topLeft,
                                child: options(c),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(18),
                            child: buttons(c),
                          ),
                        ],
                      ),
                    ),
                    Expanded(child: pages(c)),
                  ],
                );
              }
              return Column(
                children: [
                  Padding(padding: const EdgeInsets.all(6), child: head),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: options(c),
                    ),
                  ),
                  Expanded(child: pages(c)),
                  Padding(padding: const EdgeInsets.all(12), child: buttons(c)),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _SheetPainter extends CustomPainter {
  final Sheet sheet;
  final Size page;
  const _SheetPainter(this.sheet, this.page);
  @override
  void paint(Canvas c, Size size) {
    c.clipRect(Offset.zero & size);
    c.scale(size.width / page.width);
    sheet(c);
  }

  @override
  bool shouldRepaint(_SheetPainter old) => old.sheet != sheet;
}

/// Android has a print service of its own. A computer opens the PDF in its
/// reader, which knows all the printers.
Future<bool> openPrinter(File file, String title, Paper paper) async {
  try {
    if (Platform.isAndroid) {
      await files.invokeMethod('print', {
        'path': file.path,
        'name': title,
        'letter': paper == Paper.letter,
      });
      return true;
    }
    if (Platform.isWindows) {
      await Process.start('rundll32', [
        'url.dll,FileProtocolHandler',
        file.path,
      ], mode: ProcessStartMode.detached);
      return true;
    }
    final done = await Process.run('xdg-open', [file.path]);
    return done.exitCode == 0;
  } catch (_) {
    return false;
  }
}
