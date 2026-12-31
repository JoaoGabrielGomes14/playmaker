part of 'main.dart';

/// The editor clock is paused while this dialog borrows its loaded court.
/// Only the returned snapshot is used to prepare the offline recording.
class FilmDialog extends StatefulWidget {
  /// Draws the scene at a moment, from 0 to 1, as it will be in the video.
  final void Function(Canvas c, Size size, double at, double ratio, Orbit view)
  draw;
  final double length, position, speed;
  final Orbit view;
  final bool guides;
  final List<String> cameras;

  /// The styles the preview can show.
  final bool Function(String)? ready;
  const FilmDialog(
    this.draw,
    this.length,
    this.view,
    this.position,
    this.speed, {
    this.guides = true,
    this.ready,
    this.cameras = const ['Front', 'Feet', 'Side', 'Behind', 'Above'],
    super.key,
  });
  @override
  State<FilmDialog> createState() => _FilmDialog();
}

class _FilmDialog extends State<FilmDialog>
    with SingleTickerProviderStateMixin {
  late final current = widget.view;
  late final view = current.copy();
  late double speed = widget.speed;
  Shape shape = Shape.wide;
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
      microseconds: (widget.length * 1000000 / speed).round(),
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
              // As high for every shape, so that nothing below jumps about.
              AspectRatio(
                aspectRatio: shape == Shape.wide ? 16 / 9 : 1,
                child: Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AspectRatio(
                      aspectRatio: shape.size.aspectRatio,
                      child: CustomPaint(
                        painter: _Preview(
                          widget.draw,
                          clock,
                          view,
                          MediaQuery.devicePixelRatioOf(c),
                        ),
                      ),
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
                  Text('${(widget.length / speed).toStringAsFixed(1)} s'),
                ],
              ),
              Row(
                children: [
                  Flexible(
                    child: picker(
                      c,
                      'Camera',
                      ['Current view', ...widget.cameras],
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
              Center(child: shapes(c, shape, (v) => setState(() => shape = v))),
              gap,
              Center(
                child: Styles(
                  view.style,
                  (v) => setState(() => view.style = v),
                  ready: widget.ready,
                ),
              ),
              if (widget.guides) ...[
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
              ],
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
                    onPressed: () =>
                        Navigator.pop(c, (view.copy(), speed, shape)),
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
  final void Function(Canvas, Size, double, double, Orbit) draw;
  final AnimationController clock;
  final Orbit view;
  final double ratio;
  _Preview(this.draw, this.clock, this.view, this.ratio)
    : super(repaint: clock);
  @override
  void paint(Canvas canvas, Size size) =>
      draw(canvas, size, clock.value, ratio, view);
  @override
  bool shouldRepaint(_Preview old) => true;
}
