import 'package:flutter/material.dart';
import 'package:salu_core/salu_core.dart';

import '../../theme/salu_theme.dart';
import 'meal_editor_ai.dart';
import 'meal_editor_data.dart';

/// Card for a single food item in [MealEditor] with inline editable fields for
/// name, portion, calories, protein, carbs, and fat.
class InlineMealItemCard extends StatefulWidget {
  const InlineMealItemCard({
    required this.item,
    required this.enabled,
    required this.onChanged,
    required this.onEditFull,
    required this.onAddLabel,
    required this.onOpenLabel,
    required this.onRemove,
    this.onSaveFavorite,
    super.key,
  });

  final PhotoMealItem item;
  final bool enabled;
  final ValueChanged<PhotoMealItem> onChanged;
  final VoidCallback onEditFull;
  final VoidCallback onAddLabel;
  final ValueChanged<String> onOpenLabel;
  final VoidCallback onRemove;
  final VoidCallback? onSaveFavorite;

  @override
  State<InlineMealItemCard> createState() => _InlineMealItemCardState();
}

class _InlineMealItemCardState extends State<InlineMealItemCard> {
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late final TextEditingController _kcal;
  late final TextEditingController _protein;
  late final TextEditingController _carbs;
  late final TextEditingController _fat;
  late MealUnit _unit;

  bool _editingInline = false;

