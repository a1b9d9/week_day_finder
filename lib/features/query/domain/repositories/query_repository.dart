import 'package:dartz/dartz.dart';
import 'package:weekday_finder/core/errors/failures.dart';
import 'package:weekday_finder/features/query/domain/entities/query_entity.dart';

/// Domain-layer contract. No data-layer imports allowed here.
abstract class QueryRepository {
  Future<Either<Failure, QueryEntity>> getQuery({
    required int dayOfMonth,
    required String dayOfWeek,
    required int yearStart,
    required int yearEnd,
  });
}
