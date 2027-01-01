import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as jpeg;
import 'package:playmaker/footwork.dart';
import 'package:playmaker/cover.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';

void main() {
  final art = File(lessonArt(3)).readAsBytesSync();
  test('unique packaged images and valid pose selections', () {
    final all = footworkLessons();
    expect(lessonShots, hasLength(all.length));
    final seen = <String>{};
    for (final (i, m) in all.indexed) {
      final (t, view) = suggestedCover(m);
      expect(t, inInclusiveRange(0, m.duration));
      expect(view.tilt, inInclusiveRange(.06, 1.55));
      final bytes = File(lessonArt(i)).readAsBytesSync();
      expect(seen.add(base64Encode(bytes)), true, reason: m.name);
      final img = jpeg.decodeJpg(bytes)!;
      expect((img.width, img.height), (640, 360));
    }
  });
  test(
    'custom picture survives copies and shares, reset restores automatic',
    () {
      final m = upUnder()..setCover(art);
      m.refreshCover();
      final restored = Exercise.decode(m.bundle()).copy(mirror: true);
      expect(restored.cover, art);
      expect(restored.customCover, true);
      restored.setCover(null);
      expect(restored.cover, isNull);
      expect(restored.customCover, false);
      expect(suggestedCover(restored).$1, greaterThan(0));
      restored.setCover(art, custom: false);
      restored.refreshCover();
      expect(restored.cover, isNull);
    },
  );
  test('legacy moves, damaged covers and crops', () {
    final m = upUnder();
    for (final v in [1, 2]) {
      final raw = m.toJson()..['footwork'] = v;
      if (v == 1) raw.remove('settings');
      final old = Exercise.decode(jsonEncode(raw));
      expect(old.cover, isNull);
      expect(old.level, 0);
      expect(old.duration, m.duration);
    }
    final photo = jpeg.Image(width: 185, height: 360);
    final cropped = cropCover(jpeg.encodePng(photo));
    expect(jpeg.decodeJpg(cropped)!.width, 640);
    final j = m.toJson()
      ..['cover'] = {'custom': true, 'jpeg': base64Encode(art.sublist(0, 200))};
    expect(() => Exercise.decode(jsonEncode(j)), throwsFormatException);
    validateCover(cropped);
    expect(() => validateCover(Uint8List(20)), throwsFormatException);
    expect(() => cropCover(Uint8List(20)), throwsFormatException);
  });
  test('late thumbnails never replace new edits or restore deleted files', () {
    final root = Directory.systemTemp.createTempSync();
    addTearDown(() => root.deleteSync(recursive: true));
    final lib = Library(root)..read('[]');
    final m = upUnder();
    lib.moves.save(m);
    final before = jsonEncode(m);
    final changed = Exercise.decode(before)..name = 'Changed';
    lib.moves.save(changed);
    expect(lib.moves.cacheCover(m, before, art), false);
    final saved = lib.moves.directory.listSync().single as File;
    final stamp = DateTime(2020);
    saved.setLastModifiedSync(stamp);
    expect(lib.moves.cacheCover(changed, jsonEncode(changed), art), true);
    expect(saved.lastModifiedSync(), stamp);
    expect(lib.moves.read().single.cover, art);
    lib.discardWork(changed);
    expect(lib.moves.cacheCover(changed, jsonEncode(changed), art), false);
    expect(lib.moves.read(), isEmpty);
  });
}
