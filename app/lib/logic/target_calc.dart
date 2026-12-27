/// Mifflin-St Jeor BMR.
///
/// male:   `10*kg + 6.25*cm - 5*age + 5`
/// female: `10*kg + 6.25*cm - 5*age - 161`
double bmr({
  required double weightKg,
  required double heightCm,
  required int age,
  required String sex,
}) {
  final base = 10 * weightKg + 6.25 * heightCm - 5 * age;
  return sex == 'female' ? base - 161 : base + 5;
}

const _activityFactors = <String, double>{
  'sedentary': 1.2,
  'light': 1.375,
  'moderate': 1.55,
  'active': 1.725,
  'very_active': 1.9,
};

/// Total daily energy expenditure = BMR × activity factor.
double tdee(double bmrValue, String activityLevel) =>
    bmrValue * (_activityFactors[activityLevel] ?? 1.2);

/// Daily calorie target adjusted for [goal]:
/// `lose_weight` −500, `maintain` ±0, `gain_muscle` +300.
int calorieTarget({required double tdee, required String goal}) {
  switch (goal) {
    case 'lose_weight':
      return (tdee - 500).round();
    case 'gain_muscle':
      return (tdee + 300).round();
    default:
      return tdee.round();
  }
}

/// Fixed macro split: protein 30%, carbs 40%, fat 30% of calories.
/// Energy: protein/carbs 4 kcal/g, fat 9 kcal/g.
({double proteinG, double carbsG, double fatG}) macroSplit(int calories) =>
    (
      proteinG: calories * 0.30 / 4,
      carbsG: calories * 0.40 / 4,
      fatG: calories * 0.30 / 9,
    );

/// Conservative sugar limit baseline (~8% energy / 4 kcal/g, clamped 20-50 g).
double sugarTarget(int calories) =>
    calories <= 0 ? 0 : (calories * 0.08 / 4).clamp(20, 50).roundToDouble();

int ageFromBirthDate(DateTime birth, {DateTime? now}) {
  final today = now ?? DateTime.now();
  var age = today.year - birth.year;
  if (today.month < birth.month ||
      (today.month == birth.month && today.day < birth.day)) {
    age--;
  }
  return age;
}

enum IntakeStatus { unset, under, ok, over }

/// Daily status against total target: `< 80%` under, `80%-100%` ok, `> 100%` over.
IntakeStatus intakeStatus(double value, double target) {
  if (!target.isFinite || target <= 0) return IntakeStatus.unset;
  if (value > target + 1e-9) return IntakeStatus.over;
  if (value < target * 0.8 - 1e-9) return IntakeStatus.under;
  return IntakeStatus.ok;
}
