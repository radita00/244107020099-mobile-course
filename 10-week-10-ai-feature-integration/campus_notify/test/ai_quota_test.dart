import 'package:campus_notify/features/chat/data/ai_quota.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStore implements QuotaStore {
  final _values = <String, int>{};

  @override
  Future<int> read(String key) async => _values[key] ?? 0;

  @override
  Future<void> write(String key, int value) async => _values[key] = value;
}

void main() {
  test('boleh dipakai selama di bawah batas', () async {
    final quota = AiQuota(store: _MemoryStore(), limit: 2);

    expect(await quota.canUse(), isTrue);
    await quota.consume();
    await quota.consume();

    expect(await quota.usedToday(), 2);
    expect(await quota.canUse(), isFalse);
  });

  test('penghitung kembali ke nol di hari berikutnya', () async {
    var now = DateTime(2026, 12, 2);
    final quota = AiQuota(store: _MemoryStore(), limit: 1, clock: () => now);

    await quota.consume();
    expect(await quota.canUse(), isFalse);

    now = DateTime(2026, 12, 3);
    expect(await quota.canUse(), isTrue);
    expect(await quota.usedToday(), 0);
  });
}
