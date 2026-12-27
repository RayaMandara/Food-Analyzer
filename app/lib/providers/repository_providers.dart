import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/auth_repository.dart';
import '../services/chat_repository.dart';
import '../services/exercise_repository.dart';
import '../services/meal_repository.dart';
import '../services/mimo_api.dart';
import '../services/open_food_facts.dart';
import '../services/profile_repository.dart';
import '../services/storage_service.dart';
import '../services/water_repository.dart';

/// App-wide service singletons. Override these in tests with fakes/mocks.
final authRepositoryProvider =
    Provider<AuthRepository>((ref) => AuthRepository());

final mealRepositoryProvider =
    Provider<MealRepository>((ref) => MealRepository());

final profileRepositoryProvider =
    Provider<ProfileRepository>((ref) => ProfileRepository());

final chatRepositoryProvider =
    Provider<ChatRepository>((ref) => ChatRepository());

final storageServiceProvider =
    Provider<StorageService>((ref) => StorageService());

final waterRepositoryProvider =
    Provider<WaterRepository>((ref) => WaterRepository());

final exerciseRepositoryProvider =
    Provider<ExerciseRepository>((ref) => ExerciseRepository());

final mimoApiProvider = Provider<MimoApi>((ref) => MimoApi());

final openFoodFactsProvider =
    Provider<OpenFoodFacts>((ref) => OpenFoodFacts());
