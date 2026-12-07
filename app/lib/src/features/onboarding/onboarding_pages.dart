import 'package:flutter/material.dart';

import '../../theme/glass_surface.dart';
import '../../theme/salu_theme.dart';
import 'planning_profile.dart';

String formatProfileNumber(double? value) =>
    value?.toString().replaceFirst(RegExp(r'\.0$'), '') ?? '';

double? parseProfileNumber(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

int? parseProfileAge(String text) => int.tryParse(text.trim());

String? validateOptionalPositiveNumber(String? text) {
  final value = text?.trim() ?? '';
  if (value.isEmpty) return null;
  final number = parseProfileNumber(value);
  if (number == null || !number.isFinite || number <= 0) {
    return 'Enter a number greater than zero.';
  }
  return null;
}

String? validateOptionalAge(String? text) {
  final value = text?.trim() ?? '';
  if (value.isEmpty) return null;
  final age = parseProfileAge(value);
  if (age == null || age <= 0 || age > 130) {
    return 'Enter a valid age in years.';
  }
  return null;
}

class WelcomeOnboardingPage extends StatelessWidget {
  const WelcomeOnboardingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = SaluSurfaceTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Welcome to Salu', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          'Personalize your plan in a couple of minutes. Everything is optional and stays on your device.',
          style: theme.textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 20),
        GlassSurface(
          accentBorder: true,
          padding: const EdgeInsets.all(16),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RoadmapRow(
                icon: Icons.monitor_weight_outlined,
                title: 'Current & target weight',
                subtitle: 'Set your goal and get an editable calorie estimate.',
              ),
              SizedBox(height: 14),
              _RoadmapRow(
                icon: Icons.health_and_safety_outlined,
                title: 'Restrictions, allergies & medical notes',
                subtitle: 'Filter your meal plan automatically for safety.',
              ),
              SizedBox(height: 14),
              _RoadmapRow(
                icon: Icons.restaurant_menu_outlined,
                title: 'Prepared diet & shopping list',
                subtitle: 'Start with a ready week of swappable meal options.',
              ),
              SizedBox(height: 14),
              _RoadmapRow(
                icon: Icons.add_a_photo_outlined,
                title: 'Photo meal logging',
                subtitle:
                    'Snap a meal to get a description and editable calories.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoadmapRow extends StatelessWidget {
  const _RoadmapRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = SaluSurfaceTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: tokens.accentSage, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: tokens.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class GoalsOnboardingPage extends StatelessWidget {
  const GoalsOnboardingPage({
    required this.weightController,
    required this.targetWeightController,
    required this.unit,
    required this.onUnitChanged,
    required this.activityLevel,
    required this.onActivityLevelChanged,
    required this.goalController,
    required this.enabled,
    super.key,
  });

  final TextEditingController weightController;
  final TextEditingController targetWeightController;
  final WeightUnit unit;
  final ValueChanged<WeightUnit> onUnitChanged;
  final ActivityLevel? activityLevel;
  final ValueChanged<ActivityLevel?> onActivityLevelChanged;
  final TextEditingController goalController;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = SaluSurfaceTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Weight & goal', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text(
          'Enter your current and target weight so Salu can suggest a daily calorie target.',
          style: theme.textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: weightController,
                enabled: enabled,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Current weight',
                  suffixText: unit.label,
                ),
                validator: validateOptionalPositiveNumber,
              ),
            ),
            const SizedBox(width: 12),
            Semantics(
              label: 'Weight unit',
              child: DropdownButton<WeightUnit>(
                value: unit,
                onChanged: enabled
                    ? (selected) {
                        if (selected != null) onUnitChanged(selected);
                      }
                    : null,
                items: [
                  for (final option in WeightUnit.values)
                    DropdownMenuItem(value: option, child: Text(option.label)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: targetWeightController,
          enabled: enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Target weight',
            hintText: 'Leave blank to maintain',
            suffixText: unit.label,
          ),
          validator: validateOptionalPositiveNumber,
        ),
        const SizedBox(height: 10),
        ListenableBuilder(
          listenable: Listenable.merge([
            weightController,
            targetWeightController,
          ]),
          builder: (context, _) {
            final current = parseProfileNumber(weightController.text);
            final target = parseProfileNumber(targetWeightController.text);
            if (current == null || target == null) {
              return const SizedBox.shrink();
            }
            final diff = target - current;
            final direction = inferWeightGoalDirection(
              startingWeight: current,
              targetWeight: target,
              weightUnit: unit,
            );
            final summary = switch (direction) {
              WeightGoalDirection.lose =>
                'Goal: Lose ${formatProfileNumber(diff.abs())} ${unit.label} (gentle −10% calorie estimate)',
              WeightGoalDirection.gain =>
                'Goal: Gain ${formatProfileNumber(diff.abs())} ${unit.label} (+5% calorie estimate)',
              WeightGoalDirection.maintain =>
                'Goal: Maintain weight (balanced energy estimate)',
            };
            return GlassSurface(
              accentBorder: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.flag_outlined, size: 18, color: tokens.accentSage),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(summary, style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        Text('Typical activity level', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final level in ActivityLevel.values)
              ChoiceChip(
                label: Text(level.label),
                selected: activityLevel == level,
                onSelected: enabled
                    ? (selected) =>
                        onActivityLevelChanged(selected ? level : null)
                    : null,
              ),
          ],
        ),
        if (activityLevel case final level?) ...[
          const SizedBox(height: 6),
          Text(
            level.description,
            style: theme.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
          ),
        ],
        const SizedBox(height: 16),
        TextFormField(
          controller: goalController,
          enabled: enabled,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Personal goal note (optional)',
            hintText: 'e.g. More energy, build strength, cook at home',
            counterText: '',
          ),
        ),
      ],
    );
  }
}

