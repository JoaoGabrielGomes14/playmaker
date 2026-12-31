import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'model.dart' show Json;

/// A short line on the picture that says what the slide is about. Not a
/// subtitle of anyone talking: an explanation of the action.
class Caption {
  String text;

  /// Where it stands: [auto], [top] or [bottom].
  String at;

  /// Seconds the end of the slide is held so that the line can be read. Only
  /// ever set when the coach agrees.
  double hold;
  Caption(this.text, {this.at = auto, this.hold = 0});
  static const auto = '', top = 'top', bottom = 'bottom';
  bool get empty => text.trim().isEmpty;

  /// Reads the caption stored with a slide, or null when it has none. Older
  /// files have none.
  static Caption? read(Json j) {
    final text = j['caption'];
    if (text is! String || text.trim().isEmpty) return null;
    final at = j['captionAt'];
    final hold = j['captionHold'];
    return Caption(
      text,
      at: at == top || at == bottom ? at : auto,
      hold: hold is num ? hold.toDouble().clamp(0, 10) : 0,
    );
  }

  /// The fields a slide adds to its own when it has a caption.
  static Json write(Caption? c) => c == null || c.empty
      ? const {}
      : {
          'caption': c.text,
          if (c.at != auto) 'captionAt': c.at,
          if (c.hold > 0) 'captionHold': c.hold,
        };

  /// Seconds a coach needs to read [text] once: a moment to notice it, then
  /// about fifteen letters a second.
  static double reading(String text) => .8 + text.trim().length / 15;
}

/// The captions of every slide on one clock, with the holds the coach chose.
/// Times are seconds of playback at the chosen speed, before any hold.
class Captions {
  /// Where each slide starts and ends, and its caption.
  final List<(double, double, Caption?)> slides;

  /// The length of the playback without holds.
  final double length;
  Captions(this.slides, this.length);

  /// The same playback with no captions and no holds.
  Captions.none(this.length) : slides = const [];
  bool get any => slides.any((s) => s.$3 != null);

  /// Seconds added by holds.
  double get held => slides.fold(0, (n, s) => n + (s.$3?.hold ?? 0));
  double get total => length + held;

  /// The moment of the animation shown at [real] seconds of playback, which
  /// stands still while a slide's end is held.
  double content(double real) {
    double shift = 0;
    for (final (_, end, c) in slides) {
      final hold = c?.hold ?? 0;
      if (hold <= 0) continue;
      if (real < end + shift) break;
      if (real < end + shift + hold) return end;
      shift += hold;
    }
    return math.min(length, real - shift);
  }

  /// The first moment of playback that shows [content]: the reverse of
  /// [content].
  double real(double content) {
    double shift = 0;
    for (final (_, end, c) in slides) {
      if (end >= content) break;
      shift += c?.hold ?? 0;
    }
    return content + shift;
  }

  /// When the slide at [index] shows on the playback clock, holds included.
  (double, double) _span(int index) {
    double shift = 0;
    for (int i = 0; i < index; i++) {
      shift += slides[i].$3?.hold ?? 0;
    }
    final (start, end, c) = slides[index];
    return (start + shift, end + shift + (c?.hold ?? 0));
  }

  /// When the slide at [index] is over, its hold included.
  double after(int index) => _span(index).$2;

  /// The caption showing at [real] seconds, how far it has come in (0 to 1)
  /// and the slide it belongs to.
  (Caption, double, int)? at(double real) {
    for (int i = 0; i < slides.length; i++) {
      final c = slides[i].$3;
      if (c == null) continue;
      final (a, b) = _span(i);
      if (real < a - .001 || real > b + .001 || b <= a) continue;
      // In and out in about a sixth of a second, as in the reference reels.
      const fade = .16;
      final show = math.min(
        ((real - a) / fade).clamp(0.0, 1.0),
        ((b - real) / fade).clamp(0.0, 1.0),
      );
      // A slide that starts or ends the playback shows its line fully there.
      final first = a <= .001, last = (b - total).abs() < .001;
      return (
        c,
        math.max(
          show,
          first && real - a < fade
              ? 1.0
              : last && b - real < fade
              ? 1.0
              : 0.0,
        ),
        i,
      );
    }
    return null;
  }
}

