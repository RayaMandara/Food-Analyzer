import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../providers/chat_provider.dart';

/// Preview card for a photo analysis: nutrition facts, coach note, portion
/// stepper, and a Simpan (save) button. Base nutrition never changes — only
/// the portion multiplier does.
class NutritionCard extends ConsumerWidget {
  const NutritionCard({
    super.key,
    required this.item,
    required this.onSave,
    this.onPortionChanged,
  });

  final ChatItem item;
  final VoidCallback onSave;
  final ValueChanged<double>? onPortionChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analysis = item.analysis!;
    final n = analysis.perPortion;
    final total = n * item.portion;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 0,
          color: scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        analysis.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (item.saved)
                      Icon(Icons.check_circle, size: 20, color: scheme.primary),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${total.calories.round()} kkal',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _Macro(label: 'Protein', grams: total.proteinG),
                    _Macro(label: 'Karbo', grams: total.carbsG),
                    _Macro(label: 'Lemak', grams: total.fatG),
                    _Macro(label: 'Serat', grams: total.fiberG),
                    _Macro(label: 'Gula', grams: total.sugarG),
                    _Macro(label: 'Sodium', grams: total.sodiumMg, unit: 'mg'),
                  ],
                ),
                if (analysis.coachNote != null &&
                    analysis.coachNote!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Komentar Coach',
                          style: Theme.of(context).textTheme.titleSmall!
                              .copyWith(
                                fontWeight: FontWeight.w800,
                                color: scheme.primary,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          analysis.coachNote!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'Porsi',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: item.saved || item.saving
                          ? null
                          : () => onPortionChanged?.call(
                              (item.portion - 0.5).clamp(0.5, 20),
                            ),
                      icon: const Icon(Icons.remove),
                      tooltip: 'Kurangi porsi',
                    ),
                    Text(
                      '${_fmt(item.portion)}x',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    IconButton(
                      onPressed: item.saved || item.saving
                          ? null
                          : () => onPortionChanged?.call(
                              (item.portion + 0.5).clamp(0.5, 20),
                            ),
                      icon: const Icon(Icons.add),
                      tooltip: 'Tambah porsi',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (item.photoFailed)
          const Text(
            'Jurnal tersimpan, tetapi foto gagal disimpan di HP. Periksa ruang penyimpanan.',
          ),
        Semantics(
          liveRegion: true,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              disabledBackgroundColor: scheme.primaryContainer,
              disabledForegroundColor: scheme.onPrimaryContainer,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(5),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
            ),
            onPressed: item.saved || item.saving ? null : onSave,
            icon: item.saving
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    item.saved
                        ? Icons.check_rounded
                        : item.saveFailed
                        ? Icons.refresh_rounded
                        : Icons.bookmark_add_outlined,
                    size: 20,
                  ),
            label: Text(
              item.saved
                  ? 'Tersimpan di jurnal'
                  : item.saving
                  ? (item.writingPhoto
                        ? 'Menyimpan foto di HP…'
                        : 'Menyimpan ke jurnal…')
                  : item.saveFailed
                  ? 'Gagal menyimpan. Coba lagi'
                  : 'Simpan makanan',
            ),
          ),
        ),
      ],
    );
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
}

class _Macro extends StatelessWidget {
  const _Macro({required this.label, required this.grams, this.unit = 'g'});

  final String label;
  final double grams;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label ${grams.round()}$unit',
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}
