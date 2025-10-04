const sncftRed = Color(0xFFE30613);
const sncftBlue = Color(0xFF0072CE);


class AppConfig {
  static const backendBase = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'http://localhost:4000',
  );
  static const wsUrl = '$backendBase/realtime';
}
