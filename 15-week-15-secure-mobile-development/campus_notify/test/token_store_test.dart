import 'package:campus_notify/data/token_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'access-lama',
      'refresh_token': 'refresh-lama',
      'ai_api_key': 'key-rahasia',
      'ai_quota_2026-12-22': '3',
    });
  });

  test('clear hanya menghapus token, bukan seluruh secure storage', () async {
    final store = TokenStore();

    await store.clear();

    expect(await store.readAccess(), isNull);
    expect(await store.readRefresh(), isNull);
    const storage = FlutterSecureStorage();
    expect(await storage.read(key: 'ai_api_key'), 'key-rahasia');
    expect(await storage.read(key: 'ai_quota_2026-12-22'), '3');
  });
}
