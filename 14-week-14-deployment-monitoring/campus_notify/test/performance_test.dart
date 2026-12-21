import 'package:campus_notify/features/announcements/domain/entities/announcement.dart';
import 'package:campus_notify/features/announcements/presentation/providers/announcements_providers.dart';
import 'package:campus_notify/features/announcements/presentation/providers/search_providers.dart';
import 'package:campus_notify/features/announcements/presentation/widgets/announcement_list.dart';
import 'package:campus_notify/features/announcements/presentation/widgets/announcement_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Daftar besar: cukup untuk membuktikan daftar dibangun malas (lazy).
final _many = List<Announcement>.generate(
  200,
  (i) => Announcement(id: '$i', title: 'Judul $i', body: 'Isi $i'),
);

Widget _harness(List<Announcement> items) {
  return ProviderScope(
    overrides: [announcementsProvider.overrideWith((ref) async => items)],
    child: const MaterialApp(
      home: Scaffold(body: CustomScrollView(slivers: [AnnouncementList()])),
    ),
  );
}

void main() {
  testWidgets('hanya baris yang terlihat yang dibangun (lazy list)', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(_many));
    await tester.pumpAndSettle();

    final built = tester.widgetList(find.byType(AnnouncementTile)).length;
    expect(built, lessThan(50), reason: 'terbangun $built dari 200 baris');
    expect(find.text('Judul 0'), findsOneWidget);
    expect(find.text('Judul 199'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Judul 199'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Judul 199'), findsOneWidget);
  });

  testWidgets('tiap baris punya RepaintBoundary sendiri', (tester) async {
    await tester.pumpWidget(_harness(_many));
    await tester.pumpAndSettle();

    expect(
      find.ancestor(
        of: find.byType(ListTile).first,
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
  });

  test('select hanya memberi tahu saat query berubah kosong/isi', () async {
    final container = ProviderContainer.test();
    var notifications = 0;
    container.listen(
      searchQueryProvider.select((query) => query.isEmpty),
      (_, _) => notifications++,
    );

    final notifier = container.read(searchQueryProvider.notifier);
    for (final text in ['a', 'ab', 'abc', 'abcd', 'abcde']) {
      notifier.setQuery(text);
    }
    expect(notifications, 1, reason: 'isi query berubah, isEmpty tetap false');

    notifier.clear();
    expect(notifications, 2, reason: 'kosong -> isi berubah');
  });
}
