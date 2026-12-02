import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../di.dart';
import '../domain/chat.dart';

class ChatState {
  const ChatState({
    this.messages = const [],
    this.isSending = false,
    this.offline = false,
    this.notice,
    this.retry,
  });

  final List<ChatMessage> messages;
  final bool isSending;
  final bool offline;
  final String? notice;

  /// Aksi untuk mengulang permintaan terakhir yang gagal.
  final Future<void> Function()? retry;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isSending,
    bool? offline,
    String? notice,
    Future<void> Function()? retry,
    bool clearRetry = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isSending: isSending ?? this.isSending,
      offline: offline ?? this.offline,
      notice: notice ?? this.notice,
      retry: clearRetry ? null : (retry ?? this.retry),
    );
  }
}

/// Mengatur percakapan: validasi privasi, streaming jawaban, dan fallback.
class ChatController extends Notifier<ChatState> {
  int _sequence = 0;

  @override
  ChatState build() => const ChatState();

  String _nextId() => 'm${_sequence++}';

  Future<void> send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || state.isSending) return;

    final sensitive = findSensitiveData(text);
    if (sensitive != null) {
      state = state.copyWith(
        notice: 'Pesan berisi ${sensitive.label} — tidak dikirim ke AI.',
      );
      return;
    }

    final replyId = _nextId();
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(id: _nextId(), role: ChatRole.user, text: text),
        ChatMessage(
          id: replyId,
          role: ChatRole.assistant,
          text: '',
          isStreaming: true,
        ),
      ],
      isSending: true,
    );

    try {
      await _collect(replyId, ref.read(geminiAiServiceProvider).ask(text));
      state = state.copyWith(
        isSending: false,
        offline: false,
        clearRetry: true,
      );
    } catch (error) {
      _replace(replyId, '');
      try {
        await _collect(replyId, ref.read(offlineAiServiceProvider).ask(text));
        state = state.copyWith(
          isSending: false,
          offline: true,
          clearRetry: true,
          notice: 'Layanan AI tidak tersedia ($error). Memakai mode offline.',
        );
      } catch (_) {
        _replace(
          replyId,
          'Layanan AI dan data lokal tidak tersedia. Coba lagi nanti.',
        );
        state = state.copyWith(
          isSending: false,
          offline: true,
          retry: () => send(text),
        );
      }
    }
  }

  void clear() => state = const ChatState();

  /// Mengirim gambar untuk OCR atau deskripsi.
  Future<void> sendImage({
    required Uint8List bytes,
    required String path,
    required ImageTask task,
  }) async {
    if (state.isSending) return;

    final replyId = _nextId();
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(
          id: _nextId(),
          role: ChatRole.user,
          text: task.label,
          imagePath: path,
        ),
        ChatMessage(
          id: replyId,
          role: ChatRole.assistant,
          text: '',
          isStreaming: true,
        ),
      ],
      isSending: true,
    );

    try {
      await _collect(
        replyId,
        ref
            .read(geminiAiServiceProvider)
            .askWithImage(bytes: bytes, mimeType: _mimeType(path), task: task),
      );
      state = state.copyWith(
        isSending: false,
        offline: false,
        clearRetry: true,
      );
    } catch (error) {
      _replace(replyId, 'Gambar gagal diproses: ${_friendly(error)}');
      state = state.copyWith(
        isSending: false,
        notice: 'Gambar gagal diproses. Ketuk "Coba lagi".',
        retry: () => sendImage(bytes: bytes, path: path, task: task),
      );
    }
  }

  String _friendly(Object error) {
    if (error is! AiServiceException) return 'layanan AI tidak tersedia';
    if (error.retryable) {
      return 'layanan AI sedang sibuk, coba lagi beberapa saat';
    }
    return error.message;
  }

  String _mimeType(String path) {
    final extension = path.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'heic' => 'image/heic',
      _ => 'image/jpeg',
    };
  }

  Future<void> _collect(String id, Stream<String> stream) async {
    final buffer = StringBuffer();
    await for (final chunk in stream) {
      buffer.write(chunk);
      _replace(id, buffer.toString(), streaming: true);
    }
    _replace(id, buffer.toString());
  }

  void _replace(String id, String text, {bool streaming = false}) {
    state = state.copyWith(
      messages: [
        for (final message in state.messages)
          message.id == id
              ? message.copyWith(text: text, isStreaming: streaming)
              : message,
      ],
    );
  }
}

final chatControllerProvider = NotifierProvider<ChatController, ChatState>(
  ChatController.new,
);
