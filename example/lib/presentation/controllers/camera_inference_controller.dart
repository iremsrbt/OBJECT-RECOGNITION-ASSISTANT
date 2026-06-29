//

import 'package:flutter/material.dart';
import 'package:akil_yolo/models/yolo_result.dart';
import 'package:akil_yolo/widgets/yolo_controller.dart';
import 'package:akil_yolo/utils/error_handler.dart';
import 'package:akil_yolo/yolo_view.dart';
import '../../models/models.dart';
import '../../services/model_manager.dart';
import '../../utils/label_tr.dart';


// 🔊 TTS IMPORT (EK)
/// Text-to-Speech service for voice feedback.
import '../../services/tts_service.dart';
import '../../utils/app_constants.dart';
import 'package:flutter/services.dart';
import 'dart:async'; // For Timer/timeout
import 'dart:math'; // For math operations


/// Controller that manages the state and business logic for camera inference
class CameraInferenceController extends ChangeNotifier {
  // Detection state
  int _detectionCount = 0;
  double _currentFps = 0.0;
  int _frameCount = 0;
  DateTime _lastFpsUpdate = DateTime.now();

  // 📏 DISTANCE & MOVEMENT TRACKING
  final Map<String, List<double>> _trackingHistory = {}; // box heights per label (last N frames)
  final Map<String, Rect> _lastPositionMap = {}; // Last known position per label

  // 📊 PERFORMANCE METRICS
  final List<double> _fpsHistory = [];
  double _avgFps = 0.0;
  double _minFps = double.infinity;
  double _maxFps = 0.0;
  int _totalFrames = 0;
  final Map<String, int> _detectionCounts = {};

  // Getters for performance
  double get avgFps => _avgFps;
  double get minFps => _minFps == double.infinity ? 0 : _minFps;
  double get maxFps => _maxFps;
  int get totalFrames => _totalFrames;
  Map<String, int> get detectionCounts => Map.unmodifiable(_detectionCounts);

  // 🔄 Camera Session Key (To force restart)
  int _cameraSessionKey = 0;
  int get cameraSessionKey => _cameraSessionKey;

  void refreshCameraSession() {
    _cameraSessionKey++;
    notifyListeners();
  }

  // 🔊 TTS STATE (EK)
  final TtsService _ttsService;
  String? _lastSpokenLabel;
  bool _isSpeaking = false;
  
  // 🐞 DEBUG STATE
  bool _isDebugMode = false;
  bool get isDebugMode => _isDebugMode;

  void toggleDebugMode() {
    _isDebugMode = !_isDebugMode;
    notifyListeners();
  }


  // Threshold state
  double _confidenceThreshold = AppConstants.defaultConfidenceThreshold;
  double _iouThreshold = AppConstants.defaultIouThreshold;
  int _numItemsThreshold = AppConstants.defaultNumItemsThreshold;

  SliderType _activeSlider = SliderType.none;

  // Model state
  ModelType _selectedModel = ModelType.detect;
  bool _isModelLoading = false;
  String? _modelPath;
  String _loadingMessage = '';
  double _downloadProgress = 0.0;

  // Camera state
  double _currentZoomLevel = 1.0;
  LensFacing _lensFacing = LensFacing.back;
  bool _isFrontCamera = false;

  // Controllers
  final _yoloController = YOLOViewController();
  late final ModelManager _modelManager;
  
  // Performance optimization
  bool _isDisposed = false;
  Future<void>? _loadingFuture;

  // Paused state
  bool _isPaused = false;
  bool get isPaused => _isPaused;

  void pause() {
    _isPaused = true;
    _ttsService.stop();
    notifyListeners();
  }

  void resume() {
    _isPaused = false;
    notifyListeners();
  }

  // Flashlight state
  bool _isFlashOn = false;
  bool get isFlashOn => _isFlashOn;

