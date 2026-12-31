part of 'main.dart';

/// The whole screen for the app, for a television or a projector.
abstract final class FullScreen {
  static const _window = MethodChannel('playmaker/window');
  static Future<void> set(bool on) async {
    try {
      if (Platform.isAndroid) {
        await SystemChrome.setEnabledSystemUIMode(
          on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
        );
      } else {
        await _window.invokeMethod('fullscreen', on);
      }
    } catch (_) {
      // It works in the window too.
    }
  }
}

/// Lines drawn over a playback. They are only for the moment: never saved.
class Ink extends ChangeNotifier {
  static const colors = [
    Color(0xffe5383b),
    Color(0xff1769e0),
    Color(0xff101010),
    Color(0xffffd23f),
  ];
  final strokes = <(Color, List<Offset>)>[];
  Color color = colors.first;

  /// Kept as parts of the picture, so they stay in place when it changes size.
  void begin(Offset p) {
    strokes.add((color, [p]));
    notifyListeners();
  }

  void extend(Offset p) {
    if (strokes.isEmpty) return;
    strokes.last.$2.add(p);
    notifyListeners();
  }

  void undo() {
    if (strokes.isEmpty) return;
    strokes.removeLast();
    notifyListeners();
  }

  void clear() {
    strokes.clear();
    notifyListeners();
  }
}

class InkPainter extends CustomPainter {
  final Ink ink;
  InkPainter(this.ink) : super(repaint: ink);
  @override
  void paint(Canvas c, Size size) {
    final width = (size.shortestSide * .009).clamp(3.5, 12.0);
    for (final (color, points) in ink.strokes) {
      scrawl(
        c,
        [for (final p in points) Offset(p.dx * size.width, p.dy * size.height)],
        color,
        width,
      );
    }
  }

  @override
  bool shouldRepaint(InkPainter old) => old.ink != ink;
}

/// Follows one finger, or the mouse, from the first touch on. A second finger
/// or a resting palm does not disturb the line.
class Pen extends StatefulWidget {
  final ValueChanged<Offset> begin, extend;

  /// The system took the touch away.
  final VoidCallback cancel;
  final VoidCallback? end;
  final Widget child;
  const Pen({
    required this.begin,
    required this.extend,
    required this.cancel,
    this.end,
    required this.child,
    super.key,
  });
  @override
  State<Pen> createState() => _Pen();
}

class _Pen extends State<Pen> {
  int? finger;
  @override
  Widget build(BuildContext c) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (e) {
      if (finger != null || e.buttons != kPrimaryButton) return;
      finger = e.pointer;
      widget.begin(e.localPosition);
    },
    onPointerMove: (e) {
      if (e.pointer == finger) widget.extend(e.localPosition);
    },
    onPointerUp: (e) {
      if (e.pointer != finger) return;
      finger = null;
      widget.end?.call();
    },
    onPointerCancel: (e) {
      if (e.pointer != finger) return;
      finger = null;
      widget.cancel();
    },
    child: widget.child,
  );
}

/// The ink over a picture. While [drawing], one finger or the mouse draws.
class InkLayer extends StatelessWidget {
  final Ink ink;
  final bool drawing;
  const InkLayer(this.ink, this.drawing, {super.key});
  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (_, box) {
      Offset part(Offset p) => Offset(
        (p.dx / box.maxWidth).clamp(0.0, 1.0),
        (p.dy / box.maxHeight).clamp(0.0, 1.0),
      );
      final picture = RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: InkPainter(ink)),
      );
      if (!drawing) return IgnorePointer(child: picture);
      return MouseRegion(
        cursor: SystemMouseCursors.precise,
        child: Pen(
          begin: (p) => ink.begin(part(p)),
          extend: (p) => ink.extend(part(p)),
          cancel: ink.undo,
          child: picture,
        ),
      );
    },
  );
}

/// A control that is found at once from across a room.
class BigButton extends StatelessWidget {
  final IconData glyph;
  final String tip;
  final VoidCallback? tap;
  final bool main, on;
  final double size;
  const BigButton(
    this.glyph,
    this.tip,
    this.tap, {
    this.main = false,
    this.on = false,
    this.size = 56,
    super.key,
  });
  @override
  Widget build(BuildContext c) => IconButton(
    tooltip: c.tr(tip),
    isSelected: on,
    onPressed: tap,
    iconSize: main ? 34 : 26,
    style: IconButton.styleFrom(
      fixedSize: Size.square(main ? 72 : size),
      backgroundColor: main
          ? c.colors.primary
          : on
          ? c.colors.primaryContainer
          : c.colors.surfaceContainerHigh,
      foregroundColor: main
          ? c.colors.onPrimary
          : on
          ? c.colors.primary
          : c.colors.onSurface,
      disabledBackgroundColor: c.colors.surfaceContainer,
    ),
    icon: Icon(glyph),
  );
}
