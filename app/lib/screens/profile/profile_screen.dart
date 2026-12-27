import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/profile.dart';
import '../../providers/profile_provider.dart';
import '../../services/reminder_service.dart';

const _activityOptions = <String, String>{
  'sedentary': 'Sedentary (jarang olahraga)',
  'light': 'Light (olahraga ringan)',
  'moderate': 'Moderate (olahraga sedang)',
  'active': 'Active (olahraga rutin)',
  'very_active': 'Very Active (olahraga berat)',
};

const _goalOptions = <String, String>{
  'lose_weight': 'Turun berat',
  'maintain': 'Jaga berat',
  'gain_muscle': 'Naik massa otot',
};

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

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
  final _timezone = TextEditingController(text: 'Asia/Jakarta');

  String _sex = 'male';
  String _activity = 'moderate';
  String _goal = 'maintain';
  String _targetSource = 'auto';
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
    _height.dispose();
    _weight.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _timezone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final profile = await ref.read(profileProvider.future);
    if (profile == null || !mounted) return;
    setState(() {
      _sex = profile.sex ?? 'male';
      _activity = profile.activityLevel;
      _goal = profile.goal;
      _targetSource = profile.targetSource;
      _birthDate = profile.birthDate;
      _timezone.text = profile.timezone;
      if (profile.heightCm != null) {
        _height.text = profile.heightCm!.toStringAsFixed(0);
      }
      if (profile.weightKg != null) {
        _weight.text = profile.weightKg!.toStringAsFixed(0);
      }
      _calories.text = profile.dailyCalorieTarget.toString();
      _protein.text = profile.proteinTargetG.toStringAsFixed(0);
      _carbs.text = profile.carbsTargetG.toStringAsFixed(0);
      _fat.text = profile.fatTargetG.toStringAsFixed(0);
    });
  }

  Future<void> _save() async {
    final existing = ref.read(profileProvider).valueOrNull;
    final height = double.tryParse(_height.text);
    final weight = double.tryParse(_weight.text);

    if (height == null || weight == null || _birthDate == null) {
      setState(() => _message = 'Lengkapi tinggi, berat, dan tanggal lahir.');
      return;
    }

    setState(() {
      _loading = true;
      _message = null;
    });

    final profile = Profile(
      userId: existing?.userId ?? '',
      displayName: existing?.displayName,
      timezone: _timezone.text.trim().isEmpty
          ? 'Asia/Jakarta'
          : _timezone.text.trim(),
      sex: _sex,
      birthDate: _birthDate,
      heightCm: height,
      weightKg: weight,
      activityLevel: _activity,
      goal: _goal,
      dailyCalorieTarget: int.tryParse(_calories.text) ?? 0,
      proteinTargetG: double.tryParse(_protein.text) ?? 0,
      carbsTargetG: double.tryParse(_carbs.text) ?? 0,
      fatTargetG: double.tryParse(_fat.text) ?? 0,
      targetSource: _targetSource,
    );

    try {
      await ref.read(profileProvider.notifier).save(profile);
      if (mounted) setState(() => _message = 'Tersimpan ✓');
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
          _timezone.text.trim().isEmpty ? 'Asia/Jakarta' : _timezone.text.trim(),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // --- Body data ---
          _Section(title: 'Data Diri', children: [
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
              items: const {'male': 'Laki-laki', 'female': 'Perempuan'},
              onChanged: (v) => setState(() => _sex = v!),
            ),
            const SizedBox(height: 12),
            _numberField(controller: _height, label: 'Tinggi (cm)'),
            const SizedBox(height: 12),
            _numberField(controller: _weight, label: 'Berat (kg)'),
          ]),
          const SizedBox(height: 16),

          // --- Activity & goal ---
          _Section(title: 'Aktivitas & Goal', children: [
            _dropdown(
              label: 'Tingkat aktivitas',
              value: _activity,
              items: _activityOptions,
              onChanged: (v) => setState(() => _activity = v!),
            ),
            const SizedBox(height: 12),
            _dropdown(
              label: 'Goal',
              value: _goal,
              items: _goalOptions,
              onChanged: (v) => setState(() => _goal = v!),
            ),
            const SizedBox(height: 12),
            _textField(
              controller: _timezone,
              label: 'Zona waktu (IANA)',
            ),
          ]),
          const SizedBox(height: 16),

          // --- Targets ---
          _Section(title: 'Target', children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'auto', label: Text('Otomatis')),
                ButtonSegment(value: 'manual', label: Text('Manual')),
              ],
              selected: {_targetSource},
              onSelectionChanged: (s) =>
                  setState(() => _targetSource = s.first),
            ),
            const SizedBox(height: 12),
            if (_targetSource == 'auto')
              Text(
                'Target dihitung otomatis dari data diri saat menyimpan.',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else ...[
              _numberField(controller: _calories, label: 'Kalori (kkal)'),
              const SizedBox(height: 12),
              _numberField(controller: _protein, label: 'Protein (g)'),
              const SizedBox(height: 12),
              _numberField(controller: _carbs, label: 'Karbo (g)'),
              const SizedBox(height: 12),
              _numberField(controller: _fat, label: 'Lemak (g)'),
            ],
          ]),
          const SizedBox(height: 16),

          // --- Reminders ---
          _Section(title: 'Pengingat Makan', children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Aktifkan pengingat harian'),
              subtitle: const Text('Sarapan, makan siang, makan malam'),
              value: _remindersEnabled,
              onChanged: _toggleReminders,
            ),
          ]),
          const SizedBox(height: 20),

          if (_message != null) ...[
            Text(_message!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
          ],
          FilledButton(
            onPressed: _loading ? null : _save,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Simpan'),
          ),
          const SizedBox(height: 24),
        ],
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
          border: const OutlineInputBorder(),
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
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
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
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
  }) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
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
