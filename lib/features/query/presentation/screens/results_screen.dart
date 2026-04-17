import 'package:flutter/material.dart';
import 'package:weekday_finder/features/query/domain/entities/query_entity.dart';
import 'package:weekday_finder/features/query/presentation/controllers/query_state.dart';

class ResultsScreen extends StatelessWidget {
  final QueryState state;

  const ResultsScreen({super.key, required this.state});

  static const _indigo = Color(0xFF1A237E);
  static const _indigoLight = Color(0xFF3949AB);
  static const _chipBg = Color(0xFFE8EAF6);

  static const _monthNames = [
    '', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  Widget build(BuildContext context) {
    if (state is QueryEmpty) return _EmptyResultsView(onBack: () => Navigator.of(context).pop());
    if (state is QueryLoaded) return _buildLoadedView(context, (state as QueryLoaded).result);
    return const Scaffold(body: Center(child: Text('No data')));
  }

  Widget _buildLoadedView(BuildContext context, QueryEntity entity) {
    final matches = entity.matches;

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      body: Column(
        children: [
          _buildHeader(context, entity),
          _buildTimelineHeader(),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              itemCount: matches.length,
              itemBuilder: (context, index) =>
                  _buildMatchCard(context, matches[index], index, entity),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, QueryEntity entity) {
    final topPadding = MediaQuery.of(context).padding.top;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_indigo, _indigoLight],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        children: [
          SizedBox(height: topPadding + 8),
          // Back button + title row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const Expanded(
                  child: Text(
                    'Results',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Summary card overlapping the gradient bottom
          Transform.translate(
            offset: const Offset(0, 20),
            child: _buildSummaryCard(entity),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(QueryEntity entity) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(18),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Result count
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${entity.resultCount}',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: _indigo,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'MATCHES FOUND',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Query description chip
            _buildInfoChip(
              Icons.date_range,
              '${entity.dayOfWeek} the ${entity.dayOfMonth}${_ordinalSuffix(entity.dayOfMonth)} '
              '(${entity.yearStart}\u2014${entity.yearEnd})',
            ),
            const SizedBox(height: 8),
            // Source chip
            _buildInfoChip(
              Icons.storage_outlined,
              'SOURCE (${entity.source.toUpperCase()})',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _chipBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: _indigoLight),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _indigo,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineHeader() {
    return Padding(
      padding: const EdgeInsets.only(left: 24, right: 24, top: 32, bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'TIMELINE MATCHES',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade600,
              letterSpacing: 0.5,
            ),
          ),
          Text(
            'Ascending Order',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMatchCard(
    BuildContext context,
    Map<String, dynamic> match,
    int index,
    QueryEntity entity,
  ) {
    final label = match['label'] as String? ?? '${match['month']}\u2013${match['year']}';
    final monthNum = match['month'] as int? ?? 0;
    final monthName = (monthNum >= 1 && monthNum <= 12) ? _monthNames[monthNum] : '';
    final subtitle = '$monthName ${entity.dayOfMonth}${_ordinalSuffix(entity.dayOfMonth)}';
    final indexStr = (index + 1).toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              // Numbered circle
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _indigoLight.withAlpha(60),
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  indexStr,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: _indigoLight,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Label + subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1C1C2E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${entity.dayOfWeek}, $subtitle',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
              // Chevron
              Icon(Icons.chevron_right, color: Colors.grey.shade400, size: 22),
            ],
          ),
        ),
      ),
    );
  }

  String _ordinalSuffix(int day) {
    if (day >= 11 && day <= 13) return 'th';
    switch (day % 10) {
      case 1: return 'st';
      case 2: return 'nd';
      case 3: return 'rd';
      default: return 'th';
    }
  }
}

/// Empty state — separate widget to keep the build method clean.
class _EmptyResultsView extends StatelessWidget {
  final VoidCallback onBack;

  const _EmptyResultsView({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F8),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Icon circle
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.grey.shade200,
                  ),
                  child: Icon(
                    Icons.calendar_today_outlined,
                    size: 36,
                    color: Colors.grey.shade400,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'No matches found',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Try adjusting your search\nparameters to widen the scope.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade500,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: onBack,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE8EAF6),
                      foregroundColor: const Color(0xFF3949AB),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                    child: const Text(
                      'Refine Query',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
