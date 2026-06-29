//

import 'package:akil_yolo/models/yolo_task.dart';

enum ModelType {
  detect(
    modelName: 'yolo11n',
    task: YOLOTask.detect,
    trName: 'Nesne Tespiti',
  ),
  segment(
    modelName: 'yolo11n-seg',
    task: YOLOTask.segment,
    trName: 'Segmentasyon',
  ),
  classify(
    modelName: 'yolo11n-cls',
    task: YOLOTask.classify,
    trName: 'Sınıflandırma',
  ),
  pose(
    modelName: 'yolo11n-pose',
    task: YOLOTask.pose,
    trName: 'Poz Tespiti',
  ),
  obb(
    modelName: 'yolo11n-obb',
    task: YOLOTask.obb,
    trName: 'Döndürülmüş Kutu',
  );

  final String modelName;
  final YOLOTask task;
  final String trName;

  const ModelType({
    required this.modelName,
    required this.task,
    required this.trName,
  });
}

enum SliderType { none, numItems, confidence, iou }
