import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Penyimpanan angka pemakaian; dipisah supaya bisa diuji tanpa plugin.
abstract interface class QuotaStore {
  Future<int> read(String key);
  Future<void> write(String key, int value);
}

class SecureQuotaStore implements QuotaStore {
  const SecureQuotaStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<int> read(String key) async {
    final raw = await _storage.read(key: key);
    return int.tryParse(raw ?? '') ?? 0;
  }

  @override
  Future<void> write(String key, int value) =>
      _storage.write(key: key, value: '$value');
}

/// Batas pemakaian AI per hari supaya biaya tidak melonjak.
///
/// Penghitung disimpan per tanggal, jadi otomatis kembali ke nol besok.
class AiQuota {
  AiQuota({required this.store, this.limit = 20, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final QuotaStore store;
  final int limit;
  final DateTime Function() _clock;

  String get _key {
    final now = _clock();
    return 'ai_quota_${now.year}-${now.month}-${now.day}';
  }

  Future<int> usedToday() => store.read(_key);

  Future<bool> canUse() async => await store.read(_key) < limit;

  Future<void> consume() async {
    final used = await store.read(_key);
    await store.write(_key, used + 1);
  }
}
