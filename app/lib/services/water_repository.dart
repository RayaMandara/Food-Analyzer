import 'package:supabase_flutter/supabase_flutter.dart';

class WaterEntry {
  const WaterEntry({
    required this.id,
    required this.amountMl,
    required this.loggedAt,
  });

  final String id;
  final double amountMl;
  final DateTime loggedAt;

  factory WaterEntry.fromJson(Map<String, dynamic> json) => WaterEntry(
        id: (json['id'] ?? '') as String,
        amountMl: (json['amount_ml'] as num?)?.toDouble() ?? 0,
        loggedAt: json['logged_at'] != null
            ? DateTime.parse(json['logged_at'] as String)
            : DateTime.now(),
      );
}

class WaterRepository {
  WaterRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  Future<void> add(double amountMl) async {
    await _client.from('water_logs').insert({
      'user_id': _uid,
      'amount_ml': amountMl,
    });
  }

  Future<List<WaterEntry>> listInRange(DateTime start, DateTime end) async {
    final rows = await _client
        .from('water_logs')
        .select()
        .gte('logged_at', start.toUtc().toIso8601String())
        .lt('logged_at', end.toUtc().toIso8601String())
        .order('logged_at', ascending: true);
    return (rows as List)
        .map((r) => WaterEntry.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> delete(String id) async {
    await _client.from('water_logs').delete().eq('id', id);
  }
}
