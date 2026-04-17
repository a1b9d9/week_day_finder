import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:weekday_finder/core/errors/failures.dart';
import 'package:weekday_finder/core/usecase/usecase.dart';
import 'package:weekday_finder/features/query/domain/entities/query_entity.dart';
import 'package:weekday_finder/features/query/domain/repositories/query_repository.dart';

class GetQueryResult implements UseCase<QueryEntity, QueryParams> {
  final QueryRepository repository;

  const GetQueryResult({required this.repository});

  @override
  Future<Either<Failure, QueryEntity>> call(QueryParams params) {
    return repository.getQuery(
      dayOfMonth: params.dayOfMonth,
      dayOfWeek: params.dayOfWeek,
      yearStart: params.yearStart,
      yearEnd: params.yearEnd,
    );
  }
}

class QueryParams extends Equatable {
  final int dayOfMonth;
  final String dayOfWeek;
  final int yearStart;
  final int yearEnd;

  const QueryParams({
    required this.dayOfMonth,
    required this.dayOfWeek,
    required this.yearStart,
    required this.yearEnd,
  });

  @override
  List<Object?> get props => [dayOfMonth, dayOfWeek, yearStart, yearEnd];
}
