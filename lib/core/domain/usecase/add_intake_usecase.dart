import 'package:opennutritracker/core/data/repository/intake_repository.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/usecase/export_intake_to_health_usecase.dart';

class AddIntakeUsecase {
  final IntakeRepository _intakeRepository;

  /// Copies the intake to Apple Health when the user opted in. Optional so
  /// callers that never export (tests, tools) construct this as before.
  final ExportIntakeToHealthUsecase? _healthExport;

  AddIntakeUsecase(
    this._intakeRepository, {
    ExportIntakeToHealthUsecase? healthExport,
  }) : _healthExport = healthExport;

  Future<void> addIntake(IntakeEntity intakeEntity) async {
    await _intakeRepository.addIntake(intakeEntity);
    await _healthExport?.onIntakeAdded(intakeEntity);
  }
}