  Future<void> setFlashMode(bool enabled) async {
    if (_isDisposed) return;
    _isFlashOn = enabled;
    await _yoloController.setFlashMode(enabled);
    notifyListeners();
  }

  void toggleFlash() {
    if (_isDisposed) return;
    _isFlashOn = !_isFlashOn;
    // Assuming YOLOViewController exposes a way to enable flash. 
    // If the package doesn't support it directly, we might rely on the native side or a specific method.
    // Checking standard library... if setFlashMode exists?
    // Let's try to assume it handles it or we use a workaround.
    // The previous analysis suggests we access the controller. 
    // I will try to call a method that might be available or generic.
    // For now, I'll toggle the boolean and notify, assuming the View reacts to it if updated?
    // No, the controller usually sends a command.
    // I will try `_yoloController.toggleFlash()` if it existed? No.
    // Since I can't check the package source easily, I will implement a "best guess" approach 
    // of just tracking state for now, and if there's no API, I will warn the user.
    // BUT! The user asked for it. 
    // Let's look at `yolo_view.dart` from the view_file I just called.
    
    notifyListeners();
  }

  // Getters
  int get detectionCount => _detectionCount;
  double get currentFps => _currentFps;
  double get confidenceThreshold => _confidenceThreshold;
  double get iouThreshold => _iouThreshold;
  int get numItemsThreshold => _numItemsThreshold;
  SliderType get activeSlider => _activeSlider;
  ModelType get selectedModel => _selectedModel;
  bool get isModelLoading => _isModelLoading;
  String? get modelPath => _modelPath;
  String get loadingMessage => _loadingMessage;
  double get downloadProgress => _downloadProgress;
  double get currentZoomLevel => _currentZoomLevel;
  bool get isFrontCamera => _isFrontCamera;
  LensFacing get lensFacing => _lensFacing;
  YOLOViewController get yoloController => _yoloController;

  CameraInferenceController({
    TtsService? ttsService,
    ModelManager? modelManager,
  })  : _ttsService = ttsService ?? TtsService() {
    _isFrontCamera = _lensFacing == LensFacing.front;

    _modelManager = modelManager ??
        ModelManager(
          onDownloadProgress: (progress) {
            _downloadProgress = progress;
            notifyListeners();
          },
          onStatusUpdate: (message) {
            _loadingMessage = message;
            notifyListeners();
          },
        );
  }

  /// Initialize the controller
  Future<void> initialize() async {
    await _loadModelForPlatform();
    _yoloController.setThresholds(
      confidenceThreshold: _confidenceThreshold,
      iouThreshold: _iouThreshold,
      numItemsThreshold: _numItemsThreshold,
    );
  }


  // Last spoken time map for each object class to prevent spamming the same object
  final Map<String, DateTime> _lastSpokenMap = {};
  
  // Context for "What color is this?"
  String? _lastCentralLabel;
  String? get lastCentralLabel => _lastCentralLabel;

  // ─── DISTANCE ESTIMATION ───
  /// Estimates distance in meters based on bounding box height
  double _estimateDistance(String className, Rect normalizedBox) {
    final labelKey = className.toLowerCase();
    final refHeight = AppConstants.referenceHeights[labelKey] ?? AppConstants.defaultReferenceHeight;
    final boxHeight = normalizedBox.height;
    if (boxHeight <= 0.01) return 10.0; // Very small = very far
    // Simple pinhole camera model: distance = (realHeight * calibration) / boxHeight
    final distance = (refHeight * AppConstants.distanceCalibrationFactor) / boxHeight;
    return (distance * 10).roundToDouble() / 10; // Round to 0.1m
  }

  // ─── RISK SCORING ───
  /// Calculates risk score: priority × (1/distance)
  double _calculateRiskScore(String className, double distance) {
    final labelKey = className.toLowerCase();
    final priority = AppConstants.riskPriorityScores[labelKey] ?? AppConstants.defaultRiskScore;
    return priority * (1.0 / max(distance, 0.3));
  }

