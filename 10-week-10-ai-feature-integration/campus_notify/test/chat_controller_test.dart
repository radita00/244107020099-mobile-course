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
}

ProviderContainer _container({
  required AiService primary,
  required AiService fallback,
}) {
  final container = ProviderContainer(
    overrides: [
      geminiAiServiceProvider.overrideWithValue(primary),
      offlineAiServiceProvider.overrideWithValue(fallback),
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
    expect(state.notice, contains('mode offline'));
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
}
