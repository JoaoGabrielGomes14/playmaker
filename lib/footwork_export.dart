part of 'main.dart';

/// The editor clock is paused while this dialog borrows its loaded court.
/// Only the returned snapshot is used to prepare the offline recording.
class FootworkExport extends StatefulWidget {
  final Studio studio;
  final double position, speed;
  const FootworkExport(this.studio, this.position, this.speed, {super.key});
  @override
  State<FootworkExport> createState() => _FootworkExport();
}

class _FootworkExport extends State<FootworkExport>
    with SingleTickerProviderStateMixin {
  late final current = widget.studio.recordingView();
  late final view = current.copy();
  late double speed = widget.speed;
  String angle = 'Current view';
  late final clock = AnimationController(vsync: this, value: widget.position)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() {});
    });
  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  void start() {
    if (clock.isCompleted) clock.value = 0;
    clock.duration = Duration(
      microseconds: (widget.studio.move.duration * 1000000 / speed).round(),
    );
    clock.forward();
  }

  @override
  Widget build(BuildContext c) {
    Widget toggle(
      String title,
      IconData glyph,
      bool on,
      ValueChanged<bool> fn,
    ) => chip(c, title, glyph, on, () => setState(() => fn(!on)));
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading(c.tr('Video preview'), 21),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: CustomPaint(
                    painter: _Preview(
                      widget.studio,
                      clock,
                      view,
                      MediaQuery.devicePixelRatioOf(c),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  icon(
                    clock.isAnimating ? I.pause : I.play,
                    clock.isAnimating ? 'Pause' : 'Play',
                    () => setState(() {
                      if (clock.isAnimating) {
                        clock.stop();
                      } else {
                        start();
                      }
                    }),
                  ),
                  Expanded(
                    child: AnimatedBuilder(
                      animation: clock,
                      builder: (_, _) => Slider(
                        value: clock.value,
                        onChanged: (v) => setState(() => clock.value = v),
                      ),
                    ),
                  ),
                  Text(
                    '${(widget.studio.move.duration / speed).toStringAsFixed(1)} s',
                  ),
                ],
              ),
              Row(
                children: [
                  Flexible(
                    child: picker(
                      c,
                      'Camera',
                      const [
                        'Current view',
                        'Front',
                        'Feet',
                        'Side',
                        'Behind',
                        'Above',
                      ],
                      angle,
                      (v) => setState(() {
                        angle = v;
                        if (angle == 'Current view') {
                          view.cameraFrom(current);
                        } else {
                          view.preset(angle);
                        }
                      }),
                    ),
                  ),
                  gap,
                  rates(
                    speed,
                    (v) => setState(() {
                      speed = v;
                      if (clock.isAnimating) start();
                    }),
                    speeds: viewSpeeds,
                  ),
                ],
              ),
              gap,
              Wrap(
                spacing: 8,
                children: [
                  toggle(
                    'Footprints',
                    I.footprints,
                    view.footprints,
                    (v) => view.footprints = v,
                  ),
                  toggle(
                    'Guides',
                    I.compass,
                    view.guides,
                    (v) => view.guides = v,
                  ),
                  toggle(
                    'Defender',
                    I.shield,
                    view.defender,
                    (v) => view.defender = v,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OverflowBar(
                spacing: 8,
                alignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: Text(c.tr('Cancel')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, (view.copy(), speed)),
                    child: Text(c.tr('Export MP4')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Preview extends CustomPainter {
  final Studio studio;
  final AnimationController clock;
  final Orbit view;
  final double ratio;
  _Preview(this.studio, this.clock, this.view, this.ratio)
    : super(repaint: clock);
  @override
  void paint(Canvas canvas, Size size) => studio.paint(
    canvas,
    size,
    clock.value * studio.move.duration,
    ratio,
    preview: view,
  );
  @override
  bool shouldRepaint(_Preview old) => true;
}
