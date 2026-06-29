import 'package:flutter/material.dart';
import 'package:akil_yolo/yolo_streaming_config.dart';
import 'package:akil_yolo/yolo_view.dart';
import '../controllers/camera_inference_controller.dart';
import '../../utils/label_tr.dart';
import '../../utils/app_constants.dart';
import 'model_loading_overlay.dart';

/// Kamera görüntüsü ve model durumunu yöneten ana bileşen
class CameraInferenceContent extends StatelessWidget {
  const CameraInferenceContent({super.key, required this.controller});

  final CameraInferenceController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.modelPath != null && !controller.isModelLoading) {
      return YOLOView(
        key: ValueKey(
          'yolo_view_${controller.modelPath}_${controller.selectedModel.task.name}_${controller.cameraSessionKey}',
        ),
        controller: controller.yoloController,
        modelPath: controller.modelPath!,
        task: controller.selectedModel.task,
        streamingConfig: const YOLOStreamingConfig.minimal(),
        onResult: controller.onDetectionResults,
        onPerformanceMetrics: (metrics) =>
            controller.onPerformanceMetrics(metrics.fps),
        onZoomChanged: controller.onZoomChanged,
        lensFacing: controller.lensFacing,
        labelMap: trLabels,
        ignoredClasses: AppConstants.ignoredClasses.toList(),
      );
    } else if (controller.isModelLoading) {
      return ModelLoadingOverlay(
        loadingMessage: controller.loadingMessage,
        downloadProgress: controller.downloadProgress,
      );
    } else {
      return const Center(
        child: Text(
          'Model yüklenmedi',
          style: TextStyle(color: Colors.white),
        ),
      );
    }
  }
}
