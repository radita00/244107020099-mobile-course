import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/chat.dart';
import '../../data/gemini_ai_service.dart';
import '../../di.dart';
import '../chat_controller.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key});

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _picker = ImagePicker();
  bool _privacyAccepted = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    _input.clear();
    ref.read(chatControllerProvider.notifier).send(text);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => _Sheet(
        options: const [
          _SheetOption(
            ImageSource.gallery,
            Icons.photo_library,
            'Pilih dari galeri',
          ),
          _SheetOption(
            ImageSource.camera,
            Icons.photo_camera,
            'Ambil dari kamera',
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;

    final XFile? file;
    try {
      file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        imageQuality: 70,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal membuka gambar: $error')));
      }
      return;
    }
    if (file == null || !mounted) return;
    if (!await _confirmImagePrivacy()) return;
    if (!mounted) return;

    final task = await showModalBottomSheet<ImageTask>(
      context: context,
      builder: (_) => _Sheet(
        options: [
          for (final option in ImageTask.values)
            _SheetOption(
              option,
              option == ImageTask.ocr
                  ? Icons.text_fields
                  : Icons.image_outlined,
              option.label,
            ),
        ],
      ),
    );
    if (task == null || !mounted) return;

    final bytes = await file.readAsBytes();
    if (!mounted) return;
    await ref
        .read(chatControllerProvider.notifier)
        .sendImage(bytes: bytes, path: file.path, task: task);
  }

  /// Peringatan sekali per sesi sebelum gambar dikirim ke Google.
  Future<bool> _confirmImagePrivacy() async {
    if (_privacyAccepted) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kirim gambar ke AI?'),
        content: const Text(
          'Gambar dikirim ke Google Gemini. Jangan kirim KTM, KTP, atau '
          'dokumen berisi NIK, nomor telepon, dan alamat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Lanjut'),
          ),
        ],
      ),
    );
    if (ok == true) _privacyAccepted = true;
    return ok == true;
  }

  Future<void> _openKeyDialog() async {
    final service = ref.read(geminiAiServiceProvider);
    if (service is! GeminiAiService) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ApiKeyDialog(service: service),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('API key tersimpan')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatControllerProvider);

    ref.listen(chatControllerProvider, (previous, next) {
      if (next.notice != null && next.notice != previous?.notice) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(next.notice!)));
      }
      _scrollToBottom();
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten Kampus'),
        actions: [
          IconButton(
            tooltip: 'Atur API key',
            onPressed: _openKeyDialog,
            icon: const Icon(Icons.key),
          ),
          if (state.offline)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Chip(label: Text('offline')),
            ),
          IconButton(
            tooltip: 'Mulai percakapan baru',
            onPressed: state.messages.isEmpty
                ? null
                : ref.read(chatControllerProvider.notifier).clear,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: state.messages.isEmpty
                ? const _EmptyChat()
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: state.messages.length,
                    itemBuilder: (_, index) =>
                        _ChatBubble(message: state.messages[index]),
                  ),
          ),
          if (state.retry != null && !state.isSending)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: state.retry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              ),
            ),
          _ChatInput(
            controller: _input,
            isSending: state.isSending,
            onSend: _submit,
            onPickImage: _pickImage,
          ),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final scheme = Theme.of(context).colorScheme;
    final text = message.text.isEmpty && message.isStreaming
        ? 'Sedang mengetik…'
        : message.text;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(
          color: isUser ? scheme.primaryContainer : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.imagePath != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  File(message.imagePath!),
                  height: 160,
                  // Decode versi kecil: thumbnail 160px tidak perlu bitmap
                  // resolusi penuh (hemat memori + raster).
                  cacheWidth: 480,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              text,
              style: TextStyle(
                color: isUser ? scheme.onPrimaryContainer : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_toy_outlined, size: 56),
            SizedBox(height: 12),
            Text(
              'Tanya apa saja soal pengumuman kampus.\n'
              'Jangan kirim NIK, nomor telepon, atau email.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatInput extends StatelessWidget {
  const _ChatInput({
    required this.controller,
    required this.isSending,
    required this.onSend,
    required this.onPickImage,
  });

  final TextEditingController controller;
  final bool isSending;
  final VoidCallback onSend;
  final VoidCallback onPickImage;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Kirim gambar',
              onPressed: isSending ? null : onPickImage,
              icon: const Icon(Icons.image_outlined),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: const InputDecoration(
                  hintText: 'Tulis pertanyaan…',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 48,
              height: 48,
              child: isSending
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton.filled(
                      tooltip: 'Kirim',
                      onPressed: onSend,
                      icon: const Icon(Icons.send),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ApiKeyDialog extends StatefulWidget {
  const _ApiKeyDialog({required this.service});

  final GeminiAiService service;

  @override
  State<_ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<_ApiKeyDialog> {
  final _controller = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = _controller.text.trim();
    if (key.isEmpty) return;
    await widget.service.saveApiKey(key);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('API key Gemini'),
      content: TextField(
        controller: _controller,
        obscureText: _obscure,
        autofocus: true,
        decoration: InputDecoration(
          hintText: 'AIza…',
          suffixIcon: IconButton(
            tooltip: _obscure ? 'Tampilkan' : 'Sembunyikan',
            onPressed: () => setState(() => _obscure = !_obscure),
            icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _save, child: const Text('Simpan')),
      ],
    );
  }
}

class _SheetOption<T> {
  const _SheetOption(this.value, this.icon, this.label);

  final T value;
  final IconData icon;
  final String label;
}

class _Sheet<T> extends StatelessWidget {
  const _Sheet({required this.options});

  final List<_SheetOption<T>> options;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            ListTile(
              leading: Icon(option.icon),
              title: Text(option.label),
              onTap: () => Navigator.of(context).pop(option.value),
            ),
        ],
      ),
    );
  }
}
