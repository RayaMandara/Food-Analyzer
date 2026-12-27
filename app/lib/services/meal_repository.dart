import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/meal.dart';

/// CRUD for `meals`. Nutrition fields are the per-1-portion **base**; only
/// `portion` changes on correction (never re-multiply stored values).
class MealRepository {
  MealRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  /// Meals whose `logged_at` falls in the half-open UTC range `[start, end)`.
  Future<List<Meal>> listInRange(DateTime start, DateTime end) async {
    final rows = await _client
        .from('meals')
        .select()
        .gte('logged_at', start.toUtc().toIso8601String())
        .lt('logged_at', end.toUtc().toIso8601String())
        .order('logged_at', ascending: true);
    return (rows as List)
        .map((r) => Meal.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  /// Inserts a meal, stamping `user_id` and `logged_at` (if unset).
  Future<Meal> insert(Meal meal) async {
    final json = meal.toJson()
      ..['user_id'] = _uid
      ..['logged_at'] = (meal.loggedAt.toUtc().toIso8601String());
    final row = await _client.from('meals').insert(json).select().single();
    return Meal.fromJson(row);
  }

  /// Updates ONLY the portion (base nutrition stays untouched).
  Future<void> updatePortion(String id, double portion) async {
    await _client
        .from('meals')
        .update({'portion': portion}).eq('id', id);
  }

  Future<void> delete(String id) async {
    await _client.from('meals').delete().eq('id', id);
  }
}
