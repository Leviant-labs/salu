import 'package:flutter/material.dart';
import 'package:salu_core/salu_core.dart';
import 'package:salu_data/salu_data.dart';

import '../../data_transfer/data_write_gate.dart';
import '../../theme/glass_surface.dart';
import '../../theme/tactile_controls.dart';
import 'onboarding_controller.dart';
import 'onboarding_pages.dart';

/// Resumable, seven-step first-run onboarding wizard.
class OnboardingWizard extends StatefulWidget {
  const OnboardingWizard({
    required this.store,
    required this.onCompleted,
    this.openConnections,
    this.onPreparePlan,
    this.gate,
    super.key,
  });

  final OnboardingStore store;
  final VoidCallback onCompleted;
  final Future<void> Function(BuildContext)? openConnections;

  /// Optional hook called after onboarding completes when the user opts to
  /// prepare their initial weekly diet and shopping list right away.
  final Future<void> Function(PlanningProfile profile)? onPreparePlan;
  final DataWriteGate? gate;

  @override
  State<OnboardingWizard> createState() => _OnboardingWizardState();
}

class _OnboardingWizardState extends State<OnboardingWizard> {
  final _form = GlobalKey<FormState>();
  final _weight = TextEditingController();
  final _targetWeight = TextEditingController();
  final _height = TextEditingController();
  final _age = TextEditingController();
  final _goal = TextEditingController();
  final _likes = TextEditingController();
  final _dislikes = TextEditingController();
  final _exclusions = TextEditingController();
  final _allergens = TextEditingController();
  final _medicalNotes = TextEditingController();
  final _energyTarget = TextEditingController();
  final _protein = TextEditingController();
  final _carbohydrate = TextEditingController();
  final _fat = TextEditingController();

  late OnboardingController _controller;
  WeightUnit _unit = WeightUnit.kilograms;
  BiologicalSex? _equationSex;
  ActivityLevel? _activityLevel;
  List<DietaryRestriction> _dietaryRestrictions = const [];
  List<MedicalCondition> _medicalConditions = const [];
  bool _openingConnections = false;
  bool _preparingPlan = false;
  bool _preparePlan = true;
  String? _aiMessage;

  @override
  void initState() {
    super.initState();
    _controller = OnboardingController(widget.store, gate: widget.gate);
    _initLoad();
  }

