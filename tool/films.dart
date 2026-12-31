import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/court_side.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/studio.dart';
import 'package:playmaker/video.dart';

/// films.dart <folder> [style] [shape] : one video of every section, as shared.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final style = args.length > 1 ? args[1] : '';
    final shape = args.length > 2 ? Shape.values.byName(args[2]) : null;
    final play = Play.decodeAll(
      File('assets/plays.json').readAsStringSync(),
    ).first;
    final move = footworkLessons()[4]..view.style = style;
    final ball = starters().first..view.style = style;
    for (final (name, scene) in <(String, Scenes)>[
      ('diagram', Diagram(play)),
      ('play', Stadium(play, Seat.first(false), style)),
      ('footwork', Studio(move, move.view)),
      ('handling', Courtside(ball)),
    ]) {
      final file = await film(scene..shape = shape, (_) => true);
      await file.copy(
        '${args.first}/$name-${style.isEmpty ? 'classic' : style}'
        '${shape == null ? '' : '-${shape.name}'}.mp4',
      );
      stdout.writeln(name);
    }
    exit(0);
  } catch (e, s) {
    stderr.writeln('$e $s');
    exit(1);
  }
}
