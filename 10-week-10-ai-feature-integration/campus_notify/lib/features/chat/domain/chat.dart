/// Entitas dan kontrak fitur chat AI.
///
/// Lapisan ini murni Dart: tidak mengimpor Flutter, Dio, atau penyimpanan.
library;

enum ChatRole { user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    this.isStreaming = false,
  });

  final String id;
  final ChatRole role;
  final String text;
  final bool isStreaming;

  ChatMessage copyWith({String? text, bool? isStreaming}) {
    return ChatMessage(
      id: id,
      role: role,
      text: text ?? this.text,
      isStreaming: isStreaming ?? this.isStreaming,
    );
  }
}

/// Kontrak layanan AI. Implementasi boleh memakai jaringan (Gemini) atau data
/// lokal (mode offline); pemanggil tidak perlu tahu bedanya.
abstract interface class AiService {
  /// Mengirim [prompt] dan mengalirkan potongan jawaban.
  Stream<String> ask(String prompt);

  /// `true` kalau layanan siap dipakai tanpa fallback.
  Future<bool> isAvailable();
}

class AiServiceException implements Exception {
  const AiServiceException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

/// Data pribadi yang tidak boleh dikirim ke API AI.
enum SensitiveData {
  nik('NIK (16 digit)'),
  phone('nomor telepon'),
  email('alamat email');

  const SensitiveData(this.label);

  final String label;
}

final _nik = RegExp(r'\b\d{16}\b');
final _phone = RegExp(r'(\+62|62|0)8[1-9][0-9]{6,10}\b');
final _email = RegExp(r'[\w.+-]+@[\w-]+\.[\w.]{2,}');

/// Mengembalikan jenis data pribadi pertama yang ditemukan, atau `null`.
SensitiveData? findSensitiveData(String text) {
  if (_nik.hasMatch(text)) return SensitiveData.nik;
  if (_phone.hasMatch(text)) return SensitiveData.phone;
  if (_email.hasMatch(text)) return SensitiveData.email;
  return null;
}