  @override
  void didUpdateWidget(covariant OnboardingWizard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.store, widget.store) ||
        !identical(oldWidget.gate, widget.gate)) {
      _controller.dispose();
      _controller = OnboardingController(widget.store, gate: widget.gate);
      _initLoad();
    }
  }

  Future<void> _initLoad() async {
    await _controller.load();
    if (!mounted) return;
    if (_controller.loaded) {
      _syncFields(_controller.draft.profile);
      _maybePrefillTargetsIfEmpty();
    }
  }

  void _syncFields(PlanningProfile profile) {
    _weight.text = formatProfileNumber(profile.startingWeight);
    _targetWeight.text = formatProfileNumber(profile.targetWeight);
    _unit = profile.weightUnit;
    _height.text = formatProfileNumber(profile.heightCm);
    _age.text = profile.ageYears?.toString() ?? '';
    _equationSex = profile.equationSex;
    _activityLevel = profile.activityLevel;
    _goal.text = profile.energyGoal;
    _dietaryRestrictions = List<DietaryRestriction>.of(
      profile.dietaryRestrictions,
    );
    _medicalConditions = List<MedicalCondition>.of(profile.medicalConditions);
    _medicalNotes.text = profile.medicalNotes;
    _likes.text = profile.preferences.likes;
    _dislikes.text = profile.preferences.dislikes;
    _exclusions.text = profile.preferences.exclusions;
    _allergens.text = profile.preferences.strictAllergens;
    _energyTarget.text = formatProfileNumber(profile.dailyEnergyKcal);
    _protein.text = formatProfileNumber(profile.proteinGrams);
    _carbohydrate.text = formatProfileNumber(profile.carbohydrateGrams);
    _fat.text = formatProfileNumber(profile.fatGrams);
  }

  void _applyEstimate(TargetEstimateReady estimate) {
    setState(() {
      _energyTarget.text = formatProfileNumber(estimate.energyKcal);
      _protein.text = formatProfileNumber(estimate.proteinGrams);
      _carbohydrate.text = formatProfileNumber(estimate.carbohydrateGrams);
      _fat.text = formatProfileNumber(estimate.fatGrams);
    });
  }

  void _maybePrefillTargetsIfEmpty() {
    if (_controller.draft.step != OnboardingStep.targets) return;
    if (_energyTarget.text.trim().isNotEmpty ||
        _protein.text.trim().isNotEmpty ||
        _carbohydrate.text.trim().isNotEmpty ||
        _fat.text.trim().isNotEmpty) {
      return;
    }
    final outcome = estimateBaselineTargets(_controller.draft.profile);
    if (outcome is TargetEstimateReady) {
      _applyEstimate(outcome);
    }
  }

  PlanningProfile _previewProfileForStats() {
    final base = _controller.draft.profile;
    return base.copyWith(
      heightCm: parseProfileNumber(_height.text),
      clearHeightCm: _height.text.trim().isEmpty,
      ageYears: parseProfileAge(_age.text),
      clearAgeYears: _age.text.trim().isEmpty,
      equationSex: _equationSex,
      clearEquationSex: _equationSex == null,
    );
  }

  PlanningProfile _profileForCurrentStep(OnboardingStep step) {
    final base = _controller.draft.profile;
    return switch (step) {
      OnboardingStep.welcome ||
      OnboardingStep.aiSetup ||
      OnboardingStep.review =>
        base,
      OnboardingStep.goals => base.copyWith(
          startingWeight: parseProfileNumber(_weight.text),
          clearStartingWeight: _weight.text.trim().isEmpty,
          targetWeight: parseProfileNumber(_targetWeight.text),
          clearTargetWeight: _targetWeight.text.trim().isEmpty,
          weightUnit: _unit,
          activityLevel: _activityLevel,
          clearActivityLevel: _activityLevel == null,
          habitualActivity: _activityLevel?.label ?? base.habitualActivity,
          energyGoal: _goal.text.trim(),
        ),
      OnboardingStep.startingPoint => base.copyWith(
          heightCm: parseProfileNumber(_height.text),
          clearHeightCm: _height.text.trim().isEmpty,
          ageYears: parseProfileAge(_age.text),
          clearAgeYears: _age.text.trim().isEmpty,
          equationSex: _equationSex,
          clearEquationSex: _equationSex == null,
        ),
      OnboardingStep.preferences => base.copyWith(
          dietaryRestrictions: _dietaryRestrictions,
          medicalConditions: _medicalConditions,
          medicalNotes: _medicalNotes.text.trim(),
          preferences: FoodPreferences(
            likes: _likes.text.trim(),
            dislikes: _dislikes.text.trim(),
            exclusions: _exclusions.text.trim(),
            strictAllergens: _allergens.text.trim(),
          ),
        ),
      OnboardingStep.targets => base.copyWith(
          dailyEnergyKcal: parseProfileNumber(_energyTarget.text),
          clearDailyEnergyKcal: _energyTarget.text.trim().isEmpty,
          proteinGrams: parseProfileNumber(_protein.text),
          clearProteinGrams: _protein.text.trim().isEmpty,
          carbohydrateGrams: parseProfileNumber(_carbohydrate.text),
          clearCarbohydrateGrams: _carbohydrate.text.trim().isEmpty,
          fatGrams: parseProfileNumber(_fat.text),
          clearFatGrams: _fat.text.trim().isEmpty,
        ),
    };
  }

  Future<void> _onNext() async {
    if (_controller.busy || _preparingPlan) return;
    final formState = _form.currentState;
    if (formState != null && !formState.validate()) return;
    FocusScope.of(context).unfocus();
    final step = _controller.draft.step;
    final profile = _profileForCurrentStep(step);
    if (await _controller.next(profile) && mounted) {
      _syncFields(_controller.draft.profile);
      _maybePrefillTargetsIfEmpty();
    }
  }

  Future<void> _onBack() async {
    if (_controller.busy || _preparingPlan) return;
    FocusScope.of(context).unfocus();
    if (await _controller.back() && mounted) {
      _syncFields(_controller.draft.profile);
    }
  }

  Future<void> _onSkipStep() async {
    if (_controller.busy || _preparingPlan) return;
    FocusScope.of(context).unfocus();
    if (await _controller.skipStep() && mounted) {
      _syncFields(_controller.draft.profile);
      _maybePrefillTargetsIfEmpty();
    }
  }

  Future<void> _onFinish() async {
    if (_controller.busy || _preparingPlan) return;
    FocusScope.of(context).unfocus();
    final profileSnapshot = _controller.draft.profile.copyWith(onboarded: true);
    if (!await _controller.finish() || !mounted) return;
    if (_preparePlan && widget.onPreparePlan != null) {
      setState(() => _preparingPlan = true);
      try {
        await widget.onPreparePlan!(profileSnapshot);
      } catch (_) {
        // Non-fatal: the user can still prepare the plan on the Plan screen.
      } finally {
        if (mounted) setState(() => _preparingPlan = false);
      }
    }
    if (mounted) widget.onCompleted();
  }

  Future<void> _onSkipSetup() async {
    if (_controller.busy || _preparingPlan) return;
    FocusScope.of(context).unfocus();
    if (await _controller.skipSetup() && mounted) {
      widget.onCompleted();
    }
  }

  Future<void> _onOpenConnections() async {
    final open = widget.openConnections;
    if (open == null || _openingConnections) return;
    setState(() {
      _openingConnections = true;
      _aiMessage = null;
    });
    try {
      await open(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _aiMessage =
              'AI setup was not completed. You can skip this step or set it up later in Settings.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _openingConnections = false);
      }
    }
  }

  Widget _buildPage(OnboardingStep step, bool busy) => switch (step) {
        OnboardingStep.welcome => const WelcomeOnboardingPage(),
        OnboardingStep.goals => GoalsOnboardingPage(
            weightController: _weight,
            targetWeightController: _targetWeight,
            unit: _unit,
            onUnitChanged: (unit) => setState(() => _unit = unit),
            activityLevel: _activityLevel,
            onActivityLevelChanged: (level) =>
                setState(() => _activityLevel = level),
            goalController: _goal,
            enabled: !busy,
          ),
        OnboardingStep.startingPoint => StartingPointOnboardingPage(
            heightController: _height,
            ageController: _age,
            equationSex: _equationSex,
            onEquationSexChanged: (sex) => setState(() => _equationSex = sex),
            previewProfile: _previewProfileForStats,
            enabled: !busy,
          ),
        OnboardingStep.preferences => PreferencesOnboardingPage(
            dietaryRestrictions: _dietaryRestrictions,
            onDietaryRestrictionsChanged: (value) =>
                setState(() => _dietaryRestrictions = value),
            medicalConditions: _medicalConditions,
            onMedicalConditionsChanged: (value) =>
                setState(() => _medicalConditions = value),
            medicalNotesController: _medicalNotes,
            likesController: _likes,
            dislikesController: _dislikes,
            exclusionsController: _exclusions,
            allergensController: _allergens,
            enabled: !busy,
          ),
        OnboardingStep.targets => TargetsOnboardingPage(
            profile: _controller.draft.profile,
            energyTargetController: _energyTarget,
            proteinController: _protein,
            carbohydrateController: _carbohydrate,
            fatController: _fat,
            onApplyEstimate: _applyEstimate,
            enabled: !busy,
          ),
        OnboardingStep.aiSetup => AiSetupOnboardingPage(
            hasConnectionsAction: widget.openConnections != null,
            busy: busy,
            openingConnections: _openingConnections,
            statusMessage: _aiMessage,
            onOpenConnections: _onOpenConnections,
          ),
        OnboardingStep.review => ReviewOnboardingPage(
            profile: _controller.draft.profile,
            preparePlan: _preparePlan,
            canPreparePlan: widget.onPreparePlan != null,
            onPreparePlanChanged: (value) =>
                setState(() => _preparePlan = value),
          ),
      };

  @override
  void dispose() {
    _controller.dispose();
    for (final controller in [
      _weight,
      _targetWeight,
      _height,
      _age,
      _goal,
      _likes,
      _dislikes,
      _exclusions,
      _allergens,
      _medicalNotes,
      _energyTarget,
      _protein,
      _carbohydrate,
      _fat,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final step = _controller.draft.step;
        final busy = _controller.busy || _preparingPlan;
        final error = _controller.error;
        final totalSteps = OnboardingStep.values.length;
        final theme = Theme.of(context);

        return PopScope(
          canPop: step == OnboardingStep.welcome,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (step != OnboardingStep.welcome) {
              _onBack();
            }
          },
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Your setup'),
            ),
            body: !_controller.loaded && busy
                ? const Center(child: CircularProgressIndicator())
                : !_controller.loaded && error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(error, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              TextButton(
                                onPressed: _initLoad,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    'Step ${step.index + 1} of $totalSteps',
                                    style: theme.textTheme.labelLarge,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ExcludeSemantics(
                                  child: LinearProgressIndicator(
                                    value: (step.index + 1) / totalSteps,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (error != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                              child: Semantics(
                                liveRegion: true,
                                child: Material(
                                  color: theme.colorScheme.errorContainer,
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Text(
                                      error,
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color:
                                            theme.colorScheme.onErrorContainer,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Expanded(
                            child: Form(
                              key: _form,
                              child: SingleChildScrollView(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 24),
                                child: _buildPage(step, busy),
                              ),
                            ),
                          ),
                          SafeArea(
                            top: false,
                            child: GlassSurface(
                              borderRadius: BorderRadius.zero,
                              accentBorder: true,
                              padding:
                                  const EdgeInsets.fromLTRB(16, 10, 16, 14),
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (step == OnboardingStep.welcome)
                                    TextButton(
                                      onPressed: busy ? null : _onSkipSetup,
                                      child: const Text('Skip setup'),
                                    )
                                  else
                                    OutlinedButton(
                                      onPressed: busy ? null : _onBack,
                                      child: const Text('Back'),
                                    ),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (step != OnboardingStep.welcome &&
                                          step != OnboardingStep.review)
                                        TextButton(
                                          onPressed: busy ? null : _onSkipStep,
                                          child: const Text('Skip this step'),
                                        ),
                                      if (step == OnboardingStep.review)
                                        SaluTactileButton(
                                          onPressed: busy ? null : _onFinish,
                                          child: Text(
                                            _preparingPlan
                                                ? 'Preparing plan…'
                                                : _preparePlan &&
                                                        widget.onPreparePlan !=
                                                            null
                                                    ? 'Finish & view plan'
                                                    : 'Finish setup',
                                          ),
                                        )
                                      else
                                        SaluTactileButton(
                                          onPressed: busy ? null : _onNext,
                                          child: const Text('Next'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
          ),
        );
      },
    );
  }
}
