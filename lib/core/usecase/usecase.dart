import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:weekday_finder/core/errors/failures.dart';

/// Base contract for all use cases in the application.
/// [T] is the success return type, [Params] is the input parameter type.
abstract class UseCase<T, Params> {
  Future<Either<Failure, T>> call(Params params);
}

/// Use when a use case requires no parameters.
class NoParams extends Equatable {
  @override
  List<Object?> get props => [];
}
