import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../routes.dart';
import '../providers/search_providers.dart';
import 'announcement_tile.dart';
import 'empty_announcement_state.dart';

/// Daftar pengumuman beserta status loading, error, dan empty.
///
/// Mengembalikan sliver supaya bisa ditanam di [CustomScrollView] halaman
/// (`home_page.dart`). Dengan `SliverList.builder` hanya baris yang terlihat
/// yang dibangun; daftar 200 item tidak lagi membangun 200 `ListTile`.
///
/// Widget ini hanya membaca provider hasil filter
/// ([filteredAnnouncementsProvider]). Aturan pencarian ada di domain
/// (`SearchAnnouncements`), bukan di sini.
class AnnouncementList extends ConsumerWidget {
  const AnnouncementList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(filteredAnnouncementsProvider);

    return state.when(
      loading: () => const SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      error: (err, _) => SliverToBoxAdapter(child: _ErrorView(message: '$err')),
      data: (items) {
        if (items.isEmpty) {
          return const SliverToBoxAdapter(child: _EmptyResult());
        }
        return SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, index) {
            final announcement = items[index];
            return AnnouncementTile(
              key: ValueKey(announcement.id),
              announcement: announcement,
              onTap: () => context.go(AppRoutes.announcement(announcement.id)),
            );
          },
        );
      },
    );
  }
}

/// Empty state yang membaca query sendiri.
///
/// Dipisah supaya [AnnouncementList] tidak perlu `watch` query penuh: daftar
/// hanya dibangun ulang saat hasil filter berubah, bukan tiap ketikan.
class _EmptyResult extends ConsumerWidget {
  const _EmptyResult();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(searchQueryProvider);
    return EmptyAnnouncementState(query: query);
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Text(
          'Gagal memuat pengumuman: $message',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
  }
}
