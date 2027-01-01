// Renders ball handling sequences as frames for close inspection.
// moves.dart <folder> <width> <frames> <views> <hand> <id+id/id ...>
// A view can name the style, as cinema:Front. #3 is a ready-made movement.
// A view that ends in * has the defender, who reads cross?left before that move.
import 'dart:io';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/court_side.dart';
import 'package:playmaker/skills.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final out = Directory(args[0])..createSync(recursive: true);
    final count = int.parse(args[2]);
    // A move can go to places on the court: jog:3,9:5,7+layup@7.5,12
    for (final (n, ids) in args[5].split('/').indexed) {
      Offset spot(String s) {
        final v = s.split(',').map(double.parse).toList();
        return Offset(v[0], v[1]);
      }

      final [moves, ...start] = ids.split('@');
      final r = ids.startsWith('#')
          ? starters()[int.parse(ids.substring(1))]
          : Routine('Test', [
              for (final id in moves.split('+'))
                Part(
                  id.split(RegExp('[:?]')).first,
                  way: id
                      .split('?')
                      .first
                      .split(':')
                      .skip(1)
                      .map(spot)
                      .toList(),
                  read: id.contains('?')
                      ? Read(Cue.values.byName(id.split('?').last))
                      : null,
                ),
            ], start: start.isEmpty ? null : spot(start.first));
      if (!ids.startsWith('#'))
        r.parts.first.set['hand'] = double.parse(args[4]);
      final side = Courtside(r);
      await side.prepare();
      if (args[3].contains('cinema:')) await side.warm();
      for (final name in args[3].split(',')) {
        final view = name.split(':').last.replaceAll('*', '');
        side.view
          ..style = name.contains(':') ? name.split(':').first : ''
          ..preset(view)
          ..defender = name.endsWith('*');
        for (int i = 0; i < count; i++) {
          final w = int.parse(args[1]);
          final im = await side.draw(i / max(1, count - 1), w, w * 3 ~/ 4);
          final data = await im.toByteData(format: ImageByteFormat.png);
          File(
            '${out.path}/$n-${name.replaceAll(RegExp('[:*]'), '_')}-${i.toString().padLeft(2, '0')}.png',
          ).writeAsBytesSync(data!.buffer.asUint8List());
          im.dispose();
        }
      }
      side.dispose();
    }
    exit(0);
  } catch (e, s) {
    stderr.writeln('$e $s');
    exit(1);
  }
}