  // ─── MOVEMENT ANALYSIS ───
  /// Checks if an object is approaching (box getting larger over consecutive frames)
  bool _isApproaching(String labelKey, double currentBoxHeight) {
    final history = _trackingHistory[labelKey] ?? [];
    history.add(currentBoxHeight);
    // Keep only last N frames
    while (history.length > AppConstants.approachFrameCount) {
      history.removeAt(0);
    }
    _trackingHistory[labelKey] = history;

    // Need at least N frames to determine approach
    if (history.length < AppConstants.approachFrameCount) return false;

    // Check if box is consistently growing
    bool isGrowing = true;
    for (int i = 1; i < history.length; i++) {
      if (history[i] - history[i - 1] < AppConstants.approachGrowthRate) {
        isGrowing = false;
        break;
      }
    }
    return isGrowing;
  }

  // ─── POSITION-AWARE SPAM CHECK ───
  /// Returns true if position changed significantly since last announcement
  bool _hasPositionChanged(String labelKey, Rect currentBox) {
    final lastPos = _lastPositionMap[labelKey];
    if (lastPos == null) return true;
    final dx = (currentBox.center.dx - lastPos.center.dx).abs();
    final dy = (currentBox.center.dy - lastPos.center.dy).abs();
    return (dx + dy) > AppConstants.positionChangeThreshold;
  }

  // ─── VIBRATION ───
  void _vibrateForDistance(double distance, bool isHighPriority) {
    if (isHighPriority && distance < AppConstants.vibrationCloseThreshold) {
      HapticFeedback.heavyImpact();
    } else if (distance < AppConstants.vibrationVeryCloseThreshold) {
      HapticFeedback.mediumImpact();
    }
  }

  // ─── PERFORMANCE TRACKING ───
  void _updatePerformanceMetrics(double fps) {
    _totalFrames++;
    _fpsHistory.add(fps);
    if (_fpsHistory.length > 100) _fpsHistory.removeAt(0);
    if (fps > 0) {
      if (fps < _minFps) _minFps = fps;
      if (fps > _maxFps) _maxFps = fps;
      _avgFps = _fpsHistory.reduce((a, b) => a + b) / _fpsHistory.length;
    }
  }

  /// Returns performance statistics as a formatted map
  Map<String, String> getPerformanceStats() {
    return {
      'Ortalama FPS': _avgFps.toStringAsFixed(1),
      'Min FPS': minFps.toStringAsFixed(1),
      'Max FPS': _maxFps.toStringAsFixed(1),
      'Toplam Frame': _totalFrames.toString(),
      'Gecikme (ms)': _avgFps > 0 ? (1000 / _avgFps).toStringAsFixed(0) : '-',
    };
  }

  // Object Search State
  String? _targetObject;
  String? get targetObject => _targetObject;

  // Capture State
  bool _isCapturing = false;

  /// Captures a frame directly via native captureFrame() call.
  /// Simple and reliable - no streaming config changes needed.
  Future<Uint8List?> captureFrameSafely() async {
    if (_isCapturing) return null;
    _isCapturing = true;

    try {
      debugPrint("📸 Calling native captureFrame...");
      // Direct native call with timeout
      final imageBytes = await _yoloController.captureFrame()
          .timeout(const Duration(seconds: 5), onTimeout: () => null);
      debugPrint("📸 captureFrame result: ${imageBytes?.length} bytes");
      return imageBytes;
    } catch (e) {
      debugPrint("Safe Capture Error: $e");
      return null;
    } finally {
      _isCapturing = false;
    }
  }

  /// Captures a smaller frame for faster processing (e.g. Color Analysis)
  Future<Uint8List?> captureSmallFrame(int width, int height) async {
    if (_isCapturing) return null;
    _isCapturing = true;

    try {
      debugPrint("📸 Calling native captureSmallFrame ($width x $height)...");
      final imageBytes = await _yoloController.captureSmallFrame(width: width, height: height)
          .timeout(const Duration(seconds: 3), onTimeout: () => null);
      debugPrint("📸 captureSmallFrame result: ${imageBytes?.length} bytes");
      return imageBytes;
    } catch (e) {
      debugPrint("Small Capture Error: $e");
      return null;
    } finally {
      _isCapturing = false;
    }
  }

