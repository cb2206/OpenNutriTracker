import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/data/data_source/health/health_meal.dart';
import 'package:opennutritracker/core/data/dbo/intake_dbo.dart';
import 'package:opennutritracker/core/data/repository/config_repository.dart';
import 'package:opennutritracker/core/data/repository/health_import_repository.dart';
import 'package:opennutritracker/core/data/repository/intake_repository.dart';
import 'package:opennutritracker/core/domain/entity/app_theme_entity.dart';
import 'package:opennutritracker/core/domain/entity/config_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/domain/usecase/export_intake_to_health_usecase.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_entity.dart';
import 'package:opennutritracker/features/add_meal/domain/entity/meal_nutriments_entity.dart';

/// Records what the export asked of the health store, in order.
class _FakeHealthRepository extends Fake implements HealthImportRepository {
  _FakeHealthRepository({this.supported = true, this.failWrites = false});

  final bool supported;
  final bool failWrites;
  final calls = <String>[];
  final written = <HealthMeal>[];

  @override
  bool get supportsNutritionExport => supported;

  @override
  Future<void> writeMeal(HealthMeal meal) async {
    if (failWrites) throw StateError('refused');
    calls.add('write ${meal.at.toIso8601String()} ${meal.name}');
    written.add(meal);
  }

  @override
  Future<void> deleteMealsAt(DateTime at) async {
    calls.add('delete ${at.toIso8601String()}');
  }
}

class _FakeConfigRepository extends Fake implements ConfigRepository {
  _FakeConfigRepository({required this.enabled});

  final bool enabled;

  @override
  Future<ConfigEntity> getConfig() async => ConfigEntity(
    true,
    true,
    false,
    AppThemeEntity.system,
    healthNutritionExportEnabled: enabled,
  );
}

class _FakeIntakeRepository extends Fake implements IntakeRepository {
  final intakes = <IntakeEntity>[];

  @override
  Future<List<IntakeDBO>> getAllIntakesDBO() async =>
      intakes.map(IntakeDBO.fromIntakeEntity).toList();
}

IntakeEntity _intake(
  String id,
  DateTime at, {
  String name = 'Oats',
  double amount = 50,
  IntakeTypeEntity type = IntakeTypeEntity.breakfast,
}) => IntakeEntity(
  id: id,
  unit: 'g',
  amount: amount,
  type: type,
  dateTime: at,
  meal: MealEntity(
    code: id,
    name: name,
    url: null,
    mealQuantity: null,
    mealUnit: 'g',
    servingQuantity: null,
    servingUnit: null,
    servingSize: null,
    nutriments: const MealNutrimentsEntity(
      energyKcal100: 380,
      carbohydrates100: 60,
      fat100: 7,
      proteins100: 13,
      sugars100: null,
      saturatedFat100: null,
      fiber100: null,
    ),
    source: MealSourceEntity.custom,
  ),
);

void main() {
  final at = DateTime(2026, 12, 9, 8, 30);
  final later = DateTime(2026, 12, 9, 12, 15);

  late _FakeHealthRepository health;
  late _FakeIntakeRepository intakes;

  ExportIntakeToHealthUsecase usecase({bool enabled = true}) =>
      ExportIntakeToHealthUsecase(
        health,
        _FakeConfigRepository(enabled: enabled),
        intakes,
      );

  setUp(() {
    health = _FakeHealthRepository();
    intakes = _FakeIntakeRepository();
  });

  test('an added intake is written with totals for the amount eaten', () async {
    final oats = _intake('a', at);
    await usecase().onIntakeAdded(oats);

    expect(health.written, hasLength(1));
    final meal = health.written.single;
    expect(meal.at, at);
    expect(meal.slot, HealthMealSlot.breakfast);
    expect(meal.name, 'Oats');
    expect(meal.kcal, closeTo(190, 0.001));
    expect(meal.carbsGram, closeTo(30, 0.001));
    expect(meal.proteinGram, closeTo(6.5, 0.001));
    expect(meal.fatGram, closeTo(3.5, 0.001));
  });

  test('nothing is written while the export is off', () async {
    await usecase(enabled: false).onIntakeAdded(_intake('a', at));
    expect(health.calls, isEmpty);
  });

  test('nothing is written where the store takes no meals', () async {
    health = _FakeHealthRepository(supported: false);
    await usecase().onIntakeAdded(_intake('a', at));
    expect(health.calls, isEmpty);
  });

  test('a deletion rewrites the intakes that share its instant', () async {
    final oats = _intake('a', at);
    final milk = _intake('b', at, name: 'Milk');
    intakes.intakes.add(milk); // oats is already gone from the diary

    await usecase().onIntakeDeleted(oats);

    expect(health.calls, [
      'delete ${at.toIso8601String()}',
      'write ${at.toIso8601String()} Milk',
    ]);
  });

  test('moving an intake resyncs both its old and its new instant', () async {
    final before = _intake('a', at);
    final after = _intake('a', later);
    intakes.intakes.add(after);

    await usecase().onIntakeUpdated(before, after);

    expect(health.calls, [
      'delete ${at.toIso8601String()}',
      'delete ${later.toIso8601String()}',
      'write ${later.toIso8601String()} Oats',
    ]);
  });

  test('a refusing store never fails the diary write', () async {
    health = _FakeHealthRepository(failWrites: true);
    await expectLater(usecase().onIntakeAdded(_intake('a', at)), completes);
  });

  test(
    'backfill resyncs each recent instant once and skips old ones',
    () async {
      final now = DateTime(2026, 12, 9, 20);
      intakes.intakes.addAll([
        _intake('a', at),
        _intake('b', at, name: 'Milk'),
        _intake('c', DateTime(2026, 11, 20, 9)),
      ]);

      await usecase().backfill(now: now);

      expect(health.calls.where((c) => c.startsWith('delete')), [
        'delete ${at.toIso8601String()}',
      ]);
      expect(health.written.map((m) => m.name), ['Oats', 'Milk']);
    },
  );
}
