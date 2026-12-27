import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Uploads meal photos to the private `meal-photos` bucket under `<uid>/...`.
class StorageService {
  StorageService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Uploads [bytes] and returns the storage path (usable as `photo_url`).
  Future<String> uploadMealPhoto(Uint8List bytes, String ext) async {
    final uid = _client.auth.currentUser!.id;
    final path = '$uid/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('meal-photos').uploadBinary(path, bytes);
    return path;
  }

  /// Public-ish URL for a stored path (still access-controlled by RLS).
  String getPublicUrl(String path) =>
      _client.storage.from('meal-photos').getPublicUrl(path);
}
