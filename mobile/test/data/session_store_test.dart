import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/models.dart';
import 'package:hatirla/data/session_store.dart';

import '../support/test_db.dart';

TrialRecord trial(int i) => TrialRecord(
  index: i,
  phase: 'test',
  stimulus: {'n': i},
  response: {'tap': true},
  correct: true,
  onsetMs: 100.5,
  responseMs: 400.5,
  rtMs: 300,
  rawEventMs: 9000.25,
  timedOut: false,
);

Future<(SessionStore, String)> newSession({
  int index = 1,
  String date = '2027-01-06',
}) async {
  final s = SessionStore(await openTestDb());
  final id = await s.startSession(
    index: index,
    localDate: LocalDate.parse(date),
    startedAt: DateTime.utc(2027, 1, 6, 7),
    tzOffsetMinutes: 180,
    gapDays: 1,
    appVersion: '0.1.0+1',
  );
  return (s, id);
}

/// test/fixtures/session_upload_v1.json ile aynı oturumu kurar.
Future<Map<String, Object?>> buildFixtureSession() async {
  final s = SessionStore(await openTestDb());
  final id = await s.startSession(
    index: 0,
    localDate: LocalDate(2027, 1, 5),
    startedAt: DateTime.utc(2027, 1, 5, 7),
    tzOffsetMinutes: 180,
    gapDays: null,
    appVersion: '0.1.0+1',
    dailyTime: '09:30',
    idOverride: '3f1c2a4e-8b7d-4c21-9a5e-0d6b7c8e9f10',
  );
  await s.setAnswers(id, sleep: 4, fatigue: 2);
  await s.setCalibration(
    id,
    const CalibrationSummary(
      refreshRateHz: 60.1,
      frameIntervalMeanMs: 16.64,
      frameIntervalSdMs: 0.42,
      frameIntervalMaxMs: 33.5,
      framesMeasured: 240,
    ),
  );
  final run = await s.startTaskRun(
    id,
    task: 'calibration',
    setId: 'calibration-v1',
    startedAt: DateTime.utc(2027, 1, 5, 7, 5),
  );
  await s.addTrial(
    run,
    const TrialRecord(
      index: 0,
      phase: 'test',
      stimulus: {'wait_ms': 1500},
      response: {'tap': true},
      correct: true,
      onsetMs: 1520.5,
      responseMs: 1832.25,
      rtMs: 311.75,
      rawEventMs: 98231.5,
      timedOut: false,
    ),
  );
  await s.addTrial(
    run,
    const TrialRecord(
      index: 1,
      phase: 'test',
      stimulus: {'wait_ms': 2700},
      correct: false,
      onsetMs: 5100.5,
      timedOut: true,
    ),
  );
  await s.endTaskRun(run, endedAt: DateTime.utc(2027, 1, 5, 7, 6, 10));
  await s.setAnswers(id, alone: true);
  await s.finishSession(
    id,
    endedAt: DateTime.utc(2027, 1, 5, 7, 12, 30),
    completed: true,
  );
  return s.uploadPayload(id);
}

/// Bir yanıt denemesi (görev motorunun yazdığı biçimde).
TrialRecord answered(
  int i,
  String phase,
  Map<String, Object?> stimulus,
  String side, {
  required bool correct,
  required double onset,
  required double rt,
}) => TrialRecord(
  index: i,
  phase: phase,
  stimulus: stimulus,
  response: {'side': side},
  correct: correct,
  onsetMs: onset,
  responseMs: onset + rt,
  rtMs: rt,
  rawEventMs: onset + rt + 3.25,
);