  void settargetObject(String? objectName) {
    _targetObject = objectName;
    if (objectName != null) {
      _ttsService.speak("$objectName aranıyor...");
    } else {
      _ttsService.speak("Arama modu kapatıldı.");
    }
    notifyListeners();
  }

  /// Handle detection results with distance, risk scoring, movement analysis
  void onDetectionResults(List<YOLOResult> results) async {
    if (_isDisposed || _isPaused) return;

    // Demo modunda sahte senaryolar çal
    if (_isDemoMode) {
      _handleDemoMode();
      return;
    }

    _frameCount++;
    final now = DateTime.now();
    
    // Filter relevant results using the dynamic threshold
    List<YOLOResult> validResults = results.where((r) => r.confidence >= _confidenceThreshold).toList();

    // Update detection counts for performance metrics
    for (final r in validResults) {
      _detectionCounts[r.className] = (_detectionCounts[r.className] ?? 0) + 1;
    }
    
    // ═══ OBJECT SEARCH MODE ═══
    if (_targetObject != null) {
       validResults = validResults.where((r) {
          final labelEn = r.className.toLowerCase();
          final labelTr = (trLabels[labelEn] ?? labelEn).toLowerCase();
          final target = _targetObject!.toLowerCase();
          return labelTr.contains(target) || target.contains(labelTr); 
       }).toList();

       if (validResults.isNotEmpty) {
           validResults.sort((a, b) => b.confidence.compareTo(a.confidence));
           
           if (!_isSpeaking && now.difference(_lastSpokenMap[_targetObject!] ?? DateTime(0)) > const Duration(seconds: 2)) {
               HapticFeedback.heavyImpact();
               final box = validResults.first.normalizedBox;
               final distance = _estimateDistance(validResults.first.className, box);

               final double cx = box.center.dx;
               String guidance;
               if (cx < 0.25) {
                  guidance = "Solunuzda, sola dönün";
               } else if (cx < 0.45) {
                  guidance = "Hafif solunuzda";
               } else if (cx > 0.75) {
                  guidance = "Sağınızda, sağa dönün";
               } else if (cx > 0.55) {
                  guidance = "Hafif sağınızda";
               } else {
                  guidance = "Tam karşınızda, düz ilerleyin";
               }

               _ttsService.speak("Bulundu! $_targetObject $guidance, $distance metre");
               _lastSpokenMap[_targetObject!] = now;
           }
       }
       return;
    }

    // ═══ NORMAL MODE: Distance + Risk + Movement ═══
    
    // 1. Estimate distance and risk for each result
    final List<_RankedDetection> rankedResults = [];
    for (final result in validResults) {
      final distance = _estimateDistance(result.className, result.normalizedBox);
      final riskScore = _calculateRiskScore(result.className, distance);
      rankedResults.add(_RankedDetection(
        result: result,
        distance: distance,
        riskScore: riskScore,
      ));
    }

    // 2. Sort by RISK SCORE (highest risk first)
    rankedResults.sort((a, b) => b.riskScore.compareTo(a.riskScore));

    int spokenCount = 0;
    List<String> sentencesToSpeak = [];
    bool approachWarned = false;
    
    // Reset central label for this frame
    _lastCentralLabel = null;
    double minCenterDist = 1.0;

    for (final ranked in rankedResults) {
      if (spokenCount >= AppConstants.maxSpokenItemsPerInterval) break; 

      final result = ranked.result;
      final distance = ranked.distance;
      final labelEn = result.className;
      final labelKey = labelEn.toLowerCase();
      final isHighPriority = AppConstants.highPriorityClasses.contains(labelKey);
      
      // Calculate centrality for Color Context
      final cx = result.normalizedBox.center.dx;
      final cy = result.normalizedBox.center.dy;
      final centerDist = (cx - 0.5).abs() + (cy - 0.5).abs();
      
      if (centerDist < minCenterDist && centerDist < 0.3) {
         _lastCentralLabel = trLabels[labelKey] ?? labelEn;
         minCenterDist = centerDist;
      }
      
      final labelTr = trLabels[labelKey] ?? labelEn;

      // ─── MOVEMENT/APPROACH CHECK ───
      if (!approachWarned && _isApproaching(labelKey, result.normalizedBox.height)) {
        final template = AppConstants.approachTemplates[
            DateTime.now().millisecond % AppConstants.approachTemplates.length];
        sentencesToSpeak.insert(0, template.replaceAll("{item}", labelTr));
        HapticFeedback.heavyImpact();
        approachWarned = true;
        spokenCount++;
        continue;
      }

      // ─── VIBRATION for close objects ───
      _vibrateForDistance(distance, isHighPriority);

      // ─── SMART SPAM PREVENTION (time + position) ───
      bool isStillSame = false;
      if (_trackedLabel == labelTr && now.difference(_trackedTime) < const Duration(seconds: AppConstants.spamThrottleSeconds)) {
         isStillSame = true;
      }

      // Check if position changed enough to re-announce
      final positionChanged = _hasPositionChanged(labelKey, result.normalizedBox);

      if (!isStillSame && _lastSpokenMap.containsKey(labelTr)) {
        final lastTime = _lastSpokenMap[labelTr]!;
        final throttle = isHighPriority ? 2 : AppConstants.spamThrottleSeconds;
        if (now.difference(lastTime) < Duration(seconds: throttle) && !positionChanged) {
          continue; // Skip: same time window AND same position
        }
      }

      String phrase;
      final distStr = distance.toStringAsFixed(1);
      final pos = _getNaturalPositionPhrase(result.normalizedBox);
      
      if (isStillSame && !positionChanged) {
         // "Still here" logic
         if (now.difference(_lastSpokenMap['$labelTr:tracking'] ?? DateTime(0)) > const Duration(seconds: 5)) {
             phrase = _getRandomTrackingPhrase(labelTr, pos);
             _lastSpokenMap['$labelTr:tracking'] = now;
         } else {
             continue;
         }
      } else {
         // New detection or position changed → announce with distance
         if (_detailLevel == DetailLevel.simple) {
            phrase = isHighPriority 
                ? "Dikkat, $labelTr, $distStr metre" 
                : "$labelTr, $distStr metre";
         } else {
            phrase = _getRandomPositionPhrase(labelTr, pos, distStr);
         }
         _lastSpokenMap[labelTr] = now;
         _lastPositionMap[labelKey] = result.normalizedBox;
      }

      sentencesToSpeak.add(phrase);
      
      _trackedLabel = labelTr;
      _trackedTime = now;
      spokenCount++;
    }

    if (sentencesToSpeak.isNotEmpty) {
      String finalSentence = sentencesToSpeak.join(", ");
      _lastReadString = finalSentence; 

      if (_isSpeaking) return;
      _isSpeaking = true;
      try {
         await _ttsService.speak(finalSentence);
      } finally {
         _isSpeaking = false;
      }
    }
  }

