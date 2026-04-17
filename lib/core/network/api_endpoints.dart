class ApiEndpoints {
  const ApiEndpoints._();

  /// Fallback base URL used on first launch and when the user has not
  /// saved a custom server URL via the in-app settings dialog.
  static const String defaultBaseUrl = 'http://127.0.0.1:8000';
  static const String search = '/api/search/';
  static const String log = '/api/log/';
}
