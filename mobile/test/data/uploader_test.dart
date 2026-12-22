import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/data/settings_store.dart';
import 'package:hatirla/data/token_store.dart';
import 'package:hatirla/data/uploader.dart';
import 'package:hatirla/net/api_client.dart';
import 'package:hatirla/protocol/protocol.dart';

import '../support/fake_server.dart';
import '../support/test_db.dart';

final now = DateTime.utc(2027, 1, 7, 9);

class Env {
  Env(this.store, this.settings, this.fake, this.api, this.uploader);
  final SessionStore store;
  final SettingsStore settings;
  final FakeServer fake;
  final ApiClient api;
  final Uploader uploader;

  Future<String> finished(int index) async {
    final id = await store.startSession(
      index: index,
      localDate: LocalDate(2027, 1, 5).addDays(index),
      startedAt: now.subtract(const Duration(minutes: 10)),
      tzOffsetMinutes: 180,
      gapDays: index == 0 ? null : 1,
      appVersion: '0.1.0+1',
    );
    await store.finishSession(id, endedAt: now, completed: true);
    return id;
  }

  Future<UploadRunResult> run([DateTime? at]) =>
      withClock(Clock.fixed(at ?? now), uploader.runOnce);
}

Future<Env> env() async {
  final db = await openTestDb();
  final store = SessionStore(db);
  final settings = SettingsStore(db);
  final fake = FakeServer()..now = () => now;
  final tokens = MemoryTokenStore();
  final api = ApiClient(
    baseUrl: Uri.parse('https://example.test/api/v1'),
    client: fake.client,
    appVersion: '0.1.0+1',
    tokens: tokens,
  );
  final r = await api.enroll(
    'K7M4QX',
    const DeviceInfoPayload(
      platform: 'ios',
      osVersion: '18',
      model: 'iPhone',
      appVersion: '0.1.0+1',
    ),
  );
  await tokens.write(r.deviceToken);
  fake.requests.clear();
  return Env(store, settings, fake, api, Uploader(store, settings, api));
}

