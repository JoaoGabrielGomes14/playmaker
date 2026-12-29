import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/footwork_cover.dart';
import 'package:playmaker/studio.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  for (final (i, m) in footworkLessons().indexed) {
    if (args.isNotEmpty && !args.contains('$i')) continue;
    final studio = Studio(m, m.view);
    try {
      await studio.prepare();
      final file = File(lessonArt(i));
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(await renderCover(studio));
      stdout.writeln(m.name);
    } finally {
      studio.dispose();
    }
  }
  exit(0);
}
