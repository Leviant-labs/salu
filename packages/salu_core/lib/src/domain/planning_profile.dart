import 'nutrients.dart';

enum WeightUnit {
  kilograms,
  pounds,
}

/// Equation branch for baseline energy estimation (Mifflin–St Jeor).
enum BiologicalSex {
  female,
  male,
}

/// Habitual activity categories anchored to EFSA PAL reference values.
enum ActivityLevel {
  sedentary,
  light,
  moderate,
  active,
}

extension ActivityLevelDetails on ActivityLevel {
  double get pal => switch (this) {
        ActivityLevel.sedentary => 1.4,
        ActivityLevel.light => 1.6,
        ActivityLevel.moderate => 1.8,
        ActivityLevel.active => 2.0,
      };

  String get label => switch (this) {
        ActivityLevel.sedentary => 'Sedentary',
        ActivityLevel.light => 'Lightly active',
        ActivityLevel.moderate => 'Moderately active',
        ActivityLevel.active => 'Very active',
      };

  String get description => switch (this) {
        ActivityLevel.sedentary => 'Mostly desk work, light daily movement',
        ActivityLevel.light => 'Daily walks or 1–3 light workouts/week',
        ActivityLevel.moderate => 'Regular exercise 3–5 days/week',
        ActivityLevel.active => 'Physical job or intense daily training',
      };
}

/// Common dietary patterns and restrictions that filter meal planning.
enum DietaryRestriction {
  vegetarian,
  vegan,
  pescatarian,
  glutenFree,
  dairyFree,
  lowCarb,
  halal,
  kosher,
}

extension DietaryRestrictionLabel on DietaryRestriction {
  String get label => switch (this) {
        DietaryRestriction.vegetarian => 'Vegetarian',
        DietaryRestriction.vegan => 'Vegan',
        DietaryRestriction.pescatarian => 'Pescatarian',
        DietaryRestriction.glutenFree => 'Gluten-free',
        DietaryRestriction.dairyFree => 'Dairy-free',
        DietaryRestriction.lowCarb => 'Low-carb',
        DietaryRestriction.halal => 'Halal',
        DietaryRestriction.kosher => 'Kosher',
      };
}

/// User-declared health and medical considerations for meal planning & safety.
enum MedicalCondition {
  diabetes,
  hypertension,
  coeliac,
  kidneyDisease,
  pregnancyOrBreastfeeding,
  eatingDisorderHistory,
}

extension MedicalConditionDetails on MedicalCondition {
  String get label => switch (this) {
        MedicalCondition.diabetes => 'Diabetes',
        MedicalCondition.hypertension => 'High blood pressure',
        MedicalCondition.coeliac => 'Coeliac disease',
        MedicalCondition.kidneyDisease => 'Kidney disease',
        MedicalCondition.pregnancyOrBreastfeeding =>
          'Pregnancy / breastfeeding',
        MedicalCondition.eatingDisorderHistory => 'Eating disorder history',
      };

  /// Conditions where Salu pauses automatic calorie-deficit targets and
  /// signposts qualified medical/dietetic guidance instead.
  bool get requiresClinicalGuidance => switch (this) {
        MedicalCondition.diabetes ||
        MedicalCondition.kidneyDisease ||
        MedicalCondition.pregnancyOrBreastfeeding ||
        MedicalCondition.eatingDisorderHistory =>
          true,
        MedicalCondition.hypertension || MedicalCondition.coeliac => false,
      };
}

class FoodPreferences {
  const FoodPreferences({
    this.likes = '',
    this.dislikes = '',
    this.exclusions = '',
    this.strictAllergens = '',
  });

  factory FoodPreferences.fromJson(Map<String, dynamic> json) =>
      FoodPreferences(
        likes: _readOptionalString(json, 'likes'),
        dislikes: _readOptionalString(json, 'dislikes'),
        exclusions: _readOptionalString(json, 'exclusions'),
        strictAllergens: _readOptionalString(json, 'strictAllergens'),
      );

