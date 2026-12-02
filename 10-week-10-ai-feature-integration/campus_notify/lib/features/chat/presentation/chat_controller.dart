import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../di.dart';
import '../domain/chat.dart';

class ChatState {
  const ChatState({
    this.messages = const [],
    this.isSending = false,
    this.offline = false,
    this.notice,
  });

  final List<ChatMessage> messages;
  final bool isSending;
  final bool offline;
  final String? notice;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isSending,
    bool? offline,
    String? notice,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isSending: isSending ?? this.isSending,
      offline: offline ?? this.offline,
      notice: notice ?? this.notice,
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
      await _stream(ref.read(geminiAiServiceProvider), text, replyId);
      state = state.copyWith(isSending: false, offline: false);
    } catch (error) {
      _replace(replyId, '');
      try {
        await _stream(ref.read(offlineAiServiceProvider), text, replyId);
        state = state.copyWith(
          isSending: false,
          offline: true,
          notice: 'Layanan AI tidak tersedia ($error). Memakai mode offline.',
        );
      } catch (_) {
        _replace(
          replyId,
          'Layanan AI dan data lokal tidak tersedia. Coba lagi nanti.',
        );
        state = state.copyWith(isSending: false, offline: true);
      }
    }
  }

  void clear() => state = const ChatState();

  Future<void> _stream(AiService service, String prompt, String id) async {
    final buffer = StringBuffer();
    await for (final chunk in service.ask(prompt)) {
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
