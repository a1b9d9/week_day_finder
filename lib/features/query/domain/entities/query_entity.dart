import 'package:equatable/equatable.dart';

/// Pure domain entity representing a calendar query and its results.
/// Contains no JSON, no DB, no framework logic — only business data.
class QueryEntity extends Equatable {
  final int dayOfMonth;
  final String dayOfWeek;
  final int yearStart;
  final int yearEnd;
  final List<Map<String, dynamic>> matches;
  final int resultCount;
  final String source;

  const QueryEntity({
    required this.dayOfMonth,
    required this.dayOfWeek,
    required this.yearStart,
    required this.yearEnd,
    required this.matches,
    required this.resultCount,
    required this.source,
  });

  @override
  List<Object?> get props => [
        dayOfMonth,
        dayOfWeek,
        yearStart,
        yearEnd,
        matches,
        resultCount,
        source,
      ];
}
