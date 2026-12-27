import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../core/local_date.dart';
import '../core/time.dart';
import 'models.dart';

/// Oturumlar, görev kayıtları ve denemeler; gönderim kuyruğu durumu.
class SessionStore {
  SessionStore(this.db);

  final Database db;

  static const _uuid = Uuid();

  int _b(bool v) => v ? 1 : 0;
  bool? _nb(Object? v) => v == null ? null : v == 1;
  int _ms(DateTime t) => t.toUtc().millisecondsSinceEpoch;

  Future<String> startSession({
    required int index,
    required LocalDate localDate,
    required DateTime startedAt,
    required int tzOffsetMinutes,
    required int? gapDays,
    required String appVersion,
    String stimulusVersion = 'v1',
    String? dailyTime,
    @visibleForTesting String? idOverride,
  }) async {
    final id = idOverride ?? _uuid.v4();
    await db.insert('sessions', {
      'id': id,
      'session_index': index,
      'local_date': localDate.toIso(),
      'started_at': isoUtc(startedAt),
      'tz_offset_minutes': tzOffsetMinutes,
      'gap_days': gapDays,
      'stimulus_version': stimulusVersion,
      'app_version': appVersion,
      'daily_time': dailyTime,
      'upload_state': 'none',
    }, conflictAlgorithm: ConflictAlgorithm.abort);
    return id;
  }

