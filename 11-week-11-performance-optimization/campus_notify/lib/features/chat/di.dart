import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../announcements/di.dart';
import 'data/ai_quota.dart';
import 'data/gemini_ai_service.dart';
import 'data/offline_ai_service.dart';
import 'domain/chat.dart';

/// Composition root fitur chat: satu-satunya tempat yang memilih implementasi.
final geminiAiServiceProvider = Provider<AiService>((ref) {
  return GeminiAiService();
});

/// Fallback yang menjawab dari data lokal.
final offlineAiServiceProvider = Provider<AiService>((ref) {
  return OfflineAiService(ref.watch(announcementRepositoryProvider));
});

/// Batas 20 permintaan AI per hari (mitigasi biaya).
final aiQuotaProvider = Provider<AiQuota>((ref) {
  return AiQuota(store: const SecureQuotaStore());
});
