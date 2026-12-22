import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hatirla/core/local_date.dart';
import 'package:hatirla/data/token_store.dart';
import 'package:hatirla/net/api_client.dart';
import 'package:hatirla/protocol/protocol.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const info = DeviceInfoPayload(
  platform: 'android',
  osVersion: '14',
  model: 'Pixel 7',
  appVersion: '0.1.0+1',
);

ApiClient client(http.Client c, {TokenStore? tokens}) => ApiClient(
  baseUrl: Uri.parse('https://example.test/api/v1'),
  client: c,
  appVersion: '0.1.0+1',
  tokens: tokens ?? MemoryTokenStore('tok'),
);

http.Response json(int status, Object body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('enroll sends code and device info with version header', () async {
    late http.Request seen;
    final tokens = MemoryTokenStore();
    final api = client(
      MockClient((req) async {
        seen = req;
        return json(200, {
          'device_token': 'tok',
          'participant_settings': {
            'status': 'active',
            'daily_time': '09:30',
            'researcher_pin_hash': 'pbkdf2_sha256\$1\$a\$b',
            'session1_date': '2027-01-06',
          },
          'completed_session_indices': [0, 1],
          'server_time': '2027-01-07T08:00:00Z',
        });
      }),
      tokens: tokens,
    );
    final r = await api.enroll('K7M4QX', info);
    expect(await tokens.read(), isNull); // anahtarı saklamak çağıranın işi
    expect(seen.url.path, '/api/v1/enroll');
    expect(seen.method, 'POST');
    expect(seen.headers['X-App-Version'], '0.1.0+1');
    expect(seen.headers.containsKey('Authorization'), isFalse);
    final body = jsonDecode(seen.body) as Map;
    expect(body['code'], 'K7M4QX');
    expect(body['device_info'], {
      'platform': 'android',
      'os_version': '14',
      'model': 'Pixel 7',
      'app_version': '0.1.0+1',
    });
    expect(r.deviceToken, 'tok');
    expect(r.state.pinHash, 'pbkdf2_sha256\$1\$a\$b');
    expect(r.state.completed, {0, 1});
    expect(r.state.status, ParticipantStatus.active);
    expect(r.state.session1Date, LocalDate(2027, 1, 6));
    expect(r.state.serverTime, DateTime.utc(2027, 1, 7, 8));
  });

  test('me and upload send bearer token', () async {
    final seen = <http.Request>[];
    final tokens = MemoryTokenStore();
    await tokens.write('tok');
    final api = client(
      MockClient((req) async {
        seen.add(req);
        if (req.url.path.endsWith('/me')) {
          return json(200, {
            'participant_settings': {
              'status': 'enrolled',
              'daily_time': null,
              'researcher_pin_hash': 'h',
              'session1_date': null,
            },
            'completed_session_indices': [],
            'server_time': '2027-01-07T08:00:00Z',
          });
        }
        return json(200, {'session_id': 'x', 'trial_count': 7});
      }),
      tokens: tokens,
    );
    final me = await api.me();
    expect((me.dailyTime, me.session1Date), (null, null));
    expect(me.completed, isEmpty);
    expect(await api.uploadSession({'id': 'x'}), 7);
    expect(
      seen.map((r) => r.headers['Authorization']),
      everyElement('Bearer tok'),
    );
    expect(seen.last.url.path, '/api/v1/sessions');
  });

  test('error detail code is surfaced', () async {
    final api = client(
      MockClient(
        (_) async => json(409, {
          'detail': {'code': 'device_already_enrolled'},
        }),
      ),
    );
    await expectLater(
      api.enroll('K7M4QX', info),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 409)
            .having((e) => e.code, 'code', 'device_already_enrolled'),
      ),
    );
  });

  test('422 list detail becomes validation_error', () async {
    final api = client(
      MockClient(
        (_) async => json(422, {
          'detail': [
            {'type': 'missing'},
          ],
        }),
      ),
    );
    await expectLater(
      api.uploadSession({}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 422)
            .having((e) => e.code, 'code', 'validation_error'),
      ),
    );
  });

  test('unreadable error body falls back to http_<status>', () async {
    final api = client(
      MockClient((_) async => http.Response('<html>bad gateway</html>', 502)),
    );
    await expectLater(
      api.me(),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 502)
            .having((e) => e.code, 'code', 'http_502'),
      ),
    );
  });

  test('missing token fails without a request', () async {
    var calls = 0;
    final api = client(
      MockClient((_) async {
        calls++;
        return json(200, {});
      }),
      tokens: MemoryTokenStore(),
    );
    await expectLater(
      api.me(),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'invalid_token'),
      ),
    );
    expect(calls, 0);
  });

  test('network failure becomes network code', () async {
    final api = client(
      MockClient((req) async => throw http.ClientException('down', req.url)),
    );
    await expectLater(
      api.me(),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', isNull)
            .having((e) => e.code, 'code', 'network'),
      ),
    );
  });

  test('timeout becomes network code', () async {
    final api = ApiClient(
      baseUrl: Uri.parse('https://example.test/api/v1'),
      client: MockClient(
        (_) => Future.delayed(const Duration(seconds: 5), () => json(200, {})),
      ),
      appVersion: '0.1.0+1',
      tokens: MemoryTokenStore('tok'),
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(
      api.me(),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'network')),
    );
  });

  /// [delay] sonra cevap veren sunucuyla [call]'ı sahte zamanda çalıştırır.
  Object? runAfter(
    Duration delay,
    Future<Object?> Function(ApiClient api) call, {
    Object body = const {'trial_count': 3},
  }) {
    Object? outcome;
    fakeAsync((async) {
      final api = client(
        MockClient((_) => Future.delayed(delay, () => json(200, body))),
      );
      call(api).then((v) => outcome = v, onError: (Object e) => outcome = e);
      async.elapse(const Duration(seconds: 120));
    });
    return outcome;
  }

  test('upload waits up to 60 seconds', () {
    expect(
      runAfter(const Duration(seconds: 30), (a) => a.uploadSession({})),
      3,
    );
  });

  test('upload times out after 60 seconds', () {
    expect(
      runAfter(const Duration(seconds: 61), (a) => a.uploadSession({})),
      isA<ApiException>().having((e) => e.code, 'code', 'network'),
    );
  });

  test('me still times out after 20 seconds', () {
    expect(
      runAfter(const Duration(seconds: 21), (a) => a.me()),
      isA<ApiException>().having((e) => e.code, 'code', 'network'),
    );
  });

  test('http base rejected outside debug localhost', () {
    expect(
      () => checkedApiBase('http://example.org/api/v1', debug: true),
      throwsArgumentError,
    );
    expect(
      checkedApiBase('http://10.0.2.2:8000/api/v1', debug: true).host,
      '10.0.2.2',
    );
    expect(
      () => checkedApiBase('http://10.0.2.2:8000/api/v1', debug: false),
      throwsArgumentError,
    );
    expect(
      checkedApiBase('https://hatirla.example/api/v1', debug: false).scheme,
      'https',
    );
  });

  test('default api base is https', () {
    expect(checkedApiBase(apiBase, debug: false).scheme, 'https');
  });
}
