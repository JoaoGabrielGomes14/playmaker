import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/painting.dart';
import 'dart:ui' as ui;
import 'court.dart';
import 'model.dart';
import 'plan.dart';

/// The sizes of paper, in points of 1/72 inch.
enum Paper {
  a4('A4', Size(595.276, 841.89)),
  letter('Letter', Size(612, 792));

  final String label;
  final Size size;
  const Paper(this.label, this.size);

  /// Letter where that is what the printers hold.
  static Paper of(String? country) =>
      const {
        'US',
        'CA',
        'MX',
        'PH',
        'CL',
        'CO',
        'VE',
        'GT',
        'CR',
        'PA',
        'DO',
        'PR', //
      }.contains(country)
      ? letter
      : a4;
}

typedef Sheet = void Function(Canvas c);

const _margin = 34.0, _foot = 26.0;
const _ink = Color(0xff101714), _soft = Color(0xff4c5853);

/// Lays plays and practices out on pages. What it draws is in points, so the
/// preview on the screen and the print are the same.
class Press {
  final Paper paper;

  /// For a black and white printer.
  final bool mono;
  final String Function(String key, [Object? a]) tr;
  final sheets = <Sheet>[];
  Press(this.paper, this.tr, {this.mono = false});

  Size get size => paper.size;
  double get width => size.width - 2 * _margin;
  double get bottom => size.height - _margin - _foot;

  final _marks = <List<Sheet>>[];
  double y = _margin;
  String _title = '';

  void _page() {
    final marks = <Sheet>[];
    _marks.add(marks);
    y = _margin;
    final title = _title, n = _marks.length;
    sheets.add((c) {
      c.drawRect(Offset.zero & size, Paint()..color = white);
      for (final m in marks) {
        m(c);
      }
      final at = size.height - _margin - 10;
      _text(title, 8.5, color: _soft, width: width - 60, lines: 1)
        ..paint(c, Offset(_margin, at))
        ..dispose();
      final number = _text('$n / ${sheets.length}', 8.5, color: _soft);
      number
        ..paint(c, Offset(size.width - _margin - number.width, at))
        ..dispose();
    });
  }

  void _draw(Sheet s) => _marks.last.add(s);

