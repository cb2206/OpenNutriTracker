import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Pins the HealthKit purpose strings in `ios/Runner/Info.plist` (#956).
///
/// Nothing in CI catches a missing purpose string. `ios-build` runs with
/// `--no-codesign` and never uploads, `ios-package` only signs, and the first
/// thing that inspects the bundle is Apple's `altool` at the moment it
/// rejects the upload — which is how 2.1.0's first release attempt failed,
/// after every other job had passed.
///
/// **`NSHealthUpdateUsageDescription` is required.** Apple's check is
/// static: the `health` plugin links HealthKit's write APIs. The app writes
/// meals to Health when the user opts in (Settings → Apple Health → Write
/// meals), so the string describes that.
void main() {
  final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();

  String? valueFor(String key) => RegExp(
        '<key>$key</key>\\s*<string>(.*?)</string>',
        dotAll: true,
      ).firstMatch(infoPlist)?.group(1);

  group('HealthKit purpose strings', () {
    test('the read string is present and says what is read', () {
      final share = valueFor('NSHealthShareUsageDescription');
      expect(share, isNotNull);
      expect(share, contains('workouts'));
    });

    // The one that was missing. Apple rejects the upload without it, and the
    // rejection arrives only after a full build, sign and package cycle.
    test('the write string is present', () {
      expect(
        valueFor('NSHealthUpdateUsageDescription'),
        isNotNull,
        reason: 'altool rejects the build with error 90683 without this key',
      );
    });

    // The app now writes to Health, but only meals, and only after the user
    // switches "Write meals to Apple Health" on. The string has to say both,
    // so it cannot be read as the app writing on its own (#926).
    test('the write string says what is written, and only on opt-in', () {
      final update = valueFor('NSHealthUpdateUsageDescription')!.toLowerCase();
      expect(update, contains('meals'));
      expect(
        update,
        contains('nothing is written unless you switch this on'),
        reason:
            'writing is opt-in; the string must not read as if the app '
            'writes to Health by default',
      );
    });
  });
}
