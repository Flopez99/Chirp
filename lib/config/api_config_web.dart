import 'dart:html' as html;

class ApiConfigImpl {
  // Use dart-define override if provided; otherwise decide based on window.host
  static String get baseUrl {
    const override = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (override.isNotEmpty) return override;

    final host = html.window.location.host ?? '';
    if (host.contains('localhost') || host.contains('127.0.0.1')) {
      return 'http://127.0.0.1:5000';
    }

    // Default to hosted Render URL for production web hosting
    return 'https://chirp-backend-6dhr.onrender.com';
  }
}