class StartingPointOnboardingPage extends StatelessWidget {
  const StartingPointOnboardingPage({
    required this.heightController,
    required this.ageController,
    required this.equationSex,
    required this.onEquationSexChanged,
    required this.previewProfile,
    required this.enabled,
    super.key,
  });

  final TextEditingController heightController;
  final TextEditingController ageController;
  final BiologicalSex? equationSex;
  final ValueChanged<BiologicalSex?> onEquationSexChanged;
  final PlanningProfile Function() previewProfile;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = SaluSurfaceTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Body stats for your estimate',
            style: theme.textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text(
          'Optional. Used only on this device with the Mifflin–St Jeor formula to pre-fill editable daily calories & macros.',
          style: theme.textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: heightController,
          enabled: enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Height',
            hintText: 'e.g. 172',
            suffixText: 'cm',
          ),
          validator: validateOptionalPositiveNumber,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: ageController,
          enabled: enabled,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Age',
            hintText: 'e.g. 32',
            suffixText: 'years',
          ),
          validator: validateOptionalAge,
        ),
        const SizedBox(height: 16),
        Text('Sex (for calorie equation)', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Female'),
              selected: equationSex == BiologicalSex.female,
              onSelected: enabled
                  ? (selected) => onEquationSexChanged(
                        selected ? BiologicalSex.female : null,
                      )
                  : null,
            ),
            ChoiceChip(
              label: const Text('Male'),
              selected: equationSex == BiologicalSex.male,
              onSelected: enabled
                  ? (selected) => onEquationSexChanged(
                        selected ? BiologicalSex.male : null,
                      )
                  : null,
            ),
          ],
        ),
        const SizedBox(height: 18),
        ListenableBuilder(
          listenable: Listenable.merge([heightController, ageController]),
          builder: (context, _) {
            final outcome = estimateBaselineTargets(previewProfile());
            return switch (outcome) {
              TargetEstimateReady() => GlassSurface(
                  accentBorder: true,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Estimated starting target',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: tokens.accentSage,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${formatProfileNumber(outcome.energyKcal)} kcal/day',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Protein ${formatProfileNumber(outcome.proteinGrams)} g · '
                        'Carbs ${formatProfileNumber(outcome.carbohydrateGrams)} g · '
                        'Fat ${formatProfileNumber(outcome.fatGrams)} g',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'You can adjust every number on the Targets step.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: tokens.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              TargetEstimateRequiresGuidance(:final reasons) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Automatic calorie estimates are paused (${reasons.join(', ')}). You can still enter your own targets or track neutrally.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              TargetEstimateIncomplete(:final missingFields) => Text(
                  'To auto-calculate calories, also add: ${missingFields.join(', ')}. Or skip and type targets manually.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: tokens.textMuted,
                  ),
                ),
            };
          },
        ),
      ],
    );
  }
}

class DietaryRestrictionsSelector extends StatelessWidget {
  const DietaryRestrictionsSelector({
    required this.selected,
    required this.onChanged,
    required this.enabled,
    super.key,
  });

  final List<DietaryRestriction> selected;
  final ValueChanged<List<DietaryRestriction>> onChanged;
  final bool enabled;

  void _toggle(DietaryRestriction item, bool isSelected) {
    final next = List<DietaryRestriction>.of(selected);
    if (isSelected) {
      if (!next.contains(item)) next.add(item);
    } else {
      next.remove(item);
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Food restrictions & diet style',
            style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final item in DietaryRestriction.values)
              FilterChip(
                label: Text(item.label),
                selected: selected.contains(item),
                onSelected: enabled ? (v) => _toggle(item, v) : null,
              ),
          ],
        ),
      ],
    );
  }
}