  static TextPainter _text(
    String text,
    double size, {
    double width = double.infinity,
    bool bold = false,
    bool title = false,
    Color color = _ink,
    int? lines,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: title ? 'Bricolage' : 'Figtree',
        fontSize: size,
        height: title ? 1.15 : 1.35,
        color: color,
        fontWeight: title || bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: lines,
    ellipsis: lines == null ? null : '…',
  )..layout(maxWidth: width);

  void _put(TextPainter t, Offset at) => _draw((c) => t.paint(c, at));

  /// Text over the whole width that carries on over as many pages as it needs.
  void _flow(TextPainter t, {double x = _margin}) => _columns([(t, x)]);

  /// Texts beside each other. Lines are never cut: what does not fit any more
  /// carries on in the same column of the next page.
  void _columns(List<(TextPainter, double)> texts) {
    final lines = [for (final (t, _) in texts) t.computeLineMetrics()];
    final done = List.filled(texts.length, 0);
    double top(int i, int line) =>
        lines[i].take(line).fold(0.0, (h, l) => h + l.height);
    while (true) {
      var lowest = y, left = false;
      for (final (i, (t, x)) in texts.indexed) {
        final from = done[i], start = top(i, from);
        var to = from, end = start;
        while (to < lines[i].length &&
            y + end + lines[i][to].height - start <= bottom + .5) {
          end += lines[i][to++].height;
        }
        if (to > from) {
          final at = y;
          _draw((c) {
            c.save();
            c.clipRect(
              Rect.fromLTRB(x - 4, at, x + t.width + 40, at + end - start),
            );
            t.paint(c, Offset(x, at - start));
            c.restore();
          });
          lowest = max(lowest, y + end - start);
          done[i] = to;
        }
        if (to < lines[i].length) left = true;
      }
      y = lowest;
      if (!left) return;
      _page();
    }
  }

  void _slide(Play p, Stage s, Rect r, {required bool tight}) {
    final board = Board(
      p,
      TransitionPlan(s),
      preview: tight,
      names: true,
      mono: mono,
      air: _air(p),
    );
    _draw((c) {
      c.save();
      c.translate(r.left, r.top);
      final shape = RRect.fromRectAndRadius(
        Offset.zero & r.size,
        const Radius.circular(4),
      );
      c.clipRRect(shape);
      c.save();
      CourtView(r.size, p.full, preview: tight, air: _air(p)).apply(c);
      floor(c, p.look, p.full, false, finish: Finish.paper);
      c.restore();
      board.paint(c, r.size);
      c.restore();
      c.drawRRect(
        shape.shift(r.topLeft),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .6
          ..color = const Color(0xffa9b3ae),
      );
    });
  }

  /// Nothing happens near midcourt, so the pictures can be larger. Names
  /// hang below their players and need some of that room.
  static bool _tight(Play p) =>
      !p.full &&
      p.all.every(
        (s) => [
          for (final i in s.items) i.pos,
          for (final l in s.lines) ...l.points,
          for (final i in s.ink) ...i.points,
          for (final h in s.highlights)
            for (final o in [h.a, h.b]) o + Offset(0, h.size * .4),
          ?s.loose,
        ].every((o) => o.dy < (p.names.isEmpty ? 9.6 : 9)),
      );

  /// Room for someone behind the line, only where there is one.
  static double _air(Play p) => outside(p) ? CourtView.roomy : 0;

  static double _ratio(Play p, bool tight) => p.full
      ? 29.4 / 16.4
      : tight
      ? 16.4 / 11.2
      : 16.4 / 15.4;

  static String _words(Stage s) => [
    s.description,
    if (s.caption case final c?) c.text,
  ].where((t) => t.trim().isNotEmpty).join('\n');

  void _heading(String name, String info, String description) {
    final t = _text(name, 22, title: true, width: width);
    _put(t, Offset(_margin, y));
    y += t.height + 2;
    if (info.isNotEmpty) {
      final i = _text(info, 9.5, color: _soft, width: width, lines: 2);
      _put(i, Offset(_margin, y));
      y += i.height;
    }
    if (description.trim().isNotEmpty) {
      y += 4;
      _flow(_text(description.trim(), 10.5, width: width));
    }
    y += 10;
  }

  /// One play from the top of a new page, with all its slides and notes. The
  /// pictures are as large as one page allows. Only very long notes, or many
  /// slides, go on to another one.
  void play(Play p) {
    _title = p.name;
    _page();
    _heading(
      p.name,
      [
        tr(p.full ? 'Full court' : 'Half court'),
        if (p.folder.isNotEmpty) p.folder,
        ...p.tags,
      ].join('  ·  '),
      p.description,
    );
    final tight = _tight(p), ratio = _ratio(p, tight);
    // The main line, then every option with the numbers that follow it.
    final runs = [
      (null, 0, p.slides),
      for (final o in p.options) (o, o.after + 1, o.slides),
    ];
    final n = runs.map((r) => r.$3.length).reduce(max);
    TextPainter fork(Branch o) =>
        _text(o.name, 13, title: true, width: width - 110);
    const between = 14.0, below = 12.0;
    var part = 1.0;
    (double, double, double) shape(int columns) {
      var w = (width - between * (columns - 1)) / columns;
      final h = min(w / ratio, (size.height - 2 * _margin) * .56);
      if (w / ratio > h) w = h * ratio;
      return (w * part, h * part, (width - between * (columns - 1)) / columns);
    }

    TextPainter title(int i, Stage s, double font, double w) {
      final name = s.name.trim();
      return _text(
        name.isEmpty ? '${i + 1}' : '${i + 1}  $name',
        font + 1,
        bold: true,
        width: w,
      );
    }

    double row(List<Stage> slides, int from, int columns, double font) {
      final (_, h, w) = shape(columns);
      var words = 0.0;
      for (var i = from; i < min(slides.length, from + columns); i++) {
        final t = title(i, slides[i], font, w), d = _words(slides[i]);
        var height = t.height;
        t.dispose();
        if (d.isNotEmpty) {
          final b = _text(d, font, width: w);
          height += b.height;
          b.dispose();
        }
        words = max(words, height);
      }
      return h + 4 + words + below;
    }

    var columns = p.full ? 2 : 3, font = 8.5, fits = false;
    search:
    for (final c in [if (n == 1 || p.full) 1, 2, if (!p.full) 3]) {
      // A little smaller is better than one more beside it.
      for (final (k, f) in const [
        (1.0, 10.5),
        (1.0, 9.5),
        (.9, 9.5),
        (.8, 9.5),
        (.8, 8.5),
      ]) {
        part = k;
        var total = 0.0;
        for (final (o, _, slides) in runs) {
          if (o != null) {
            final t = fork(o);
            total += t.height + 12;
            t.dispose();
          }
          for (var i = 0; i < slides.length; i += c) {
            total += row(slides, i, c, f);
          }
        }
        if (y + total - below > bottom) continue;
        (columns, font, fits) = (c, f, true);
        break search;
      }
    }
    // It takes more than a page anyway, so it may as well be easy to read.
    if (!fits) (columns, font, part) = (min(n, 2), 10, 1);

    for (final (o, first, slides) in runs) {
      if (o != null) {
        final t = fork(o);
        final (_, h, _) = shape(columns);
        // Its name stays with its first pictures.
        if (y + t.height + 12 + min(row(slides, 0, columns, font), h + 60) >
            bottom) {
          _page();
        }
        final at = y,
            after = _text(
              tr('After slide {0}', o.after + 1),
              9.5,
              color: _soft,
            );
        _draw(
          (c) => c.drawLine(
            Offset(_margin, at),
            Offset(size.width - _margin, at),
            Paint()
              ..strokeWidth = .8
              ..color = _soft,
          ),
        );
        _put(t, Offset(_margin, y + 5));
        _put(after, Offset(size.width - _margin - after.width, y + 9));
        y += t.height + 12;
      }
      for (var i = 0; i < slides.length; i += columns) {
        final (w, h, cell) = shape(columns);
        final need = row(slides, i, columns, font) - below;
        // Below its picture, a text needs a few lines at least.
        final least = min(need, h + 60);
        if (y + (need > bottom - _margin ? least : need) > bottom + .5) _page();
        final texts = <(TextPainter, double)>[], names = <TextPainter>[];
        for (var k = 0; k < columns && i + k < slides.length; k++) {
          final x = _margin + k * (cell + between);
          // One alone stands in the middle.
          final left = columns == 1 ? x + (cell - w) / 2 : x;
          _slide(p, slides[i + k], Rect.fromLTWH(left, y, w, h), tight: tight);
          names.add(title(first + i + k, slides[i + k], font, cell));
          texts.add((names.last, x));
        }
        y += h + 4;
        _columns(texts);
        _columns([
          for (var k = 0; k < names.length; k++)
            if (_words(slides[i + k]) case final d when d.isNotEmpty)
              (_text(d, font, width: cell), texts[k].$2),
        ]);
        y += below;
      }
    }
  }

  /// Eight small cards on a page, to cut out or to have at hand.
  void cards(List<Play> plays, String title) {
    _title = title;
    const between = 12.0, columns = 2, rows = 4;
    final w = (width - between) / columns;
    final h = (bottom - _margin - between * (rows - 1)) / rows;
    final all = [
      for (final p in plays) ...[
        p,
        // An option gets a card of its own, from the slide where it begins.
        for (final o in p.options)
          p.along(o)..slides = [p.slides[o.after], ...o.slides],
      ],
    ];
    for (final (i, p) in all.indexed) {
      final at = i % (columns * rows);
      if (at == 0) _page();
      final r = Rect.fromLTWH(
        _margin + (at % columns) * (w + between),
        _margin + (at ~/ columns) * (h + between),
        w,
        h,
      );
      _draw(
        (c) => c.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(7)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8
            ..color = _soft,
        ),
      );
      final inside = r.deflate(8), n = p.slides.length;
      final shown = min(n, 4);
      final more = n > shown ? _text('+${n - shown}', 9, color: _soft) : null;
      TextPainter label(double font) => _text(
        p.name,
        font,
        bold: true,
        width: inside.width - (more == null ? 0 : more.width + 6),
        lines: 1,
      );
      var name = label(12);
      for (var f = 11.0; name.didExceedMaxLines && f >= 8; f--) {
        name.dispose();
        name = label(f);
      }
      _put(name, inside.topLeft);
      if (more != null) {
        _put(more, Offset(inside.right - more.width, inside.top + 2));
      }
      final area = Rect.fromLTRB(
        inside.left,
        inside.top + name.height + 4,
        inside.right,
        inside.bottom,
      );
      final tight = _tight(p), ratio = _ratio(p, tight);
      // The split that gives the largest pictures.
      var best = 0.0, across = 1;
      for (final c in [1, 2, 3, 4]) {
        final down = (shown / c).ceil();
        final cell = Size(
          (area.width - 6 * (c - 1)) / c,
          (area.height - 6 * (down - 1)) / down,
        );
        final wide = min(cell.width, cell.height * ratio);
        if (wide > best + .1) (best, across) = (wide, c);
      }
      final down = (shown / across).ceil(), tall = best / ratio;
      final block = Size(
        best * across + 6 * (across - 1),
        tall * down + 6 * (down - 1),
      );
      final from =
          area.topLeft +
          Offset(
            (area.width - block.width) / 2,
            (area.height - block.height) / 2,
          );
      for (var k = 0; k < shown; k++) {
        _slide(
          p,
          p.slides[k],
          (from +
                  Offset(
                    (k % across) * (best + 6),
                    (k ~/ across) * (tall + 6),
                  )) &
              Size(best, tall),
          tight: tight,
        );
      }
    }
  }

