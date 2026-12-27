import 'nutrition.dart';

/// A logged meal. Nutrition columns are the **per-1-portion base**; [portion]
/// is a separate multiplier. Use [totalCalories] (and friends) for real amounts.
class Meal {
  const Meal({
    required this.id,
    required this.name,
    required this.mealType,
    required this.portion,
    required this.perPortion,
    required this.loggedAt,
    this.portionNote,
    this.photoUrl,
    this.source,
  });

  final String id;
  final String name;

  /// `breakfast` | `lunch` | `dinner` | `snack`
  final String mealType;
  final double portion;
  final String? portionNote;
  final String? photoUrl;

  /// `ai_photo` | `manual`
  final String? source;
  final Nutrition perPortion;
  final DateTime loggedAt;

  double get totalCalories => perPortion.calories * portion;
  double get totalProteinG => perPortion.proteinG * portion;
  double get totalCarbsG => perPortion.carbsG * portion;
  double get totalFatG => perPortion.fatG * portion;

  factory Meal.fromJson(Map<String, dynamic> json) => Meal(
        id: (json['id'] ?? '') as String,
        name: (json['name'] ?? '') as String,
        mealType: (json['meal_type'] ?? 'snack') as String,
        portion: (json['portion'] as num?)?.toDouble() ?? 1,
        portionNote: json['portion_note'] as String?,
        photoUrl: json['photo_url'] as String?,
        source: json['source'] as String?,
        perPortion: Nutrition.fromJson(json),
        loggedAt: json['logged_at'] != null
            ? DateTime.parse(json['logged_at'] as String)
            : DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        if (id.isNotEmpty) 'id': id,
        'name': name,
        'meal_type': mealType,
        'portion': portion,
        'portion_note': portionNote,
        'photo_url': photoUrl,
        'source': source,
        ...perPortion.toJson(),
        'logged_at': loggedAt.toUtc().toIso8601String(),
      };
}
