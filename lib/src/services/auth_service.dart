// lib/src/services/auth_service.dart
import 'dart:convert';
import 'package:get_storage/get_storage.dart';

import '../core/api_client.dart';
import '../core/env.dart';

class AuthService {
  AuthService._();
  static final AuthService I = AuthService._();

  final _box = GetStorage();

  bool get isLoggedIn => (_box.read<String>('jwt') ?? '').isNotEmpty;

  /// Reads the stored token at app start and primes the ApiClient.
  void hydrate() {
    final t = _box.read<String>('jwt');
    if (t != null && t.isNotEmpty) {
      ApiClient.I.token = t;
    }
  }

  Future<String> login({required String email, required String password}) async {
    final res = await ApiClient.I.post('/auth/login', body: {
      'email': email,
      'password': password,
    });

    // ✅ Accept any 2xx (Nest may return 201 Created)
    ApiClient.I.ensureOk(res, op: 'Login');

    final Map<String, dynamic> json = jsonDecode(res.body);
    final token = (json['access_token'] ?? '').toString();
    if (token.isEmpty) {
      throw Exception('Login response missing access_token');
    }

    _box.write('jwt', token);
    ApiClient.I.token = token;
    if (Env.debug) print('[AuthService] Logged in, token stored.');
    return token;
  }

  void logout() {
    _box.remove('jwt');
    ApiClient.I.token = null;
  }
}
