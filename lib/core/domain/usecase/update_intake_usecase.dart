import 'package:opennutritracker/core/data/repository/intake_repository.dart';
import 'package:opennutritracker/core/domain/entity/intake_entity.dart';
import 'package:opennutritracker/core/domain/usecase/export_intake_to_health_usecase.dart';

class UpdateIntakeUsecase {
  final IntakeRepository _intakeRepository;

  /// Copies the change to Apple Health when the user opted in. Optional so
  /// callers that never export (tests, tools) construct this as before.
  final ExportIntakeToHealthUsecase? _healthExport;

  UpdateIntakeUsecase(
    this._intakeRepository, {
    ExportIntakeToHealthUsecase? healthExport,
  }) : _healthExport = healthExport;

  Future<IntakeEntity?> updateIntake(
    String intakeId,
    Map<String, dynamic> intakeFields,
  ) async {
    final export = _healthExport;
    // The export finds what it wrote by the intake's old time, so read it
    // before the update can change it. Skipped entirely when not exporting.
    final before = export == null
        ? null
        : await _intakeRepository.getIntakeById(intakeId);
    final after = await _intakeRepository.updateIntake(intakeId, intakeFields);
    if (export != null && before != null && after != null) {
      await export.onIntakeUpdated(before, after);
    }
    return after;
  }
}
