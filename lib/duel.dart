import 'dart:math';
import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/painting.dart';
import 'arena.dart';
import 'footwork.dart';
import 'language.dart';
import 'model.dart';
import 'studio.dart';

/// Two moves in one picture, at the same step and from the same camera.
class Duel extends Closeup {
  final Exercise left, right;
  final Orbit orbit;
  final Language language;

  /// Both start every step together, or simply run at their own pace.
  bool together;

  /// The second is the first done wrong, so they say so and share a camera.
  final bool wrong;

  /// The loaded scene of the page that opened this one.
  final Studio? host;

  late final halves = [_Half(this, left), _Half(this, right)];

  Duel(
    this.left,
    this.right,
    this.orbit, {
    this.together = true,
    this.wrong = false,
    this.host,
    this.language = Language.english,
    super.speed,
    super.dark,
  });

  int get count => max(left.steps.length, right.steps.length);
  double _seconds(int k) => [
    left,
    right,
  ].map((m) => k < m.steps.length ? m.steps[k].seconds : 0.0).reduce(max);

  /// When step [k] begins for both.
  double start(int k) {
    var t = 0.0;
    for (int i = 0; i < k; i++) {
      t += _seconds(i);
    }
    return t;
  }

  @override
  double get length =>
      together ? start(count) : max(left.duration, right.duration);

  /// The step on screen at [t], as counted by the longer of the two.
  int step(double t) {
    if (!together) {
      return (left.duration >= right.duration ? left : right).index(t);
    }
    var end = 0.0;
    for (int k = 0; k < count; k++) {
      end += _seconds(k);
      if (t < end - 1e-8) return k;
    }
    return count - 1;
  }

  /// The moment of [move] that is shown at [t]. A shorter one waits at its end.
  double moment(Exercise move, double t) {
    if (!together) return min(t, move.duration);
    final k = step(t);
    if (k >= move.steps.length) return move.duration;
    final u = ((t - start(k)) / _seconds(k)).clamp(0.0, 1.0);
    return min(move.duration, move.at(k) + u * move.steps[k].seconds);
  }

  /// Side by side where there is room, otherwise one above the other.
  static List<Rect> split(Size area) {
    if (area.width >= area.height * 1.05) {
      final w = (area.width - 3) / 2;
      return [
        Rect.fromLTWH(0, 0, w, area.height),
        Rect.fromLTWH(w + 3, 0, w, area.height),
      ];
    }
    final h = (area.height - 3) / 2;
    return [
      Rect.fromLTWH(0, 0, area.width, h),
      Rect.fromLTWH(0, h + 3, area.width, h),
    ];
  }

  @override
  Orbit get view => orbit;
  @override
  (double, Orbit) get shot => (0, orbit);
  @override
  (Offset, double) get site => halves.first.site;
  @override
  Play get cast => halves.first.cast;
  @override
  Arena arena(Orbit v) => host?.arena(v) ?? super.arena(v);
  @override
  Listenable get wake => host?.wake ?? super.wake;
  @override
  bool ready(String style) => host?.ready(style) ?? super.ready(style);

  @override
  void paint(
    Canvas canvas,
    Size area,
    double t,
    double ratio, {
    Orbit? preview,
  }) {
    for (final (i, r) in split(area).indexed) {
      final half = halves[i];
      canvas
        ..save()
        ..translate(r.left, r.top)
        ..clipRect(Offset.zero & r.size);
      half.paint(canvas, r.size, moment(half.move, t), ratio, preview: preview);
      _title(canvas, r, i, area);
      canvas.restore();
    }
  }

  void _title(Canvas c, Rect r, int i, Size area) {
    final k = (area.shortestSide / 540).clamp(.82, 2.4);
    final text = TextPainter(
      text: TextSpan(
        text: wrong
            ? language.tr(i == 0 ? 'Correct' : 'Mistake')
            : halves[i].move.name,
        style: TextStyle(
          fontFamily: 'Figtree',
          fontSize: 15 * k,
          fontWeight: FontWeight.w700,
          color: const Color(0xffffffff),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: r.width * .5);
    final box = Rect.fromLTWH(
      // Opposite the weight, clear of the ball and of the controls.
      r.width - text.width - 36 * k,
      r.height - 40 * k,
      text.width + 24 * k,
      28 * k,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(14 * k)),
      Paint()
        ..color = !wrong
            ? const Color(0xe619302e)
            : i == 0
            ? const Color(0xff1b6b4a)
            : const Color(0xffc9352b),
    );
    text
      ..paint(c, box.center - Offset(text.width / 2, text.height / 2))
      ..dispose();
  }
}

class _Half extends Studio {
  final Duel duel;
  _Half(this.duel, Exercise move)
    : super(move, duel.orbit, language: duel.language);
  @override
  Arena arena(Orbit v) => duel.arena(v);
  @override
  FloorView camera(Size area, double t, Orbit orbit, StudyFrame frame) {
    if (!duel.wrong || move == duel.left) {
      return super.camera(area, t, orbit, frame);
    }
    // From exactly where the right way is seen, or a slide would not show.
    final right = duel.left, k = move.index(t);
    final at = k >= right.steps.length
        ? right.duration
        : right.at(k) +
              ((t - move.at(k)) / move.steps[k].seconds).clamp(0.0, 1.0) *
                  right.steps[k].seconds;
    return FloorView.at(
      right,
      orbit,
      area,
      Study(right, mirrored: orbit.mirrored).sample(at, defender: false),
    );
  }
}
