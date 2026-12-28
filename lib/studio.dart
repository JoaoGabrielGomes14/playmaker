import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import 'package:flutter_scene/scene.dart' show PerspectiveCamera;
import 'package:vector_math/vector_math.dart' show Vector3;
import 'arena.dart';
import 'footwork.dart';
import 'model.dart';
import 'video.dart';

const shoes = [Color(0xff087c76), Color(0xffc65929)];

class Orbit {
  double angle, tilt, zoom;
  bool guides, defender, mirrored;
  Orbit({
    this.angle = -.54,
    this.tilt = .25,
    this.zoom = 1,
    this.guides = true,
    this.defender = false,
    this.mirrored = false,
  });
  Orbit copy() => Orbit(
    angle: angle,
    tilt: tilt,
    zoom: zoom,
    guides: guides,
    defender: defender,
    mirrored: mirrored,
  );
  void preset(String view) {
    angle = switch (view) {
      'Side' => pi / 2,
      'Behind' || 'Above' => pi,
      'Feet' => -.42,
      _ => 0,
    };
    tilt = view == 'Above'
        ? 1.54
        : view == 'Feet'
        ? .44
        : .21;
    zoom = view == 'Feet' ? 2.74 : 1;
  }
}

class Studio extends Scenes {
  final Exercise move;
  final Orbit orbit;
  final double speed;
  Arena? _arena;
  Studio(this.move, this.orbit, {this.speed = 1});
  @override
  Future<void> prepare({bool live = false}) async {
    final play = Play('Footwork', look: Look(uniforms: true, floor: 'wood'));
    play.slides.first.items = [
      Piece('Attack', origin, key: 'lead', fill: 0xff185b61),
      Piece(
        'Defense',
        origin - const Offset(0, 1.3),
        key: 'mark',
        fill: 0xff794251,
      ),
    ];
    _arena = await Arena.open(play, dark: false, film: !live, study: true);
  }

  @override
  Size get size => const Size(1920, 1080);
  @override
  double get seconds => move.duration / speed;
  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    final r = ui.PictureRecorder();
    paint(
      Canvas(r),
      Size(width.toDouble(), height.toDouble()),
      t * move.duration,
      1,
    );
    final p = r.endRecording();
    final image = await p.toImage(width, height);
    p.dispose();
    return image;
  }

  @override
  void dispose() => _arena?.dispose();

  void paint(Canvas canvas, Size area, double t, double ratio) {
    final study = Study(move, mirrored: orbit.mirrored);
    final frame = study.sample(t, defender: orbit.defender);
    final footFocus = ((orbit.zoom - 1.25) / 1.4).clamp(0.0, 1.0);
    final yaw = orbit.angle, tilt = orbit.tilt;
    final feet = frame.players.first.foot;
    final mid = (feet[0].sole + feet[1].sole) * .5;
    final target = Vector3(mid.x, 1.14 - .92 * footFocus, mid.z);
    final distance = max(4.45, 3.65 / area.aspectRatio) / orbit.zoom;
    final eye =
        target +
        Vector3(sin(yaw) * cos(tilt), sin(tilt), -cos(yaw) * cos(tilt)) *
            distance;
    final lens = PerspectiveCamera(
      position: eye,
      target: target,
      fovRadiansY: .65,
      fovNear: .04,
      fovFar: 90,
    );
    _arena!.paint(
      canvas,
      area,
      t,
      (yaw, tilt),
      pixelRatio: ratio,
      lens: lens,
      study: frame,
    );
  }
}