  Future<void> setAnswers(
    String id, {
    int? sleep,
    int? fatigue,
    bool? alone,
  }) async {
    final values = <String, Object?>{
      'sleep': ?sleep,
      'fatigue': ?fatigue,
      if (alone != null) 'alone': _b(alone),
    };
    if (values.isEmpty) return;
    await db.update('sessions', values, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setCalibration(String id, CalibrationSummary c) => db.update(
    'sessions',
    {'calibration_json': jsonEncode(c.toJson())},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<int> startTaskRun(
    String sessionId, {
    required String task,
    required String setId,
    required DateTime startedAt,
    bool restarted = false,
  }) => db.insert('task_runs', {
    'session_id': sessionId,
    'task': task,
    'set_id': setId,
    'started_at': isoUtc(startedAt),
    'restarted': _b(restarted),
  });

  Future<void> addTrial(int runId, TrialRecord t) => db.insert('trials', {
    'run_id': runId,
    'trial_index': t.index,
    'phase': t.phase,
    'stimulus_json': jsonEncode(t.stimulus),
    'response_json': t.response == null ? null : jsonEncode(t.response),
    'correct': t.correct == null ? null : _b(t.correct!),
    'onset_ms': t.onsetMs,
    'response_ms': t.responseMs,
    'rt_ms': t.rtMs,
    'raw_event_ms': t.rawEventMs,
    'timed_out': _b(t.timedOut),
  });

  Future<void> endTaskRun(
    int runId, {
    required DateTime endedAt,
    bool interrupted = false,
  }) => db.update(
    'task_runs',
    {'ended_at': isoUtc(endedAt), 'interrupted': _b(interrupted)},
    where: 'id = ?',
    whereArgs: [runId],
  );

  Future<void> finishSession(
    String id, {
    required DateTime endedAt,
    required bool completed,
  }) => db.update(
    'sessions',
    {
      'ended_at': isoUtc(endedAt),
      'completed': _b(completed),
      'finalized': 1,
      'upload_state': 'pending',
      'attempts': 0,
      'next_attempt_at': _ms(endedAt),
      'upload_error': null,
    },
    where: 'id = ?',
    whereArgs: [id],
  );

  /// Önceki günden kalan yarım oturumu kapatır ve kuyruğa alır.
  Future<void> finalizeStale(String id, {required DateTime now}) => db.update(
    'sessions',
    {
      'ended_at': null,
      'completed': 0,
      'finalized': 1,
      'upload_state': 'pending',
      'attempts': 0,
      'next_attempt_at': _ms(now),
    },
    where: 'id = ?',
    whereArgs: [id],
  );

  /// Yarım kalan oturumun nereden süreceği: verilmiş cevaplar ve biten görevler.
  Future<SessionProgress> progress(String id) async {
    final s = (await db.query(
      'sessions',
      columns: ['sleep', 'fatigue', 'alone'],
      where: 'id = ?',
      whereArgs: [id],
    )).single;
    final runs = await db.query(
      'task_runs',
      columns: ['task'],
      where: 'session_id = ? AND ended_at IS NOT NULL AND interrupted = 0',
      whereArgs: [id],
    );
    final attempts = await taskAttempts(id);
    return SessionProgress(
      sleep: s['sleep'] as int?,
      fatigue: s['fatigue'] as int?,
      alone: _nb(s['alone']),
      // Kesintisiz biten görevler ve iki kez kesilip bırakılan görevler.
      finishedTasks: {
        for (final r in runs) r['task']! as String,
        for (final e in attempts.entries)
          if (e.value >= maxTaskAttempts) e.key,
      },
    );
  }

  /// Görev başına açılmış kayıt sayısı.
  Future<Map<String, int>> taskAttempts(String sessionId) async {
    final rows = await db.rawQuery(
      'SELECT task, COUNT(*) AS n FROM task_runs WHERE session_id = ? '
      'GROUP BY task ORDER BY MIN(id)',
      [sessionId],
    );
    return {for (final r in rows) r['task']! as String: r['n']! as int};
  }

  /// Uygulama görev sırasında kapanmışsa açık kalan kayıtları kesilmiş sayar.
  Future<void> closeOpenRuns(String sessionId, {required DateTime now}) =>
      db.update(
        'task_runs',
        {'ended_at': isoUtc(now), 'interrupted': 1},
        where: 'session_id = ? AND ended_at IS NULL',
        whereArgs: [sessionId],
      );

  Future<List<SessionRecord>> records() async {
    final rows = await db.query(
      'sessions',
      columns: ['id', 'session_index', 'local_date', 'completed', 'finalized'],
      orderBy: 'session_index',
    );
    return [
      for (final r in rows)
        SessionRecord(
          id: r['id']! as String,
          index: r['session_index']! as int,
          localDate: LocalDate.parse(r['local_date']! as String),
          completed: r['completed'] == 1,
          finalized: r['finalized'] == 1,
        ),
    ];
  }

  /// Oturum başına deneme sayısı ve gönderim durumu, oturum sırasıyla.
  Future<List<SessionCount>> sessionCounts() async {
    final rows = await db.rawQuery(
      'SELECT s.session_index, s.local_date, s.completed, s.upload_state, '
      's.upload_error, COUNT(t.run_id) AS n FROM sessions s '
      'LEFT JOIN task_runs r ON r.session_id = s.id '
      'LEFT JOIN trials t ON t.run_id = r.id '
      'GROUP BY s.id ORDER BY s.session_index',
    );
    return [
      for (final r in rows)
        SessionCount(
          index: r['session_index']! as int,
          localDate: LocalDate.parse(r['local_date']! as String),
          completed: r['completed'] == 1,
          trials: r['n']! as int,
          state: switch (r['upload_state']) {
            'pending' => UploadState.pending,
            'sent' => UploadState.sent,
            'failed' => UploadState.failed,
            _ => UploadState.open,
          },
          error: r['upload_error'] as String?,
        ),
    ];
  }

  /// Oturumu sunucunun `SessionUpload` biçimine çevirir.
  Future<Map<String, Object?>> uploadPayload(String id) async {
    final s = (await db.query(
      'sessions',
      where: 'id = ?',
      whereArgs: [id],
    )).single;
    final runs = await db.query(
      'task_runs',
      where: 'session_id = ?',
      whereArgs: [id],
      orderBy: 'id',
    );
    final taskRuns = <Map<String, Object?>>[];
    for (final run in runs) {
      final trials = await db.query(
        'trials',
        where: 'run_id = ?',
        whereArgs: [run['id']],
        orderBy: 'trial_index',
      );
      taskRuns.add({
        'task': run['task'],
        'set_id': run['set_id'],
        'started_at': run['started_at'],
        'ended_at': run['ended_at'],
        'interrupted': run['interrupted'] == 1,
        'restarted': run['restarted'] == 1,
        'trials': [
          for (final t in trials)
            {
              'index': t['trial_index'],
              'phase': t['phase'],
              'stimulus': jsonDecode(t['stimulus_json']! as String),
              'response': t['response_json'] == null
                  ? null
                  : jsonDecode(t['response_json']! as String),
              'correct': _nb(t['correct']),
              'onset_ms': t['onset_ms'],
              'response_ms': t['response_ms'],
              'rt_ms': t['rt_ms'],
              'raw_event_ms': t['raw_event_ms'],
              'timed_out': t['timed_out'] == 1,
            },
        ],
      });
    }
    return {
      'id': s['id'],
      'session_index': s['session_index'],
      'local_date': s['local_date'],
      'started_at': s['started_at'],
      'ended_at': s['ended_at'],
      'tz_offset_minutes': s['tz_offset_minutes'],
      'gap_days': s['gap_days'],
      'sleep': s['sleep'],
      'fatigue': s['fatigue'],
      'alone': _nb(s['alone']),
      'completed': s['completed'] == 1,
      'stimulus_version': s['stimulus_version'],
      'app_version': s['app_version'],
      if (s['daily_time'] != null) 'daily_time': s['daily_time'],
      if (s['calibration_json'] != null)
        'calibration': jsonDecode(s['calibration_json']! as String),
      'task_runs': taskRuns,
    };
  }

  Future<List<String>> dueUploads(DateTime now) async {
    final rows = await db.query(
      'sessions',
      columns: ['id'],
      where: "upload_state = 'pending' AND next_attempt_at <= ?",
      whereArgs: [_ms(now)],
      orderBy: 'session_index',
    );
    return [for (final r in rows) r['id']! as String];
  }

  Future<void> markSent(String id, DateTime at) => db.update(
    'sessions',
    {'upload_state': 'sent', 'sent_at': isoUtc(at), 'upload_error': null},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<void> markRetry(
    String id, {
    required DateTime next,
    required int attempts,
    String? error,
  }) => db.update(
    'sessions',
    {'next_attempt_at': _ms(next), 'attempts': attempts, 'upload_error': error},
    where: 'id = ?',
    whereArgs: [id],
  );

  /// Bekleyen oturumları bekleme süresini atlayarak hemen gönderilebilir yapar.
  Future<void> makePendingDue(DateTime now) => db.update('sessions', {
    'next_attempt_at': _ms(now),
  }, where: "upload_state = 'pending'");

  Future<void> markFailed(String id, String code) => db.update(
    'sessions',
    {'upload_state': 'failed', 'upload_error': code},
    where: 'id = ?',
    whereArgs: [id],
  );

  /// Kalıcı hata almış oturumları yeniden kuyruğa koyar; kaç tane olduğunu döndürür.
  Future<int> requeueFailed(DateTime now) => db.update('sessions', {
    'upload_state': 'pending',
    'upload_error': null,
    'attempts': 0,
    'next_attempt_at': _ms(now),
  }, where: "upload_state = 'failed'");

  Future<int> attemptsOf(String id) async {
    final r = await db.query(
      'sessions',
      columns: ['attempts'],
      where: 'id = ?',
      whereArgs: [id],
    );
    return r.single['attempts']! as int;
  }

  /// Sunucuya henüz gitmemiş (açık, bekleyen ya da başarısız) oturum sayısı.
  Future<int> unsentCount() async =>
      Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM sessions WHERE upload_state IS NOT 'sent'",
        ),
      ) ??
      0;

  Future<SyncSummary> syncSummary() async {
    final pending =
        Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM sessions WHERE upload_state = 'pending'",
          ),
        ) ??
        0;
    final failed = await db.query(
      'sessions',
      columns: ['session_index', 'upload_error'],
      where: "upload_state = 'failed'",
      orderBy: 'session_index',
    );
    final retry = await db.query(
      'sessions',
      columns: ['upload_error'],
      where: "upload_state = 'pending' AND upload_error IS NOT NULL",
      orderBy: 'session_index',
      limit: 1,
    );
    final last = await db.rawQuery("SELECT MAX(sent_at) AS m FROM sessions");
    final m = last.single['m'] as String?;
    return SyncSummary(
      pending: pending,
      failed: [
        for (final r in failed)
          (r['session_index']! as int, (r['upload_error'] as String?) ?? ''),
      ],
      lastSentAt: m == null ? null : DateTime.parse(m),
      lastRetryError: retry.isEmpty
          ? null
          : retry.single['upload_error'] as String?,
    );
  }

  Future<void> deleteAll() => db.transaction((txn) async {
    await txn.delete('trials');
    await txn.delete('task_runs');
    await txn.delete('sessions');
  });
}
