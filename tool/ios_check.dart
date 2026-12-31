import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:playmaker/arena.dart';
import 'package:playmaker/footage.dart';
import 'package:playmaker/main.dart' as app;
import 'package:playmaker/model.dart';
import 'package:playmaker/quiz.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/video.dart';
import 'package:playmaker/whistle.dart';

// Tries on an iPhone or iPad simulator what a test on a computer cannot: 3D,
// writing and reading a video, sound and the pages of the app.
// native/ios_simulator.sh builds, starts and photographs it. The results go
// to check.txt in the documents of the app.
late final File _log;
void _say(String text) {
  _log.writeAsStringSync('$text\n', mode: FileMode.append, flush: true);
  // ignore: avoid_print
  print('CHECK $text');
}

Future<void> _check(String name, Future<String> Function() act) async {
  final watch = Stopwatch()..start();
  try {
    final said = await act().timeout(const Duration(minutes: 3));
    _say('ok $name: $said (${watch.elapsedMilliseconds} ms)');
  } catch (e, s) {
    _say('FAILED $name: $e ${'$s'.split('\n').take(4).join(' | ')}');
  }
}

/// Asks the script outside for a picture of the whole screen.
Future<void> _shot(String name, [int seconds = 5]) async {
  await Future<void>.delayed(Duration(seconds: seconds));
  final want = File('${_log.parent.path}/want.txt')
    ..writeAsStringSync(name, flush: true);
  for (int i = 0; i < 120 && want.existsSync(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}

dynamic _home() {
  dynamic found;
  void look(Element e) {
    if (e is StatefulElement && e.widget is app.Home) found = e.state;
    e.visitChildren(look);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(look);
  return found;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final folder = await getApplicationDocumentsDirectory();
  _log = File('${folder.path}/check.txt')..writeAsStringSync('');
  try {
    await app.begin(const []);
    await _shot('welcome', 6);
    await _run(folder);
  } catch (e, s) {
    _say('FAILED all: $e $s');
  }
  _say('END');
}

Future<void> _run(Directory folder) async {
  final play = Play.parse(
    (jsonDecode(await rootBundle.loadString('assets/plays.json')) as List)[1],
  );
  for (final style in const ['', 'cinema']) {
    await _check('3D ${style.isEmpty ? 'classic' : style}', () async {
      final stage = Stadium(play, Seat.all(play.full).first, style);
      await stage.prepare();
      for (final t in const [0.1, .6]) {
        final image = await stage.draw(t, 960, 540);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${folder.path}/3d-$style-$t.png',
        ).writeAsBytesSync(data!.buffer.asUint8List());
      }
      stage.dispose();
      return 'two pictures';
    });
  }
  await _check('video', () async {
    final file = await film(Diagram(play), (_) => true);
    final kept = await file.copy('${folder.path}/film.mp4');
    final length = await develop(kept.path, null);
    final reel = File('${folder.path}/film.reel');
    var steps = 0;
    await develop(
      kept.path,
      reel,
      from: 1,
      progress: (_) {
        steps++;
        return true;
      },
    );
    final picture = await glimpse(kept.path, 2);
    File('${folder.path}/glimpse.jpg').writeAsBytesSync(picture!);
    return '${await kept.length()} bytes, ${length.toStringAsFixed(2)} s, '
        '$steps pictures read back';
  });
  await _check('sound and screen', () async {
    await Whistle.play();
    await Awake.hold();
    await Awake.release();
    return 'asked';
  });
  final home = _home();
  final lib = home.lib as Library;
  final pages = Navigator.of(home.context as BuildContext);
  void back() => pages.popUntil((r) => r.isFirst);
  // The windows for a new coach were photographed at the start.
  for (final part in {...lib.unseen}) lib.saw(part);
  back();
  await _shot('library', 3);
  home.open(lib.plays.first);
  await _shot('editor', 3);
  back();
  final play3d = lib.plays.first..look.style = Look.cinema;
  app.showMovie(home.context, play3d, lib, solid: true);
  await _shot('cinema', 10);
  back();
  home.enter('Footwork');
  await _shot('footwork', 6);
  back();
  home.enter('Ball Handling');
  await _shot('handling', 6);
  back();
  home.enter('All plays');
  home.clubhouse();
  await _shot('club', 3);
  back();
  lib.player = true;
  home.enter('All plays');
  await _shot('player', 3);
  lib.player = false;
  home.enter('All plays');
  // A file from outside: the script opens it with the app.
  await _check('file from outside', () async {
    File(
      '${folder.path}/arrives.playmaker',
    ).writeAsStringSync(Library.bundle([lib.plays.last]));
    await _shot('open', 0);
    return 'asked';
  });
  await _shot('arrival', 6);
  back();
  await _check('share sheet', () async {
    final list = <Play>[lib.plays.first];
    await files.invokeMethod('share', {
      'name': 'Horns Flare.playmaker',
      'text': Library.bundle(list),
    });
    return 'opened';
  });
  await _shot('share', 6);
}
