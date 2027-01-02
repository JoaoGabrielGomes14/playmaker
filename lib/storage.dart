import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'filing.dart';
import 'floors.dart';
import 'footwork.dart';
import 'formations.dart';
import 'handling.dart';
import 'language.dart';
import 'model.dart';
import 'plan.dart';
import 'roster.dart';
import 'footage.dart';
import 'trash.dart';
import 'version.dart';

const extension = 'playmaker';
const files = MethodChannel('playmaker/files');

// A mislabeled .footwork document must never enter the play importer.
String inputFile(String name, String text) {
  if (name.toLowerCase().endsWith('.footwork')) {
    Exercise.decode(text);
  }
  return text;
}

/// The saved work could not be copied, so nothing was changed.
class BackupFailed implements Exception {
  final FileSystemException cause;
  const BackupFailed(this.cause);
  @override
  String toString() => 'The backup could not be made. $cause';
}

class Library {
  final Directory directory;
  final List<Play> plays = [];

  /// Counts what came back from the trash, for the pages that show it.
  final changes = ValueNotifier(0);
  Language language = Language.english;
  void setLanguage(Language value) {
    write('language', value.locale.languageCode);
    language = value;
  }

  int theme = 0;
  void setTheme(int value) {
    write('appearance', '$value');
    theme = value;
  }

  // What a new play starts with.
  Look look = Look();
  // Files that could not be read. They stay on disk and never hide the rest.
  int damaged = 0;
  Library(this.directory) {
    Floors.all.directory = Directory('${directory.path}/floors');
  }
  static Future<Library> open() async {
    // PLAYMAKER_LIBRARY=<folder> tries the installed app on data of its own,
    // away from the coach's plays. Nobody else sets it.
    final own = handheld ? null : Platform.environment['PLAYMAKER_LIBRARY'];
    final folder = own == null || own.isEmpty
        ? await getApplicationSupportDirectory()
        : Directory(own);
    // An iPhone keeps the two apart by itself, in folders without a name.
    if (own == null && !Platform.isIOS && !ownFolder(folder.path))
      throw StateError('This build must not open the data in ${folder.path}');
    final lib = Library(Directory('${folder.path}/plays'));
    final fresh = !lib.file('initialized').existsSync();
    // A new library starts in the language of the device, if there is one.
    if (fresh) {
      lib.directory.createSync(recursive: true);
      final code = PlatformDispatcher.instance.locale.languageCode;
      if (!lib.file('language').existsSync() &&
          Language.values.any((l) => l.locale.languageCode == code))
        lib.write('language', code);
    }
    lib.read(await rootBundle.loadString('assets/plays.json'));
    lib.greet = beta && !lib.file('greeted').existsSync();
    if (fresh) {
      lib.write('unseen', jsonEncode(['welcome', '3D', ...newParts]));
    }
    lib.unseen = lib._unseen();
    lib.live = true;
    return lib;
  }

  /// A beta never opens the data of the normal app, nor the other way round.
  /// The platform names the folder after the application.
  static bool ownFolder(String path, {bool? isBeta}) =>
      (isBeta ?? beta) ==
      RegExp(r'org\.playmaker\.beta|Playmaker Beta').hasMatch(path);

  static const newParts = ['Footwork', 'Ball Handling'];

  /// What a new coach has not been shown yet. Empty for everyone who had the
  /// app before.
  Set<String> unseen = {};
  Set<String> _unseen() {
    try {
      return {...jsonDecode(file('unseen').readAsStringSync()) as List};
    } catch (_) {
      return {};
    }
  }

  void saw(String part) {
    unseen.remove(part);
    try {
      write('unseen', jsonEncode([...unseen]));
    } on FileSystemException {
      // It is only shown once more.
    }
  }

  /// Whether this is the app itself, and not a test: only then does it look
  /// for a newer version.
  bool live = false;

  /// The first start of a beta explains where its plays come from.
  bool greet = false;

  /// Raised whenever a version stores something in a new way.
  static const format = 3;

