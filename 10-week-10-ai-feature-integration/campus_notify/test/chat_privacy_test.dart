import 'package:campus_notify/features/chat/domain/chat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('findSensitiveData', () {
    test('menolak NIK 16 digit', () {
      expect(findSensitiveData('NIK saya 3507123456789012'), SensitiveData.nik);
    });

    test('menolak nomor telepon Indonesia', () {
      expect(findSensitiveData('hubungi 081234567890'), SensitiveData.phone);
      expect(findSensitiveData('wa +6281234567890'), SensitiveData.phone);
    });

    test('menolak alamat email', () {
      expect(
        findSensitiveData('kirim ke budi@example.com'),
        SensitiveData.email,
      );
    });

    test('meloloskan pertanyaan biasa', () {
      expect(findSensitiveData('kapan jadwal ujian semester ini?'), isNull);
    });

    test('angka pendek bukan NIK', () {
      expect(findSensitiveData('ada 12 pengumuman baru'), isNull);
    });
  });
}
