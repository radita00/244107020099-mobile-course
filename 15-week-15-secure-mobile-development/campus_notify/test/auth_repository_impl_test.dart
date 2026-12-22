import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/data/token_store.dart';
import 'package:campus_notify/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

/// Token store in-memory: menggantikan secure storage (plugin platform).
class _FakeTokenStore extends TokenStore {
  String? access;
  String? refresh;
  int saveCalls = 0;
  int clearCalls = 0;

  @override
  Future<void> save({required String access, required String refresh}) async {
    saveCalls++;
    this.access = access;
    this.refresh = refresh;
  }

  @override
  Future<String?> readAccess() async => access;

  @override
  Future<String?> readRefresh() async => refresh;

  @override
  Future<void> clear() async {
    clearCalls++;
    access = null;
    refresh = null;
  }
}

class _ThrowingTokenStore extends _FakeTokenStore {
  @override
  Future<void> save({required String access, required String refresh}) async {
    throw Exception('detail-rahasia-token');
  }
}

void main() {
  group('AuthRepositoryImpl', () {
    test('login valid menyimpan token dan mengembalikan sesi', () async {
      final store = _FakeTokenStore();
      final repo = AuthRepositoryImpl(tokenStore: store);

      final result = await repo.login(
        email: 'mhs@campus.ac.id',
        password: 'password123',
      );

      expect(result.failure, isNull);
      expect(result.session?.accessToken, 'mock-access-for-mhs@campus.ac.id');
      expect(store.access, 'mock-access-for-mhs@campus.ac.id');
      expect(store.refresh, 'mock-refresh-for-mhs@campus.ac.id');
    });

    test('email tanpa @ ditolak dan token tidak disimpan', () async {
      final store = _FakeTokenStore();
      final repo = AuthRepositoryImpl(tokenStore: store);

      final result = await repo.login(email: 'salah', password: 'password123');

      expect(result.failure, isA<ValidationFailure>());
      expect(result.session, isNull);
      expect(store.saveCalls, 0);
    });

    test('password pendek ditolak', () async {
      final repo = AuthRepositoryImpl(tokenStore: _FakeTokenStore());

      final result = await repo.login(
        email: 'mhs@campus.ac.id',
        password: '123',
      );

      expect(result.failure, isA<ValidationFailure>());
      expect(result.session, isNull);
    });

    test('getSavedSession mengembalikan sesi bila token tersimpan', () async {
      final store = _FakeTokenStore()
        ..access = 'a'
        ..refresh = 'r';
      final repo = AuthRepositoryImpl(tokenStore: store);

      final result = await repo.getSavedSession();

      expect(result.failure, isNull);
      expect(result.session?.accessToken, 'a');
      expect(result.session?.refreshToken, 'r');
    });

    test('getSavedSession mengembalikan null bila token kosong', () async {
      final repo = AuthRepositoryImpl(tokenStore: _FakeTokenStore());

      final result = await repo.getSavedSession();

      expect(result.failure, isNull);
      expect(result.session, isNull);
    });

    test('refresh dengan token kosong gagal dengan AuthFailure', () async {
      final repo = AuthRepositoryImpl(tokenStore: _FakeTokenStore());

      final result = await repo.refresh('');

      expect(result.failure, isA<AuthFailure>());
      expect(result.token, isNull);
    });

    test('refresh valid menyimpan access token baru', () async {
      final store = _FakeTokenStore();
      final repo = AuthRepositoryImpl(tokenStore: store);

      final result = await repo.refresh('refresh-lama');

      expect(result.failure, isNull);
      expect(result.token, startsWith('mock-access-renewed-'));
      expect(store.access, result.token);
      expect(store.refresh, 'refresh-lama');
    });

    test('logout membersihkan token', () async {
      final store = _FakeTokenStore()
        ..access = 'a'
        ..refresh = 'r';
      final repo = AuthRepositoryImpl(tokenStore: store);

      final result = await repo.logout();

      expect(result.success, isTrue);
      expect(store.clearCalls, 1);
      expect(store.access, isNull);
    });

    test('error penyimpanan tidak membocorkan detail exception', () async {
      final repo = AuthRepositoryImpl(tokenStore: _ThrowingTokenStore());

      final result = await repo.login(
        email: 'mhs@campus.ac.id',
        password: 'password123',
      );

      expect(result.failure, isA<LocalFailure>());
      expect(result.failure!.message, 'Gagal menyimpan sesi login.');
      expect(result.failure!.message, isNot(contains('rahasia')));
    });
  });
}
