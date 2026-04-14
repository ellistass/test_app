// data/datasources/tflite_datasource_impl.dart
//
// Full pipeline:
//   File → decode bytes → img.Image → STRETCH_RGB255 → Float32List →
//   tflite_flutter IsolateInterpreter → Float32List [1,36,8400] → YoloDecoder
//
// The IsolateInterpreter.run() call offloads TFLite execution to a Dart
// background isolate, keeping the UI thread responsive during inference.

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
  // Keep the native interpreter alive (IsolateInterpreter borrows its address).
  final _interpreters = <ModelCase, Interpreter>{};
  // IsolateInterpreter runs inference on a background isolate — non-blocking.
  final _isolateInterpreters = <ModelCase, IsolateInterpreter>{};

  @override
  Future<void> loadModel(ModelCase model) async {
    if (_interpreters.containsKey(model)) return; // already loaded

    final options = InterpreterOptions()..threads = 4;
    final interpreter = await Interpreter.fromAsset(
      model.assetPath,
      options: options,
    );
    interpreter.allocateTensors();

    // Wrap with IsolateInterpreter so interpreter.run() fires on a background
    // isolate and never blocks the UI thread.
    final isolateInterpreter = await IsolateInterpreter.create(
      address: interpreter.address,
    );

    _interpreters[model] = interpreter;
    _isolateInterpreters[model] = isolateInterpreter;
  }

  @override
  Future<List<DetectionEntity>> runInference({
    required File image,
    required ModelCase model,
  }) async {
    final isolateInterpreter = _isolateInterpreters[model];
    if (isolateInterpreter == null) {
      throw StateError(
        'Model ${model.label} not loaded. Call loadModel() first.',
      );
    }

    // ── Step 1: decode image bytes ───────────────────────────────────
    final bytes = await image.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw Exception('Failed to decode image: ${image.path}');
    }

    final origWidth = decoded.width;
    final origHeight = decoded.height;

    // ── Step 2: STRETCH_RGB255 preprocessing ─────────────────────────
    // Resize to 640×640, normalise each channel to [0,1], layout HWC.
    final inputFlat = StretchRgb255Preprocessor.preprocess(decoded);
    final inputTensor = inputFlat.reshape([
      1,
      StretchRgb255Preprocessor.modelHeight,
      StretchRgb255Preprocessor.modelWidth,
      StretchRgb255Preprocessor.channels,
    ]);

    // ── Step 3: prepare output buffer [1, 36, 8400] ──────────────────
    // In tflite_flutter 0.12.x, IsolateInterpreter.run() populates the output
    // via tensor.copyTo(output), which writes into the nested list in-place.
    // We must pre-allocate as a proper nested List<List<List<double>>> so the
    // copyTo duplication works correctly, then flatten to Float32List afterwards.
    final outputNested = List.generate(
      1,
      (_) => List.generate(
        YoloDecoder.numChannels,
        (_) => List<double>.filled(YoloDecoder.numAnchors, 0.0),
      ),
    );

    // ── Step 4: run on background isolate (non-blocking UI) ──────────
    await isolateInterpreter.run(inputTensor, outputNested);

    // ── Step 5: flatten nested output → Float32List for the decoder ──
    // Layout expected by YoloDecoder: raw[ch * numAnchors + anchor]
    final outputFlat = Float32List(
      YoloDecoder.numChannels * YoloDecoder.numAnchors,
    );
    final inner = outputNested[0];
    for (int ch = 0; ch < YoloDecoder.numChannels; ch++) {
      final row = inner[ch];
      final base = ch * YoloDecoder.numAnchors;
      for (int a = 0; a < YoloDecoder.numAnchors; a++) {
        outputFlat[base + a] = row[a];
      }
    }

    // ── Step 6: decode YOLOv8 output → DetectionEntitys ─────────────
    return YoloDecoder.decode(outputFlat, origWidth, origHeight);
  }

  @override
  Future<void> closeModel(ModelCase model) async {
    await _isolateInterpreters.remove(model)?.close();
    _interpreters.remove(model)?.close();
  }

  @override
  Future<void> closeAll() async {
    for (final isolate in _isolateInterpreters.values) {
      await isolate.close();
    }
    for (final interp in _interpreters.values) {
      interp.close();
    }
    _isolateInterpreters.clear();
    _interpreters.clear();
  }
}
