import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Health backend service for Cloud Functions
/// Default base: us-central1-food-science-app-9c60f.cloudfunctions.net
class HealthBackendService {
  final String baseUrl;
  final http.Client _client;

  HealthBackendService([String? base, http.Client? client])
      : baseUrl = (base ?? 'https://us-central1-food-science-app-9c60f.cloudfunctions.net'),
        _client = client ?? http.Client();

  void dispose() => _client.close();

  // =========================
  //  Unified authenticated request
  // =========================
  Future<http.Response> _sendWithAuth(
    Future<http.Response> Function(String token) sender, {
    int retries = 2,
    Duration backoff = const Duration(milliseconds: 600),
  }) async {
    // Ensure Firebase is initialized
    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase not initialized. Call Firebase.initializeApp() first.');
    }

    final auth = FirebaseAuth.instance;
    var user = auth.currentUser;
    if (user == null) {
      throw StateError('No Firebase user. Please sign in first.');
    }

    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw StateError('Failed to obtain Firebase ID token.');
    }

    Future<http.Response> attemptSend(String t) => _wrapTimeout(sender(t));

    // First attempt
    http.Response resp;
    try {
      resp = await attemptSend(token);
    } on Exception catch (e) {
      if (_isOfflineError(e) && retries > 0) {
        await Future.delayed(backoff);
        return _retryLoop(token, attemptSend, retries, backoff);
      }
      rethrow;
    }

    // 401: refresh token and retry
    if (resp.statusCode == 401) {
      user = auth.currentUser;
      if (user == null) return resp;

      final newToken = await user.getIdToken(true);
      if (newToken == null || newToken.isEmpty) return resp;

      try {
        resp = await attemptSend(newToken);
      } on Exception catch (e) {
        if (_isOfflineError(e) && retries > 0) {
          await Future.delayed(backoff);
          return _retryLoop(newToken, attemptSend, retries, backoff);
        }
        return resp;
      }
    }

    // 5xx server errors: exponential backoff
    if (_isServerError(resp.statusCode) && retries > 0) {
      await Future.delayed(backoff);
      return _retryLoop(token, attemptSend, retries, backoff);
    }

    return resp;
  }

  Future<http.Response> _retryLoop(
    String token,
    Future<http.Response> Function(String t) attemptSend,
    int retries,
    Duration backoff,
  ) async {
    var delay = backoff;
    http.Response last = await attemptSend(token);
    for (int i = 0; i < retries; i++) {
      if (!_isServerError(last.statusCode)) return last;
      await Future.delayed(delay);
      delay *= 2;
      last = await attemptSend(token);
    }
    return last;
  }

  Future<http.Response> _wrapTimeout(Future<http.Response> f, {Duration timeout = const Duration(seconds: 20)}) {
    return f.timeout(timeout);
  }

  bool _isServerError(int code) => code >= 500 && code <= 599;

  bool _isOfflineError(Object e) =>
      e is SocketException ||
      e is TimeoutException ||
      (e is http.ClientException && e.message.toLowerCase().contains('failed host lookup'));

  Uri _buildUri(String path, [Map<String, String>? params]) {
    final uri = Uri.parse(baseUrl);
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: '${uri.path.replaceFirst(RegExp(r'/$'), '')}/$path',
      queryParameters: params,
    );
  }

  // =========================
  //  GET /healthList
  // =========================
  Future<List<BackendHealthItem>> getHealthList({
    required DateTime from,
    required DateTime to,
    required List<String> kinds,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final uri = _buildUri('healthList', {
      'from': from.millisecondsSinceEpoch.toString(),
      'to': to.millisecondsSinceEpoch.toString(),
      'kinds': kinds.join(','),
    });

    final resp = await _sendWithAuth(
      (token) => _client.get(uri, headers: {'Authorization': 'Bearer $token'}).timeout(timeout),
    );

    if (resp.statusCode == 200) {
      final body = resp.body.isEmpty ? '[]' : resp.body;
      final raw = json.decode(body);
      if (raw is List) {
        return raw.whereType<Map<String, dynamic>>().map(BackendHealthItem.fromJson).toList();
      }
      return [];
    } else {
      print('❌ GET /healthList ${resp.statusCode} ${resp.body}');
      return [];
    }
  }

  // =========================
  //  POST /healthIngest
  // =========================
  Future<bool> postHealthIngest(
    List<BackendHealthItem> items, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final uri = _buildUri('healthIngest');

    final resp = await _sendWithAuth(
      (token) => _client
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: json.encode(items.map((e) => e.toJson()).toList()),
          )
          .timeout(timeout),
    );

    final ok = resp.statusCode == 200;
    if (!ok) {
      print('❌ POST /healthIngest ${resp.statusCode} ${resp.body}');
    }
    return ok;
  }
}

/// =========================
///  Unified health data model
/// =========================
class BackendHealthItem {
  final String kind;
  final String date;
  final num? count;
  final num? value;

  BackendHealthItem({
    required this.kind,
    required this.date,
    this.count,
    this.value,
  });

  factory BackendHealthItem.fromJson(Map<String, dynamic> json) {
    return BackendHealthItem(
      kind: (json['kind'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      count: _toNum(json['count']),
      value: _toNum(json['value']),
    );
  }

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'date': date,
        if (count != null) 'count': count,
        if (value != null) 'value': value,
      };

  static num? _toNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v;
    return num.tryParse(v.toString());
  }
}