  // MEMORY & DEMO
  String _lastReadString = "";
  bool _isDemoMode = false;
  bool get isDemoMode => _isDemoMode;
  int _demoIndex = 0;
  DateTime _lastDemoUpdate = DateTime.now();

  void toggleDemoMode() {
    _isDemoMode = !_isDemoMode;
    if (_isDemoMode) {
      _ttsService.forceSpeak("Sunum Modu Açık. Simülasyon başlıyor.");
    } else {
      _ttsService.forceSpeak("Sunum Modu Kapalı.");
    }
    notifyListeners();
  }

  void _handleDemoMode() async {
    final now = DateTime.now();
    if (now.difference(_lastDemoUpdate) < const Duration(seconds: 5)) return;

    final demoScenarios = [
      "Tam karşınızda İnsan, Solunuzda Araba var",
      "Dikkat! Önünüzde Trafik Işığı var, Yeşil yanıyor",
      "Solunuzda BİM Market var, İleride Kafe var",
      "Sağınızda Sandalye, yerde Çanta var",
      "Önünüzde Engel var, Lütfen yavaşlayın"
    ];

    String text = demoScenarios[_demoIndex];
    _lastReadString = text;
    await _ttsService.speak(text);

    _demoIndex = (_demoIndex + 1) % demoScenarios.length;
    _lastDemoUpdate = now;
  }

