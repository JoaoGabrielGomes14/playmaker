import 'package:flutter/foundation.dart';

/// What the court shows for a player of the roster: a name under the circle,
/// and the number of their shirt in it. Either can be empty.
typedef Called = ({String name, String number});

/// The names to show, by play and by the number on the court ("4" or "x4").
/// They are kept apart from the plays, so that no file of a play ever holds
/// one unless the coach asks for it.
class Names extends ChangeNotifier {
  Names._();
  static final all = Names._();
  var _of = const <String, Map<String, Called>>{};
  Map<String, Called> of(String play) => _of[play] ?? const {};
  void show(Map<String, Map<String, Called>> value) {
    _of = value;
    notifyListeners();
  }
}