/// test/fixtures/session_upload_daily_v1.json ile aynı günlük oturumu kurar:
/// oklu dikkat, sonra bir kez kesilip baştan yapılmış seçimli tepki.
Future<Map<String, Object?>> buildDailyFixtureSession() async {
  final s = SessionStore(await openTestDb());
  final id = await s.startSession(
    index: 3,
    localDate: LocalDate(2027, 1, 8),
    startedAt: DateTime.utc(2027, 1, 8, 7),
    tzOffsetMinutes: 180,
    gapDays: 1,
    appVersion: '0.1.0+1',
    idOverride: '8a2d6c1e-4f3b-4e7a-9c5d-1b2e3f4a5b6c',
  );
  await s.setAnswers(id, sleep: 3, fatigue: 1);
  final flanker = await s.startTaskRun(
    id,
    task: 'flanker',
    setId: 'v1-s03-flanker',
    startedAt: DateTime.utc(2027, 1, 8, 7, 1),
  );
  await s.addTrial(
    flanker,
    answered(
      0,
      'warmup',
      {'target': 'left', 'congruent': true, 'iti_ms': 800},
      'left',
      correct: true,
      onset: 4210.5,
      rt: 498.75,
    ),
  );
  await s.addTrial(
    flanker,
    answered(
      1,
      'test',
      {'target': 'right', 'congruent': false, 'iti_ms': 650},
      'right',
      correct: true,
      onset: 6020.25,
      rt: 611.5,
    ),
  );
  await s.endTaskRun(flanker, endedAt: DateTime.utc(2027, 1, 8, 7, 1, 50));
  const set = 'v1-s03-choice_rt';
  final cut = await s.startTaskRun(
    id,
    task: 'choice_rt',
    setId: set,
    startedAt: DateTime.utc(2027, 1, 8, 7, 2),
  );
  await s.addTrial(
    cut,
    answered(
      0,
      'warmup',
      {'side': 'left', 'wait_ms': 1300},
      'left',
      correct: true,
      onset: 12040.5,
      rt: 402.25,
    ),
  );
  await s.endTaskRun(
    cut,
    endedAt: DateTime.utc(2027, 1, 8, 7, 2, 20),
    interrupted: true,
  );
  final again = await s.startTaskRun(
    id,
    task: 'choice_rt',
    setId: set,
    startedAt: DateTime.utc(2027, 1, 8, 7, 3),
    restarted: true,
  );
  await s.addTrial(
    again,
    answered(
      0,
      'warmup',
      {'side': 'left', 'wait_ms': 1300},
      'left',
      correct: true,
      onset: 52010.75,
      rt: 388.5,
    ),
  );
  await s.addTrial(
    again,
    answered(
      1,
      'test',
      {'side': 'right', 'wait_ms': 1040},
      'left',
      correct: false,
      onset: 54120.0,
      rt: 351.0,
    ),
  );
  await s.addTrial(
    again,
    const TrialRecord(
      index: 2,
      phase: 'test',
      stimulus: {'side': 'left', 'wait_ms': 870},
      correct: false,
      onsetMs: 55400.25,
      timedOut: true,
    ),
  );
  await s.endTaskRun(again, endedAt: DateTime.utc(2027, 1, 8, 7, 5));
  await s.setAnswers(id, alone: true);
  await s.finishSession(
    id,
    endedAt: DateTime.utc(2027, 1, 8, 7, 6),
    completed: true,
  );
  return s.uploadPayload(id);
}

