import 'package:sqflite/sqflite.dart';

/// Sırayla uygulanan göçler: `localMigrations[i]`, sürüm `i+1`'den `i+2`'ye
/// geçiştir. Eklenen göç asla değiştirilmez ya da silinmez.
const List<List<String>> localMigrations = [];

/// Şema v1'in üstüne [migrations] uygulanınca ulaşılan sürüm.
int localDbVersionFor(List<List<String>> migrations) => 1 + migrations.length;

final int localDbVersion = localDbVersionFor(localMigrations);

const List<String> _schemaV1 = [
  '''
  CREATE TABLE sessions (
    id TEXT PRIMARY KEY,
    session_index INTEGER NOT NULL UNIQUE,
    local_date TEXT NOT NULL,
    started_at TEXT NOT NULL,
    ended_at TEXT,
    tz_offset_minutes INTEGER NOT NULL,
    gap_days INTEGER,
    sleep INTEGER,
    fatigue INTEGER,
    alone INTEGER,
    completed INTEGER NOT NULL DEFAULT 0,
    finalized INTEGER NOT NULL DEFAULT 0,
    stimulus_version TEXT NOT NULL,
    app_version TEXT NOT NULL,
    daily_time TEXT,
    calibration_json TEXT,
    upload_state TEXT NOT NULL DEFAULT 'none'
      CHECK (upload_state IN ('none', 'pending', 'sent', 'failed')),
    upload_error TEXT,
    attempts INTEGER NOT NULL DEFAULT 0,
    next_attempt_at INTEGER,
    sent_at TEXT
  )''',
  '''
  CREATE TABLE task_runs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    session_id TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
    task TEXT NOT NULL,
    set_id TEXT NOT NULL,
    started_at TEXT NOT NULL,
    ended_at TEXT,
    interrupted INTEGER NOT NULL DEFAULT 0,
    restarted INTEGER NOT NULL DEFAULT 0
  )''',
  '''
  CREATE TABLE trials (
    run_id INTEGER NOT NULL REFERENCES task_runs(id) ON DELETE CASCADE,
    trial_index INTEGER NOT NULL,
    phase TEXT NOT NULL,
    stimulus_json TEXT NOT NULL,
    response_json TEXT,
    correct INTEGER,
    onset_ms REAL,
    response_ms REAL,
    rt_ms REAL,
    raw_event_ms REAL,
    timed_out INTEGER NOT NULL DEFAULT 0,
    UNIQUE (run_id, trial_index)
  )''',
  'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT)',
];

/// Uygulamanın yerel veritabanını açar: yeni kurulumda şemayı kurar,
/// eski bir sürümü [migrations] ile günceller.
Future<Database> openLocalDb({
  String? path,
  DatabaseFactory? factory,
  List<List<String>> migrations = localMigrations,
}) async {
  final f = factory ?? databaseFactory;
  final p = path ?? '${await f.getDatabasesPath()}/hatirla.db';

  Future<void> migrate(Database db, int from, int to) =>
      db.transaction((tx) async {
        for (var v = from; v < to; v++) {
          for (final sql in migrations[v - 1]) {
            await tx.execute(sql);
          }
        }
      });

  return f.openDatabase(
    p,
    options: OpenDatabaseOptions(
      version: localDbVersionFor(migrations),
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        for (final sql in _schemaV1) {
          await db.execute(sql);
        }
        await migrate(db, 1, version);
      },
      onUpgrade: migrate,
      // Daha eski bir uygulama sürümü: veriye dokunulmaz (varsayılan reddeder).
      onDowngrade: (db, oldVersion, newVersion) async {},
    ),
  );
}
