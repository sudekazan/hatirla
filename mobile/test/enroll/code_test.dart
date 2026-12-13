import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/enroll/code.dart';
import 'package:hatirla/net/api_client.dart';

void main() {
  test('normalizeCode matches server rules', () {
    expect(normalizeCode(' k7m4-qx '), 'K7M4QX');
    expect(normalizeCode('k7 m4 qx'), 'K7M4QX');
    expect(normalizeCode('k7\tm4\nqx'), 'K7M4QX');
    expect(normalizeCode('ık7m4q'), 'ıK7M4Q'); // yalnızca ASCII büyütülür
  });

  test('isValidCode rejects ambiguous characters', () {
    expect(isValidCode('K7M4QX'), isTrue);
    expect(isValidCode('K7M4Q0'), isFalse); // 0 alfabede yok
    expect(isValidCode('K7M4QI'), isFalse); // I alfabede yok
    expect(isValidCode('K7M4Q'), isFalse);
    expect(isValidCode('K7M4QXA'), isFalse);
  });

  test('error messages are Turkish and include unknown codes', () {
    expect(
      enrollErrorMessage(const ApiException(404, 'invalid_code')),
      'Kod bulunamadı. Kodu kontrol edin.',
    );
    expect(
      enrollErrorMessage(const ApiException(null, 'network')),
      'Sunucuya ulaşılamadı. İnternet bağlantısını kontrol edin.',
    );
    expect(
      enrollErrorMessage(const ApiException(500, 'http_500')),
      'Beklenmeyen bir hata oluştu (http_500).',
    );
  });
}