  /// All the plays, each on its own page, after a list of them.
  void book(List<Play> plays, String title, String count) {
    if (plays.length == 1) return play(plays.single);
    _title = title;
    _page();
    _heading(title, count, '');
    // The list comes first, but only the pages after it know their numbers.
    final rows = <(int, double, int)>[];
    for (var i = 0; i < plays.length; i++) {
      if (y + 20 > bottom) _page();
      rows.add((_marks.length - 1, y, i));
      y += 20;
    }
    for (final (page, at, i) in rows) {
      final number = _marks.length + 1;
      play(plays[i]);
      _marks[page].add((c) {
        final n = _text('$number', 11, bold: true);
        final t = _text(plays[i].name, 11, width: width - 50, lines: 1);
        t.paint(c, Offset(_margin, at));
        n.paint(c, Offset(size.width - _margin - n.width, at));
        c.drawLine(
          Offset(_margin, at + 17),
          Offset(size.width - _margin, at + 17),
          Paint()
            ..strokeWidth = .4
            ..color = const Color(0xffbcc5c0),
        );
        n.dispose();
        t.dispose();
      });
    }
  }

  /// A practice, to hang up or to hold: when, what, how long and with what.
  void practice(
    Plan plan,
    String Function(Activity) name,
    Play? Function(Activity) picture, {
    bool plays = false,
    String when = '',
  }) {
    _title = plan.name;
    _page();
    _heading(
      plan.name,
      [tr('{0} min', plan.minutes), if (when.isNotEmpty) when].join('  ·  '),
      plan.note,
    );
    if (plan.gear.isNotEmpty) {
      _flow(_text(tr('Bring: {0}', plan.gear.join(', ')), 11, width: width));
      y += 8;
    }
    const time = 62.0, art = 84.0;
    void rule() {
      final at = y;
      _draw(
        (c) => c.drawLine(
          Offset(_margin, at),
          Offset(size.width - _margin, at),
          Paint()
            ..strokeWidth = .6
            ..color = const Color(0xffa9b3ae),
        ),
      );
    }

    for (final r in plan.rounds) {
      for (final (i, a) in r.activities.indexed) {
        final p = picture(a), tight = p != null && _tight(p);
        final tall = p == null ? 0.0 : art / _ratio(p, tight);
        final x = _margin + time, w = width - time - art - 12;
        final heading = _text(
          [name(a), if (a.group.isNotEmpty) a.group].join('  ·  '),
          12,
          bold: true,
          width: w,
        );
        final words = [
          ?a.dose?.told(tr),
          a.note.trim(),
          a.gear.trim(),
        ].where((t) => t.isNotEmpty).join('\n');
        final body = words.isEmpty ? null : _text(words, 10, width: w);
        final need =
            max(tall, max(30, heading.height + (body?.height ?? 0))) + 14;
        if (y + min(need, bottom - _margin) > bottom) _page();
        rule();
        y += 7;
        final top = y, page = _marks.length;
        // Groups that work at the same time share its beginning.
        if (i == 0) {
          _put(_text("${r.start}'", 15, bold: true), Offset(_margin, top - 2));
        }
        _put(
          _text(tr('{0} min', a.minutes), 9.5, color: _soft),
          Offset(_margin, top + (i == 0 ? 18 : 1)),
        );
        if (p != null) {
          _slide(
            p,
            p.slides.first,
            Rect.fromLTWH(size.width - _margin - art, top, art, tall),
            tight: tight,
          );
        }
        _columns([(heading, x)]);
        if (body != null) _columns([(body, x)]);
        if (_marks.length == page) y = max(y, top + max(30, tall));
        y += 7;
      }
    }
    if (y > _margin) rule();
    if (!plays) return;
    final seen = <String>{};
    for (final a in plan.activities) {
      if (picture(a) case final p? when seen.add(p.id)) play(p);
    }
  }
}

