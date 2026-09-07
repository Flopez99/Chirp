class ApiConfigImpl {
  // Use dart-define override if provided; otherwise default to hosted backend.
  static String get baseUrl {
    const override = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (override.isNotEmpty) return override;

    // For non-web targets (mobile/desktop) default to hosted backend.
    return 'https://chirp-backend-6dhr.onrender.com';
  }
}