class MedicalConditionsSelector extends StatelessWidget {
  const MedicalConditionsSelector({
    required this.selected,
    required this.onChanged,
    required this.notesController,
    required this.enabled,
    super.key,
  });

  final List<MedicalCondition> selected;
  final ValueChanged<List<MedicalCondition>> onChanged;
  final TextEditingController notesController;
  final bool enabled;

  void _toggle(MedicalCondition item, bool isSelected) {
    final next = List<MedicalCondition>.of(selected);
    if (isSelected) {
      if (!next.contains(item)) next.add(item);
    } else {
      next.remove(item);
    }
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasGuidance =
        selected.any((condition) => condition.requiresClinicalGuidance);
    final hasCoeliac = selected.contains(MedicalCondition.coeliac);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Medical conditions (optional)',
            style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final item in MedicalCondition.values)
              FilterChip(
                label: Text(item.label),
                selected: selected.contains(item),
                onSelected: enabled ? (v) => _toggle(item, v) : null,
              ),
          ],
        ),
        if (hasCoeliac) ...[
          const SizedBox(height: 8),
          Text(
            'Coeliac disease selected: recipes containing wheat or gluten are automatically excluded from your meal plan.',
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (hasGuidance) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Because of your selected medical condition, Salu will not calculate automatic calorie deficits. Please follow targets from your doctor or dietitian, or use Salu for neutral meal organization.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        TextFormField(
          controller: notesController,
          enabled: enabled,
          minLines: 1,
          maxLines: 2,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Other medical or dietary notes (optional)',
            hintText: 'e.g. Low sodium advised, reflux triggers',
            counterText: '',
          ),
        ),
      ],
    );
  }
}

class StrictAllergenSelector extends StatelessWidget {
  const StrictAllergenSelector({
    required this.controller,
    required this.enabled,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback? onChanged;

  static List<String> _tokens(String text) => text
      .split(RegExp(r'[,;\n]'))
      .map((term) => term.trim())
      .where((term) => term.isNotEmpty)
      .toList();

  void _toggle(AllergenId id, bool selected) {
    final tokens = _tokens(controller.text);
    final next = <String>[];
    if (selected) {
      next.addAll(tokens);
      if (!tokens.any((term) => resolveAllergen(term) == id)) {
        next.add(id.label);
      }
    } else {
      for (final term in tokens) {
        if (resolveAllergen(term) != id) {
          next.add(term);
        }
      }
    }
    final text = next.join(', ');
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final tokens = _tokens(value.text);
        final parsed = resolveStrictAllergens(tokens);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Strict allergen categories',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final id in AllergenId.values)
                  FilterChip(
                    label: Text(id.label),
                    selected: parsed.known.contains(id),
                    onSelected:
                        enabled ? (selected) => _toggle(id, selected) : null,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: controller,
              enabled: enabled,
              minLines: 1,
              maxLines: 2,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Strict allergies (optional)',
                hintText:
                    'Select categories above or separate terms with commas. Recipes with unknown allergy information are excluded.',
                counterText: '',
              ),
            ),
            if (parsed.unresolved.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Unrecognized strict allergy term(s): ${parsed.unresolved.join(', ')}. '
                  'Select a canonical category above or move ingredient names to "Must exclude" — recipes stay excluded until resolved.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class PreferencesOnboardingPage extends StatelessWidget {
  const PreferencesOnboardingPage({
    required this.dietaryRestrictions,
    required this.onDietaryRestrictionsChanged,
    required this.medicalConditions,
    required this.onMedicalConditionsChanged,
    required this.medicalNotesController,
    required this.likesController,
    required this.dislikesController,
    required this.exclusionsController,
    required this.allergensController,
    required this.enabled,
    super.key,
  });

  final List<DietaryRestriction> dietaryRestrictions;
  final ValueChanged<List<DietaryRestriction>> onDietaryRestrictionsChanged;
  final List<MedicalCondition> medicalConditions;
  final ValueChanged<List<MedicalCondition>> onMedicalConditionsChanged;
  final TextEditingController medicalNotesController;
  final TextEditingController likesController;
  final TextEditingController dislikesController;
  final TextEditingController exclusionsController;
  final TextEditingController allergensController;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = SaluSurfaceTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Restrictions, allergies & health',
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Tap anything that applies. Salu filters your prepared diet and meal options automatically.',
          style: theme.textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 16),
        DietaryRestrictionsSelector(
          selected: dietaryRestrictions,
          onChanged: onDietaryRestrictionsChanged,
          enabled: enabled,
        ),
        const SizedBox(height: 18),
        StrictAllergenSelector(
          controller: allergensController,
          enabled: enabled,
        ),
        const SizedBox(height: 18),
        MedicalConditionsSelector(
          selected: medicalConditions,
          onChanged: onMedicalConditionsChanged,
          notesController: medicalNotesController,
          enabled: enabled,
        ),
        const SizedBox(height: 18),
        Text('Taste preferences (optional)', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        TextFormField(
          controller: likesController,
          enabled: enabled,
          minLines: 1,
          maxLines: 2,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Likes',
            hintText: 'Foods or cuisines you enjoy',
            counterText: '',
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: dislikesController,
          enabled: enabled,
          minLines: 1,
          maxLines: 2,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Dislikes',
            hintText: 'Foods you prefer to avoid',
            counterText: '',
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: exclusionsController,
          enabled: enabled,
          minLines: 1,
          maxLines: 3,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Must exclude',
            hintText: 'Separate foods with commas or new lines',
            counterText: '',
          ),
        ),
      ],
    );
  }
}

