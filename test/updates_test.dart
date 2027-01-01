import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/updates.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Map<String, Object> release(String tag, {bool beta = false, String? page}) =>
      {
        'tag_name': tag,
        'prerelease': beta,
        'draft': false,
        'html_url': page ?? '${Release.home}releases/tag/$tag',
      };
  final list = [
    release('v3.1.0-beta.2', beta: true),
    release('v3.0.1'),
    release('v3.0.0'),
    release('v3.0.0-beta.1', beta: true),
    release('v2.7.2'),
  ];
  Library fresh() {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    return Library(dir)..read('[]');
  }

  test('only what is newer, and betas only for the beta', () {
    String? after(String v) => Release.newest(list, v)?.version;
    expect(after('2.7.2'), '3.0.1');
    expect(after('3.0.1'), isNull);
    expect(after('3.2.0'), isNull);
    expect(after('3.0.0-beta.1'), '3.1.0-beta.2');
    expect(after('3.1.0-beta.2'), isNull);
    // A finished version follows its own beta.
    expect(
      Release.newest([release('v3.0.0')], '3.0.0-beta.9')?.version,
      '3.0.0',
    );
    // A beta that was not marked as one is still a beta.
    expect(Release.newest([release('v9.0.0-beta.1')], '3.0.0'), isNull);
  });
  test('strange answers and other addresses are no news', () {
    for (final bad in [
      null,
      {},
      [null, 3, {}],
      [
        {'tag_name': 'v9.9.9', 'html_url': 3},
      ],
      [release('v9.9.9', page: 'https://example.com/')],
      [release('nightly')],
      [release('v9.9.9')..['draft'] = true],
    ]) {
      expect(Release.newest(bad, '2.7.2'), isNull);
    }
  });
  test('once a day, remembered, skipped and turned off', () async {
    final lib = fresh();
    final start = DateTime(2027, 1, 1);
    var asked = 0;
    Future<String?> look(int hours, {String current = '3.0.0'}) async =>
        (await lib.update(
          ask: () async {
            asked++;
            return jsonEncode(list);
          },
          current: current,
          now: start.add(Duration(hours: hours)),
        ))?.version;
    expect(await look(0), '3.0.1');
    expect(await look(23), '3.0.1');
    expect(asked, 1);
    expect(await look(25), '3.0.1');
    expect(asked, 2);
    // Installed meanwhile.
    expect(await look(26, current: '3.0.1'), isNull);
    lib.skipUpdate(const Release('3.0.1', Release.home));
    expect(await look(27), isNull);
    lib.checksUpdates = false;
    expect(await look(100), isNull);
    expect(asked, 2);
    lib.checksUpdates = true;
    expect(await look(200, current: '2.0.0'), isNull);
    expect(asked, 3);
  });
  test('no internet means no news and no trouble', () async {
    final lib = fresh();
    for (final ask in <Future<String> Function()>[
      () async => throw const SocketException('offline'),
      () async => 'not json',
      () async => '{"message": "rate limit"}',
    ]) {
      expect(await lib.update(ask: ask, current: '1.0.0'), isNull);
    }
  });
  test('only web pages are opened', () async {
    expect(await browse('file:///etc/passwd'), isFalse);
  });
}
