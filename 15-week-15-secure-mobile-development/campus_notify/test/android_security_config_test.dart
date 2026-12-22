import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android manifest menolak backup dan cleartext', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final networkConfig = File(
      'android/app/src/main/res/xml/network_security_config.xml',
    ).readAsStringSync();

    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:usesCleartextTraffic="false"'));
    expect(
      manifest,
      contains('android:networkSecurityConfig="@xml/network_security_config"'),
    );
    expect(networkConfig, contains('cleartextTrafficPermitted="false"'));
    expect(networkConfig, contains('<certificates src="system" />'));
  });
}
