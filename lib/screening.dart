import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/painting.dart';
import 'arena.dart';
import 'duel.dart';
import 'footage.dart';
import 'footwork.dart';
import 'language.dart';
import 'model.dart';
import 'studio.dart';

/// A real video and a move in one picture, on one clock.
class Screening extends Closeup {
  final Exercise move;
  final Footage footage;
  final Reel reel;
  final Orbit orbit;
  final Language language;

  /// The loaded scene of the page that opened this one.
  final Studio? host;

  /// Each on its own moment, while the coach lines them up.
  (double clip, double move)? apart;

  /// How close the video is seen, and how far it is pushed aside, as a part
  /// of its half.
  double zoom;
  Offset shift;
  late final _half = _Half(this);

  Screening(
    this.move,
    this.footage,
    this.reel,
    this.orbit, {
    this.host,
    this.zoom = 1,
    this.shift = Offset.zero,
    this.language = Language.english,
    super.speed,
    super.dark,
  });

  Pairing get pairing => Pairing(footage, reel.length, move.duration);
  @override
  double get length => pairing.length;
  double clipAt(double t) => apart?.$1 ?? pairing.inClip(t);
  double moveAt(double t) => apart?.$2 ?? pairing.inMove(t);

  @override
  Orbit get view => orbit;
  @override
  (double, Orbit) get shot => (0, orbit);
  @override
  (Offset, double) get site => _half.site;
  @override
  Play get cast => _half.cast;
  @override
  Arena arena(Orbit v) => host?.arena(v) ?? super.arena(v);
  @override
  Listenable get wake =>
      Listenable.merge([host?.wake ?? super.wake, reel.arrived]);
  @override
  bool ready(String style) => host?.ready(style) ?? super.ready(style);

  /// Pushes the video by [by] within a half of [size], never out of it.
  void push(Offset by, Size size) {
    final most = (zoom - 1) / 2;
    shift = Offset(
      (shift.dx + by.dx / size.width).clamp(-most, most),
      (shift.dy + by.dy / size.height).clamp(-most, most),
    );
  }

  @override
  Future<ui.Image> draw(double t, int width, int height) async {
    await reel.load(reel.index(clipAt(t * length)));
    return super.draw(t, width, height);
  }

  @override
  void paint(
    Canvas canvas,
    Size area,
    double t,
    double ratio, {
    Orbit? preview,
  }) {
    final [left, right] = Duel.split(area);
    canvas
      ..save()
      ..translate(right.left, right.top)
      ..clipRect(Offset.zero & right.size);
    _half.paint(canvas, right.size, moveAt(t), ratio, preview: preview);
    canvas.restore();
    final now = reel.index(clipAt(t));
    for (int i = now; i < now + 6; i++) {
      if (!reel.holds(i)) reel.load(i);
    }
    canvas
      ..save()
      ..clipRect(left)
      ..drawRect(left, Paint()..color = const Color(0xff101514));
    if (reel.peek(now) case final picture?) {
      final w = picture.width.toDouble(), h = picture.height.toDouble();
      final k = min(left.width / w, left.height / h) * zoom;
      final middle =
          left.center + Offset(shift.dx * left.width, shift.dy * left.height);
      canvas.translate(middle.dx, middle.dy);
      if (footage.mirrored) canvas.scale(-1, 1);
      canvas.drawImageRect(
        picture,
        Offset.zero & Size(w, h),
        Rect.fromCenter(center: Offset.zero, width: w * k, height: h * k),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    canvas.restore();
  }
}

class _Half extends Studio {
  final Screening screening;
  _Half(this.screening)
    : super(screening.move, screening.orbit, language: screening.language);
  @override
  Arena arena(Orbit v) => screening.arena(v);
}
