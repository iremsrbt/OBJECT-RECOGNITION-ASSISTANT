//

import 'package:flutter/material.dart';
import 'package:akil_yolo/models/yolo_result.dart';

/// A widget that displays detection overlays on top of the camera view.
class YOLOOverlay extends StatelessWidget {
  final List<YOLOResult> detections;
  final bool showConfidence;
  final bool showClassName;
  final YOLOOverlayTheme theme;
  final void Function(YOLOResult detection)? onDetectionTap;
  final Map<String, String>? labelMap;

  const YOLOOverlay({
    super.key,
    required this.detections,
    this.showConfidence = true,
    this.showClassName = true,
    this.theme = const YOLOOverlayTheme(),
    this.onDetectionTap,
    this.labelMap,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: YOLODetectionPainter(
        detections: detections,
        showConfidence: showConfidence,
        showClassName: showClassName,
        theme: theme,
        labelMap: labelMap,
      ),
      child: GestureDetector(
        onTapDown: (details) => _handleTap(details, context),
        child: Container(),
      ),
    );
  }

  void _handleTap(TapDownDetails details, BuildContext context) {
    if (onDetectionTap == null) return;

    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final localPosition = renderBox.globalToLocal(details.globalPosition);

    for (final detection in detections) {
      if (_isPointInBoundingBox(localPosition, detection)) {
        onDetectionTap!(detection);
        break;
      }
    }
  }

  bool _isPointInBoundingBox(Offset point, YOLOResult detection) {
    return point.dx >= detection.boundingBox.left &&
        point.dx <= detection.boundingBox.right &&
        point.dy >= detection.boundingBox.top &&
        point.dy <= detection.boundingBox.bottom;
  }
}

/// Custom painter for drawing detection overlays.
class YOLODetectionPainter extends CustomPainter {
  final List<YOLOResult> detections;
  final bool showConfidence;
  final bool showClassName;
  final YOLOOverlayTheme theme;
  final Map<String, String>? labelMap;

  YOLODetectionPainter({
    required this.detections,
    required this.showConfidence,
    required this.showClassName,
    required this.theme,
    this.labelMap,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final detection in detections) {
      _drawBoundingBox(canvas, detection);
      if (showClassName || showConfidence) {
        _drawLabel(canvas, detection);
      }
    }
  }

  void _drawBoundingBox(Canvas canvas, YOLOResult detection) {
    // Premium Design: Rounded Corners & Sci-Fi Color
    final paint = Paint()
      ..color = theme.boundingBoxColor
      ..strokeWidth = theme.boundingBoxWidth
      ..style = PaintingStyle.stroke;

    final rect = Rect.fromLTRB(
      detection.boundingBox.left,
      detection.boundingBox.top,
      detection.boundingBox.right,
      detection.boundingBox.bottom,
    );

    // Use Standard Rectangle (Sharp corners) with stronger fill
    // "Segmentation-like" filled box effect
    
    // 1. Draw Fill (The "Paint")
    final fillPaint = Paint()
      ..color = theme.boundingBoxColor.withOpacity(0.4) // 40% opacity for strong "painted" look
      ..style = PaintingStyle.fill;
    canvas.drawRect(rect, fillPaint);

    // 2. Draw Border (The Outline)
    final borderPaint = Paint()
      ..color = theme.boundingBoxColor
      ..strokeWidth = theme.boundingBoxWidth
      ..style = PaintingStyle.stroke;
    canvas.drawRect(rect, borderPaint);
  }

