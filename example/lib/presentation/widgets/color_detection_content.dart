import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/color_service.dart';
import '../../services/tts_service.dart';
import '../controllers/camera_inference_controller.dart';
import 'package:flutter/services.dart';

class ColorDetectionContent extends StatefulWidget {
  final CameraInferenceController controller;
  final TtsService ttsService;

  const ColorDetectionContent({
    super.key,
    required this.controller,
    required this.ttsService,
  });

  @override
  State<ColorDetectionContent> createState() => _ColorDetectionContentState();
}

class _ColorDetectionContentState extends State<ColorDetectionContent>
    with SingleTickerProviderStateMixin {
  final ColorService _colorService = ColorService();

  ColorAnalysisResult? _lastResult;
  bool _isDetecting = false;
  bool _isContinuous = false;
  Timer? _continuousTimer;

  // Animasyon
  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _continuousTimer?.cancel();
    super.dispose();
  }

  // Tek seferlik renk tespiti
  Future<void> _detectOnce() async {
    if (_isDetecting) return;
    setState(() {
      _isDetecting = true;
    });

    HapticFeedback.mediumImpact();
    await widget.ttsService.speak('Renk analizi yapılıyor');

    try {
      final imageBytes =
          await widget.controller.captureSmallFrame(300, 300);
      if (imageBytes != null && imageBytes.isNotEmpty) {
        final result = await _colorService.detectColorFull(imageBytes);
        if (mounted) {
          setState(() => _lastResult = result);
        }
        await widget.ttsService.speak('Bu renk ${result.colorName}');
        HapticFeedback.heavyImpact();
      } else {
        await widget.ttsService.speak('Görüntü alınamadı');
      }
    } catch (e) {
      await widget.ttsService.speak('Renk algılama hatası');
    } finally {
      if (mounted) setState(() => _isDetecting = false);
    }
  }

  // Sürekli mod: 3 saniyede bir otomatik analiz
  void _toggleContinuous() {
    setState(() => _isContinuous = !_isContinuous);

    if (_isContinuous) {
      widget.ttsService.speak('Sürekli renk modu açık');
      _continuousTimer =
          Timer.periodic(const Duration(seconds: 3), (_) => _detectOnce());
    } else {
      _continuousTimer?.cancel();
      widget.ttsService.speak('Sürekli renk modu kapalı');
    }
  }

  // Detected color'ı Color nesnesine çevir (önizleme için)
  Color _resultToColor(ColorAnalysisResult r) =>
      Color.fromRGBO(r.r, r.g, r.b, 1.0);

  @override
  Widget build(BuildContext context) {
    final Color previewColor =
        _lastResult != null ? _resultToColor(_lastResult!) : Colors.grey[800]!;
    final bool hasResult = _lastResult != null;

    return Container(
      color: Colors.black.withOpacity(0.65),
      width: double.infinity,
      height: double.infinity,
      child: SafeArea(
        child: Column(
          children: [
            // ── Başlık ──────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'RENK ALGILAMA',
                style: TextStyle(
                  color: Colors.amber[300],
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3,
                ),
              ),
            ),

            // ── Hedef Halka + Renk Önizleme ─────────────────────
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Gerçek renk önizleme kutusu
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 600),
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        color: previewColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: hasResult
                              ? previewColor.computeLuminance() > 0.5
                                  ? Colors.black54
                                  : Colors.white54
                              : Colors.amber,
                          width: 4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: previewColor.withOpacity(0.5),
                            blurRadius: 30,
                            spreadRadius: 8,
                          ),
                        ],
                      ),
                      child: _isDetecting
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                            )
                          : null,
                    ),

                    const SizedBox(height: 18),

                    // Kamera hedef halkası (dokunmatik buton)
                    GestureDetector(
                      onTap: _isDetecting ? null : _detectOnce,
                      child: ScaleTransition(
                        scale: _pulseAnim,
                        child: Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _isContinuous
                                  ? Colors.greenAccent
                                  : Colors.amber,
                              width: 3,
                            ),
                            color: _isDetecting
                                ? Colors.amber.withOpacity(0.15)
                                : Colors.transparent,
                          ),
                          child: Icon(
                            Icons.colorize,
                            size: 36,
                            color:
                                _isContinuous ? Colors.greenAccent : Colors.amber,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),
                    Text(
                      _isDetecting
                          ? 'Analiz ediliyor...'
                          : 'Taramak için dokunun',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),

            // ── Sonuç Paneli ─────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                children: [
                  // Renk ismi
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    child: Text(
                      hasResult
                          ? _lastResult!.colorName.toUpperCase()
                          : '---',
                      key: ValueKey(_lastResult?.colorName),
                      style: TextStyle(
                        color: hasResult ? previewColor : Colors.white38,
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        shadows: const [
                          Shadow(blurRadius: 8, color: Colors.black),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  // HSL + RGB değerleri
                  if (hasResult)
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        _InfoChip(
                          label: _lastResult!.hslDisplay,
                          icon: Icons.tune,
                          color: Colors.amberAccent,
                        ),
                        _InfoChip(
                          label: _lastResult!.rgbDisplay,
                          icon: Icons.circle,
                          color: Colors.greenAccent,
                        ),
                      ],
                    ),

                  const SizedBox(height: 14),

                  // Sürekli mod butonu
                  GestureDetector(
                    onTap: _toggleContinuous,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 12),
                      decoration: BoxDecoration(
                        color: _isContinuous
                            ? Colors.green[800]
                            : Colors.grey[800],
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: _isContinuous
                              ? Colors.greenAccent
                              : Colors.grey[600]!,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isContinuous
                                ? Icons.stop_circle_outlined
                                : Icons.play_circle_outline,
                            color: _isContinuous
                                ? Colors.greenAccent
                                : Colors.white70,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isContinuous
                                ? 'Sürekli Modu Durdur'
                                : 'Sürekli Mod',
                            style: TextStyle(
                              color: _isContinuous
                                  ? Colors.greenAccent
                                  : Colors.white70,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Küçük bilgi etiketi
class _InfoChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _InfoChip({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
