import 'dart:developer' as developer;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

/// Telemetry beta: satu event Analytics non-sensitif dan pengiriman error uji
/// ke Crashlytics.
///
/// Semua panggilan plugin dibungkus try/catch supaya widget test (tanpa
/// channel platform) dan perangkat tanpa layanan Google tidak ikut gagal.
class Telemetry {
  const Telemetry._();

  /// Event `announcement_opened`: pengguna membuka detail pengumuman.
  /// Parameter hanya `screen_name`; tanpa id, judul, penulis, atau isi.
  static Future<void> logAnnouncementOpened() async {
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: 'announcement_opened',
        parameters: {'screen_name': 'detail'},
      );
    } catch (error) {
      developer.log('Analytics dilewati: ${error.runtimeType}');
    }
  }

  /// Error non-fatal buatan untuk verifikasi dashboard Crashlytics.
  static Future<void> recordTestNonFatal() async {
    try {
      await FirebaseCrashlytics.instance.recordError(
        StateError('Uji non-fatal beta Campus Notify'),
        StackTrace.current,
        reason: 'uji_telemetry_beta',
        fatal: false,
      );
    } catch (error) {
      developer.log('Crashlytics dilewati: ${error.runtimeType}');
    }
  }

  /// Crash fatal buatan; hanya dipanggil dari panel uji build beta.
  static void crashForTest() {
    try {
      FirebaseCrashlytics.instance.crash();
    } catch (error) {
      developer.log('Crashlytics dilewati: ${error.runtimeType}');
    }
  }
}

/// Panel uji hanya ikut jika build memakai `--dart-define=TELEMETRY_TEST=true`.
const bool telemetryTestEnabled = bool.fromEnvironment('TELEMETRY_TEST');