  void _drawLabel(Canvas canvas, YOLOResult detection) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: _buildLabelText(detection),
        style: TextStyle(
          color: theme.textColor,
          fontSize: theme.textSize,
          fontWeight: theme.textWeight,
          fontFamily: 'Roboto', // Cleaner font if available, or default sans
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    textPainter.layout();

    final labelRect = Rect.fromLTRB(
      detection.boundingBox.left,
      detection.boundingBox.top - textPainter.height - 8, // Little more spacing
      detection.boundingBox.left + textPainter.width + 16, // Extra padding
      detection.boundingBox.top,
    );
    
    // Rounded Label Tag
    final labelRRect = RRect.fromRectAndRadius(labelRect, const Radius.circular(8));

    // Draw background (pill shape)
    final backgroundPaint = Paint()..color = theme.labelBackgroundColor;
    canvas.drawRRect(labelRRect, backgroundPaint);

    // Draw text centered in the pill
    textPainter.paint(
      canvas,
      Offset(
        detection.boundingBox.left + 8,
        detection.boundingBox.top - textPainter.height - 4,
      ),
    );
  }

  String _buildLabelText(YOLOResult detection) {
    final parts = <String>[];
    if (showClassName) {
      String name = detection.className;
      final key = name.toLowerCase().trim();

      // Priority 1: External Map
      if (labelMap != null && labelMap!.containsKey(key)) {
        name = labelMap![key]!;
      } 
      // Priority 2: Hardcoded "Rescue" Map (Fail-safe for user demo)
      else {
        const rescueMap = {
          'person': 'İnsan',
          'laptop': 'Bilgisayar',
          'mouse': 'Fare',
          'keyboard': 'Klavye',
          'cell phone': 'Telefon',
          'chair': 'Sandalye',
          'bottle': 'Şişe',
          'cup': 'Bardak',
          'couch': 'Koltuk',
          'bed': 'Yatak',
          'dining table': 'Masa',
          'tv': 'Televizyon',
          'remote': 'Kumanda',
          'book': 'Kitap',
          'vase': 'Vazo',
          'scissors': 'Makas',
          'teddy bear': 'Ayıcık',
          'backpack': 'Sırt Çantası',
          'umbrella': 'Şemsiye',
          'handbag': 'Çanta',
          'suitcase': 'Bavul',
          'bowl': 'Kase',
          'knife': 'Bıçak',
          'spoon': 'Kaşık',
          'fork': 'Çatal',
          'potted plant': 'Çiçek',
        };
        if (rescueMap.containsKey(key)) {
          name = rescueMap[key]!;
        }
      }
      
      parts.add(name);
    }
    if (showConfidence) {
      parts.add('${(detection.confidence * 100).toStringAsFixed(1)}%');
    }
    return parts.join(' ');
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is YOLODetectionPainter &&
        (oldDelegate.detections != detections ||
            oldDelegate.showConfidence != showConfidence ||
            oldDelegate.showClassName != showClassName ||
            oldDelegate.theme != theme);
  }
}

/// Theme configuration for YOLO overlays.
class YOLOOverlayTheme {
  final Color boundingBoxColor;
  final double boundingBoxWidth;
  final Color textColor;
  final double textSize;
  final FontWeight textWeight;
  final Color labelBackgroundColor;

  const YOLOOverlayTheme({
    this.boundingBoxColor = Colors.cyanAccent, // 🔹 Modern, Sci-Fi Color
    this.boundingBoxWidth = 3.0,              // Slightly thicker for visibility
    this.textColor = Colors.black,            // Black text on bright bg reads better
    this.textSize = 14.0,                     // Larger text
    this.textWeight = FontWeight.bold,
    this.labelBackgroundColor = Colors.cyanAccent, // Match box color for "Tag" look
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is YOLOOverlayTheme &&
        other.boundingBoxColor == boundingBoxColor &&
        other.boundingBoxWidth == boundingBoxWidth &&
        other.textColor == textColor &&
        other.textSize == textSize &&
        other.textWeight == textWeight &&
        other.labelBackgroundColor == labelBackgroundColor;
  }

  @override
  int get hashCode {
    return Object.hash(
      boundingBoxColor,
      boundingBoxWidth,
      textColor,
      textSize,
      textWeight,
      labelBackgroundColor,
    );
  }
}
