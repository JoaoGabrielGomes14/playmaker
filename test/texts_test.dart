import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/clinic.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/texts.dart';

void main() {
  test('every text shown through tr, message or say is translated', () {
    // Literals in tr(...), message(...) and say(...), also across lines, with either quote.
    final call = RegExp(
      r'''\b(?:tr|message|say)\(\s*(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")''',
    );
    final missing = <String>{};
    for (final f in Directory('lib').listSync().whereType<File>()) {
      for (final m in call.allMatches(f.readAsStringSync())) {
        final key = (m[1] ?? m[2])!
            .replaceAll(r"\'", "'")
            .replaceAll(r'\n', '\n');
        if (!key.contains(r'$') && !knows(key)) missing.add(key);
      }
    }
    expect(missing, isEmpty);
  });
  test('new texts have four translations with the same blanks', () {
    final blank = RegExp(r'\{[01]\}');
    ({...texts, ...clinic}).forEach((key, list) {
      expect(list.length, 4, reason: key);
      final wanted = blank.allMatches(key).map((m) => m[0]).toSet();
      for (final text in list) {
        expect(text.trim(), isNotEmpty, reason: key);
        expect(
          blank.allMatches(text).map((m) => m[0]).toSet(),
          wanted,
          reason: text,
        );
      }
    });
  });
}
