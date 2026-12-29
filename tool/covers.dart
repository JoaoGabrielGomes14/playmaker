import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/cover.dart';
import 'package:playmaker/court_side.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/studio.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  // covers.dart [handling/3.jpg ...] : the pictures of the ready-made ones.
  final all = <(String, Closeup)>[
    for (final m in footworkLessons()) (packagedCover(m)!, Studio(m, m.view)),
    for (final r in starters()) (packagedCover(r)!, Courtside(r)),
  ];
  for (final (path, stage) in all) {
    if (args.isNotEmpty && !args.any((a) => path.endsWith(a))) continue;
    try {
      await stage.prepare();
      final file = File(path);
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(await renderCover(stage));
      stdout.writeln(path);
    } finally {
      stage.dispose();
    }
  }
  exit(0);
}
