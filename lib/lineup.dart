part of 'main.dart';

/// A formation as a small court, in the look of the play it would join.
/// Arms would only blur the numbers at this size.
Widget _lineup(BuildContext c, Formation f, Play p) {
  final sample = Play(
    'Sample',
    look: p.look.copy()
      ..attackArms = false
      ..defenseArms = false,
  );
  // Man-to-man only makes sense against someone.
  if (f.man) attack.first.apply(sample, 0);
  f.apply(sample, 0);
  return diagram(
    Board(
      sample,
      TransitionPlan(sample.slides.first),
      preview: true,
      dark: c.dark,
    ),
  );
}

Widget _formationCard(
  BuildContext c,
  Formation f,
  Play p,
  VoidCallback tap, {
  double width = 136,
  VoidCallback? remove,
}) {
  final name = f.own ? f.name : c.tr(f.name);
  return SizedBox(
    width: width,
    child: Semantics(
      button: true,
      label: name,
      excludeSemantics: remove == null,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: (width - 6) * .66,
                  width: double.infinity,
                  child: _lineup(c, f, p),
                ),
              ),
              SizedBox(
                height: remove == null ? 24 : 34,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: remove == null
                            ? TextAlign.center
                            : TextAlign.start,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (remove != null)
                      SizedBox(
                        width: 32,
                        child: icon(I.trash2, 'Delete formation', remove),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// What an empty court offers, until someone stands on it.
class FormationStrip extends StatelessWidget {
  final Play play;
  final Library library;
  final ValueChanged<Formation> pick;
  final VoidCallback all, close;
  const FormationStrip(
    this.play,
    this.library, {
    required this.pick,
    required this.all,
    required this.close,
    super.key,
  });
  @override
  Widget build(BuildContext c) => Material(
    color: c.colors.surface.withValues(alpha: .96),
    elevation: 3,
    shadowColor: const Color(0x55142820),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: c.colors.outlineVariant),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 2, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  c.tr('Start from a formation'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(onPressed: all, child: Text(c.tr('Show all'))),
              icon(I.x, 'Close', close),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: Row(
            children: [
              for (final f in [...library.formations, ...attack])
                _formationCard(c, f, play, () => pick(f), width: 122),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Every formation, and the place to keep one's own.
Future<Formation?> chooseFormation(
  BuildContext context,
  Play play,
  Stage stage,
  Library library,
) {
  // The one deleted last. This window covers the messages at the bottom, so
  // Undo is offered inside it.
  Scrapped? gone;
  return showDialog<Formation>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (c, update) {
        final tidy = Play('Sample', look: play.look.copy());
        void change(VoidCallback fn) {
          try {
            fn();
          } catch (_) {
            c.message(c.tr('Could not save. Check available storage.'));
          }
          update(() {});
        }

        Future<void> keep() async {
          final name = await _askName(c, 'Save this formation', '');
          if (name == null || !c.mounted) return;
          change(
            () => library.saveFormations([
              Formation.of(stage, name, play.full),
              ...library.formations,
            ]),
          );
        }

        Widget group(String title, List<Formation> list) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(title),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in list)
                    _formationCard(
                      c,
                      f,
                      tidy,
                      () => Navigator.pop(c, f),
                      remove: !f.own
                          ? null
                          : () => change(
                              () => gone = library.discardFormation(f),
                            ),
                    ),
                ],
              ),
            ],
          ),
        );
        final kept = stage.items.any((p) => turns(p));
        return AlertDialog(
          insetPadding: const EdgeInsets.all(14),
          title: heading(c.tr('Formations'), 20, 3),
          content: SizedBox(
            width: 620,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (gone case final s?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.tr('“{0}” is in the trash.', s.name),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          gap,
                          TextButton.icon(
                            onPressed: () => change(() {
                              library.restore(s);
                              gone = null;
                            }),
                            icon: const Icon(I.undo2, size: 17),
                            label: Text(c.tr('Undo')),
                          ),
                        ],
                      ),
                    ),
                  if (library.formations.isNotEmpty)
                    group('Your formations', library.formations),
                  group('Attack', attack),
                  group('Defense', defense),
                ],
              ),
            ),
          ),
          actions: [
            if (kept)
              TextButton.icon(
                onPressed: keep,
                icon: const Icon(I.bookmarkPlus, size: 17),
                label: Text(c.tr('Save this formation')),
              ),
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(c.tr('Cancel')),
            ),
          ],
        );
      },
    ),
  );
}