/// A playback clock with holds, as the clock of the animation itself: it
/// stands still while a slide's end is held.
class Held extends Animation<double> with AnimationWithParentMixin<double> {
  @override
  final Animation<double> parent;
  final Captions captions;
  Held(this.parent, this.captions);
  @override
  double get value => captions.length <= 0
      ? parent.value
      : captions.content(parent.value * captions.total) / captions.length;
}

const _accent = ui.Color(0xff79d0a8);

/// Paints [c] on a picture of [size], [show] from 0 (gone) to 1 (fully in).
/// A short title in heavy narrow capitals on a dark band, as in the reels,
/// readable on any floor. A second line, after a line break, takes the accent
/// color. [top] says where it stands.
void paintCaption(
  ui.Canvas canvas,
  ui.Size size,
  Caption c,
  double show, {
  required bool top,
}) {
  if (show <= 0 || size.isEmpty) return;
  final ease = Curves.easeOutCubic.transform(show.clamp(0.0, 1.0));
  // About as tall as in the reels, and never wider than a phone allows.
  final font = math.min(size.width * .05, size.height * .058).clamp(15.0, 64.0);
  final lines = c.text.trim().split(RegExp(r'\s*\n\s*'));
  final first = lines.first, rest = lines.skip(1).join(' ');
  TextStyle style(ui.Color color, double scale) => TextStyle(
    fontFamily: 'Bricolage',
    fontSize: font * scale,
    height: 1.02,
    letterSpacing: font * .012,
    color: color,
    fontVariations: const [
      ui.FontVariation('wght', 800),
      ui.FontVariation('wdth', 75),
    ],
    shadows: [
      ui.Shadow(color: const ui.Color(0x99000000), blurRadius: font * .14),
      if (color == _accent)
        ui.Shadow(color: const ui.Color(0x8879d0a8), blurRadius: font * .5),
    ],
  );
  final painter = TextPainter(
    text: TextSpan(
      children: [
        TextSpan(
          text: first.toUpperCase(),
          style: style(const ui.Color(0xffffffff), 1),
        ),
        if (rest.isNotEmpty)
          TextSpan(text: '\n${rest.toUpperCase()}', style: style(_accent, .86)),
      ],
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 4,
    ellipsis: '…',
  )..layout(maxWidth: size.width * .84);
  final pad = EdgeInsets.symmetric(horizontal: font * .55, vertical: font * .3);
  final box = Size(
    painter.width + pad.horizontal,
    painter.height + pad.vertical,
  );
  final margin = math.max(10.0, size.height * .05);
  // Rises a little into place while it comes in, and settles as it goes.
  final lift = (1 - ease) * font * .35;
  final y = top ? margin + lift : size.height - margin - box.height + lift;
  final rect = Offset((size.width - box.width) / 2, y) & box;
  canvas.saveLayer(
    rect.inflate(font),
    ui.Paint()..color = ui.Color.fromRGBO(0, 0, 0, ease),
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect, Radius.circular(font * .28)),
    ui.Paint()..color = const ui.Color(0xb30e1412),
  );
  // A short accent stroke under the title, as in the reels.
  final stroke = font * .9;
  canvas.drawLine(
    Offset(size.width / 2 - stroke / 2, rect.bottom - font * .16),
    Offset(size.width / 2 + stroke / 2, rect.bottom - font * .16),
    ui.Paint()
      ..color = _accent
      ..strokeWidth = math.max(1.5, font * .06)
      ..strokeCap = ui.StrokeCap.round,
  );
  painter.paint(canvas, rect.topLeft + Offset(pad.left, pad.top - font * .05));
  canvas.restore();
  painter.dispose();
}

