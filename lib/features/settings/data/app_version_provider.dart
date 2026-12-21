import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The app's version from pubspec.yaml with its build number, e.g.
/// "1.0.0 (12)" for `version: 1.0.0+12` (MS-a); just "1.0.0" when there is
/// no build number. Read once.
///
/// Bump `version:` in pubspec.yaml and More and About follow by themselves.
final appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return versionLabel(info.version, info.buildNumber);
});

/// "1.0.0" + "12" → "1.0.0 (12)".
String versionLabel(String version, String build) =>
    build.trim().isEmpty ? version : '$version (${build.trim()})';
