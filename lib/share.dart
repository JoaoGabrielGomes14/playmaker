part of 'main.dart';

/// Everything that leaves the app starts here.
Future<void> share(
  BuildContext c,
  Library library,
  Play play, {
  // The slide on screen, if it is open.
  int? slide,
  Branch? way,
}) async {
  final what = await _ask(c, c.tr('Share “{0}”', play.name), const [
    (
      'qr',
      I.qrCode,
      'Share with QR code',
      'The other device scans it. It needs no internet',
    ),
    (
      'play',
      I.fileInput,
      'Share play',
      'A Playmaker file that another device can open and edit',
    ),
    (
      'film',
      I.clapperboard,
      'Share animation',
      'A video anyone can watch, in chat or on a computer',
    ),
    (
      'picture',
      I.image,
      'Share picture',
      'One slide or the whole play, to post or to send',
    ),
  ]);
  if (what == null || !c.mounted) return;
  if (what == 'qr') return showCode(c, library, [play]);
  if (what == 'picture') {
    return sharePicture(c, library, play, slide ?? -1, way);
  }
  if (what == 'play') return sharePlays(c, library, [play]);
  var everything = false;
  if (play.options.isNotEmpty) {
    final asked = await _ask(c, c.tr('Which way does it go?'), [
      (
        'all',
        I.listVideo,
        'One after another',
        'The main line, then every option from where it begins',
      ),
      ('-1', I.play, 'Main line', 'Without the options'),
      for (final (i, o) in play.options.indexed)
        ('$i', I.gitBranch, o.name, c.tr('After slide {0}', o.after + 1)),
    ]);
    if (asked == null || !c.mounted) return;
    everything = asked == 'all';
    final i = int.tryParse(asked) ?? -1;
    way = i < 0 ? null : play.options[i];
  }
  final named = await withNames(c, [play]);
  if (named == null || !c.mounted) return;
  if (!named) play = play.unnamed;
  final kind = await _ask(c, c.tr('Which animation?'), const [
    ('2D', I.panelTop, '2D animation', 'The court from above, as you drew it'),
    ('3D', I.box, '3D animation', 'Players acting it out, seen from any side'),
  ]);
  if (kind == null || !c.mounted) return;
  Seat? view;
  String? style;
  Shape? shape;
  if (kind == '3D') {
    final asked = await askSeat(c, play);
    if (asked == null || !c.mounted) return;
    (view, style, shape) = asked;
  } else {
    final asked = await _ask(c, c.tr('Which shape?'), [
      if (!play.full)
        (
          '',
          I.panelTop,
          'Only the court',
          'As before, without space around it',
        ),
      ('wide', I.rectangleHorizontal, 'Wide', 'For a television or a computer'),
      ('square', I.square, 'Square', 'For a chat or a post'),
      (
        'tall',
        I.rectangleVertical,
        'Vertical',
        'Fills a phone, with the names of the play and its slides',
      ),
    ]);
    if (asked == null || !c.mounted) return;
    shape = asked.isEmpty ? null : Shape.values.byName(asked);
  }
  final ways = everything ? [null, ...play.options] : [way];
  final captioned = await withCaptions(c, [
    for (final w in ways)
      for (final s in play.path(w)) s.caption,
  ]);
  if (captioned == null || !c.mounted) return;
  Scenes scene(Branch? w) => _scene(play.along(w), captioned, view, style);
  await shareFilm(
    c,
    library,
    play.along(everything ? null : way).name,
    shape: shape,
    () => everything
        ? Medley([
            for (final w in ways)
              () {
                final s = scene(w);
                return (
                  name: w?.name ?? '',
                  scene: s,
                  from: () =>
                      w == null ? 0.0 : _startOf(play.along(w), w.after, s),
                );
              }(),
          ])
        : scene(way),
  );
}

/// When slide [index] begins on the clock of [scene].
double _startOf(Play play, int index, Scenes scene) {
  if (index == 0) return 0;
  final movie = Movie(play);
  return scene is Captioned
      ? movie.captions(play).after(index - 1)
      : movie.ends[index - 1] / play.rate / 1000;
}

