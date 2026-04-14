// data/repositories/recognition_repository_impl.dart
import 'dart:io';

import 'package:dartz/dartz.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/detection_entity.dart';
import '../../domain/entities/model_case.dart';
import '../../domain/repositories/recognition_repository.dart';
import '../datasources/tflite_datasource.dart';

class RecognitionRepositoryImpl implements RecognitionRepository {
  final TfliteDataSource _dataSource;

  const RecognitionRepositoryImpl(this._dataSource);

  @override
  Future<Either<Failure, List<DetectionEntity>>> runInference({
    required File image,
    required ModelCase model,
  }) async {
    try {
      // Ensure model is loaded before running inference
      await _dataSource.loadModel(model);
      final detections = await _dataSource.runInference(
        image: image,
        model: model,
      );
      return Right(detections);
    } on StateError catch (e) {
      return Left(InferenceFailure(e.message));
    } catch (e) {
      return Left(InferenceFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> loadModel(ModelCase model) async {
    try {
      await _dataSource.loadModel(model);
      return const Right(null);
    } catch (e) {
      return Left(ModelLoadFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> closeModel(ModelCase model) async {
    try {
      await _dataSource.closeModel(model);
      return const Right(null);
    } catch (e) {
      return Left(InferenceFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> closeAll() async {
    try {
      await _dataSource.closeAll();
      return const Right(null);
    } catch (e) {
      return Left(InferenceFailure(e.toString()));
    }
  }
}
