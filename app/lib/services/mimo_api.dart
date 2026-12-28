import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/nutrition.dart';
import '../models/profile.dart';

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
    String caption = '',
  }) async {
    final data = await _post('analyze', {
      'image_base64': base64Encode(imageBytes),
      'mime_type': mimeType,
      if (caption.isNotEmpty) 'caption': caption,
    });
    return NutritionAnalysis.fromJson(data);
  }

  Future<({String text, bool remember, bool targetsUpdated})> chat({
    required String text,
    Map<String, dynamic> memory = const {},
  }) async {
    // Older servers reject this field instead of saving a local turn remotely.
    final data = await _post('chat', {'local_text': text, 'memory': memory});
    final reply = (data['reply'] as String?)?.trim() ?? '';
    if (reply.isEmpty) throw StateError('Empty reply');
    return (
      text: reply,
      remember: data['blocked'] != true,
      targetsUpdated: data['targets_updated'] == true,
    );
  }

  /// Computes daily calorie, macro, and sugar limits via Coach AI.
  Future<({
    int calories,
    double proteinG,
    double carbsG,
    double fatG,
    double sugarG,
    String note,
    String source,
  })> calculateTargets(Profile profile) async {
    final data = await _post('chat', {
      'mode': 'calculate_targets',
      'profile': {
        'goal': profile.goal,
        'sex': profile.sex,
        'birth_date': profile.birthDate?.toIso8601String().split('T').first,
        'height_cm': profile.heightCm,
        'weight_kg': profile.weightKg,
        'activity_level': profile.activityLevel,
      },
    });
    double positive(String key) {
      final v = (data[key] as num?)?.toDouble();
      if (v == null || !v.isFinite || v <= 0) {
        throw FormatException('Target $key tidak valid');
      }
      return v;
    }

    return (
      calories: positive('daily_calorie_target').round(),
      proteinG: positive('protein_target_g'),
      carbsG: positive('carbs_target_g'),
      fatG: positive('fat_target_g'),
      sugarG: positive('sugar_target_g'),
      note: (data['note'] as String?)?.trim() ?? '',
      source: data['source'] == 'ai' ? 'ai' : 'auto',
    );
  }
}
