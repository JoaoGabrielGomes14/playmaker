import 'dart:math' as math;
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'codes.dart';

/// Bytes on their way from a screen to a camera, as one still QR code or as a
/// series without an end.
///
/// The bytes are cut into blocks. The first codes carry one block each, and
/// every later one a different mixture (XOR) of about half of them, which
/// follows from its number alone. Whoever scans can therefore begin at any
/// moment and miss any code: as many different codes as there are blocks, and
/// one or two more, are always enough. This is a random linear fountain code.
///
/// Each code: PMQ, format, 4 bytes of the checksum of everything, 3 of its
/// length, 4 of the number of the code, the block, and a CRC-32 of it all.
class Beam {
  static const mark = [0x50, 0x4d, 0x51], format = 1;
  static const _head = 15, _tail = 4;

  /// Measured with tool/codes.dart: version 20 is read in every scene, also
  /// soft, far and dark ones. A still code gets many tries, so it may be denser.
  static final _wide = Code.room(20, 0), _still = Code.room(25, 0);

  /// Shown in a second. Each stays for five pictures of a 60 Hz screen, and
  /// the slowest webcam in the dark still catches ten.
  static const pace = Duration(microseconds: 83333), caught = 10;

  /// No more than the length can say.
  static const most = 0xffffff - 16;

  final Uint8List _data;
  final int _size;

  /// How many blocks there are. One means a single still code.
  late final int count = (_data.length / _size).ceil();
  Beam._(this._data, this._size);
  factory Beam(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > most)
      throw ArgumentError('Nothing, or too much');
    // The checksum goes first, so its first bytes also tell transfers apart.
    final data = Uint8List(bytes.length + 16)
      ..setAll(0, sha256.convert(bytes).bytes.take(16))
      ..setAll(16, bytes);
    final still = data.length + _head + _tail <= _still;
    return Beam._(data, still ? data.length : _wide - _head - _tail);
  }

  /// How long a scan takes, as far as one can know.
  Duration get estimate => timeFor(_data.length - 16);
  static Duration timeFor(int bytes) {
    if (bytes + 16 + _head + _tail <= _still) return const Duration(seconds: 1);
    final blocks = (bytes + 16) / (_wide - _head - _tail);
    return Duration(seconds: math.max(2, (1 + (blocks + 2) / caught).ceil()));
  }

  /// What the code with this [number] carries.
  Uint8List frame(int number) {
    final out = Uint8List(_head + _size + _tail),
        view = ByteData.sublistView(out);
    out
      ..setAll(0, mark)
      ..[3] = format
      ..setRange(4, 8, _data)
      ..[8] = _data.length >> 16;
    view
      ..setUint16(9, _data.length & 0xffff)
      ..setUint32(11, number);
    final block = Uint8List.sublistView(out, _head, _head + _size);
    for (final i in _parts(number, count)) {
      final from = i * _size, to = math.min(from + _size, _data.length);
      for (var k = from; k < to; k++) {
        block[k - from] ^= _data[k];
      }
    }
    view.setUint32(_head + _size, _crc(out, _head + _size));
    return out;
  }

  /// Every code of a series is as large as the others.
  Code code(int number) => Code.of(frame(number), version: count == 1 ? 1 : 20);
}

/// The blocks that are mixed in the code with this [number]. Both sides have
/// to agree on it for ever, so a change here is a new [Beam.format].
Iterable<int> _parts(int number, int count) sync* {
  if (number < count) {
    yield number;
    return;
  }
  // The end of MurmurHash3 scatters consecutive numbers. What it gives must
  // not depend on them linearly, or mixtures would repeat each other.
  var any = false;
  for (var word = 0; word * 32 < count; word++) {
    var h = (number * 0x9e3779b1 + word * 0x85ebca77) & 0xffffffff;
    h = ((h ^ h >> 16) * 0x85ebca6b) & 0xffffffff;
    h = ((h ^ h >> 13) * 0xc2b2ae35) & 0xffffffff;
    h ^= h >> 16;
    for (var bit = 0; bit < 32 && word * 32 + bit < count; bit++) {
      if (h >> bit & 1 == 0) continue;
      any = true;
      yield word * 32 + bit;
    }
  }
  if (!any) yield number % count;
}