  /// Keeps a copy of everything as the older version left it, before this
  /// version writes anything. The copy only counts once it is complete.
  void protect() {
    if (!file('initialized').existsSync()) return;
    final seen = file('format').existsSync()
        ? int.tryParse(file('format').readAsStringSync().trim()) ?? 0
        : 2;
    if (seen >= format) return;
    final copy = Directory('${directory.path}/backups/before-$format');
    if (!copy.existsSync()) {
      final part = Directory('${copy.path}.part');
      try {
        if (part.existsSync()) part.deleteSync(recursive: true);
        part.createSync(recursive: true);
        for (final f in directory.listSync(
          recursive: true,
          followLinks: false,
        )) {
          final name = f.path.substring(directory.path.length + 1);
          // Videos next to a move are large, and no version changes them.
          if (f is! File ||
              name.startsWith('backups') ||
              name.startsWith('footage')) {
            continue;
          }
          final to = File('${part.path}/$name');
          to.parent.createSync(recursive: true);
          f.copySync(to.path);
          if (to.lengthSync() != f.lengthSync())
            throw FileSystemException('Incomplete copy', to.path);
        }
        part.renameSync(copy.path);
      } on FileSystemException catch (e) {
        throw BackupFailed(e);
      }
    }
    write('format', '$format');
  }

  File file(String name) => File('${directory.path}/$name');
  void write(String name, String text) {
    final temp = file('$name.tmp');
    try {
      temp.writeAsStringSync(text, flush: true);
      temp.renameSync(file(name).path);
    } on FileSystemException {
      // Half a file would only take the room that is missing.
      if (temp.existsSync()) temp.deleteSync();
      rethrow;
    }
  }

  String _seeds = '[]';

  /// The examples as they come with the app.
  late final Map<String, String> _examples = {
    for (final j in jsonDecode(_seeds))
      if (Play.parse(j) case final p) p.id: _drawn(p),
  };
  static String _drawn(Play p) {
    final j = p.toJson();
    ['changed', 'star', 'folder', 'tags'].forEach(j.remove);
    return jsonEncode(j);
  }

  /// Whether it is an example that nobody changed.
  bool untouched(Play p) => p.changed == 0 && _examples[p.id] == _drawn(p);

  void read(String seeds) {
    _seeds = seeds;
    directory.createSync(recursive: true);
    protect();
    if (!file('initialized').existsSync()) {
      for (final j in jsonDecode(seeds)) {
        save(Play.parse(j), touch: false);
      }
      write('initialized', '2');
      write('format', '$format');
    }
    try {
      language = Language.fromCode(file('language').readAsStringSync().trim());
    } catch (_) {
      language = Language.english;
    }
    final shade = file('appearance');
    if (shade.existsSync())
      theme = (int.tryParse(shade.readAsStringSync()) ?? 0).clamp(0, 2);
    try {
      look = Look.parse(jsonDecode(file('defaults').readAsStringSync()));
    } catch (_) {
      look = Look();
    }
    readFormations();
    load();
    dropClub();
    sweep();
    sweepFootage();
    final deleted = [
      for (final s in trash())
        if (s.kind == Scrap.play) s.content as Play?,
    ];
    nameAll();
    // An unreadable play may still own a picture, also one in the trash.
    if (damaged == 0 && !deleted.contains(null)) {
      try {
        forgetCasts();
      } on FileSystemException {
        // Another time.
      }
      Floors.all.prune({
        look.floor,
        for (final p in plays) p.look.floor,
        for (final p in deleted) p!.look.floor,
      });
    }
  }

  /// What the 4.0 beta noted for its club packs and club library, which are
  /// gone. Everything a coach made was always kept elsewhere.
  void dropClub() {
    try {
      if (file('club').existsSync()) file('club').deleteSync();
      final packs = Directory('${directory.path}/packs');
      if (packs.existsSync()) packs.deleteSync(recursive: true);
    } on FileSystemException {
      // Another time.
    }
  }

  /// The formations a coach keeps, newest first.
  List<Formation> formations = [];
  void readFormations() {
    formations = [];
    if (!file('formations').existsSync()) return;
    try {
      formations = [
        for (final j in jsonDecode(file('formations').readAsStringSync()))
          Formation.parse(j),
      ];
    } catch (_) {
      // Kept under another name, so saving a new one never erases it.
      file('formations').renameSync(file('formations.damaged').path);
    }
  }

  void saveFormations(List<Formation> value) {
    write('formations', jsonEncode(value));
    formations = value;
  }

  /// Every folder by name: the ones a coach made, also while empty, and the
  /// ones that came with a play.
  List<String> get folders {
    var kept = const <Object?>[];
    try {
      kept = jsonDecode(file('folders').readAsStringSync()) as List;
    } catch (_) {
      // None yet.
    }
    return Filed.tidy([...kept, for (final p in plays) p.folder], limit: false)
      ..sort(byName);
  }

  void addFolder(String name) {
    final clean = Filed.clean(name);
    if (clean.isEmpty) return;
    write('folders', jsonEncode(Filed.tidy([...folders, clean], limit: false)));
  }