/// test/fixtures/session_upload_full_v1.json ile aynı tam günlük oturumu kurar:
/// nesne–konum (üç bölüm), oklu dikkat, seçimli tepki, uzamsal dizi.
Future<Map<String, Object?>> buildFullFixtureSession() async {
  final s = SessionStore(await openTestDb());
  final id = await s.startSession(
    index: 4,
    localDate: LocalDate(2027, 1, 9),
    startedAt: DateTime.utc(2027, 1, 9, 7),
    tzOffsetMinutes: 180,
    gapDays: 1,
    appVersion: '0.1.0+1',
    idOverride: '3f1c9b2a-7d4e-4c8f-a1b2-c3d4e5f6a7b8',
  );
  await s.setAnswers(id, sleep: 4, fatigue: 2);
  final ol = await s.startTaskRun(
    id,
    task: 'object_location',
    setId: 'v1-s04-object_location',
    startedAt: DateTime.utc(2027, 1, 9, 7, 1),
  );
  await s.addTrial(
    ol,
    const TrialRecord(
      index: 0,
      phase: 'delayed_recall',
      stimulus: {'object': 'teapot', 'cell': 1},
      response: {'cell': 1},
      correct: true,
      onsetMs: 3010.5,
      responseMs: 4820.25,
      rtMs: 1809.75,
      rawEventMs: 4823.5,
    ),
  );
  await s.addTrial(
    ol,
    const TrialRecord(
      index: 1,
      phase: 'delayed_recall',
      stimulus: {'object': 'cup', 'cell': 8},
      correct: false,
      onsetMs: 5420.0,
      timedOut: true,
    ),
  );
  await s.addTrial(
    ol,
    const TrialRecord(
      index: 2,
      phase: 'study',
      stimulus: {'object': 'cup', 'cell': 8},
      onsetMs: 28110.75,
    ),
  );
  await s.addTrial(
    ol,
    const TrialRecord(
      index: 3,
      phase: 'immediate_recall',
      stimulus: {'object': 'cup', 'cell': 8},
      response: {'cell': 4},
      correct: false,
      onsetMs: 34020.0,
      responseMs: 35100.5,
      rtMs: 1080.5,
      rawEventMs: 35103.0,
    ),
  );
  await s.endTaskRun(ol, endedAt: DateTime.utc(2027, 1, 9, 7, 2, 30));
  final fl = await s.startTaskRun(
    id,
    task: 'flanker',
    setId: 'v1-s04-flanker',
    startedAt: DateTime.utc(2027, 1, 9, 7, 3),
  );
  await s.addTrial(
    fl,
    answered(
      0,
      'warmup',
      {'target': 'left', 'congruent': true, 'iti_ms': 800},
      'left',
      correct: true,
      onset: 4210.5,
      rt: 498.75,
    ),
  );
  await s.endTaskRun(fl, endedAt: DateTime.utc(2027, 1, 9, 7, 4));
  final cr = await s.startTaskRun(
    id,
    task: 'choice_rt',
    setId: 'v1-s04-choice_rt',
    startedAt: DateTime.utc(2027, 1, 9, 7, 4),
  );
  await s.addTrial(
    cr,
    answered(
      0,
      'test',
      {'side': 'right', 'wait_ms': 1040},
      'right',
      correct: true,
      onset: 2120.0,
      rt: 351.0,
    ),
  );
  await s.endTaskRun(cr, endedAt: DateTime.utc(2027, 1, 9, 7, 5));
  final sp = await s.startTaskRun(
    id,
    task: 'spatial_span',
    setId: 'v1-s04-spatial_span',
    startedAt: DateTime.utc(2027, 1, 9, 7, 5),
  );
  await s.addTrial(
    sp,
    const TrialRecord(
      index: 0,
      phase: 'test',
      stimulus: {
        'sequence': [0, 1],
        'length': 2,
      },
      response: {
        'taps': [0, 1],
      },
      correct: true,
      onsetMs: 5000.0,
      responseMs: 5900.5,
      rtMs: 900.5,
    ),
  );
  await s.addTrial(
    sp,
    const TrialRecord(
      index: 1,
      phase: 'test',
      stimulus: {
        'sequence': [3, 6],
        'length': 2,
      },
      response: {
        'taps': [3],
      },
      correct: false,
      onsetMs: 9000.0,
      timedOut: true,
    ),
  );
  await s.endTaskRun(sp, endedAt: DateTime.utc(2027, 1, 9, 7, 6));
  await s.setAnswers(id, alone: true);
  await s.finishSession(
    id,
    endedAt: DateTime.utc(2027, 1, 9, 7, 7),
    completed: true,
  );
  return s.uploadPayload(id);
}

/// `HATIRLA_WRITE_FIXTURES=1 flutter test ...` örnek dosyayı yeniden yazar.
void checkFixture(Map<String, Object?> payload, String path) {
  final f = File(path);
  if (Platform.environment['HATIRLA_WRITE_FIXTURES'] == '1') {
    f.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(payload)}\n',
    );
  }
  expect(payload, equals(jsonDecode(f.readAsStringSync())));
}

