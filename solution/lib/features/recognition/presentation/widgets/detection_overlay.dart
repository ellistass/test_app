// presentation/widgets/detection_overlay.dart
//
// CustomPainter that draws bounding boxes + labels over the original image.
// DetectionOverlay is sized to match the displayed image (LayoutBuilder or
// AspectRatio), and it scales DetectionEntity pixel-coordinates (which are in
// original-image space) to the display size.
import 'package:flutter/material.dart';

import '../../domain/entities/detection_entity.dart';

class DetectionOverlay extends StatelessWidget {
  final List<DetectionEntity> detections;
  /// Original image dimensions — used to scale boxes to display size.
  final double imageWidth;
  final double imageHeight;

  const DetectionOverlay({
    super.key,
    required this.detections,
    required this.imageWidth,
    required this.imageHeight,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaleX = constraints.maxWidth  / imageWidth;
        final scaleY = constraints.maxHeight / imageHeight;
        return CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: _BoxPainter(
            detections: detections,
            scaleX: scaleX,
            scaleY: scaleY,
          ),
        );
      },
    );
  }
}

class _BoxPainter extends CustomPainter {
  final List<DetectionEntity> detections;
  final double scaleX;
  final double scaleY;

  static const _colors = [
    Color(0xFFE53935), // red
    Color(0xFF1E88E5), // blue
    Color(0xFF43A047), // green
    Color(0xFFFB8C00), // orange
    Color(0xFF8E24AA), // purple
    Color(0xFF00ACC1), // cyan
    Color(0xFFFFB300), // amber
    Color(0xFF6D4C41), // brown
  ];

  _BoxPainter({
    required this.detections,
    required this.scaleX,
    required this.scaleY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < detections.length; i++) {
      final det = detections[i];
      final color = _colors[i % _colors.length];
      _drawBox(canvas, det, color);
    }
  }

  void _drawBox(Canvas canvas, DetectionEntity det, Color color) {
    final rect = Rect.fromLTRB(
      det.x1 * scaleX,
      det.y1 * scaleY,
      det.x2 * scaleX,
      det.y2 * scaleY,
    );

    // Box stroke
    canvas.drawRect(
      rect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Label background
    final label = '${det.clsName} ${det.scoreLabel}';
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    const padding = 3.0;
    final bgRect = Rect.fromLTWH(
      rect.left,
      rect.top - tp.height - padding * 2,
      tp.width + padding * 2,
      tp.height + padding * 2,
    );
    canvas.drawRect(bgRect, Paint()..color = color);
    tp.paint(canvas, Offset(rect.left + padding, bgRect.top + padding));
  }

  @override
  bool shouldRepaint(_BoxPainter old) =>
      old.detections != detections ||
      old.scaleX != scaleX ||
      old.scaleY != scaleY;
}

// ── Chip list widget ──────────────────────────────────────────────────────────

/// Shows detected class names as colour-coded chips below the image.
class DetectionChipList extends StatelessWidget {
  final List<DetectionEntity> detections;

  const DetectionChipList({super.key, required this.detections});

  @override
  Widget build(BuildContext context) {
    if (detections.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'No detections found.',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: detections.map((d) {
        return Chip(
          label: Text(
            '${d.clsName}  ${d.scoreLabel}',
            style: const TextStyle(fontSize: 12),
          ),
          backgroundColor: Colors.blueGrey.shade100,
        );
      }).toList(),
    );
  }
}
