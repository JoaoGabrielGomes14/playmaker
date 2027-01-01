part of 'main.dart';

extension Advice on Library {
  /// Whether hints show up by themselves while drawing. Off until asked for.
  bool get givesHints => file('hints').existsSync();
  set givesHints(bool on) =>
      on ? write('hints', '') : file('hints').deleteSync();
}

String advice(BuildContext context, Hint h) =>
    context.tr(h.doubt.text, h.words.firstOrNull, h.words.elementAtOrNull(1));

/// The hints for a play. Gives back the one to look at, if any. [hide] is
/// told what the coach does or does not want to see from now on.
Future<Hint?> showHints(
  BuildContext context,
  Play Function() play,
  void Function(Set<String>) hide,
) => showDialog<Hint>(
  context: context,
  builder: (_) => StatefulBuilder(
    builder: (context, update) {
      final p = play(), hints = hintsFor(p);
      final hidden = hintsFor(p, all: true).length - hints.length;
      return AlertDialog(
        title: heading(context.tr('Hints for this play'), 20, 3),
        contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hints.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Text(context.tr('Nothing stands out. Well drawn.')),
                  ),
                for (final h in hints)
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    title: Text(
                      advice(context, h),
                      style: const TextStyle(fontSize: 15),
                    ),
                    subtitle: Text(
                      [
                        if (h.way != null) h.way!.name,
                        context.tr('Slide {0}', h.slide + 1),
                      ].join(' · '),
                    ),
                    onTap: () => Navigator.pop(context, h),
                    trailing: IconButton(
                      tooltip: context.tr('Hide this hint'),
                      icon: const Icon(I.eyeOff, size: 18),
                      onPressed: () {
                        hide({...p.quiet, h.key});
                        update(() {});
                      },
                    ),
                  ),
                if (hidden > 0)
                  TextButton(
                    onPressed: () {
                      hide(const {});
                      update(() {});
                    },
                    child: Text(context.tr('Show hidden hints ({0})', hidden)),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Close')),
          ),
        ],
      );
    },
  ),
);
