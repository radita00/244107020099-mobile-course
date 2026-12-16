import 'dart:typed_data';

import 'package:campus_notify/features/chat/data/ai_quota.dart';
import 'package:campus_notify/features/chat/di.dart';
import 'package:campus_notify/features/chat/domain/chat.dart';
import 'package:campus_notify/features/chat/presentation/pages/chat_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAi implements AiService {
  _FakeAi(this.chunks);

  final List<String> chunks;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Stream<String> ask(String prompt) async* {
    for (final chunk in chunks) {
      yield chunk;
    }
  }

  @override
  Stream<String> askWithImage({
    required Uint8List bytes,
    required String mimeType,
    required ImageTask task,
  }) {
    return ask(task.name);
  }
}

class _MemoryQuota implements QuotaStore {
  final _values = <String, int>{};

  @override
  Future<int> read(String key) async => _values[key] ?? 0;

  @override
  Future<void> write(String key, int value) async => _values[key] = value;
}

Future<void> _pumpChat(
  WidgetTester tester, {
  required AiService primary,
  AiService? fallback,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        geminiAiServiceProvider.overrideWithValue(primary),
        offlineAiServiceProvider.overrideWithValue(
          fallback ?? _FakeAi(['offline']),
        ),
        aiQuotaProvider.overrideWithValue(AiQuota(store: _MemoryQuota())),
      ],
      child: const MaterialApp(home: ChatPage()),
    ),
  );
}

void main() {
  testWidgets('menampilkan pertanyaan dan jawaban AI', (tester) async {
    await _pumpChat(
      tester,
      primary: _FakeAi(['Halo, ', 'ini asisten kampus.']),
    );

    await tester.enterText(find.byType(TextField), 'halo');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(find.text('halo'), findsOneWidget);
    expect(find.text('Halo, ini asisten kampus.'), findsOneWidget);
  });

  testWidgets('menolak pesan berisi data pribadi', (tester) async {
    await _pumpChat(tester, primary: _FakeAi(['tidak boleh muncul']));

    await tester.enterText(find.byType(TextField), 'NIK saya 3507123456789012');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();

    expect(find.textContaining('tidak dikirim ke AI'), findsOneWidget);
    expect(find.text('tidak boleh muncul'), findsNothing);
  });

  testWidgets('menampilkan kondisi kosong sebelum ada pesan', (tester) async {
    await _pumpChat(tester, primary: _FakeAi(['x']));

    expect(find.textContaining('Tanya apa saja'), findsOneWidget);
  });
}
