import 'package:opennutritracker/core/data/repository/intake_repository.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/usecase/export_intake_to_health_usecase.dart';

class DeleteIntakeUsecase {
  final IntakeRepository _intakeRepository;

  /// Removes the intake from Apple Health when the user opted in. Optional so
  /// callers that never export (tests, tools) construct this as before.
  final ExportIntakeToHealthUsecase? _healthExport;

  DeleteIntakeUsecase(
    this._intakeRepository, {
    ExportIntakeToHealthUsecase? healthExport,
  }) : _healthExport = healthExport;

  Future<void> deleteIntake(IntakeEntity intakeEntity) async {
    await _intakeRepository.deleteIntake(intakeEntity);
    await _healthExport?.onIntakeDeleted(intakeEntity);
  }
}
