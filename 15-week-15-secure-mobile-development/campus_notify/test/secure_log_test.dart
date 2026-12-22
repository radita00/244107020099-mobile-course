import 'package:campus_notify/core/secure_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('redactSensitive menyamarkan token, email, API key, dan query', () {
    final input =
        'Authorization: Bearer abc.def.ghi user=mhs@campus.ac.id '
        'key=AIzaSyDUMMYKEY1234567890123456 '
        'https://api.test/x?token=rahasia&page=2 '
        '{"refresh_token":"refresh-rahasia","password":"p@ss"}';

    final result = redactSensitive(input);

    expect(result, isNot(contains('abc.def.ghi')));
    expect(result, isNot(contains('mhs@campus.ac.id')));
    expect(result, isNot(contains('AIzaSyDUMMYKEY')));
    expect(result, isNot(contains('rahasia')));
    expect(result, isNot(contains('p@ss')));
    expect(result, contains('[REDACTED]'));
    expect(result, contains('[REDACTED_KEY]'));
    expect(result, contains('[REDACTED_EMAIL]'));
  });
}
