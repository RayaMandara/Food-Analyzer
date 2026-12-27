import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/profile.dart';

class ProfileRepository {
  ProfileRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _uid => _client.auth.currentUser!.id;

  /// Returns the profile row, or null if none exists yet.
  Future<Profile?> get() async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('user_id', _uid)
        .maybeSingle();
    if (row == null) return null;
    return Profile.fromJson(row);
  }

  Future<void> updateZone(String zone) async {
    await _client
        .from('profiles')
        .update({'timezone': zone})
        .eq('user_id', _uid);
  }

  Future<Profile> upsert(Profile profile) async {
    final json = profile.toJson()..['user_id'] = _uid;
    final row = await _client.from('profiles').upsert(json).select().single();
    return Profile.fromJson(row);
  }
}