/// Pages as pictures of 300 points an inch in a PDF. A picture prints every
/// language and every line as the screen shows it.
class Pdf {
  static const dots = 300 / 72;

  /// Writes [sheets] to [file]. [progress] hears how far it is, from 0 to 1,
  /// and stops it with false. Gives false when it was stopped.
  static Future<bool> write(
    File file,
    List<Sheet> sheets,
    Paper paper, {
    required String title,
    bool mono = false,
    bool Function(double)? progress,
  }) async {
    final out = file.openWrite();
    var at = 0;
    final places = <int, int>{};
    void bytes(List<int> b) {
      out.add(b);
      at += b.length;
    }

    void object(int id, String head, [List<int>? stream]) {
      places[id] = at;
      bytes(latin1.encode('$id 0 obj\n$head\n'));
      if (stream != null) {
        bytes(latin1.encode('stream\n'));
        bytes(stream);
        bytes(latin1.encode('\nendstream\n'));
      }
      bytes(latin1.encode('endobj\n'));
    }

    var whole = false;
    try {
      bytes([...latin1.encode('%PDF-1.5\n%'), 0xe2, 0xe3, 0xcf, 0xd3, 10]);
      final Size(:width, :height) = paper.size;
      final w = (width * dots).round(), h = (height * dots).round();
      for (final (i, sheet) in sheets.indexed) {
        if (progress?.call(i / sheets.length) == false) return false;
        final data = await _pixels(sheet, w, h);
        final packed = await _pack(data, w, h, mono);
        final id = 4 + i * 3;
        object(
          id,
          '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $width $height] '
          '/Resources << /XObject << /I ${id + 2} 0 R >> >> '
          '/Contents ${id + 1} 0 R >>',
        );
        final draw = latin1.encode('q $width 0 0 $height 0 0 cm /I Do Q');
        object(id + 1, '<< /Length ${draw.length} >>', draw);
        final n = mono ? 1 : 3;
        object(
          id + 2,
          '<< /Type /XObject /Subtype /Image /Width $w /Height $h '
          '/ColorSpace /${mono ? 'DeviceGray' : 'DeviceRGB'} '
          '/BitsPerComponent 8 /Filter /FlateDecode /DecodeParms '
          '<< /Predictor 15 /Colors $n /BitsPerComponent 8 /Columns $w >> '
          '/Length ${packed.length} >>',
          packed,
        );
        await out.flush();
      }
      object(1, '<< /Type /Catalog /Pages 2 0 R >>');
      object(
        2,
        '<< /Type /Pages /Count ${sheets.length} /Kids '
        '[${[for (var i = 0; i < sheets.length; i++) '${4 + i * 3} 0 R'].join(' ')}] >>',
      );
      final name = [
        for (final u in title.codeUnits) u.toRadixString(16).padLeft(4, '0'),
      ].join();
      object(3, '<< /Title <FEFF$name> /Producer (Playmaker) >>');
      final start = at, count = places.length + 1;
      final table = StringBuffer('xref\n0 $count\n0000000000 65535 f \n');
      for (var i = 1; i < count; i++) {
        table.write('${'${places[i]}'.padLeft(10, '0')} 00000 n \n');
      }
      bytes(
        latin1.encode(
          '${table}trailer\n<< /Size $count /Root 1 0 R /Info 3 0 R >>\n'
          'startxref\n$start\n%%EOF\n',
        ),
      );
      progress?.call(1);
      whole = true;
      return true;
    } finally {
      await out.close();
      if (!whole && file.existsSync()) file.deleteSync();
    }
  }

