//

import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../controllers/camera_inference_controller.dart';
import 'detection_stats_display.dart';
import 'model_selector.dart';
import 'threshold_pill.dart';

/// Model seçimi, istatistikler ve eşik göstergelerini içeren üst katman
class CameraInferenceOverlay extends StatelessWidget {
  const CameraInferenceOverlay({
    super.key,
    required this.controller,
    required this.isLandscape,
  });

  final CameraInferenceController controller;
  final bool isLandscape;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + (isLandscape ? 8 : 16),
      left: isLandscape ? 8 : 16,
      right: isLandscape ? 8 : 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Model Selector removed to simplify UI
          if (controller.isDebugMode)
            Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white.withOpacity(0.3), width: 1),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        _buildGridCell("Sol Üst"),
                        _buildGridCell("Karşı Üst"),
                        _buildGridCell("Sağ Üst"),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        _buildGridCell("Sol Orta"),
                        _buildGridCell("Karşı Orta"),
                        _buildGridCell("Sağ Orta"),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        _buildGridCell("Sol Alt"),
                        _buildGridCell("Karşı Alt"),
                        _buildGridCell("Sağ Alt"),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          GestureDetector(
            onLongPress: () {
              controller.toggleDebugMode();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(controller.isDebugMode
                      ? "Jüri Modu: Izgara Açıldı"
                      : "Jüri Modu: Izgara Kapatıldı"),
                  duration: const Duration(seconds: 1),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.cyanAccent.withOpacity(0.5)),
              ),
              child: const Text(
                "Yürüme Asistanı",
                style: TextStyle(
                  color: Colors.cyanAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
          ),
          SizedBox(height: isLandscape ? 8 : 12),
          DetectionStatsDisplay(
            detectionCount: controller.detectionCount,
            currentFps: controller.currentFps,
          ),
          const SizedBox(height: 8),
          _buildThresholdPills(),
        ],
      ),
    );
  }

  Widget _buildThresholdPills() {
    return Column(
      children: [
        if (controller.activeSlider == SliderType.confidence)
          ThresholdPill(
            label:
                'GÜVEN EŞİĞİ: ${controller.confidenceThreshold.toStringAsFixed(2)}',
          )
        else if (controller.activeSlider == SliderType.iou)
          ThresholdPill(
            label:
                'ÖRTÜŞME ORANI (IoU): ${controller.iouThreshold.toStringAsFixed(2)}',
          )
        else if (controller.activeSlider == SliderType.numItems)
          ThresholdPill(
            label: 'MAKSİMUM NESNE SAYISI: ${controller.numItemsThreshold}',
          ),
      ],
    );
  }

  Widget _buildGridCell(String label) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white.withOpacity(0.2)),
        ),
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
