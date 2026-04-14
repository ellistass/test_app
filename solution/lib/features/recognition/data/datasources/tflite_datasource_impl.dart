// data/datasources/tflite_datasource_impl.dart
//
// Full pipeline:
//   File → decode bytes → img.Image → STRETCH_RGB255 → Float32List →
//   tflite_flutter interpreter → Float32List [1,36,8400] → YoloDecoder → detections

import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../../../core/utils/stretch_rgb255_preprocessor.dart';
import '../../../../core/utils/yolo_decoder.dart';
import '../../domain/entities/detection_entity.dart';
import '../../domain/entities/model_case.dart';
import 'tflite_datasource.dart';

class TfliteDataSourceImpl implements TfliteDataSource {
  // One interpreter per model — loaded lazily, kept alive between calls.
  final _interpreters = <ModelCase, Interpreter>{};

  @override
  Future<void> loadModel(ModelCase model) async {
    if (_interpreters.containsKey(model)) return; // already loaded

    final options = InterpreterOptions()..threads = 4;
    final interpreter = await Interpreter.fromAsset(
      model.assetPath,
      options: options,
    );
    interpreter.allocateTensors();
    _interpreters[model] = interpreter;
  }

  @override
  Future<List<DetectionEntity>> runInference({
    required File image,
    required ModelCase model,
  }) async {
    final interpreter = _interpreters[model];
    if (interpreter == null) {
      throw StateError('Model ${model.label} not loaded. Call loadModel() first.');
    }

    // ── Step 1: decode image bytes ───────────────────────────────────
    final bytes = await image.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) throw Exception('Failed to decode image: ${image.path}');

    final origWidth  = decoded.width;
    final origHeight = decoded.height;

    // ── Step 2: STRETCH_RGB255 preprocessing ─────────────────────────
    // Resize to 640×640, normalise each channel to [0,1], layout HWC.
    final inputFlat = StretchRgb255Preprocessor.preprocess(decoded);

    // Reshape to [1, 640, 640, 3] as a nested List (tflite_flutter expects this)
    final inputTensor = inputFlat.reshape([
      1,
      StretchRgb255Preprocessor.modelHeight,
      StretchRgb255Preprocessor.modelWidth,
      StretchRgb255Preprocessor.channels,
    ]);

    // ── Step 3: prepare output buffer [1, 36, 8400] ──────────────────
    final outputFlat = Float32List(
      1 * YoloDecoder.numChannels * YoloDecoder.numAnchors,
    );
    final outputTensor = outputFlat.reshape([
      1,
      YoloDecoder.numChannels,
      YoloDecoder.numAnchors,
    ]);

    // ── Step 4: run ───────────────────────────────────────────────────
    interpreter.run(inputTensor, outputTensor);

    // ── Step 5: decode YOLOv8 output → DetectionEntitys ─────────────
    return YoloDecoder.decode(outputFlat, origWidth, origHeight);
  }

  @override
  Future<void> closeModel(ModelCase model) async {
    _interpreters.remove(model)?.close();
  }

  @override
  Future<void> closeAll() async {
    for (final interp in _interpreters.values) {
      interp.close();
    }
    _interpreters.clear();
  }
}
