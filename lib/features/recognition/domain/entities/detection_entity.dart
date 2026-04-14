// domain/entities/detection_entity.dart
import 'package:equatable/equatable.dart';

/// Maps to the 32 product classes the models know about.
const Map<int, String> universalClasses = {
  0: 'boska',
  1: 'cannon-extra',
  2: 'cannon-pm',
  3: 'colza',
  4: 'corhinza',
  5: 'cypron',
  6: 'dds',
  7: 'delta-herbal-60g',
  8: 'delta-mixed-variants-20g',
  9: 'delta-plus-60g',
  10: 'delta-regular-60g',
  11: 'delta-summer-cool-60g',
  12: 'devon-dynasty-lotion',
  13: 'devon-dynasty-mixed-variants-20g',
  14: 'fbh',
  15: 'gardia-mosquito-repellant-cream',
  16: 'ginmil-moccacino',
  17: 'ginmil-original',
  18: 'hana-coconut-hair-cream',
  19: 'herbasip',
  20: 'komix',
  21: 'laris',
  22: 'mintacid',
  23: 'mixagrip',
  24: 'mixanal',
  25: 'passion-classic',
  26: 'passion-mango',
  27: 'pch',
  28: 'pdb',
  29: 'procold',
  30: 'sudrex',
  31: 'zaiki',
};

class DetectionEntity extends Equatable {
  /// Bounding box in original image pixel coordinates.
  final double x1;
  final double y1;
  final double x2;
  final double y2;

  /// Confidence score in (0, 1).
  final double score;

  /// Index into [universalClasses].
  final int clsId;

  /// Human-readable product name.
  final String clsName;

  const DetectionEntity({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.score,
    required this.clsId,
    required this.clsName,
  });

  // ── Helper getters ───────────────────────────────────────────────────
  double get width => x2 - x1;
  double get height => y2 - y1;
  double get area => width * height;
  String get scoreLabel => '${(score * 100).toStringAsFixed(1)}%';

  /// Normalised rect — useful for drawing overlays on any-size widget.
  (double, double, double, double) normRect(double imgW, double imgH) =>
      (x1 / imgW, y1 / imgH, x2 / imgW, y2 / imgH);

  DetectionEntity copyWith({
    double? x1,
    double? y1,
    double? x2,
    double? y2,
    double? score,
    int? clsId,
    String? clsName,
  }) => DetectionEntity(
    x1: x1 ?? this.x1,
    y1: y1 ?? this.y1,
    x2: x2 ?? this.x2,
    y2: y2 ?? this.y2,
    score: score ?? this.score,
    clsId: clsId ?? this.clsId,
    clsName: clsName ?? this.clsName,
  );

  @override
  List<Object?> get props => [x1, y1, x2, y2, score, clsId, clsName];
}
