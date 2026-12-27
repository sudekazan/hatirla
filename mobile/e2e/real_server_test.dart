import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/app_controller.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/models.dart';
import 'package:hatirla/data/session_store.dart';
import 'package:hatirla/data/settings_store.dart';
import 'package:hatirla/data/token_store.dart';
import 'package:hatirla/data/uploader.dart';
import 'package:hatirla/enroll/enroll_controller.dart';
import 'package:hatirla/net/api_client.dart';
import 'package:hatirla/protocol/protocol.dart';
import 'package:http/http.dart' as http;

import '../test/support/app_env.dart' show CountingReminders, testDeviceInfo;
import '../test/support/test_db.dart';

/// Gerçek istemciyi sarar; istenen anda bağlantıyı bozar.
class FaultyClient extends http.BaseClient {
  final http.Client _inner = http.Client();

  /// Hiçbir istek çıkmaz (uçak modu).
  bool offline = false;

  /// Bir sonraki oturum sunucuya ulaşır ama cevabı telefona dönmez.
  bool loseNextResponse = false;

  /// Bir sonraki oturum gönderimine sunucuya gitmeden 503 döner.
  bool failNext = false;

  int uploads = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (offline) throw http.ClientException('uçak modu', request.url);
    final isUpload = request.url.path.endsWith('/sessions');
    if (isUpload && failNext) {
      failNext = false;
      return http.StreamedResponse(Stream.value(utf8.encode('bakım')), 503);
    }
    final response = await _inner.send(request);
    if (isUpload) {
      uploads++;
      if (loseNextResponse) {
        loseNextResponse = false;
        await response.stream.drain<void>();
        expect(response.statusCode, 200, reason: 'sunucu oturumu kaydetmeli');
        throw http.ClientException('bağlantı koptu', request.url);
      }
    }
    return response;
  }
}

double? _d(Object? v) => (v as num?)?.toDouble();

DateTime? _time(Object? v) => v == null ? null : DateTime.parse(v as String);

/// Simüle oturumu uygulamanın görev ekranlarının kullandığı çağrılarla kaydeder.
/// Yarım oturum kapatılmaz; ertesi günkü açılış kapatır.
Future<void> record(
  SessionStore store,
  Map<String, Object?> s, {
  required int? gapDays,
}) async {
  final id = await store.startSession(
    index: s['session_index']! as int,
    localDate: LocalDate.parse(s['local_date']! as String),
    startedAt: _time(s['started_at'])!,
    tzOffsetMinutes: s['tz_offset_minutes']! as int,
    gapDays: gapDays,
    appVersion: s['app_version']! as String,
    stimulusVersion: s['stimulus_version']! as String,
  );
  await store.setAnswers(
    id,
    sleep: s['sleep'] as int?,
    fatigue: s['fatigue'] as int?,
    alone: s['alone'] as bool?,
  );
  if (s['calibration'] case final Map<String, Object?> c) {
    await store.setCalibration(id, CalibrationSummary.fromJson(c));
  }
  for (final r in (s['task_runs']! as List).cast<Map<String, Object?>>()) {
    final run = await store.startTaskRun(
      id,
      task: r['task']! as String,
      setId: r['set_id']! as String,
      startedAt: _time(r['started_at'])!,
      restarted: r['restarted']! as bool,
    );
    for (final t in (r['trials']! as List).cast<Map<String, Object?>>()) {
      await store.addTrial(
        run,
        TrialRecord(
          index: t['index']! as int,
          phase: t['phase']! as String,
          stimulus: t['stimulus']! as Map<String, Object?>,
          response: t['response'] as Map<String, Object?>?,
          correct: t['correct'] as bool?,
          onsetMs: _d(t['onset_ms']),
          responseMs: _d(t['response_ms']),
          rtMs: _d(t['rt_ms']),
          rawEventMs: _d(t['raw_event_ms']),
          timedOut: t['timed_out']! as bool,
        ),
      );
    }
    if (_time(r['ended_at']) case final ended?) {
      await store.endTaskRun(
        run,
        endedAt: ended,
        interrupted: r['interrupted']! as bool,
      );
    }
  }
  if (_time(s['ended_at']) case final ended?) {
    await store.finishSession(id, endedAt: ended, completed: true);
  }
}

