// lib/src/services/api.dart
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../env.dart';

/// Flexible API helper that works with BOTH backends:
/// - Node-RED flow exposing HTTP endpoints under /api (e.g. http://localhost:1880/api/latest)
/// - NestJS exposing /api/trains/* and /api/latest (e.g. http://localhost:4000/api)
///
/// How it decides the final URL:
/// - If Env.apiBase already ends with `/api`, we append just the endpoint path (e.g. `latest`, `trains/latest`).
/// - If Env.apiBase has no `/api`, we insert `/api/` automatically.
///
/// Examples:
///   Env.apiBase = http://localhost:1880        -> /api/latest
///   Env.apiBase = http://localhost:1880/api    -> /latest
///   Env.apiBase = http://localhost:4000/api    -> /latest, /trains/latest, ...
class Api {
  Api._();
  static final Api I = Api._();

  String get base => Env.apiBase;

  // ---- URL helpers ---------------------------------------------------------

  /// true if base path already ends with 'api' (e.g. http://host:port/api)
  bool get _baseHasApi {
    try {
      final u = Uri.parse(base);
      final segs = u.pathSegments;
      return segs.isNotEmpty && segs.last.toLowerCase() == 'api';
    } catch (_) {
      return base.trimRight('/').toLowerCase().endsWith('/api');
    }
  }

  /// Join a path to the base, preserving query and avoiding double slashes.
  String _joinToBase(String relativePath) {
    final clean = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    if (_baseHasApi) {
      // base already ends with /api
      return _join(base, clean);
    }
    // base does NOT have /api -> insert it
    return _join(base, 'api/$clean');
  }

  /// Pure path join that respects existing query strings in [right].
  String _join(String left, String right) {
    final l = left.endsWith('/') ? left.substring(0, left.length - 1) : left;
    if (right.isEmpty) return l;
    if (right.startsWith('/')) return '$l$right';
    return '$l/$right';
  }

  Uri _uri(String pathOrFull) => Uri.parse(pathOrFull);

  // ---- Node-RED "latest" (also works with Nest alias /latest) --------------

  /// Latest endpoint (Node-RED: /api/latest, Nest alias: /api/latest).
  /// If [trainId] is provided, appends ?trainId=...
  String latestUrl({String? trainId}) {
    final p = 'latest';
    if (trainId == null || trainId.isEmpty) {
      return _joinToBase(p);
    }
    final baseUrl = _joinToBase(p);
    final sep = baseUrl.contains('?') ? '&' : '?';
    return '$baseUrl${sep}trainId=$trainId';
  }

  /// Fetch latest as a single object when the backend returns an object.
  /// If the backend returns a list, we pick the first item.
  Future<Map<String, dynamic>?> latest({String? trainId, Duration timeout = const Duration(seconds: 15)}) async {
    final url = latestUrl(trainId: trainId);
    final res = await http.get(_uri(url)).timeout(timeout);
    if (res.statusCode != 200 || res.body.isEmpty) return null;

    final data = json.decode(res.body);
    if (data is Map<String, dynamic>) return data;
    if (data is List && data.isNotEmpty && data.first is Map<String, dynamic>) {
      return (data.first as Map<String, dynamic>);
    }
    return null;
  }

  /// Fetch latest as a list (works best with NestJS `/api/trains/latest`).
  Future<List<Map<String, dynamic>>> latestList({int limit = 200, Duration timeout = const Duration(seconds: 15)}) async {
    // Prefer the canonical Nest endpoint if available:
    // /api/trains/latest?limit=...
    final url = latestNestUrl(limit: limit);
    final res = await http.get(_uri(url)).timeout(timeout);

    if (res.statusCode == 200 && res.body.isNotEmpty) {
      final data = json.decode(res.body);
      if (data is List) {
        return data.whereType<Map<String, dynamic>>().toList();
      }
    }

    // Fallback to /api/latest (Node-RED alias/Nest alias) which might be a single object
    final fallback = await latest();
    if (fallback != null) return [fallback];
    return const [];
  }

  // ---- NestJS canonical endpoints -----------------------------------------

  /// /api/trains/latest?limit=...
  String latestNestUrl({int limit = 200}) => _joinToBase('trains/latest?limit=$limit');

  /// /api/trains/:id
  String trainUrl(String id) => _joinToBase('trains/$id');

  /// /api/trains/:id/history?limit=...
  String positionsUrl(String trainId, {int limit = 200}) =>
      _joinToBase('trains/$trainId/history?limit=$limit');

  // Optional convenience fetchers:

  Future<Map<String, dynamic>?> train(String id, {Duration timeout = const Duration(seconds: 15)}) async {
    final res = await http.get(_uri(trainUrl(id))).timeout(timeout);
    if (res.statusCode != 200 || res.body.isEmpty) return null;
    final data = json.decode(res.body);
    return (data is Map<String, dynamic>) ? data : null;
  }

  Future<List<Map<String, dynamic>>> positions(String trainId, {int limit = 200, Duration timeout = const Duration(seconds: 15)}) async {
    final res = await http.get(_uri(positionsUrl(trainId, limit: limit))).timeout(timeout);
    if (res.statusCode != 200 || res.body.isEmpty) return const [];
    final data = json.decode(res.body);
    return (data is List) ? data.whereType<Map<String, dynamic>>().toList() : const [];
  }
}
