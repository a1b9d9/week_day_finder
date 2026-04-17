import 'package:equatable/equatable.dart';

abstract class QueryEvent extends Equatable {
  const QueryEvent();

  @override
  List<Object?> get props => [];
}

class QuerySubmitted extends QueryEvent {
  final int dayOfMonth;
  final String dayOfWeek;
  final int yearStart;
  final int yearEnd;

  const QuerySubmitted({
    required this.dayOfMonth,
    required this.dayOfWeek,
    required this.yearStart,
    required this.yearEnd,
  });

  @override
  List<Object?> get props => [dayOfMonth, dayOfWeek, yearStart, yearEnd];
}

class QueryReset extends QueryEvent {
  const QueryReset();
}
