import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../providers/today_provider.dart';
import '../../logic/date_utils.dart';
import '../../models/meal.dart';
import '../../models/nutrition.dart';
import '../../providers/repository_providers.dart';

/// Manual food entry — fallback when photo fails.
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
  final _sugar = TextEditingController();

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
    _sugar.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final meal = Meal(
      id: '',
      name: _name.text.trim(),
      mealType: _mealType,
      portion: 1,
      perPortion: Nutrition(
        calories: _parse(_calories.text)!,
        proteinG: _parse(_protein.text) ?? 0,
        carbsG: _parse(_carbs.text) ?? 0,
        fatG: _parse(_fat.text) ?? 0,
        fiberG: 0,
        sugarG: _parse(_sugar.text) ?? 0,
        sodiumMg: 0,
      ),
      loggedAt: DateTime.now(),
      source: 'manual',
    );

    try {
      await ref.read(mealRepositoryProvider).insert(meal);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      final message = switch (error) {
        PostgrestException(code: '42501') =>
          'Akses ditolak. Periksa akun yang sedang digunakan.',
        PostgrestException(code: 'PGRST301') =>
          'Sesi berakhir. Silakan masuk lagi.',
        _ => 'Makanan belum tersimpan. Periksa koneksi lalu coba lagi.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (!mounted) return;
    ref.invalidate(todayProvider);
    Navigator.of(context).pop(meal.name);
  }

  double? _parse(String value) {
    final n = double.tryParse(value.trim().replaceAll(',', '.'));
    return n != null && n.isFinite && n >= 0 ? n : null;
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null;

  String? _number(String? v) {
    if (v == null || v.trim().isEmpty) return 'Wajib diisi';
    return _parse(v) == null ? 'Angka ≥ 0' : null;
  }

  String? _optionalNumber(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return _parse(v) == null ? 'Angka ≥ 0' : null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah makanan')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.restaurant_rounded),
                  labelText: 'Nama makanan',
                ),
                validator: _required,
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _calories,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.local_fire_department_rounded),
                  labelText: 'Kalori (kkal) per porsi',
                ),
                validator: _number,
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final fieldWidth = constraints.maxWidth < 360
                      ? constraints.maxWidth
                      : (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 12,
                    children: [
                      for (final field in [
                        (_protein, 'Protein (g)'),
                        (_carbs, 'Karbo (g)'),
                        (_fat, 'Lemak (g)'),
                        (_sugar, 'Gula (g)'),
                      ])
                        SizedBox(
                          width: fieldWidth,
                          child: TextFormField(
                            controller: field.$1,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(labelText: field.$2),
                            validator: _optionalNumber,
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonHideUnderline(
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Waktu makan'),
                  child: DropdownButton<String>(
                    value: _mealType,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: 'breakfast', child: Text('Pagi')),
                      DropdownMenuItem(value: 'lunch', child: Text('Siang')),
                      DropdownMenuItem(value: 'dinner', child: Text('Malam')),
                      DropdownMenuItem(value: 'snack', child: Text('Camilan')),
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
      ),
    );
  }
}
