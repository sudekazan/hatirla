import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/local_date.dart';
import '../data/token_store.dart';
import '../protocol/protocol.dart';

const String apiBase = String.fromEnvironment(
  'HATIRLA_API',
  defaultValue: 'https://hatirla.sudenurkazan.com.tr/api/v1',
);

const _debugHttpHosts = {'localhost', '127.0.0.1', '10.0.2.2'};

/// API adresini denetler: `http://` yalnızca hata ayıklamada ve yerel adreslerde.
Uri checkedApiBase(String raw, {required bool debug}) {
  final uri = Uri.parse(raw);
  if (uri.host.isEmpty) throw ArgumentError.value(raw, 'raw', 'Adres eksik');
  if (uri.scheme == 'https') return uri;
  if (uri.scheme == 'http' && debug && _debugHttpHosts.contains(uri.host)) {
    return uri;
  }
  throw ArgumentError.value(raw, 'raw', 'Yalnızca https kabul edilir');
}

class DeviceInfoPayload {
  const DeviceInfoPayload({
    required this.platform,
    required this.osVersion,
    required this.model,
    required this.appVersion,
    this.refreshRateHz,
  });

  final String platform;
  final String osVersion;
  final String model;
  final String appVersion;
  final double? refreshRateHz;

  Map<String, Object?> toJson() => {
    'platform': platform,
    'os_version': osVersion,
    'model': model,
    'app_version': appVersion,
    'refresh_rate_hz': ?refreshRateHz,
  };
}

/// `/enroll` ve `/me` cevabındaki katılımcı durumu.
class ServerState {
  const ServerState({
    required this.status,
    required this.dailyTime,
    required this.pinHash,
    required this.session1Date,
    required this.completed,
    required this.serverTime,
  });

  factory ServerState.fromJson(Map<String, Object?> j) {
    final p = j['participant_settings']! as Map<String, Object?>;
    final s1 = p['session1_date'] as String?;
    return ServerState(
      status: parseStatus(p['status']! as String),
      dailyTime: p['daily_time'] as String?,
      pinHash: p['researcher_pin_hash']! as String,
      session1Date: s1 == null ? null : LocalDate.parse(s1),
      completed: (j['completed_session_indices']! as List).cast<int>().toSet(),
      serverTime: DateTime.parse(j['server_time']! as String).toUtc(),
    );
  }

  final ParticipantStatus status;
  final String? dailyTime;
  final String pinHash;
  final LocalDate? session1Date;
  final Set<int> completed;
  final DateTime serverTime;
}

class EnrollResult {
  const EnrollResult(this.deviceToken, this.state);
  final String deviceToken;
  final ServerState state;
}

class ApiException implements Exception {
  const ApiException(this.status, this.code);

  /// HTTP durum kodu; ağ hatası ve zaman aşımında `null`.
  final int? status;
  final String code;

  @override
  String toString() => 'ApiException($status, $code)';
}

class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this._client,
    required this.appVersion,
    required this.tokens,
    this.timeout = const Duration(seconds: 20),
    this.uploadTimeout = const Duration(seconds: 60),
  });

  final Uri baseUrl;
  final String appVersion;
  final TokenStore tokens;
  final Duration timeout;

  /// Oturum gönderimi büyük olabilir (yüzlerce deneme), yavaş bağlantıda uzun sürer.
  final Duration uploadTimeout;
  final http.Client _client;

  Uri _url(String path) => baseUrl.replace(path: '${baseUrl.path}$path');

  Future<Map<String, String>> _headers({
    required bool auth,
    bool json = false,
  }) async {
    final h = <String, String>{
      'X-App-Version': appVersion,
      'Accept': 'application/json',
    };
    if (json) h['Content-Type'] = 'application/json; charset=utf-8';
    if (auth) {
      final token = await tokens.read();
      if (token == null) throw const ApiException(401, 'invalid_token');
      h['Authorization'] = 'Bearer $token';
    }
    return h;
  }

  Future<Map<String, Object?>> _send(
    Future<http.Response> Function() request, {
    Duration? timeout,
  }) async {
    final http.Response res;
    try {
      res = await request().timeout(timeout ?? this.timeout);
    } on TimeoutException {
      throw const ApiException(null, 'network');
    } on http.ClientException {
      throw const ApiException(null, 'network');
    } on IOException {
      throw const ApiException(null, 'network');
    }
    Object? body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      body = null;
    }
    if (res.statusCode >= 200 &&
        res.statusCode < 300 &&
        body is Map<String, Object?>) {
      return body;
    }
    throw ApiException(res.statusCode, _errorCode(res.statusCode, body));
  }

  String _errorCode(int status, Object? body) {
    if (body is Map) {
      final detail = body['detail'];
      if (detail is Map && detail['code'] is String) {
        return detail['code'] as String;
      }
      if (status == 422 && detail is List) return 'validation_error';
    }
    return 'http_$status';
  }

  Future<EnrollResult> enroll(String code, DeviceInfoPayload info) async {
    final headers = await _headers(auth: false, json: true);
    final j = await _send(
      () => _client.post(
        _url('/enroll'),
        headers: headers,
        body: jsonEncode({'code': code, 'device_info': info.toJson()}),
      ),
    );
    return EnrollResult(j['device_token']! as String, ServerState.fromJson(j));
  }

  Future<ServerState> me() async {
    final headers = await _headers(auth: true);
    return ServerState.fromJson(
      await _send(() => _client.get(_url('/me'), headers: headers)),
    );
  }

  /// Oturumu gönderir; sunucunun kaydettiği deneme sayısını döner.
  Future<int> uploadSession(Map<String, Object?> payload) async {
    final headers = await _headers(auth: true, json: true);
    final j = await _send(
      () => _client.post(
        _url('/sessions'),
        headers: headers,
        body: jsonEncode(payload),
      ),
      timeout: uploadTimeout,
    );
    return j['trial_count']! as int;
  }
}
