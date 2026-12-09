/// Which meal of the day a [HealthMeal] belongs to — the app's own slots,
/// kept free of the `health` plugin so callers and tests never import it.
enum HealthMealSlot { breakfast, lunch, dinner, snack }

/// One logged food, as written to the platform health store: its energy and
/// macros for the amount eaten, at the moment it was logged for.
class HealthMeal {
  /// When the food counts as eaten. Also the key the export uses to find what
  /// it wrote before — see `ExportIntakeToHealthUsecase`.
  final DateTime at;
  final HealthMealSlot slot;

  /// Shown as the food's name in Health. Null leaves it unnamed.
  final String? name;
  final double kcal;
  final double carbsGram;
  final double proteinGram;
  final double fatGram;

  const HealthMeal({
    required this.at,
    required this.slot,
    required this.kcal,
    required this.carbsGram,
    required this.proteinGram,
    required this.fatGram,
    this.name,
  });
}
