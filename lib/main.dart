import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:weekday_finder/features/query/presentation/controllers/query_bloc.dart';
import 'package:weekday_finder/features/query/presentation/screens/search_screen.dart';
import 'package:weekday_finder/injection_container.dart' as di;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await di.init();
  runApp(const WeekdayFinderApp());
}

class WeekdayFinderApp extends StatelessWidget {
  const WeekdayFinderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => di.sl<QueryBloc>(),
      child: MaterialApp(
        title: 'Weekday Finder',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: Colors.indigo,
          useMaterial3: true,
          brightness: Brightness.light,
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.grey.shade50,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        home: const SearchScreen(),
      ),
    );
  }
}
