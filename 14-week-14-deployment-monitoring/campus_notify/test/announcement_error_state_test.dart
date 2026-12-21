import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/features/announcements/di.dart';
import 'package:campus_notify/features/announcements/domain/entities/announcement.dart';
import 'package:campus_notify/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:campus_notify/features/announcements/presentation/pages/announcement_page.dart';
import 'package:campus_notify/features/announcements/presentation/widgets/announcement_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Repository palsu dengan kegagalan yang bisa diatur per panggilan.
class _FakeAnnouncementRepository implements AnnouncementRepository {
  _FakeAnnouncementRepository({
    this.listFailure,
    this.detailFailure,
    this.failDetailTimes = 0,
    this.detail,
  });

  final Failure? listFailure;
  final Failure? detailFailure;
  int failDetailTimes;
  final Announcement? detail;
  int detailCalls = 0;

  @override
  Future<({List<Announcement> items, Failure? failure})>
  getAnnouncements() async {
    if (listFailure != null) {
      return (items: const <Announcement>[], failure: listFailure);
    }
    return (items: const <Announcement>[], failure: null);
  }

  @override
  Future<({Announcement? item, Failure? failure})> getAnnouncementById(
    String id,
  ) async {
    detailCalls++;
    if (detailFailure != null && failDetailTimes != 0) {
      if (failDetailTimes > 0) failDetailTimes--;
      return (item: null, failure: detailFailure);
    }
    return (item: detail, failure: null);
  }
}

void main() {
  group('AnnouncementList — keadaan gagal dan kosong', () {
    testWidgets('repository gagal menampilkan pesan error', (tester) async {
      final repo = _FakeAnnouncementRepository(
        listFailure: const ServerFailure('server tidak merespons'),
      );
      await tester.pumpWidget(
        ProviderScope(
          // Matikan auto-retry Riverpod 3 agar keadaan error bisa diamati.
          retry: (_, _) => null,
          overrides: [announcementRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: Scaffold(
              body: CustomScrollView(slivers: [AnnouncementList()]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Gagal memuat pengumuman'), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('data kosong menampilkan empty state', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            announcementRepositoryProvider.overrideWithValue(
              _FakeAnnouncementRepository(),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: CustomScrollView(slivers: [AnnouncementList()]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum ada pengumuman.'), findsOneWidget);
    });
  });

  group('AnnouncementPage — keadaan gagal, coba lagi, dan data hilang', () {
    testWidgets('error lalu Coba Lagi memuat ulang detail', (tester) async {
      final repo = _FakeAnnouncementRepository(
        detailFailure: const ServerFailure('koneksi terputus'),
        failDetailTimes: 1,
        detail: const Announcement(
          id: '3',
          title: 'Jadwal kuliah berubah',
          body: 'Kelas Mobile pindah ke Ruang A2 jam 13.00.',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          // Matikan auto-retry Riverpod 3 agar keadaan error bisa diamati.
          retry: (_, _) => null,
          overrides: [announcementRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: AnnouncementPage(id: '3')),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Gagal memuat detail pengumuman'),
        findsOneWidget,
      );
      expect(find.text('Coba Lagi'), findsOneWidget);

      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Jadwal kuliah berubah'), findsOneWidget);
      expect(
        find.textContaining('Gagal memuat detail pengumuman'),
        findsNothing,
      );
      expect(repo.detailCalls, 2);
    });

    testWidgets('id tidak ditemukan menampilkan pesan data tidak ada', (
      tester,
    ) async {
      final repo = _FakeAnnouncementRepository(detail: null);
      await tester.pumpWidget(
        ProviderScope(
          // Matikan auto-retry Riverpod 3 agar keadaan error bisa diamati.
          retry: (_, _) => null,
          overrides: [announcementRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: AnnouncementPage(id: '99')),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Tidak ada data untuk pengumuman dengan id: 99.'),
        findsOneWidget,
      );
    });
  });
}
