import 'package:salu_core/salu_core.dart';

import '../codec/recipe_codec.dart' as codec;
import 'local_document_store.dart';

/// App-authored starter recipes plus user-created [RecipeVersion] records.
///
/// Where an ingredient is cooked, the shopping amount is for the ready-cooked
/// form. The app must not infer dry amounts from cooked weights.
final class RecipeLibraryRepository {
  const RecipeLibraryRepository(this.foods, this.documents, {this.runWrite});

  final FoodRepository foods;
  final LocalDocumentStore documents;
  final Future<T> Function<T>(Future<T> Function() work)? runWrite;

  static const _key = 'recipe-library';
  static const int currentVersion = 1;

  Future<T> _write<T>(Future<T> Function() work) =>
      runWrite != null ? runWrite!(work) : work();

  Future<List<RecipeVersion>> load() async {
    final local = await documents.read(_key);
    final user =
        local == null ? const <RecipeVersion>[] : await _readAndMigrate(local);
    final ids = _starterRecipes
        .expand(
          (recipe) => recipe.ingredients.map((ingredient) => ingredient.$1),
        )
        .toSet();
    final entries = <int, Food>{};
    await Future.wait(ids.map((id) async {
      final food = await foods.findById('bundled-fdc-$id');
      if (food != null) entries[id] = food;
    }));
    return [
      for (final recipe in _starterRecipes)
        if (recipe.ingredients
            .every((ingredient) => entries.containsKey(ingredient.$1)))
          RecipeVersion(
            id: recipe.id,
            name: recipe.name,
            prepMinutes: recipe.minutes,
            method: recipe.method,
            allergens: recipe.allergens,
            allergenSource: recipe.allergenSource,
            mealTypes: recipe.mealTypes,
            ingredients: [
              for (final (id, grams, name) in recipe.ingredients)
                RecipeIngredient(
                  food: entries[id]!,
                  edibleGrams: grams,
                  purchaseName: name,
                  purchaseGrams: grams,
                ),
            ],
          ),
      ...user,
    ];
  }

  Future<List<RecipeVersion>> _readAndMigrate(LocalRecord local) async {
    final decoded = _decodeUserRecipes(local.data);
    final rawRows = local.data['recipes'] as List? ?? const [];
    final isCurrent = codec.isCurrentDocumentVersion(
      local.data,
      currentVersion,
      documentName: _key,
    );
    final needsItemMigration = rawRows.any(
      (raw) => raw is Map && raw['versionFormat'] != codec.recipeFormatVersion,
    );
    if (!isCurrent || needsItemMigration) {
      final migrated = <String, Object?>{
        ...local.data,
        'version': currentVersion,
        'recipes': [
          for (final recipe in decoded) codec.encodeRecipe(recipe),
        ],
      };
      if (!await _write(() => documents.put(_key, local.revision, migrated))) {
        final latest = await documents.read(_key);
        if (latest != null) return _decodeUserRecipes(latest.data);
      }
    }
    return decoded;
  }

  List<RecipeVersion> _decodeUserRecipes(Map<String, dynamic> data) {
    codec.isCurrentDocumentVersion(data, currentVersion, documentName: _key);
    final rawRecipes = data['recipes'];
    if (rawRecipes == null) return const [];
    if (rawRecipes is! List) {
      throw FormatException('Invalid recipes list in $_key', rawRecipes);
    }
    return [
      for (final raw in rawRecipes)
        if (raw is Map)
          codec.decodeRecipe(Map<String, dynamic>.from(raw))
        else
          throw FormatException('Invalid recipe entry in $_key', raw),
    ];
  }

  Future<void> add(RecipeVersion recipe) async {
    final previous = await documents.read(_key);
    final existing = previous == null
        ? const <RecipeVersion>[]
        : _decodeUserRecipes(previous.data);
    if (existing
        .any((row) => row.id == recipe.id && row.version == recipe.version)) {
      throw StateError('This recipe version already exists');
    }
    if (!await _write(() => documents.put(_key, previous?.revision ?? 0, {
          ...?previous?.data,
          'version': currentVersion,
          'recipes': [
            for (final row in existing) codec.encodeRecipe(row),
            codec.encodeRecipe(recipe),
          ],
        }))) {
      throw StateError('The recipe library changed. Try again.');
    }
  }
}