/// Chooses top or bottom for a caption by where the play is: [spots] are the
/// places that matter during the slide, from 0 to 1 across and down the
/// picture. The top wins a tie, as in the reels.
bool topFree(Iterable<Offset> spots) {
  int up = 0, down = 0;
  for (final s in spots) {
    if (s.dx < -.05 || s.dx > 1.05) continue;
    if (s.dy < .3) up++;
    if (s.dy > .7) down++;
  }
  return up <= down;
}

/// The caption of the moment over any animation. [clock] is the playback
/// clock, holds included, unless [real] gives the seconds of playback some
/// other way. [top] chooses the place of an automatic caption for a slide on
/// a picture of the given size.
class CaptionLayer extends StatelessWidget {
  final Captions captions;
  final Listenable clock;
  final double Function()? real;
  final bool Function(int slide, Size size) top;

  /// Room left free for the buttons over the view.
  final EdgeInsets inset;
  const CaptionLayer(
    this.captions,
    this.clock,
    this.top, {
    this.real,
    this.inset = EdgeInsets.zero,
    super.key,
  });
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Padding(
      padding: inset,
      child: CustomPaint(
        size: Size.infinite,
        painter: _Line(
          captions,
          clock,
          real ?? () => (clock as Animation<double>).value * captions.total,
          top,
        ),
      ),
    ),
  );
}

class _Line extends CustomPainter {
  final Captions captions;
  final Listenable clock;
  final double Function() real;
  final bool Function(int, Size) top;
  _Line(this.captions, this.clock, this.real, this.top) : super(repaint: clock);
  @override
  void paint(ui.Canvas canvas, Size size) {
    final now = captions.at(real());
    if (now == null) return;
    final (c, show, slide) = now;
    paintCaption(
      canvas,
      size,
      c,
      show,
      top: placeOf(c, () => top(slide, size)),
    );
  }

  @override
  bool shouldRepaint(_Line old) => true;
}

/// Holds the end of slides in an editor whose clock is the animation itself:
/// playback stops there for the hold, then [resume] goes on. [length] is the
/// animation in seconds, so that [clock] times it gives the moment.
class Pauses extends ChangeNotifier {
  Captions captions;
  final AnimationController clock;
  final double Function() length;
  final VoidCallback resume;
  int? _holding;
  final _since = Stopwatch();
  Timer? _timer;
  double _last = 0;
  Pauses(this.captions, this.clock, this.length, this.resume) {
    clock.addListener(_tick);
  }

  bool get holding => _holding != null;

  /// Seconds of playback, holds included, for the captions.
  double real() {
    final i = _holding;
    if (i == null) return captions.real(clock.value * length());
    final (_, end, c) = captions.slides[i];
    return captions.real(end) +
        math.min(c!.hold, _since.elapsedMicroseconds / 1e6);
  }

  void _tick() {
    final now = clock.value * length();
    if (clock.isAnimating && _holding == null) {
      for (final (i, (_, end, c)) in captions.slides.indexed) {
        final hold = c?.hold ?? 0;
        if (hold <= 0 || end >= length() - 1e-6) continue;
        if (_last < end - 1e-6 && now >= end - 1e-6) {
          clock.stop();
          // Just short of the end, so the slide stays the current one.
          clock.value = (end - 1e-5) / length();
          _holding = i;
          _since
            ..reset()
            ..start();
          _timer = Timer(Duration(microseconds: (hold * 1e6).round()), () {
            _holding = null;
            _last = end;
            notifyListeners();
            resume();
          });
          notifyListeners();
          break;
        }
      }
    }
    _last = clock.value * length();
  }

  /// Leaves a hold when the coach pauses, scrubs or edits.
  void cancel() {
    _timer?.cancel();
    if (_holding != null) {
      _holding = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    clock.removeListener(_tick);
    super.dispose();
  }
}

/// Whether [c] stands at the top: its own choice, or [auto] when automatic.
bool placeOf(Caption c, bool Function() auto) => switch (c.at) {
  Caption.top => true,
  Caption.bottom => false,
  _ => auto(),
};
