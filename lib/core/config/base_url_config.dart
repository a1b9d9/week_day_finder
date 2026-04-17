import 'package:shared_preferences/shared_preferences.dart';
import 'package:weekday_finder/core/network/api_endpoints.dart';

/// Persistent configuration for the API base URL.
///
/// Kept in `core/config` because it is a cross-cutting app setting
/// (not a domain feature). A single concern — load and save one URL —
/// so a full clean-architecture feature stack would be overkill.
abstract class BaseUrlConfig {
  /// Returns the saved base URL, or [ApiEndpoints.defaultBaseUrl] if none.
  Future<String> load();

  /// Persists [url] as the new base URL.
  Future<void> save(String url);
}

class BaseUrlConfigImpl implements BaseUrlConfig {
  static const _storageKey = 'base_url';

  final SharedPreferences prefs;

  const BaseUrlConfigImpl({required this.prefs});

  @override
  Future<String> load() async {
    return prefs.getString(_storageKey) ?? ApiEndpoints.defaultBaseUrl;
  }

  @override
  Future<void> save(String url) async {
    await prefs.setString(_storageKey, url);
  }
}
