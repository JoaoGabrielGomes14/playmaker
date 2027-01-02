import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'backup.dart';
import 'cover.dart';
import 'filing.dart';
import 'floors.dart';
import 'footwork.dart';
import 'handling.dart';
import 'model.dart';
import 'roster.dart';
import 'storage.dart';
import 'version.dart';

/// Plays, footwork and ball handling as they go to another device by QR code.
/// Pictures are large, so they only come along when asked for, and names of
/// players as well, because they may be children.
class Parcel {
  final List<Play> plays;
  final List<Exercise> moves;
  final List<Routine> movements;
  final Map<String, String> _pictures;
  final Map<String, Object?> _casts;

  /// The ones that have a picture of their own, which was left out.
  final Set<String> _bare;
  Parcel._(
    this.plays,
    this.moves,
    this.movements,
    this._pictures,
    this._casts,
    this._bare,
  );
  bool get bare => _bare.isNotEmpty;
  int get length => plays.length + moves.length + movements.length;

  /// Everything a coach made or changed. The examples that nobody touched are
  /// on the other device already.
  static List<Filed> own(Library lib) => [
    ...lib.plays.where((p) => !lib.untouched(p)).toList()
      ..sort((a, b) => b.changed.compareTo(a.changed)),
    ...lib.moves.read(),
    ...lib.movements.read(),
  ];

  /// Whether it has a floor photo or a chosen thumbnail.
  static bool pictured(Filed w) => switch (w) {
    final Play p => Floors.all.bytes(p.look.floor) != null,
    final Work w => w.customCover,
    _ => false,
  };

  static Uint8List pack(
    Iterable<Filed> items, {
    bool pictures = false,
    Map<String, Cast> casts = const {},
  }) => squeeze(write(items, pictures: pictures, casts: casts));

  static Uint8List squeeze(String text) => Uint8List.fromList(
    ZLibEncoder(
      level: 9,
      memLevel: 9,
      dictionary: _common,
    ).convert(utf8.encode(text)),
  );

  static String write(
    Iterable<Filed> items, {
    bool pictures = false,
    Map<String, Cast> casts = const {},
  }) {
    final photos = <String, String>{}, bare = <String>[];
    Json plain(Filed w) {
      switch (w) {
        case final Play p:
          final j = p.toJson()..remove('changed');
          final photo = Floors.all.bytes(p.look.floor);
          if (photo != null && pictures) {
            photos[p.look.floor] = base64Encode(photo);
          } else if (photo != null || !Floors.stock(p.look.floor)) {
            j['floor'] = '';
            bare.add(p.id);
          }
          return j;
        case final Work w:
          final j = w.toJson();
          // The app makes the automatic ones by itself.
          if (!w.customCover || !pictures) j.remove('cover');
          if (w.customCover && !pictures) bare.add(w.id);
          return j;
        default:
          throw ArgumentError('Not for sharing');
      }
    }

    final plays = [for (final p in items.whereType<Play>()) plain(p)];
    final moves = [for (final w in items.whereType<Exercise>()) plain(w)];
    final others = [for (final w in items.whereType<Routine>()) plain(w)];
    return jsonEncode({
      'app': version,
      if (plays.isNotEmpty) 'plays': plays,
      if (moves.isNotEmpty) 'footwork': moves,
      if (others.isNotEmpty) 'handling': others,
      if (bare.isNotEmpty) 'bare': bare,
      if (photos.isNotEmpty) 'pictures': photos,
      if (casts.isNotEmpty) 'casts': casts,
    });
  }

  /// Reads all of it or fails: nothing is left out in silence.
  factory Parcel.open(Uint8List bytes) {
    final out = BytesBuilder(copy: false);
    final sink = ZLibDecoder(dictionary: _common).startChunkedConversion(
      ByteConversionSink.withCallback((all) => out.add(all)),
    );
    // A few bytes can claim to become any number of them.
    var size = 0;
    final counter = ZLibDecoder(dictionary: _common).startChunkedConversion(
      _Limit((n) {
        if ((size += n) > 200000000) throw const FormatException('Too much');
      }),
    );
    for (var i = 0; i < bytes.length; i += 4096) {
      counter.add(bytes.sublist(i, (i + 4096).clamp(0, bytes.length)));
    }
    counter.close();
    sink
      ..add(bytes)
      ..close();
    final j = jsonDecode(utf8.decode(out.takeBytes())) as Json;
    List<Object?> list(String key) => j[key] as List? ?? const [];
    final moves = [
      for (final m in list('footwork')) Exercise.decode(jsonEncode(m)),
    ];
    final movements = [
      for (final m in list('handling')) Routine.decode(jsonEncode(m)),
    ];
    for (final w in <Work>[...moves, ...movements]) {
      if (w.cover case final cover?) validateCover(cover);
    }
    final parcel = Parcel._(
      [for (final p in list('plays')) Play.parse(p as Json)],
      moves,
      movements,
      Map<String, String>.from(j['pictures'] as Map? ?? {}),
      Map<String, Object?>.from(j['casts'] as Map? ?? {}),
      {...list('bare').cast<String>()},
    );
    final ids = <String>{};
    for (final w in parcel.all) {
      final id = w is Play ? w.id : (w as Item).id;
      if (!RegExp(r'^[a-zA-Z0-9_-]{1,80}$').hasMatch(id) || !ids.add(id))
        throw const FormatException('Bad identifier');
    }
    if (parcel.length == 0) throw const FormatException('Nothing in it');
    return parcel;
  }
  List<Filed> get all => [...plays, ...moves, ...movements];

