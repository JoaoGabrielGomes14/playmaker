part of 'main.dart';

/// How many there are of each kind, in any language.
String _tally(BuildContext c, Iterable<Filed> all) => [
  for (final (name, n) in [
    ('Plays', all.whereType<Play>().length),
    ('Footwork', all.whereType<Exercise>().length),
    ('Ball Handling', all.whereType<Routine>().length),
  ])
    if (n > 0) '${c.tr(name)} $n',
].join(' · ');

String _about(BuildContext c, Duration time) => time.inSeconds < 90
    ? c.tr('About {0} s', time.inSeconds)
    : c.tr('About {0} min', (time.inSeconds / 60).round());

/// Said in place of a code for something ready-made.
const _everywhere =
    'This one comes with Playmaker, so it is on the other device already.';

/// Opens the code of these at once.
Future<void> showCode(
  BuildContext c,
  Library lib,
  List<Filed> items, {
  bool everything = false,
}) => Navigator.push(
  c,
  MaterialPageRoute(
    builder: (_) => CodePage(lib, items, everything: everything),
  ),
);

/// What to hand over: everything, one kind, or what the coach chooses.
class HandoffPage extends StatefulWidget {
  final Library library;
  const HandoffPage(this.library, {super.key});
  @override
  State<HandoffPage> createState() => _HandoffPage();
}

class _HandoffPage extends State<HandoffPage> {
  late final all = Parcel.own(widget.library);

