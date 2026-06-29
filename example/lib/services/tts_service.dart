import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  final FlutterTts _tts;

  final List<String> _history = [];

  // Konuşma hızı: 0.3 (yavaş) - 1.0 (hızlı), varsayılan 0.5
  double _speechRate = 0.5;
  double get speechRate => _speechRate;

  TtsService({FlutterTts? tts}) : _tts = tts ?? FlutterTts() {
    _initialize();
  }

  void _initialize() {
    _tts.setLanguage("tr-TR");
    _tts.setSpeechRate(_speechRate);
    _tts.setPitch(1.0);
    _tts.setVolume(1.0);
    _tts.awaitSpeakCompletion(true);
  }

  String? get lastSpoken => _history.isNotEmpty ? _history.last : null;

  /// Konuşma hızını değiştir (0.3 yavaş — 1.0 hızlı)
  Future<void> setSpeechRate(double rate) async {
    _speechRate = rate.clamp(0.3, 1.0);
    await _tts.setSpeechRate(_speechRate);
  }

  /// Hızı bir adım artır
  Future<void> increaseSpeed() async {
    await setSpeechRate(_speechRate + 0.1);
    await forceSpeak("Hız artırıldı");
  }

  /// Hızı bir adım azalt
  Future<void> decreaseSpeed() async {
    await setSpeechRate(_speechRate - 0.1);
    await forceSpeak("Hız azaltıldı");
  }

  Future<void> speak(String text) async {
    if (text.isEmpty) return;

    if (_history.isEmpty || _history.last != text) {
      _history.add(text);
      if (_history.length > 10) _history.removeAt(0);
    }

    await _tts.speak(text);
  }

  Future<void> stop() async {
    await _tts.stop();
  }

  /// Mevcut sesi keserek hemen konuşur
  Future<void> forceSpeak(String text) async {
    await stop();
    await speak(text);
  }

  Future<void> dispose() async {
    await _tts.stop();
  }
}
