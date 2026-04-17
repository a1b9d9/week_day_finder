import 'package:dio/dio.dart';

/// Thin wrapper around a singleton [Dio] instance.
///
/// The base URL is supplied at construction time (usually the value
/// loaded from persistent config) and can be swapped at runtime via
/// [updateBaseUrl] without rebuilding the DI graph — in-flight requests
/// keep using the previous value, only new requests pick up the change.
class DioClient {
  late final Dio dio;

  DioClient({required String initialBaseUrl}) {
    dio = Dio(
      BaseOptions(
        baseUrl: initialBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        sendTimeout: const Duration(seconds: 10),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      LogInterceptor(
        requestBody: true,
        responseBody: true,
        error: true,
      ),
    );
  }

  /// Replaces the base URL used by the shared [Dio] instance.
  /// Callers are responsible for passing a validated, normalized URL.
  void updateBaseUrl(String url) {
    dio.options.baseUrl = url;
  }
}