void main() {
  test('trial survives without finishing the session', () async {
    final (s, id) = await newSession();
    final run = await s.startTaskRun(
      id,
      task: 'choice_rt',
      setId: 's01',
      startedAt: DateTime.utc(2027, 1, 6, 7, 1),
    );
    await s.addTrial(run, trial(0));
    final reopened = SessionStore(s.db); // aynı veritabanı, yeni nesne
    final p = await reopened.uploadPayload(id);
    expect((p['task_runs'] as List).single['trials'], hasLength(1));
    expect(p['completed'], false);
    expect(p['ended_at'], isNull);
  });

  test('payload matches the shared fixture', () async {
    final p = await buildFixtureSession();
    final expected = jsonDecode(
      File('test/fixtures/session_upload_v1.json').readAsStringSync(),
    );
    expect(p, equals(expected));
  });

  test('daily payload matches fixture', () async {
    checkFixture(
      await buildDailyFixtureSession(),
      'test/fixtures/session_upload_daily_v1.json',
    );
  });

  test('full daily payload matches fixture', () async {
    checkFixture(
      await buildFullFixtureSession(),
      'test/fixtures/session_upload_full_v1.json',
    );
  });

  test('payload omits daily_time and calibration when unset', () async {
    final (s, id) = await newSession();
    final p = await s.uploadPayload(id);
    expect(p.containsKey('daily_time'), isFalse);
    expect(p.containsKey('calibration'), isFalse);
    expect(p['task_runs'], isEmpty);
    expect(p['gap_days'], 1);
  });

  test('timestamps are UTC with Z and local_date is the start day', () async {
    final s = SessionStore(await openTestDb());
    final start = DateTime.utc(2027, 1, 6, 20, 50); // 23:50 yerel (+180)
    final id = await s.startSession(
      index: 2,
      localDate: LocalDate(2027, 1, 6),
      startedAt: start,
      tzOffsetMinutes: 180,
      gapDays: 1,
      appVersion: '0.1.0+1',
    );
    await s.finishSession(
      id,
      endedAt: start.add(const Duration(minutes: 20)),
      completed: true,
    );
    final p = await s.uploadPayload(id);
    expect(p['local_date'], '2027-01-06');
    expect(p['started_at'], '2027-01-06T20:50:00.000Z');
    expect(p['ended_at'], '2027-01-06T21:10:00.000Z');
    expect(p['completed'], true);
  });

  test('dueUploads respects next_attempt_at and order', () async {
    final s = SessionStore(await openTestDb());
    Future<String> make(int i) => s.startSession(
      index: i,
      localDate: LocalDate(2027, 1, 5).addDays(i),
      startedAt: DateTime.utc(2027, 1, 5 + i, 7),
      tzOffsetMinutes: 180,
      gapDays: 1,
      appVersion: '0.1.0+1',
    );
    final id3 = await make(3);
    final id2 = await make(2);
    final now = DateTime.utc(2027, 1, 9, 8);
    await s.finishSession(id3, endedAt: now, completed: true);
    await s.finishSession(id2, endedAt: now, completed: true);
    expect(await s.dueUploads(now), [id2, id3]);
    await s.markRetry(
      id3,
      next: now.add(const Duration(minutes: 1)),
      attempts: 1,
    );
    expect(await s.dueUploads(now), [id2]);
    expect(await s.attemptsOf(id3), 1);
    await s.markSent(id2, now);
    expect(await s.dueUploads(now.add(const Duration(minutes: 2))), [id3]);
  });

  test('unfinished session is not due', () async {
    final (s, _) = await newSession();
    expect(await s.dueUploads(DateTime.utc(2030)), isEmpty);
  });

  test('finalizeStale marks partial and queues', () async {
    final (s, id) = await newSession();
    final now = DateTime.utc(2027, 1, 7, 9);
    await s.finalizeStale(id, now: now);
    final rec = (await s.records()).single;
    expect((rec.completed, rec.finalized), (false, true));
    expect(await s.dueUploads(now), [id]);
    final p = await s.uploadPayload(id);
    expect((p['completed'], p['ended_at']), (false, null));
  });

  test('requeueFailed puts failed back to pending', () async {
    final (s, id) = await newSession();
    final now = DateTime.utc(2027, 1, 7, 9);
    await s.finishSession(id, endedAt: now, completed: true);
    await s.markFailed(id, 'session_index_conflict');
    expect(await s.dueUploads(now), isEmpty);
    final sum = await s.syncSummary();
    expect(sum.pending, 0);
    expect(sum.failed, [(1, 'session_index_conflict')]);
    expect(await s.requeueFailed(now), 1);
    expect(await s.dueUploads(now), [id]);
    expect((await s.syncSummary()).failed, isEmpty);
  });

  test('syncSummary counts pending and last sent', () async {
    final (s, id) = await newSession();
    final now = DateTime.utc(2027, 1, 7, 9);
    await s.finishSession(id, endedAt: now, completed: true);
    expect((await s.syncSummary()).pending, 1);
    await s.markSent(id, now);
    final sum = await s.syncSummary();
    expect((sum.pending, sum.lastSentAt), (0, now));
  });

  test('progress reports answers and finished tasks', () async {
    final (s, id) = await newSession();
    await s.setAnswers(id, sleep: 2);
    final done = await s.startTaskRun(
      id,
      task: 'flanker',
      setId: 's01',
      startedAt: DateTime.utc(2027, 1, 6, 7, 1),
    );
    await s.endTaskRun(done, endedAt: DateTime.utc(2027, 1, 6, 7, 3));
    final cut = await s.startTaskRun(
      id,
      task: 'choice_rt',
      setId: 's01',
      startedAt: DateTime.utc(2027, 1, 6, 7, 4),
    );
    await s.endTaskRun(
      cut,
      endedAt: DateTime.utc(2027, 1, 6, 7, 5),
      interrupted: true,
    );
    await s.startTaskRun(
      id,
      task: 'spatial_span',
      setId: 's01',
      startedAt: DateTime.utc(2027, 1, 6, 7, 6),
    );
    final p = await s.progress(id);
    expect((p.sleep, p.fatigue, p.alone), (2, null, null));
    expect(p.finishedTasks, {'flanker'});
  });

  test('deleteAll removes sessions, runs and trials', () async {
    final (s, id) = await newSession();
    final run = await s.startTaskRun(
      id,
      task: 'choice_rt',
      setId: 's01',
      startedAt: DateTime.utc(2027, 1, 6, 7, 1),
    );
    await s.addTrial(run, trial(0));
    await s.deleteAll();
    expect(await s.records(), isEmpty);
    expect(await s.db.query('trials'), isEmpty);
    expect(await s.db.query('task_runs'), isEmpty);
  });

  test('duplicate session index is rejected', () async {
    final (s, _) = await newSession();
    await expectLater(
      s.startSession(
        index: 1,
        localDate: LocalDate(2027, 1, 7),
        startedAt: DateTime.utc(2027, 1, 7, 7),
        tzOffsetMinutes: 180,
        gapDays: 1,
        appVersion: '0.1.0+1',
      ),
      throwsA(anything),
    );
  });

  Future<int> cutRun(SessionStore s, String id, String task, int minute) async {
    final run = await s.startTaskRun(
      id,
      task: task,
      setId: 'v1-s01-$task',
      startedAt: DateTime.utc(2027, 1, 6, 7, minute),
      restarted: minute > 1,
    );
    await s.endTaskRun(
      run,
      endedAt: DateTime.utc(2027, 1, 6, 7, minute, 30),
      interrupted: true,
    );
    return run;
  }

  test('resume closes open run as interrupted', () async {
    final (s, id) = await newSession();
    final open = await s.startTaskRun(
      id,
      task: 'flanker',
      setId: 'v1-s01-flanker',
      startedAt: DateTime.utc(2027, 1, 6, 7, 1),
    );
    await s.addTrial(open, trial(0));
    await s.closeOpenRuns(id, now: DateTime.utc(2027, 1, 6, 8));
    final row = (await s.db.query(
      'task_runs',
      where: 'id = ?',
      whereArgs: [open],
    )).single;
    expect(row['ended_at'], '2027-01-06T08:00:00.000Z');
    expect(row['interrupted'], 1);
    expect(await s.db.query('trials'), hasLength(1));
    expect(await s.taskAttempts(id), {'flanker': 1});
  });

  test('closeOpenRuns leaves finished runs alone', () async {
    final (s, id) = await newSession();
    final done = await s.startTaskRun(
      id,
      task: 'flanker',
      setId: 'v1-s01-flanker',
      startedAt: DateTime.utc(2027, 1, 6, 7, 1),
    );
    await s.endTaskRun(done, endedAt: DateTime.utc(2027, 1, 6, 7, 3));
    await s.closeOpenRuns(id, now: DateTime.utc(2027, 1, 6, 8));
    final row = (await s.db.query('task_runs')).single;
    expect(row['ended_at'], '2027-01-06T07:03:00.000Z');
    expect(row['interrupted'], 0);
  });

  test('task with two attempts is skipped', () async {
    final (s, id) = await newSession();
    await cutRun(s, id, 'flanker', 1);
    expect((await s.progress(id)).finishedTasks, isEmpty);
    await cutRun(s, id, 'flanker', 2);
    await cutRun(s, id, 'choice_rt', 3);
    expect(await s.taskAttempts(id), {'flanker': 2, 'choice_rt': 1});
    expect((await s.progress(id)).finishedTasks, {'flanker'});
    expect(maxTaskAttempts, 2);
  });

  int payloadTrials(Map<String, Object?> p) => (p['task_runs']! as List)
      .map((r) => ((r as Map)['trials']! as List).length)
      .fold(0, (a, b) => a + b);

  Future<String> addSession(
    SessionStore s,
    int index,
    List<int> trialsPerRun,
  ) async {
    final id = await s.startSession(
      index: index,
      localDate: LocalDate(2027, 1, 5).addDays(index),
      startedAt: DateTime.utc(2027, 1, 5 + index, 7),
      tzOffsetMinutes: 180,
      gapDays: index == 0 ? null : 1,
      appVersion: '1.0.0+1',
    );
    for (final n in trialsPerRun) {
      final run = await s.startTaskRun(
        id,
        task: 'flanker',
        setId: 'v1-s01-flanker',
        startedAt: DateTime.utc(2027, 1, 5 + index, 7, 1),
      );
      for (var i = 0; i < n; i++) {
        await s.addTrial(run, trial(i));
      }
    }
    return id;
  }

  test('session counts match the upload payload', () async {
    final s = SessionStore(await openTestDb());
    expect(await s.sessionCounts(), isEmpty);
    final second = await addSession(s, 1, [3, 4]);
    final first = await addSession(s, 0, [5]);
    final counts = await s.sessionCounts();
    expect([for (final c in counts) c.index], [0, 1]);
    expect([for (final c in counts) c.trials], [5, 7]);
    expect(counts.last.localDate, LocalDate(2027, 1, 6));
    expect(payloadTrials(await s.uploadPayload(first)), counts.first.trials);
    expect(payloadTrials(await s.uploadPayload(second)), counts.last.trials);
  });

  test('counts keep open, pending, sent and failed sessions', () async {
    final s = SessionStore(await openTestDb());
    final ended = DateTime.utc(2027, 1, 9, 7, 5);
    final sent = await addSession(s, 0, [1]);
    await s.finishSession(sent, endedAt: ended, completed: true);
    await s.markSent(sent, ended);
    final failed = await addSession(s, 1, [2]);
    await s.finishSession(failed, endedAt: ended, completed: false);
    await s.markFailed(failed, 'session_conflict');
    final pending = await addSession(s, 2, []);
    await s.finishSession(pending, endedAt: ended, completed: true);
    await addSession(s, 3, [4]);
    final counts = await s.sessionCounts();
    expect(
      [for (final c in counts) (c.state, c.trials, c.completed, c.error)],
      [
        (UploadState.sent, 1, true, null),
        (UploadState.failed, 2, false, 'session_conflict'),
        (UploadState.pending, 0, true, null),
        (UploadState.open, 4, false, null),
      ],
    );
  });
}
