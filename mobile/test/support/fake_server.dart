import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Sunucunun bellekteki taklidi: `/enroll`, `/me`, `/sessions`.
class FakeServer {
  FakeServer({
    this.code = 'K7M4QX',
    this.pinHash = 'pbkdf2_sha256\$1000\$AAECAwQFBgcICQoLDA0ODw==\$7fZMZOgrMijVeb0ydS7z7gIyRgWGPAnD0qgDV4cltsQ=',
    this.dailyTime = '09:30',
    Set<int> history = const {},
    this.session1Date,
  }) : historyIndices = {...history};

  final String code;
  String pinHash;
  String? dailyTime;
  String? session1Date;
  String status = 'enrolled';

  /// Başka bir telefondan gelmiş, sunucuda kayıtlı oturum sıraları.
  final Set<int> historyIndices;

  bool online = true;
  final Map<String, Map<String, Object?>> sessions = {};
  final Set<String> revokedTokens = {};
  final Set<String> tokens = {};
  int? forceStatus;
  String? forceCode;

  /// Sunucu yerine önündeki vekil sunucudan gelmiş gibi HTML gövdeli yanıt.
  bool forceHtml = false;

  /// Doluysa sunucu bu tamamlanana kadar yanıt vermez.
  Completer<void>? hold;
  DateTime Function() now = () => DateTime.now().toUtc();
  final List<http.Request> requests = [];

  int _tokenSeq = 0;

  MockClient get client => MockClient(_handle);

  Set<int> get completedIndices => {
    ...historyIndices,
    ...sessions.values.map((s) => s['session_index']! as int),
  };

  http.Response _json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  http.Response _error(int status, String code) => _json(status, {
    'detail': {'code': code},
  });

  Map<String, Object?> _state() => {
    'participant_settings': {
      'status': status,
      'daily_time': dailyTime,
      'researcher_pin_hash': pinHash,
      'session1_date': session1Date,
    },
    'completed_session_indices': completedIndices.toList()..sort(),
    'server_time': now().toIso8601String(),
  };

  Future<http.Response> _handle(http.Request req) async {
    if (!online) throw http.ClientException('offline', req.url);
    requests.add(req);
    if (hold != null) await hold!.future;
    if (!RegExp(r'^\d+\.\d+\.\d+(\+\S+)?$')
        .hasMatch(req.headers['X-App-Version'] ?? '')) {
      return _error(426, 'update_required');
    }
    if (forceStatus != null && forceHtml) {
      return http.Response('<html>hata</html>', forceStatus!);
    }
    if (forceStatus != null) {
      if (forceStatus == 422) {
        return _json(422, {
          'detail': [
            {
              'type': 'missing',
              'loc': ['body', 'x'],
              'msg': 'Field required',
            },
          ],
        });
      }
      return _error(forceStatus!, forceCode ?? 'forced');
    }
    final path = req.url.path;
    if (req.method == 'POST' && path.endsWith('/enroll')) return _enroll(req);
    final auth = req.headers['Authorization'] ?? '';
    final token = auth.startsWith('Bearer ') ? auth.substring(7) : '';
    if (revokedTokens.contains(token)) return _error(401, 'device_revoked');
    if (!tokens.contains(token)) return _error(401, 'invalid_token');
    if (req.method == 'GET' && path.endsWith('/me')) {
      return _json(200, _state());
    }
    if (req.method == 'POST' && path.endsWith('/sessions')) return _upload(req);
    return _error(404, 'not_found');
  }

  http.Response _enroll(http.Request req) {
    final body = jsonDecode(req.body) as Map<String, Object?>;
    if (body['code'] != code) return _error(404, 'invalid_code');
    if (status == 'withdrawn') return _error(403, 'participant_withdrawn');
    if (tokens.difference(revokedTokens).isNotEmpty) {
      return _error(409, 'device_already_enrolled');
    }
    final token = 'tok-${++_tokenSeq}';
    tokens.add(token);
    return _json(200, {..._state(), 'device_token': token});
  }

  static const _required = [
    'id',
    'session_index',
    'local_date',
    'started_at',
    'tz_offset_minutes',
    'completed',
    'stimulus_version',
    'app_version',
    'task_runs',
  ];

  http.Response _upload(http.Request req) {
    final body = jsonDecode(req.body) as Map<String, Object?>;
    if (_required.any((k) => !body.containsKey(k) || body[k] == null)) {
      return _json(422, {
        'detail': [
          {
            'type': 'missing',
            'loc': ['body'],
            'msg': 'Field required',
          },
        ],
      });
    }
    if (status == 'withdrawn') return _error(403, 'participant_withdrawn');
    final id = body['id']! as String;
    final index = body['session_index']! as int;
    final clash =
        sessions.entries.any(
          (e) => e.key != id && e.value['session_index'] == index,
        ) ||
        (historyIndices.contains(index) && !sessions.containsKey(id));
    if (clash) return _error(409, 'session_index_conflict');
    sessions[id] = body;
    if (index >= 1 && status == 'enrolled') status = 'active';
    if (index == 1) session1Date ??= body['local_date'] as String?;
    if (index == 15) status = 'completed';
    final trials = (body['task_runs']! as List).fold<int>(
      0,
      (n, r) => n + ((r as Map)['trials'] as List).length,
    );
    return _json(200, {'session_id': id, 'trial_count': trials});
  }
}
