// core/error/failure.dart
import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String message;
  const Failure(this.message);

  @override
  List<Object?> get props => [message];

  @override
  String toString() => '$runtimeType: $message';
}

/// Raised when a network / Dio call fails.
class ServerFailure extends Failure {
  const ServerFailure(super.message);
}

/// Raised when local cache read/write fails.
class CacheFailure extends Failure {
  const CacheFailure(super.message);
}

/// Raised when the TFLite model cannot be loaded from assets.
class ModelLoadFailure extends Failure {
  const ModelLoadFailure(super.message);
}

/// Raised when interpreter.run() or post-processing fails.
class InferenceFailure extends Failure {
  const InferenceFailure(super.message);
}

/// Raised when an image cannot be decoded.
class ImageDecodeFailure extends Failure {
  const ImageDecodeFailure(super.message);
}
