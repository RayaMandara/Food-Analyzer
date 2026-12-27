import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/date_utils.dart';
import '../../models/meal.dart';
import '../../models/nutrition.dart';
import '../../providers/repository_providers.dart';

/// Manual food entry — fallback when photo/barcode fails.
class ManualEntryScreen extends ConsumerStatefulWidget {
  const ManualEntryScreen({super.key, this.initialMealType});

  final String? initialMealType;

  @override
  ConsumerState<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

class _ManualEntryScreenState extends ConsumerState<ManualEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _calories = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();

  String _mealType = 'snack';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _mealType = widget.initialMealType ?? mealTypeFor(DateTime.now());
  }

  @override
  void dispose() {
    _name.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final meal = Meal(
      id: '',
      name: _name.text.trim(),
      mealType: _mealType,
      portion: 1,
      perPortion: Nutrition(
        calories: double.parse(_calories.text),
        proteinG: double.tryParse(_protein.text) ?? 0,
        carbsG: double.tryParse(_carbs.text) ?? 0,
        fatG: double.tryParse(_fat.text) ?? 0,
        fiberG: 0,
        sugarG: 0,
        sodiumMg: 0,
      ),
      loggedAt: DateTime.now(),
      source: 'manual',
    );

    try {
      await ref.read(mealRepositoryProvider).insert(meal);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menyimpan.')),
        );
      }
    }
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null;

  String? _number(String? v) {
    if (v == null || v.trim().isEmpty) return 'Wajib diisi';
    return double.tryParse(v) == null ? 'Harus angka' : null;
  }

  String? _optionalNumber(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return double.tryParse(v) == null ? 'Harus angka' : null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Makanan')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Nama makanan',
                border: OutlineInputBorder(),
              ),
              validator: _required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _calories,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Kalori (kkal) per porsi',
                border: OutlineInputBorder(),
              ),
              validator: _number,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _protein,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Protein (g)',
                      border: OutlineInputBorder(),
                    ),
                    validator: _optionalNumber,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _carbs,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Karbo (g)',
                      border: OutlineInputBorder(),
                    ),
                    validator: _optionalNumber,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _fat,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Lemak (g)',
                      border: OutlineInputBorder(),
                    ),
                    validator: _optionalNumber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonHideUnderline(
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Waktu makan',
                  border: OutlineInputBorder(),
                ),
                child: DropdownButton<String>(
                  value: _mealType,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: 'breakfast', child: Text('Pagi')),
                    DropdownMenuItem(value: 'lunch', child: Text('Siang')),
                    DropdownMenuItem(value: 'dinner', child: Text('Malam')),
                    DropdownMenuItem(value: 'snack', child: Text('Snack')),
                  ],
                  onChanged: (v) => setState(() => _mealType = v!),
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}
