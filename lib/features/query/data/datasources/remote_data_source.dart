import 'package:dio/dio.dart';
import 'package:weekday_finder/core/errors/exceptions.dart';
import 'package:weekday_finder/core/network/api_endpoints.dart';
import 'package:weekday_finder/features/query/data/models/query_model.dart';

abstract class RemoteDataSource {
  /// Calls GET /api/search with the provided query parameters.
  /// Throws [ServerException] on any non-success response or Dio error.
  Future<QueryModel> search({
    required int dayOfMonth,
    required String dayOfWeek,
    required int yearStart,
    required int yearEnd,
  });

  /// Sends POST /api/log/ as a fire-and-forget background call.
  /// Body matches backend serializer (snake_case, `results` not `matches`).
  /// Failures are silently swallowed — callers should never await this
  /// in the critical path.
  Future<void> log({
    required int dayOfMonth,
    required String dayOfWeek,
    required int yearStart,
    required int yearEnd,
    required List<Map<String, dynamic>> results,
    required int resultCount,
    required String source,
    String? platform,
  });
}

class RemoteDataSourceImpl implements RemoteDataSource {
  final Dio dio;

  const RemoteDataSourceImpl({required this.dio});

  @override
  Future<QueryModel> search({
    required int dayOfMonth,
    required String dayOfWeek,
    required int yearStart,
    required int yearEnd,
  }) async {
    try {
      final response = await dio.get(
        ApiEndpoints.search,
        queryParameters: {
          'day_of_month': dayOfMonth,
          'day_of_week': dayOfWeek,
          'year_start': yearStart,
          'year_end': yearEnd,
        },
      );

      if (response.statusCode == 200 && response.data != null) {
        return QueryModel.fromJson(
          Map<String, dynamic>.from(response.data as Map),
        );
      }

      throw ServerException(
        message: 'Unexpected status code: ${response.statusCode}',
      );
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  @override
  Future<void> log({
    required int dayOfMonth,
    required String dayOfWeek,
    required int yearStart,
    required int yearEnd,
    required List<Map<String, dynamic>> results,
    required int resultCount,
    required String source,
    String? platform,
  }) async {
    try {
      await dio.post(
        ApiEndpoints.log,
        data: <String, dynamic>{
          'day_of_month': dayOfMonth,
          'day_of_week': dayOfWeek,
          'year_start': yearStart,
          'year_end': yearEnd,
          'results': results,
          'result_count': resultCount,
          'source': source,
          ...?platform != null ? {'platform': platform} : null,
        },
      );
    } catch (_) {
      // Fire-and-forget: silently ignore all failures.
    }
  }

  ServerException _mapDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ServerException(message: 'Request timed out');
      case DioExceptionType.connectionError:
        return const ServerException(message: 'Connection error');
      case DioExceptionType.badResponse:
        final statusCode = e.response?.statusCode ?? 0;
        return ServerException(message: 'Server error ($statusCode)');
      default:
        return ServerException(
          message: e.message ?? 'Unknown server error',
        );
    }
  }
}
