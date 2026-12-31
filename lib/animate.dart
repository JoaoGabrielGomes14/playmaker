part of 'main.dart';

/// Where to watch the 3D animation from: tap a side or corner of the court.
class Seats extends StatelessWidget {
  final bool full;
  final Seat value;
  final ValueChanged<Seat> pick;
  final double cell;
  const Seats(this.full, this.value, this.pick, {this.cell = 44, super.key});
  @override
  Widget build(BuildContext c) => SizedBox.square(
    dimension: cell * 3,
    child: Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: cell * (full ? .95 : .72),
              vertical: cell * .72,
            ),
            child: CustomPaint(
              painter: _Plan(full, c.colors.outline, c.colors.primary),
            ),
          ),
        ),
        for (final v in Seat.all(full))
          Positioned(
            left: (v.across + 1) * cell,
            top: (v.down + 1) * cell,
            width: cell,
            height: cell,
            child: Semantics(
              button: true,
              selected: v.name == value.name,
              child: Tooltip(
                message: c.tr(v.name),
                child: InkResponse(
                  onTap: () => pick(v),
                  radius: cell / 2,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: cell * .6,
                      height: cell * .6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: v.name == value.name
                            ? c.colors.primary
                            : c.colors.surface,
                        border: Border.all(
                          color: v.name == value.name
                              ? c.colors.primary
                              : c.colors.outline,
                        ),
                      ),
                      child: Transform.rotate(
                        // Each arrow points at the court.
                        angle: math.atan2(-v.across * 1.0, v.down * 1.0),
                        child: Icon(
                          I.arrowUp,
                          size: cell * .34,
                          color: v.name == value.name
                              ? c.colors.onPrimary
                              : c.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

// A tiny court with its hoop at the top.
class _Plan extends CustomPainter {
  final bool full;
  final Color line, hoop;
  _Plan(this.full, this.line, this.hoop);
  @override
  void paint(Canvas c, Size s) {
    final pen = stroke(line, 1.3), area = Offset.zero & s;
    c.drawRRect(RRect.fromRectAndRadius(area, const Radius.circular(3)), pen);
    final w = s.width / 15, r = w * 1.8;
    void half() {
      c.drawRect(Rect.fromLTWH(w * 5.05, 0, w * 4.9, w * 5.8), pen);
      c.drawCircle(Offset(w * 7.5, w * 1.6), w * .9, fill(hoop));
    }

    half();
    if (full) {
      c.drawLine(area.centerLeft, area.centerRight, pen);
      c.drawCircle(area.center, r, pen);
      c.save();
      c.translate(s.width, s.height);
      c.rotate(math.pi);
      half();
      c.restore();
    } else {
      c.drawArc(
        Rect.fromCircle(center: area.bottomCenter, radius: r),
        math.pi,
        math.pi,
        false,
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_Plan old) => old.line != line || old.full != full;
}

/// The looks of the 3D view, by name.
const styles = [('Classic', ''), ('Cinema', Look.cinema)];

/// Switches between the looks of the 3D view.
class Styles extends StatelessWidget {
  final String value;
  final ValueChanged<String> pick;

  /// Whether a look can be shown right away.
  final bool Function(String)? ready;

  /// Flat enough for a bar.
  final bool low;
  const Styles(
    this.value,
    this.pick, {
    this.ready,
    this.low = false,
    super.key,
  });
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.all(3),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (name, id) in styles)
          Semantics(
            button: true,
            selected: id == value,
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: ready == null || ready!(id) ? () => pick(id) : null,
              child: Container(
                constraints: BoxConstraints(
                  minHeight: low ? (c.touch ? 36 : 30) : 40,
                  minWidth: 72,
                ),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: id == value ? c.colors.primary : Colors.transparent,
                ),
                child: Text(
                  c.tr(name),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: id == value
                        ? c.colors.onPrimary
                        : c.colors.onSurface.withValues(
                            alpha: ready == null || ready!(id) ? 1 : .45,
                          ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Asks where the camera of a 3D video stands, and which look it shows.
Future<(Seat, String, Shape)?> askSeat(BuildContext c, Play play) {
  final full = play.full;
  var view = Seat.first(full), style = play.look.style, shape = Shape.wide;
  return showDialog<(Seat, String, Shape)>(
    context: c,
    builder: (d) => StatefulBuilder(
      builder: (d, set) => AlertDialog(
        title: heading(c.tr('Watch from where?'), 20, 3),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Seats(full, view, (v) => set(() => view = v), cell: 64),
              const SizedBox(height: 12),
              label(view.name),
              const SizedBox(height: 16),
              Styles(style, (v) => set(() => style = v)),
              const SizedBox(height: 12),
              shapes(d, shape, (v) => set(() => shape = v)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(c.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, (view, style, shape)),
            child: Text(c.tr('Make video')),
          ),
        ],
      ),
    ),
  );
}

/// The 3D picture of a [Playback], with a camera that glides between seats.
/// Lets a scene grow simpler on a device that cannot keep up.
mixin _Paced<T extends StatefulWidget> on State<T> {
  Arena? get scene;
  bool get running;

  /// When the last frame of a running playback was shown, and of which scene.
  int? _shown;
  Arena? _of;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_timings);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_timings);
    super.dispose();
  }

  void _timings(List<FrameTiming> frames) {
    final arena = scene;
    if (!mounted || arena == null || !arena.adapts) return;
    if (_of != arena) _shown = null;
    _of = arena;
    for (final frame in frames) {
      final at = frame.timestampInMicroseconds(FramePhase.vsyncStart);
      final before = _shown;
      _shown = running ? at : null;
      arena.sampleFrame(
        frame.buildDuration,
        frame.rasterDuration,
        before == null || _shown == null
            ? null
            : Duration(microseconds: at - before),
      );
    }
  }
}

/// The close view of Footwork and Ball Handling, following a clock.
class CloseupView extends StatefulWidget {
  final Closeup stage;
  final AnimationController clock;
  const CloseupView(this.stage, this.clock, {super.key});
  @override
  State<CloseupView> createState() => _CloseupView();
}

class _CloseupView extends State<CloseupView> with _Paced {
  @override
  Arena get scene => widget.stage.arena(widget.stage.view);
  @override
  bool get running => widget.clock.isAnimating;
  @override
  Widget build(BuildContext c) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _CloseupLens(
        widget.stage,
        widget.clock,
        math.min(2, MediaQuery.devicePixelRatioOf(c)),
      ),
    ),
  );
}

class _CloseupLens extends CustomPainter {
  final Closeup stage;
  final AnimationController clock;
  final double ratio;
  _CloseupLens(this.stage, this.clock, this.ratio)
    : super(repaint: Listenable.merge([clock, stage.wake]));
  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide > 1) {
      Bench.view.start();
      stage.paint(canvas, size, clock.value * stage.length, ratio);
      Bench.view.stop();
    }
  }

  @override
  bool shouldRepaint(_CloseupLens old) => true;
}

/// Plays again from the start.
Widget repeatButton(BuildContext c, bool on, VoidCallback tap) => IconButton(
  tooltip: c.tr('Repeat'),
  isSelected: on,
  style: IconButton.styleFrom(
    backgroundColor: on ? c.colors.primaryContainer : null,
    foregroundColor: on ? c.colors.primary : c.colors.onSurfaceVariant,
  ),
  onPressed: tap,
  icon: const Icon(I.repeat, size: 18),
);

/// A small plate over a 3D view.
Widget plate(BuildContext c, Widget child) => Material(
  color: c.colors.surface.withValues(alpha: .94),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
    side: BorderSide(color: c.colors.outlineVariant),
  ),
  clipBehavior: Clip.antiAlias,
  child: child,
);

/// The cameras, the zoom and the two styles over a close view. Narrow screens
/// put the styles below.
class ViewBar extends StatelessWidget {
  final Closeup stage;

  /// Every change of the view goes through here, so that it is kept.
  final void Function(VoidCallback) change;
  final Map<String, IconData> cameras;
  final ValueChanged<String> look;
  final ValueChanged<String> restyle;
  final Widget? leading;
  final List<Widget> actions;
  const ViewBar(
    this.stage, {
    required this.change,
    required this.cameras,
    required this.look,
    required this.restyle,
    this.leading,
    this.actions = const [],
    super.key,
  });
  @override
  Widget build(BuildContext c) {
    final view = stage.view, high = c.touch ? 42.0 : 36.0;
    void zoom(double by) =>
        change(() => view.zoom = (view.zoom * by).clamp(.65, 3.6));
    final look = plate(
      c,
      // A choice made while the other style still loads shows once it is ready.
      Styles(view.style, restyle, low: true),
    );
    return LayoutBuilder(
      builder: (_, box) {
        final wide = box.maxWidth > (leading == null ? 420 : 600);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (leading case final first?) ...[
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * .48),
                    child: FittedBox(fit: BoxFit.scaleDown, child: first),
                  ),
                  const SizedBox(width: 6),
                ],
                plate(
                  c,
                  SizedBox(
                    height: high,
                    child: choiceMenu('Camera', I.video, cameras, this.look),
                  ),
                ),
                if (wide) ...[const SizedBox(width: 6), look],
                const SizedBox(width: 6),
                Expanded(
                  child: !c.touch || actions.isNotEmpty
                      ? Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: plate(
                              c,
                              SizedBox(
                                height: high,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!c.touch) ...[
                                      icon(
                                        I.zoomOut,
                                        'Zoom out',
                                        () => zoom(1 / 1.2),
                                      ),
                                      icon(
                                        I.zoomIn,
                                        'Zoom in',
                                        () => zoom(1.2),
                                      ),
                                    ],
                                    ...actions,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        )
                      : const SizedBox(),
                ),
              ],
            ),
            if (!wide) ...[
              const SizedBox(height: 6),
              // Long names on the narrowest phones.
              FittedBox(fit: BoxFit.scaleDown, child: look),
            ],
          ],
        );
      },
    );
  }
}