void main() {
  test('retryDelay doubles and caps', () {
    expect(retryDelay(1), const Duration(minutes: 1));
    expect(retryDelay(2), const Duration(minutes: 2));
    expect(retryDelay(3), const Duration(minutes: 4));
    expect(retryDelay(20), const Duration(hours: 6));
    expect(retryDelay(200), const Duration(hours: 6));
  });

  test('nothing due is idle', () async {
    final e = await env();
    expect(await e.run(), UploadRunResult.idle);
  });

  test('sends due sessions and records last sent', () async {
    final e = await env();
    await e.finished(0);
    await e.finished(1);
    expect(await e.run(), UploadRunResult.allSent);
    expect(e.fake.sessions, hasLength(2));
    expect((await e.store.syncSummary()).pending, 0);
    expect(await e.settings.getLastSentAt(), now);
  });

  test('offline keeps session pending and schedules retry', () async {
    final e = await env();
    final id = await e.finished(1);
    e.fake.online = false;
    expect(await e.run(), UploadRunResult.someLeft);
    expect(await e.store.attemptsOf(id), 1);
    expect((await e.store.syncSummary()).lastRetryError, 'network');
    expect(await e.store.dueUploads(now), isEmpty);
    expect(await e.store.dueUploads(now.add(const Duration(minutes: 1))), [id]);
    e.fake.online = true;
    expect(
      await e.run(now.add(const Duration(minutes: 1))),
      UploadRunResult.allSent,
    );
    expect((await e.store.syncSummary()).lastRetryError, isNull);
  });

  test('second failure doubles the wait', () async {
    final e = await env();
    final id = await e.finished(1);
    e.fake.forceStatus = 503;
    await e.run();
    await e.run(now.add(const Duration(minutes: 1)));
    expect(await e.store.attemptsOf(id), 2);
    expect(
      await e.store.dueUploads(now.add(const Duration(minutes: 2))),
      isEmpty,
    );
    expect(await e.store.dueUploads(now.add(const Duration(minutes: 3))), [id]);
  });

  test('resend of same session is stored once on server', () async {
    final e = await env();
    final id = await e.finished(1);
    await e.run();
    await e.store.finishSession(
      id,
      endedAt: now,
      completed: true,
    ); // tekrar kuyruğa
    await e.run();
    expect(e.fake.sessions, hasLength(1));
    expect(
      e.fake.requests.where((r) => r.url.path.endsWith('/sessions')),
      hasLength(2),
    );
  });

  test('422 marks failed and keeps data', () async {
    final e = await env();
    final id = await e.finished(1);
    e.fake.forceStatus = 422;
    expect(await e.run(), UploadRunResult.allSent);
    expect((await e.store.syncSummary()).failed, [(1, 'validation_error')]);
    expect((await e.store.uploadPayload(id))['session_index'], 1);
    e.fake.requests.clear();
    await e.run(now.add(const Duration(days: 1)));
    expect(e.fake.requests, isEmpty);
  });

  test('non-API 404 from a proxy retries instead of failing', () async {
    final e = await env();
    final id = await e.finished(1);
    e.fake
      ..forceStatus = 404
      ..forceHtml = true;
    expect(await e.run(), UploadRunResult.someLeft);
    expect((await e.store.syncSummary()).failed, isEmpty);
    expect(await e.store.attemptsOf(id), 1);
  });

  test('API 4xx with an error code is permanent', () async {
    final e = await env();
    await e.finished(1);
    e.fake
      ..forceStatus = 400
      ..forceCode = 'bad_session';
    expect(await e.run(), UploadRunResult.allSent);
    expect((await e.store.syncSummary()).failed, [(1, 'bad_session')]);
  });

  test('409 fails one session and continues with the next', () async {
    final e = await env();
    await e.finished(1);
    final id2 = await e.finished(2);
    e.fake.historyIndices.add(1); // başka telefondan gelmiş sıra 1
    await e.run();
    expect((await e.store.syncSummary()).failed, [
      (1, 'session_index_conflict'),
    ]);
    expect(e.fake.sessions.keys, [id2]);
  });

  test('retry failed requeues', () async {
    final e = await env();
    await e.finished(1);
    e.fake.forceStatus = 422;
    await e.run();
    e.fake.forceStatus = null;
    expect(await e.store.requeueFailed(now), 1);
    expect(await e.run(), UploadRunResult.allSent);
    expect(e.fake.sessions, hasLength(1));
  });

  test('revoked device stops and keeps pending', () async {
    final e = await env();
    final id = await e.finished(1);
    e.fake.revokedTokens.addAll(e.fake.tokens);
    expect(await e.run(), UploadRunResult.stopped);
    expect(await e.settings.getDeviceRevoked(), isTrue);
    expect(await e.store.dueUploads(now), [id]);
    e.fake.requests.clear();
    expect(await e.run(), UploadRunResult.stopped);
    expect(e.fake.requests, isEmpty);
  });

  test('withdrawn participant stops', () async {
    final e = await env();
    await e.finished(1);
    e.fake.status = 'withdrawn';
    expect(await e.run(), UploadRunResult.stopped);
    expect(await e.settings.getStatus(), ParticipantStatus.withdrawn);
  });

  test('426 marks update required and retries later', () async {
    final e = await env();
    final id = await e.finished(1);
    e.fake.forceStatus = 426;
    e.fake.forceCode = 'update_required';
    expect(await e.run(), UploadRunResult.someLeft);
    expect(await e.settings.getUpdateRequired(), isTrue);
    expect(await e.store.attemptsOf(id), 1);
  });

  test('concurrent runOnce does not double send', () async {
    final e = await env();
    await e.finished(1);
    final results = await withClock(
      Clock.fixed(now),
      () => Future.wait([e.uploader.runOnce(), e.uploader.runOnce()]),
    );
    expect(results, [UploadRunResult.allSent, UploadRunResult.allSent]);
    expect(
      e.fake.requests.where((r) => r.url.path.endsWith('/sessions')),
      hasLength(1),
    );
  });

  test('applyServerState keeps a pending daily time', () async {
    final e = await env();
    await e.settings.setPendingDailyTime('10:00');
    final s = await e.api.me();
    await e.settings.applyServerState(
      s,
      now: now.subtract(const Duration(seconds: 2)),
    );
    expect(await e.settings.getDailyTime(), isNull);
    expect(await e.settings.getPinHash(), e.fake.pinHash);
    expect(await e.settings.getClockOffsetMs(), 2000);
    await e.settings.setPendingDailyTime(null);
    await e.settings.applyServerState(s, now: now);
    expect(await e.settings.getDailyTime(), '09:30');
  });
}