const _starterAllergenProvenance =
    'Salu starter ingredient review (2026-11-21) against USDA FDC SR Legacy 2018-04 listed ingredients; listed ingredients only, not a cross-contamination guarantee.';

typedef _Starter = ({
  String id,
  String name,
  int minutes,
  String method,
  Set<String>? allergens,
  String? allergenSource,
  Set<String> mealTypes,
  List<(int, double, String)> ingredients,
});

const _starterRecipes = <_Starter>[
  (
    id: 'chickpea-tomato',
    name: 'Chickpea and tomato salad',
    minutes: 10,
    method:
        'Toss chopped tomato and onion with drained chickpeas and olive oil.',
    allergens: <String>{},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (173757, 180, 'Cooked chickpeas, drained'),
      (170457, 120, 'Tomatoes'),
      (170000, 25, 'Onions'),
      (171413, 10, 'Olive oil'),
    ],
  ),
  (
    id: 'sardine-toast',
    name: 'Sardine and tomato toast',
    minutes: 10,
    method:
        'Toast the bread, then top with drained sardines and sliced tomato.',
    allergens: null,
    allergenSource: null,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (175139, 90, 'Oil-packed sardines, drained'),
      (172688, 90, 'Whole-wheat bread'),
      (170457, 90, 'Tomatoes'),
    ],
  ),
  (
    id: 'yogurt-oats',
    name: 'Yogurt, banana and oats',
    minutes: 5,
    method: 'Stir oats into the yogurt and top with sliced banana.',
    allergens: <String>{'milk', 'wheatGluten'},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'breakfast'},
    ingredients: [
      (171304, 200, 'Plain Greek yogurt'),
      (169705, 55, 'Dry oats'),
      (173944, 110, 'Bananas (edible weight)'),
    ],
  ),
  (
    id: 'lentil-rice',
    name: 'Lentil and rice bowl',
    minutes: 15,
    method:
        'Warm cooked rice and lentils; serve with sliced tomato and olive oil.',
    allergens: <String>{},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (172421, 160, 'Cooked lentils, drained'),
      (169757, 165, 'Cooked white rice'),
      (170457, 95, 'Tomatoes'),
      (171413, 8, 'Olive oil'),
    ],
  ),
  (
    id: 'tofu-quinoa',
    name: 'Tofu quinoa bowl',
    minutes: 20,
    method: 'Pan-sear diced tofu and carrot; serve over warm cooked quinoa.',
    allergens: <String>{'soy'},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (172475, 150, 'Firm tofu'),
      (168917, 160, 'Cooked quinoa'),
      (170393, 100, 'Carrots'),
      (171413, 8, 'Olive oil'),
    ],
  ),
  (
    id: 'tuna-pasta',
    name: 'Tuna and tomato pasta',
    minutes: 15,
    method:
        'Toss warm cooked pasta with drained tuna, sliced tomato and olive oil.',
    allergens: null,
    allergenSource: null,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (168928, 185, 'Cooked pasta'),
      (173709, 110, 'Tuna in water, drained'),
      (170457, 130, 'Tomatoes'),
      (171413, 10, 'Olive oil'),
    ],
  ),
  (
    id: 'chicken-couscous',
    name: 'Chicken and couscous bowl',
    minutes: 15,
    method:
        'Warm cooked chicken and couscous, then serve with chopped tomato and olive oil.',
    allergens: <String>{'wheatGluten'},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (171477, 130, 'Roasted chicken breast'),
      (169700, 180, 'Cooked couscous'),
      (170457, 115, 'Tomatoes'),
      (171413, 10, 'Olive oil'),
    ],
  ),
  (
    id: 'fava-toast',
    name: 'Broad bean and feta toast',
    minutes: 10,
    method:
        'Mash drained cooked beans with olive oil; spread on toast with crumbled feta.',
    allergens: null,
    allergenSource: null,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (170378, 145, 'Cooked broad beans, drained'),
      (173420, 50, 'Feta'),
      (172688, 90, 'Whole-wheat bread'),
      (171413, 8, 'Olive oil'),
    ],
  ),
  (
    id: 'chia-banana-bowl',
    name: 'Chia, banana and almond bowl',
    minutes: 5,
    method:
        'Soak chia seeds in water and top with sliced banana, apple and almonds.',
    allergens: <String>{'treeNut'},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'breakfast'},
    ingredients: [
      (170554, 30, 'Chia seeds'),
      (173944, 120, 'Bananas (edible weight)'),
      (171688, 100, 'Apples'),
      (170567, 20, 'Almonds'),
    ],
  ),
  (
    id: 'egg-avocado-plate',
    name: 'Boiled eggs, avocado and tomato plate',
    minutes: 10,
    method: 'Slice hard-boiled eggs and avocado over fresh spinach and tomato.',
    allergens: <String>{'egg'},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'breakfast'},
    ingredients: [
      (173424, 100, 'Hard-boiled eggs'),
      (171705, 80, 'Avocado'),
      (170457, 100, 'Tomatoes'),
      (168462, 40, 'Spinach'),
    ],
  ),
  (
    id: 'fruit-chia-bowl',
    name: 'Kiwi, mango and chia bowl',
    minutes: 5,
    method: 'Dice kiwi, mango and banana and stir with soaked chia seeds.',
    allergens: <String>{},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'breakfast'},
    ingredients: [
      (168153, 120, 'Kiwifruit'),
      (169910, 120, 'Mango'),
      (173944, 80, 'Bananas (edible weight)'),
      (170554, 25, 'Chia seeds'),
    ],
  ),
  (
    id: 'chicken-sweet-potato',
    name: 'Roasted chicken, sweet potato and broccoli',
    minutes: 25,
    method:
        'Roast sweet potato and broccoli with olive oil; serve with sliced chicken breast.',
    allergens: <String>{},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (171477, 150, 'Roasted chicken breast'),
      (168482, 180, 'Sweet potatoes'),
      (170379, 120, 'Broccoli'),
      (171413, 10, 'Olive oil'),
    ],
  ),
  (
    id: 'salmon-quinoa-greens',
    name: 'Baked salmon, quinoa and broccoli',
    minutes: 20,
    method:
        'Bake salmon with olive oil and serve alongside warm quinoa and steamed broccoli.',
    allergens: <String>{'fish'},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (175168, 140, 'Atlantic salmon'),
      (168917, 150, 'Cooked quinoa'),
      (170379, 110, 'Broccoli'),
      (171413, 8, 'Olive oil'),
    ],
  ),
  (
    id: 'cod-potato-collards',
    name: 'Cod with boiled potatoes and collard greens',
    minutes: 25,
    method:
        'Serve baked Atlantic cod with boiled potatoes, collard greens and olive oil.',
    allergens: <String>{'fish'},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (171956, 150, 'Fresh Atlantic cod'),
      (170026, 200, 'Potatoes'),
      (170407, 130, 'Cooked collard greens'),
      (171413, 12, 'Olive oil'),
    ],
  ),
  (
    id: 'black-bean-avocado',
    name: 'Black bean, avocado and pepper bowl',
    minutes: 10,
    method:
        'Combine warm black beans with diced avocado, sweet pepper, tomato and olive oil.',
    allergens: <String>{},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'lunch', 'dinner'},
    ingredients: [
      (173735, 180, 'Cooked black beans'),
      (171705, 75, 'Avocado'),
      (170108, 100, 'Red sweet peppers'),
      (170457, 100, 'Tomatoes'),
      (171413, 8, 'Olive oil'),
    ],
  ),
  (
    id: 'egg-spinach-mushrooms',
    name: 'Eggs, spinach and sautéed mushrooms',
    minutes: 12,
    method:
        'Sauté mushrooms and spinach in olive oil; serve with hard-boiled eggs and avocado.',
    allergens: <String>{'egg'},
    allergenSource: _starterAllergenProvenance,
    mealTypes: <String>{'breakfast', 'lunch', 'dinner'},
    ingredients: [
      (173424, 150, 'Hard-boiled eggs'),
      (168462, 80, 'Spinach'),
      (169251, 100, 'White mushrooms'),
      (171705, 70, 'Avocado'),
      (171413, 10, 'Olive oil'),
    ],
  ),
];
