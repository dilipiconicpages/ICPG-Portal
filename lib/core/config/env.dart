class Env {
  const Env._();

  static const String host = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'https://demoapi.iconicpages.com',
  );

  static const String apiBaseUrl = '$host/api/v1';

  static const String appName = 'ICPG Portal';
  static const String appVersion = '1.0.0';

  static String resolveUrl(String? path) {
    if (path == null || path.trim().isEmpty) return '';
    final trimmed = path.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      return '$host$trimmed';
    }
    return '$host/$trimmed';
  }
}