  static String _readOptionalString(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw == null) return '';
    if (raw is String) return raw;
    throw FormatException('Expected string for preferences.$key', raw);
  }

  final String likes;
  final String dislikes;
  final String exclusions;
  final String strictAllergens;

  List<String> get exclusionItems => _terms(exclusions);
  List<String> get allergenItems => _terms(strictAllergens);
  List<String> get dislikeItems => _terms(dislikes);
  static List<String> _terms(String value) => value
      .split(RegExp(r'[,;\n]'))
      .map((term) => term.trim())
      .where((term) => term.isNotEmpty)
      .toList(growable: false);

  Map<String, String> toJson() => {
        'likes': likes,
        'dislikes': dislikes,
        'exclusions': exclusions,
        'strictAllergens': strictAllergens,
      };
}

void _validatePositiveFinite(double? value, String name) {
  if (value != null && (!value.isFinite || value <= 0)) {
    throw ArgumentError.value(value, name, 'must be finite and > 0');
  }
}

void _validateAge(int? value) {
  if (value != null && (value <= 0 || value > 130)) {
    throw ArgumentError.value(value, 'ageYears', 'must be between 1 and 130');
  }
}

double? _readOptionalDouble(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw == null) return null;
  if (raw is! num) {
    throw FormatException('Expected numeric value for $key', raw);
  }
  final value = raw.toDouble();
  _validatePositiveFinite(value, key);
  return value;
}

int? _readOptionalAge(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw == null) return null;
  if (raw is! int) {
    throw FormatException('Expected integer value for $key', raw);
  }
  _validateAge(raw);
  return raw;
}

T? _readOptionalEnum<T extends Enum>(
  List<T> values,
  Map<String, dynamic> json,
  String key,
) {
  final raw = json[key];
  if (raw == null) return null;
  if (raw is! String) {
    throw FormatException('Expected string for $key', raw);
  }
  for (final value in values) {
    if (value.name == raw) return value;
  }
  throw FormatException('Invalid $key: $raw', raw);
}

List<T> _readEnumList<T extends Enum>(
  List<T> values,
  Map<String, dynamic> json,
  String key,
) {
  final raw = json[key];
  if (raw == null) return const [];
  if (raw is! List) {
    throw FormatException('Expected list for $key', raw);
  }
  final result = <T>[];
  for (final item in raw) {
    if (item is! String) {
      throw FormatException('Expected string element in $key', item);
    }
    T? match;
    for (final value in values) {
      if (value.name == item) {
        match = value;
        break;
      }
    }
    if (match == null) {
      throw FormatException('Invalid $key entry: $item', item);
    }
    if (!result.contains(match)) result.add(match);
  }
  return List.unmodifiable(result);
}

/// User-declared profile information. Optional numeric fields remain null
/// until supplied or confirmed by the user.
class PlanningProfile {
  const PlanningProfile({
    this.startingWeight,
    this.targetWeight,
    this.weightUnit = WeightUnit.kilograms,
    this.heightCm,
    this.ageYears,
    this.equationSex,
    this.activityLevel,
    this.energyGoal = '',
    this.dailyEnergyKcal,
    this.proteinGrams,
    this.carbohydrateGrams,
    this.fatGrams,
    this.habitualActivity = '',
    this.dietaryRestrictions = const [],
    this.medicalConditions = const [],
    this.medicalNotes = '',
    this.preferences = const FoodPreferences(),
    this.onboarded = false,
  });

  static const int currentVersion = 1;

