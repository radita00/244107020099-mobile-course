import 'package:campus_notify/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login -> cari pengumuman -> buka detail -> kembali', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle();

    // Sesi tersimpan dari percobaan sebelumnya bisa langsung membuka beranda.
    if (find.text('Daftar Pengumuman').evaluate().isEmpty) {
      await tester.enterText(find.byType(TextField).at(0), 'mhs@campus.ac.id');
      await tester.enterText(find.byType(TextField).at(1), 'password123');
      await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Daftar Pengumuman'), findsOneWidget);

    // Cari pengumuman berjudul "Pengumuman ujian" (data lokal repository).
    await tester.enterText(find.byType(TextField).first, 'ujian');
    await tester.pumpAndSettle();
    expect(find.text('Pengumuman ujian'), findsOneWidget);

    await tester.tap(find.text('Pengumuman ujian'));
    await tester.pumpAndSettle();

    expect(
      find.text('Jadwal ujian akan diumumkan melalui portal akademik.'),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Daftar Pengumuman'), findsOneWidget);
  });
}
