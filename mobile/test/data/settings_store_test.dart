import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/settings_store.dart';
import 'package:hatirla/protocol/protocol.dart';

import '../support/test_db.dart';

void main() {
  test('defaults', () async {
    final s = SettingsStore(await openTestDb());
    expect(await s.getStatus(), ParticipantStatus.enrolled);
    expect(await s.getDailyTime(), isNull);
    expect(await s.getPendingDailyTime(), isNull);
    expect(await s.getSession1Date(), isNull);
    expect(await s.getPinHash(), isNull);
    expect(await s.getServerIndices(), <int>{});
    expect(await s.getClockOffsetMs(), 0);
    expect(await s.getDeviceRevoked(), isFalse);
    expect(await s.getUpdateRequired(), isFalse);
    expect(await s.getLastSentAt(), isNull);
  });

  test('settings round trip', () async {
    final db = await openTestDb();
    final s = SettingsStore(db);
    await s.setStatus(ParticipantStatus.active);
    await s.setDailyTime('09:30');
    await s.setPendingDailyTime('10:00');
    await s.setSession1Date(LocalDate(2027, 1, 6));
    await s.setPinHash('pbkdf2_sha256\$1000\$x\$y');
    await s.setServerIndices({0, 3});
    await s.setClockOffsetMs(-1500);
    await s.setDeviceRevoked(true);
    await s.setUpdateRequired(true);
    await s.setLastSentAt(DateTime.utc(2027, 1, 6, 8));
    final r = SettingsStore(db);
    expect(await r.getStatus(), ParticipantStatus.active);
    expect(await r.getDailyTime(), '09:30');
    expect(await r.getPendingDailyTime(), '10:00');
    expect(await r.getSession1Date(), LocalDate(2027, 1, 6));
    expect(await r.getPinHash(), 'pbkdf2_sha256\$1000\$x\$y');
    expect(await r.getServerIndices(), {0, 3});
    expect(await r.getClockOffsetMs(), -1500);
    expect(await r.getDeviceRevoked(), isTrue);
    expect(await r.getUpdateRequired(), isTrue);
    expect(await r.getLastSentAt(), DateTime.utc(2027, 1, 6, 8));
  });

  test('nullable settings can be cleared', () async {
    final s = SettingsStore(await openTestDb());
    await s.setDailyTime('09:30');
    await s.setDailyTime(null);
    expect(await s.getDailyTime(), isNull);
  });
}
