// Renders the common mistakes beside the right moves, for close inspection.
// duels.dart <folder> <width> <frames> <view> <lesson,lesson ...>
// A view can name the style, as cinema:Front.
import 'dart:io';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:playmaker/duel.dart';
import 'package:playmaker/footwork.dart';
import 'package:playmaker/lessons.dart';
import 'package:playmaker/mistakes.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final out = Directory(args[0])..createSync(recursive: true);
    final w = int.parse(args[1]), count = int.parse(args[2]);
    for (final k in args[4].split(',').map(int.parse)) {
      final name = args[3].split(':');
      final view = Orbit()
        ..preset(name.last)
        ..style = name.length > 1 ? name.first : '';
      final duel = Duel(curriculum()[k], mistakeOf(k)!, view, wrong: true);
      await duel.prepare();
      for (int i = 0; i < count; i++) {
        final im = await duel.draw(i / max(1, count - 1), w, w * 9 ~/ 16);
        final data = await im.toByteData(format: ImageByteFormat.png);
        File(
          '${out.path}/$k-${i.toString().padLeft(2, '0')}.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
        im.dispose();
      }
      duel.dispose();
    }
    exit(0);
  } catch (e, s) {
    stderr.writeln('$e $s');
    exit(1);
  }
}
