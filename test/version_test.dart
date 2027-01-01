import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/version.dart';

void main() {
  test('the app, the packages and the installers agree on the version', () {
    final spec = RegExp(
      r'^version: *([^+\s]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect(version, spec);
    expect(beta, spec!.contains('-beta'));
  });
  test('a beta and the normal app never open each other’s data', () {
    const normal = [
      '/home/coach/.local/share/org.playmaker',
      '/data/user/0/org.playmaker/files',
      r'C:\Users\beta\AppData\Roaming\Playmaker\Playmaker',
    ];
    const other = [
      '/home/coach/.local/share/org.playmaker.beta',
      '/data/user/0/org.playmaker.beta/files',
      r'C:\Users\joao\AppData\Roaming\Playmaker Beta\Playmaker Beta',
    ];
    for (final path in normal) {
      expect(Library.ownFolder(path, isBeta: false), isTrue);
      expect(Library.ownFolder(path, isBeta: true), isFalse);
    }
    for (final path in other) {
      expect(Library.ownFolder(path, isBeta: true), isTrue);
      expect(Library.ownFolder(path, isBeta: false), isFalse);
    }
  });
}
