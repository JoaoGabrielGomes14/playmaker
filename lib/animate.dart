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
  const Styles(this.value, this.pick, {this.ready, super.key});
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
                constraints: const BoxConstraints(minHeight: 40, minWidth: 72),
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
Future<(Seat, String)?> askSeat(BuildContext c, Play play) {
  final full = play.full;
  var view = Seat.first(full), style = play.look.style;
  return showDialog<(Seat, String)>(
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
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(c.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, (view, style)),
            child: Text(c.tr('Make video')),
          ),
        ],
      ),
    ),
  );
}

/// The 3D picture of a [Playback], with a camera that glides between seats.
class ArenaView extends StatefulWidget {
  final Arena arena;
  final Animation<double> clock;
  final Seat view;
  const ArenaView(this.arena, this.clock, this.view, {super.key});
  @override
  State<ArenaView> createState() => _ArenaView();
}

class _ArenaView extends State<ArenaView> with SingleTickerProviderStateMixin {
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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_timings);
  }

  /// When the last frame of a running playback was shown.
  int? _shown;
  void _timings(List<FrameTiming> frames) {
    if (!mounted || !widget.arena.adapts) return;
    for (final frame in frames) {
      final at = frame.timestampInMicroseconds(FramePhase.vsyncStart);
      final before = _shown;
      _shown = widget.clock.isAnimating ? at : null;
      widget.arena.sampleFrame(
        frame.buildDuration,
        frame.rasterDuration,
        before == null || _shown == null
            ? null
            : Duration(microseconds: at - before),
      );
    }
  }

  @override
  void didUpdateWidget(ArenaView old) {
    super.didUpdateWidget(old);
    if (old.arena != widget.arena) _shown = null;
    if (old.view.name == widget.view.name) return;
    from = now;
    final (turn, tilt) = widget.view.angles(widget.arena.play.full);
    // The short way round.
    to = (from.$1 + wrap(turn - from.$1), tilt);
    glide.forward(from: 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeTimingsCallback(_timings);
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
  void paint(Canvas c, Size size) =>
      arena.paint(c, size, time(), angles(), pixelRatio: ratio);
  @override
  bool shouldRepaint(_Lens old) => old.arena != arena || old.ratio != ratio;
}
