import 'package:flutter/material.dart';
import 'package:salu_core/salu_core.dart' hide MealSlot;

import 'recipe_planning.dart';
import 'week_plan.dart';

Future<bool> reviewRecipePlan(
    BuildContext context,
    WeekPlan before,
    WeekPlan after,
    Map<String, RecipeVersion> recipes,
    PlanningProfile profile,
    Set<MealPosition> changes) async {
  final days = changes.map((position) => position.day).toSet().toList()..sort();
  final original = {
    for (final item in before.groceries)
      if (item.requirementKey != null) item.requirementKey!: item
  };
  final next = {
    for (final item in after.groceries)
      if (item.requirementKey != null) item.requirementKey!: item
  };
  final keys = {...original.keys, ...next.keys}
      .where((key) =>
          !original.containsKey(key) ||
          !next.containsKey(key) ||
          original[key]?.requiredGrams != next[key]?.requiredGrams)
      .toList();
  return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                title: const Text('Review plan and shopping changes'),
                scrollable: true,
                content: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final day in days) ...[
                        Text(
                            MaterialLocalizations.of(context)
                                .formatMediumDate(before.dateFor(day)),
                            style: Theme.of(context).textTheme.titleSmall),
                        for (final position
                            in changes.where((position) => position.day == day))
                          Text(
                              '${position.slot.label}: ${before.meals[position]?.name ?? 'empty'} → ${after.meals[position]?.name ?? 'empty'} ${after.meals[position]?.details ?? ''}'),
                        for (final key in {
                          NutrientKey.energyKcal,
                          ...profile.targets.keys
                        })
                          Text(
                              '${nutrientTitle(key)}: ${_amount(dayTotals(before.meals, day, recipes)[key], key)} → ${_amount(dayTotals(after.meals, day, recipes)[key], key)}'),
                        if (profile.targets.isNotEmpty)
                          Text(targetSummary(
                              after.meals, day, recipes, profile.targets)),
                        const SizedBox(height: 8),
                      ],
                      const Text('Grocery requirements',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      if (keys.isEmpty)
                        const Text('No changes to ingredient requirements.'),
                      for (final key in keys)
                        Text(
                            '${(next[key] ?? original[key])!.name}: ${_required(original[key])} → ${_required(next[key])}${next[key]?.changed == true ? ' · check amount purchased' : ''}'),
                      const SizedBox(height: 8),
                      const Text(
                          'These totals describe the meals on the plan. They are not logged as eaten.'),
                    ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Confirm plan and groceries'))
                ],
              )) ??
      false;
}

String _required(GroceryItem? item) => item == null
    ? 'not required'
    : item.requiredGrams == null
        ? 'amount unresolved'
        : '${displayAmount(item.requiredGrams!)} g';

String _amount(RecipeTotal? total, NutrientKey key) {
  final amount = total?.amount;
  return amount == null
      ? 'unknown'
      : '${total!.estimated ? '≈' : ''}${displayAmount(amount)} ${key.unit}${total.complete ? '' : ' (partial)'}';
}

String nutrientTitle(NutrientKey key) => switch (key) {
      NutrientKey.energyKcal => 'Energy',
      NutrientKey.proteinG => 'Protein',
      NutrientKey.carbohydrateG => 'Carbs',
      NutrientKey.fatG => 'Fat',
      _ => key.wire,
    };

String targetSummary(Map<MealPosition, PlannedMeal> meals, int day,
    Map<String, RecipeVersion> recipes, Map<NutrientKey, double> targets) {
  final totals = dayTotals(meals, day, recipes);
  return [
    for (final entry in targets.entries)
      '${nutrientTitle(entry.key)}: ${_amount(totals[entry.key], entry.key)} of ${displayAmount(entry.value)} ${entry.key.unit} declared${totals[entry.key]?.complete == true ? _difference(totals[entry.key]!.amount! - entry.value, entry.key.unit) : ''}',
  ].join(' · ');
}

String _difference(double delta, String unit) => delta.abs() < .01
    ? ' (on target)'
    : ' (${displayAmount(delta.abs())} $unit ${delta < 0 ? 'below' : 'above'})';

String _recipeMacroLine(RecipeVersion recipe, double servings) {
  final totals = recipe.forServings(servings);
  final kcal = totals[NutrientKey.energyKcal]?.amount;
  final protein = totals[NutrientKey.proteinG]?.amount;
  final carbs = totals[NutrientKey.carbohydrateG]?.amount;
  final fat = totals[NutrientKey.fatG]?.amount;
  final parts = <String>[
    if (kcal != null) '${kcal.round()} kcal',
    if (protein != null) 'P ${protein.round()}g',
    if (carbs != null) 'C ${carbs.round()}g',
    if (fat != null) 'F ${fat.round()}g',
  ];
  return parts.isEmpty ? '${recipe.prepMinutes} min' : parts.join(' · ');
}

