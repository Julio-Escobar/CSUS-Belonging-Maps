import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// A bad merge once copied every top level key into UIApplicationSceneManifest,
// which hides the scene setup from iOS. These checks catch that before a build.
void main() {
  final plist = File('ios/Runner/Info.plist').readAsStringSync();

  int count(String key) => '<key>$key</key>'.allMatches(plist).length;

  test('each top level key shows up once', () {
    for (final key in [
      'CFBundleName',
      'CFBundleDisplayName',
      'CFBundleIdentifier',
      'NSLocationWhenInUseUsageDescription',
      'ITSAppUsesNonExemptEncryption',
      'UIApplicationSceneManifest',
    ]) {
      expect(count(key), 1, reason: key);
    }
  });

  test('scene manifest holds the scene setup directly', () {
    final start = plist.indexOf('<key>UIApplicationSceneManifest</key>');
    final sceneSetup = plist.indexOf(
      '<key>UIWindowSceneSessionRoleApplication</key>',
    );
    final between = plist.substring(start, sceneSetup);
    // Only the opening <dict> should sit between the two keys.
    expect('<key>'.allMatches(between).length, 1);
  });

  test('export compliance says no custom encryption', () {
    expect(
      plist,
      contains(
        RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false/>'),
      ),
    );
  });
}
