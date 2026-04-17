import 'package:equatable/equatable.dart';
import 'package:weekday_finder/features/query/domain/entities/query_entity.dart';

abstract class QueryState extends Equatable {
  const QueryState();

  @override
  List<Object?> get props => [];
}

class QueryInitial extends QueryState {
  const QueryInitial();
}

class QueryLoading extends QueryState {
  const QueryLoading();
}

class QueryLoaded extends QueryState {
  final QueryEntity result;

  const QueryLoaded({required this.result});

  @override
  List<Object?> get props => [result];
}

class QueryEmpty extends QueryState {
  const QueryEmpty();
}

class QueryError extends QueryState {
  final String message;

  const QueryError({required this.message});

  @override
  List<Object?> get props => [message];
}