class TargetsOnboardingPage extends StatelessWidget {
  const TargetsOnboardingPage({
    required this.profile,
    required this.energyTargetController,
    required this.proteinController,
    required this.carbohydrateController,
    required this.fatController,
    required this.onApplyEstimate,
    required this.enabled,
    super.key,
  });

  final PlanningProfile profile;
  final TextEditingController energyTargetController;
  final TextEditingController proteinController;
  final TextEditingController carbohydrateController;
  final TextEditingController fatController;
  final ValueChanged<TargetEstimateReady> onApplyEstimate;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = SaluSurfaceTokens.of(context);
    final estimate = estimateBaselineTargets(profile);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Your daily targets', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text(
          'Review or edit your daily calorie and macro targets. These guide your prepared diet and diary summary.',
          style: theme.textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 14),
        switch (estimate) {
          TargetEstimateReady() => GlassSurface(
              accentBorder: true,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Suggested estimate (${estimate.direction.label.toLowerCase()})',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: tokens.accentSage,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatProfileNumber(estimate.energyKcal)} kcal · '
                    'P ${formatProfileNumber(estimate.proteinGrams)} g · '
                    'C ${formatProfileNumber(estimate.carbohydrateGrams)} g · '
                    'F ${formatProfileNumber(estimate.fatGrams)} g',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Estimated via Mifflin–St Jeor (maintenance ≈ ${formatProfileNumber(estimate.maintenanceKcal)} kcal). This is an editable starting estimate, not medical advice.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: tokens.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: enabled ? () => onApplyEstimate(estimate) : null,
                    icon: const Icon(Icons.auto_fix_high_outlined, size: 18),
                    label: const Text('Apply suggested estimate'),
                  ),
                ],
              ),
            ),
          TargetEstimateRequiresGuidance(:final reasons) => Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Automatic targets are paused (${reasons.join(', ')}). Enter clinician-provided numbers below if you have them, or leave blank for neutral tracking.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          TargetEstimateIncomplete(:final missingFields) => Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Enter targets directly below, or go back to add ${missingFields.join(', ')} for an automatic estimate.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
        },
        const SizedBox(height: 16),
        TextFormField(
          controller: energyTargetController,
          enabled: enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Daily calorie target (optional)',
            suffixText: 'kcal',
          ),
          validator: validateOptionalPositiveNumber,
        ),
        const SizedBox(height: 18),
        Text(
          'Daily macros (optional)',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        for (final (controller, label) in [
          (proteinController, 'Protein'),
          (carbohydrateController, 'Carbohydrate'),
          (fatController, 'Fat'),
        ]) ...[
          TextFormField(
            controller: controller,
            enabled: enabled,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: label,
              suffixText: 'g/day',
            ),
            validator: validateOptionalPositiveNumber,
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class AiSetupOnboardingPage extends StatelessWidget {
  const AiSetupOnboardingPage({
    required this.hasConnectionsAction,
    required this.busy,
    required this.openingConnections,
    required this.statusMessage,
    required this.onOpenConnections,
    super.key,
  });

  final bool hasConnectionsAction;
  final bool busy;
  final bool openingConnections;
  final String? statusMessage;
  final VoidCallback onOpenConnections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = SaluSurfaceTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Photo meal analysis (AI)', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          'Connect an AI provider to snap a photo of your meal and automatically get a description plus editable calories and macros.',
          style: theme.textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 10),
        const Text(
          'AI setup is optional. Connecting a provider never authorizes automatic uploads — Salu only sends a photo when you tap Analyze or Save with AI.',
        ),
        const SizedBox(height: 20),
        if (hasConnectionsAction) ...[
          OutlinedButton.icon(
            onPressed: busy || openingConnections ? null : onOpenConnections,
            icon: const Icon(Icons.auto_awesome_outlined),
            label: Text(
              openingConnections ? 'Opening AI setup…' : 'Set up AI connection',
            ),
          ),
        ] else
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'You can connect an AI provider anytime in Settings.',
              ),
            ),
          ),
        if (statusMessage != null) ...[
          const SizedBox(height: 12),
          Text(statusMessage!, style: theme.textTheme.bodyMedium),
        ],
      ],
    );
  }
}

