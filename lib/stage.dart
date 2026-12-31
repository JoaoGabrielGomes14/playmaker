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
      final at = [
        for (final p in points) Offset(p.dx * size.width, p.dy * size.height),
      ];
      // A light rim keeps every color readable on every floor.
      final rim = color.computeLuminance() > .5
          ? const Color(0x99000000)
          : const Color(0xb3ffffff);
      if (at.length == 1) {
        c
          ..drawCircle(at.single, width * .9, Paint()..color = rim)
          ..drawCircle(at.single, width * .65, Paint()..color = color);
        continue;
      }
      final path = Path()..moveTo(at.first.dx, at.first.dy);
      for (var i = 1; i < at.length - 1; i++) {
        final mid = (at[i] + at[i + 1]) / 2;
        path.quadraticBezierTo(at[i].dx, at[i].dy, mid.dx, mid.dy);
      }
      path.lineTo(at.last.dx, at.last.dy);
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      c
        ..drawPath(
          path,
          pen
            ..color = rim
            ..strokeWidth = width * 1.5,
        )
        ..drawPath(
          path,
          pen
            ..color = color
            ..strokeWidth = width,
        );
    }
  }

  @override
  bool shouldRepaint(InkPainter old) => old.ink != ink;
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
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Every line starts where the finger went down, not where it was
          // first seen to move.
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (d) => ink.begin(part(d.localPosition)),
          onPanUpdate: (d) => ink.extend(part(d.localPosition)),
          onTapUp: (d) => ink.begin(part(d.localPosition)),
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
  const BigButton(
    this.glyph,
    this.tip,
    this.tap, {
    this.main = false,
    this.on = false,
    super.key,
  });
  @override
  Widget build(BuildContext c) => IconButton(
    tooltip: c.tr(tip),
    isSelected: on,
    onPressed: tap,
    iconSize: main ? 34 : 26,
    style: IconButton.styleFrom(
      fixedSize: Size.square(main ? 72 : 56),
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
