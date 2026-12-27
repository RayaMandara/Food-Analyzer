import 'package:flutter_timezone/flutter_timezone.dart';

import '../../providers/activity_provider.dart';

import 'package:image_picker/image_picker.dart';

import '../../portrait.dart';
import '../../providers/repository_providers.dart';
import '../../providers/today_provider.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/profile.dart';
import '../../providers/profile_provider.dart';
import '../../services/reminder_service.dart';

const _activityOptions = <String, String>{
  'sedentary': 'Jarang berolahraga',
  'light': 'Aktivitas ringan',
  'moderate': 'Aktivitas sedang',
  'active': 'Aktif setiap hari',
  'very_active': 'Sangat aktif',
};

const _goalOptions = <String, String>{
  'regular': 'Makan lebih teratur',
  'variety': 'Menu lebih beragam',
  'fitness': 'Menjaga kebugaran',
  'lose_weight': 'Turun berat',
  'maintain': 'Jaga berat',
  'gain_muscle': 'Naik massa otot',
};

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, this.onComplete});
  final Future<void> Function()? onComplete;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _calories = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  final _sugar = TextEditingController();
  final _timezone = TextEditingController(text: 'Asia/Jakarta');

  String _sex = '';
  String _activity = 'moderate';
  String _goal = 'regular';
  final _name = TextEditingController();
  int step = 0;
  bool get setup => widget.onComplete != null;
  DateTime? _birthDate;
  bool _loading = false;
  bool _remindersEnabled = false;
  String? _message;
  final _reminders = ReminderService();

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _name.dispose();
    _height.dispose();
    _weight.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _sugar.dispose();
    _timezone.dispose();
    super.dispose();
  }

  bool _changing = false;
  Future<void> _changePhoto() async {
    if (_changing) return;
    setState(() => _changing = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final storage = ref.read(storageServiceProvider);
      final bytes = await file.readAsBytes();
      await storage.changeAvatar(
        bytes,
        file.mimeType ??
            (file.path.toLowerCase().endsWith('.png')
                ? 'image/png'
                : 'image/jpeg'),
      );
      if (mounted) ref.invalidate(avatarProvider);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto belum tersimpan. Coba pilih foto lain.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  Future<void> _load() async {
    final profile = await ref
        .read(profileProvider.future)
        .catchError((_) => null);
    if (!mounted) return;
    final current = ref.read(nicknameProvider);
    _name.text = current == 'Kamu' ? '' : current;
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      if (!mounted) return;
      _timezone.text = zone.identifier;
    } catch (_) {}

    if (profile == null || !mounted) return;
    setState(() {
      _sex = profile.sex ?? '';
      _activity = profile.activityLevel;
      _goal = _goalOptions.containsKey(profile.goal) ? profile.goal : 'regular';

      _birthDate = profile.birthDate;

      if (profile.heightCm != null) {
        _height.text = profile.heightCm!.toString();
      }
      if (profile.weightKg != null) {
        _weight.text = profile.weightKg!.toString();
      }
      if (profile.targetSource == "manual") {
        _calories.text = profile.dailyCalorieTarget > 0
            ? profile.dailyCalorieTarget.toString()
            : '';
        _protein.text = profile.proteinTargetG > 0
            ? profile.proteinTargetG.toString()
            : '';
        _carbs.text = profile.carbsTargetG > 0
            ? profile.carbsTargetG.toString()
            : '';
        _fat.text = profile.fatTargetG > 0 ? profile.fatTargetG.toString() : '';
        _sugar.text = profile.sugarTargetG > 0
            ? profile.sugarTargetG.toString()
            : '';
      } else {
        _calories.clear();
        _protein.clear();
        _carbs.clear();
        _fat.clear();
        _sugar.clear();
      }
    });
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Chat dan foto tetap tersimpan di HP ini. Masuk lagi dengan akun yang sama untuk membukanya.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _loading = true);
    try {
      await ref.read(authRepositoryProvider).signOut();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Belum bisa keluar. Coba lagi.')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final existing = ref.read(profileProvider).valueOrNull;
    final manualFields = [_calories, _protein, _carbs, _fat, _sugar];
    if (manualFields.any((c) {
      if (c.text.trim().isEmpty) return false;
      final v = double.tryParse(c.text.replaceAll(',', '.'));
      return v == null ||
          !v.isFinite ||
          v < 0 ||
          (c == _calories && int.tryParse(c.text) == null);
    })) {
      setState(
        () => _message =
            'Periksa target. Gunakan angka positif dan kalori dalam bilangan bulat.',
      );
      return;
    }
    final hasManualTarget =
        !setup && manualFields.any((c) => c.text.trim().isNotEmpty);
    final height = double.tryParse(_height.text.replaceAll(',', '.'));
    final weight = double.tryParse(_weight.text.replaceAll(',', '.'));

    if (_sex.isEmpty ||
        _name.text.trim().isEmpty ||
        height == null ||
        !height.isFinite ||
        height <= 0 ||
        weight == null ||
        !weight.isFinite ||
        weight <= 0 ||
        _birthDate == null) {
      setState(() => _message = 'Lengkapi tinggi, berat, dan tanggal lahir.');
      return;
    }

    setState(() {
      _loading = true;
      _message = null;
    });

    final profile = Profile(
      userId: existing?.userId ?? '',
      displayName: _name.text.trim(),
      timezone: _timezone.text.trim().isEmpty
          ? 'Asia/Jakarta'
          : _timezone.text.trim(),
      sex: _sex,
      birthDate: _birthDate,
      heightCm: height,
      weightKg: weight,
      activityLevel: _activity,
      goal: _goal,
      dailyCalorieTarget: hasManualTarget
          ? int.tryParse(_calories.text) ?? 0
          : existing?.dailyCalorieTarget ?? 0,
      proteinTargetG: hasManualTarget
          ? double.tryParse(_protein.text.replaceAll(',', '.')) ?? 0
          : existing?.proteinTargetG ?? 0,
      carbsTargetG: hasManualTarget
          ? double.tryParse(_carbs.text.replaceAll(',', '.')) ?? 0
          : existing?.carbsTargetG ?? 0,
      fatTargetG: hasManualTarget
          ? double.tryParse(_fat.text.replaceAll(',', '.')) ?? 0
          : existing?.fatTargetG ?? 0,
      sugarTargetG: hasManualTarget
          ? double.tryParse(_sugar.text.replaceAll(',', '.')) ?? 0
          : existing?.sugarTargetG ?? 0,
      targetSource: hasManualTarget ? 'manual' : 'auto',
    );

    try {
      await ref.read(profileProvider.notifier).save(profile);
      final saved = ref.read(profileProvider).valueOrNull;
      if (mounted && setup) {
        await widget.onComplete!();
        return;
      }
      if (mounted) {
        ref.invalidate(todayProvider);
        ref.invalidate(exerciseProvider);
        setState(
          () => _message = saved?.targetSource == 'ai'
              ? 'Profil tersimpan. Batas harian diperbarui oleh Coach.'
              : saved?.targetSource == 'manual'
              ? 'Profil dan target manual tersimpan.'
              : 'Profil tersimpan. Batas dihitung dari rumus dasar.',
        );
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'Gagal menyimpan.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleReminders(bool enabled) async {
    setState(() => _remindersEnabled = enabled);
    try {
      if (enabled) {
        await _reminders.init();
        await _reminders.scheduleDaily(
          const ReminderTimes(),
          _timezone.text.trim().isEmpty
              ? 'Asia/Jakarta'
              : _timezone.text.trim(),
        );
      } else {
        await _reminders.cancelAll();
      }
    } catch (_) {
      if (mounted) setState(() => _remindersEnabled = !enabled);
    }
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(now.year - 100),
      lastDate: now,
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    return Scaffold(
      appBar: AppBar(
        title: Text(setup ? 'Langkah ${step + 1} dari 3' : 'Profil'),
        actions: [
          IconButton(
            tooltip: 'Keluar akun',
            onPressed: _loading || _changing ? null : _logout,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
        leading: setup && step > 0
            ? BackButton(
                onPressed: () => setState(() {
                  step--;
                  _message = null;
                }),
              )
            : null,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
            children: [
              if (setup) ...[
                TweenAnimationBuilder<double>(
                  duration: duration,
                  tween: Tween(begin: 0, end: (step + 1) / 3),
                  builder: (_, v, _) => LinearProgressIndicator(
                    value: v,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 24),
                AnimatedSwitcher(
                  duration: duration,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(
                      scale: Tween(begin: .94, end: 1.0).animate(a),
                      alignment: Alignment.centerLeft,
                      child: child,
                    ),
                  ),
                  child: Align(
                    key: ValueKey(step),
                    alignment: Alignment.centerLeft,
                    child: Text(
                      [
                        'Kenalan dulu, yuk',
                        'Tentang kamu',
                        'Rutinitas dan tujuan',
                      ][step],
                      style: type.headlineMedium,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (!setup || step == 0) ...[
                Center(
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      const Portrait(radius: 48),
                      IconButton.filled(
                        tooltip: 'Pilih foto profil',
                        onPressed: _changing ? null : _changePhoto,
                        icon: const Icon(Icons.photo_camera_outlined),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    _changing ? 'Mengunggah foto…' : 'Foto profil opsional',
                    style: type.bodySmall,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 32,
                  decoration: const InputDecoration(
                    labelText: 'Nama panggilan',
                    helperText: 'Coach akan memanggilmu dengan nama ini.',
                  ),
                ),
                const SizedBox(height: 18),
              ],
              if (!setup || step == 1) ...[
                _Section(
                  title: 'Data diri',
                  children: [
                    _dateField(
                      label: 'Tanggal lahir',
                      value: _birthDate == null
                          ? null
                          : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}',
                      onTap: _pickBirthDate,
                    ),
                    const SizedBox(height: 12),
                    _dropdown(
                      label: 'Jenis kelamin',
                      value: _sex,
                      items: const {
                        '': 'Pilih jenis kelamin',
                        'male': 'Laki-laki',
                        'female': 'Perempuan',
                      },
                      onChanged: (v) => setState(() => _sex = v!),
                    ),
                    const SizedBox(height: 12),
                    _numberField(controller: _height, label: 'Tinggi (cm)'),
                    const SizedBox(height: 12),
                    _numberField(controller: _weight, label: 'Berat (kg)'),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (!setup || step == 2) ...[
                _Section(
                  title: 'Keseharian',
                  children: [
                    _dropdown(
                      label: 'Tingkat aktivitas',
                      value: _activity,
                      items: _activityOptions,
                      onChanged: (v) => setState(() => _activity = v!),
                    ),
                    const SizedBox(height: 12),
                    _dropdown(
                      label: 'Tujuan',
                      value: _goal,
                      items: _goalOptions,
                      onChanged: (v) => setState(() => _goal = v!),
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        Icon(Icons.schedule, size: 18),
                        SizedBox(width: 8),
                        Expanded(child: Text('Zona waktu mengikuti HP')),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (!setup) ...[
                _ActiveTargetCard(profile: ref.watch(profileProvider).valueOrNull),
                const SizedBox(height: 12),
                ExpansionTile(
                  title: const Text('Atur target manual (opsional)'),
                  subtitle: const Text(
                    'Kosongkan semua kolom agar Coach menghitung ulang otomatis saat profil disimpan.',
                  ),
                  childrenPadding: const EdgeInsets.all(14),
                  children: [
                    _numberField(controller: _calories, label: 'Kalori (kkal)'),
                    const SizedBox(height: 12),
                    _numberField(controller: _protein, label: 'Protein (g)'),
                    const SizedBox(height: 12),
                    _numberField(controller: _carbs, label: 'Karbo (g)'),
                    const SizedBox(height: 12),
                    _numberField(controller: _fat, label: 'Lemak (g)'),
                    const SizedBox(height: 12),
                    _numberField(controller: _sugar, label: 'Gula (g)'),
                  ],
                ),
                const SizedBox(height: 12),
                _Section(
                  title: 'Pengingat Makan',
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aktifkan pengingat harian'),
                      subtitle: const Text('Sarapan, makan siang, makan malam'),
                      value: _remindersEnabled,
                      onChanged: _toggleReminders,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
              if (setup && step == 2)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Coach otomatis menghitung batas kalori, protein, karbo, lemak, dan gula saat disimpan.',
                  ),
                ),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_message!),
                ),
              FilledButton(
                onPressed: _loading || _changing
                    ? null
                    : () {
                        FocusScope.of(context).unfocus();
                        if (_name.text.trim().isEmpty) {
                          setState(() => _message = 'Isi nama panggilanmu.');
                          return;
                        }
                        if (setup && step < 2) {
                          if (step == 1 &&
                              (_sex.isEmpty ||
                                  _birthDate == null ||
                                  [_height, _weight].any((c) {
                                    final v = double.tryParse(
                                      c.text.replaceAll(',', '.'),
                                    );
                                    return v == null || v <= 0 || !v.isFinite;
                                  }))) {
                            setState(
                              () => _message = 'Lengkapi jenis kelamin, tanggal lahir, tinggi, dan berat.',
                            );
                            return;
                          }
                          setState(() {
                            step++;
                            _message = null;
                          });
                          return;
                        }
                        _save();
                      },
                child: Text(
                  _loading
                      ? 'Menghitung batas & menyimpan…'
                      : setup
                      ? (step == 2 ? 'Simpan dan buka Coach' : 'Lanjut')
                      : 'Simpan perubahan',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dateField({
    required String label,
    required String? value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,

          suffixIcon: const Icon(Icons.calendar_today),
        ),
        child: Text(value ?? 'Pilih tanggal'),
      ),
    );
  }

  Widget _dropdown({
    required String label,
    required String value,
    required Map<String, String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: [
            for (final e in items.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _numberField({
    required TextEditingController controller,
    required String label,
  }) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
    );
  }
}

class _ActiveTargetCard extends StatelessWidget {
  const _ActiveTargetCard({required this.profile});
  final Profile? profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    if (p == null || p.dailyCalorieTarget <= 0) {
      return const _Section(
        title: 'Batas harian aktif',
        children: [
          Text(
            'Simpan profil untuk menghitung batas harian kalori, protein, karbo, lemak, dan gula dari Coach.',
          ),
        ],
      );
    }
    final sourceLabel = switch (p.targetSource) {
      'ai' => 'Dihitung otomatis oleh Coach',
      'manual' => 'Diatur manual',
      _ => 'Dihitung dari rumus dasar',
    };
    final rows = [
      ('Kalori', '${p.dailyCalorieTarget} kkal'),
      ('Protein', '${p.proteinTargetG.round()} g'),
      ('Karbo', '${p.carbsTargetG.round()} g'),
      ('Lemak', '${p.fatTargetG.round()} g'),
      ('Gula', '${p.sugarTargetG.round()} g'),
    ];
    return _Section(
      title: 'Batas harian aktif',
      children: [
        Text(sourceLabel, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            for (final row in rows)
              Text(
                '${row.$1}: ${row.$2}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
          ],
        ),
        if (p.targetNote != null && p.targetNote!.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(p.targetNote!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}