  /// Compares it with what is here. Nothing happens before [Restoring.apply].
  Restoring into(Library lib, {DateTime? now}) {
    final time = now ?? DateTime.now();
    final kept = {
      for (final w in [...lib.moves.read(), ...lib.movements.read()]) w.id: w,
    };
    final files = <String, (String, int)>{};
    var n = 0;
    for (final w in all) {
      // The one on top there is on top here too.
      final at = time.millisecondsSinceEpoch - 10 * n++;
      switch (w) {
        case final Play p:
          final here = lib.twin(p);
          p.changed = at;
          _settle(p, here);
          if (_bare.contains(p.id) && here != null) {
            p.look.floor = here.look.floor;
          }
          files['${p.id}.json'] = (jsonEncode(p), at);
        case final Work w:
          final here = kept[w.id];
          _settle(w, here);
          if (_bare.contains(w.id) && (here?.customCover ?? false)) {
            w.setCover(here!.cover);
          }
          files[w is Exercise
              ? 'footwork/${w.id}.move'
              : 'handling/${w.id}.routine'] = (
            jsonEncode(w),
            at,
          );
      }
    }
    final folders = {
      for (final w in all)
        if (w.folder.isNotEmpty) w.folder,
    };
    if (folders.isNotEmpty) files['folders'] = (jsonEncode([...folders]), 0);
    if (_casts.isNotEmpty) files['lineups'] = (jsonEncode(_casts), 0);
    return Restoring(lib, Backup.of(files, _pictures), careful: true);
  }

  /// Where something is kept here stays the choice of this coach.
  static void _settle(Filed w, Filed? here) {
    if (here == null) return;
    w
      ..folder = here.folder
      ..tags = [...here.tags];
    if (w is Play && here is Play) w.star = here.star;
  }
}

class _Limit extends ByteConversionSinkBase {
  final void Function(int) more;
  _Limit(this.more);
  @override
  void add(List<int> chunk) => more(chunk.length);
  @override
  void close() {}
}

