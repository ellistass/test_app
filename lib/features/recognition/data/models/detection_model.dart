// data/models/detection_model.dart
import '../../domain/entities/detection_entity.dart';

class DetectionModel extends DetectionEntity {
  const DetectionModel({
    required super.x1,
    required super.y1,
    required super.x2,
    required super.y2,
    required super.score,
    required super.clsId,
    required super.clsName,
  });

  factory DetectionModel.fromJson(Map<String, dynamic> json) => DetectionModel(
    x1: (json['x1'] as num).toDouble(),
    y1: (json['y1'] as num).toDouble(),
    x2: (json['x2'] as num).toDouble(),
    y2: (json['y2'] as num).toDouble(),
    score: (json['score'] as num).toDouble(),
    clsId: json['cls_id'] as int,
    clsName: json['cls_name'] as String,
  );

  Map<String, dynamic> toJson() => {
    'x1': x1,
    'y1': y1,
    'x2': x2,
    'y2': y2,
    'score': score,
    'cls_id': clsId,
    'cls_name': clsName,
  };
}
