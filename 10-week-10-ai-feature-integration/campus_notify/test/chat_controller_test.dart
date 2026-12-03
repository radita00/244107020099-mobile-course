import 'dart:typed_data';

import 'package:campus_notify/features/chat/data/ai_quota.dart';
import 'package:campus_notify/features/chat/di.dart';
import 'package:campus_notify/features/chat/domain/chat.dart';
import 'package:campus_notify/features/chat/presentation/chat_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAiService implements AiService {
  FakeAiService({this.chunks = const [], this.error});

  final List<String> chunks;
  final Object? error;
  int calls = 0;

  @override
  Future<bool> isAvailable() async => error == null;

  @override
  Stream<String> ask(String prompt) async* {
    calls++;
    final failure = error;
    if (failure != null) throw failure;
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

ProviderContainer _container({
  required AiService primary,
  required AiService fallback,
  AiQuota? quota,
}) {
  final container = ProviderContainer(
    overrides: [
      geminiAiServiceProvider.overrideWithValue(primary),
      offlineAiServiceProvider.overrideWithValue(fallback),
      aiQuotaProvider.overrideWithValue(
        quota ?? AiQuota(store: _MemoryQuota()),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('menggabungkan potongan streaming jadi satu jawaban', () async {
    final container = _container(
      primary: FakeAiService(chunks: ['Halo, ', 'ada 2 ', 'pengumuman.']),
      fallback: FakeAiService(chunks: ['offline']),
    );
    final controller = container.read(chatControllerProvider.notifier);

    await controller.send('  ada pengumuman baru?  ');

    final state = container.read(chatControllerProvider);
    expect(state.messages, hasLength(2));
    expect(state.messages.first.text, 'ada pengumuman baru?');
    expect(state.messages.last.text, 'Halo, ada 2 pengumuman.');
    expect(state.messages.last.isStreaming, isFalse);
    expect(state.isSending, isFalse);
    expect(state.offline, isFalse);
  });

  test('jatuh ke mode offline saat layanan AI gagal', () async {
    final fallback = FakeAiService(chunks: ['Mode offline: ada 1 pengumuman.']);
    final container = _container(
      primary: FakeAiService(
        error: const AiServiceException('API key belum diatur'),
      ),
      fallback: fallback,
    );
    final controller = container.read(chatControllerProvider.notifier);

    await controller.send('jadwal ujian');

    final state = container.read(chatControllerProvider);
    expect(fallback.calls, 1);
    expect(state.offline, isTrue);
    expect(state.messages.last.text, 'Mode offline: ada 1 pengumuman.');
    expect(state.notice, contains('data lokal'));
  });

  test('tidak mengirim pesan berisi data pribadi', () async {
    final primary = FakeAiService(chunks: ['tidak boleh dipanggil']);
    final container = _container(
      primary: primary,
      fallback: FakeAiService(chunks: ['offline']),
    );
    final controller = container.read(chatControllerProvider.notifier);

    await controller.send('NIK saya 3507123456789012');

    final state = container.read(chatControllerProvider);
    expect(primary.calls, 0);
    expect(state.messages, isEmpty);
    expect(state.notice, contains('NIK'));
  });

  test('mengabaikan pesan kosong', () async {
    final container = _container(
      primary: FakeAiService(chunks: ['x']),
      fallback: FakeAiService(chunks: ['y']),
    );

    await container.read(chatControllerProvider.notifier).send('   ');

    expect(container.read(chatControllerProvider).messages, isEmpty);
  });

  test('mengirim gambar untuk OCR dan menyimpan path-nya', () async {
    final container = _container(
      primary: FakeAiService(chunks: ['Nama: Budi', '\nNIM: 244107020099']),
      fallback: FakeAiService(chunks: ['offline']),
    );

    await container
        .read(chatControllerProvider.notifier)
        .sendImage(
          bytes: Uint8List.fromList([1, 2, 3]),
          path: '/tmp/ktm.jpg',
          task: ImageTask.ocr,
        );

    final state = container.read(chatControllerProvider);
    expect(state.messages, hasLength(2));
    expect(state.messages.first.imagePath, '/tmp/ktm.jpg');
    expect(state.messages.first.text, 'Baca teks');
    expect(state.messages.last.text, 'Nama: Budi\nNIM: 244107020099');
    expect(state.isSending, isFalse);
  });

  test('menampilkan pesan gagal saat gambar tidak bisa dibaca', () async {
    final container = _container(
      primary: FakeAiService(
        error: const AiServiceException('API key belum diatur'),
      ),
      fallback: FakeAiService(chunks: ['offline']),
    );

    await container
        .read(chatControllerProvider.notifier)
        .sendImage(
          bytes: Uint8List.fromList([1]),
          path: '/tmp/foto.png',
          task: ImageTask.describe,
        );

    final state = container.read(chatControllerProvider);
    expect(state.messages.last.text, contains('Gambar gagal diproses'));
    expect(state.offline, isFalse);
    expect(state.retry, isNotNull);
  });

  test('error 503 ditampilkan ramah dan bisa diulang', () async {
    final container = _container(
      primary: FakeAiService(
        error: const AiServiceException(
          'Layanan AI sedang sibuk.',
          retryable: true,
        ),
      ),
      fallback: FakeAiService(chunks: ['offline']),
    );

    await container
        .read(chatControllerProvider.notifier)
        .sendImage(
          bytes: Uint8List.fromList([1]),
          path: '/tmp/foto.jpg',
          task: ImageTask.ocr,
        );

    final state = container.read(chatControllerProvider);
    expect(state.messages.last.text, contains('sedang sibuk'));
    expect(state.retry, isNotNull);
    expect(state.offline, isFalse);
  });

  test('kuota habis membuat AI tidak dipanggil dan pakai data lokal', () async {
    final primary = FakeAiService(chunks: ['dari AI']);
    final container = _container(
      primary: primary,
      fallback: FakeAiService(chunks: ['dari data lokal']),
      quota: AiQuota(store: _MemoryQuota(), limit: 0),
    );

    await container.read(chatControllerProvider.notifier).send('jadwal ujian');

    final state = container.read(chatControllerProvider);
    expect(primary.calls, 0);
    expect(state.messages.last.text, 'dari data lokal');
    expect(state.notice, contains('Kuota AI harian habis'));
  });

  test(
    'pertanyaan yang sama dijawab dari cache tanpa panggil API lagi',
    () async {
      final primary = FakeAiService(chunks: ['2 pengumuman.']);
      final container = _container(
        primary: primary,
        fallback: FakeAiService(chunks: ['offline']),
      );
      final controller = container.read(chatControllerProvider.notifier);

      await controller.send('ada pengumuman?');
      await controller.send('ada pengumuman?');

      final state = container.read(chatControllerProvider);
      expect(primary.calls, 1);
      expect(state.messages.last.text, '2 pengumuman.');
      expect(state.notice, contains('cache'));
    },
  );
}
