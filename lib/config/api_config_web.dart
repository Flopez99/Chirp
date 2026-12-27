class ApiConfigImpl {
  static String get baseUrl {
    const override = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (override.isNotEmpty) return override;

    final host = Uri.base.host;
    if (host == 'localhost' || host == '127.0.0.1') {
      return 'http://127.0.0.1:5000';
    }

    // Default to hosted Render URL for production web hosting
    return 'https://chirp-backend-6dhr.onrender.com';
  }
}
