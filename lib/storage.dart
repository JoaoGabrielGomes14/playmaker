import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'model.dart';

class Library {
  final Directory directory;
  final List<Play> plays = [];
  int theme = 0;
  Library(this.directory);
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
    if (file('appearance').existsSync())
      theme = int.parse(file('appearance').readAsStringSync());
    for (final f in directory.listSync().whereType<File>().where(
      (f) => f.path.endsWith('.json'),
    )) {
      plays.add(Play.decode(f.readAsStringSync()));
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

  void delete(Play p) {
    file('${p.id}.json').deleteSync();
    plays.remove(p);
  }

  Future<Play?> importPlay() async {
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null) return null;
    final f = result.files.single;
    final data = f.bytes ?? await File(f.path!).readAsBytes();
    final p = Play.decode(utf8.decode(data));
    add(p);
    return p;
  }

  Future<bool> export(Play p) async {
    final bytes = utf8.encode(jsonEncode(p));
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Export play',
      fileName:
          '${p.name.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '_')}.play.json',
      bytes: bytes,
    );
    if (path == null) return false;
    if (!Platform.isAndroid) await File(path).writeAsBytes(bytes, flush: true);
    return true;
  }
}