  void prefer(Look value) {
    write('defaults', jsonEncode(value));
    look = value;
  }

  void load() {
    plays.clear();
    damaged = 0;
    for (final f in directory.listSync().whereType<File>().where(
      (f) => f.path.endsWith('.json'),
    )) {
      try {
        plays.add(Play.decode(f.readAsStringSync()));
      } catch (_) {
        damaged++;
      }
    }
    plays.sort(
      (a, b) => a.changed == b.changed
          ? a.tone.compareTo(b.tone)
          : b.changed.compareTo(a.changed),
    );
  }

  void save(Play p, {bool touch = true}) {
    if (touch) p.changed = DateTime.now().millisecondsSinceEpoch;
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(p.id))
      throw const FormatException('Bad identifier');
    write('${p.id}.json', jsonEncode(p));
  }

  void add(Play p) {
    p.id = uid();
    save(p);
    plays.insert(0, p);
  }

  Play? twin(Play p) => plays.where((o) => o.id == p.id).firstOrNull;
  // A play keeps its identity between devices, so a newer copy can update it.
  void receive(Play p, {bool replace = false}) {
    final picture = p.picture, came = p.cast;
    p
      ..picture = null
      ..cast = null;
    if (picture != null) Floors.all.store(p.look.floor, picture);
    final old = twin(p);
    if (old != null && !replace ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(p.id)) {
      add(p);
      _casting(p, came);
      return;
    }
    if (old != null) {
      p
        ..star = old.star
        ..folder = old.folder
        ..tags = [...old.tags];
    }
    save(p);
    plays.remove(old);
    plays.insert(0, p);
    _casting(p, came);
  }

  /// Names that came with a play. The ones of this device win.
  void _casting(Play p, Json? came) {
    if (came == null || castOf(p) != null) return;
    try {
      cast(p, Cast.parse(came));
    } catch (_) {
      // The play itself is here.
    }
  }

  /// For good, without the trash: only for a play without a mark on it.
  void delete(Play p) {
    file('${p.id}.json').deleteSync();
    plays.remove(p);
  }

  /// Asks for a picture from this device and keeps it as a floor.
  Future<String?> picture() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null) return null;
    final f = result.files.single;
    return Floors.all.add(f.bytes ?? await File(f.path!).readAsBytes(), uid());
  }

  /// What another device needs to show these plays the same way.
  /// Only with [casts] does it say who plays.
  static String bundle(List<Play> list, [Map<String, Cast>? casts]) {
    final sent = <String>{};
    final data = [
      for (final p in list)
        {
          ...p.toJson(),
          if (sent.add(p.look.floor))
            if (Floors.all.bytes(p.look.floor) case final bytes?)
              'picture': base64Encode(bytes),
          if (casts?[p.id] case final cast?) 'cast': cast,
        },
    ];
    return jsonEncode(data.length == 1 ? data.single : data);
  }

  Future<String?> pick() async {
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null) return null;
    final f = result.files.single;
    return inputFile(
      f.name,
      utf8.decode(f.bytes ?? await File(f.path!).readAsBytes()),
    );
  }

  static String fileName(String title) {
    final clean = title
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), ' ')
        .trim();
    return clean.isEmpty ? 'Play' : clean;
  }

  /// Opens Android's share sheet, or saves a file on a computer.
  /// Returns where the file went, or null when there is nothing to report.
  Future<String?> export(List<Play> list, [Map<String, Cast>? casts]) async {
    final title = list.length == 1 ? list.single.name : language.tr('Playbook');
    return exportText(title, bundle(list, casts));
  }

  Future<String?> exportText(
    String title,
    String text, {
    String suffix = extension,
  }) async {
    final name = '${fileName(title)}.$suffix';
    if (handheld) {
      await files.invokeMethod('share', {'name': name, 'text': text});
      return null;
    }
    var path = await FilePicker.platform.saveFile(
      dialogTitle: language.tr('Save for another device'),
      fileName: name,
    );
    if (path == null) return null;
    if (!path.endsWith('.$suffix')) path += '.$suffix';
    await File(path).writeAsString(text, flush: true);
    return path;
  }

  /// Asks a computer where a video should go.
  Future<String?> filmPath(String title) => savePath(title, 'mp4');

  /// Asks a computer where a finished file should go.
  Future<String?> savePath(String title, String suffix) async {
    final path = await FilePicker.platform.saveFile(
      dialogTitle: language.tr(suffix == 'mp4' ? 'Save the video' : 'Save'),
      fileName: '${fileName(title)}.$suffix',
    );
    return path == null || path.endsWith('.$suffix') ? path : '$path.$suffix';
  }

  /// Hands a finished file to Android's share sheet, or puts it at [path].
  Future<void> deliver(
    File film,
    String title,
    String? path, [
    String suffix = 'mp4',
  ]) async {
    if (path == null) {
      await files.invokeMethod('share', {
        'name': '${fileName(title)}.$suffix',
        'path': film.path,
      });
    } else {
      await film.copy(path);
      await film.delete();
    }
  }
}

