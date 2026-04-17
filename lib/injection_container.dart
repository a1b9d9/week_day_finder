import 'package:get_it/get_it.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:weekday_finder/core/config/base_url_config.dart';
import 'package:weekday_finder/core/network/dio_client.dart';
import 'package:weekday_finder/core/network/network_info.dart';
import 'package:weekday_finder/features/query/data/datasources/local_data_source.dart';
import 'package:weekday_finder/features/query/data/datasources/remote_data_source.dart';
import 'package:weekday_finder/features/query/data/repositories/query_repository_impl.dart';
import 'package:weekday_finder/features/query/domain/repositories/query_repository.dart';
import 'package:weekday_finder/features/query/domain/usecases/get_query_result.dart';
import 'package:weekday_finder/features/query/presentation/controllers/query_bloc.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // ── External (must be resolved before DioClient) ────────────────────────
  final prefs = await SharedPreferences.getInstance();
  sl.registerLazySingleton<SharedPreferences>(() => prefs);
  sl.registerLazySingleton(() => InternetConnection());

  // ── Config ──────────────────────────────────────────────────────────────
  sl.registerLazySingleton<BaseUrlConfig>(
    () => BaseUrlConfigImpl(prefs: sl()),
  );

  // Load the persisted base URL (or fallback) before wiring Dio so the
  // very first request already targets the correct server.
  final initialBaseUrl = await sl<BaseUrlConfig>().load();

  // ── Core ────────────────────────────────────────────────────────────────
  sl.registerLazySingleton(
    () => DioClient(initialBaseUrl: initialBaseUrl),
  );
  sl.registerLazySingleton<NetworkInfo>(
    () => NetworkInfoImpl(connectionChecker: sl()),
  );

  // ── Data Sources ────────────────────────────────────────────────────────
  sl.registerLazySingleton<LocalDataSource>(() => LocalDataSourceImpl());
  sl.registerLazySingleton<RemoteDataSource>(
    () => RemoteDataSourceImpl(dio: sl<DioClient>().dio),
  );

  // ── Repository ──────────────────────────────────────────────────────────
  sl.registerLazySingleton<QueryRepository>(
    () => QueryRepositoryImpl(
      localDataSource: sl(),
      remoteDataSource: sl(),
      networkInfo: sl(),
    ),
  );

  // ── Use Cases ───────────────────────────────────────────────────────────
  sl.registerLazySingleton(() => GetQueryResult(repository: sl()));

  // ── BLoC ────────────────────────────────────────────────────────────────
  // Factory: new instance per BlocProvider (fresh state each time)
  sl.registerFactory(
    () => QueryBloc(getQueryResult: sl()),
  );
}
