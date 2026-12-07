import 'dart:math' as math;

import 'planning_profile.dart';

/// Direction inferred from current weight vs target weight (or explicit goal).
enum WeightGoalDirection {
  lose,
  maintain,
  gain,
}

extension WeightGoalDirectionLabel on WeightGoalDirection {
  String get label => switch (this) {
        WeightGoalDirection.lose => 'Lose weight',
        WeightGoalDirection.maintain => 'Maintain weight',
        WeightGoalDirection.gain => 'Gain weight',
      };
}

/// Result of deterministic Mifflin–St Jeor baseline target estimation.
sealed class TargetEstimateOutcome {
  const TargetEstimateOutcome();
}

/// A calculated, user-editable starting target estimate.
final class TargetEstimateReady extends TargetEstimateOutcome {
  const TargetEstimateReady({
    required this.maintenanceKcal,
    required this.energyKcal,
    required this.proteinGrams,
    required this.carbohydrateGrams,
    required this.fatGrams,
    required this.direction,
    required this.pal,
  });

  final double maintenanceKcal;
  final double energyKcal;
  final double proteinGrams;
  final double carbohydrateGrams;
  final double fatGrams;
  final WeightGoalDirection direction;
  final double pal;
}

/// Automatic target generation is paused because of age or medical conditions.
final class TargetEstimateRequiresGuidance extends TargetEstimateOutcome {
  const TargetEstimateRequiresGuidance({required this.reasons});

  final List<String> reasons;
}

/// Some optional physiological inputs are still needed to compute an estimate.
final class TargetEstimateIncomplete extends TargetEstimateOutcome {
  const TargetEstimateIncomplete({required this.missingFields});

  final List<String> missingFields;
}

const double _lbToKg = 0.45359237;

/// Converts a weight reading to kilograms for Mifflin–St Jeor calculations.
double weightToKg(double weight, WeightUnit unit) => switch (unit) {
      WeightUnit.kilograms => weight,
      WeightUnit.pounds => weight * _lbToKg,
    };

/// Infers weight-change direction from [startingWeight] and [targetWeight],
/// falling back to simple keyword matching on [energyGoal] when target weight
/// is absent.
WeightGoalDirection inferWeightGoalDirection({
  double? startingWeight,
  double? targetWeight,
  WeightUnit weightUnit = WeightUnit.kilograms,
  String energyGoal = '',
}) {
  if (startingWeight != null && targetWeight != null) {
    final deltaKg = weightToKg(targetWeight, weightUnit) -
        weightToKg(startingWeight, weightUnit);
    if (deltaKg < -0.5) return WeightGoalDirection.lose;
    if (deltaKg > 0.5) return WeightGoalDirection.gain;
    return WeightGoalDirection.maintain;
  }
  final lower = energyGoal.toLowerCase();
  if (RegExp(r'\b(lose|cut|deficit|slim|fat loss|perder|emagrecer)\b')
      .hasMatch(lower)) {
    return WeightGoalDirection.lose;
  }
  if (RegExp(r'\b(gain|bulk|surplus|muscle|ganhar)\b').hasMatch(lower)) {
    return WeightGoalDirection.gain;
  }
  return WeightGoalDirection.maintain;
}

/// Computes an editable starting daily calorie and macro estimate using
/// Mifflin–St Jeor + EFSA PAL categories, aligned with the Salu nutrition spec.
///
/// Pauses automatic calculation when clinical safeguards apply (minors or
/// medical conditions requiring qualified dietetic guidance).
TargetEstimateOutcome estimateBaselineTargets(PlanningProfile profile) {
  final safeguardReasons = <String>[
    if (profile.ageYears != null && profile.ageYears! < 18)
      'Under 18 years old',
    for (final condition in profile.medicalConditions)
      if (condition.requiresClinicalGuidance) condition.label,
  ];
  if (safeguardReasons.isNotEmpty) {
    return TargetEstimateRequiresGuidance(
      reasons: List.unmodifiable(safeguardReasons),
    );
  }

  final missing = <String>[
    if (profile.startingWeight == null) 'Current weight',
    if (profile.heightCm == null) 'Height',
    if (profile.ageYears == null) 'Age',
    if (profile.equationSex == null) 'Sex (for equation)',
  ];
  if (missing.isNotEmpty) {
    return TargetEstimateIncomplete(missingFields: List.unmodifiable(missing));
  }

  final weightKg = weightToKg(profile.startingWeight!, profile.weightUnit);
  final heightCm = profile.heightCm!;
  final ageYears = profile.ageYears!;
  final equationConstant =
      profile.equationSex == BiologicalSex.male ? 5.0 : -161.0;

  final rmr = 10 * weightKg + 6.25 * heightCm - 5 * ageYears + equationConstant;
  final pal = (profile.activityLevel ?? ActivityLevel.light).pal;
  final maintenance = math.max(800.0, rmr * pal);

  final direction = inferWeightGoalDirection(
    startingWeight: profile.startingWeight,
    targetWeight: profile.targetWeight,
    weightUnit: profile.weightUnit,
    energyGoal: profile.energyGoal,
  );
  final factor = switch (direction) {
    WeightGoalDirection.lose => 0.90,
    WeightGoalDirection.maintain => 1.00,
    WeightGoalDirection.gain => 1.05,
  };

  final rawEnergy = math.max(800.0, maintenance * factor);
  final energyKcal = (rawEnergy / 10).round() * 10.0;
  final maintenanceRounded = (maintenance / 10).round() * 10.0;

  final isLowCarb =
      profile.dietaryRestrictions.contains(DietaryRestriction.lowCarb);

  final double proteinGrams;
  final double fatGrams;
  final double carbGrams;
  if (isLowCarb) {
    proteinGrams =
        math.max(1.2 * weightKg, 0.25 * energyKcal / 4).roundToDouble();
    fatGrams = (0.45 * energyKcal / 9).roundToDouble();
    final remainingKcal =
        math.max(0.0, energyKcal - proteinGrams * 4 - fatGrams * 9 - 50);
    carbGrams = (remainingKcal / 4).roundToDouble();
  } else {
    proteinGrams =
        math.max(0.83 * weightKg, 0.18 * energyKcal / 4).roundToDouble();
    fatGrams = (0.30 * energyKcal / 9).roundToDouble();
    final remainingKcal =
        math.max(0.0, energyKcal - proteinGrams * 4 - fatGrams * 9 - 50);
    carbGrams = (remainingKcal / 4).roundToDouble();
  }

  return TargetEstimateReady(
    maintenanceKcal: maintenanceRounded,
    energyKcal: energyKcal,
    proteinGrams: proteinGrams,
    carbohydrateGrams: carbGrams,
    fatGrams: fatGrams,
    direction: direction,
    pal: pal,
  );
}
