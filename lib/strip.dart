part of 'main.dart';

/// The slides of a play, a move or a movement: a picture and a number each,
/// dragged into another order, with a plus that is always in sight.
class SlideStrip extends StatelessWidget {
  static const extent = 118.0;
  final ScrollController scroll;
  final int count, index;
  final Object Function(int) id;
  final Widget Function(int) picture;
  final String Function(int)? name;

  /// What a slide is drawn attention to with, or null.
  final Color? Function(int)? alarm;
  final bool Function(int)? changed;

  /// Whether a slide belongs to an option alone.
  final bool Function(int)? apart;

  /// How many options leave a slide.
  final int Function(int)? ways;
  final ValueChanged<int> pick;
  final void Function(int from, int to)? reorder;
  final VoidCallback? add;
  final double height;
  final bool upright;
  final String empty;

  /// Whether the guide points at the plus.
  final bool glow;
  const SlideStrip({
    required this.scroll,
    required this.count,
    required this.index,
    required this.id,
    required this.picture,
    required this.pick,
    required this.add,
    this.reorder,
    this.name,
    this.alarm,
    this.changed,
    this.apart,
    this.ways,
    this.height = 76,
    this.upright = false,
    this.empty = '',
    super.key,
    this.glow = false,
  });

  /// Brings a slide into sight once the strip has been laid out.
  static void follow(ScrollController strip, int index) {
    if (!strip.hasClients) return;
    final by = strip.position.axis == Axis.vertical ? 74.0 : extent;
    strip.animateTo(
      (index * by - strip.position.viewportDimension * .35).clamp(
        0,
        strip.position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Widget _card(BuildContext c, int i) {
    final on = i == index;
    final face = Padding(
      padding: const EdgeInsets.all(3),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => pick(i),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.colors.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(10),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              width: 2,
              color:
                  alarm?.call(i) ??
                  (on ? c.colors.primary : Colors.transparent),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              name == null
                  ? picture(i)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(26, 5, 8, 21),
                      child: picture(i),
                    ),
              Positioned(
                top: 4,
                left: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: on
                        ? c.colors.primary
                        : apart?.call(i) ?? false
                        ? const Color(0xffa8480f)
                        : navy.withValues(alpha: .77),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      color: on ? c.colors.onPrimary : white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (ways?.call(i) case final n? when n > 0)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xffa8480f),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(I.gitBranch, size: 12, color: white),
                        Text(
                          '$n',
                          semanticsLabel: c.tr('Options: {0}', n),
                          style: const TextStyle(
                            color: white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (changed?.call(i) ?? false)
                Positioned(
                  top: 5,
                  right: 5,
                  child: Icon(
                    I.pencil,
                    size: 11,
                    color: c.colors.onSurfaceVariant,
                  ),
                ),
              if (name case final name?)
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 3,
                  child: Text(
                    name(i),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final drag = c.touch
        ? ReorderableDelayedDragStartListener.new
        : ReorderableDragStartListener.new;
    return drag(
      key: ObjectKey(id(i)),
      index: i,
      enabled: reorder != null,
      child: upright ? face : SizedBox(width: extent, child: face),
    );
  }

  @override
  Widget build(BuildContext c) {
    final sign = [
      Icon(I.plus, size: 20, color: c.colors.onPrimary),
      const SizedBox(width: 4, height: 1),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            c.tr('Add slide'),
            style: TextStyle(
              color: c.colors.onPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    ];
    final plus = _Glow(
      glow,
      Opacity(
        opacity: add == null ? .4 : 1,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Tooltip(
            message: c.tr('Add slide'),
            child: Material(
              color: c.colors.primary,
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: add,
                hoverColor: Colors.white24,
                focusColor: Colors.white24,
                child: SizedBox(
                  width: upright ? double.infinity : 74,
                  height: upright ? 40 : double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Flex(
                      direction: upright ? Axis.horizontal : Axis.vertical,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: sign,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final slides = count == 0
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              c.tr(empty),
              style: TextStyle(color: c.colors.onSurfaceVariant),
            ),
          )
        : ReorderableListView.builder(
            shrinkWrap: true,
            scrollController: scroll,
            scrollDirection: upright ? Axis.vertical : Axis.horizontal,
            buildDefaultDragHandles: false,
            proxyDecorator: (child, _, _) =>
                Material(color: Colors.transparent, child: child),
            onReorderItem: (from, to) => reorder?.call(from, to),
            itemCount: count,
            itemExtent: upright ? 74 : extent,
            itemBuilder: _card,
          );
    final all = [Flexible(child: slides), plus];
    return upright
        ? Column(children: all)
        : SizedBox(
            height: height,
            child: Row(children: all),
          );
  }
}

/// Writes the caption of one slide. [name] and [note] can be copied in with
/// one tap. [seconds] is how long the slide plays, to warn when the line is
/// too long to read; holding the end is offered, never done unasked. Gives
/// null when cancelled and an empty caption when it is removed.
Future<Caption?> editCaption(
  BuildContext context,
  Caption? current, {
  String name = '',
  String note = '',
  required double seconds,
}) {
  final text = TextEditingController(text: current?.text ?? '');
  var at = current?.at ?? Caption.auto;
  var hold = current?.hold ?? 0.0;
  return showDialog<Caption>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (c, update) {
        final need = Caption.reading(text.text);
        final short =
            text.text.trim().isNotEmpty && need > seconds + hold + .05;
        String s(double v) => v.toStringAsFixed(1);
        // Enough to read it, in half seconds.
        final extra = ((need - seconds) * 2 - 1e-6).ceil() / 2;
        Widget copy(String label, String value) => ActionChip(
          avatar: const Icon(I.copy, size: 14),
          label: Text(c.tr(label)),
          onPressed: () => update(() => text.text = value),
        );
        return AlertDialog(
          title: heading(c.tr('Caption'), 20),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.tr(
                      'A short line that explains the action. It shows while this slide plays and in videos.',
                    ),
                    style: TextStyle(color: c.colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: text,
                    autofocus: true,
                    minLines: 1,
                    maxLines: 3,
                    maxLength: 90,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      hintText: c.tr('Ball screen'),
                      helperText: c.tr(
                        'A second line shows in the accent color.',
                      ),
                      helperMaxLines: 2,
                    ),
                    onChanged: (_) => update(() {}),
                  ),
                  if (name.trim().isNotEmpty || note.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (name.trim().isNotEmpty)
                          copy('Use the slide name', name.trim()),
                        if (note.trim().isNotEmpty)
                          copy('Use the notes', note.trim()),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  label('Position'),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: [
                      for (final (v, l) in [
                        (Caption.auto, 'Automatic'),
                        (Caption.top, 'Top'),
                        (Caption.bottom, 'Bottom'),
                      ])
                        ButtonSegment(value: v, label: Text(c.tr(l))),
                    ],
                    selected: {at},
                    onSelectionChanged: (v) => update(() => at = v.first),
                  ),
                  if (short) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Icon(I.timer, size: 18, color: c.colors.tertiary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c.tr(
                              'This slide plays for {0} s. Reading the line takes about {1} s.',
                              s(seconds + hold),
                              s(need),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    FilledButton.tonalIcon(
                      onPressed: () => update(() => hold = extra),
                      icon: const Icon(I.pause, size: 16),
                      label: Text(c.tr('Hold the end for {0} s', s(extra))),
                    ),
                  ] else if (hold > 0) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.tr(
                              'The end of this slide is held for {0} s.',
                              s(hold),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => update(() => hold = 0),
                          child: Text(c.tr('Do not hold')),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            if (current != null)
              TextButton(
                onPressed: () => Navigator.pop(c, Caption('')),
                child: Text(c.tr('Remove')),
              ),
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(c.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                c,
                Caption(
                  text.text.trim(),
                  at: at,
                  hold: text.text.trim().isEmpty ? 0 : hold,
                ),
              ),
              child: Text(c.tr('Save')),
            ),
          ],
        );
      },
    ),
  ).whenComplete(text.dispose);
}