  String _nutrientText(NutrientProfile profile, NutrientKey key) {
    final value = profile[key];
    return value.isKnown ? mealNumberText(value.numericValue!) : '';
  }

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.item.name);
    _amount = TextEditingController(
      text: widget.item.portion == null
          ? ''
          : mealNumberText(widget.item.portion!.amount),
    );
    _unit = widget.item.portion?.unit ?? MealUnit.grams;
    _kcal = TextEditingController(
      text: _nutrientText(widget.item.nutrients, NutrientKey.energyKcal),
    );
    _protein = TextEditingController(
      text: _nutrientText(widget.item.nutrients, NutrientKey.proteinG),
    );
    _carbs = TextEditingController(
      text: _nutrientText(widget.item.nutrients, NutrientKey.carbohydrateG),
    );
    _fat = TextEditingController(
      text: _nutrientText(widget.item.nutrients, NutrientKey.fatG),
    );
  }

  @override
  void didUpdateWidget(covariant InlineMealItemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_editingInline || oldWidget.item == widget.item) return;
    _syncFromItem(widget.item);
  }

  void _syncFromItem(PhotoMealItem item) {
    if (_name.text != item.name) _name.text = item.name;
    final amountText =
        item.portion == null ? '' : mealNumberText(item.portion!.amount);
    if (_amount.text != amountText) _amount.text = amountText;
    _unit = item.portion?.unit ?? MealUnit.grams;
    final kcalText = _nutrientText(item.nutrients, NutrientKey.energyKcal);
    if (_kcal.text != kcalText) _kcal.text = kcalText;
    final proteinText = _nutrientText(item.nutrients, NutrientKey.proteinG);
    if (_protein.text != proteinText) _protein.text = proteinText;
    final carbsText = _nutrientText(item.nutrients, NutrientKey.carbohydrateG);
    if (_carbs.text != carbsText) _carbs.text = carbsText;
    final fatText = _nutrientText(item.nutrients, NutrientKey.fatG);
    if (_fat.text != fatText) _fat.text = fatText;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _kcal.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  void _emit(PhotoMealItem updated) {
    _editingInline = true;
    widget.onChanged(updated);
    _editingInline = false;
  }

  void _onNameChanged(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    _emit(widget.item.copyWith(name: trimmed));
  }

  void _onPortionChanged({String? amountText, MealUnit? unit}) {
    final nextUnit = unit ?? _unit;
    final rawAmount = mealNumber(amountText ?? _amount.text);
    final nextPortion = (rawAmount != null && rawAmount > 0)
        ? MealPortion(rawAmount, nextUnit)
        : null;
    final previous = widget.item.portion;
    var nextNutrients = widget.item.nutrients;
    if (previous != null &&
        nextPortion != null &&
        previous.unit == nextPortion.unit &&
        previous.amount > 0 &&
        nextPortion.amount != previous.amount) {
      final factor = nextPortion.amount / previous.amount;
      if (factor.isFinite && factor > 0) {
        try {
          nextNutrients = widget.item.nutrients.scaled(factor);
        } on ArgumentError {
          // Keep existing nutrient values if scaling fails.
        }
      }
    }
    final updated = PhotoMealItem(
      id: widget.item.id,
      name: widget.item.name,
      portion: nextPortion,
      nutrients: nextNutrients,
      labelPaths: widget.item.labelPaths,
      source: widget.item.source,
      reviewIssues: widget.item.reviewIssues,
    );
    _emit(updated);
    if (nextNutrients != widget.item.nutrients) {
      _kcal.text = _nutrientText(nextNutrients, NutrientKey.energyKcal);
      _protein.text = _nutrientText(nextNutrients, NutrientKey.proteinG);
      _carbs.text = _nutrientText(nextNutrients, NutrientKey.carbohydrateG);
      _fat.text = _nutrientText(nextNutrients, NutrientKey.fatG);
    }
  }

  void _onNutrientChanged(NutrientKey key, String text) {
    final trimmed = text.trim();
    final values =
        Map<NutrientKey, NutrientValue>.of(widget.item.nutrients.values);
    if (trimmed.isEmpty) {
      values.remove(key);
    } else {
      final parsed = mealNumber(trimmed);
      if (parsed == null || parsed < 0 || !parsed.isFinite) return;
      values[key] = NutrientReported(parsed);
    }
    final screened = screenNutrition(
      NutrientProfile(values),
      portion: widget.item.portion,
    );
    _emit(
      widget.item.copyWith(
        nutrients: screened.profile,
        reviewIssues: screened.issues,
      ),
    );
  }

  Widget _macroField({
    required TextEditingController controller,
    required String label,
    required String suffix,
    required NutrientKey keyName,
  }) =>
      SizedBox(
        width: 112,
        child: TextField(
          controller: controller,
          enabled: widget.enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: label,
            suffixText: suffix,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
          ),
          onChanged: (value) => _onNutrientChanged(keyName, value),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final theme = Theme.of(context);
    final tokens = SaluSurfaceTokens.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _name,
                    enabled: widget.enabled,
                    maxLength: 120,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Food item',
                      isDense: true,
                      counterText: '',
                    ),
                    onChanged: _onNameChanged,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Remove item',
                  onPressed: widget.enabled ? widget.onRemove : null,
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 112,
                  child: TextField(
                    controller: _amount,
                    enabled: widget.enabled,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Portion',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (value) => _onPortionChanged(amountText: value),
                  ),
                ),
                DropdownButton<MealUnit>(
                  value: _unit,
                  onChanged: widget.enabled
                      ? (value) {
                          if (value == null) return;
                          setState(() => _unit = value);
                          _onPortionChanged(unit: value);
                        }
                      : null,
                  items: [
                    for (final unit in MealUnit.values)
                      DropdownMenuItem(value: unit, child: Text(unit.label)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _macroField(
                  controller: _kcal,
                  label: 'Calories',
                  suffix: 'kcal',
                  keyName: NutrientKey.energyKcal,
                ),
                _macroField(
                  controller: _protein,
                  label: 'Protein',
                  suffix: 'g',
                  keyName: NutrientKey.proteinG,
                ),
                _macroField(
                  controller: _carbs,
                  label: 'Carbs',
                  suffix: 'g',
                  keyName: NutrientKey.carbohydrateG,
                ),
                _macroField(
                  controller: _fat,
                  label: 'Fat',
                  suffix: 'g',
                  keyName: NutrientKey.fatG,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 2,
              children: [
                if (!item.nutrients.hasAnyKnownValue)
                  Text(
                    'Nutrition unknown',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.textMuted,
                    ),
                  ),
                if (isAiMealEstimateSource(item.source))
                  Text(
                    'AI estimate · editable',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.accentSage,
                    ),
                  ),
                if (item.source == 'nutrition-label')
                  Text(
                    'Nutrition label values',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.accentSage,
                    ),
                  ),
                if (item.labelPath != null)
                  Text(
                    'Label photo attached',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.textMuted,
                    ),
                  ),
              ],
            ),
            if (item.reviewIssues.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: theme.colorScheme.error,
                  ),
                  Text(
                    'Needs review',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
              for (final issue in item.reviewIssues)
                Text(
                  mealNutritionIssueText(issue),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
            ],
            Wrap(
              children: [
                TextButton(
                  onPressed: widget.enabled ? widget.onEditFull : null,
                  child: const Text('Edit food'),
                ),
                TextButton(
                  onPressed: widget.enabled ? widget.onAddLabel : null,
                  child: const Text('Add label photo'),
                ),
                if (widget.onSaveFavorite != null)
                  TextButton(
                    onPressed: widget.enabled ? widget.onSaveFavorite : null,
                    child: const Text('Save as food'),
                  ),
                for (final (number, label) in item.labelPaths.indexed)
                  TextButton(
                    onPressed:
                        widget.enabled ? () => widget.onOpenLabel(label) : null,
                    child: Text('Label ${number + 1}'),
                  ),
                TextButton(
                  onPressed: widget.enabled ? widget.onRemove : null,
                  child: const Text('Remove'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
