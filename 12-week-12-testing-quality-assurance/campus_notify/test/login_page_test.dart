import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/features/auth/di.dart';
import 'package:campus_notify/features/auth/domain/entities/auth_session_entity.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';
import 'package:campus_notify/features/auth/presentation/pages/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Repository palsu: perilaku login ditentukan pengujian.
class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.loginFailure});

  final Failure? loginFailure;
  int loginCalls = 0;

  @override
  Future<({AuthSessionEntity? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    if (loginFailure != null) return (session: null, failure: loginFailure);
    return (
      session: AuthSessionEntity(
        accessToken: 'token-access-$email',
        refreshToken: 'token-refresh-$email',
      ),
      failure: null,
    );
  }

  @override
  Future<({AuthSessionEntity? session, Failure? failure})>
  getSavedSession() async => (session: null, failure: null);

  @override
  Future<({bool success, Failure? failure})> logout() async =>
      (success: true, failure: null);

  @override
  Future<({String? token, Failure? failure})> refresh(
    String refreshToken,
  ) async => (token: 'refreshed', failure: null);
}

Future<void> _pumpLogin(WidgetTester tester, AuthRepository repo) async {
  final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
      GoRoute(
        path: '/',
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('beranda palsu'))),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester, String email, String password) async {
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), password);
  await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
  await tester.pumpAndSettle();
}

void main() {
  group('LoginPage', () {
    testWidgets('tampilan awal: dua kolom isian dan tombol Masuk', (
      tester,
    ) async {
      await _pumpLogin(tester, _FakeAuthRepository());

      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.widgetWithText(FilledButton, 'Masuk'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Kata sandi'), findsOneWidget);
    });

    testWidgets('email tanpa @ menampilkan pesan tidak valid', (tester) async {
      final repo = _FakeAuthRepository();
      await _pumpLogin(tester, repo);

      await _submit(tester, 'bukan-email', 'password123');

      expect(find.text('Email tidak valid.'), findsOneWidget);
      expect(find.text('beranda palsu'), findsNothing);
      expect(
        repo.loginCalls,
        0,
        reason: 'validasi domain menolak sebelum repo',
      );
    });

    testWidgets('password kurang dari 6 karakter ditolak', (tester) async {
      final repo = _FakeAuthRepository();
      await _pumpLogin(tester, repo);

      await _submit(tester, 'mhs@campus.ac.id', '123');

      expect(find.text('Password minimal 6 karakter.'), findsOneWidget);
      expect(repo.loginCalls, 0);
    });

    testWidgets('login valid berpindah ke beranda', (tester) async {
      final repo = _FakeAuthRepository();
      await _pumpLogin(tester, repo);

      await _submit(tester, 'mhs@campus.ac.id', 'password123');

      expect(repo.loginCalls, 1);
      expect(find.text('beranda palsu'), findsOneWidget);
      expect(find.text('Email tidak valid.'), findsNothing);
    });

    testWidgets('kegagalan repository ditampilkan sebagai pesan error', (
      tester,
    ) async {
      final repo = _FakeAuthRepository(
        loginFailure: const AuthFailure('Email atau password salah.'),
      );
      await _pumpLogin(tester, repo);

      await _submit(tester, 'mhs@campus.ac.id', 'password123');

      expect(find.text('Email atau password salah.'), findsOneWidget);
      expect(find.text('beranda palsu'), findsNothing);
      expect(repo.loginCalls, 1);
    });
  });
}
