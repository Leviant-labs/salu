import 'dart:io';

import 'package:salu_core/salu_core.dart';
import 'package:salu_data/salu_data.dart';

import '../../data_transfer/data_write_gate.dart';
import 'local_json_file.dart';

export 'package:salu_core/salu_core.dart'
    show
        ActivityLevel,
        ActivityLevelDetails,
        AllergenId,
        AllergenIdLabel,
        BiologicalSex,
        DietaryRestriction,
        DietaryRestrictionLabel,
        FoodPreferences,
        MedicalCondition,
        MedicalConditionDetails,
        PlanningProfile,
        TargetEstimateIncomplete,
        TargetEstimateOutcome,
        TargetEstimateReady,
        TargetEstimateRequiresGuidance,
        WeightGoalDirection,
        WeightGoalDirectionLabel,
        WeightUnit,
        estimateBaselineTargets,
        inferWeightGoalDirection,
        resolveAllergen,
        resolveStrictAllergens;

extension WeightUnitLabel on WeightUnit {
  String get label => switch (this) {
        WeightUnit.kilograms => 'kg',
        WeightUnit.pounds => 'lb',
      };
}

class PlanningProfileStore {
  PlanningProfileStore({
    Future<Directory> Function()? directory,
    LocalDocumentStore? documents,
    DataWriteGate? gate,
  })  : _file = directory == null
            ? LocalJsonFile('planning_profile_v1.json')
            : LocalJsonFile('planning_profile_v1.json', directory: directory),
        _documents = documents,
        _gate = gate;

  static final local = PlanningProfileStore();

  final LocalJsonFile _file;
  final LocalDocumentStore? _documents;
  final DataWriteGate? _gate;
  static const _key = 'planning-profile';

  Future<T> _runWrite<T>(Future<T> Function() work) =>
      _gate != null ? _gate.runWrite(work) : work();

  Future<PlanningProfile> load() async {
    final docs = _documents;
    if (docs == null) {
      return PlanningProfile.fromJson(await _file.read() ?? const {});
    }
    final stored = await docs.read(_key);
    if (stored != null) {
      final profile = PlanningProfile.fromJson(stored.data);
      if (!stored.data.containsKey('version')) {
        final migrated = <String, Object?>{
          ...stored.data,
          'version': PlanningProfile.currentVersion,
        };
        if (!await _runWrite(() => docs.put(_key, stored.revision, migrated))) {
          final latest = await docs.read(_key);
          if (latest != null) return PlanningProfile.fromJson(latest.data);
        }
      }
      return profile;
    }
    final legacy = await _file.read();
    if (legacy == null) return const PlanningProfile();
    final profile = PlanningProfile.fromJson(legacy);
    if (await _runWrite(
        () => docs.put(_key, 0, {...legacy, ...profile.toJson()}))) {
      return profile;
    }
    return PlanningProfile.fromJson((await docs.read(_key))!.data);
  }

  Future<void> save(PlanningProfile profile) {
    profile.validate();
    return _update((saved) => {
          ...?saved,
          ...profile.toJson(),
        });
  }

  Future<void> savePreferences(FoodPreferences preferences) => _update(
        (saved) => {
          ...?saved,
          ...PlanningProfile.fromJson(saved ?? const {}).toJson(),
          'preferences': preferences.toJson(),
        },
      );

  Future<void> skipOnboarding() => _update((saved) => {
        ...?saved,
        ...PlanningProfile.fromJson(saved ?? const {}).toJson(),
        'onboarded': true,
      });

  Future<void> _update(
      Map<String, Object?> Function(Map<String, dynamic>?) change) async {
    final docs = _documents;
    if (docs == null) return _runWrite(() => _file.update(change));
    await load();
    await _runWrite(() async {
      final old = await docs.read(_key);
      if (old != null) {
        PlanningProfile.fromJson(old.data);
      }
      if (!await docs.put(_key, old?.revision ?? 0, change(old?.data))) {
        throw StateError('The profile changed while saving');
      }
    });
  }
}
