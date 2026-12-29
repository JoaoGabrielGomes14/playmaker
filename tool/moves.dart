// Renders ball handling sequences as frames for close inspection.
// moves.dart <folder> <width> <frames> <views> <hand> <id+id/id ...>
import 'dart:io';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/widgets.dart';
import 'package:playmaker/handling.dart';
import 'package:playmaker/court_side.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final out = Directory(args[0])..createSync(recursive: true);
    final count = int.parse(args[2]);
    for (final (n, ids) in args[5].split('/').indexed) {
      final r = Routine('Test', [for (final id in ids.split('+')) Part(id)]);
      r.parts.first.set['hand'] = double.parse(args[4]);
      final side = Courtside(r);
      await side.prepare();
      for (final view in args[3].split(',')) {
        side.view.preset(view);
        for (int i = 0; i < count; i++) {
          final w = int.parse(args[1]);
          final im = await side.draw(i / max(1, count - 1), w, w * 3 ~/ 4);
          final data = await im.toByteData(format: ImageByteFormat.png);
          File(
            '${out.path}/$n-$view-${i.toString().padLeft(2, '0')}.png',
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
