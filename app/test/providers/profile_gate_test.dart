import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_analyzer/app.dart';
import 'package:food_analyzer/models/profile.dart';
import 'package:food_analyzer/providers/repository_providers.dart';
import 'package:food_analyzer/screens/profile/profile_screen.dart';
import 'package:food_analyzer/screens/shell/home_shell.dart';
import 'package:food_analyzer/services/meal_repository.dart';
import 'package:food_analyzer/services/profile_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _ProfileRepo extends Mock implements ProfileRepository {}

class _MealRepo extends Mock implements MealRepository {}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  testWidgets(
    'ProfileGate goes straight to HomeShell when Supabase profile is already complete',
    (tester) async {
      final profileRepo = _ProfileRepo();
      final mealRepo = _MealRepo();
      when(() => profileRepo.get()).thenAnswer(
        (_) async => Profile.fromJson({
          'user_id': 'u1',
          'display_name': 'Raya',
          'sex': 'male',
          'birth_date': '2008-01-01',
          'height_cm': 170,
          'weight_kg': 85,
          'goal': 'lose_weight',
          'activity_level': 'moderate',
          'target_source': 'ai',
          'daily_calorie_target': 2100,
        }),
      );
      when(() => mealRepo.listInRange(any(), any())).thenAnswer((_) async => []);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(profileRepo),
            mealRepositoryProvider.overrideWithValue(mealRepo),
          ],
          child: const MaterialApp(home: ProfileGate(uid: 'u1')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomeShell), findsOneWidget);
      expect(find.byType(ProfileScreen), findsNothing);
    },
  );

  testWidgets(
    'ProfileGate shows ProfileScreen setup when Supabase profile is missing',
    (tester) async {
      final profileRepo = _ProfileRepo();
      when(() => profileRepo.get()).thenAnswer((_) async => null);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            profileRepositoryProvider.overrideWithValue(profileRepo),
          ],
          child: const MaterialApp(home: ProfileGate(uid: 'u2')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.byType(HomeShell), findsNothing);
    },
  );
}
