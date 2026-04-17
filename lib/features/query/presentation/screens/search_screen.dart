import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:weekday_finder/features/query/presentation/controllers/query_bloc.dart';
import 'package:weekday_finder/features/query/presentation/controllers/query_event.dart';
import 'package:weekday_finder/features/query/presentation/controllers/query_state.dart';
import 'package:weekday_finder/features/query/presentation/screens/results_screen.dart';
import 'package:weekday_finder/features/settings/presentation/widgets/server_settings_dialog.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dayController = TextEditingController();
  final _yearStartController = TextEditingController();
  final _yearEndController = TextEditingController();

  String? _selectedDayOfWeek;

  static const _minYear = 1;
  static const _maxYear = 9999;

  static const _daysOfWeek = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  @override
  void dispose() {
    _dayController.dispose();
    _yearStartController.dispose();
    _yearEndController.dispose();
    super.dispose();
  }

  Future<void> _openServerSettings() async {
    final updatedUrl = await showDialog<String>(
      context: context,
      builder: (_) => const ServerSettingsDialog(),
    );

    if (!mounted || updatedUrl == null) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Server URL updated: $updatedUrl'),
          backgroundColor: const Color(0xFF1A237E),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
  }

  void _onSubmit() {
    if (!_formKey.currentState!.validate()) return;

    context.read<QueryBloc>().add(
          QuerySubmitted(
            dayOfMonth: int.parse(_dayController.text.trim()),
            dayOfWeek: _selectedDayOfWeek!,
            yearStart: int.parse(_yearStartController.text.trim()),
            yearEnd: int.parse(_yearEndController.text.trim()),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      body: BlocListener<QueryBloc, QueryState>(
        listener: (context, state) {
          if (state is QueryLoaded || state is QueryEmpty) {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ResultsScreen(state: state)),
            );
          } else if (state is QueryError) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.red.shade700,
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 5),
                  action: SnackBarAction(
                    label: 'Retry',
                    textColor: Colors.white,
                    onPressed: _onSubmit,
                  ),
                ),
              );
          }
        },
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildGradientHeader(context),
              _buildFormCard(context),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGradientHeader(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    return Stack(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.only(
            top: topInset + 40,
            bottom: 60,
            left: 32,
            right: 32,
          ),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF1A237E),
                Color(0xFF3949AB),
              ],
            ),
          ),
          child: Column(
            children: [
              const Text(
                'Find Your Date',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Harness the power of temporal queries\n'
                'to discover exactly when your\n'
                'milestones occurred or will occur.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withAlpha(180),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: topInset + 8,
          right: 8,
          child: IconButton(
            tooltip: 'Server settings',
            onPressed: _openServerSettings,
            icon: const Icon(Icons.settings, color: Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _buildFormCard(BuildContext context) {
    return Transform.translate(
      offset: const Offset(0, -36),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(20),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionLabel(Icons.calendar_today, 'Day of Month'),
                const SizedBox(height: 10),
                _buildDayField(),
                const SizedBox(height: 24),
                _buildSectionLabel(Icons.date_range, 'Day of Week'),
                const SizedBox(height: 10),
                _buildDayOfWeekDropdown(),
                const SizedBox(height: 24),
                _buildSectionLabel(Icons.date_range, 'Year Range'),
                const SizedBox(height: 10),
                _buildYearStartField(),
                const SizedBox(height: 12),
                _buildYearEndField(),
                const SizedBox(height: 28),
                _buildSearchButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF3949AB)),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1A237E),
          ),
        ),
      ],
    );
  }

  Widget _buildDayField() {
    return TextFormField(
      controller: _dayController,
      keyboardType: TextInputType.number,
      decoration: _inputDecoration(hint: '15'),
      validator: (value) {
        if (value == null || value.trim().isEmpty) return 'Required';
        final day = int.tryParse(value.trim());
        if (day == null || day < 1 || day > 31) {
          return 'Enter a day between 1 and 31';
        }
        return null;
      },
    );
  }

  Widget _buildDayOfWeekDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedDayOfWeek,
      decoration: _inputDecoration(hint: 'Select a day'),
      items: _daysOfWeek
          .map((d) => DropdownMenuItem(value: d, child: Text(d)))
          .toList(),
      onChanged: (value) {
        if (value != null) setState(() => _selectedDayOfWeek = value);
      },
      validator: (value) {
        if (value == null) return 'Please select a day';
        return null;
      },
    );
  }

  Widget _buildYearStartField() {
    return TextFormField(
      controller: _yearStartController,
      keyboardType: TextInputType.number,
      decoration: _inputDecoration(hint: 'Start Year (e.g. 1990)'),
      validator: (value) {
        if (value == null || value.trim().isEmpty) return 'Required';
        final year = int.tryParse(value.trim());
        if (year == null || year < _minYear || year > _maxYear) {
          return 'Year must be between $_minYear and $_maxYear';
        }
        return null;
      },
    );
  }

  Widget _buildYearEndField() {
    return TextFormField(
      controller: _yearEndController,
      keyboardType: TextInputType.number,
      decoration: _inputDecoration(hint: 'End Year (e.g. 2025)'),
      validator: (value) {
        if (value == null || value.trim().isEmpty) return 'Required';
        final year = int.tryParse(value.trim());
        if (year == null || year < _minYear || year > _maxYear) {
          return 'Year must be between $_minYear and $_maxYear';
        }
        final start = int.tryParse(_yearStartController.text.trim());
        if (start != null && year < start) return 'Must be >= start year';
        return null;
      },
    );
  }

  Widget _buildSearchButton() {
    return BlocBuilder<QueryBloc, QueryState>(
      builder: (context, state) {
        final isLoading = state is QueryLoading;
        return SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: isLoading ? null : _onSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1A237E),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFF1A237E).withAlpha(150),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
              elevation: 2,
            ),
            icon: isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.search, size: 20),
            label: Text(
              isLoading ? 'Searching...' : 'Search',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        );
      },
    );
  }

  InputDecoration _inputDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
      filled: true,
      fillColor: const Color(0xFFF5F5F8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF3949AB), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
    );
  }
}
