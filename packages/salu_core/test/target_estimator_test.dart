import 'package:salu_core/salu_core.dart';
import 'package:test/test.dart';

void main() {
  group('estimateBaselineTargets', () {
    test('calculates editable cut estimate from current and target weight', () {
      const profile = PlanningProfile(
        startingWeight: 80,
        targetWeight: 72,
        heightCm: 175,
        ageYears: 30,
        equationSex: BiologicalSex.male,
        activityLevel: ActivityLevel.moderate,
      );

      final outcome = estimateBaselineTargets(profile);
      expect(outcome, isA<TargetEstimateReady>());
      final ready = outcome as TargetEstimateReady;
      // RMR = 800 + 1093.75 - 150 + 5 = 1748.75; * 1.8 = 3147.75 (~3150)
      // Cut (-10%) = 2832.975 -> 2830 kcal
      expect(ready.direction, WeightGoalDirection.lose);
      expect(ready.maintenanceKcal, 3150);
      expect(ready.energyKcal, 2830);
      expect(ready.proteinGrams, greaterThan(100));
      expect(ready.fatGrams, greaterThan(70));
      expect(ready.carbohydrateGrams, greaterThan(200));
    });

    test('supports pounds and gain goal', () {
      const profile = PlanningProfile(
        startingWeight: 132,
        targetWeight: 145,
        weightUnit: WeightUnit.pounds,
        heightCm: 165,
        ageYears: 26,
        equationSex: BiologicalSex.female,
        activityLevel: ActivityLevel.light,
      );

      final outcome = estimateBaselineTargets(profile);
      expect(outcome, isA<TargetEstimateReady>());
      final ready = outcome as TargetEstimateReady;
      expect(ready.direction, WeightGoalDirection.gain);
      expect(ready.energyKcal, greaterThan(ready.maintenanceKcal));
    });

    test('low-carb restriction shifts macro allocation lower in carbs', () {
      const base = PlanningProfile(
        startingWeight: 75,
        targetWeight: 75,
        heightCm: 172,
        ageYears: 32,
        equationSex: BiologicalSex.male,
        activityLevel: ActivityLevel.light,
      );
      final standard = estimateBaselineTargets(base) as TargetEstimateReady;
      final lowCarb = estimateBaselineTargets(
        base.copyWith(dietaryRestrictions: const [DietaryRestriction.lowCarb]),
      ) as TargetEstimateReady;

      expect(lowCarb.carbohydrateGrams, lessThan(standard.carbohydrateGrams));
      expect(lowCarb.fatGrams, greaterThan(standard.fatGrams));
      expect(lowCarb.proteinGrams, greaterThanOrEqualTo(standard.proteinGrams));
    });

    test('pauses automatic targets for clinical safeguard conditions or minors',
        () {
      const diabetic = PlanningProfile(
        startingWeight: 82,
        targetWeight: 75,
        heightCm: 175,
        ageYears: 40,
        equationSex: BiologicalSex.male,
        medicalConditions: [MedicalCondition.diabetes],
      );
      final outcome1 = estimateBaselineTargets(diabetic);
      expect(outcome1, isA<TargetEstimateRequiresGuidance>());
      expect(
        (outcome1 as TargetEstimateRequiresGuidance).reasons,
        contains('Diabetes'),
      );

      const minor = PlanningProfile(
        startingWeight: 60,
        heightCm: 165,
        ageYears: 16,
        equationSex: BiologicalSex.female,
      );
      final outcome2 = estimateBaselineTargets(minor);
      expect(outcome2, isA<TargetEstimateRequiresGuidance>());
      expect(
        (outcome2 as TargetEstimateRequiresGuidance).reasons,
        contains('Under 18 years old'),
      );
    });

    test('coeliac alone does not block estimate and enforces wheatGluten', () {
      const coeliac = PlanningProfile(
        startingWeight: 68,
        targetWeight: 64,
        heightCm: 168,
        ageYears: 29,
        equationSex: BiologicalSex.female,
        activityLevel: ActivityLevel.light,
        medicalConditions: [MedicalCondition.coeliac],
      );
      expect(estimateBaselineTargets(coeliac), isA<TargetEstimateReady>());
      expect(coeliac.effectiveStrictAllergens, contains('wheatGluten'));
    });

    test('returns incomplete with missing field names when stats are absent',
        () {
      const profile = PlanningProfile(startingWeight: 70, targetWeight: 65);
      final outcome = estimateBaselineTargets(profile);
      expect(outcome, isA<TargetEstimateIncomplete>());
      expect(
        (outcome as TargetEstimateIncomplete).missingFields,
        unorderedEquals(['Height', 'Age', 'Sex (for equation)']),
      );
    });
  });

  group('PlanningProfile JSON & effective constraints', () {
    test('round-trips extended fields while remaining v1-compatible', () {
      const profile = PlanningProfile(
        startingWeight: 78,
        targetWeight: 72,
        heightCm: 176,
        ageYears: 31,
        equationSex: BiologicalSex.male,
        activityLevel: ActivityLevel.moderate,
        dietaryRestrictions: [
          DietaryRestriction.vegetarian,
          DietaryRestriction.dairyFree,
        ],
        medicalConditions: [
          MedicalCondition.hypertension,
          MedicalCondition.coeliac,
        ],
        medicalNotes: 'Prefer low sodium meals',
        dailyEnergyKcal: 2100,
        onboarded: true,
      );
      final json = profile.toJson();
      final decoded = PlanningProfile.fromJson(json);
      expect(decoded.targetWeight, 72);
      expect(decoded.heightCm, 176);
      expect(decoded.ageYears, 31);
      expect(decoded.equationSex, BiologicalSex.male);
      expect(decoded.activityLevel, ActivityLevel.moderate);
      expect(decoded.dietaryRestrictions, [
        DietaryRestriction.vegetarian,
        DietaryRestriction.dairyFree,
      ]);
      expect(decoded.medicalConditions, [
        MedicalCondition.hypertension,
        MedicalCondition.coeliac,
      ]);
      expect(decoded.medicalNotes, 'Prefer low sodium meals');
      expect(decoded.effectiveStrictAllergens,
          containsAll(['wheatGluten', 'milk', 'fish']));
      expect(decoded.effectiveExclusions, containsAll(['chicken', 'salmon']));
    });
  });

  group('PlanService.prepareWeekPlan', () {
    RecipeVersion makeRecipe(
      String id,
      String name,
      String ingredient, {
      Set<String> allergens = const {},
      Set<String> mealTypes = const {},
    }) =>
        RecipeVersion(
          id: id,
          name: name,
          prepMinutes: 10,
          allergens: allergens,
          allergenSource: 'test',
          mealTypes: mealTypes,
          ingredients: [
            RecipeIngredient(
              food: Food(
                id: ingredient,
                name: ingredient,
                source: FoodSource(dataset: 'fixture', datasetId: ingredient),
                per100g: NutrientProfile({
                  NutrientKey.energyKcal: NutrientMeasured(200),
                  NutrientKey.proteinG: NutrientMeasured(15),
                }),
              ),
              edibleGrams: 200,
              purchaseName: ingredient,
              purchaseGrams: 200,
            ),
          ],
        );

    test(
        'fills breakfast/lunch/dinner respecting mealTypes, restrictions, and groceries',
        () {
      final breakfast = makeRecipe(
        'oats',
        'Fruit chia bowl',
        'Chia seeds',
        mealTypes: {'breakfast'},
      );
      final chickenLunch = makeRecipe(
        'chicken',
        'Chicken bowl',
        'Chicken breast',
        mealTypes: {'lunch', 'dinner'},
      );
      final beanLunch = makeRecipe(
        'beans',
        'Black bean bowl',
        'Black beans',
        mealTypes: {'lunch', 'dinner'},
      );
      final monday = DateTime.utc(2026, 11, 16);
      const profile = PlanningProfile(
        dailyEnergyKcal: 1800,
        dietaryRestrictions: [DietaryRestriction.vegetarian],
      );

      final prepared = const PlanService().prepareWeekPlan(
        WeekPlan(monday),
        [breakfast, chickenLunch, beanLunch],
        profile,
      );

      expect(prepared.meals, hasLength(21));
      for (var day = 0; day < 7; day++) {
        expect(
          prepared.meals[(day: day, slot: PlanMealSlot.breakfast)]?.name,
          'Fruit chia bowl',
        );
        expect(
          prepared.meals[(day: day, slot: PlanMealSlot.lunch)]?.name,
          'Black bean bowl',
        );
        expect(
          prepared.meals[(day: day, slot: PlanMealSlot.dinner)]?.name,
          'Black bean bowl',
        );
      }
      expect(
        prepared.groceries.map((g) => g.name),
        unorderedEquals(['Black beans', 'Chia seeds']),
      );
    });
  });
}
