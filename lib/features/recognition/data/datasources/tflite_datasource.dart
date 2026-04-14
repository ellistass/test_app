// data/datasources/tflite_datasource.dart
import 'dart:io';
import '../../domain/entities/detection_entity.dart';
import '../../domain/entities/model_case.dart';

/// Abstract contract for on-device TFLite inference.
/// The repository depends on this, never on the impl directly.
abstract class TfliteDataSource {
  /// Load [model]'s interpreter into memory.
  /// Must be called once before [runInference].
  Future<void> loadModel(ModelCase model);

  /// Run inference on [image] using a previously loaded [model].
  ///
  /// Internally:
  ///   1. Decodes [image] bytes with the `image` package.
  ///   2. Applies STRETCH_RGB255 preprocessing (resize → /255).
  ///   3. Calls interpreter.run() on a background isolate.
  ///   4. Decodes the [1, 36, 8400] YOLOv8 output.
  ///   5. Applies NMS and returns pixel-coordinate [DetectionEntity]s.
  Future<List<DetectionEntity>> runInference({
    required File image,
    required ModelCase model,
  });

  /// Release the interpreter for [model] to free memory.
  Future<void> closeModel(ModelCase model);

  /// Release all loaded interpreters.
  Future<void> closeAll();
}