/// What most of the files say, so that a single play needs fewer bytes. Both
/// sides must have exactly this, so a change here is a new [Beam.format].
final _common = utf8.encode(
  '"options":[{"name":"","after":0,"slides":[{"highlights":[{"ink":[{"color":'
  '"tags":["","folder":"","cover":{"custom":true,"jpeg":"/9j/4AAQSkZJRgABAQAA'
  'AQABAAD/"caption":{"text":"","hold":{"kind":"Screen","points":[{"x":{"kind'
  '":"Shot","points":[{"x":"layup":true"bounce":true"wall":true,"style":"cine'
  'ma","drill":{"way":[[{"skill":"cross","set":{"hand":1.0{"skill":"between"{'
  '"skill":"behind"{"app":"","pictures":{"bare":["casts":{"handling":[{"handl'
  'ing":1,"id":"","name":"","note":"","facing":0.0,"view":{"angle":-0.54,"til'
  't":0.25,"zoom":1.0,"guides":false,"footprints":false,"defender":false,"mir'
  'rored":false,"speed":1.0,"start":0.0,"end":1.0,"loop":false},"parts":[{"sk'
  'ill":"jog","set":{"count":1.0}},{"skill":"pace","set":{}},{"skill":"floate'
  'r","set":{}}]}],"footwork":[{"footwork":2,"id":"","level":2,"settings":{"a'
  'ngle":-0.54,"tilt":0.25,"zoom":1.0,"guides":true,"footprints":true,"defend'
  'er":false,"mirrored":false,"speed":1.0,"start":0.0,"end":1.0,"loop":false}'
  ',"rightHanded":false,"name":"","description":"","keyPoint":"","mistake":""'
  ',"category":"Post","steps":[{"name":"","note":"","feet":[{"x":0.4,"y":-0.4'
  '6,"angle":106.0,"contact":"planted"},{"x":0.17,"y":0.0,"angle":119.0,"cont'
  'act":"pivot"}],"yaw":114.0,"weight":0.72,"bend":0.72,"seconds":0.56,"twist'
  '":18.0,"rise":0.12,"hold":"hip"},{"name":"","note":"","feet":[{"x":-0.32,"'
  'y":0.08,"angle":-20.0,"contact":"planted"},{"x":0.17,"y":0.0,"angle":8.0,"'
  'contact":"pivot"}],"yaw":-7.0,"weight":0.61,"bend":0.74,"seconds":0.32,"tw'
  'ist":0.0,"rise":0.12,"hold":"chest"}]}],"plays":[{"version":1,"name":"","d'
  'escription":"","id":"","full":false,"star":false,"tone":2,"floor":"","fans'
  '":false,"uniforms":true,"attackArms":true,"defenseArms":true,"speed":1.0,"'
  'changed":0,"slides":[{"items":[{"id":"a1","kind":"Attack","x":2.04,"y":5.8'
  '2,"num":"1","angle":52.0,"shape":"Circle","style":"Bold","color":null,"tex'
  't":null,"manual":false},{"id":"a2","kind":"Attack","x":4.66,"y":8.94,"num"'
  ':"2","angle":-9.0,"shape":"Circle","style":"Bold","color":null,"text":null'
  ',"manual":false},{"id":"a3","kind":"Attack","x":13.46,"y":6.53,"num":"3","'
  'angle":-77.0,"shape":"Circle","style":"Bold","color":null,"text":null,"man'
  'ual":false},{"id":"a4","kind":"Attack","x":14.46,"y":1.58,"num":"4","angle'
  '":-105.0,"shape":"Circle","style":"Bold","color":null,"text":null,"manual"'
  ':false},{"id":"a5","kind":"Attack","x":9.2,"y":9.23,"num":"5","angle":-47.'
  '0,"shape":"Circle","style":"Bold","color":null,"text":null,"manual":false}'
  ',{"id":"x1","kind":"Defense","x":3.48,"y":5.94,"num":"1","angle":-85.0,"sh'
  'ape":"Circle","style":"Bold","color":null,"text":null,"manual":false,"acti'
  'veArms":true},{"id":"x2","kind":"Defense","x":5.16,"y":7.53,"num":"2","ang'
  'le":-96.0,"shape":"Circle","style":"Bold","color":null,"text":null,"manual'
  '":false,"activeArms":true},{"id":"x3","kind":"Defense","x":10.78,"y":5.52,'
  '"num":"3","angle":-111.0,"shape":"Circle","style":"Bold","color":null,"tex'
  't":null,"manual":false,"activeArms":true},{"id":"x4","kind":"Defense","x":'
  '8.95,"y":2.52,"num":"4","angle":144.0,"shape":"Circle","style":"Bold","col'
  'or":null,"text":null,"manual":false,"activeArms":true},{"id":"x5","kind":"'
  'Defense","x":8.43,"y":7.48,"num":"5","angle":-100.0,"shape":"Circle","styl'
  'e":"Bold","color":null,"text":null,"manual":false,"activeArms":true}],"act'
  'ions":[{"kind":"Dribble","points":[{"x":2.04,"y":5.82},{"x":1.77,"y":4.35}'
  ',{"x":2.84,"y":2.23}],"from":"a1","to":null,"straight":false},{"kind":"Mov'
  'e","points":[{"x":3.48,"y":5.94},{"x":3.21,"y":3.98}],"from":"x1","to":nul'
  'l,"straight":false},{"kind":"Move","points":[{"x":8.95,"y":2.52},{"x":6.45'
  ',"y":2.19}],"from":"x4","to":null,"straight":false},{"kind":"Move","points'
  '":[{"x":10.78,"y":5.52},{"x":10.7,"y":3.8}],"from":"x3","to":null,"straigh'
  't":false},{"kind":"Move","points":[{"x":8.43,"y":7.48},{"x":8.26,"y":6.21}'
  '],"from":"x5","to":null,"straight":false},{"kind":"Pass","points":[{"x":5.'
  '16,"y":7.53},{"x":4.11,"y":6.09}],"from":"a2","to":"a3","straight":false},'
  '{"kind":"Move","points":[{"x":5.16,"y":7.53},{"x":4.11,"y":6.09}],"from":"'
  'x2","to":null,"straight":false}],"name":"","description":"","speed":3.0,"o'
  'wner":"a1","ball":null,"pending":null,"manualBall":false}]}',
);
