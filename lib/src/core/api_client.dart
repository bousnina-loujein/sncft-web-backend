// lib/src/core/api_client.dart
import 'dart:convert';
import 'package:http/http.dart' as http;

import 'env.dart';

class ApiClient {
  ApiClient._();
  static final ApiClient I = ApiClient._();

  String? _token;

  /// Set or clear the bearer token.
  set token(String? value) => _token = value;

  String get _base => Env.apiBase; // e.g. http://localhost:4000/api

  Map<String, String> _headers({bool jsonContent = true}) {
    final h = <String, String>{};
    if (jsonContent) h['Content-Type'] = 'application/json';
    if (_token != null && _token!.isNotEmpty) {
      h['Authorization'] = 'Bearer $_token';
    }
    return h;
  }

  bool _ok(int status) => status >= 200 && status < 300;

  Future<http.Response> get(String pathOrUrl,
      {Map<String, String>? query}) async {
    final uri = pathOrUrl.startsWith('http')
        ? Uri.parse(pathOrUrl)
        : Uri.parse('$_base$pathOrUrl').replace(queryParameters: query);

    if (Env.debug) print('[ApiClient] GET $uri');

    final res = await http.get(uri, headers: _headers(jsonContent: false));

    if (Env.debug) {
      final preview = res.body.length > 240
          ? '${res.body.substring(0, 240)}…'
          : res.body;
      print('[ApiClient] <-- ${res.statusCode} $preview');
    }

    return res;
  }

  Future<http.Response> post(String pathOrUrl, {Object? body}) async {
    final uri = pathOrUrl.startsWith('http')
        ? Uri.parse(pathOrUrl)
        : Uri.parse('$_base$pathOrUrl');

    if (Env.debug) {
      print('[ApiClient] POST $uri');
      print(body is String ? body : jsonEncode(body));
    }

    final res = await http.post(
      uri,
      headers: _headers(),
      body: body is String ? body : jsonEncode(body ?? const {}),
    );

    if (Env.debug) print('[ApiClient] <-- ${res.statusCode}\n${res.body}');
    return res;
  }

  /// Helper that throws only for non-2xx.
  void ensureOk(http.Response res, {String? op}) {
    if (!_ok(res.statusCode)) {
      throw Exception('${op ?? 'Request'} failed '
          '(${res.statusCode}): ${res.body}');
    }
  }
}