  factory PlanningProfile.fromJson(Map<String, dynamic> json) {
    if (json.containsKey('version') && json['version'] != currentVersion) {
      throw FormatException(
        'Unsupported planning profile version: ${json['version']}',
        json['version'],
      );
    }
    final rawPrefs = json['preferences'];
    final prefsMap = switch (rawPrefs) {
      null => const <String, dynamic>{},
      Map<String, dynamic>() => rawPrefs,
      Map() => Map<String, dynamic>.from(rawPrefs),
      _ => throw FormatException('Expected map for preferences', rawPrefs),
    };
    final rawWeightUnit = json['weightUnit'];
    final weightUnit = switch (rawWeightUnit) {
      null => WeightUnit.kilograms,
      String() => _parseWeightUnit(rawWeightUnit),
      _ => throw FormatException(
          'Expected string for weightUnit',
          rawWeightUnit,
        ),
    };
    final energyGoal = switch (json['energyGoal']) {
      null => '',
      final String value => value,
      final other => throw FormatException(
          'Expected string for energyGoal',
          other,
        ),
    };
    final habitualActivity = switch (json['habitualActivity']) {
      null => '',
      final String value => value,
      final other => throw FormatException(
          'Expected string for habitualActivity',
          other,
        ),
    };
    final medicalNotes = switch (json['medicalNotes']) {
      null => '',
      final String value => value,
      final other => throw FormatException(
          'Expected string for medicalNotes',
          other,
        ),
    };
    final onboarded = switch (json['onboarded']) {
      null => json['startingWeight'] != null,
      final bool value => value,
      final other => throw FormatException(
          'Expected bool for onboarded',
          other,
        ),
    };
    return PlanningProfile(
      startingWeight: _readOptionalDouble(json, 'startingWeight'),
      targetWeight: _readOptionalDouble(json, 'targetWeight'),
      weightUnit: weightUnit,
      heightCm: _readOptionalDouble(json, 'heightCm'),
      ageYears: _readOptionalAge(json, 'ageYears'),
      equationSex: _readOptionalEnum(BiologicalSex.values, json, 'equationSex'),
      activityLevel:
          _readOptionalEnum(ActivityLevel.values, json, 'activityLevel'),
      energyGoal: energyGoal,
      dailyEnergyKcal: _readOptionalDouble(json, 'dailyEnergyKcal'),
      proteinGrams: _readOptionalDouble(json, 'proteinGrams'),
      carbohydrateGrams: _readOptionalDouble(json, 'carbohydrateGrams'),
      fatGrams: _readOptionalDouble(json, 'fatGrams'),
      habitualActivity: habitualActivity,
      dietaryRestrictions: _readEnumList(
        DietaryRestriction.values,
        json,
        'dietaryRestrictions',
      ),
      medicalConditions: _readEnumList(
        MedicalCondition.values,
        json,
        'medicalConditions',
      ),
      medicalNotes: medicalNotes,
      preferences: FoodPreferences.fromJson(prefsMap),
      onboarded: onboarded,
    );
  }

  static WeightUnit _parseWeightUnit(String name) {
    for (final unit in WeightUnit.values) {
      if (unit.name == name) return unit;
    }
    throw FormatException('Invalid weightUnit: $name', name);
  }

  final double? startingWeight;
  final double? targetWeight;
  final WeightUnit weightUnit;
  final double? heightCm;
  final int? ageYears;
  final BiologicalSex? equationSex;
  final ActivityLevel? activityLevel;
  final String energyGoal;
  final double? dailyEnergyKcal;
  final double? proteinGrams, carbohydrateGrams, fatGrams;
  final String habitualActivity;
  final List<DietaryRestriction> dietaryRestrictions;
  final List<MedicalCondition> medicalConditions;
  final String medicalNotes;
  final FoodPreferences preferences;
  final bool onboarded;

  void validate() {
    _validatePositiveFinite(startingWeight, 'startingWeight');
    _validatePositiveFinite(targetWeight, 'targetWeight');
    _validatePositiveFinite(heightCm, 'heightCm');
    _validateAge(ageYears);
    _validatePositiveFinite(dailyEnergyKcal, 'dailyEnergyKcal');
    _validatePositiveFinite(proteinGrams, 'proteinGrams');
    _validatePositiveFinite(carbohydrateGrams, 'carbohydrateGrams');
    _validatePositiveFinite(fatGrams, 'fatGrams');
  }

