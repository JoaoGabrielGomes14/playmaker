part of 'main.dart';

/// The ten plays in plays/, as they come with the app. They only join the
/// coach's own when asked to.
abstract final class Coaching {
  static const files = [
    '01-backdoor',
    '02-ucla',
    '03-high-pick',
    '04-short-corner',
    '05-three-lanes',
    '06-diamond',
    '07-box-cross',
    '08-return',
    '09-hammer',
    '10-x-out',
  ];
  static List<String>? _texts;

  /// Fresh copies in [language], so that nobody edits the originals.
  static Future<List<Play>> load(Language language) async {
    final texts = _texts ??= [
      for (final f in files) await rootBundle.loadString('plays/$f.playmaker'),
    ];
    return [for (final t in texts) translate(Play.decode(t), language)];
  }

  static Play translate(Play p, Language language) {
    p
      ..name = language.tr(p.name)
      ..description = language.tr(p.description);
    for (final s in p.slides) {
      s
        ..name = language.tr(s.name)
        ..description = language.tr(s.description);
    }
    return p;
  }
}

/// The page where the coaching plays are watched and added.
class CoachingShelf extends StatefulWidget {
  final Library library;
  final String query;
  final Widget title;

  /// Opens a play that is already the coach's own.
  final ValueChanged<Play> open;
  const CoachingShelf(
    this.library, {
    required this.query,
    required this.title,
    required this.open,
    super.key,
  });
  @override
  State<CoachingShelf> createState() => _CoachingShelf();
}

class _CoachingShelf extends State<CoachingShelf> {
  List<Play>? plays;
  Language? language;
  bool failed = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (language != context.language) load();
  }

  Future<void> load() async {
    language = context.language;
    try {
      final list = await Coaching.load(language!);
      if (mounted) setState(() => plays = list);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  bool has(Play p) => widget.library.twin(p) != null;

  void add(List<Play> list) {
    try {
      // The first one ends up on top of the library.
      for (final p in list.reversed) {
        widget.library.receive(Play.parse(p.toJson()));
      }
      context.message(
        list.length == 1
            ? context.tr('“{0}” is in your plays.', list.single.name)
            : context.tr('{0} plays added.', list.length),
      );
    } catch (_) {
      context.message(context.tr('Could not save. Check available storage.'));
    }
    setState(() {});
  }

  Future<void> preview(Play p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Playback(
          p,
          widget.library,
          add: has(p) ? null : () => add([p]),
          sample: true,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget card(Play p) {
    final c = context, own = has(p);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => preview(p),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      diagram(
                        Board(
                          p,
                          TransitionPlan(p.slides.first),
                          preview: true,
                          dark: c.dark,
                        ),
                      ),
                      // In the corner, where no diagram has anything.
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: c.colors.primary,
                          child: Icon(
                            I.play,
                            size: 17,
                            color: c.colors.onPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 7, 4, 0),
                child: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                child: SizedBox(
                  height: 37,
                  child: Text(
                    p.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: c.colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: quiet(
                        c,
                        '${c.language.count(p.slides.length, slides: true)}  ·  ${c.tr(p.full ? 'Full court' : 'Half court')}',
                      ),
                    ),
                    gap,
                    own
                        ? TextButton.icon(
                            onPressed: () =>
                                widget.open(widget.library.twin(p)!),
                            icon: const Icon(I.check, size: 16),
                            label: Text(c.tr('Added')),
                          )
                        : OutlinedButton.icon(
                            onPressed: () => add([p]),
                            icon: const Icon(I.plus, size: 16),
                            label: Text(c.tr('Add')),
                          ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final all = plays ?? const <Play>[];
    final shown = [
      for (final p in all)
        if ('${p.name} ${p.description}'.toLowerCase().contains(widget.query))
          p,
    ];
    final rest = [
      for (final p in all)
        if (!has(p)) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: widget.title),
            if (rest.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => add(rest),
                icon: const Icon(I.plus, size: 16),
                label: Text(
                  rest.length == all.length
                      ? c.tr('Add all')
                      : c.tr('Add the other {0}', rest.length),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          c.tr(
            'Watch one, then add it to your plays. Your copy is yours to change.',
          ),
          style: TextStyle(color: c.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: failed
              ? Center(child: Text(c.tr('These plays could not be opened.')))
              : plays == null
              ? const Center(child: CircularProgressIndicator())
              : shown.isEmpty
              ? Center(child: heading(c.tr('No matching plays'), 19))
              : LayoutBuilder(
                  builder: (_, box) {
                    final count = math.max(1, (box.maxWidth / 320).round());
                    final width = (box.maxWidth - (count - 1) * 16) / count;
                    return GridView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: count,
                        mainAxisExtent:
                            (width * .63).clamp(150, 290) + 56 + 70 * c.letters,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 16,
                      ),
                      itemCount: shown.length,
                      itemBuilder: (_, i) => card(shown[i]),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
