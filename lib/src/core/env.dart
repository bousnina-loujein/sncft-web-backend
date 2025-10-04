/// Central place for environment flags used by the app.
class Env {
  /// Base URL of your NestJS API (with the `/api` prefix).
  static const String apiBase = 'http://localhost:4000/api'; // ✅ includes /api

  /// Turn verbose logging on/off.
  static const bool debug = true;
}
