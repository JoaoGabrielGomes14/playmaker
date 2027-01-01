import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/reports.dart';
import 'package:playmaker/storage.dart';
import 'fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync());
  tearDown(() {
    Reports.all = null;
    dir.deleteSync(recursive: true);
  });
  StackTrace at(int n) => StackTrace.fromString('#0 place$n (file.dart:$n)');

  test('a report says what is needed and nobody it belongs to', () {
    final text = Reports.clean(
      r'at /home/maria/Playbook/a.json, C:\Users\Rui Costa\x, '
      'file:///home/maria/b, Users: maria, /Users/ana/c',
      {'HOME': '/home/maria', 'USER': 'maria'},
    );
    for (final name in ['maria', 'Rui', 'ana/']) {
      expect(text, isNot(contains(name)));
    }
    expect(text, contains('Playbook/a.json'));
    // A name inside another word stays, so that code can still be read.
    expect(Reports.clean('mariachi', {'USER': 'maria'}), 'mariachi');
  });
  test('the same trouble is one report, and only the last ones stay', () {
    final reports = Reports(Directory('${dir.path}/reports'));
    for (var i = 0; i < 50; i++) {
      reports.add(StateError('again'), at(1));
    }
    expect(reports.read().length, 1);
    expect(reports.read().single.text, contains('again'));
    // Over many starts of the app.
    for (var i = 0; i < 30; i++) {
      Reports(reports.directory).add(StateError('n$i'), at(i));
    }
    expect(reports.read().length, Reports.most);
    expect(reports.read().first.text, contains('n29'));
    // Also after the clock was set back.
    reports.add(StateError('back'), at(76), null, DateTime(2020));
    expect(reports.read().first.text, contains('back'));
    reports.add(StateError('x' * 99999), at(77));
    expect(reports.read().first.text.length, lessThan(Reports.longest + 10));
  });
  test('what a play or file is called stays out', () {
    for (final e in [
      const FormatException('Unexpected character', '{"name": "Secret"', 9),
      const PathNotFoundException('/x/Secret.json', OSError('No such file', 2)),
    ]) {
      expect(Reports.describe(e), isNot(contains('Secret')));
      expect(Reports.describe(e).length, greaterThan(20));
    }
  });
  test('it never fails itself', () {
    // A file where the folder should be.
    File('${dir.path}/reports').writeAsStringSync('');
    Reports(Directory('${dir.path}/reports'))
      ..add(StateError('a'), null)
      ..read();
  });
  testWidgets('it is said once, read and deleted by hand', (t) async {
    t.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final reports = Reports.all = Reports(Directory('${dir.path}/reports'));
    final lib = Library(Directory('${dir.path}/plays'))..read('[]');
    await t.pumpWidget(Playmaker(lib));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Options'));
    await t.pumpAndSettle();
    expect(find.text('Error reports'), findsNothing);
    await t.tapAt(const Offset(5, 635));
    await t.pumpAndSettle();
    reports
      ..add(StateError('first trouble'), at(1))
      ..add(StateError('second trouble'), at(2));
    await t.pumpAndSettle();
    expect(find.textContaining('Something went wrong'), findsOneWidget);
    await t.tap(find.text('Read'));
    await t.pumpAndSettle();
    expect(find.textContaining('second trouble'), findsOneWidget);
    await t.tap(find.text('Delete all'));
    await t.pumpAndSettle();
    expect(reports.read(), isEmpty);
    expect(find.text('No reports'), findsOneWidget);
  });
  testWidgets('what fails in the app is caught, and still printed', (t) async {
    final reports = Reports(Directory('${dir.path}/reports'));
    final show = FlutterError.onError;
    final printed = <String>[];
    FlutterError.onError = (d) => printed.add('${d.exception}');
    Reports.watch(reports);
    await t.pumpWidget(
      Builder(builder: (_) => throw StateError('while drawing')),
    );
    FlutterError.onError = show;
    expect(printed, ['Bad state: while drawing']);
    expect(reports.read().single.text, contains('while drawing'));
  });
}
