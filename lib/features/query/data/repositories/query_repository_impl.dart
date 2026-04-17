import 'package:dartz/dartz.dart';
import 'package:weekday_finder/core/errors/exceptions.dart';
import 'package:weekday_finder/core/errors/failures.dart';
import 'package:weekday_finder/core/network/network_info.dart';
import 'package:weekday_finder/features/query/data/datasources/local_data_source.dart';
import 'package:weekday_finder/features/query/data/datasources/remote_data_source.dart';
import 'package:weekday_finder/features/query/domain/entities/query_entity.dart';
import 'package:weekday_finder/features/query/domain/repositories/query_repository.dart';

class QueryRepositoryImpl implements QueryRepository {
  final LocalDataSource localDataSource;
  final RemoteDataSource remoteDataSource;
  final NetworkInfo networkInfo;

  const QueryRepositoryImpl({
    required this.localDataSource,
    required this.remoteDataSource,
    required this.networkInfo,
  });

  @override
  Future<Either<Failure, QueryEntity>> getQuery({
    required int dayOfMonth,
    required String dayOfWeek,
    required int yearStart,
    required int yearEnd,
  }) async {
    final queryKey = _buildQueryKey(dayOfWeek, dayOfMonth, yearStart, yearEnd);

    // Step 1: Check local cache
    try {
      final cached = await localDataSource.getQuery(queryKey);
      if (cached != null) {
        // Fire-and-forget background log — never awaited
        remoteDataSource.log(
          dayOfMonth: cached.dayOfMonth,
          dayOfWeek: cached.dayOfWeek,
          yearStart: cached.yearStart,
          yearEnd: cached.yearEnd,
          results: cached.matches,
          resultCount: cached.resultCount,
          source: 'mobile_cache',
          platform: 'mobile',
        );
        return Right(cached);
      }
    } on CacheException {
      // Cache read failed; fall through to remote.
    }

    // Step 2: No cache hit — check connectivity then call remote
    final isConnected = await networkInfo.isConnected;
    if (!isConnected) {
      return const Left(
        NetworkFailure(message: 'No internet connection'),
      );
    }

    try {
      final remoteResult = await remoteDataSource.search(
        dayOfMonth: dayOfMonth,
        dayOfWeek: dayOfWeek,
        yearStart: yearStart,
        yearEnd: yearEnd,
      );

      // Persist to local cache for future lookups
      try {
        await localDataSource.saveQuery(queryKey, remoteResult);
      } on CacheException {
        // Cache write failure is non-critical; we still return data.
      }

      return Right(remoteResult);
    } on ServerException catch (e) {
      return Left(ServerFailure(message: e.message));
    } catch (e) {
      return Left(UnknownFailure(message: e.toString()));
    }
  }

  /// Normalized query key: {day_of_week_lowercase}|{day_of_month}|{year_start}|{year_end}
  String _buildQueryKey(
    String dayOfWeek,
    int dayOfMonth,
    int yearStart,
    int yearEnd,
  ) {
    return '${dayOfWeek.toLowerCase()}|$dayOfMonth|$yearStart|$yearEnd';
  }
}
