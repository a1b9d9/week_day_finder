import 'dart:convert';
import 'package:weekday_finder/features/query/domain/entities/query_entity.dart';

/// Data-layer model that handles JSON serialization for both
/// the remote API and local SQLite cache.
class QueryModel extends QueryEntity {
  const QueryModel({
    required super.dayOfMonth,
    required super.dayOfWeek,
    required super.yearStart,
    required super.yearEnd,
    required super.matches,
    required super.resultCount,
    required super.source,
  });

  /// Deserialize from the API response shape:
  /// ```json
  /// {
  ///   "query": { "day_of_month": 5, "day_of_week": "Sunday", ... },
  ///   "matches": [ { "year": 2020, "month": 1, "label": "Jan-2020" }, ... ],
  ///   "result_count": 12,
  ///   "source": "computed"
  /// }
  /// ```
  /// Also handles flat SQLite rows where query fields sit at the top level.
  factory QueryModel.fromJson(Map<String, dynamic> json) {
    final rawMatches = json['matches'];
    final List<Map<String, dynamic>> parsedMatches;

    if (rawMatches is String) {
      parsedMatches = (jsonDecode(rawMatches) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } else if (rawMatches is List) {
      parsedMatches =
          rawMatches.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } else {
      parsedMatches = [];
    }

    // API nests input params under "query"; SQLite rows are flat.
    final query = json['query'] as Map<String, dynamic>? ?? json;

    return QueryModel(
      dayOfMonth: query['day_of_month'] as int,
      dayOfWeek: query['day_of_week'] as String,
      yearStart: query['year_start'] as int,
      yearEnd: query['year_end'] as int,
      matches: parsedMatches,
      resultCount: json['result_count'] as int,
      source: json['source'] as String,
    );
  }

  /// Serialize to a JSON-compatible map.
  /// [encodeMatchesAsString] — true when preparing for SQLite (stores
  /// the matches list as a JSON-encoded string column).
  Map<String, dynamic> toJson({bool encodeMatchesAsString = false}) {
    return {
      'day_of_month': dayOfMonth,
      'day_of_week': dayOfWeek,
      'year_start': yearStart,
      'year_end': yearEnd,
      'matches': encodeMatchesAsString ? jsonEncode(matches) : matches,
      'result_count': resultCount,
      'source': source,
    };
  }

  /// Create a model from a pure domain entity.
  factory QueryModel.fromEntity(QueryEntity entity) {
    return QueryModel(
      dayOfMonth: entity.dayOfMonth,
      dayOfWeek: entity.dayOfWeek,
      yearStart: entity.yearStart,
      yearEnd: entity.yearEnd,
      matches: entity.matches,
      resultCount: entity.resultCount,
      source: entity.source,
    );
  }

  /// Return a copy with the source field overridden.
  QueryModel copyWithSource(String newSource) {
    return QueryModel(
      dayOfMonth: dayOfMonth,
      dayOfWeek: dayOfWeek,
      yearStart: yearStart,
      yearEnd: yearEnd,
      matches: matches,
      resultCount: resultCount,
      source: newSource,
    );
  }
}