class ReviewOnboardingPage extends StatelessWidget {
  const ReviewOnboardingPage({
    required this.profile,
    required this.preparePlan,
    required this.canPreparePlan,
    required this.onPreparePlanChanged,
    super.key,
  });

  final PlanningProfile profile;
  final bool preparePlan;
  final bool canPreparePlan;
  final ValueChanged<bool> onPreparePlanChanged;

  String _textOrUnset(String value) => value.trim().isEmpty ? 'Not set' : value;

  String _weightSummary() {
    final start = profile.startingWeight;
    final target = profile.targetWeight;
    final unit = profile.weightUnit.label;
    if (start == null && target == null) return 'Not set';
    if (start != null && target != null) {
      return '${formatProfileNumber(start)} $unit → ${formatProfileNumber(target)} $unit';
    }
    if (start != null) return '${formatProfileNumber(start)} $unit';
    return 'Target ${formatProfileNumber(target)} $unit';
  }

  String _energySummary() {
    final kcal = profile.dailyEnergyKcal;
    if (kcal == null) return 'Not set';
    return '${formatProfileNumber(kcal)} kcal/day';
  }

  String _macroSummary() {
    final parts = <String>[
      if (profile.proteinGrams != null)
        'Protein ${formatProfileNumber(profile.proteinGrams)} g',
      if (profile.carbohydrateGrams != null)
        'Carbs ${formatProfileNumber(profile.carbohydrateGrams)} g',
      if (profile.fatGrams != null)
        'Fat ${formatProfileNumber(profile.fatGrams)} g',
    ];
    return parts.isEmpty ? 'Not set' : parts.join(' · ');
  }

  String _restrictionsSummary() {
    if (profile.dietaryRestrictions.isEmpty) return 'None';
    return profile.dietaryRestrictions.map((e) => e.label).join(', ');
  }

  String _medicalSummary() {
    final parts = <String>[
      for (final c in profile.medicalConditions) c.label,
      if (profile.medicalNotes.trim().isNotEmpty) profile.medicalNotes.trim(),
    ];
    return parts.isEmpty ? 'None' : parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = SaluSurfaceTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Review your setup', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text(
          'Everything stays on this device and can be updated anytime.',
          style: theme.textTheme.bodyMedium?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 16),
        if (canPreparePlan) ...[
          GlassSurface(
            accentBorder: true,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: preparePlan,
              onChanged: onPreparePlanChanged,
              title: const Text('Prepare my weekly diet & shopping list'),
              subtitle: const Text(
                'Auto-fill breakfast, lunch & dinner options matching your targets, restrictions & allergies.',
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        _SummaryRow(label: 'Weight & target', value: _weightSummary()),
        _SummaryRow(
          label: 'Activity',
          value: profile.activityLevel?.label ??
              _textOrUnset(profile.habitualActivity),
        ),
        if (profile.energyGoal.trim().isNotEmpty)
          _SummaryRow(label: 'Goal note', value: profile.energyGoal),
        _SummaryRow(label: 'Food restrictions', value: _restrictionsSummary()),
        _SummaryRow(
          label: 'Strict allergies',
          value: _textOrUnset(profile.preferences.strictAllergens),
        ),
        _SummaryRow(label: 'Medical conditions', value: _medicalSummary()),
        if (profile.preferences.likes.trim().isNotEmpty)
          _SummaryRow(label: 'Likes', value: profile.preferences.likes),
        if (profile.preferences.dislikes.trim().isNotEmpty)
          _SummaryRow(label: 'Dislikes', value: profile.preferences.dislikes),
        if (profile.preferences.exclusions.trim().isNotEmpty)
          _SummaryRow(
              label: 'Must exclude', value: profile.preferences.exclusions),
        _SummaryRow(label: 'Daily calorie target', value: _energySummary()),
        _SummaryRow(label: 'Macro targets', value: _macroSummary()),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelMedium),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
