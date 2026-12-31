part of 'main.dart';

/// Offers a defense for the play as it is, and shows it at work before
/// anything is added. Gives back what to suggest, or nothing.
Future<(Cover, bool)?> chooseDefense(
  BuildContext context,
  Play play,
  int option,
) => showDialog<(Cover, bool)>(
  context: context,
  builder: (_) => _DefenseChoice(play, option),
);

class _DefenseChoice extends StatefulWidget {
  final Play play;
  final int option;
  const _DefenseChoice(this.play, this.option);
  @override
  State<_DefenseChoice> createState() => _DefenseChoiceState();
}

class _DefenseChoiceState extends State<_DefenseChoice>
    with SingleTickerProviderStateMixin {
  /// What was taken last, while the app is open.
  static Cover cover = Cover.man;
  static bool switches = false;
  late final clock = AnimationController(vsync: this);
  late Play shown;
  late Movie movie;

  @override
  void initState() {
    super.initState();
    work();
  }

  void work() {
    final p = Play.decode(jsonEncode(widget.play));
    suggestDefense(p, cover, switches: switches);
    shown = p.along(widget.option < 0 ? null : p.options[widget.option]);
    movie = Movie(shown);
    // Around again after a moment at the end.
    clock
      ..duration = Duration(
        milliseconds: (movie.total / shown.rate + 900).round(),
      )
      ..repeat();
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sideways = MediaQuery.sizeOf(context).height < 480;
    final court = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: AspectRatio(
        aspectRatio: shown.full ? 29.4 / 16.4 : 16.4 / 15.4,
        child: diagram(
          Board(
            shown,
            movie.plans.first,
            playing: true,
            dark: context.dark,
            repaint: clock,
            live: () {
              final whole = clock.duration!.inMilliseconds * shown.rate;
              final (i, u) = movie.sample(
                math.min(movie.total, clock.value * whole),
              );
              return (movie.plans[i], u);
            },
          ),
        ),
      ),
    );
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final v in Cover.values)
              ChoiceChip(
                label: Text(context.tr(v.label)),
                selected: cover == v,
                onSelected: (_) => setState(() {
                  cover = v;
                  work();
                }),
              ),
          ],
        ),
        if (cover == Cover.man) ...[
          const SizedBox(height: 12),
          label('On screens'),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: steps(
              context,
              const ['Stay with the player', 'Switch players'],
              switches ? 'Switch players' : 'Stay with the player',
              (v) => setState(() {
                switches = v == 'Switch players';
                work();
              }),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          context.tr(
            'These become ordinary defenders that you can move and edit. What you placed or drew yourself stays as it is.',
          ),
          style: TextStyle(
            fontSize: 13,
            color: context.colors.onSurfaceVariant,
          ),
        ),
      ],
    );
    return AlertDialog(
      title: heading(context.tr('Suggest a defense'), 20, 3),
      insetPadding: const EdgeInsets.all(14),
      content: SizedBox(
        width: sideways ? 760 : 420,
        child: sideways
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(child: court),
                  const SizedBox(width: 16),
                  Expanded(child: SingleChildScrollView(child: controls)),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [court, const SizedBox(height: 14), controls],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (cover, switches)),
          child: Text(context.tr('Add')),
        ),
      ],
    );
  }
}
