import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/activity_provider.dart';

/// Water + exercise logging for today.
class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final water = ref.watch(waterProvider);
    final exercise = ref.watch(exerciseProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aktivitas'),
        actions: [
          IconButton(
            onPressed: () {
              ref.read(waterProvider.notifier).refresh();
              ref.read(exerciseProvider.notifier).refresh();
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // --- Water ---
          water.when(
            loading: () => const _LoadingCard(),
            error: (_, _) => const _ErrorCard(),
            data: (s) => _WaterCard(state: s),
          ),
          const SizedBox(height: 16),

          // --- Exercise ---
          exercise.when(
            loading: () => const _LoadingCard(),
            error: (_, _) => const _ErrorCard(),
            data: (s) => _ExerciseCard(state: s),
          ),
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Text('Gagal memuat data.'),
      ),
    );
  }
}

class _WaterCard extends ConsumerWidget {
  const _WaterCard({required this.state});

  final WaterState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Air minum', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              '${state.totalMl.round()} / ${state.goalMl.round()} ml',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: state.progress.clamp(0.0, 1.0),
                minHeight: 12,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                FilledButton.tonal(
                  onPressed: () =>
                      ref.read(waterProvider.notifier).add(250),
                  child: const Text('+250 ml'),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: () =>
                      ref.read(waterProvider.notifier).add(500),
                  child: const Text('+500 ml'),
                ),
              ],
            ),
            if (state.entries.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final e in state.entries)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.water_drop, size: 20),
                  title: Text('${e.amountMl.round()} ml'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: () =>
                        ref.read(waterProvider.notifier).remove(e.id),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExerciseCard extends ConsumerWidget {
  const _ExerciseCard({required this.state});

  final ExerciseState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Olahraga',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              '${state.totalBurned.round()} kkal terbakar',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () => _addExercise(context, ref),
              icon: const Icon(Icons.add),
              label: const Text('Catat olahraga'),
            ),
            if (state.entries.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final e in state.entries)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.fitness_center, size: 20),
                  title: Text(e.name),
                  subtitle: Text('${e.durationMin.round()} menit'),
                  trailing: Text('${e.caloriesBurned.round()} kkal'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _addExercise(BuildContext context, WidgetRef ref) async {
    final controller = _ExerciseFormController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catat olahraga'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller.name,
              decoration: const InputDecoration(
                labelText: 'Nama (mis. Lari)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller.duration,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Durasi (menit)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller.calories,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
               -labelLabel: 'Kalori terbakar',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await ref.read(exerciseProvider.notifier).add(
            name: controller.name.text.trim(),
            durationMin: double.tryParse(controller.duration.text) ?? 0,
            caloriesBurned: double.tryParse(controller.calories.text) ?? 0,
          );
    }
    controller.dispose();
  }
}

class _ExerciseFormController {
  final name = TextEditingController();
  final duration = TextEditingController();
  final calories = TextEditingController();

  void dispose() {
    name.dispose();
    duration.dispose();
    calories.dispose();
  }
}
