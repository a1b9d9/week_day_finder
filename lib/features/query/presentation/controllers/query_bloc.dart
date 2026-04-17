import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:weekday_finder/core/errors/failure_messages.dart';
import 'package:weekday_finder/features/query/domain/usecases/get_query_result.dart';
import 'package:weekday_finder/features/query/presentation/controllers/query_event.dart';
import 'package:weekday_finder/features/query/presentation/controllers/query_state.dart';

class QueryBloc extends Bloc<QueryEvent, QueryState> {
  final GetQueryResult getQueryResult;

  QueryBloc({required this.getQueryResult}) : super(const QueryInitial()) {
    on<QuerySubmitted>(_onQuerySubmitted);
    on<QueryReset>(_onQueryReset);
  }

  Future<void> _onQuerySubmitted(
    QuerySubmitted event,
    Emitter<QueryState> emit,
  ) async {
    emit(const QueryLoading());

    final result = await getQueryResult(
      QueryParams(
        dayOfMonth: event.dayOfMonth,
        dayOfWeek: event.dayOfWeek,
        yearStart: event.yearStart,
        yearEnd: event.yearEnd,
      ),
    );

    result.fold(
      (failure) => emit(QueryError(message: mapFailureToMessage(failure))),
      (entity) {
        if (entity.resultCount == 0) {
          emit(const QueryEmpty());
        } else {
          emit(QueryLoaded(result: entity));
        }
      },
    );
  }

  void _onQueryReset(QueryReset event, Emitter<QueryState> emit) {
    emit(const QueryInitial());
  }
}
