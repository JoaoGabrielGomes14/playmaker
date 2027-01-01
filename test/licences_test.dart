import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('the fonts, icons and codes bring their licences', () async {
    final all = await licences().toList();
    expect(all.length, 5);
    for (final l in all) {
      expect(
        l.paragraphs.map((p) => p.text).join(' ').length,
        greaterThan(400),
      );
    }
  });
}
