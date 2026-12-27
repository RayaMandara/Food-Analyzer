import 'package:food_analyzer/services/auth_repository.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/models/profile.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/services/mimo_api.dart';
import 'package:food_analyzer/services/profile_repository.dart';
import 'package:food_analyzer/portrait.dart';
import 'package:food_analyzer/screens/profile/profile_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Repo extends Mock implements ProfileRepository {}

class _Auth extends Mock implements AuthRepository {}

void main() {
  testWidgets('logout asks first and calls signOut only on confirmation', (
    tester,
  ) async {
    final auth = _Auth();
    when(() => auth.signOut()).thenAnswer((_) async {});
    final repo = _Repo();
    when(() => repo.get()).thenAnswer((_) async => null);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          profileRepositoryProvider.overrideWithValue(repo),
          nicknameProvider.overrideWithValue('Raya'),
          avatarProvider.overrideWith((_) async => null),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    for (final action in ['Batal', 'Keluar']) {
      await tester.tap(find.byTooltip('Keluar akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      if (action == 'Batal') {
        verifyNever(() => auth.signOut());
      }
    }
    verify(() => auth.signOut()).called(1);
  });
  testWidgets(
    'profile steps prefill an existing account and finish only after save',
    (tester) async {
      const channel = MethodChannel('flutter_timezone');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => 'Asia/Makassar',
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final repo = _Repo();
      final profile = Profile.fromJson({
        'user_id': 'u',
        'display_name': 'Raya',
        'sex': 'female',
        'birth_date': '2001-01-01',
        'height_cm': 160,
        'weight_kg': 55,
        'goal': 'regular',
        'activity_level': 'light',
        'target_source': 'manual',
      });
      registerFallbackValue(profile);
      when(() => repo.get()).thenAnswer((_) async => profile);
      when(
        () => repo.upsert(any()),
      ).thenAnswer((call) async => call.positionalArguments.first as Profile);
      bool done = false;
      final mimo = MimoApi(
        invoke: (_, {body}) async => FunctionResponse(
          status: 200,
          data: {
            'daily_calorie_target': 1700,
            'protein_target_g': 110,
            'carbs_target_g': 180,
            'fat_target_g': 55,
            'sugar_target_g': 32,
            'note': 'Dihitung Coach.',
            'source': 'ai',
          },
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(repo),
            mimoApiProvider.overrideWithValue(mimo),
            nicknameProvider.overrideWithValue('Raya'),
            avatarProvider.overrideWith((_) async => null),
          ],
          child: MaterialApp(
            home: ProfileScreen(
              onComplete: () async {
                done = true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label);
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      expect(find.text('Raya'), findsOneWidget);
      await tap('Lanjut');
      expect(find.text('Data diri'), findsOneWidget);
      await tap('Lanjut');
      expect(
        find.text('Langkah 3 dari 3'),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join(' '),
      );
      expect(done, isFalse);
      await tester.drag(find.byType(ListView), const Offset(0, -250));
      await tester.pumpAndSettle();
      await tap('Simpan dan buka Coach');
      expect(done, isTrue);
      final saved =
          verify(() => repo.upsert(captureAny())).captured.single as Profile;
      expect(saved.displayName, 'Raya');
      expect(saved.timezone, 'Asia/Makassar');
      expect(saved.targetSource, 'ai');
      expect(saved.dailyCalorieTarget, 1700);
      expect(saved.sugarTargetG, 32);
    },
  );
}
