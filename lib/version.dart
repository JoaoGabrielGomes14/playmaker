import 'dart:io';
import 'package:flutter/foundation.dart';

/// The same as in pubspec.yaml, which test/version_test.dart checks.
const version = '4.1.0-beta.1';

/// A beta is a separate app, Playmaker Beta, with its own ID, icon and data.
/// Each platform decides the same from the version in pubspec.yaml.
final bool beta = version.contains('-beta');
final String appName = beta ? 'Playmaker Beta' : 'Playmaker';

/// A phone or tablet, where the system shares, prints and reads videos.
final bool handheld = Platform.isAndroid || Platform.isIOS;

/// Whether fingers are the usual way to use this device.
bool get onTouch =>
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS;
