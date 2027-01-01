import 'package:flutter/services.dart';

/// The app's own fonts. The one tests use otherwise is far too wide.
Future<void> loadFonts() async {
  for (final (name, file) in const [
    ('Bricolage', 'bricolagegrotesque'),
    ('Figtree', 'figtree'),
    ('Icons', 'icons'),
  ]) {
    await (FontLoader(
      name,
    )..addFont(rootBundle.load('assets/$file.ttf'))).load();
  }
}
