import 'dart:typed_data';

import '../../announcements/domain/repositories/announcement_repository.dart';
import '../domain/chat.dart';

/// Fallback saat layanan AI tidak bisa dipakai.
///
/// Menjawab dari data lokal (pengumuman kampus) sehingga chat tetap berguna
/// tanpa jaringan maupun API key.
class OfflineAiService implements AiService {
  const OfflineAiService(this._repository);

  final AnnouncementRepository _repository;

  @override
  Future<bool> isAvailable() async => true;

  /// Mode offline tidak bisa membaca gambar; controller yang menampilkan pesan.
  @override
  Stream<String> askWithImage({
    required Uint8List bytes,
    required String mimeType,
    required ImageTask task,
  }) {
    throw const AiServiceException('Mode offline tidak bisa membaca gambar');
  }

  @override
  Stream<String> ask(String prompt) async* {
    final result = await _repository.getAnnouncements();
    if (result.failure != null) {
      throw const AiServiceException('Data lokal tidak terbaca');
    }

    final words = prompt
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((word) => word.length > 3)
        .toList(growable: false);

    final matches = result.items
        .where((item) {
          final haystack = '${item.title} ${item.body}'.toLowerCase();
          return words.any(haystack.contains);
        })
        .toList(growable: false);

    if (words.isEmpty || matches.isEmpty) {
      yield 'Mode offline: layanan AI belum bisa dihubungi. Coba tanya soal '
          'pengumuman kampus, atau atur API key di menu setelan.';
      return;
    }

    final titles = matches.take(3).map((item) => item.title).join(', ');
    yield 'Mode offline: ada ${matches.length} pengumuman yang cocok — $titles.';
  }
}