/// One folder of moves or movements. A name in a file never decides its path.
class Files<T extends Item> {
  final Library library;
  final String folder, suffix;
  final T Function(String) decode;
  const Files(this.library, this.folder, this.suffix, this.decode);
  Directory get directory => Directory('${library.directory.path}/$folder');
  String _path(T w) {
    if (!Exercise.validId(w.id)) throw const FormatException('Bad identifier');
    return '$folder/${w.id}.$suffix';
  }

  List<T> read() {
    if (!directory.existsSync()) return [];
    final list = [
      for (final f in directory.listSync(followLinks: false))
        if (f is File && f.path.endsWith('.$suffix')) f,
    ]..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    final found = <T>[];
    for (final f in list) {
      try {
        final id = f.uri.pathSegments.last.split('.').first;
        if (Exercise.validId(id))
          found.add(decode(f.readAsStringSync())..id = id);
      } catch (_) {
        // A damaged file stays on disk and never hides the others.
        continue;
      }
    }
    return found;
  }

  bool has(T w) => library.file(_path(w)).existsSync();
  void save(T w) {
    directory.createSync(recursive: true);
    library.write(_path(w), jsonEncode(w));
  }

  /// Saves where it is kept without making it the last edited one.
  void refile(T w) {
    final target = library.file(_path(w));
    final modified = target.lastModifiedSync();
    save(w);
    target.setLastModifiedSync(modified);
  }
}

extension Covers<T extends Work> on Files<T> {
  /// Keeps an automatic picture, unless the work has changed meanwhile.
  bool cacheCover(T w, String before, Uint8List bytes) {
    if (!has(w) || jsonEncode(w) != before) return false;
    final target = library.file(_path(w));
    final modified = target.lastModifiedSync();
    final disk = decode(target.readAsStringSync())..id = w.id;
    if (jsonEncode(disk) != before) return false;
    w.setCover(bytes, custom: false);
    save(w);
    // Library order reflects the last edit, not background thumbnail work.
    target.setLastModifiedSync(modified);
    return true;
  }
}

extension Shelves on Library {
  /// Saves the folder and tags of a play, a move or a movement.
  void refile(Filed w) => switch (w) {
    final Play p => save(p, touch: false),
    final Exercise e => moves.refile(e),
    final Routine r => movements.refile(r),
    final Plan p => plans.refile(p),
    _ => throw ArgumentError('Not from the library'),
  };

  /// Gives a folder another name, or an empty one to let go of the folder
  /// and keep what is in it.
  void renameFolder(String from, String to) {
    final name = Filed.clean(to), old = from.toLowerCase();
    if (name.isNotEmpty) addFolder(name);
    for (final w in <Filed>[
      ...plays,
      ...moves.read(),
      ...movements.read(),
      ...plans.read(),
    ]) {
      if (w.folder.toLowerCase() == old) refile(w..folder = name);
    }
    write(
      'folders',
      jsonEncode([
        for (final f in folders)
          if (f == name || f.toLowerCase() != old) f,
      ]),
    );
    changes.value++;
  }

  Files<Exercise> get moves => Files(this, 'footwork', 'move', Exercise.decode);
  Files<Plan> get plans => Files(this, 'practice', 'plan', Plan.decode);
  Files<Routine> get movements =>
      Files(this, 'handling', 'routine', Routine.decode);

  /// The single moves a coach saved for reuse.
  List<Part> readParts() {
    if (!file('handling/moves').existsSync()) return [];
    try {
      return [
        for (final j in jsonDecode(file('handling/moves').readAsStringSync()))
          Part.parse(j),
      ];
    } catch (_) {
      // Kept under another name, so saving a new one never erases it.
      file('handling/moves').renameSync(file('handling/moves.damaged').path);
      return [];
    }
  }

  void saveParts(List<Part> parts) {
    movements.directory.createSync(recursive: true);
    write('handling/moves', jsonEncode(parts));
  }
}
