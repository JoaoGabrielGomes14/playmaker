import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:playmaker/backup.dart';
import 'package:playmaker/filing.dart';
import 'package:playmaker/plan.dart';
import 'package:playmaker/storage.dart';
import 'package:playmaker/trash.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Library fresh() {
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    return Library(dir)..read('[]');
  }

  Plan sample() => Plan(
    'Tuesday',
    note: 'Bring energy',
    activities: [
      Activity('Warm-up', minutes: 8, gear: 'Balls, cones'),
      Activity(
        'Mikan drill',
        topic: Topic.footwork,
        ready: true,
        link: 'Mikan drill',
        minutes: 10,
        group: 'Bigs',
      ),
      Activity('Shooting', minutes: 15, group: 'Guards', along: true),
      Activity('Horns', topic: Topic.play, link: 'abc', gear: 'cones; Bibs'),
    ],
  );

  test('groups at the same time count once, by the longest', () {
    final p = sample();
    expect(
      [for (final r in p.rounds) (r.start, r.minutes)],
      [(0, 8), (8, 15), (23, 10)],
    );
    expect(p.minutes, 33);
    expect(p.gear, ['Balls', 'cones', 'Bibs']);
    expect(Plan('Empty').minutes, 0);
    // The first never runs along with nothing.
    p.move(2, 0);
    expect(p.activities.first.along, isFalse);
    expect(p.minutes, 15 + 8 + 10 + 10);
  });
  test('a plan survives its file, and nonsense is refused', () {
    final p = sample()
      ..folder = 'U16'
      ..tags = ['Press'];
    final again = Plan.decode(jsonEncode(p));
    expect(jsonEncode(again), jsonEncode(p));
    expect(p.copy().id, isNot(p.id));
    expect(p.matches(Filed.terms('u16 cones guards')), isTrue);
    Map<String, dynamic> j() => jsonDecode(jsonEncode(p));
    for (final bad in <Object>[
      [],
      j()..remove('practice'),
      j()..['name'] = ' ',
      j()..['id'] = '../x',
      j()..['activities'] = 3,
      j()..['activities'][0]['minutes'] = 0,
      j()..['activities'][0]['minutes'] = 1e9,
      j()..['activities'] = List.filled(101, j()['activities'][0]),
    ]) {
      expect(
        () => Plan.decode(jsonEncode(bad)),
        throwsFormatException,
        reason: '$bad',
      );
    }
    // Something from a later version keeps its name and time.
    final later = j()..['activities'][0]['topic'] = 'video';
    expect(Plan.decode(jsonEncode(later)).activities.first.topic, Topic.other);
  });
  test('saved, found again, filed, thrown away and restored', () {
    final lib = fresh(), p = sample();
    lib.plans.save(p);
    p.folder = 'U16';
    lib.refile(p);
    lib.addFolder('U16');
    lib.renameFolder('U16', 'U18');
    expect(lib.plans.read().single.folder, 'U18');
    final gone = lib.discardWork(p);
    expect(lib.plans.read(), isEmpty);
    expect((gone.kind, gone.name), (Scrap.plan, 'Tuesday'));
    lib.restore(lib.trash().single);
    expect(lib.plans.read().single.id, p.id);
    expect(lib.trash(), isEmpty);
  });
  test('plans are in the backup and never overwritten silently', () {
    final lib = fresh(), p = sample();
    lib.plans.save(p);
    final data = jsonDecode(Backup.write(lib));
    final other = fresh();
    var r = Restoring(other, Backup.parse(data));
    expect((r.added.length, r.different.length, r.damaged), (1, 0, 0));
    r.apply(Clash.mine);
    expect(other.plans.read().single.name, 'Tuesday');
    r = Restoring(other, Backup.parse(data));
    expect((r.same, r.nothing), (1, true));
    other.plans.save(p..name = 'Changed');
    r = Restoring(other, Backup.parse(data));
    expect(r.different.length, 1);
    r.apply(Clash.both);
    expect(
      {for (final p in other.plans.read()) p.name},
      {'Changed', 'Tuesday'},
    );
  });
}
