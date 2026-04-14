// domain/repositories/recognition_repository.dart
import 'dart:io';
import 'package:dartz/dartz.dart';

import '../../../../core/error/failure.dart';
import '../entities/detection_entity.dart';
import '../entities/model_case.dart';

abstract class RecognitionRepository {
  /// Run [model] on [image].
  /// Returns detections in original-image pixel coordinates,
  /// or a [Failure] on any error.
  Future<Either<Failure, List<DetectionEntity>>> runInference({
    required File image,
    required ModelCase model,
  });

  /// Pre-load the TFLite interpreter for [model] to avoid cold-start latency.
  Future<Either<Failure, void>> loadModel(ModelCase model);

  /// Release the interpreter for [model] to free memory.
  Future<Either<Failure, void>> closeModel(ModelCase model);

  /// Release all loaded interpreters.
  Future<Either<Failure, void>> closeAll();
}