/// One play as a film: from above, or in 3D from [seat].
Scenes _scene(Play play, bool captioned, Seat? seat, String? style) {
  final movie = Movie(play);
  if (seat == null) {
    if (!captioned) return Diagram(play);
    return Captioned(Diagram(play), () => movie.captions(play), (i, size) {
      final court = CourtView(size, play.full, air: airOf(play));
      return topFree(
        movie.spots(i).map((s) {
          final q = court.screen(s);
          return Offset(q.dx / size.width, q.dy / size.height);
        }),
      );
    });
  }
  final stadium = Stadium(play, seat, style);
  if (!captioned) return stadium;
  return Captioned(
    stadium,
    () => movie.captions(play, stadium.arena!.acting.total * 1000),
    (i, size) => topFree(
      stadium.arena!.spots(
        i == 0 ? 0 : movie.ends[i - 1] / 1000,
        movie.ends[i] / 1000,
        seat.angles(play.full),
        size,
      ),
    ),
  );
}

Widget shapes(BuildContext c, Shape now, ValueChanged<Shape> pick) => FittedBox(
  fit: BoxFit.scaleDown,
  child: steps(
    c,
    [for (final s in Shape.values) s.label],
    now.label,
    (v) => pick(Shape.values.firstWhere((s) => s.label == v)),
  ),
);

