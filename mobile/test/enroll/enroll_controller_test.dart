import 'package:flutter_test/flutter_test.dart';

import '../support/app_env.dart';
import '../support/fake_server.dart';

void main() {
  test('invalid code is not sent', () async {
    final e = await AppEnv.create();
    expect(await e.enroller.enroll('12'), 'Kod 6 karakter olmalı.');
    expect(e.fake.requests, isEmpty);
  });

  test('enroll stores token and server state', () async {
    final e = await AppEnv.create();
    expect(await e.enroller.enroll(' k7m4-qx '), isNull);
    expect(await e.tokens.read(), isNotNull);
    expect(await e.settings.getPinHash(), e.fake.pinHash);
    expect(await e.settings.getDailyTime(), '09:30');
    expect(await e.settings.getServerIndices(), isEmpty);
    expect(e.fake.requests.single.url.path, endsWith('/enroll'));
  });

  test('device_already_enrolled message', () async {
    final e = await AppEnv.create();
    e.fake.tokens.add('other-phone');
    expect(
      await e.enroller.enroll('K7M4QX'),
      'Bu katılımcının başka bir telefonu kayıtlı. Önce panelden eski telefonu iptal edin.',
    );
    expect(await e.tokens.read(), isNull);
  });

  test('unknown code message', () async {
    final e = await AppEnv.create(FakeServer(code: 'TEST01'));
    expect(
      await e.enroller.enroll('K7M4QX'),
      'Kod bulunamadı. Kodu kontrol edin.',
    );
  });

  test('re-enrolling clears the revoked flag', () async {
    final e = await AppEnv.create();
    await e.settings.setDeviceRevoked(true);
    expect(await e.enroller.enroll('K7M4QX'), isNull);
    expect(await e.settings.getDeviceRevoked(), isFalse);
  });
}
