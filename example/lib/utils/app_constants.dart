/// Application constants for the Mobile Object Recognition Assistant
enum DetailLevel {
  simple,
  detailed,
}

class AppConstants {
  // Prevent instantiation
  const AppConstants._();

  // Threshold Defaults
  static const double defaultConfidenceThreshold = 0.45;
  static const double defaultIouThreshold = 0.45;
  static const int defaultNumItemsThreshold = 30;

  // Spam Prevention
  static const int spamThrottleSeconds = 4;
  static const int maxSpokenItemsPerInterval = 2;
  static const double positionChangeThreshold = 0.15; // Re-announce if position changed by this much

  // Distance Guidance (OCR)
  static const double minBlockHeightRatio = 0.02;
  static const double maxBlockHeightRatio = 0.5;

  // Vibration Distance Thresholds (meters)
  static const double vibrationCloseThreshold = 1.0;    // Heavy vibration
  static const double vibrationVeryCloseThreshold = 0.5; // Extra warning

  // Approach Detection
  static const int approachFrameCount = 3; // Consecutive frames to detect approach
  static const double approachGrowthRate = 0.05; // Min box height growth per frame

  // ─── Risk Priority Scores ───
  // Higher = more dangerous. Used in risk formula: priority × (1/distance)
  static const Map<String, double> riskPriorityScores = {
    'car': 3.0,
    'bus': 3.0,
    'truck': 3.0,
    'motorcycle': 2.5,
    'bicycle': 2.5,
    'fire hydrant': 2.0,
    'person': 2.0,
    'dog': 2.0,
    'cat': 1.5,
    'bench': 1.5,
    'chair': 1.0,
    'traffic light': 1.0,
    'stop sign': 1.0,
  };
  static const double defaultRiskScore = 0.8; // For unlisted objects

  // ─── Distance Estimation ───
  // Reference: approximate real-world heights in meters for known objects
  // Used with bounding box height to estimate distance
  static const Map<String, double> referenceHeights = {
    'person': 1.7,
    'car': 1.5,
    'bus': 3.0,
    'truck': 2.5,
    'motorcycle': 1.1,
    'bicycle': 1.0,
    'dog': 0.5,
    'cat': 0.3,
    'chair': 0.9,
    'bench': 0.8,
    'dining table': 0.75,
    'tv': 0.6,
    'laptop': 0.3,
    'bottle': 0.25,
    'cup': 0.12,
    'fire hydrant': 0.7,
    'traffic light': 0.8,
    'stop sign': 0.6,
    'suitcase': 0.6,
    'backpack': 0.5,
  };
  static const double defaultReferenceHeight = 0.5; // Generic fallback
  // Calibration constant: tuned via pinhole model
  // At 2m, person fills ~40% of screen: 2.0 = (1.7 * K) / 0.4 → K ≈ 0.47
  static const double distanceCalibrationFactor = 0.5;

  // Priority List (High Value / Danger)
  static const List<String> highPriorityClasses = [
    'person', 'car', 'bus', 'truck', 'traffic light', 'stop sign', 
    'cat', 'dog', 'bicycle', 'motorcycle', 'fire hydrant', 'bench'
  ];

  // OCR Quality Thresholds
  static const double lowConfidenceThreshold = 0.5;

  // Ignored Classes
  static const Set<String> ignoredClasses = {
    // Empty for now
  };

  // UI Strings
  static const String appTitle = "Yürüme Asistanı";

  // Human-Like Sentence Templates (now with {dist} placeholder)
  static const List<String> positionTemplates = [
    "{item} {pos}, {dist} metre",
    "{pos} {item} var, {dist} metre uzaklıkta",
    "{pos} bir {item}, yaklaşık {dist} metre",
  ];

  static const List<String> trackingTemplates = [
    "{item} hâlâ {pos}",
    "{item} hala orada",
    "Hâlâ {pos} {item} görüyorum",
  ];

  // Approach Warning Templates
  static const List<String> approachTemplates = [
    "Dikkat! Yaklaşan {item}!",
    "{item} yaklaşıyor, dikkat!",
  ];
}
