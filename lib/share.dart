part of 'main.dart';

/// Everything that leaves the app starts here.
Future<void> share(BuildContext c, Library library, Play play) async {
  final what = await _ask(c, c.tr('Share “{0}”', play.name), const [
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
  ]);
  if (what == null || !c.mounted) return;
  if (what == 'play') return sharePlays(c, library, [play]);
  final kind = await _ask(c, c.tr('Which animation?'), const [
    ('2D', I.panelTop, '2D animation', 'The court from above, as you drew it'),
    ('3D', I.box, '3D animation', 'Players acting it out, seen from any side'),
  ]);
  if (kind == null || !c.mounted) return;
  Seat? view;
  String? style;
  if (kind == '3D') {
    final asked = await askSeat(c, play);
    if (asked == null || !c.mounted) return;
    (view, style) = asked;
  }
  final captioned = await withCaptions(c, play.slides.map((s) => s.caption));
  if (captioned == null || !c.mounted) return;
  final movie = Movie(play);
  if (view == null) {
    return shareFilm(
      c,
      library,
      play.name,
      () => captioned
          ? Captioned(Diagram(play), () => movie.captions(play), (i, size) {
              final court = CourtView(size, play.full);
              return topFree(
                movie.spots(i).map((s) {
                  final q = court.screen(s);
                  return Offset(q.dx / size.width, q.dy / size.height);
                }),
              );
            })
          : Diagram(play),
    );
  }
  final seat = view;
  await shareFilm(c, library, play.name, () {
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
  });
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
  Scenes Function() make,
) async {
  String? path;
  if (!Platform.isAndroid) {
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
  final scenes = make();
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
    problem = scenes is Stadium && !scenes.ready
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