final _table = Uint32List.fromList([
  for (var n = 0; n < 256; n++)
    () {
      var c = n;
      for (var k = 0; k < 8; k++) {
        c = c & 1 == 1 ? 0xedb88320 ^ c >> 1 : c >> 1;
      }
      return c;
    }(),
]);
int _crc(Uint8List data, int length) {
  var c = 0xffffffff;
  for (var i = 0; i < length; i++) {
    c = _table[(c ^ data[i]) & 255] ^ c >> 8;
  }
  return c ^ 0xffffffff;
}

/// What a code meant to the one who scans.
enum Caught {
  /// Not one of ours.
  other,

  /// From a later version of the app.
  newer,

  /// Ours, but not as it was shown.
  damaged,

  /// Nothing that was not known.
  repeated,
  more,

  /// Everything is here and correct.
  done,

  /// Everything is here, but it is not what was sent. It starts over.
  wrong,
}

/// Puts a [Beam] together again from its codes, in any order.
class Catcher {
  int _id = -1, _length = 0, _size = 0, _count = 0, _have = 0;

  /// For each block the mixture that is solved for it: which blocks are
  /// still in it, then its bytes.
  List<Uint32List?> _rows = [];
  Uint8List? result;

  /// How much is here, from 0 to 1.
  double get progress => _count == 0 ? 0 : _have / _count;
  int get bytes => _length;

  void clear() {
    _id = -1;
    _count = _have = 0;
    _rows = [];
    result = null;
  }

  Caught add(Uint8List code) {
    if (code.length < 4 || [0, 1, 2].any((i) => code[i] != Beam.mark[i]))
      return Caught.other;
    if (code[3] > Beam.format) return Caught.newer;
    final size = code.length - Beam._head - Beam._tail;
    if (size < 1 || code[3] != Beam.format) return Caught.damaged;
    final view = ByteData.sublistView(code);
    if (view.getUint32(code.length - 4) != _crc(code, code.length - 4))
      return Caught.damaged;
    final id = view.getUint32(4), number = view.getUint32(11);
    final length = code[8] << 16 | view.getUint16(9);
    if (length <= 16) return Caught.damaged;
    if (id != _id || length != _length || size != _size) {
      // The other device shows something else by now.
      clear();
      _id = id;
      _length = length;
      _size = size;
      _count = (length / size).ceil();
      _rows = List.filled(_count, null);
    }
    if (result != null) return Caught.repeated;
    final marks = (_count + 31) >> 5, words = (size + 3) >> 2;
    final row = Uint32List(marks + words);
    for (final i in _parts(number, _count)) {
      row[i >> 5] |= 1 << (i & 31);
    }
    Uint8List.sublistView(row, marks).setRange(0, size, code, Beam._head);
    // Takes out every block that is solved already.
    var free = -1;
    for (var i = 0; i < _count; i++) {
      if (row[i >> 5] >> (i & 31) & 1 == 0) continue;
      final known = _rows[i];
      if (known == null) {
        if (free < 0) free = i;
      } else {
        _mix(row, known);
      }
    }
    if (free < 0) return Caught.repeated;
    for (final other in _rows) {
      if (other != null && other[free >> 5] >> (free & 31) & 1 == 1) {
        _mix(other, row);
      }
    }
    _rows[free] = row;
    if (++_have < _count) return Caught.more;
    final all = Uint8List(_count * size);
    for (final (i, r) in _rows.indexed) {
      all.setRange(i * size, (i + 1) * size, Uint8List.sublistView(r!, marks));
    }
    final sent = Uint8List.sublistView(all, 16, length);
    final sum = sha256.convert(sent).bytes;
    if ([for (var i = 0; i < 16; i++) i].any((i) => sum[i] != all[i])) {
      clear();
      return Caught.wrong;
    }
    _rows = [];
    result = Uint8List.fromList(sent);
    return Caught.done;
  }

  static void _mix(Uint32List into, Uint32List from) {
    for (var i = 0; i < into.length; i++) {
      into[i] ^= from[i];
    }
  }
}
