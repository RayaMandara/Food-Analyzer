import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/week_utils.dart';
import '../../providers/today_provider.dart';

class ChartScreen extends ConsumerWidget {
  const ChartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(todayProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hari Ini'),
        actions: [
          IconButton(
            onPressed: () => ref.read(todayProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const _ErrorView(),
        data: (summary) {
          if (summary == null) return const _ErrorView();
          return _SummaryView(summary: summary);
        },
      ),
    );
  }
}

class _ErrorView extends ConsumerWidget {
  const _ErrorView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48),
          const SizedBox(height: 8),
          const Text('Gagal memuat data hari ini.'),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => ref.read(todayProvider.notifier).refresh(),
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

class _SummaryView extends StatelessWidget {
  const _SummaryView({required this.summary});

  final TodaySummary summary;

  @override
  Widget build(BuildContext context) {
    final t = summary.totals;
    final target = summary.targets;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // --- Calories ---
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Kalori',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  '${t.calories.round()} / ${target.calories.round()} kkal',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: summary.calorieProgress.clamp(0.0, 1.0),
                    minHeight: 12,
                    backgroundColor: scheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sisa ${(target.calories - t.calories).round()} kkal',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // --- Macros ---
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Makro', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                _MacroRow(
                  label: 'Protein',
                  value: t.proteinG,
                  target: target.proteinG,
                ),
                _MacroRow(
                  label: 'Karbo',
                  value: t.carbsG,
                  target: target.carbsG,
                ),
                _MacroRow(
                  label: 'Lemak',
                  value: t.fatG,
                  target: target.fatG,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // --- Per meal type ---
        if (summary.byMealType.isNotEmpty) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Per Waktu Makan',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  for (final entry in _mealOrder(summary.byMealType))
                    _MealRow(
                      label: _mealLabel(entry.key),
                      calories: entry.value,
                      max: _maxCalories(summary.byMealType),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // --- Weekly trend ---
        _WeeklySection(summary: summary),
        const SizedBox(height: 12),

        // --- Meal list ---
        if (summary.meals.isNotEmpty) ...[
          Text('Makanan hari ini',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final meal in summary.meals)
            ListTile(
              dense: true,
              title: Text(meal.name),
              subtitle: Text(_mealLabel(meal.mealType)),
              trailing: Text(
                '${meal.totalCalories.round()} kkal',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
        ],
      ],
    );
  }

  static List<MapEntry<String, double>> _mealOrder(Map<String, double> m) {
    const order = ['breakfast', 'lunch', 'dinner', 'snack'];
    final entries = <MapEntry<String, double>>[];
    for (final k in order) {
      if (m.containsKey(k)) entries.add(MapEntry(k, m[k]!));
    }
    return entries;
  }

  static String _mealLabel(String type) {
    switch (type) {
      case 'breakfast':
        return 'Pagi';
      case 'lunch':
        return 'Siang';
      case 'dinner':
        return 'Malam';
      default:
        return 'Snack';
    }
  }

  static double _maxCalories(Map<String, double> m) {
    var max = 0.0;
    for (final v in m.values) {
      if (v > max) max = v;
    }
    return max == 0 ? 1 : max;
  }
}

class _MacroRow extends StatelessWidget {
  const _MacroRow({
    required this.label,
    required this.value,
    required this.target,
  });

  final String label;
  final double value;
  final double target;

  @override
  Widget build(BuildContext context) {
    final progress = target > 0 ? (value / target).clamp(0.0, 1.0) : 0.0;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodyMedium),
              Text(
                '${value.round()} / ${target.round()} g',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  const _MealRow({
    required this.label,
    required this.calories,
    required this.max,
  });

  final String label;
  final double calories;
  final double max;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(width: 70, child: Text(label)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (calories / max).clamp(0.0, 1.0),
                minHeight: 10,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 70,
            child: Text(
              '${calories.round()} kkal',
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklySection extends StatelessWidget {
  const _WeeklySection({required this.summary});

  final TodaySummary summary;

  @override
  Widget build(BuildContext context) {
    final days = lastSevenDays(summary.meals, summary.timezone);
    final maxCal = days.fold<double>(0, (m, d) => d.calories > m ? d.calories : m);
    final maxY = maxCal > 0 ? maxCal * 1.2 : 1000.0;
    final scheme = Theme.of(context).colorScheme;
    const dayLabels = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('7 Hari Terakhir',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  barTouchData: BarTouchData(enabled: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= days.length) {
                            return const SizedBox.shrink();
                          }
                          final label =
                              dayLabels[days[i].date.weekday % 7];
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              label,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < days.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: days[i].calories,
                            width: 18,
                            borderRadius: BorderRadius.circular(4),
                            color: scheme.primary,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
