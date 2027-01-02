import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:playmaker/beam.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/model.dart';
import 'package:playmaker/parcel.dart';
import 'package:playmaker/scanner.dart';
import 'package:playmaker/skills.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/storage.dart';

/// A camera that sees what a test wants.
class FakeCamera extends Scanner {
  final List<Uint8List> codes;
  final Hitch? refusal;
  int started = 0;
  bool on = false;
  FakeCamera({this.codes = const [], Hitch? trouble}) : refusal = trouble;
  @override
  Future<void> start() async {
    started++;
    if (refusal case final why?) return fail(why);
    on = true;
    show(Uint8List(160 * 90 * 4)..fillRange(0, 160 * 90 * 4, 200), 160, 90);
    scheduleMicrotask(() => codes.forEach(see));
  }

  void see(Uint8List code) {
    if (on) onCode?.call(code);
  }

  @override
  void stop() => on = false;
}

ScanPage scanPage(Library lib, FakeCamera camera) {
  Scanner.substitute = () => camera;
  return ScanPage(lib, () {});
}

Play again(Play p) => Play.decode(jsonEncode(p));

/// Some of everything, made by the coach.
Library mine(Library lib) {
  for (final p in [...lib.plays]) {
    lib.save(
      again(p)
        ..id = uid()
        ..name = 'Mine: ${p.name}'
        ..folder = 'Zone',
    );
  }
  lib.moves.save(footworkLessons().first.copy()..name = 'My pivot');
  lib.movements.save(starters().first.copy()..name = 'My crossover');
  lib.load();
  return lib;
}

/// Codes of plays that [lib] has in another form.
List<Uint8List> clashing(Library lib) {
  final others = [
    for (final p in lib.plays) again(p)..description = 'Changed elsewhere',
  ];
  final beam = Beam(Parcel.pack(others));
  return [for (var i = 0; i < beam.count; i++) beam.frame(i)];
}
