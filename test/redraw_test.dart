import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/arena.dart' show Redraw;

/// Paints like a 3D view whose scene asks for another picture while it paints.
class _Restless extends CustomPainter {
  final Redraw redraw;
  final List<int> paints;
  _Restless(this.redraw, this.paints, Listenable clock)
    : super(repaint: Listenable.merge([clock, redraw]));
  @override
  void paint(Canvas canvas, Size size) {
    paints.add(0);
    redraw.request();
  }

  @override
  bool shouldRepaint(_Restless old) => true;
}

void main() {
  testWidgets(
    'a view that asks to repaint while painting paints once a frame',
    (t) async {
      final redraw = Redraw(), paints = <int>[];
      final clock = AnimationController(
        vsync: const TestVSync(),
        duration: const Duration(seconds: 10),
      );
      await t.pumpWidget(
        RepaintBoundary(
          child: CustomPaint(
            size: const Size(100, 100),
            painter: _Restless(redraw, paints, clock),
          ),
        ),
      );
      clock.repeat();
      paints.clear();
      for (int i = 0; i < 60; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      // One paint for each frame, and at most one more from a late request:
      // before the fix the count grew by one every frame (60 frames, 1830).
      expect(paints.length, inInclusiveRange(60, 61));
      expect(t.takeException(), isNull);
      clock.dispose();
      redraw.dispose();
    },
  );
}
