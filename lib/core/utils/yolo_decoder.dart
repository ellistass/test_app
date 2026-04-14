// core/utils/yolo_decoder.dart
//
// Dart port of YoloPostKt (Android) for the YOLOv8 output format used by
// FBH_int8, PCH_int8, PDB_int8.
//
// Output tensor shape: [1, 36, 8400]
//   • rows 0–3   : cx, cy, w, h  — normalised [0,1] relative to model input
//   • rows 4–35  : class probs   — already sigmoid-activated by the model
//   8400 = 80×80 + 40×40 + 20×20  (three detection scales)

import 'dart:math' as math;
import 'dart:typed_data';

import '../../../features/recognition/domain/entities/detection_entity.dart';

class YoloDecoder {
  const YoloDecoder._();

  // Mirrors the app's YoloPostKt constants
  static const double confThreshold = 0.25;
  static const double iouThreshold = 0.65;

  static const int numClasses = 32;
  static const int numAnchors = 8400;
  static const int numChannels = 36; // 4 box + 32 cls

  /// Decode a raw output buffer shaped [1, 36, 8400] into [DetectionEntity]s.
  ///
  /// [rawOutput]  — flat Float32List from interpreter.run().
  /// [origWidth]  — original image width  (to scale boxes back).
  /// [origHeight] — original image height.
  static List<DetectionEntity> decode(
    Float32List rawOutput,
    int origWidth,
    int origHeight, {
    double confThr = confThreshold,
  }) {
    // raw[ch][anchor] where ch in [0..35], anchor in [0..8399]
    // Flat layout: anchor changes fastest → raw[ch * 8400 + anchor]
    final candidates = <_Candidate>[];

    for (int anchor = 0; anchor < numAnchors; anchor++) {
      // Find best class score in rows 4–35
      double bestScore = 0.0;
      int bestCls = 0;
      for (int c = 0; c < numClasses; c++) {
        final s = rawOutput[(4 + c) * numAnchors + anchor];
        if (s > bestScore) {
          bestScore = s;
          bestCls = c;
        }
      }

      if (bestScore < confThr) continue;

      // Box is normalised (cx, cy, w, h) ∈ [0, 1]
      final cx = rawOutput[0 * numAnchors + anchor];
      final cy = rawOutput[1 * numAnchors + anchor];
      final w = rawOutput[2 * numAnchors + anchor];
      final h = rawOutput[3 * numAnchors + anchor];

      // Convert to pixel coordinates in the original image
      final x1 = ((cx - w / 2) * origWidth).clamp(0.0, origWidth.toDouble());
      final y1 = ((cy - h / 2) * origHeight).clamp(0.0, origHeight.toDouble());
      final x2 = ((cx + w / 2) * origWidth).clamp(0.0, origWidth.toDouble());
      final y2 = ((cy + h / 2) * origHeight).clamp(0.0, origHeight.toDouble());

      if (x2 <= x1 || y2 <= y1) continue;

      candidates.add(
        _Candidate(
          x1: x1,
          y1: y1,
          x2: x2,
          y2: y2,
          score: bestScore,
          clsId: bestCls,
        ),
      );
    }

    return _nms(candidates, iouThreshold)
        .map(
          (c) => DetectionEntity(
            x1: c.x1,
            y1: c.y1,
            x2: c.x2,
            y2: c.y2,
            score: c.score,
            clsId: c.clsId,
            clsName: universalClasses[c.clsId] ?? 'id_${c.clsId}',
          ),
        )
        .toList();
  }

  // ── Greedy NMS (mirrors YoloPostKt.nms) ─────────────────────────────

  static List<_Candidate> _nms(List<_Candidate> dets, double iouThr) {
    dets.sort((a, b) => b.score.compareTo(a.score));
    final suppressed = List<bool>.filled(dets.length, false);
    final kept = <_Candidate>[];

    for (int i = 0; i < dets.length; i++) {
      if (suppressed[i]) continue;
      kept.add(dets[i]);
      for (int j = i + 1; j < dets.length; j++) {
        if (!suppressed[j] && _iou(dets[i], dets[j]) > iouThr) {
          suppressed[j] = true;
        }
      }
    }
    return kept;
  }

  static double _iou(_Candidate a, _Candidate b) {
    final ix1 = math.max(a.x1, b.x1);
    final iy1 = math.max(a.y1, b.y1);
    final ix2 = math.min(a.x2, b.x2);
    final iy2 = math.min(a.y2, b.y2);

    final interW = math.max(0.0, ix2 - ix1);
    final interH = math.max(0.0, iy2 - iy1);
    final inter = interW * interH;

    final aArea = (a.x2 - a.x1) * (a.y2 - a.y1);
    final bArea = (b.x2 - b.x1) * (b.y2 - b.y1);

    return inter / (aArea + bArea - inter + 1e-6);
  }
}

class _Candidate {
  final double x1, y1, x2, y2, score;
  final int clsId;
  const _Candidate({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.score,
    required this.clsId,
  });
}
