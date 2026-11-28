import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';

const _categoryColors = <String, Color>{
  'food': Color(0xFFEF5350),
  'transport': Color(0xFF42A5F5),
  'entertainment': Color(0xFFAB47BC),
  'housing': Color(0xFF8D6E63),
  'health': Color(0xFF26A69A),
  'insurance': Color(0xFF5C6BC0),
  'shopping': Color(0xFFFFA726),
  'subscriptions': Color(0xFFEC407A),
  'education': Color(0xFF66BB6A),
  'other': Color(0xFF78909C),
};

Color _colorFor(String category) =>
    _categoryColors[category] ?? const Color(0xFF9E9E9E);

String _formatEuro(double value) => '${value.toStringAsFixed(2)} €';

String _formatSignedEuro(double value) =>
    '${value < 0 ? '−' : '+'}${_formatEuro(value.abs())}';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// "November 2026" for the month of [month].
String monthTitle(DateTime month) =>
    '${_monthNames[month.month - 1]} ${month.year}';

/// Stateful because of the month stepper: the selected month is screen
/// state, not app state, so it lives here and not in [ExpenseProvider]. It
/// starts on the current month every time the screen is opened.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, this.now});

  /// Fixed "now" for tests; null means the real clock.
  final DateTime? now;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  late final DateTime _now = widget.now ?? DateTime.now();
  late final DateTime _currentMonth = DateTime(_now.year, _now.month);
  late DateTime _selected = _currentMonth;

  /// `DateTime(y, m + delta)` normalizes month 0 and 13 into the previous
  /// or next year. setState() rebuilds the grid and the card with the new
  /// month; the provider is not involved.
  void _step(int delta) => setState(() {
        _selected = DateTime(_selected.year, _selected.month + delta);
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Where your money goes')),
      body: Consumer<ExpenseProvider>(
        builder: (context, provider, _) {
          if (provider.expenses.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No data to analyze yet.\nAdd a few expenses to see where your money goes.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final oldest = provider.oldestMonth ?? _currentMonth;
          final canGoBack = _selected.isAfter(oldest);
          final canGoForward = _selected.isBefore(_currentMonth);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SectionCard(
                title: 'By category',
                child: _CategoryBreakdown(provider: provider),
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'Spending over time',
                child: _MonthlyTrend(provider: provider, now: _now),
              ),
              const SizedBox(height: 16),
              _SummaryGrid(
                provider: provider,
                month: _selected,
                isCurrentMonth: _selected == _currentMonth,
              ),
              const SizedBox(height: 16),
              _ComparisonCard(
                provider: provider,
                month: _selected,
                isCurrentMonth: _selected == _currentMonth,
                onPrevious: canGoBack ? () => _step(-1) : null,
                onNext: canGoForward ? () => _step(1) : null,
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'Total per subcategory',
                child: _TotalsList(totals: provider.spendBySubcategory),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

/// Month total and count follow the stepper's [month]; average and top
/// category are all-time.
class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({
    required this.provider,
    required this.month,
    required this.isCurrentMonth,
  });

  final ExpenseProvider provider;
  final DateTime month;
  final bool isCurrentMonth;

  @override
  Widget build(BuildContext context) {
    final topCategory = provider.topCategory;
    final monthLabel = isCurrentMonth ? 'This month' : monthTitle(month);
    final tiles = <Widget>[
      _StatTile(
        key: const Key('grid-month-total'),
        label: monthLabel,
        value: _formatEuro(provider.currentMonthTotal(now: month)),
        icon: Icons.calendar_month,
      ),
      _StatTile(
        label: 'Avg / expense',
        value: _formatEuro(provider.averageExpense),
        icon: Icons.receipt_long,
      ),
      _StatTile(
        key: const Key('grid-month-count'),
        label: '$monthLabel count',
        value: '${provider.currentMonthCount(now: month)}',
        icon: Icons.format_list_numbered,
      ),
      _StatTile(
        label: 'Top category',
        value: topCategory ?? '—',
        icon: Icons.emoji_events,
        color: topCategory == null ? null : _colorFor(topCategory),
      ),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 2.2,
      children: tiles,
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: color ?? Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compares the stepper's [month] with the month before it: headline,
/// both totals and the change per category. [onPrevious] / [onNext] are null
/// at the clamps, which disables the arrow buttons.
class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({
    required this.provider,
    required this.month,
    required this.isCurrentMonth,
    required this.onPrevious,
    required this.onNext,
  });

  final ExpenseProvider provider;
  final DateTime month;
  final bool isCurrentMonth;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final previous = DateTime(month.year, month.month - 1);
    final previousName = _monthNames[previous.month - 1];
    final current = provider.currentMonthTotal(now: month);
    final last = provider.lastMonthTotal(now: month);
    final change = provider.monthOverMonthChange(now: month);
    final outline = Theme.of(context).colorScheme.outline;

    final IconData icon;
    final Color color;
    final String headline;

    if (isCurrentMonth && current == 0) {
      icon = Icons.hourglass_empty;
      color = outline;
      headline = 'No expenses yet this month';
    } else if (change == null) {
      icon = Icons.trending_flat;
      color = outline;
      headline = 'No data for the previous month';
    } else if (change > 0) {
      icon = Icons.trending_up;
      color = Colors.red.shade600;
      headline = 'You are spending ${(change * 100).toStringAsFixed(0)}% '
          'more than in $previousName.';
    } else if (change < 0) {
      icon = Icons.trending_down;
      color = Colors.green.shade600;
      headline = 'You are saving ${(change.abs() * 100).toStringAsFixed(0)}% '
          'compared to $previousName.';
    } else {
      icon = Icons.trending_flat;
      color = outline;
      headline = 'Your spending is flat versus $previousName.';
    }

    final deltas = _categoryDeltas(previous);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: onPrevious,
                ),
                Expanded(
                  child: Text(
                    monthTitle(month),
                    key: const Key('stepper-month'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Next month',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: onNext,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(icon, color: color, size: 40),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline,
                        key: const Key('comparison-headline'),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_monthNames[month.month - 1]} ${_formatEuro(current)}'
                        ' · $previousName ${_formatEuro(last)}',
                        key: const Key('comparison-totals'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (deltas.isNotEmpty) ...[
              const Divider(height: 24),
              Text(
                'Per category vs $previousName',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              for (final MapEntry(key: category, value: delta) in deltas.entries)
                Padding(
                  key: Key('delta-$category'),
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: _colorFor(category),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(category)),
                      Text(_formatSignedEuro(delta)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// Selected month minus previous month per category, over the categories
  /// of both months, largest change first. Empty when neither month has
  /// spend, and when the previous month has none (nothing to compare).
  Map<String, double> _categoryDeltas(DateTime previous) {
    final now = provider.spendByCategoryForMonth(month.year, month.month);
    final before =
        provider.spendByCategoryForMonth(previous.year, previous.month);
    if (before.isEmpty) return const {};
    final deltas = {
      for (final category in {...now.keys, ...before.keys})
        category: (now[category] ?? 0) - (before[category] ?? 0),
    };
    final sorted = deltas.entries.toList()
      ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    return {for (final entry in sorted) entry.key: entry.value};
  }
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({required this.provider});

  final ExpenseProvider provider;

  @override
  Widget build(BuildContext context) {
    final byCategory = provider.spendByCategory;
    final total = byCategory.values.fold<double>(0, (sum, v) => sum + v);
    if (total == 0) {
      return const Text('No spending to break down yet.');
    }

    final entries = byCategory.entries.toList();

    return Column(
      children: [
        SizedBox(
          height: 180,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 40,
              sections: [
                for (final entry in entries)
                  PieChartSectionData(
                    value: entry.value,
                    color: _colorFor(entry.key),
                    title: '${(entry.value / total * 100).toStringAsFixed(0)}%',
                    radius: 55,
                    titleStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        ...entries.map(
          (entry) => _LegendRow(
            label: entry.key,
            amount: entry.value,
            percent: entry.value / total,
            color: _colorFor(entry.key),
          ),
        ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.label,
    required this.amount,
    required this.percent,
    required this.color,
  });

  final String label;
  final double amount;
  final double percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label)),
          Text(
            '${_formatEuro(amount)}  (${(percent * 100).toStringAsFixed(0)}%)',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _TotalsList extends StatelessWidget {
  const _TotalsList({required this.totals});

  final Map<String, double> totals;

  @override
  Widget build(BuildContext context) {
    final grandTotal = totals.values.fold<double>(0, (sum, v) => sum + v);
    if (grandTotal == 0) {
      return const Text('No spending to break down yet.');
    }

    return Column(
      children: [
        for (final entry in totals.entries)
          _LegendRow(
            label: entry.key,
            amount: entry.value,
            percent: entry.value / grandTotal,
            color: _colorFor(entry.key),
          ),
        const Divider(height: 24),
        Row(
          children: [
            const Expanded(
              child: Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            Text(
              _formatEuro(grandTotal),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ],
    );
  }
}

class _MonthlyTrend extends StatelessWidget {
  const _MonthlyTrend({required this.provider, required this.now});

  final ExpenseProvider provider;
  final DateTime now;

  static const _monthLabels = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final byMonth = provider.spendByMonth(now: now);
    final keys = byMonth.keys.toList();
    final values = keys.map((k) => byMonth[k]!).toList();
    final maxValue = values.fold<double>(0, (max, v) => v > max ? v : max);

    if (maxValue == 0) {
      return const Text('No spending in the last months yet.');
    }

    return SizedBox(
      height: 200,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxValue * 1.2,
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          titlesData: FlTitlesData(
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: true, reservedSize: 40),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= keys.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _labelFor(keys[index]),
                      style: const TextStyle(fontSize: 11),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: values[i],
                    color: Theme.of(context).colorScheme.primary,
                    width: 18,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _labelFor(String monthKey) {
    final parts = monthKey.split('-');
    if (parts.length != 2) return monthKey;
    final month = int.tryParse(parts[1]);
    if (month == null || month < 1 || month > 12) return monthKey;
    return _monthLabels[month - 1];
  }
}
