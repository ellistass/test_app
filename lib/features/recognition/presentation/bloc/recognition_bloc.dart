// presentation/bloc/recognition_bloc.dart
//
// Handles the full inference lifecycle:
//   PickImageEvent  → opens image picker / camera
//   RunInferenceEvent → runs all three models on the selected image
//   ClearResultsEvent → resets state
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failure.dart';
import '../../domain/entities/detection_entity.dart';
import '../../domain/entities/model_case.dart';
import '../../domain/use_cases/run_inference_use_case.dart';

// ── Status ───────────────────────────────────────────────────────────────────

enum RecognitionStatus {
  initial,
  loadingImage,
  inferring,
  success,
  failure;

  bool get isInitial => this == RecognitionStatus.initial;
  bool get isLoadingImage => this == RecognitionStatus.loadingImage;
  bool get isInferring => this == RecognitionStatus.inferring;
  bool get isSuccess => this == RecognitionStatus.success;
  bool get isFailure => this == RecognitionStatus.failure;
}

// ── Events ───────────────────────────────────────────────────────────────────

abstract class RecognitionEvent extends Equatable {
  const RecognitionEvent();
  @override
  List<Object?> get props => [];
}

/// Trigger image selection (gallery or camera).
class PickImageEvent extends RecognitionEvent {
  final bool fromCamera;
  const PickImageEvent({this.fromCamera = false});
  @override
  List<Object?> get props => [fromCamera];
}

/// Run inference on [image] using all active models.
class RunInferenceEvent extends RecognitionEvent {
  final File image;

  /// Which models to run. Defaults to all three.
  final List<ModelCase> models;
  const RunInferenceEvent({
    required this.image,
    this.models = ModelCase.values,
  });
  @override
  List<Object?> get props => [image.path, models];
}

/// Reset to initial state.
class ClearResultsEvent extends RecognitionEvent {
  const ClearResultsEvent();
}

// ── State ────────────────────────────────────────────────────────────────────

/// Results keyed by model so the UI can show per-model breakdowns.
typedef ModelResults = Map<ModelCase, List<DetectionEntity>>;

class RecognitionState extends Equatable {
  final RecognitionStatus status;
  final File? selectedImage;

  /// Detections per model — populated after a successful inference run.
  final ModelResults results;
  final Failure? failure;

  const RecognitionState({
    required this.status,
    this.selectedImage,
    this.results = const {},
    this.failure,
  });

  factory RecognitionState.initial() =>
      const RecognitionState(status: RecognitionStatus.initial);

  /// Flat list of all detections across every model (union, deduplicated by
  /// class name — highest score wins).
  List<DetectionEntity> get allDetections {
    final byClass = <String, DetectionEntity>{};
    for (final dets in results.values) {
      for (final d in dets) {
        final existing = byClass[d.clsName];
        if (existing == null || d.score > existing.score) {
          byClass[d.clsName] = d;
        }
      }
    }
    return byClass.values.toList()..sort((a, b) => b.score.compareTo(a.score));
  }

  RecognitionState copyWith({
    RecognitionStatus? status,
    File? selectedImage,
    ModelResults? results,
    Failure? failure,
  }) {
    return RecognitionState(
      status: status ?? this.status,
      selectedImage: selectedImage ?? this.selectedImage,
      results: results ?? this.results,
      failure: failure,
    );
  }

  @override
  List<Object?> get props => [status, selectedImage?.path, results, failure];
}

// ── Bloc ─────────────────────────────────────────────────────────────────────

class RecognitionBloc extends Bloc<RecognitionEvent, RecognitionState> {
  final RunInferenceUseCase _runInference;

  RecognitionBloc(this._runInference) : super(RecognitionState.initial()) {
    on<PickImageEvent>(_onPickImage);
    on<RunInferenceEvent>(_onRunInference);
    on<ClearResultsEvent>(_onClearResults);
  }

  // Image picking is handled externally (image_picker in the page) and the
  // resulting File is passed via RunInferenceEvent, so PickImageEvent just
  // signals "loading" while the page awaits the picker.
  Future<void> _onPickImage(
    PickImageEvent event,
    Emitter<RecognitionState> emit,
  ) async {
    emit(state.copyWith(status: RecognitionStatus.loadingImage));
  }

  Future<void> _onRunInference(
    RunInferenceEvent event,
    Emitter<RecognitionState> emit,
  ) async {
    emit(
      state.copyWith(
        status: RecognitionStatus.inferring,
        selectedImage: event.image,
        results: {},
      ),
    );

    final accumulated = <ModelCase, List<DetectionEntity>>{};

    for (final model in event.models) {
      final result = await _runInference(image: event.image, model: model);
      result.fold(
        (failure) {
          // Partial failure: record empty list for this model but keep going.
          accumulated[model] = [];
        },
        (detections) {
          accumulated[model] = detections;
        },
      );
    }

    // Check if every model returned a failure (no detections anywhere)
    final anySuccess = accumulated.values.any((d) => d.isNotEmpty);
    emit(
      state.copyWith(
        status: RecognitionStatus.success,
        results: accumulated,
        failure: anySuccess
            ? null
            : const InferenceFailure('No detections found across all models.'),
      ),
    );
  }

  void _onClearResults(
    ClearResultsEvent event,
    Emitter<RecognitionState> emit,
  ) {
    emit(RecognitionState.initial());
  }
}
