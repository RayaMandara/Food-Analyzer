import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../food_theme.dart';
import '../../providers/activity_provider.dart';

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});
  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  int index = 6;
  static const names = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  @override
  Widget build(BuildContext context) {
    final data = ref.watch(exerciseProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aktivitas'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(exerciseProvider),
          ),
        ],
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(exerciseProvider),
            child: const Text('Aktivitas belum dimuat. Coba lagi'),
          ),
        ),
        data: (state) {
          final days = state.days;
          final day = days[index];
          final peak = days.fold<double>(1, (v, d) => math.max(v, d.minutes));
          final total = days.fold<double>(0, (v, d) => v + d.minutes);
          final type = Theme.of(context).textTheme;
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Durasi olahraga', style: type.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        '${total.round()} menit',
                        style: type.headlineMedium,
                      ),
                      const Text('7 hari terakhir'),
                      const SizedBox(height: 20),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (int i = 0; i < days.length; i++)
                            Expanded(
                              child: Semantics(
                                button: true,
                                selected: i == index,
                                label:
                                    '${names[days[i].date.weekday - 1]}, ${days[i].minutes.round()} menit',
                                excludeSemantics: true,
                                child: InkWell(
                                  onTap: () => setState(() => index = i),
                                  child: Column(
                                    children: [
                                      FittedBox(
                                        child: Text(
                                          '${days[i].minutes.round()}',
                                          style: type.labelLarge,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      SizedBox(
                                        height: 104,
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: AnimatedContainer(
                                            duration:
                                                MediaQuery.disableAnimationsOf(
                                                  context,
                                                )
                                                ? Duration.zero
                                                : const Duration(
                                                    milliseconds: 240,
                                                  ),
                                            width: 21,
                                            height: math.max(
                                              3,
                                              104 * days[i].minutes / peak,
                                            ),
                                            decoration: BoxDecoration(
                                              color: i == index
                                                  ? tomato
                                                  : days[i].minutes > 0
                                                  ? forest
                                                  : line,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 9),
                                      FittedBox(
                                        child: Text(
                                          names[days[i].date.weekday - 1],
                                          style: TextStyle(
                                            fontWeight: i == index
                                                ? FontWeight.w900
                                                : FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${days[i].date.day}',
                                        style: type.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add),
                label: const Text('Catat olahraga hari ini'),
              ),
              const SizedBox(height: 26),
              Text(
                index == 6
                    ? 'Hari ini'
                    : '${names[day.date.weekday - 1]}, ${day.date.day}/${day.date.month}',
                style: type.titleLarge,
              ),
              if (day.entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Belum ada olahraga yang dicatat.'),
                )
              else ...[
                Text(
                  '${day.minutes.round()} menit · ${day.entries.length} sesi',
                ),
                for (final e in day.entries.reversed)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.directions_run_rounded,
                      color: forest,
                    ),
                    title: Text(e.name),
                    subtitle: Text('${e.durationMin.round()} menit'),
                    trailing: e.caloriesBurned > 0
                        ? Text('${e.caloriesBurned.round()} kkal')
                        : null,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _add() async {
    final key = GlobalKey<FormState>();
    String name = '', duration = '', energy = '';
    double? number(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Catat olahraga'),
        content: Form(
          key: key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'Nama olahraga'),
                onChanged: (v) => name = v.trim(),
                validator: (_) => name.isEmpty ? 'Isi nama olahraga' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Durasi (menit)'),
                onChanged: (v) => duration = v,
                validator: (_) {
                  final n = number(duration);
                  return n != null && n > 0 && n <= 1440
                      ? null
                      : 'Isi durasi 1–1440 menit';
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Kalori (opsional)',
                ),
                onChanged: (v) => energy = v.trim(),
                validator: (_) {
                  final n = number(energy);
                  return energy.isEmpty || (n != null && n.isFinite && n >= 0)
                      ? null
                      : 'Periksa angkanya';
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref
          .read(exerciseProvider.notifier)
          .add(
            name: name,
            durationMin: number(duration)!,
            caloriesBurned: number(energy) ?? 0,
          );
      if (mounted) setState(() => index = 6);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aktivitas belum tersimpan. Coba lagi.'),
          ),
        );
      }
    }
  }
}