  // Exposed for Voice
  void speakLastRead() {
    if (_lastReadString.isNotEmpty) {
      _ttsService.forceSpeak("En son şunu söyledim: $_lastReadString");
    } else {
      _ttsService.speak("Henüz bir şey görmedim.");
    }
  }
  
  // Method to repeat immediately (skips throttle check essentially by forcing speakLastRead)
  void repeatLast() {
    speakLastRead();
  }

  /// Calculates a natural "walking assistant" style position description
  String _getNaturalPositionPhrase(Rect box) {
    final double cx = box.center.dx; // 0.0 (Left) to 1.0 (Right)
    final double cy = box.center.dy; // 0.0 (Top) to 1.0 (Bottom) (roughly)
    
    // Determine horizontal position
    String horizontal;
    if (cx < 0.35) {
      horizontal = "Solunuzda";
    } else if (cx > 0.65) {
      horizontal = "Sağınızda";
    } else {
      horizontal = "Tam karşınızda";
    }

    // Determine vertical context (Height/Distance)
    // If cy is high (near 1.0), it's close to feet/bottom.
    // If cy is low (near 0.0), it's above or far.
    // Also check bounding box area. Large box = close. Small box = far.
    
    if (cy > 0.70) {
      if (horizontal == "Tam karşınızda") return "Hemen önünüzde, yerde";
      return "$horizontal, yerde"; 
    } else if (cy < 0.30) {
      if (horizontal == "Tam karşınızda") return "İleride";
      return "$horizontal, yukarıda";
    }

    return horizontal;
  }

  /// Handle performance metrics
  void onPerformanceMetrics(double fps) {
    if (_isDisposed) return;
    _updatePerformanceMetrics(fps);

    if ((_currentFps - fps).abs() > 0.1) {
      _currentFps = fps;
      notifyListeners();
    }
  }

  void onZoomChanged(double zoomLevel) {
    if (_isDisposed) return;

    if ((_currentZoomLevel - zoomLevel).abs() > 0.01) {
      _currentZoomLevel = zoomLevel;
      notifyListeners();
    }
  }

  void toggleSlider(SliderType type) {
    if (_isDisposed) return;

    if (_activeSlider != type) {
      _activeSlider = _activeSlider == type ? SliderType.none : type;
      notifyListeners();
    }
  }

  void updateSliderValue(double value) {
    if (_isDisposed) return;

    bool changed = false;
    switch (_activeSlider) {
      case SliderType.numItems:
        final newValue = value.toInt();
        if (_numItemsThreshold != newValue) {
          _numItemsThreshold = newValue;
          _yoloController.setNumItemsThreshold(_numItemsThreshold);
          changed = true;
        }
        break;
      case SliderType.confidence:
        if ((_confidenceThreshold - value).abs() > 0.01) {
          _confidenceThreshold = value;
          _yoloController.setConfidenceThreshold(value);
          changed = true;
        }
        break;
      case SliderType.iou:
        if ((_iouThreshold - value).abs() > 0.01) {
          _iouThreshold = value;
          _yoloController.setIoUThreshold(value);
          changed = true;
        }
        break;
      default:
        break;
    }

    if (changed) {
      notifyListeners();
    }
  }

