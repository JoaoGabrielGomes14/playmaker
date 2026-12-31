/// Where something is kept in the library, and what it is found by. Plays,
/// moves and movements all have it, and it stays with them when shared.
mixin Filed {
  String get name;

  /// The name of its folder, or empty.
  String folder = '';
  List<String> tags = [];
  static const longest = 60, most = 30;

  /// Everything written about it, for the search.
  Iterable<String> get notes;

  Map<String, dynamic> get filing => {
    if (folder.isNotEmpty) 'folder': folder,
    if (tags.isNotEmpty) 'tags': tags,
  };

  /// Only takes what makes sense, so a file from elsewhere always opens.
  void readFiling(Map<String, dynamic> j) {
    folder = clean(j['folder']);
    tags = tidy(j['tags'] is List ? j['tags'] as List : const []);
  }

  static String clean(Object? text) {
    if (text is! String) return '';
    final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return String.fromCharCodes(line.runes.take(longest)).trim();
  }

  /// Without empty ones and without the same one twice.
  static List<String> tidy(Iterable<Object?> list, {bool limit = true}) {
    final seen = <String>{};
    final all = [
      for (final t in list.map(clean))
        if (t.isNotEmpty && seen.add(t.toLowerCase())) t,
    ];
    return limit ? all.take(most).toList() : all;
  }

  bool tagged(String tag) =>
      tags.any((t) => t.toLowerCase() == tag.toLowerCase());

  static List<String> terms(String query) =>
      query.toLowerCase().split(RegExp(r'\s+')).where((w) => w != '').toList();

  /// Whether every word of the search is somewhere in it.
  bool matches(List<String> terms) {
    if (terms.isEmpty) return true;
    final all = [name, folder, ...tags, ...notes].join('\n').toLowerCase();
    return terms.every(all.contains);
  }

  /// The note that answers the search, when the name does not.
  String? found(List<String> terms) {
    if (terms.isEmpty) return null;
    final title = name.toLowerCase();
    if (terms.every(title.contains)) return null;
    final missing = terms.where((t) => !title.contains(t));
    for (final n in notes) {
      if (missing.any(n.toLowerCase().contains)) return n;
    }
    return null;
  }
}

/// Names in the order a person expects: U9 before U16, small or capital.
int byName(String a, String b) {
  String key(String s) => s.toLowerCase().replaceAllMapped(
    RegExp(r'\d+'),
    (m) => m[0]!.padLeft(8, '0'),
  );
  return key(a).compareTo(key(b));
}