  static Future<Uint8List> _pixels(Sheet sheet, int w, int h) async {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder)..scale(dots);
    sheet(c);
    final picture = recorder.endRecording();
    final image = await picture.toImage(w, h);
    picture.dispose();
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  static Future<Uint8List> _pack(Uint8List rgba, int w, int h, bool mono) {
    final sent = TransferableTypedData.fromList([rgba]);
    return Isolate.run(
      () => pack(sent.materialize().asUint8List(), w, h, mono),
    );
  }

  /// Every row as its difference to the one above, which packs flat pictures
  /// very small.
  static Uint8List pack(Uint8List rgba, int w, int h, bool mono) {
    final n = mono ? 1 : 3, row = w * n;
    var above = Uint8List(row), here = Uint8List(row);
    final all = Uint8List(h * (row + 1));
    for (var y = 0, s = 0, d = 0; y < h; y++) {
      for (var x = 0; x < row; s += 4) {
        if (mono) {
          here[x++] =
              (rgba[s] * 77 + rgba[s + 1] * 150 + rgba[s + 2] * 29) >> 8;
        } else {
          here[x++] = rgba[s];
          here[x++] = rgba[s + 1];
          here[x++] = rgba[s + 2];
        }
      }
      all[d++] = 2;
      for (var x = 0; x < row; x++) {
        all[d++] = here[x] - above[x];
      }
      (above, here) = (here, above);
    }
    return Uint8List.fromList(ZLibCodec(level: 6).encode(all));
  }
}
