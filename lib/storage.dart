import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'floors.dart';
import 'footwork.dart';
import 'handling.dart';
import 'language.dart';
import 'model.dart';

const extension = 'playmaker';
const files = MethodChannel('playmaker/files');

// A mislabeled .footwork document must never enter the play importer.
String inputFile(String name, String text) {
  if (name.toLowerCase().endsWith('.footwork')) {
    Exercise.decode(text);
  }
  return text;
}

class Library {
  final Directory directory;
  final List<Play> plays = [];
  Language language = Language.english;
  void setLanguage(Language value) {
    write('language', value.locale.languageCode);
    language = value;
  }

  int theme = 0;
  // What a new play starts with.
  Look look = Look();
  // Files that could not be read. They stay on disk and never hide the rest.
  int damaged = 0;
  Library(this.directory) {
    Floors.all.directory = Directory('${directory.path}/floors');
  }
  static Future<Library> open() async {
    final folder = await getApplicationSupportDirectory();
    final lib = Library(Directory('${folder.path}/plays'));
    lib.read(await rootBundle.loadString('assets/plays.json'));
    return lib;
  }

  File file(String name) => File('${directory.path}/$name');
  void write(String name, String text) {
    final temp = file('$name.tmp');
    temp.writeAsStringSync(text, flush: true);
    temp.renameSync(file(name).path);
  }

  void read(String seeds) {
    directory.createSync(recursive: true);
    if (!file('initialized').existsSync()) {
      for (final j in jsonDecode(seeds)) {
        save(Play.parse(j), touch: false);
      }
      write('initialized', '2');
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
    load();
    // An unreadable play may still own a picture.
    if (damaged == 0)
      Floors.all.prune({look.floor, for (final p in plays) p.look.floor});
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
    final picture = p.picture;
    p.picture = null;
    if (picture != null) Floors.all.store(p.look.floor, picture);
    final old = twin(p);
    if (old != null && !replace ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(p.id)) {
      add(p);
      return;
    }
    if (old != null) p.star = old.star;
    save(p);
    plays.remove(old);
    plays.insert(0, p);
  }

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
  static String bundle(List<Play> list) {
    final sent = <String>{};
    final data = [
      for (final p in list)
        {
          ...p.toJson(),
          if (sent.add(p.look.floor))
            if (Floors.all.bytes(p.look.floor) case final bytes?)
              'picture': base64Encode(bytes),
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
  Future<String?> export(List<Play> list) async {
    final title = list.length == 1 ? list.single.name : language.tr('Playbook');
    return exportText(title, bundle(list));
  }

  Future<String?> exportText(
    String title,
    String text, {
    String suffix = extension,
  }) async {
    final name = '${fileName(title)}.$suffix';
    if (Platform.isAndroid) {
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
  Future<String?> filmPath(String title) async {
    final path = await FilePicker.platform.saveFile(
      dialogTitle: language.tr('Save the video'),
      fileName: '${fileName(title)}.mp4',
    );
    return path == null || path.endsWith('.mp4') ? path : '$path.mp4';
  }

  /// Hands a finished video to Android's share sheet, or puts it at [path].
  Future<void> deliver(File film, String title, String? path) async {
    if (path == null) {
      await files.invokeMethod('share', {
        'name': '${fileName(title)}.mp4',
        'path': film.path,
      });
    } else {
      await film.copy(path);
      await film.delete();
    }
  }
}

/// Only move files live here. Imported data never determines its path.
extension MoveFiles on Library {
  Directory get movesDirectory => Directory('${directory.path}/footwork');
  List<Exercise> readMoves() {
    if (!movesDirectory.existsSync()) return [];
    final list =
        movesDirectory
            .listSync(followLinks: false)
            .whereType<File>()
            .where((f) => f.path.endsWith('.move'))
            .toList()
          ..sort(
            (a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()),
          );
    final found = <Exercise>[];
    for (final f in list) {
      try {
        final id = f.uri.pathSegments.last.split('.').first;
        if (Exercise.validId(id))
          found.add(Exercise.decode(f.readAsStringSync())..id = id);
      } catch (_) {
        continue;
      }
    }
    return found;
  }

  String _moveFile(Exercise m) {
    if (!Exercise.validId(m.id)) throw const FormatException('Unknown move');
    return 'footwork/${m.id}.move';
  }

  bool cacheCover(Exercise m, String before, Uint8List bytes) {
    if (!hasMove(m) || jsonEncode(m) != before) return false;
    final target = file(_moveFile(m));
    final modified = target.lastModifiedSync();
    final disk = Exercise.decode(target.readAsStringSync())..id = m.id;
    if (jsonEncode(disk) != before) return false;
    m.setCover(bytes, custom: false);
    saveMove(m);
    // Library order reflects the last edit, not background thumbnail work.
    target.setLastModifiedSync(modified);
    return true;
  }

  bool hasMove(Exercise m) => file(_moveFile(m)).existsSync();

  void saveMove(Exercise m) {
    movesDirectory.createSync(recursive: true);
    write(_moveFile(m), jsonEncode(m));
  }

  void deleteMove(Exercise m) => file(_moveFile(m)).deleteSync();
}

/// Ball handling movements, and the single moves a coach saved for reuse.
extension RoutineFiles on Library {
  Directory get _routines => Directory('${directory.path}/handling');
  List<Routine> readRoutines() {
    if (!_routines.existsSync()) return [];
    final list = [
      for (final f in _routines.listSync(followLinks: false))
        if (f is File && f.path.endsWith('.routine')) f,
    ]..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    final found = <Routine>[];
    for (final f in list) {
      try {
        final id = f.uri.pathSegments.last.split('.').first;
        if (Exercise.validId(id))
          found.add(Routine.decode(f.readAsStringSync())..id = id);
      } catch (_) {
        // A damaged file stays on disk and never hides the others.
        continue;
      }
    }
    return found;
  }

  String _routineFile(Routine r) {
    if (!Exercise.validId(r.id)) throw const FormatException('Bad identifier');
    return 'handling/${r.id}.routine';
  }

  bool hasRoutine(Routine r) => file(_routineFile(r)).existsSync();
  void saveRoutine(Routine r) {
    _routines.createSync(recursive: true);
    write(_routineFile(r), jsonEncode(r));
  }

  void deleteRoutine(Routine r) => file(_routineFile(r)).deleteSync();

  List<Part> readParts() {
    try {
      return [
        for (final j in jsonDecode(file('handling/moves').readAsStringSync()))
          Part.parse(j),
      ];
    } catch (_) {
      return [];
    }
  }

  void saveParts(List<Part> parts) {
    _routines.createSync(recursive: true);
    write('handling/moves', jsonEncode(parts));
  }
}