Future<({PlannedMeal? meal})?> chooseRecipe(
  BuildContext context,
  List<RecipeVersion> recipes,
  PlannedMeal? current, {
  MealSlot? slot,
  Map<RecipeVersion, List<String>> ineligibleReasons = const {},
  List<String> currentConflictReasons = const [],
  VoidCallback? onEditPreferences,
}) async {
  final ordered = List<RecipeVersion>.of(recipes);
  if (slot != null) {
    ordered.sort((a, b) {
      final aFits = a.fitsMealSlot(slot.name) ? 0 : 1;
      final bFits = b.fitsMealSlot(slot.name) ? 0 : 1;
      if (aFits != bFits) return aFits.compareTo(bFits);
      return a.name.compareTo(b.name);
    });
  }
  var selected =
      ordered.where((recipe) => recipe.key == current?.recipeKey).firstOrNull;
  var portions = current?.servings ?? 1.0;
  var pinned = current?.pinned ?? false;
  var manual = current != null && current.recipeKey == null;
  var name = manual ? current.name : '';
  return showDialog<({PlannedMeal? meal})>(
    context: context,
    builder: (context) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
              title: Text(
                slot == null ? 'Meal options' : '${slot.label} options',
              ),
              scrollable: true,
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (currentConflictReasons.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Pinned meal conflict: ${currentConflictReasons.map(describeIneligibilityReason).join(' ')} Replace, unpin, or remove this meal, or update food preferences.',
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (ordered.isEmpty)
                      const Text(
                          'No resolved recipes meet your current restrictions and exclusions.'),
                    SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: manual,
                        title: const Text('Use a manual meal note'),
                        onChanged: (value) => refresh(() => manual = value)),
                    if (manual)
                      TextFormField(
                          initialValue: name,
                          maxLength: 120,
                          decoration:
                              const InputDecoration(labelText: 'Meal name'),
                          onChanged: (value) =>
                              refresh(() => name = value.trim())),
                    if (manual)
                      const Text(
                          'Notes appear on the schedule, but don’t produce nutrition or groceries.'),
                    if (!manual && ordered.isNotEmpty) ...[
                      DropdownButton<RecipeVersion>(
                          value: selected,
                          isExpanded: true,
                          hint: const Text('Select a recipe'),
                          items: [
                            for (final recipe in ordered)
                              DropdownMenuItem(
                                  value: recipe,
                                  child: Text(recipe.name,
                                      overflow: TextOverflow.ellipsis))
                          ],
                          onChanged: (value) => refresh(() {
                                selected = value;
                                portions = 1;
                              })),
                      const SizedBox(height: 8),
                      Text(
                        'Tap an option to swap',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 6),
                      for (final recipe in ordered.take(6))
                        Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          color: selected?.key == recipe.key
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => refresh(() {
                              selected = recipe;
                              portions = portions
                                  .clamp(recipe.minServings, recipe.maxServings)
                                  .toDouble();
                            }),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          recipe.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${recipe.prepMinutes} min · ${_recipeMacroLine(recipe, 1)}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (selected?.key == recipe.key)
                                    const Icon(Icons.check_circle, size: 18),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                    if (!manual && selected != null) ...[
                      const SizedBox(height: 8),
                      for (final recipe in [selected!]) ...[
                        Text(recipe.method,
                            style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 6),
                        Text(
                          'Portion: ${displayAmount(portions)} servings · ${_recipeMacroLine(recipe, portions)}',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final preset in const [0.5, 1.0, 1.5, 2.0])
                              if (recipe.accepts(preset))
                                ChoiceChip(
                                  label: Text('${displayAmount(preset)}×'),
                                  selected: (portions - preset).abs() < 0.01,
                                  onSelected: (_) =>
                                      refresh(() => portions = preset),
                                ),
                          ],
                        ),
                        if (recipe.maxServings > recipe.minServings)
                          Slider(
                              min: recipe.minServings,
                              max: recipe.maxServings,
                              value: portions
                                  .clamp(recipe.minServings, recipe.maxServings)
                                  .toDouble(),
                              divisions:
                                  ((recipe.maxServings - recipe.minServings) *
                                          4)
                                      .ceil(),
                              onChanged: (value) =>
                                  refresh(() => portions = value)),
                      ],
                    ],
                    CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: pinned,
                        title: const Text('Pin this slot'),
                        onChanged: (value) =>
                            refresh(() => pinned = value ?? false)),
                    if (ineligibleReasons.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      if (ordered.isEmpty)
                        for (final entry in ineligibleReasons.entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '${entry.key.name}: ${entry.value.map(describeIneligibilityReason).join(' ')}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          )
                      else
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(
                              'Excluded recipes (${ineligibleReasons.length})'),
                          children: [
                            for (final entry in ineligibleReasons.entries)
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(entry.key.name),
                                subtitle: Text(entry.value
                                    .map(describeIneligibilityReason)
                                    .join(' ')),
                              ),
                          ],
                        ),
                    ],
                    if ((ineligibleReasons.isNotEmpty ||
                            currentConflictReasons.isNotEmpty) &&
                        onEditPreferences != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () {
                            Navigator.pop(context);
                            onEditPreferences();
                          },
                          icon: const Icon(Icons.tune),
                          label: const Text('Edit food preferences'),
                        ),
                      ),
                  ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                if (current != null)
                  TextButton(
                      onPressed: () => Navigator.pop(context, (meal: null)),
                      child: const Text('Remove')),
                FilledButton(
                    onPressed: manual
                        ? (name.isEmpty
                            ? null
                            : () => Navigator.pop(context, (
                                  meal: PlannedMeal(name,
                                      details: 'Manual note', pinned: pinned)
                                )))
                        : selected?.accepts(portions) == true
                            ? () => Navigator.pop(context, (
                                  meal: plannedRecipe(selected!, portions,
                                      pinned: pinned)
                                ))
                            : null,
                    child: const Text('Review change'))
              ],
            )),
  );
}