  /// True when Salu should pause automatic calorie-deficit calculation and
  /// signpost qualified medical or dietetic support.
  bool get hasAutoTargetSafeguard =>
      (ageYears != null && ageYears! < 18) ||
      medicalConditions.any((condition) => condition.requiresClinicalGuidance);

  /// Strict allergen terms combining explicit allergies with medical/dietary
  /// restrictions (e.g. coeliac / gluten-free -> wheatGluten, dairy-free -> milk).
  List<String> get effectiveStrictAllergens {
    final terms = <String>[...preferences.allergenItems];
    void addIfMissing(String value) {
      if (!terms.any((item) => item.toLowerCase() == value.toLowerCase())) {
        terms.add(value);
      }
    }

    if (medicalConditions.contains(MedicalCondition.coeliac) ||
        dietaryRestrictions.contains(DietaryRestriction.glutenFree)) {
      addIfMissing('wheatGluten');
    }
    if (dietaryRestrictions.contains(DietaryRestriction.dairyFree) ||
        dietaryRestrictions.contains(DietaryRestriction.vegan)) {
      addIfMissing('milk');
    }
    if (dietaryRestrictions.contains(DietaryRestriction.vegan)) {
      addIfMissing('egg');
    }
    if (dietaryRestrictions.contains(DietaryRestriction.vegan) ||
        dietaryRestrictions.contains(DietaryRestriction.vegetarian)) {
      addIfMissing('fish');
      addIfMissing('crustacean');
      addIfMissing('mollusc');
    }
    return List.unmodifiable(terms);
  }

  /// Ingredient exclusions combining explicit "Must exclude" terms with
  /// selected dietary restrictions so the meal planner honors every restriction.
  List<String> get effectiveExclusions {
    final terms = <String>[...preferences.exclusionItems];
    void addAll(Iterable<String> extra) {
      for (final value in extra) {
        if (!terms.any((item) => item.toLowerCase() == value.toLowerCase())) {
          terms.add(value);
        }
      }
    }

    final isVeg = dietaryRestrictions.contains(DietaryRestriction.vegetarian);
    final isVegan = dietaryRestrictions.contains(DietaryRestriction.vegan);
    final isPesc = dietaryRestrictions.contains(DietaryRestriction.pescatarian);
    if (isVeg || isVegan || isPesc) {
      addAll(const ['chicken', 'pork', 'beef', 'meat']);
    }
    if (isVeg || isVegan) {
      addAll(const [
        'fish',
        'sardine',
        'tuna',
        'cod',
        'salmon',
        'anchovy',
        'shrimp',
        'clam',
      ]);
    }
    if (isVegan) {
      addAll(const [
        'milk',
        'yogurt',
        'cheese',
        'feta',
        'mozzarella',
        'parmesan',
        'egg',
      ]);
    }
    if (dietaryRestrictions.contains(DietaryRestriction.halal) ||
        dietaryRestrictions.contains(DietaryRestriction.kosher)) {
      addAll(const ['pork']);
    }
    if (dietaryRestrictions.contains(DietaryRestriction.kosher)) {
      addAll(const ['shrimp', 'clam']);
    }
    return List.unmodifiable(terms);
  }

