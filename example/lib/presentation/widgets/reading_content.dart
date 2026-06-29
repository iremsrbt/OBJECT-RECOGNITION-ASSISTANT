import 'dart:async';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:vibration/vibration.dart';
import '../../services/ocr_service.dart';
import '../../services/tts_service.dart';
import '../../utils/app_constants.dart';

class ReadingContent extends StatefulWidget {
  final TtsService ttsService;

  const ReadingContent({super.key, required this.ttsService});

  @override
  State<ReadingContent> createState() => ReadingContentState();
}

class ReadingContentState extends State<ReadingContent>
    with WidgetsBindingObserver {
  CameraController? _controller;
  final OcrService _ocrService = OcrService();
  bool _isBusy = false;
  bool _isFlashOn = false;
  DateTime _lastSpoken = DateTime.now();
  DateTime _lastFrameProcessed = DateTime.now().subtract(const Duration(seconds: 1));
  bool _isPaused = false;

  // Görsel kutular
  List<OcrBlockData> _currentBlocks = [];
  Size _imageSize = const Size(720, 1280);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;
    final firstCamera = cameras.first;

    _controller = CameraController(
      firstCamera,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );

    await _controller!.initialize();

    if (!mounted) return;

    _controller!.startImageStream(_processCameraImage);
    setState(() {});
  }

  void pause() {
    _isPaused = true;
    _isBusy = false;
    setState(() {});
  }

  void resume() {
    _isPaused = false;
    setState(() {});
  }

  void _processCameraImage(CameraImage image) async {
    if (_isBusy || _isPaused) return;
    _isBusy = true;

    final now = DateTime.now();
    // 350 milisaniyede bir kamera karesi analiz edilip ekrandaki kutular güncellenir (hızlı ve akıcı geri bildirim)
    if (now.difference(_lastFrameProcessed) < const Duration(milliseconds: 350)) {
      _isBusy = false;
      return;
    }
    _lastFrameProcessed = now;

    try {
      // ── Otomatik fener: karanlık ortam tespiti ──────────────
      if (!_isFlashOn) {
        final yPlane = image.planes[0].bytes;
        double totalLum = 0;
        int lumCount = 0;
        for (int i = 0; i < yPlane.length; i += 80) {
          totalLum += yPlane[i];
          lumCount++;
        }
        final avgLum = lumCount > 0 ? totalLum / lumCount : 128;
        if (avgLum < 40) {
          toggleFlash(auto: true);
        }
      }

      // ── Doğru NV21 byte dizisi oluşturma ────────────────────
      final inputImage = _buildInputImageFromCameraImage(image);
      if (inputImage == null) {
        _isBusy = false;
        return;
      }

      final result = await _ocrService.processImage(inputImage);

      // UI güncelle (Hangi durumda olursa olsun görsel kutuları anlık çizelim)
      final Size rawSize = Size(image.width.toDouble(), image.height.toDouble());
      final Size displaySize = Size(rawSize.height, rawSize.width);

      if (result != null) {
        setState(() {
          _currentBlocks = result.blocksData;
          _imageSize = displaySize;
        });

        // Mesafe/netlik kontrolü
        if (result.blockCount > 0) {
          final ratio = result.avgBlockHeightRatio;
          if (ratio < AppConstants.minBlockHeightRatio) {
            _speakGap('Metin çok uzakta, biraz yaklaştırın');
          } else if (ratio > AppConstants.maxBlockHeightRatio) {
            _speakGap('Metin çok yakında, biraz uzaklaştırın');
          } else if (result.text.isEmpty) {
            _speakGap('Metin net değil, kamerayı sabit tutun');
          }
        }

        if (result.text.isNotEmpty) {
          // Fiyat değişim uyarısı
          if (result.productName != null && result.price != null) {
            final product = result.productName!;
            final price = result.price!;

            if (_priceHistory.containsKey(product)) {
              final oldPrice = _priceHistory[product]!;
              if (oldPrice != price) {
                _activeAlert = 'Fiyat değişti! Eski: $oldPrice, Yeni: $price';
                await widget.ttsService.forceSpeak(_activeAlert!);
                _priceHistory[product] = price;
                _lastReadString = _activeAlert!;
                _lastSpoken = DateTime.now();
                _isBusy = false;
                return;
              }
            } else {
              _priceHistory[product] = price;
            }
          }

          // Spam filtresi (Aynı metin ise belirli bir süre bekle)
          if (_lastReadString == result.text &&
              now.difference(_lastSpoken) <
                  const Duration(
                      seconds: AppConstants.spamThrottleSeconds)) {
            _isBusy = false;
            return;
          }

          // Farklı bir metin bile gelse, seslendirmenin üst üste binmesini önlemek için 1.5 saniyelik minimum bekleme
          if (_lastReadString != result.text &&
              now.difference(_lastSpoken) < const Duration(milliseconds: 1500)) {
            _isBusy = false;
            return;
          }

          // Titreşim geri bildirimi
          if ((await Vibration.hasVibrator()) == true) {
            Vibration.vibrate(duration: 50);
          }

          _lastReadString = result.text;
          await widget.ttsService.speak(result.text);
          _lastSpoken = DateTime.now();
        }
      } else {
        setState(() {
          _currentBlocks = [];
          _imageSize = displaySize;
        });
      }
    } catch (e) {
      debugPrint('OCR Error: $e');
    } finally {
      _isBusy = false;
    }
  }

  /// YUV420 CameraImage'ı doğru NV21 formatına çevirir.
  /// Hem "planar" (ayrı U,V plane'leri) hem "semi-planar" (interleaved UV)
  /// kamera çıktılarını destekler.
  InputImage? _buildInputImageFromCameraImage(CameraImage image) {
    try {
      final int width = image.width;
      final int height = image.height;

      Uint8List nv21Bytes;

      if (image.planes.length == 1) {
        // Bazı cihazlar tek plane'de NV21 gönderiyor — direkt kullan
        nv21Bytes = image.planes[0].bytes;
      } else if (image.planes.length >= 2) {
        // planes[0] = Y
        // planes[1] = U (Cb) veya UV interleaved
        // planes[2] = V (Cr) (ayrı ise)
        final Uint8List yPlane = image.planes[0].bytes;

        if (image.planes.length == 2) {
          // Semi-planar NV12/NV21 — plane[1] zaten UV interleaved
          // ML Kit NV21 bekliyor: UV sırası farklı olabilir
          final Uint8List uvPlane = image.planes[1].bytes;
          final builder = BytesBuilder();
          builder.add(yPlane);
          builder.add(uvPlane);
          nv21Bytes = builder.toBytes();
        } else {
          // planes[1]=U, planes[2]=V → el ile NV21 oluştur: Y + interleaved V,U
          final Uint8List uPlane = image.planes[1].bytes;
          final Uint8List vPlane = image.planes[2].bytes;

          final int uvSize = (width ~/ 2) * (height ~/ 2);
          final nv21 = Uint8List(width * height + uvSize * 2);

          // Y kopyala
          nv21.setRange(0, yPlane.length, yPlane);

          // V,U interleave (NV21 = Y sonra VU)
          int uvIndex = yPlane.length;
          for (int i = 0; i < uvSize; i++) {
            nv21[uvIndex++] = i < vPlane.length ? vPlane[i] : 128;
            nv21[uvIndex++] = i < uPlane.length ? uPlane[i] : 128;
          }
          nv21Bytes = nv21;
        }
      } else {
        return null;
      }

      final InputImageMetadata metadata = InputImageMetadata(
        size: Size(width.toDouble(), height.toDouble()),
        rotation: InputImageRotation.rotation90deg,
        format: InputImageFormat.nv21,
        bytesPerRow: image.planes[0].bytesPerRow,
      );

      return InputImage.fromBytes(bytes: nv21Bytes, metadata: metadata);
    } catch (e) {
      debugPrint('InputImage build error: $e');
      return null;
    }
  }

  String _lastReadString = '';
  final Map<String, String> _priceHistory = {};
  String? _activeAlert;

  void _speakGap(String text) async {
    final now = DateTime.now();
    if (now.difference(_lastSpoken) > const Duration(seconds: 4)) {
      await widget.ttsService.speak(text);
      _lastSpoken = now;
    }
  }

  void speakLastRead() {
    if (_lastReadString.isNotEmpty) {
      widget.ttsService.forceSpeak('En son şunu okudum: $_lastReadString');
    } else {
      widget.ttsService.speak('Henüz bir şey okumadım.');
    }
  }

  void toggleFlash({bool auto = false}) async {
    if (_controller == null) return;
    try {
      if (_isFlashOn && !auto) {
        await _controller!.setFlashMode(FlashMode.off);
        setState(() => _isFlashOn = false);
        widget.ttsService.speak('Fener Kapalı');
      } else if (!_isFlashOn) {
        await _controller!.setFlashMode(FlashMode.torch);
        setState(() => _isFlashOn = true);
        HapticFeedback.mediumImpact();
        if (auto) {
          widget.ttsService.speak('Ortam karanlık, Fener açıldı');
        } else {
          widget.ttsService.speak('Fener Açık');
        }
      }
    } catch (e) {
      debugPrint('Flash error: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.stopImageStream().catchError((_) {});
    _controller?.dispose();
    _ocrService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return GestureDetector(
      onDoubleTap: () => toggleFlash(),
      child: Stack(
        children: [
          // Kamera önizlemesi
          SizedBox.expand(
            child: CameraPreview(_controller!),
          ),

          // Bounding Boxes
          if (_currentBlocks.isNotEmpty)
            Positioned.fill(
              child: CustomPaint(
                painter: OcrBoxPainter(_currentBlocks, _imageSize),
              ),
            ),

          // Üst bilgi çubuğu
          Positioned(
            top: 50,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(10),
              color: Colors.black54,
              child: Column(
                children: [
                  const Text(
                    'Okuma Modu',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.amber,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Fiyat veya metni kameraya gösterin  •  Fener: çift tıkla',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Fener butonu
          Positioned(
            bottom: 130,
            right: 20,
            child: Semantics(
              label: 'Feneri Aç veya Kapat',
              button: true,
              child: FloatingActionButton(
                onPressed: () => toggleFlash(),
                backgroundColor:
                    _isFlashOn ? Colors.yellow[700] : Colors.grey[800],
                child: Icon(
                  _isFlashOn ? Icons.flash_on : Icons.flash_off,
                  color: _isFlashOn ? Colors.black : Colors.white,
                  size: 32,
                ),
              ),
            ),
          ),

          // Duraklatıldı göstergesi
          if (_isPaused)
            Positioned.fill(
              child: Container(
                color: Colors.black54,
                child: const Center(
                  child: Text(
                    'DURDURULDU',
                    style: TextStyle(
                      color: Colors.amber,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ),
            ),

          // Alt metin paneli
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 16, 110, 28),
              decoration: const BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.text_fields,
                          color: Colors.amber, size: 16),
                      const SizedBox(width: 6),
                      const Text(
                        'Tanınan Metin:',
                        style: TextStyle(
                          color: Colors.amber,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const Spacer(),
                      // Blok sayısı göstergesi
                      if (_currentBlocks.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green[900],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_currentBlocks.length} blok',
                            style: const TextStyle(
                                color: Colors.greenAccent, fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _lastReadString.isEmpty
                        ? 'Bekleniyor...'
                        : _lastReadString,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// OCR kutularını çizen CustomPainter
class OcrBoxPainter extends CustomPainter {
  final List<OcrBlockData> blocks;
  final Size imageSize;

  OcrBoxPainter(this.blocks, this.imageSize);

  @override
  void paint(Canvas canvas, Size size) {
    if (imageSize.width == 0 || imageSize.height == 0) return;

    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    for (var b in blocks) {
      final rect = Rect.fromLTRB(
        b.rect.left * scaleX,
        b.rect.top * scaleY,
        b.rect.right * scaleX,
        b.rect.bottom * scaleY,
      );

      // Gerçek güven skoru yerine renk mantıklı bir threshold'a göre
      final Color color = b.confidence >= 0.90
          ? Colors.greenAccent
          : b.confidence >= 0.80
              ? Colors.yellowAccent
              : Colors.redAccent;

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawRect(rect, paint);

      // Metin etiketi arka planı
      final textBg = Paint()..color = color.withOpacity(0.75);
      const double labelH = 18;
      canvas.drawRect(
          Rect.fromLTWH(rect.left, rect.top - labelH, 42, labelH), textBg);

      // Güven skoru etiketi
      final tp = TextPainter(
        text: TextSpan(
          text: '${(b.confidence * 100).toInt()}%',
          style: const TextStyle(
            color: Colors.black,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      tp.layout();
      tp.paint(canvas, Offset(rect.left + 2, rect.top - labelH + 2));
    }
  }

  @override
  bool shouldRepaint(covariant OcrBoxPainter oldDelegate) => true;
}
