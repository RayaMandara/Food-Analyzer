import 'package:supabase_flutter/supabase_flutter.dart';

class ExerciseEntry {
  const ExerciseEntry({
    required this.id,
    required this.name,
    required this.durationMin,
    required this.caloriesBurned,
    required this.loggedAt,
  });

  final String id;
  final String name;
  final double durationMin;
  final double caloriesBurned;
  final DateTime loggedAt;

  factory ExerciseEntry.fromJson(Map<String, dynamic> json) => ExerciseEntry(
        id: (json['id'] ?? '') as String,
        name: (json['name'] ?? '') as String,
        durationMin: (json['duration_min'] as num?)?.toDouble() ?? 0,
        caloriesBurned: (json['calories_burned'] as num?)?.toDouble() ?? 0,
        loggedAt: json['logged_at'] != null
            ? DateTime.parse(json['logged_at'] as String)
            : DateTime.now(),
      );
}

class ExerciseRepository {
  ExerciseRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  Future<void> add({
    required String name,
    required double durationMin,
    required double caloriesBurned,
  }) async {
    await _client.from('exercise_logs').insert({
      'user_id': _uid,
      'name': name,
      'duration_min': durationMin,
      'calories_burned': caloriesBurned,
    });
  }

  Future<List<ExerciseEntry>> listInRange(DateTime start, DateTime end) async {
    final rows = await _client
        .from('exercise_logs')
        .select()
        .gte('logged_at', start.toUtc().toIso8601String())
        .lt('logged_at', end.toUtc().toIso8601String())
        .order('logged_at', ascending: true);
    return (rows as List)
        .map((r) => ExerciseEntry.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> delete(String id) async {
    await _client.from('exercise_logs').delete().eq('id', id);
  }
}
