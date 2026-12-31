/// The same as in pubspec.yaml, which test/version_test.dart checks.
const version = '3.0.0-beta.1';

/// A beta is a separate app, Playmaker Beta, with its own ID, icon and data.
/// Each platform decides the same from the version in pubspec.yaml.
final bool beta = version.contains('-beta');
final String appName = beta ? 'Playmaker Beta' : 'Playmaker';
