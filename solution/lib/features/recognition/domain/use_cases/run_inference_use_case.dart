// domain/use_cases/run_inference_use_case.dart
import 'dart:io';
import 'package:dartz/dartz.dart';

import '../../../../core/error/failure.dart';
import '../entities/detection_entity.dart';
import '../entities/model_case.dart';
import '../repositories/recognition_repository.dart';

class RunInferenceUseCase {
  final RecognitionRepository _repository;
  const RunInferenceUseCase(this._repository);

  Future<Either<Failure, List<DetectionEntity>>> call({
    required File image,
    required ModelCase model,
  }) =>
      _repository.runInference(image: image, model: model);
}
