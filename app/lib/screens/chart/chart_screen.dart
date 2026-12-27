import 'dart:typed_data';

import '../../providers/repository_providers.dart';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_theme.dart';
import '../../logic/target_calc.dart';
import '../../logic/week_utils.dart';
import '../../providers/today_provider.dart';

const _overBg = Color(0xfffcebe7);
const _overBorder = Color(0xfff0b8ab);
const _overInk = Color(0xff9b2c17);
const _overBarOnDark = Color(0xffff8f75);
const _underBg = Color(0xfffef4de);
const _underBorder = Color(0xffe8cc92);
const _underInk = Color(0xff7a4b00);
const _underBarOnLight = Color(0xffb87400);
const _underBarOnDark = Color(0xfff5c15d);

class ChartScreen extends ConsumerWidget {
  const ChartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(todayProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistik'),
        actions: [
          IconButton(
            onPressed: () {
              ref.read(todayProvider.notifier).refresh();
            },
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
    final calStatus = intakeStatus(t.calories, target.calories);
    final calDiff = (t.calories - target.calories).round();
    final sourceLabel = switch (summary.targetSource) {
      'ai' => 'Batas harian dari Coach',
      'manual' => 'Batas harian manual',
      _ => 'Batas harian dari rumus dasar',
    };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // --- Calories ---
        Card(
          color: scheme.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kalori',
                  style: Theme.of(context).textTheme.titleMedium!
                      .copyWith(color: scheme.onPrimary),
                ),
                const SizedBox(height: 8),
                Text(
                  target.calories <= 0
                      ? '${t.calories.round()} kkal'
                      : '${t.calories.round()} / ${target.calories.round()} kkal',
                  style: Theme.of(context).textTheme.headlineSmall!
                      .copyWith(color: scheme.onPrimary),
                ),
                if (calStatus != IntakeStatus.unset) ...[
                  const SizedBox(height: 10),
                  _StatusBadge(
                    status: calStatus,
                    label: switch (calStatus) {
                      IntakeStatus.over =>
                        calDiff > 0
                            ? 'Kelebihan +$calDiff kkal'
                            : 'Melebihi batas harian',
                      IntakeStatus.under =>
                        calDiff.abs() > 0
                            ? 'Kurang ${calDiff.abs()} kkal dari target harian'
                            : 'Di bawah target harian',
                      _ => 'Sesuai target harian',
                    },
                  ),
                ],
                const SizedBox(height: 12),
                if (target.calories > 0)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: summary.calorieProgress.clamp(0.0, 1.0),
                      minHeight: 8,
                      color: switch (calStatus) {
                        IntakeStatus.over => _overBarOnDark,
                        IntakeStatus.under => _underBarOnDark,
                        _ => Colors.white,
                      },
                      backgroundColor: Colors.white24,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  target.calories <= 0
                      ? 'Lengkapi profil agar Coach menentukan batas harianmu.'
                      : summary.meals.isEmpty
                      ? '$sourceLabel. Belum ada makanan tercatat hari ini.'
                      : sourceLabel,
                  style: Theme.of(context).textTheme.bodyMedium!
                      .copyWith(color: scheme.onPrimary),
                ),
                if (summary.targetNote != null &&
                    summary.targetNote!.trim().isNotEmpty &&
                    target.calories > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    summary.targetNote!,
                    style: Theme.of(context).textTheme.bodySmall!
                        .copyWith(color: scheme.onPrimary),
                  ),
                ],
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
                Text(
                  'Asupan zat gizi',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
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
                _MacroRow(label: 'Lemak', value: t.fatG, target: target.fatG),
                _MacroRow(label: 'Gula', value: t.sugarG, target: target.sugarG),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Serat'),
                      Text('${t.fiberG.round()} g'),
                    ],
                  ),
                ),
                if (summary.meals.any((m) => m.source == 'manual'))
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Serat belum termasuk input manual. Nilai gula input manual bersifat opsional.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // --- Weekly trend ---
        _WeeklySection(summary: summary),
        const SizedBox(height: 12),

        // --- Meal list ---
        if (summary.meals.isNotEmpty) ...[
          Text(
            'Makanan hari ini',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final meal in summary.meals)
            ListTile(
              dense: true,
              leading: meal.source == 'ai_photo'
                  ? _MealThumbnail(meal.id)
                  : null,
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
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.label});

  final IntakeStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg, icon) = switch (status) {
      IntakeStatus.over => (
        _overBg,
        _overBorder,
        _overInk,
        Icons.warning_amber_rounded,
      ),
      IntakeStatus.under => (
        _underBg,
        _underBorder,
        _underInk,
        Icons.warning_amber_rounded,
      ),
      _ => (tint, const Color(0xffc5d4c8), forest, Icons.check_circle_outline),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall!.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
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
    final status = intakeStatus(value, target);
    final diff = (value - target).round();
    final scheme = Theme.of(context).colorScheme;
    final barColor = switch (status) {
      IntakeStatus.over => tomato,
      IntakeStatus.under => _underBarOnLight,
      _ => scheme.primary,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
              ),
              Text(
                target <= 0
                    ? '${value.round()} g'
                    : '${value.round()} / ${target.round()} g',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (target > 0) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 520),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  color: barColor,
                  minHeight: 8,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(height: 5),
            _StatusBadge(
              status: status,
              label: switch (status) {
                IntakeStatus.over =>
                  diff > 0 ? 'Kelebihan +$diff g' : 'Melebihi batas',
                IntakeStatus.under =>
                  diff.abs() > 0 ? 'Kurang ${diff.abs()} g' : 'Di bawah target',
                _ => 'Sesuai target',
              },
            ),
          ],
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
    final maxCal = days.fold<double>(
      0,
      (m, d) => d.calories > m ? d.calories : m,
    );
    final maxY = maxCal > 0 ? maxCal * 1.2 : 1000.0;
    final scheme = Theme.of(context).colorScheme;
    const dayLabels = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '7 hari terakhir',
              style: Theme.of(context).textTheme.titleMedium,
            ),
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
                          final label = dayLabels[days[i].date.weekday % 7];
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

final _photoProvider = FutureProvider.autoDispose.family<Uint8List?, String>(
  (ref, id) => ref.read(storageServiceProvider).readMealPhoto(id),
);

class _MealThumbnail extends ConsumerWidget {
  const _MealThumbnail(this.id);
  final String id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(_photoProvider(id)).valueOrNull;
    const placeholder = Icon(Icons.restaurant_rounded);
    if (bytes == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.memory(
        bytes,
        width: 44,
        height: 44,
        cacheWidth: 144,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
