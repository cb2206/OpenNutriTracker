import 'package:logging/logging.dart';
import 'package:opennutritracker/core/data/data_source/health/health_meal.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/data/repository/health_import_repository.dart';
import 'package:opennutritracker/core/data/repository/intake_repository.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';

/// Mirrors the diary into Apple Health when the user has opted in: every
/// logged food becomes a meal there with its energy and macros, and edits and
/// deletions follow.
///
/// HealthKit gives a written meal no id this app can keep, so a meal is found
/// again by the instant it was written at — the intake's own `dateTime`.
/// Several intakes can share that instant (the diary stamps everything logged
/// for a day from one screen with the same value), so the unit of work is the
/// instant, not the intake: [_resync] deletes everything this app wrote at
/// that instant and writes back whatever the diary holds there now. That is
/// idempotent, and it can only ever touch this app's own samples.
///
/// Best effort by design: the diary is the record and Health is a copy, so a
/// health store that refuses or throws costs the copy, never the logging the
/// user just did. Failures are logged, not rethrown.
class ExportIntakeToHealthUsecase {
  static final _log = Logger('ExportIntakeToHealthUsecase');

  final HealthImportRepository _healthRepository;
  final ConfigRepository _configRepository;
  final IntakeRepository _intakeRepository;

  ExportIntakeToHealthUsecase(
    this._healthRepository,
    this._configRepository,
    this._intakeRepository,
  );

  Future<void> onIntakeAdded(IntakeEntity intake) async {
    if (!await _isEnabled()) return;
    await _guard('add', () => _healthRepository.writeMeal(mealOf(intake)));
  }

  Future<void> onIntakeUpdated(IntakeEntity before, IntakeEntity after) async {
    if (!await _isEnabled()) return;
    await _guard('update', () async {
      await _resync(before.dateTime);
      if (after.dateTime != before.dateTime) await _resync(after.dateTime);
    });
  }

  Future<void> onIntakeDeleted(IntakeEntity intake) async {
    if (!await _isEnabled()) return;
    await _guard('delete', () => _resync(intake.dateTime));
  }

  /// How far back switching the export on reaches, so the days just before
  /// it are not missing from Health.
  static const backfillDays = 7;

  /// Copies the last [backfillDays] days of the diary to Health. Safe to run
  /// again: every instant is resynced, not appended to.
  Future<void> backfill({DateTime? now}) async {
    if (!await _isEnabled()) return;
    final cutoff = (now ?? DateTime.now()).subtract(
      const Duration(days: backfillDays),
    );
    await _guard('backfill', () async {
      final instants = (await _intakeRepository.getAllIntakesDBO())
          .map((dbo) => dbo.dateTime)
          .where((at) => !at.isBefore(cutoff))
          .toSet();
      for (final at in instants) {
        await _resync(at);
      }
    });
  }

  Future<bool> _isEnabled() async {
    if (!_healthRepository.supportsNutritionExport) return false;
    try {
      final config = await _configRepository.getConfig();
      return config.healthNutritionExportEnabled;
    } catch (error, stackTrace) {
      _log.warning('Could not read the export setting', error, stackTrace);
      return false;
    }
  }

  /// Makes Health hold exactly the diary's intakes at [at].
  Future<void> _resync(DateTime at) async {
    await _healthRepository.deleteMealsAt(at);
    final intakes = (await _intakeRepository.getAllIntakesDBO())
        .where((dbo) => dbo.dateTime == at)
        .map(IntakeEntity.fromIntakeDBO);
    for (final intake in intakes) {
      await _healthRepository.writeMeal(mealOf(intake));
    }
  }

  Future<void> _guard(String what, Future<void> Function() body) async {
    try {
      await body();
    } catch (error, stackTrace) {
      _log.warning(
        'Apple Health meal export ($what) failed',
        error,
        stackTrace,
      );
    }
  }

  /// The meal Health is given for [intake]: totals for the amount eaten.
  static HealthMeal mealOf(IntakeEntity intake) => HealthMeal(
    at: intake.dateTime,
    slot: switch (intake.type) {
      IntakeTypeEntity.breakfast => HealthMealSlot.breakfast,
      IntakeTypeEntity.lunch => HealthMealSlot.lunch,
      IntakeTypeEntity.dinner => HealthMealSlot.dinner,
      IntakeTypeEntity.snack => HealthMealSlot.snack,
    },
    name: intake.meal.name,
    kcal: intake.totalKcal,
    carbsGram: intake.totalCarbsGram,
    proteinGram: intake.totalProteinsGram,
    fatGram: intake.totalFatsGram,
  );
}
