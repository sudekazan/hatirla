import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/data/local_db.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory dir;
  late String path;
  final factory = databaseFactoryFfiNoIsolate;

  setUpAll(sqfliteFfiInit);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('hatirla_db_');
    path = '${dir.path}/hatirla.db';
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Future<Database> open(List<List<String>> migrations, {String? at}) =>
      openLocalDb(path: at ?? path, factory: factory, migrations: migrations);

  Future<void> seed(Database db) async {
    await db.insert('sessions', {
      'id': 's1',
      'session_index': 0,
      'local_date': '2027-01-05',
      'started_at': '2027-01-05T07:00:00Z',
      'tz_offset_minutes': 180,
      'stimulus_version': 'v1',
      'app_version': '0.1.0+1',
    });
    final run = await db.insert('task_runs', {
      'session_id': 's1',
      'task': 'calibration',
      'set_id': 'calibration-v1',
      'started_at': '2027-01-05T07:01:00Z',
    });
    await db.insert('trials', {
      'run_id': run,
      'trial_index': 0,
      'phase': 'test',
      'stimulus_json': '{}',
    });
  }

  Future<int> userVersion(Database db) async =>
      (await db.rawQuery('PRAGMA user_version')).first.values.first! as int;

  Future<List<String?>> schemaSql(Database db) async => [
    for (final r in await db.rawQuery(
      "SELECT sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%' "
      'ORDER BY name',
    ))
      r['sql'] as String?,
  ];

  const addExtra = ['ALTER TABLE sessions ADD COLUMN extra TEXT'];
  const useExtra = [
    "UPDATE sessions SET extra = 'x'",
    'ALTER TABLE sessions ADD COLUMN extra2 TEXT',
  ];

  test('upgrade keeps existing rows', () async {
    final v1 = await open([]);
    await seed(v1);
    await v1.close();

    final v2 = await open([addExtra]);
    expect(await userVersion(v2), 2);
    expect(await v2.query('sessions'), hasLength(1));
    expect(await v2.query('trials'), hasLength(1));
    final row = (await v2.query('sessions')).single;
    expect(row.containsKey('extra'), isTrue);
    await v2.close();
  });

  test('fresh install equals upgraded schema', () async {
    final v1 = await open([]);
    await v1.close();
    final upgraded = await open([addExtra, useExtra]);
    final fresh = await open([addExtra, useExtra], at: '${dir.path}/fresh.db');
    expect(await userVersion(fresh), 3);
    expect(await schemaSql(fresh), equals(await schemaSql(upgraded)));
    await upgraded.close();
    await fresh.close();
  });

  test('skipped versions are applied in order', () async {
    final v1 = await open([]);
    await seed(v1);
    await v1.close();

    final v3 = await open([addExtra, useExtra]);
    expect(await userVersion(v3), 3);
    final row = (await v3.query('sessions')).single;
    expect(row['extra'], 'x');
    expect(row.containsKey('extra2'), isTrue);
    await v3.close();
  });

  test('older app keeps newer database', () async {
    final v2 = await open([addExtra]);
    await seed(v2);
    await v2.close();

    final old = await open([]);
    expect(await old.query('sessions'), hasLength(1));
    expect(await old.query('trials'), hasLength(1));
    await old.close();
  });

  test('version follows migration count', () {
    expect(localDbVersionFor(const []), 1);
    expect(localDbVersionFor(const [addExtra, useExtra]), 3);
    expect(localDbVersion, localDbVersionFor(localMigrations));
  });
}