/// A picture of one slide, or of the whole play when [slide] is -1. It is
/// shown first, exactly as it will be.
Future<void> sharePicture(
  BuildContext c,
  Library library,
  Play whole,
  int slide, [
  Branch? way,
]) async {
  final known = whole;
  whole = whole.unnamed;
  var shape = Shape.square, index = slide, play = whole.along(way);
  final wanted = await showDialog<bool>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, set) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading(d.tr('Share picture'), 21),
                const SizedBox(height: 12),
                SizedBox(
                  height: math.min(
                    360,
                    math.max(180, MediaQuery.sizeOf(d).height - 330),
                  ),
                  child: Center(
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        border: Border.all(color: d.colors.outlineVariant),
                      ),
                      child: AspectRatio(
                        aspectRatio: shape.size.aspectRatio,
                        child: CustomPaint(
                          key: const ValueKey('picture'),
                          painter: _PicturePainter(play, index, shape),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (whole.options.isNotEmpty) ...[
                  Ways(
                    whole,
                    way,
                    (to) => set(() {
                      if (index > (to?.after ?? way?.after ?? 0)) index = -1;
                      way = to;
                      play = whole.along(to);
                    }),
                  ),
                  const SizedBox(height: 6),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = -1; i < play.slides.length; i++)
                      ChoiceChip(
                        label: Text(i < 0 ? d.tr('Whole play') : '${i + 1}'),
                        selected: index == i,
                        showCheckmark: false,
                        onSelected: (_) => set(() => index = i),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Center(child: shapes(d, shape, (v) => set(() => shape = v))),
                if (known.names.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: chip(
                      d,
                      'With names',
                      I.shirt,
                      whole == known,
                      () => set(() {
                        whole = whole == known ? known.unnamed : known;
                        play = whole.along(way);
                      }),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                OverflowBar(
                  spacing: 8,
                  alignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(d),
                      child: Text(d.tr('Cancel')),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(d, true),
                      child: Text(d.tr(handheld ? 'Share' : 'Save picture')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  if (wanted != true || !c.mounted) return;
  final title = index < 0 ? play.name : '${play.name} ${index + 1}';
  try {
    String? path;
    if (!handheld) {
      path = await library.savePath(title, 'png');
      if (path == null) return;
    }
    await Floors.all.load(play.look.floor);
    // Many slides in one picture need more points to stay sharp.
    final size = shape.size * (index < 0 && play.slides.length > 4 ? 2 : 1);
    final bytes = await png(
      size,
      (canvas) => _PicturePainter(play, index, shape).paint(canvas, size),
    );
    final folder = await Directory.systemTemp.createTemp('playmaker-picture');
    final file = File('${folder.path}/picture.png');
    await file.writeAsBytes(bytes, flush: true);
    await library.deliver(file, title, path, 'png');
    await folder.delete(recursive: true);
    if (c.mounted && path != null) c.message('Saved.');
  } catch (_) {
    if (c.mounted) c.message('Could not save. Check available storage.');
  }
}

class _PicturePainter extends CustomPainter {
  final Play play;
  final int index;
  final Shape shape;
  _PicturePainter(this.play, this.index, this.shape)
    : super(repaint: Floors.all);
  @override
  void paint(Canvas c, Size size) {
    // Laid out in the size of the file, so the preview is the same picture.
    c.save();
    c.scale(size.width / shape.size.width);
    if (index < 0) {
      paintPlay(c, shape.size, play);
    } else {
      paintSlide(c, shape.size, play, index);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.play != play || old.index != index || old.shape != shape;
}

/// Asks whether a video shows the captions of its slides, only when there
/// are any. Gives null when cancelled.
Future<bool?> withCaptions(BuildContext c, Iterable<Caption?> captions) async {
  if (captions.every((x) => x == null)) return false;
  final answer = await _ask(c, c.tr('Captions'), const [
    ('with', I.captions, 'With captions', 'The lines you wrote, on the video'),
    ('without', I.film, 'Without captions', 'Only the animation'),
  ]);
  return answer == null ? null : answer == 'with';
}

Future<String?> _ask(
  BuildContext c,
  String title,
  List<(String, IconData, String, String)> choices,
) => showDialog<String>(
  context: c,
  builder: (d) => AlertDialog(
    title: heading(title, 20, 3),
    contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    content: SizedBox(
      width: 380,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (value, glyph, name, info) in choices)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: d.colors.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.pop(d, value),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(glyph, size: 22, color: d.colors.primary),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                label(name),
                                const SizedBox(height: 2),
                                Text(
                                  d.tr(info),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: d.colors.onSurfaceVariant,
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
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(d),
        child: Text(c.tr('Cancel')),
      ),
    ],
  ),
);

/// Makes a video with a progress bar, then saves or shares it.
Future<void> shareFilm(
  BuildContext c,
  Library library,
  String title,
  Scenes Function() make, {
  Shape? shape,
}) async {
  String? path;
  if (!handheld) {
    try {
      path = await library.filmPath(title);
    } catch (_) {
      if (c.mounted) c.message('Could not open the save window.');
      return;
    }
    if (path == null || !c.mounted) return;
  }
  final done = ValueNotifier(0.0);
  var stop = false;
  final navigator = Navigator.of(c, rootNavigator: true);
  final sheet = DialogRoute<void>(
    context: c,
    barrierDismissible: false,
    builder: (d) => PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) => stop = true,
      child: AlertDialog(
        title: heading(c.tr('Making the video'), 20, 3),
        content: SizedBox(
          width: 340,
          child: ValueListenableBuilder(
            valueListenable: done,
            builder: (c, value, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: value,
                    minHeight: 8,
                    backgroundColor: c.colors.surfaceContainerHigh,
                  ),
                ),
                gap,
                quiet(c, '${(value * 100).floor()}%'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => stop = true, child: Text(c.tr('Cancel'))),
        ],
      ),
    ),
  );
  navigator.push(sheet);
  String? problem;
  final scenes = make()..shape = shape;
  try {
    final file = await film(scenes, (value) {
      done.value = value;
      return !stop;
    });
    await library.deliver(file, title, path);
  } on Cancelled {
    path = null;
  } catch (e) {
    path = null;
    problem = !scenes.prepared
        ? 'This device cannot show 3D. The 2D animation can still be shared.'
        : e is FileSystemException && e.osError == null
        ? 'The video could not be made. ${e.message}'
        : 'The video could not be made.';
  }
  scenes.dispose();
  if (sheet.isActive) navigator.removeRoute(sheet);
  if (!c.mounted) return;
  if (problem != null) c.message(problem);
  if (path != null) c.message(c.tr('Video saved as {0}', path));
}
