part of 'main.dart';

const markColors = [
  Color(0xff0b9a79),
  blue,
  red,
  orange,
  Color(0xfff5cc47),
  Color(0xff754fbc),
  navy,
  white,
];

/// Sets the words, color, size and transparency of a highlight. Gives back a
/// changed copy, or nothing if the coach thought better of it.
Future<Highlight?> editHighlight(
  BuildContext context,
  Highlight from,
  Look look, {
  bool fresh = false,
}) {
  final h = from.copy(), field = TextEditingController(text: from.text);
  final zone = h.kind == 'Zone', words = h.kind == 'Text';
  return showDialog<Highlight>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (c, update) {
        final ready = !words || field.text.trim().isNotEmpty;
        void done() {
          h.text = field.text.trim();
          if (ready) Navigator.pop(d, h);
        }

        Widget title(String text) => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 6),
          child: Text(
            c.tr(text),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        );
        Widget slide(
          String name,
          double value,
          double low,
          double high,
          ValueChanged<double> set,
        ) => Semantics(
          label: c.tr(name),
          child: Slider(
            value: value.clamp(low, high),
            min: low,
            max: high,
            divisions: 20,
            onChanged: (v) => update(() => set(v)),
          ),
        );
        return AlertDialog(
          title: heading(
            c.tr(words ? 'Text on the court' : 'Color, size and text'),
            20,
            3,
          ),
          insetPadding: const EdgeInsets.all(14),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 330,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      height: 92,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _MarkSample(h, field.text.trim(), look.tone),
                      ),
                    ),
                  ),
                  if (h.kind != 'Arrow') ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: field,
                      autofocus: words && fresh,
                      maxLength: 60,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: c.tr('Text'),
                        counterText: '',
                      ),
                      onChanged: (_) => update(() {}),
                      onSubmitted: (_) => done(),
                    ),
                  ],
                  title('Color'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final col in markColors)
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => update(() => h.color = col.toARGB32()),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: col,
                              border: Border.all(
                                color: c.colors.outlineVariant,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: h.color == col.toARGB32()
                                ? Icon(
                                    I.check,
                                    size: 17,
                                    color: col.computeLuminance() > .5
                                        ? navy
                                        : white,
                                  )
                                : null,
                          ),
                        ),
                    ],
                  ),
                  title('Transparency'),
                  slide(
                    'Transparency',
                    1 - h.strength,
                    0,
                    .9,
                    (v) => h.strength = 1 - v,
                  ),
                  if (!zone || field.text.trim().isNotEmpty) ...[
                    title(h.kind == 'Arrow' ? 'Width' : 'Text size'),
                    slide('Size', h.size, .5, 2.5, (v) => h.size = v),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(c.tr('Cancel')),
            ),
            FilledButton(
              onPressed: ready ? done : null,
              child: Text(c.tr('Apply')),
            ),
          ],
        );
      },
    ),
  );
}

/// The highlight as it will look, on a piece of the play's own floor.
class _MarkSample extends CustomPainter {
  final Highlight from;
  final String text, was;
  final int tone;
  _MarkSample(this.from, this.text, this.tone) : was = jsonEncode(from);
  @override
  void paint(Canvas c, Size size) {
    c.drawPaint(Paint()..color = Color(surfaces[tone][0]));
    final k = size.height / 2.6, wide = size.width / k;
    c.scale(k);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .05
      ..color = Color(surfaces[tone][2]);
    c.drawLine(Offset(0, 1.9), Offset(wide, 1.9), line);
    final h = from.copy()..text = text;
    final mid = Offset(wide / 2, 1.3);
    switch (h.kind) {
      case 'Zone':
        h
          ..a = mid - const Offset(2.4, .95)
          ..b = mid + const Offset(2.4, .95);
      case 'Arrow':
        h
          ..a = mid - const Offset(2.2, 0)
          ..b = mid + const Offset(2.2, 0);
      default:
        h.a = h.b = mid;
    }
    highlight(c, h);
  }

  @override
  bool shouldRepaint(_MarkSample old) => old.was != was || old.text != text;
}
