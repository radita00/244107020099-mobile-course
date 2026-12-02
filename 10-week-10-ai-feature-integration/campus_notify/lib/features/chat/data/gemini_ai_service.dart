import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/chat.dart';

/// Memanggil Gemini `streamGenerateContent` (SSE) memakai Dio.
///
/// Catatan keamanan:
/// - API key dibaca dari [FlutterSecureStorage], tidak pernah ditulis di kode.
/// - Key dikirim lewat header `x-goog-api-key`, bukan query string, supaya
///   tidak ikut tercatat di log proxy/server.
class GeminiAiService implements AiService {
  GeminiAiService({
    Dio? dio,
    FlutterSecureStorage? storage,
    this.model = 'gemini-3.8-flash',
  }) : _dio = dio ?? Dio(),
       _storage = storage ?? const FlutterSecureStorage();

  static const apiKeyName = 'ai_api_key';

  static const systemPrompt =
      'Kamu asisten kampus yang ramah. Jawab dalam Bahasa Indonesia, maksimal '
      '2 kalimat. Jangan meminta atau mengulang data pribadi pengguna (NIK, '
      'nomor telepon, alamat, email).';

  final Dio _dio;
  final FlutterSecureStorage _storage;
  final String model;

  String get _url =>
      'https://generativelanguage.googleapis.com/v1beta/models/'
      '$model:streamGenerateContent?alt=sse';

  Future<String?> readApiKey() => _storage.read(key: apiKeyName);

  Future<void> saveApiKey(String key) =>
      _storage.write(key: apiKeyName, value: key.trim());

  Future<void> clearApiKey() => _storage.delete(key: apiKeyName);

  @override
  Future<bool> isAvailable() async {
    final key = await readApiKey();
    return key != null && key.trim().isNotEmpty;
  }

  @override
  Stream<String> ask(String prompt) {
    return _stream([
      {
        'role': 'user',
        'parts': [
          {'text': prompt},
        ],
      },
    ]);
  }

  /// OCR dan image understanding memakai jalur yang sama: gambar dikirim
  /// sebagai `inlineData` (base64) bersama instruksi teks.
  @override
  Stream<String> askWithImage({
    required Uint8List bytes,
    required String mimeType,
    required ImageTask task,
  }) {
    return _stream([
      {
        'role': 'user',
        'parts': [
          {'text': task.prompt},
          {
            'inlineData': {'mimeType': mimeType, 'data': base64Encode(bytes)},
          },
        ],
      },
    ]);
  }

  Stream<String> _stream(List<Map<String, dynamic>> contents) async* {
    final key = (await readApiKey())?.trim();
    if (key == null || key.isEmpty) {
      throw const AiServiceException('API key belum diatur');
    }

    final Response<ResponseBody> response;
    try {
      response = await _dio.post<ResponseBody>(
        _url,
        data: {
          'systemInstruction': {
            'parts': [
              {'text': systemPrompt},
            ],
          },
          'contents': contents,
        },
        options: Options(
          responseType: ResponseType.stream,
          headers: {'x-goog-api-key': key, 'Content-Type': 'application/json'},
          receiveTimeout: const Duration(seconds: 60),
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (error) {
      throw AiServiceException('Gagal menghubungi layanan AI', cause: error);
    }

    final status = response.statusCode ?? 0;
    final body = response.data;
    if (status != 200 || body == null) {
      final detail = body == null ? '' : await _errorDetail(body);
      throw AiServiceException(
        'Layanan AI menolak permintaan (HTTP $status)$detail',
      );
    }

    final lines = body.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in lines) {
      if (!line.startsWith('data:')) continue;
      final payload = line.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;
      final text = _textFromChunk(payload);
      if (text.isNotEmpty) yield text;
    }
  }

  /// Mengambil `error.message` dari body error agar penyebabnya terlihat.
  Future<String> _errorDetail(ResponseBody body) async {
    try {
      final text = await body.stream
          .cast<List<int>>()
          .transform(utf8.decoder)
          .join();
      final decoded = jsonDecode(text);
      final error = _asMap(decoded)?['error'];
      final message = _asMap(error)?['message'];
      if (message is String && message.trim().isNotEmpty) {
        return ': ${message.trim()}';
      }
      return '';
    } catch (_) {
      return '';
    }
  }

  /// Mengambil gabungan `candidates[0].content.parts[*].text` dari satu chunk.
  String _textFromChunk(String payload) {
    final Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException {
      return '';
    }

    final chunk = _asMap(decoded);
    final candidates = chunk?['candidates'];
    if (candidates is! List || candidates.isEmpty) return '';

    final content = _asMap(candidates.first)?['content'];
    final parts = _asMap(content)?['parts'];
    if (parts is! List) return '';

    final buffer = StringBuffer();
    for (final part in parts) {
      final text = _asMap(part)?['text'];
      if (text is String) buffer.write(text);
    }
    return buffer.toString();
  }

  Map<String, dynamic>? _asMap(Object? value) {
    return value is Map<String, dynamic> ? value : null;
  }
}
