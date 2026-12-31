import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:playmaker/backup.dart';
import 'package:playmaker/drills.dart';
import 'package:playmaker/footage.dart';
import 'package:playmaker/language.dart';
import 'package:playmaker/main.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';
import 'fonts.dart';

/// A reel of [count] small pictures at 25 a second.
void reelAt(File file, int count, {int cut = 0}) {
  final out = BytesBuilder()..add(ascii.encode('PLAYMAKER REEL 1'));
  for (int i = 0; i < count; i++) {
    final picture = img.Image(width: 64, height: 36);
    img.fill(picture, color: img.ColorRgb8(i * 8 % 255, 90, 60));
    final jpeg = img.encodeJpg(picture);
    final head = ByteData(12)
      ..setFloat64(0, i / 25, Endian.little)
      ..setUint32(8, jpeg.length, Endian.little);
    out
      ..add(head.buffer.asUint8List())
      ..add(jpeg);
  }
  final bytes = out.toBytes();
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes.sublist(0, bytes.length - cut));
}

class _Pick extends FilePicker {
  final String path;
  _Pick(this.path);
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async =>
      FilePickerResult([PlatformFile(name: 'x.mp4', size: 1, path: path)]);
}

void main() {
  setUpAll(loadFonts);
  late Directory dir;
  late Library library;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('footage');
    library = Library(dir)..read('[]');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('without a match both begin together and the longer one ends last', () {
    final p = Pairing(Footage('a'), 6, 4);
    expect(p.length, 6);
    expect((p.inClip(0), p.inMove(0)), (0, 0));
    expect((p.inClip(5), p.inMove(5)), (5, 4));
  });

  test('one match gives each its own start', () {
    // The first step comes late in the video, and early in the move.
    final p = Pairing(Footage('a')..match(3, .5), 8, 4);
    expect(p.start, 2.5);
    expect((p.inClip(0), p.inMove(0)), (2.5, 0));
    expect((p.inClip(.5), p.inMove(.5)), (3, .5));
    // After it, 5 s of video are left and 3.5 s of the move.
    expect(p.length, 5.5);
    expect((p.inClip(p.length), p.inMove(p.length)), (8, 4));
    // The other way round: the move leads in, and the video waits for none.
    final q = Pairing(Footage('a')..match(.2, 2), 3, 4);
    expect(q.start, 0);
    expect(q.inMove(0), closeTo(1.8, 1e-9));
  });

  test('two matches keep both together all the way', () {
    final f = Footage('a')
      ..match(1, .5)
      ..match(3, 1.5);
    final p = Pairing(f, 5, 3);
    expect(p.start, .5);
    expect(p.inMove(.5), .5);
    expect(p.inMove(1.5), closeTo(1, 1e-9));
    expect(p.inMove(2.5), closeTo(1.5, 1e-9));
    var last = -1.0;
    for (var t = 0.0; t <= p.length; t += .01) {
      expect(p.inMove(t), greaterThanOrEqualTo(last));
      last = p.inMove(t);
    }
  });

  test('a match that would run backwards replaces the old one', () {
    final f = Footage('a')
      ..match(1, 1)
      ..match(3, 3)
      ..match(2, 4);
    expect(f.marks, [(clip: 1.0, move: 1.0), (clip: 2.0, move: 4.0)]);
    f.match(double.nan, 1);
    f.match(-1, 1);
    expect(f.marks.length, 2);
    final back = Footage.parse(jsonDecode(jsonEncode(f..mirrored = true)));
    expect((back.name, back.mirrored), ('a', true));
    expect(back.marks, f.marks);
  });

  testWidgets('a reel gives its pictures back, also a cut one', (t) async {
    final file = File('${dir.path}/x.reel');
    reelAt(file, 30);
    final reel = Reel.open(file);
    expect(reel.count, 30);
    expect(reel.length, closeTo(1.2, 1e-6));
    expect([reel.index(-1), reel.index(.04), reel.index(.079)], [0, 1, 1]);
    expect(reel.index(99), 29);
    await t.runAsync(() async {
      for (int i = 0; i < 30; i++) {
        expect((await reel.load(i))!.width, 64);
      }
      expect(await reel.load(30), isNull);
    });
    // Old ones are let go, and the nearest stands in for them.
    expect((reel.holds(0), reel.holds(29)), (false, true));
    expect(reel.peek(0), isNotNull);
    reel.close();
    reelAt(file, 30, cut: 40);
    expect((Reel.open(file)..close()).count, 29);
    file.writeAsStringSync('something else entirely');
    expect(() => Reel.open(file), throwsFormatException);
  });

  test('the video is never in what is shared or backed up', () {
    final move = footworkLessons().first.copy()..id = 'a' * 32;
    library.moves.save(move);
    final plain = move.bundle(), saved = Backup.write(library);
    reelAt(library.reelOf(move.id), 5);
    library.saveFootage(move.id, Footage('Anna.mp4')..match(1, 1));
    expect(library.moves.read().single.bundle(), plain);
    expect(plain, isNot(contains('Anna')));
    expect(Backup.write(library).length, saved.length);
    expect(Backup.write(library), isNot(contains('Anna')));
    expect(() => library.reelOf('../x'), throwsFormatException);
  });

  // Needs the library of a build and a video of at least 25 seconds:
  // PLAYMAKER_LIBRARY=... PLAYMAKER_CLIP=... flutter test test/footage_test.dart
  final clip = Platform.environment['PLAYMAKER_CLIP'];
  testWidgets('a real video, from the file window to the page', (t) async {
    nativeVideoForTests = Platform.environment['PLAYMAKER_LIBRARY'];
    FilePicker.platform = _Pick(clip!);
    final move = footworkLessons().first;
    await t.pumpWidget(MaterialApp(home: Beside(library, move, 'lesson-0')));
    await t.pump();
    Future<void> until(bool Function() done) async {
      for (int i = 0; i < 600 && !done(); i++) {
        await t.runAsync(
          () => Future.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump(const Duration(milliseconds: 20));
      }
      expect(
        done(),
        isTrue,
        reason:
            '${find.byType(Text).evaluate().map((e) => (e.widget as Text).data)}',
      );
    }

    await t.tap(find.text('Choose a video'));
    await until(() => find.byType(Slider).evaluate().isNotEmpty);
    // It is too long, so the coach says where the move begins.
    final bar = t.getRect(find.byType(Slider));
    await t.tapAt(bar.centerLeft + Offset(bar.width * .3, 0));
    await until(
      () => t
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Choose'))
          .enabled,
    );
    expect(find.byType(Image), findsOne);
    await t.tap(find.text('Choose'));
    await until(() => find.text('They match here').evaluate().isNotEmpty);
    final reel = Reel.open(library.reelOf('lesson-0'));
    expect(reel.times.first, lessThan(.05));
    expect(reel.length, inInclusiveRange(reach - .1, reach + .1));
    reel.close();
    // Something that is no video leaves the one before alone.
    FilePicker.platform = _Pick('pubspec.yaml');
    await t.scrollUntilVisible(
      find.text('Another video'),
      80,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await t.ensureVisible(find.text('Another video'));
    await t.pump();
    await t.tap(find.text('Another video'));
    await until(() => find.byType(SnackBar).evaluate().isNotEmpty);
    expect(find.text('They match here'), findsOne);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  }, skip: clip == null);

  test('it goes only when its move has left the trash', () {
    final move = footworkLessons().first.copy()..id = 'b' * 32;
    library.moves.save(move);
    for (final key in [move.id, 'lesson-0']) {
      reelAt(library.reelOf(key), 5);
      library.saveFootage(key, Footage('x'));
    }
    library.sweepFootage();
    expect(library.footage(move.id), isNotNull);
    final gone = library.discardWork(move);
    library.sweepFootage();
    expect(library.footage(move.id), isNotNull);
    library.erase(gone);
    library.sweepFootage();
    expect(library.footage(move.id), isNull);
    expect(library.footage('lesson-0'), isNotNull);
    library.dropFootage('lesson-0');
    expect(library.footage('lesson-0'), isNull);
  });

  for (final size in const [
    Size(320, 640),
    Size(393, 873),
    Size(873, 393),
    Size(1280, 800),
  ]) {
    for (final language in Language.values) {
      testWidgets('lines up at $size in ${language.name}', (t) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        library.language = language;
        final move = footworkLessons().first;
        String say(String key) => language.tr(key);
        Widget page() => MaterialApp(
          locale: language.locale,
          supportedLocales: [for (final l in Language.values) l.locale],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Beside(library, move, 'lesson-0'),
        );
        await t.pumpWidget(page());
        await t.pump(const Duration(milliseconds: 100));
        expect(find.text(say('Choose a video')), findsOne);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());

        reelAt(library.reelOf('lesson-0'), 50);
        library.saveFootage('lesson-0', Footage('x'));
        await t.pumpWidget(page());
        await t.pump(const Duration(milliseconds: 100));
        // A new video asks to be lined up.
        final here = find.text(say('They match here'));
        await t.ensureVisible(here);
        await t.tap(find.byTooltip(say('Next picture')).first);
        await t.pump();
        await t.tap(here);
        await t.pump();
        expect(library.footage('lesson-0')!.marks, [(clip: .04, move: 0.0)]);
        expect(t.takeException(), isNull);
        final done = find.text(say('Done'));
        await t.ensureVisible(done);
        await t.tap(done);
        await t.pump();
        expect(find.byTooltip(say('Play')), findsOne);
        // One picture on is a 25th of a second in this video.
        final next = find.byTooltip(say('Next picture'));
        await t.ensureVisible(next);
        await t.tap(next);
        await t.pump();
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
