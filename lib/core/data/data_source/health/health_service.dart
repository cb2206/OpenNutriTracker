import 'package:opennutritracker/core/data/data_source/health/external_workout.dart';
import 'package:opennutritracker/core/data/data_source/health/health_meal.dart';

/// The app's whole surface onto the platform health store — Health Connect
/// on Android, Apple Health on iOS.
///
/// Everything the `health` plugin can throw at us stops here: the plugin is
/// only ever touched by [HealthService] implementations, so the import
/// pipeline, its use case and its tests never load a method channel.
abstract class HealthService {
  /// Whether this device can serve health data at all — right platform, and
  /// on Android a Health Connect install that is actually usable.
  Future<bool> isAvailable();

  /// Asks the user for read access to workouts and body fat percentage.
  /// Returns whether the request came back granted.
  Future<bool> requestPermissions();

  /// Workout records overlapping `[from, to]`, oldest-first ordering not
  /// guaranteed. Throws if the platform refuses the read (revoked
  /// permission, Health Connect uninstalled) — callers decide whether that
  /// is a background hiccup to log or a failure to show the user.
  Future<List<ExternalWorkout>> readWorkouts({
    required DateTime from,
    required DateTime to,
  });

  /// Most recent body fat percentage on record, as a percentage in 0..100.
  /// Null when nothing is recorded or the read was not permitted — the
  /// suggestion calculator treats that as "fall back to BMI".
  Future<double?> readLatestBodyFatPercent();

  /// Whether this platform's store takes meals from the app at all. Only
  /// HealthKit does: Health Connect is never asked for write access.
  bool get supportsNutritionExport;

  /// Asks the user for write access to dietary energy and macros. Returns
  /// whether the request came back granted.
  Future<bool> requestNutritionWritePermissions();

  /// Writes one meal. Throws if the platform refuses the write.
  Future<void> writeMeal(HealthMeal meal);

  /// Deletes every meal this app wrote that starts exactly at [at]. Meals
  /// written by other apps are never touched — the store only lets an app
  /// delete its own samples.
  Future<void> deleteMealsAt(DateTime at);
}
