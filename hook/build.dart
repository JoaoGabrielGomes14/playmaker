import 'dart:io';
import 'package:code_assets/code_assets.dart';
import 'package:flutter_scene/build_hooks.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    // flutter_scene:init:start
    // Import .glb and .fscene sources under assets/, loadable by source path
    // with loadScene (and hot-reloadable). A no-op when there are no scenes.
    buildScenes(buildInput: input, buildOutput: output);
    // Compile .fmat materials under assets/, loadable by source path with
    // loadFmatMaterial (and hot-reloadable). A no-op when there are none.
    await buildMaterials(buildInput: input, buildOutput: output);
    // flutter_scene:init:end
    if (input.config.buildCodeAssets) await codes(input, output);
  });
}

/// The library that makes and reads QR codes, the same on every platform.
Future<void> codes(BuildInput input, BuildOutputBuilder output) async {
  final os = input.config.code.targetOS;
  Iterable<String> sources(String folder) => [
    for (final f in Directory.fromUri(
      input.packageRoot.resolve(folder),
    ).listSync().whereType<File>())
      if (RegExp(r'\.(cpp|cc|c)$').hasMatch(f.path))
        '$folder${f.uri.pathSegments.last}',
  ];
  await CBuilder.library(
    name: 'playmaker_scan',
    assetName: 'codes.dart',
    language: Language.cpp,
    std: 'c++20',
    sources: [
      'native/scan/code.cc',
      if (os == OS.android) 'native/scan/android.cc',
      if (os == OS.linux || os == OS.windows) 'native/scan/camera.cc',
      if (os == OS.linux) 'native/scan/camera_linux.cc',
      if (os == OS.windows) 'native/scan/camera_windows.cc',
      ...sources('native/scan/qrcodegen/'),
      ...sources('native/scan/zxing/'),
      ...sources('native/scan/zxing/qrcode/'),
    ],
    includes: ['native/scan/zxing'],
    // Nothing to ship beside it on a phone.
    cppLinkStdLib: os == OS.android ? 'c++_static' : null,
    libraries: [
      if (os == OS.windows) ...['mfuuid', 'ole32'] else 'm',
    ],
    defines: {'ZXING_INTERNAL': null},
    flags: [
      if (os == OS.windows) ...[
        '/utf-8',
        '/EHsc',
        '/DNOMINMAX',
      ] else
        '-fvisibility=hidden',
      // What is missing must stop the build, not the app on a phone.
      if (os == OS.android || os == OS.linux) '-Wl,--no-undefined',
    ],
  ).run(input: input, output: output);
}
