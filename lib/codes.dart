@DefaultAsset('package:playmaker/codes.dart')
library;

import 'dart:ffi';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';

// The library is built from native/scan by hook/build.dart.
@Native<Int32 Function(Pointer<Uint8>, Int32, Int32, Int32, Pointer<Uint8>)>(
  symbol: 'playmaker_code_make',
)
external int _make(
  Pointer<Uint8> data,
  int size,
  int level,
  int version,
  Pointer<Uint8> out,
);
@Native<
  Int32 Function(Pointer<Uint8>, Int32, Int32, Int32, Pointer<Uint8>, Int32)
>(symbol: 'playmaker_code_read')
external int _read(
  Pointer<Uint8> grey,
  int width,
  int height,
  int stride,
  Pointer<Uint8> out,
  int room,
);

/// A QR code: [side] * [side] squares, 1 where dark.
class Code {
  final int side;
  final Uint8List dark;
  const Code(this.side, this.dark);

  /// The most bytes any code holds.
  static const most = 2953;

  /// The bytes that fit at the levels L, M, Q and H, by version.
  static int room(int version, int level) => _room[version - 1][level];

  /// Error correction [level] 0 to 3 is L, M, Q and H. The code is at least
  /// [version] large, so a series keeps its size.
  factory Code.of(Uint8List data, {int level = 0, int version = 1}) =>
      using((a) {
        final from = a<Uint8>(data.length)
          ..asTypedList(data.length).setAll(0, data);
        final out = a<Uint8>(177 * 177);
        final side = _make(from, data.length, level, version, out);
        if (side == 0) throw ArgumentError('Too much for one code');
        return Code(side, Uint8List.fromList(out.asTypedList(side * side)));
      });

  /// What a grey picture says, if there is a code in it.
  static Uint8List? read(Uint8List grey, int width, int height) => using((a) {
    final from = a<Uint8>(grey.length)
      ..asTypedList(grey.length).setAll(0, grey);
    final out = a<Uint8>(most);
    final size = _read(from, width, height, width, out, most);
    return size == 0 ? null : Uint8List.fromList(out.asTypedList(size));
  });
}

/// By version and level, for bytes.
const _room = [
  [17, 14, 11, 7],
  [32, 26, 20, 14],
  [53, 42, 32, 24],
  [78, 62, 46, 34],
  [106, 84, 60, 44],
  [134, 106, 74, 58],
  [154, 122, 86, 64],
  [192, 152, 108, 84],
  [230, 180, 130, 98],
  [271, 213, 151, 119],
  [321, 251, 177, 137],
  [367, 287, 203, 155],
  [425, 331, 241, 177],
  [458, 362, 258, 194],
  [520, 412, 292, 220],
  [586, 450, 322, 250],
  [644, 504, 364, 280],
  [718, 560, 394, 310],
  [792, 624, 442, 338],
  [858, 666, 482, 382],
  [929, 711, 509, 403],
  [1003, 779, 565, 439],
  [1091, 857, 611, 461],
  [1171, 911, 661, 511],
  [1273, 997, 715, 535],
  [1367, 1059, 751, 593],
  [1465, 1125, 805, 625],
  [1528, 1190, 868, 658],
  [1628, 1264, 908, 698],
  [1732, 1370, 982, 742],
  [1840, 1452, 1030, 790],
  [1952, 1538, 1112, 842],
  [2068, 1628, 1168, 898],
  [2188, 1722, 1228, 958],
  [2303, 1809, 1283, 983],
  [2431, 1911, 1351, 1051],
  [2563, 1989, 1423, 1093],
  [2699, 2099, 1499, 1139],
  [2809, 2213, 1579, 1219],
  [2953, 2331, 1663, 1273],
];