void main() {
  final env = Platform.environment;
  final dir = env['HATIRLA_E2E_DIR'];
  final base = env['HATIRLA_E2E_BASE'];

  test('sixteen sessions reach the real server without loss', () async {
    if (dir == null || base == null) {
      fail('Bu test e2e/calistir.sh ile çalıştırılır.');
    }
    final given = jsonDecode(
      File('$dir/girdi.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final days = (given['sessions']! as List).cast<Map<String, Object?>>();

    final db = await openTestDb();
    final store = SessionStore(db);
    final settings = SettingsStore(db);
    final tokens = MemoryTokenStore();
    final network = FaultyClient();
    final api = ApiClient(
      baseUrl: checkedApiBase(base, debug: true),
      client: network,
      appVersion: testDeviceInfo.appVersion,
      tokens: tokens,
    );
    final uploader = Uploader(store, settings, api);
    final app = AppController(
      sessions: store,
      settings: settings,
      tokens: tokens,
      api: api,
      uploader: uploader,
      reminders: CountingReminders(),
    );
    final enroller = EnrollController(
      api: api,
      tokens: tokens,
      settings: settings,
      deviceInfo: () async => testDeviceInfo,
    );

    Future<T> at<T>(DateTime now, Future<T> Function() f) =>
        withClock(Clock.fixed(now), f);

    final setup = _time(days.first['started_at'])!.toLocal();
    await at(setup, () async {
      expect(await enroller.enroll(given['code']! as String), isNull);
      await app.start();
    });
    expect(app.state, isA<NeedsSetup>());

    for (final s in days) {
      final index = s['session_index']! as int;
      final start = _time(s['started_at'])!.toLocal();
      final end = start.add(const Duration(minutes: 15));
      network.offline = index >= 5 && index <= 7;

      int? gap;
      if (index > 0) {
        await at(start, app.start);
        final state = app.state;
        expect(state, isA<StartSession>(), reason: 'oturum $index');
        expect((state as StartSession).index, index);
        gap = state.gapDays;
      }
      if (index == 8) {
        expect(
          (await store.syncSummary()).pending,
          0,
          reason: 'internet geldi',
        );
      }

      await record(store, s, gapDays: gap);
      network.loseNextResponse = index == 10;
      network.failNext = index == 12;
      final result = await at(end, uploader.runOnce);
      final pending = (await store.syncSummary()).pending;
      switch (index) {
        case 5 || 6 || 7:
          expect(pending, index - 4, reason: 'internetsiz gün');
        case 9: // yarım kaldı; ertesi gün kapanıp gönderilir
          expect(result, UploadRunResult.idle);
        case 10 || 12:
          expect((result, pending), (UploadRunResult.someLeft, 1));
          final later = end.add(const Duration(minutes: 10));
          expect(await at(later, uploader.runOnce), UploadRunResult.allSent);
        default:
          expect((result, pending), (UploadRunResult.allSent, 0));
      }
    }

    // 16 oturum + cevabı kaybolduğu için ikinci kez giden bir oturum.
    expect(network.uploads, days.length + 1);
    final counts = await store.sessionCounts();
    expect({for (final c in counts) c.state}, {UploadState.sent});
    await at(_time(days.last['ended_at'])!.toLocal(), app.start);
    expect(app.state, isA<Finished>());

    File('$dir/gonderilen.json').writeAsStringSync(
      jsonEncode({
        'sessions': [
          for (final r in await store.records())
            await store.uploadPayload(r.id),
        ],
        'counts': [
          for (final c in counts) {'index': c.index, 'trials': c.trials},
        ],
      }),
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
