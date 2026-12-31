import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/studio.dart';
import 'package:playmaker/video.dart';

class _Check extends Studio {
  _Check()
    : super(
        upUnder(),
        Orbit(angle: 1.26, tilt: .82, zoom: 2.41, mirrored: true),
      );
  late Orbit view;
  late double time;
  var wanted = Shape.wide;
  @override
  void paint(
    Canvas canvas,
    Size area,
    double t,
    double ratio, {
    Orbit? preview,
  }) {
    expect(area.aspectRatio, closeTo(wanted.size.aspectRatio, .001));
    view = preview!.copy();
    time = t;
  }
}

void main() {
  testWidgets(
    'a custom camera survives previews and cancel, then exports the selected settings',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(340, 698);
      addTearDown(t.view.reset);
      final scene = _Check();
      (Orbit, double, Shape)? sent;
      await t.pumpWidget(
        MaterialApp(
          theme: skin(false),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () async {
                sent = await showDialog<(Orbit, double, Shape)>(
                  context: c,
                  builder: (_) => FilmDialog(
                    (canvas, size, at, ratio, view) => scene.paint(
                      canvas,
                      size,
                      at * scene.move.duration,
                      ratio,
                      preview: view,
                    ),
                    scene.move.duration,
                    scene.recordingView(),
                    .4,
                    1,
                  ),
                );
              },
              child: const Text('Movie'),
            ),
          ),
        ),
      );
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f.last);
        await t.tap(f.last);
        await t.pumpAndSettle();
      }

      await tap(find.text('Movie'));
      expect(scene.time, closeTo(scene.move.duration * .4, .00001));
      await tap(find.byTooltip('Camera'));
      await tap(find.text('Feet'));
      expect(scene.view.zoom, (Orbit()..preset('Feet')).zoom);
      await tap(find.text('Guides'));
      await tap(find.text('Cancel'));
      expect(sent, isNull);
      expect(scene.orbit.guides, true);
      await tap(find.text('Movie'));
      await tap(find.byTooltip('Camera'));
      await tap(find.text('Above'));
      await tap(find.byTooltip('Camera'));
      await tap(find.text('Current view'));
      await tap(find.byTooltip('Playback speed'));
      await tap(find.text('0.25×'));
      scene.wanted = Shape.square;
      await tap(find.text('Square'));
      await tap(find.text('Defender'));
      await tap(find.text('Footprints'));
      await tap(find.text('Export MP4'));
      final (view, speed, shape) = sent!;
      expect(shape, Shape.square);
      expect(speed, .25);
      expect([view.angle, view.tilt, view.zoom], [1.26, .82, 2.41]);
      expect(view.defender, true);
      expect(view.footprints, false);
      expect(view.guides, true);
      expect(view.mirrored, true);
      expect(scene.orbit.defender, false);
    },
  );
}
