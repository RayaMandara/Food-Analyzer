class Profile {
  const Profile({
    required this.userId,
    required this.timezone,
    required this.activityLevel,
    required this.goal,
    required this.dailyCalorieTarget,
    required this.proteinTargetG,
    required this.carbsTargetG,
    required this.fatTargetG,
    required this.targetSource,
    this.sugarTargetG = 0,
    this.targetNote,
    this.displayName,
    this.sex,
    this.birthDate,
    this.heightCm,
    this.weightKg,
  });

  final String userId;
  final String? displayName;
  final String timezone;
  final String? sex;
  final DateTime? birthDate;
  final double? heightCm;
  final double? weightKg;

  /// `sedentary` | `light` | `moderate` | `active` | `very_active`
  final String activityLevel;

  /// `regular` | `variety` | `fitness` | `lose_weight` | `maintain` | `gain_muscle`
  final String goal;

  final int dailyCalorieTarget;
  final double proteinTargetG;
  final double carbsTargetG;
  final double fatTargetG;
  final double sugarTargetG;
  final String? targetNote;

  /// `auto` | `ai` | `manual`
  final String targetSource;

  static double _d(Object? v) => (v as num?)?.toDouble() ?? 0;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        userId: (json['user_id'] ?? '') as String,
        displayName: json['display_name'] as String?,
        timezone: (json['timezone'] ?? 'Asia/Jakarta') as String,
        sex: json['sex'] as String?,
        birthDate: json['birth_date'] != null
            ? DateTime.parse(json['birth_date'] as String)
            : null,
        heightCm: json['height_cm'] != null ? _d(json['height_cm']) : null,
        weightKg: json['weight_kg'] != null ? _d(json['weight_kg']) : null,
        activityLevel: (json['activity_level'] ?? 'sedentary') as String,
        goal: (json['goal'] ?? 'maintain') as String,
        dailyCalorieTarget: (json['daily_calorie_target'] as num?)?.toInt() ?? 0,
        proteinTargetG: _d(json['protein_target_g']),
        carbsTargetG: _d(json['carbs_target_g']),
        fatTargetG: _d(json['fat_target_g']),
        sugarTargetG: _d(json['sugar_target_g']),
        targetNote: json['target_note'] as String?,
        targetSource: (json['target_source'] ?? 'auto') as String,
      );

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'display_name': displayName,
        'timezone': timezone,
        'sex': sex,
        'birth_date': birthDate?.toIso8601String().split('T').first,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'activity_level': activityLevel,
        'goal': goal,
        'daily_calorie_target': dailyCalorieTarget,
        'protein_target_g': proteinTargetG,
        'carbs_target_g': carbsTargetG,
        'fat_target_g': fatTargetG,
        'sugar_target_g': sugarTargetG,
        'target_note': targetNote,
        'target_source': targetSource,
      };

  Profile copyWith({
    String? displayName,
    String? timezone,
    String? sex,
    DateTime? birthDate,
    double? heightCm,
    double? weightKg,
    String? activityLevel,
    String? goal,
    int? dailyCalorieTarget,
    double? proteinTargetG,
    double? carbsTargetG,
    double? fatTargetG,
    double? sugarTargetG,
    String? targetNote,
    String? targetSource,
  }) =>
      Profile(
        userId: userId,
        displayName: displayName ?? this.displayName,
        timezone: timezone ?? this.timezone,
        sex: sex ?? this.sex,
        birthDate: birthDate ?? this.birthDate,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        activityLevel: activityLevel ?? this.activityLevel,
        goal: goal ?? this.goal,
        dailyCalorieTarget: dailyCalorieTarget ?? this.dailyCalorieTarget,
        proteinTargetG: proteinTargetG ?? this.proteinTargetG,
        carbsTargetG: carbsTargetG ?? this.carbsTargetG,
        fatTargetG: fatTargetG ?? this.fatTargetG,
        sugarTargetG: sugarTargetG ?? this.sugarTargetG,
        targetNote: targetNote ?? this.targetNote,
        targetSource: targetSource ?? this.targetSource,
      );
}
