/// Nutrition values. When stored on a [Meal], these are **per 1 portion**
/// (the base estimated by the AI). Multiply by `portion` to get the real total.
class Nutrition {
  const Nutrition({
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.sugarG,
    required this.sodiumMg,
  });

  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final double sugarG;
  final double sodiumMg;

  static double _d(Object? v) => (v as num?)?.toDouble() ?? 0;

  factory Nutrition.fromJson(Map<String, dynamic> json) => Nutrition(
        calories: _d(json['calories']),
        proteinG: _d(json['protein_g']),
        carbsG: _d(json['carbs_g']),
        fatG: _d(json['fat_g']),
        fiberG: _d(json['fiber_g']),
        sugarG: _d(json['sugar_g']),
        sodiumMg: _d(json['sodium_mg']),
      );

  Map<String, dynamic> toJson() => {
        'calories': calories,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'fat_g': fatG,
        'fiber_g': fiberG,
        'sugar_g': sugarG,
        'sodium_mg': sodiumMg,
      };

  /// Scales every field by [portion]. Returns a new instance; `this` is unchanged
  /// (anti double-count: the stored base is never mutated).
  Nutrition operator *(double portion) => Nutrition(
        calories: calories * portion,
        proteinG: proteinG * portion,
        carbsG: carbsG * portion,
        fatG: fatG * portion,
        fiberG: fiberG * portion,
        sugarG: sugarG * portion,
        sodiumMg: sodiumMg * portion,
      );

  Nutrition operator +(Nutrition other) => Nutrition(
        calories: calories + other.calories,
        proteinG: proteinG + other.proteinG,
        carbsG: carbsG + other.carbsG,
        fatG: fatG + other.fatG,
        fiberG: fiberG + other.fiberG,
        sugarG: sugarG + other.sugarG,
        sodiumMg: sodiumMg + other.sodiumMg,
      );
}

/// Result of an AI photo analysis — a **preview** (not yet saved to the log).
class NutritionAnalysis {
  const NutritionAnalysis({
    required this.name,
    required this.portionEstimate,
    required this.perPortion,
    this.photoUrl,
    this.coachNote,
  });

  final String name;
  final double portionEstimate;

  /// Nutrition per 1 portion (the base to store if the user saves).
  final Nutrition perPortion;
  final String? photoUrl;
  final String? coachNote;

  factory NutritionAnalysis.fromJson(Map<String, dynamic> json) =>
      NutritionAnalysis(
        name: (json['name'] ?? json['nama'] ?? '') as String,
        // Always normalize to 1 portion so hallucinated multipliers (e.g. 2000x) cannot inflate totals.
        portionEstimate: 1,
        perPortion: Nutrition.fromJson(json),
        photoUrl: json['photo_url'] as String?,
        coachNote: (json['coach_note'] ?? json['catatan']) as String?,
      );
}
