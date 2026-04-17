import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:weekday_finder/core/errors/exceptions.dart';
import 'package:weekday_finder/features/query/data/models/query_model.dart';

abstract class LocalDataSource {
  /// Returns cached [QueryModel] for the given [queryKey], or null if absent.
  Future<QueryModel?> getQuery(String queryKey);

  /// Persists [model] under the normalized [queryKey].
  Future<void> saveQuery(String queryKey, QueryModel model);
}

class LocalDataSourceImpl implements LocalDataSource {
  static const _dbName = 'weekday_finder.db';
  static const _tableName = 'local_query_cache';
  static const _dbVersion = 1;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_tableName (
            query_key TEXT PRIMARY KEY,
            day_of_month INTEGER NOT NULL,
            day_of_week TEXT NOT NULL,
            year_start INTEGER NOT NULL,
            year_end INTEGER NOT NULL,
            matches TEXT NOT NULL,
            result_count INTEGER NOT NULL,
            source TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
  }

  @override
  Future<QueryModel?> getQuery(String queryKey) async {
    try {
      final db = await database;
      final results = await db.query(
        _tableName,
        where: 'query_key = ?',
        whereArgs: [queryKey],
        limit: 1,
      );

      if (results.isEmpty) return null;

      final row = results.first;
      return QueryModel.fromJson({
        'day_of_month': row['day_of_month'],
        'day_of_week': row['day_of_week'],
        'year_start': row['year_start'],
        'year_end': row['year_end'],
        'matches': row['matches'],
        'result_count': row['result_count'],
        'source': 'cache',
      });
    } catch (e) {
      throw CacheException(message: 'Failed to read from local cache: $e');
    }
  }

  @override
  Future<void> saveQuery(String queryKey, QueryModel model) async {
    try {
      final db = await database;
      await db.insert(
        _tableName,
        {
          'query_key': queryKey,
          ...model.toJson(encodeMatchesAsString: true),
          'created_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      throw CacheException(message: 'Failed to write to local cache: $e');
    }
  }
}