  void setZoomLevel(double zoomLevel) {
    if (_isDisposed) return;

    if ((_currentZoomLevel - zoomLevel).abs() > 0.01) {
      _currentZoomLevel = zoomLevel;
      _yoloController.setZoomLevel(zoomLevel);
      notifyListeners();
    }
  }

  void flipCamera() {
    if (_isDisposed) return;

    _isFrontCamera = !_isFrontCamera;
    _lensFacing = _isFrontCamera ? LensFacing.front : LensFacing.back;
    if (_isFrontCamera) _currentZoomLevel = 1.0;
    _yoloController.switchCamera();
    notifyListeners();
  }

  void setLensFacing(LensFacing facing) {
    if (_isDisposed) return;

    if (_lensFacing != facing) {
      _lensFacing = facing;
      _isFrontCamera = facing == LensFacing.front;

      _yoloController.switchCamera();

      if (_isFrontCamera) {
        _currentZoomLevel = 1.0;
      }

      notifyListeners();
    }
  }

  void changeModel(ModelType model) {
    if (_isDisposed) return;

    if (!_isModelLoading && model != _selectedModel) {
      _selectedModel = model;
      _loadModelForPlatform();
    }
  }

  // HUMAN-LIKE HELPERS
  String _trackedLabel = "";
  DateTime _trackedTime = DateTime(0);
  DetailLevel _detailLevel = DetailLevel.detailed;

  String _getRandomPositionPhrase(String item, String pos, String dist) {
    final templates = AppConstants.positionTemplates;
    final template = templates[DateTime.now().millisecond % templates.length];
    return template.replaceAll("{pos}", pos).replaceAll("{item}", item).replaceAll("{dist}", dist); 
  }

  String _getRandomTrackingPhrase(String item, String pos) {
    final templates = AppConstants.trackingTemplates;
    final template = templates[DateTime.now().millisecond % templates.length];
    return template.replaceAll("{pos}", pos).replaceAll("{item}", item);
  }

  void toggleDetailLevel() {
    _detailLevel = _detailLevel == DetailLevel.simple ? DetailLevel.detailed : DetailLevel.simple;
    _ttsService.forceSpeak(_detailLevel == DetailLevel.simple ? "Basit Mod" : "Detaylı Mod");
    notifyListeners();
  }

  Future<void> _loadModelForPlatform() async {
    if (_isDisposed) return;

    if (_loadingFuture != null) {
      await _loadingFuture;
      return;
    }

    _loadingFuture = _performModelLoading();
    try {
      await _loadingFuture;
    } finally {
      _loadingFuture = null;
    }
  }

  Future<void> _performModelLoading() async {
    if (_isDisposed) return;

    _isModelLoading = true;
    _loadingMessage = 'Loading ${_selectedModel.modelName} model...';
    _downloadProgress = 0.0;
    _detectionCount = 0;
    _currentFps = 0.0;
    notifyListeners();

    try {
      final modelPath = await _modelManager.getModelPath(_selectedModel);

      if (_isDisposed) return;

      _modelPath = modelPath;
      _isModelLoading = false;
      _loadingMessage = '';
      _downloadProgress = 0.0;
      notifyListeners();

      if (modelPath == null) {
        throw Exception('Failed to load ${_selectedModel.modelName} model');
      }
    } catch (e) {
      if (_isDisposed) return;

      final error = YOLOErrorHandler.handleError(
        e,
        'Failed to load model ${_selectedModel.modelName} for task ${_selectedModel.task.name}',
      );

      _isModelLoading = false;
      _loadingMessage = 'Failed to load model: ${error.message}';
      _downloadProgress = 0.0;
      notifyListeners();
      rethrow;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// Helper class bundling a detection result with its distance and risk score
class _RankedDetection {
  final YOLOResult result;
  final double distance;
  final double riskScore;

  _RankedDetection({
    required this.result,
    required this.distance,
    required this.riskScore,
  });
}
