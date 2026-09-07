// Conditional import: use web implementation when compiled for web, otherwise use IO implementation.
import 'api_config_io.dart'
    if (dart.library.html) 'api_config_web.dart'
    as impl;

class ApiConfig {
  static String get baseUrl => impl.ApiConfigImpl.baseUrl;

  static Uri uri(String path) {
    final base = baseUrl;
    final cleanBase =
        base.endsWith('/') ? base.substring(0, base.length - 1) : base;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$cleanBase$cleanPath');
  }
}