  PlanningProfile copyWith({
    double? startingWeight,
    bool clearStartingWeight = false,
    double? targetWeight,
    bool clearTargetWeight = false,
    WeightUnit? weightUnit,
    double? heightCm,
    bool clearHeightCm = false,
    int? ageYears,
    bool clearAgeYears = false,
    BiologicalSex? equationSex,
    bool clearEquationSex = false,
    ActivityLevel? activityLevel,
    bool clearActivityLevel = false,
    String? energyGoal,
    double? dailyEnergyKcal,
    bool clearDailyEnergyKcal = false,
    double? proteinGrams,
    bool clearProteinGrams = false,
    double? carbohydrateGrams,
    bool clearCarbohydrateGrams = false,
    double? fatGrams,
    bool clearFatGrams = false,
    String? habitualActivity,
    List<DietaryRestriction>? dietaryRestrictions,
    List<MedicalCondition>? medicalConditions,
    String? medicalNotes,
    FoodPreferences? preferences,
    bool? onboarded,
  }) =>
      PlanningProfile(
        startingWeight: clearStartingWeight
            ? null
            : (startingWeight ?? this.startingWeight),
        targetWeight:
            clearTargetWeight ? null : (targetWeight ?? this.targetWeight),
        weightUnit: weightUnit ?? this.weightUnit,
        heightCm: clearHeightCm ? null : (heightCm ?? this.heightCm),
        ageYears: clearAgeYears ? null : (ageYears ?? this.ageYears),
        equationSex:
            clearEquationSex ? null : (equationSex ?? this.equationSex),
        activityLevel:
            clearActivityLevel ? null : (activityLevel ?? this.activityLevel),
        energyGoal: energyGoal ?? this.energyGoal,
        dailyEnergyKcal: clearDailyEnergyKcal
            ? null
            : (dailyEnergyKcal ?? this.dailyEnergyKcal),
        proteinGrams:
            clearProteinGrams ? null : (proteinGrams ?? this.proteinGrams),
        carbohydrateGrams: clearCarbohydrateGrams
            ? null
            : (carbohydrateGrams ?? this.carbohydrateGrams),
        fatGrams: clearFatGrams ? null : (fatGrams ?? this.fatGrams),
        habitualActivity: habitualActivity ?? this.habitualActivity,
        dietaryRestrictions: dietaryRestrictions == null
            ? this.dietaryRestrictions
            : List.unmodifiable(dietaryRestrictions),
        medicalConditions: medicalConditions == null
            ? this.medicalConditions
            : List.unmodifiable(medicalConditions),
        medicalNotes: medicalNotes ?? this.medicalNotes,
        preferences: preferences ?? this.preferences,
        onboarded: onboarded ?? this.onboarded,
      );

  Map<NutrientKey, double> get targets => {
        if (dailyEnergyKcal case final value?) NutrientKey.energyKcal: value,
        if (proteinGrams case final value?) NutrientKey.proteinG: value,
        if (carbohydrateGrams case final value?)
          NutrientKey.carbohydrateG: value,
        if (fatGrams case final value?) NutrientKey.fatG: value,
      };

  Map<String, Object?> toJson() => {
        'version': currentVersion,
        'startingWeight': startingWeight,
        if (targetWeight != null) 'targetWeight': targetWeight,
        'weightUnit': weightUnit.name,
        if (heightCm != null) 'heightCm': heightCm,
        if (ageYears != null) 'ageYears': ageYears,
        if (equationSex != null) 'equationSex': equationSex!.name,
        if (activityLevel != null) 'activityLevel': activityLevel!.name,
        'energyGoal': energyGoal,
        'dailyEnergyKcal': dailyEnergyKcal,
        'proteinGrams': proteinGrams,
        'carbohydrateGrams': carbohydrateGrams,
        'fatGrams': fatGrams,
        'habitualActivity': habitualActivity,
        if (dietaryRestrictions.isNotEmpty)
          'dietaryRestrictions': [
            for (final item in dietaryRestrictions) item.name,
          ],
        if (medicalConditions.isNotEmpty)
          'medicalConditions': [
            for (final item in medicalConditions) item.name,
          ],
        if (medicalNotes.isNotEmpty) 'medicalNotes': medicalNotes,
        'preferences': preferences.toJson(),
        'onboarded': onboarded,
      };
}