class ArenaView extends StatefulWidget {
  final Arena arena;
  final Animation<double> clock;
  final Seat view;
  const ArenaView(this.arena, this.clock, this.view, {super.key});
  @override
  State<ArenaView> createState() => _ArenaView();
}

class _ArenaView extends State<ArenaView>
    with SingleTickerProviderStateMixin, _Paced {
  @override
  Arena get scene => widget.arena;
  @override
  bool get running => widget.clock.isAnimating;
  late final glide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: 1,
  );
  late var from = widget.view.angles(widget.arena.play.full), to = from;
  (double, double) get now {
    final t = Curves.easeInOutCubic.transform(glide.value);
    return (from.$1 + (to.$1 - from.$1) * t, from.$2 + (to.$2 - from.$2) * t);
  }

  @override
  void didUpdateWidget(ArenaView old) {
    super.didUpdateWidget(old);
    if (old.view.name == widget.view.name) return;
    from = now;
    final (turn, tilt) = widget.view.angles(widget.arena.play.full);
    // The short way round.
    to = (from.$1 + wrap(turn - from.$1), tilt);
    glide.forward(from: 0);
  }

  @override
  void dispose() {
    glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _Lens(
        widget.arena,
        () => widget.arena.acting.total * widget.clock.value,
        () => now,
        // Never more pixels than a phone can fill sixty times a second.
        math.min(MediaQuery.devicePixelRatioOf(c), 2),
        Listenable.merge([widget.clock, glide, widget.arena.wake]),
      ),
    ),
  );
}

class _Lens extends CustomPainter {
  final Arena arena;
  final double Function() time;
  final (double, double) Function() angles;
  final double ratio;
  _Lens(this.arena, this.time, this.angles, this.ratio, Listenable repaint)
    : super(repaint: repaint);
  @override
  void paint(Canvas c, Size size) {
    Bench.view.start();
    arena.paint(c, size, time(), angles(), pixelRatio: ratio);
    Bench.view.stop();
  }

  @override
  bool shouldRepaint(_Lens old) => old.arena != arena || old.ratio != ratio;
}
