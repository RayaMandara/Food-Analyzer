import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/nutrition.dart';

/// Injectable edge-function invoker (seam for tests — no live Supabase needed).
typedef EdgeInvoke = Future<FunctionResponse> Function(
  String name, {
  Map<String, dynamic>? body,
});

/// Client for the two Edge Functions that hold the secret MiMo key.
/// This class NEVER sees the MiMo key — it only calls our own functions.
class MimoApi {
  MimoApi({SupabaseClient? client, this.invoke}) : _clientParam = client;

  final SupabaseClient? _clientParam;

  /// Test seam; when null, real Supabase functions are used.
  final EdgeInvoke? invoke;

  // Lazy so tests that inject [invoke] never touch Supabase.instance.
  SupabaseClient get _client => _clientParam ?? Supabase.instance.client;

  Future<Map<String, dynamic>> _post(
    String name,
    Map<String, dynamic> body,
  ) async {
    final fn = invoke;
    final FunctionResponse res = fn != null
        ? await fn(name, body: body)
        : await _client.functions.invoke(name, body: body);
    final data = res.data;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw Exception('Respons tidak valid dari $name');
  }

  /// Photo → nutrition **preview** (does NOT write to the meal log).
  Future<NutritionAnalysis> analyze({
    required Uint8List imageBytes,
    required String mimeType,
  }) async {
    final data = await _post('analyze', {
      'image_base64': base64Encode(imageBytes),
      'mime_type': mimeType,
    });
    return NutritionAnalysis.fromJson(data);
  }

  /// Sends a chat message (context built server-side) → coach reply.
  Future<String> chat({
    required String text,
    Uint8List? imageBytes,
    String? mimeType,
  }) async {
    final body = <String, dynamic>{'text': text};
    if (imageBytes != null) body['image_base64'] = base64Encode(imageBytes);
    if (mimeType != null) body['mime_type'] = mimeType;
    final data = await _post('chat', body);
    return (data['reply'] as String?) ?? '';
  }
}
