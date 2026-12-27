import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/services/mimo_api.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  final bytes = Uint8List.fromList([1, 2, 3]);

  group('MimoApi.analyze', () {
    test('invokes analyze function and parses preview (no meal insert)', () async {
      final invoked = <String>[];
      Future<FunctionResponse> fake(
        String name, {
        Map<String, dynamic>? body,
      }) async {
        invoked.add(name);
        return FunctionResponse(status: 200, data: {
          'name': 'Nasi goreng',
          'portion_estimate': 1,
          'calories': 530,
          'protein_g': 15,
          'carbs_g': 68,
          'fat_g': 20,
          'fiber_g': 3,
          'sugar_g': 4,
          'sodium_mg': 900,
          'photo_url': 'u1/p.jpg',
          'coach_note': 'tinggal 760 kkal',
        });
      }

      final api = MimoApi(invoke: fake);
      final result =
          await api.analyze(imageBytes: bytes, mimeType: 'image/jpeg');

      expect(invoked, ['analyze']); // only analyze, no meals insert
      expect(result.name, 'Nasi goreng');
      expect(result.perPortion.calories, 530);
      expect(result.perPortion.proteinG, 15);
      expect(result.photoUrl, 'u1/p.jpg');
      expect(result.coachNote, 'tinggal 760 kkal');
      expect(result.portionEstimate, 1);
    });

    test('passes base64 image and mime in the body', () async {
      Map<String, dynamic>? seen;
      Future<FunctionResponse> fake(
        String name, {
        Map<String, dynamic>? body,
      }) async {
        seen = body;
        return FunctionResponse(status: 200, data: {'name': 'x'});
      }

      final api = MimoApi(invoke: fake);
      await api.analyze(imageBytes: bytes, mimeType: 'image/png');

      expect(seen!['mime_type'], 'image/png');
      expect(seen!['image_base64'], isA<String>());
    });
  });

  group('MimoApi.chat', () {
    test('invokes chat function and returns reply string', () async {
      Future<FunctionResponse> fake(
        String name, {
        Map<String, dynamic>? body,
      }) async {
        expect(name, 'chat');
        expect(body!['text'], 'hai');
        return FunctionResponse(status: 200, data: {
          'reply': 'Halo! Sudah 1240 kkal hari ini.',
          'user_message_id': 'u',
          'assistant_message_id': 'a',
        });
      }

      final api = MimoApi(invoke: fake);
      final reply = await api.chat(text: 'hai');
      expect(reply, 'Halo! Sudah 1240 kkal hari ini.');
    });
  });
}
