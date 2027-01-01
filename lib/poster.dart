import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import 'court.dart';
import 'floors.dart';
import 'model.dart';

/// The shapes of a picture or video.
enum Shape {
  wide('Wide', Size(1920, 1080)),
  square('Square', Size(1080, 1080)),
  tall('Vertical', Size(1080, 1920));

  final String label;
  final Size size;
  const Shape(this.label, this.size);
}

const _dark = Color(0xff101714), _soft = Color(0xff4c5853);

TextPainter _words(
  String text,
  double size,
  double width, {
  Color color = _dark,
  bool title = true,
  int lines = 2,
}) => TextPainter(
  text: TextSpan(
    text: text,
    style: TextStyle(
      fontFamily: title ? 'Bricolage' : 'Figtree',
      fontSize: size,
      height: 1.2,
      color: color,
      fontWeight: title ? FontWeight.w700 : FontWeight.w500,
    ),
  ),
  textAlign: TextAlign.center,
  textDirection: TextDirection.ltr,
  maxLines: lines,
  ellipsis: '…',
)..layout(maxWidth: width);

/// The room a play needs around its court, so that nobody is cut off.
double airOf(Play play) => outside(play) ? CourtView.roomy : 0;

/// A tall picture has room above and below a half court: the name of the play
/// goes there, and what the slide is about. Close to the court, since captions
/// have their place at the edges.
void paintNames(Canvas c, Size size, Play play, Stage slide) {
  final court = play.full && size.width <= size.height ? 29.4 : 15.4;
  final tall = CourtView(size, play.full, air: airOf(play)).scale * court;
  final room = (size.height - tall) / 2;
  if (room < size.height * .16) return;
  final ground = Floors.all[play.look.floor];
  final deep = ground?.deep ?? false;
  final ink = deep ? white : _dark, soft = deep ? white : _soft;
  final width = size.width * .86, unit = size.width;
  // An option stands on a line of its own.
  final whole = play.name, cut = whole.length - play.view.length - 3;
  final name = _words(
    play.view.isEmpty ? whole : '${whole.substring(0, cut)}\n${play.view}',
    unit * .062,
    width,
    color: ink,
    lines: play.view.isEmpty ? 2 : 3,
  );
  name.paint(
    c,
    Offset((size.width - name.width) / 2, room - unit * .035 - name.height),
  );
  name.dispose();
  var y = room + tall + unit * .035;
  for (final (text, font, title) in [
    (slide.name.trim(), .046, true),
    (slide.description.trim(), .032, false),
  ]) {
    if (text.isEmpty) continue;
    final t = _words(
      text,
      unit * font,
      width,
      color: title ? ink : soft,
      title: title,
      lines: title ? 1 : 3,
    );
    t.paint(c, Offset((size.width - t.width) / 2, y));
    y += t.height + unit * .012;
    t.dispose();
  }
}

/// One slide as the editor shows it, in any shape.
void paintSlide(Canvas c, Size size, Play play, int index) {
  final slide = play.slides[index];
  c.save();
  c.clipRect(Offset.zero & size);
  Floor(play.look, play.full, false, false, air: airOf(play)).paint(c, size);
  c.restore();
  Board(play, TransitionPlan(slide), air: airOf(play)).paint(c, size);
  paintNames(c, size, play, slide);
}

/// The name of what comes next, in the middle of a darkened picture.
void paintTitle(Canvas c, Size size, String text, double show) {
  c.drawRect(
    Offset.zero & size,
    Paint()..color = _dark.withValues(alpha: .62 * show),
  );
  final t = _words(
    text,
    size.shortestSide * .085,
    size.width * .84,
    color: white.withValues(alpha: show),
    lines: 3,
  );
  t.paint(c, Offset((size.width - t.width) / 2, (size.height - t.height) / 2));
  t.dispose();
}

/// The whole play in one picture: every slide with its number and name.
void paintPlay(Canvas c, Size size, Play play) {
  c.drawRect(Offset.zero & size, Paint()..color = white);
  final unit = size.shortestSide, edge = unit * .04, n = play.slides.length;
  var name = _words(play.name, unit * .055, size.width - 2 * edge, lines: 1);
  // A long name gets smaller before it is cut: an option stands at its end.
  for (var k = .9; name.didExceedMaxLines && k > .55; k -= .1) {
    name.dispose();
    name = _words(play.name, unit * .055 * k, size.width - 2 * edge, lines: 1);
  }
  name.paint(c, Offset((size.width - name.width) / 2, edge * .8));
  final top = edge * .8 + name.height + edge * .6;
  name.dispose();
  final area = Rect.fromLTRB(
    edge,
    top,
    size.width - edge,
    size.height - edge * .7,
  );
  final air = airOf(play);
  final between = unit * .022;
  // The split that gives the largest pictures, each with its line of text.
  var wide = 0.0, across = 1, ratio = 1.0;
  double line(double w) => max(w * .085, unit * .02);
  for (var k = 1; k <= n; k++) {
    final down = (n / k).ceil();
    final cell = (area.width - between * (k - 1)) / k;
    final room = (area.height - between * (down - 1)) / down;
    // A full court lies down or stands up, whichever shows more of it.
    for (final r
        in play.full ? const [29.4 / 16.4, 16.4 / 29.4] : const [16.4 / 15.4]) {
      // The text takes a part of the width in height.
      final w = min(cell, room / (1 / r + .085));
      if (w * w / r > wide * wide / ratio + 1) {
        (wide, across, ratio) = (w, k, r);
      }
    }
  }
  final down = (n / across).ceil(), high = wide / ratio + line(wide);
  final block = Size(
    wide * across + between * (across - 1),
    high * down + between * (down - 1),
  );
  final from =
      area.topLeft +
      Offset(
        (area.width - block.width) / 2,
        max(0, (area.height - block.height) / 2),
      );
  for (final (i, slide) in play.slides.indexed) {
    final at =
        from +
        Offset(
          (i % across) * (wide + between),
          (i ~/ across) * (high + between),
        );
    final picture = Size(wide, wide / ratio);
    c.save();
    c.translate(at.dx, at.dy);
    c.save();
    c.clipRRect(
      RRect.fromRectAndRadius(
        Offset.zero & picture,
        Radius.circular(unit * .012),
      ),
    );
    c.save();
    Floor(play.look, play.full, false, false, air: air).paint(c, picture);
    c.restore();
    Board(play, TransitionPlan(slide), air: air).paint(c, picture);
    c.restore();
    final t = _words(
      [
        '${i + 1}',
        if (slide.name.trim().isNotEmpty) slide.name.trim(),
      ].join('  '),
      line(wide) * .62,
      wide,
      lines: 1,
    );
    t.paint(c, Offset(0, picture.height + line(wide) * .12));
    t.dispose();
    c.restore();
  }
}

/// Draws a picture and packs it as PNG.
Future<List<int>> png(Size size, void Function(Canvas c) paint) async {
  final r = ui.PictureRecorder();
  paint(Canvas(r));
  final p = r.endRecording();
  final image = await p.toImage(size.width.round(), size.height.round());
  p.dispose();
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