  Widget choice(
    IconData glyph,
    String name,
    Iterable<Filed> items, {
    VoidCallback? tap,
    String? info,
  }) {
    final c = context, list = items.toList(), on = list.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: c.colors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: !on
              ? null
              : tap ??
                    () => showCode(
                      c,
                      widget.library,
                      list,
                      everything: list.length == all.length,
                    ),
          child: Opacity(
            opacity: on ? 1 : .45,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(glyph, size: 24, color: c.colors.primary),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.tr(name),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (info != null) ...[
                          const SizedBox(height: 2),
                          quiet(c, info, lines: null),
                        ],
                      ],
                    ),
                  ),
                  gap,
                  if (tap == null)
                    Text(
                      '${list.length}',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: c.colors.onSurfaceVariant,
                      ),
                    )
                  else
                    const Icon(I.chevronRight, size: 18),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(c.tr('Share with QR code'))),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              choice(
                I.layers,
                'Everything',
                all,
                info: all.isEmpty ? null : _tally(c, all),
              ),
              choice(I.bookOpen, 'All plays', all.whereType<Play>()),
              choice(I.footprints, 'All Footwork', all.whereType<Exercise>()),
              choice(I.hand, 'All Ball Handling', all.whereType<Routine>()),
              choice(
                I.listChecks,
                'Choose what to share',
                all,
                tap: () => Navigator.push(
                  c,
                  MaterialPageRoute(
                    builder: (_) => ChoosePage(widget.library, all),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              quiet(
                c,
                c.tr(
                  all.isEmpty
                      ? 'You have nothing of your own yet. Ready-made content is in Playmaker on every device.'
                      : 'Ready-made content is not counted, because it is in Playmaker on every device.',
                ),
                lines: null,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// One list with all three sections, to tick any mix.
class ChoosePage extends StatefulWidget {
  final Library library;
  final List<Filed> all;
  const ChoosePage(this.library, this.all, {super.key});
  @override
  State<ChoosePage> createState() => _ChoosePage();
}

class _ChoosePage extends State<ChoosePage> {
  final chosen = <Filed>{};
  final entry = TextEditingController();
  String folder = '';
  late final Sources from = Sources(widget.library, context.tr);
  @override
  void dispose() {
    entry.dispose();
    super.dispose();
  }

  void toggle(Iterable<Filed> some) => setState(
    () => some.every(chosen.contains)
        ? chosen.removeAll(some)
        : chosen.addAll(some),
  );

  /// Ticks everything in [some], or nothing of it.
  Widget every(List<Filed> some) {
    final n = some.where(chosen.contains).length;
    return Checkbox(
      tristate: true,
      value: n == 0
          ? false
          : n == some.length
          ? true
          : null,
      semanticLabel: context.tr('Select all'),
      onChanged: some.isEmpty ? null : (_) => toggle(some),
    );
  }

  @override
  Widget build(BuildContext c) {
    final terms = Filed.terms(entry.text);
    final shown = [
      for (final w in widget.all)
        if ((folder.isEmpty || w.folder == folder) && w.matches(terms)) w,
    ];
    final folders = Filed.tidy([
      for (final w in widget.all) w.folder,
    ], limit: false)..sort(byName);
    final parts = <(String, List<Filed>)>[
      ('Plays', shown.whereType<Play>().toList()),
      ('Footwork', shown.whereType<Exercise>().toList()),
      ('Ball Handling', shown.whereType<Routine>().toList()),
    ];
    final picks = [
      for (final w in widget.all)
        if (chosen.contains(w)) w,
    ];
    final wide = c.room >= 340;
    return Scaffold(
      appBar: AppBar(title: Text(c.tr('Choose what to share'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: TextField(
                    controller: entry,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(I.search, size: 18),
                      hintText: c.tr('Search'),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: shown.isEmpty ? null : () => toggle(shown),
                          child: Row(
                            children: [
                              ExcludeSemantics(child: every(shown)),
                              Flexible(
                                child: Text(
                                  c.tr('Select all'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (folders.isNotEmpty)
                        Flexible(
                          child: picker(
                            c,
                            'Folder',
                            // A folder may be called like a word of the app.
                            [c.tr('All folders'), ...folders],
                            folder.isEmpty ? c.tr('All folders') : folder,
                            (f) => setState(
                              () => folder = f == c.tr('All folders') ? '' : f,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: shown.isEmpty
                      ? Center(child: quiet(c, c.tr('Nothing found')))
                      : CustomScrollView(
                          slivers: [
                            for (final (name, list) in parts)
                              if (list.isNotEmpty) ...[
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      14,
                                      16,
                                      2,
                                    ),
                                    child: Row(
                                      children: [
                                        every(list),
                                        Flexible(
                                          child: heading(c.tr(name), 17),
                                        ),
                                        gap,
                                        quiet(c, '${list.length}'),
                                      ],
                                    ),
                                  ),
                                ),
                                SliverList.builder(
                                  itemCount: list.length,
                                  itemBuilder: (_, i) {
                                    final w = list[i];
                                    return Material(
                                      type: MaterialType.transparency,
                                      child: CheckboxListTile(
                                        key: ObjectKey(w),
                                        value: chosen.contains(w),
                                        controlAffinity:
                                            ListTileControlAffinity.leading,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                        title: Text(
                                          w.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        subtitle: w.folder.isEmpty
                                            ? null
                                            : quiet(c, w.folder),
                                        secondary: wide
                                            ? ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                child: SizedBox(
                                                  width: 76,
                                                  height: 46,
                                                  child: ExcludeSemantics(
                                                    child: _small(c, w, from),
                                                  ),
                                                ),
                                              )
                                            : null,
                                        onChanged: (_) => toggle([w]),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 16),
                            ),
                          ],
                        ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: _large,
                      onPressed: picks.isEmpty
                          ? null
                          : () => showCode(c, widget.library, picks),
                      icon: const Icon(I.qrCode, size: 19),
                      label: Text(
                        picks.isEmpty
                            ? c.tr('Show the code')
                            : '${c.tr('Show the code')}  ${picks.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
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

final _large = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(0, 52)),
  textStyle: const WidgetStatePropertyAll(
    TextStyle(fontFamily: 'Figtree', fontSize: 16, fontWeight: FontWeight.w600),
  ),
  shape: WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
  ),
);

/// The code itself, for as long as the other device needs.
class CodePage extends StatefulWidget {
  final Library library;
  final List<Filed> items;

  /// All that the coach has, so a backup is the same as a file.
  final bool everything;
  const CodePage(
    this.library,
    this.items, {
    this.everything = false,
    super.key,
  });
  @override
  State<CodePage> createState() => _CodePage();
}

class _CodePage extends State<CodePage> with SingleTickerProviderStateMixin {
  bool pictures = false, names = false;
  Beam? beam;
  bool failed = false;
  int _at = -1, _wave = 0;
  Duration _last = Duration.zero;

  /// The one on screen, and the next one, so that none comes late.
  final code = ValueNotifier<ui.Image?>(null);
  int side = 1;
  late final Ticker _clock = createTicker(_tick);
  late final List<Filed> _pictured = widget.items
      .where(Parcel.pictured)
      .toList();
  late final bool _named = widget.items.whereType<Play>().any(
    (p) => p.names.isNotEmpty,
  );

  /// The size of the pictures, which hardly gets smaller.
  late final int _weight = () {
    final floors = <String>{};
    var sum = 0;
    for (final w in _pictured) {
      if (w is Play && floors.add(w.look.floor)) {
        sum += Floors.all.bytes(w.look.floor)?.length ?? 0;
      } else if (w is Work) {
        sum += w.cover?.length ?? 0;
      }
    }
    return sum;
  }();

  @override
  void initState() {
    super.initState();
    Awake.hold();
    brighten(true);
    WidgetsBinding.instance.addPostFrameCallback((_) => pack());
  }

  @override
  void dispose() {
    _clock.dispose();
    code.value?.dispose();
    code.dispose();
    Awake.release();
    brighten(false);
    super.dispose();
  }

  Future<void> pack() async {
    final wave = ++_wave;
    try {
      final casts = names
          ? widget.library.casting(widget.items.whereType<Play>())
          : const <String, Cast>{};
      final raw = Parcel.write(widget.items, pictures: pictures, casts: casts);
      // Much of it would stop the app for a moment.
      final data = raw.length > 300000
          ? await compute(Parcel.squeeze, raw)
          : Parcel.squeeze(raw);
      if (!mounted || wave != _wave) return;
      if (data.length > Beam.most) throw ArgumentError('Too much');
      beam = Beam(data);
      failed = false;
      _clock.stop();
      _at = -1;
      _next();
      if (beam!.count > 1) {
        _last = Duration.zero;
        _clock.start();
      }
    } catch (_) {
      if (!mounted || wave != _wave) return;
      beam = null;
      failed = true;
      _clock.stop();
    }
    setState(() {});
  }

  void _tick(Duration now) {
    // A little early is the picture it belongs to.
    if (now - _last < Beam.pace - const Duration(milliseconds: 5)) return;
    _last = now;
    _next();
  }

  bool _drawing = false;
  void _next() {
    if (_drawing) return;
    _drawing = true;
    final next = beam!.code(++_at), edge = next.side + 8;
    final pixels = Uint8List(edge * edge * 4)
      ..fillRange(0, edge * edge * 4, 255);
    for (var y = 0; y < next.side; y++) {
      for (var x = 0; x < next.side; x++) {
        if (next.dark[y * next.side + x] == 0) continue;
        final i = ((y + 4) * edge + x + 4) * 4;
        pixels[i] = pixels[i + 1] = pixels[i + 2] = 0;
      }
    }
    ui.decodeImageFromPixels(pixels, edge, edge, ui.PixelFormat.rgba8888, (
      image,
    ) {
      _drawing = false;
      if (!mounted) return image.dispose();
      final old = code.value;
      side = edge;
      code.value = image;
      // It may still be on its way to the screen.
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    });
  }

  /// A file, for what would take too long.
  VoidCallback? get _file {
    if (widget.items.every((w) => w is Play))
      return () =>
          sharePlays(context, widget.library, [...widget.items.cast<Play>()]);
    return widget.everything ? () => _backUp(context, widget.library) : null;
  }

  @override
  Widget build(BuildContext c) {
    final time = beam?.estimate ?? Duration.zero;
    final long = time.inSeconds > 60;
    final name = widget.items.length == 1
        ? widget.items.single.name
        : _tally(c, widget.items);
    final more = _pictured.isEmpty
        ? Duration.zero
        : Beam.timeFor((beam == null ? 0 : time.inSeconds * 8000) + _weight);
    final words = <Widget>[
      heading(name, 20, 2),
      const SizedBox(height: 6),
      Text(
        c.told(
          'Open Playmaker on the other device and press “[Scan QR code]”.',
        ),
        style: const TextStyle(fontSize: 15.5),
      ),
      const SizedBox(height: 6),
      if (beam case final beam?)
        quiet(
          c,
          beam.count == 1
              ? c.tr('One code. It is copied at once.')
              : '${_about(c, time)}. ${c.tr('The code keeps changing. The other device can begin at any moment.')}',
          lines: null,
        ),
      if (_pictured.isNotEmpty || _named) const SizedBox(height: 8),
      if (_pictured.isNotEmpty) ...[
        if (!pictures)
          quiet(
            c,
            c.tr(
              'Without your floor photos and chosen thumbnails: {0}. The other device shows the normal look.',
              _pictured.length,
            ),
            lines: null,
          ),
        _option(
          'With pictures',
          pictures ? null : _about(c, more),
          pictures,
          (v) => pictures = v,
        ),
      ],
      if (_named)
        _option('With the names of the players', null, names, (v) => names = v),
      if (long || failed) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.tr(
                  failed
                      ? 'This is too much for a code.'
                      : 'This takes a while. A file is quicker for this much.',
                ),
              ),
              if (_file case final send?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    onPressed: send,
                    icon: const Icon(I.fileInput, size: 17),
                    label: Text(c.tr('Share a file instead')),
                  ),
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 14),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(c.tr('Share with QR code'))),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, box) {
            final beside = box.maxWidth > box.maxHeight * 1.15;
            final room = beside
                ? math.min(box.maxHeight - 24, box.maxWidth * .62)
                : math.min(
                    box.maxWidth - 16,
                    math.max(240.0, box.maxHeight * .74),
                  );
            final square = SizedBox.square(
              dimension: room,
              child: failed
                  ? Center(
                      child: Icon(
                        I.triangleAlert,
                        size: 40,
                        color: c.colors.outline,
                      ),
                    )
                  : Semantics(
                      image: true,
                      label: c.tr('QR code'),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: ColoredBox(
                          // On white in any theme, or cameras lose it.
                          color: Colors.white,
                          child: RepaintBoundary(
                            child: ValueListenableBuilder(
                              valueListenable: code,
                              builder: (c, image, _) => image == null
                                  ? const Center(
                                      child: CircularProgressIndicator(),
                                    )
                                  : CustomPaint(
                                      key: const ValueKey('code'),
                                      painter: _CodePainter(
                                        image,
                                        MediaQuery.devicePixelRatioOf(c),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
            );
            final text = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: words,
            );
            return beside
                ? Row(
                    children: [
                      Padding(padding: const EdgeInsets.all(12), child: square),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(12, 12, 24, 12),
                            child: text,
                          ),
                        ),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    child: Column(
                      children: [
                        const SizedBox(height: 4),
                        square,
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                          child: SizedBox(width: double.infinity, child: text),
                        ),
                      ],
                    ),
                  );
          },
        ),
      ),
    );
  }

  Widget _option(String label, String? info, bool on, ValueChanged<bool> set) =>
      CheckboxListTile(
        value: on,
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(
          context.tr(label),
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
        subtitle: info == null ? null : quiet(context, info),
        onChanged: (v) {
          setState(() => set(v!));
          pack();
        },
      );
}

/// Every square of the code covers the same number of real pixels.
class _CodePainter extends CustomPainter {
  final ui.Image image;
  final double ratio;
  _CodePainter(this.image, this.ratio);
  @override
  void paint(Canvas c, Size size) {
    final each = math.max(1, (size.width * ratio / image.width).floor());
    final side = each * image.width / ratio;
    double snap(double v) => (v * ratio).roundToDouble() / ratio;
    c.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width * 1.0, image.height * 1.0),
      Rect.fromLTWH(
        snap((size.width - side) / 2),
        snap((size.height - side) / 2),
        side,
        side,
      ),
      Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_CodePainter old) => old.image != image;
}

/// The camera, and then what it brought. Closes with what was added.
class ScanPage extends StatefulWidget {
  final Library library;

  /// Opens a file instead.
  final VoidCallback import;
  const ScanPage(this.library, this.import, {super.key});
  @override
  State<ScanPage> createState() => _ScanPage();
}

class _ScanPage extends State<ScanPage> with WidgetsBindingObserver {
  Scanner scanner = Scanner.here();
  final catcher = Catcher();
  Parcel? parcel;
  Restoring? plan;
  String note = '';
  DateTime _noted = DateTime(0), _seen = DateTime.now();
  bool working = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Awake.hold();
    begin();
  }

  void begin() {
    scanner
      ..onCode = caught
      ..addListener(refresh);
    scanner.start();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    scanner.dispose();
    Awake.release();
    super.dispose();
  }

  // The camera belongs to whoever is in front. The question for it also stops
  // the app for a moment, without leaving it.
  bool _away = false;
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!handheld || plan != null) return;
    if (state == AppLifecycleState.paused &&
        (scanner.trouble == null || scanner.trouble == Hitch.barred)) {
      _away = true;
      scanner.stop();
    } else if (state == AppLifecycleState.resumed && _away) {
      _away = false;
      again();
    }
  }

  /// A new try, with what was caught so far.
  void again() {
    scanner.dispose();
    scanner = Scanner.here();
    begin();
    setState(() {});
  }

  void tell(String text) {
    note = text;
    _noted = DateTime.now();
  }

  void caught(Uint8List code) {
    if (!mounted || plan != null) return;
    final what = catcher.add(code);
    switch (what) {
      case Caught.other:
        tell('This is not a Playmaker code.');
      case Caught.newer:
        tell(
          'This code is from a newer Playmaker. Update Playmaker on this device first.',
        );
      case Caught.wrong:
        tell('It did not arrive as it was sent. Scanning again.');
      case Caught.damaged || Caught.repeated:
        return;
      case Caught.more:
        _seen = DateTime.now();
        note = '';
      case Caught.done:
        finish();
    }
    setState(() {});
  }

  void finish() {
    try {
      final got = Parcel.open(catcher.result!);
      final into = got.into(widget.library);
      if (into.damaged > 0) throw const FormatException('Not all of it');
      parcel = got;
      plan = into;
      scanner.stop();
      HapticFeedback.mediumImpact();
    } catch (_) {
      catcher.clear();
      tell('The content of this code could not be read. Nothing was changed.');
    }
  }

  Future<void> add(Clash clash) async {
    setState(() => working = true);
    // One picture of the button that is pressed.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      plan!.apply(clash);
    } catch (_) {
      widget.library.changes.value++;
      if (mounted) {
        setState(() => working = false);
        context.message('Could not save. Check available storage.');
      }
      return;
    }
    Navigator.pop(context, parcel);
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(c.tr(plan == null ? 'Scan QR code' : 'It arrived')),
      actions: [
        if (plan == null && scanner.several)
          icon(I.switchCamera, 'Other camera', scanner.change),
        gap,
      ],
    ),
    body: SafeArea(
      child: plan != null
          ? _arrived(c, plan!)
          : scanner.trouble != null
          ? _trouble(c, scanner.trouble!)
          : _finder(c),
    ),
  );

  Widget _finder(BuildContext c) {
    final now = DateTime.now(), part = catcher.progress;
    final picture = scanner.picture;
    final fresh = now.difference(_noted) < const Duration(seconds: 4);
    final stuck = now.difference(_seen) > const Duration(seconds: 7);
    final text = fresh && note.isNotEmpty
        ? c.tr(note)
        : picture == null
        ? c.tr('The camera is starting')
        : scanner.covered
        ? c.tr(
            'The camera shows only black. Open its cover, or turn it on with the switch or key of this computer.',
          )
        : stuck
        ? c.tr(
            'Move closer or further away until the whole code is sharp, and hold still.',
          )
        : part > 0
        ? c.tr('Keep the code in the picture')
        : c.told(
            'Point the camera at the code. On the other device it is under “[Share with QR code]”.',
          );
    final panel = SingleChildScrollView(
      child: Container(
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.all(14),
        constraints: const BoxConstraints(maxWidth: 480),
        decoration: BoxDecoration(
          color: c.colors.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Semantics(
              label: c.tr('Progress'),
              value: '${(part * 100).floor()}%',
              child: SizedBox.square(
                dimension: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: part,
                      strokeWidth: 7,
                      strokeCap: StrokeCap.round,
                      backgroundColor: c.colors.surfaceContainerHighest,
                    ),
                    Center(
                      child: ExcludeSemantics(
                        child: FittedBox(
                          child: Text(
                            '${(part * 100).floor()}%',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(text, style: const TextStyle(fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
    final view = RepaintBoundary(
      // All of it, as the code may be anywhere in it.
      child: RawImage(
        image: picture,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
    return ColoredBox(
      color: Colors.black,
      child: LayoutBuilder(
        // Nothing may lie over the code.
        builder: (_, box) => box.maxWidth > box.maxHeight
            ? Row(
                children: [
                  Expanded(child: SizedBox.expand(child: view)),
                  SizedBox(
                    width: math.min(360, box.maxWidth * .42),
                    child: Center(child: panel),
                  ),
                ],
              )
            : Column(
                children: [
                  Expanded(child: SizedBox.expand(child: view)),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: box.maxHeight * .6),
                    child: panel,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _page(List<Widget> children) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );

  Widget _trouble(BuildContext c, Hitch why) {
    final (title, text) = switch (why) {
      Hitch.missing => (
        'There is no camera here',
        'Playmaker found no webcam on this computer. Ask for a file instead: on the other device, open the play and choose “[Share]”. Then open the file here.',
      ),
      Hitch.refused => (
        'Playmaker needs the camera to scan',
        'It is used only on this page, to read the code. No picture is kept or sent.',
      ),
      Hitch.barred => (
        'The camera is turned off for Playmaker',
        'Allow it in the settings of this device. It is used only to read the code, and no picture is kept or sent.',
      ),
      Hitch.busy => (
        'The camera could not be opened',
        'Another program may be using it. Close that one and try again.',
      ),
      Hitch.unable => (
        'Scanning is not ready on this device',
        'It can show codes for others. To get something here, ask for a file and open it with Playmaker.',
      ),
    };
    return _page([
      Icon(I.camera, size: 38, color: c.colors.outline),
      const SizedBox(height: 14),
      Text(
        c.tr(title),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Text(c.told(text), textAlign: TextAlign.center),
      const SizedBox(height: 22),
      if (why == Hitch.barred && Platform.isAndroid)
        FilledButton(
          style: _large,
          onPressed: scanner.settings,
          child: Text(c.tr('Open the settings')),
        )
      else if (why != Hitch.unable)
        FilledButton(
          style: _large,
          onPressed: again,
          child: Text(
            c.tr(why == Hitch.refused ? 'Allow the camera' : 'Try again'),
          ),
        ),
      const SizedBox(height: 10),
      OutlinedButton(
        style: _large,
        onPressed: () {
          Navigator.pop(c);
          widget.import();
        },
        child: Text(c.tr('Open a file')),
      ),
    ]);
  }

  Widget _arrived(BuildContext c, Restoring plan) {
    final all = parcel!.all, clash = plan.different.length;
    Widget names(String title, Iterable<String> list) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${c.tr(title)}: ${list.length}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          quiet(
            c,
            [...list.take(60), if (list.length > 60) '…'].join(', '),
            lines: null,
          ),
        ],
      ),
    );
    Widget act(String name, String? info, Clash how, bool main) {
      final label = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(c.tr(name), textAlign: TextAlign.center),
          if (info != null)
            Text(
              c.tr(info),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
            ),
        ],
      );
      final style = _large.copyWith(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
      );
      final tap = working ? null : () => add(how);
      return main
          ? FilledButton(style: style, onPressed: tap, child: label)
          : OutlinedButton(style: style, onPressed: tap, child: label);
    }

    return _page([
      for (final (glyph, name, n) in [
        (I.bookOpen, 'Plays', parcel!.plays.length),
        (I.footprints, 'Footwork', parcel!.moves.length),
        (I.hand, 'Ball Handling', parcel!.movements.length),
      ])
        if (n > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Icon(glyph, size: 24, color: c.colors.primary),
                const SizedBox(width: 16),
                Expanded(child: heading(c.tr(name), 20)),
                heading('$n', 26),
              ],
            ),
          ),
      if (all.length == 1)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('“${all.single.name}”'),
        ),
      const SizedBox(height: 12),
      if (plan.same > 0 && !plan.nothing)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: quiet(
            c,
            c.tr('Already here and the same: {0}', plan.same),
            lines: null,
          ),
        ),
      if (parcel!.bare)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: quiet(
            c,
            c.tr('Floor photos or chosen thumbnails were not sent.'),
            lines: null,
          ),
        ),
      if (plan.nothing) ...[
        Text(c.tr('Everything in it is already here.')),
        const SizedBox(height: 16),
        FilledButton(
          style: _large,
          onPressed: () => Navigator.pop(c),
          child: Text(c.tr('Done')),
        ),
      ] else if (clash == 0)
        act('Add all', null, Clash.both, true)
      else ...[
        Text(
          c.tr(
            'You already have {0} of these, and yours are different. What should happen to them?',
            clash,
          ),
          style: const TextStyle(fontSize: 15.5),
        ),
        const SizedBox(height: 12),
        act('Update', 'Yours go to the trash for 30 days', Clash.backup, true),
        const SizedBox(height: 10),
        act(
          'Keep both',
          'The new ones are added beside yours',
          Clash.both,
          false,
        ),
      ],
      if (!plan.nothing) ...[
        const SizedBox(height: 8),
        Theme(
          data: Theme.of(c).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(c.tr('Details')),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (plan.added.isNotEmpty)
                names('New', plan.added.map((k) => k.name)),
              if (clash > 0)
                names(
                  'Different from yours',
                  plan.different.map((k) => k.name),
                ),
            ],
          ),
        ),
      ],
    ]);
  }
}
