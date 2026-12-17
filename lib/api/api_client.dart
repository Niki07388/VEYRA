import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.status, this.message);

  final int status;
  final String message;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({String? baseUrl}) : baseUrl = baseUrl ?? _defaultBaseUrl();

  void setBaseUrl(String value) {
    var v = value.trim();
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    if (v.isNotEmpty) baseUrl = v;
  }

  /// A phone opens the app from the laptop's network address, so the API must
  /// use that same address rather than `localhost`.
  static String _defaultBaseUrl() {
    const fromEnv = String.fromEnvironment('API_BASE');
    if (fromEnv.isNotEmpty) return fromEnv;
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.isNotEmpty) return '${Uri.base.scheme}://$host:8080';
    }
    return '';
  }

  String baseUrl;
  String? token;
  String? userId;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
        if (userId != null && userId!.isNotEmpty) 'X-User-Id': userId!,
      };

  Uri _uri(String path, Map<String, dynamic>? query) {
    if (baseUrl.trim().isEmpty) {
      throw ApiException(
        0,
        'Server address is not set. Tap the DNS button at the top left and enter the server address.',
      );
    }
    final uri = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(
      queryParameters: query.map((key, value) => MapEntry(key, '$value')),
    );
  }

  /// True when the gateway answers on the current [baseUrl].
  Future<bool> reachable({Duration timeout = const Duration(seconds: 3)}) async {
    if (baseUrl.trim().isEmpty) return false;
    try {
      await http.get(Uri.parse('$baseUrl/posts/videos')).timeout(timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<dynamic> get(String path, [Map<String, dynamic>? query]) async {
    final response = await http
        .get(_uri(path, query), headers: _headers)
        .timeout(const Duration(seconds: 15));
    return _decode(response);
  }

  Future<dynamic> post(String path, [Object? body, Map<String, dynamic>? query]) async {
    final response = await http
        .post(_uri(path, query), headers: _headers, body: body == null ? null : jsonEncode(body))
        .timeout(const Duration(seconds: 15));
    return _decode(response);
  }

  Future<dynamic> put(String path, [Object? body]) async {
    final response = await http
        .put(_uri(path, null), headers: _headers, body: body == null ? null : jsonEncode(body))
        .timeout(const Duration(seconds: 15));
    return _decode(response);
  }

  Future<dynamic> delete(String path) async {
    final response = await http
        .delete(_uri(path, null), headers: _headers)
        .timeout(const Duration(seconds: 15));
    return _decode(response);
  }

  dynamic _decode(http.Response response) {
    final text = response.body.trim();
    dynamic data;
    if (text.isNotEmpty) {
      try {
        data = jsonDecode(text);
      } catch (_) {
        data = text;
      }
    }
    if (response.statusCode >= 400) {
      String message = 'Request failed (${response.statusCode}).';
      if (data is Map) {
        final raw = data['message'] ?? data['error'] ?? data['detail'];
        if (raw != null && '$raw'.trim().isNotEmpty) message = '$raw'.trim();
      } else if (data is String && data.trim().isNotEmpty && data.length < 200) {
        message = data.trim();
      }
      throw ApiException(response.statusCode, message);
    }
    return data;
  }
}

/// Dates from the backend arrive as ISO strings.
String prettyDate(DateTime? value) {
  if (value == null) return '';
  final now = DateTime.now();
  final diff = now.difference(value);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return '${value.day}/${value.month}';
}
