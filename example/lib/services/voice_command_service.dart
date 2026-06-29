import 'package:speech_to_text/speech_to_text.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';

class VoiceCommandService extends ChangeNotifier {
  final SpeechToText _speech;

  VoiceCommandService({SpeechToText? speech})
      : _speech = speech ?? SpeechToText();

  bool _isListening = false;
  String _lastWords = '';

  Function(String)? onCommandRecognized;

  bool get isListening => _isListening;
  String get lastWords => _lastWords;

  Future<void> initialize() async {
    var status = await Permission.microphone.status;
    if (!status.isGranted) {
      await Permission.microphone.request();
    }
  }

  Future<void> startListening() async {
    bool available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'notListening' || status == 'done') {
          _isListening = false;
          notifyListeners();
        }
      },
      onError: (errorNotification) {
        _isListening = false;
        notifyListeners();
      },
    );

    if (available) {
      _isListening = true;
      _lastWords = '';
      notifyListeners();

      _speech.listen(
        onResult: (result) {
          _lastWords = result.recognizedWords;
          notifyListeners();

          if (result.finalResult) {
            processCommand(_lastWords);
            stopListening();
          }
        },
        localeId: "tr_TR",
        listenFor: const Duration(seconds: 6),
        pauseFor: const Duration(seconds: 2),
      );
    }
  }

  Future<void> stopListening() async {
    await _speech.stop();
    _isListening = false;
    notifyListeners();
  }

  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  @visibleForTesting
  void processCommand(String text) {
    if (onCommandRecognized == null) return;

    final command = text.toLowerCase().trim();
    if (command.isEmpty) return;

    // Kelime bazlı eşleşme — tam kelime kontrolü
    final words = command.split(RegExp(r'\s+'));
    bool hasWord(String word) => words.any((w) => w == word || w.startsWith(word));
    bool hasExactPhrase(String phrase) => command.contains(phrase);

    // ── Fener ───────────────────────────────────────────────────────
    if (hasWord("fener") && (hasWord("aç") || hasWord("yak") || hasWord("açık"))) {
      onCommandRecognized!("FLASH_ON");
      return;
    }
    if (hasWord("fener") && (hasWord("kapat") || hasWord("söndür") || hasWord("kapalı"))) {
      onCommandRecognized!("FLASH_OFF");
      return;
    }

    // ── Modlar ──────────────────────────────────────────────────────
    if (hasExactPhrase("okuma modu") || hasExactPhrase("okumaya geç") ||
        (hasWord("oku") && !hasWord("okul") && !hasWord("okudu"))) {
      onCommandRecognized!("MODE_READING");
      return;
    }

    if (hasExactPhrase("renk modu") || hasExactPhrase("renge geç") ||
        (hasWord("renk") && (hasWord("modu") || hasWord("moduna") || hasWord("geç")))) {
      onCommandRecognized!("MODE_COLOR");
      return;
    }

    if (hasExactPhrase("yürüme modu") || hasExactPhrase("yürümeye geç") ||
        (hasWord("yürü") && !hasWord("yürüyüş")) || hasWord("gez")) {
      onCommandRecognized!("MODE_WALKING");
      return;
    }

    if (hasExactPhrase("demo modu") || hasWord("demo") || hasExactPhrase("sunum modu")) {
      onCommandRecognized!("MODE_DEMO");
      return;
    }

    // ── Konum ───────────────────────────────────────────────────────
    if (hasExactPhrase("neredeyim") ||
        (hasWord("nerede") && (hasWord("ben") || hasWord("burdayım") || hasWord("şu")))) {
      onCommandRecognized!("CMD_WHERE_AM_I");
      return;
    }

    // ── Tekrar ──────────────────────────────────────────────────────
    if (hasWord("tekrar") || hasWord("yinele") || hasWord("yenile")) {
      onCommandRecognized!("CMD_REPEAT");
      return;
    }

    // ── Son okunan — sadece "ne dedi", "neydi", "hatırla" gibi spesifik ifadeler
    if (hasExactPhrase("ne dedi") || hasWord("neydi") || hasWord("hatırla") ||
        hasExactPhrase("son okunan") || hasExactPhrase("son söylenen")) {
      onCommandRecognized!("CMD_LAST_READ");
      return;
    }

    // ── Durdur / Devam ──────────────────────────────────────────────
    if (hasWord("durdur") || hasWord("bekle") ||
        (hasWord("dur") && words.length <= 2)) {
      onCommandRecognized!("CMD_STOP");
      return;
    }

    if (hasWord("devam") || hasWord("başla") || hasWord("sürdür") || hasWord("devam et")) {
      onCommandRecognized!("CMD_START");
      return;
    }

    // ── Detay ───────────────────────────────────────────────────────
    if (hasWord("detay") || hasWord("ayrıntı")) {
      onCommandRecognized!("TOGGLE_DETAIL");
      return;
    }

    // ── Saat / Tarih ────────────────────────────────────────────────
    if (hasWord("saat") || hasExactPhrase("ne zaman") || hasExactPhrase("saat kaç")) {
      onCommandRecognized!("CMD_TIME");
      return;
    }

    if (hasWord("tarih") || hasExactPhrase("bugün ne") || hasExactPhrase("ayın kaçı") ||
        (hasWord("gün") && hasWord("ne"))) {
      onCommandRecognized!("CMD_DATE");
      return;
    }

    // ── Hız kontrolü ────────────────────────────────────────────────
    if (hasExactPhrase("hızlan") || hasExactPhrase("daha hızlı") || hasExactPhrase("hız artır")) {
      onCommandRecognized!("CMD_SPEED_UP");
      return;
    }
    if (hasExactPhrase("yavaşla") || hasExactPhrase("daha yavaş") || hasExactPhrase("hız azalt")) {
      onCommandRecognized!("CMD_SPEED_DOWN");
      return;
    }

    // ── Yardım ──────────────────────────────────────────────────────
    if (hasWord("yardım") && !hasWord("imdat") && !hasExactPhrase("acil yardım")) {
      onCommandRecognized!("CMD_HELP");
      return;
    }

    // ── Renk tespiti (nesne rengi sorgusu) ──────────────────────────
    if ((hasExactPhrase("bu ne renk") || hasExactPhrase("rengi ne") || hasExactPhrase("hangi renk")) ||
        (hasWord("renk") && !hasWord("modu") && !hasWord("moduna"))) {
      onCommandRecognized!("CMD_DETECT_COLOR");
      return;
    }

    // ── Fiyat ───────────────────────────────────────────────────────
    if (hasExactPhrase("ne kadar") || hasExactPhrase("kaç para") ||
        hasExactPhrase("fiyatı ne") || hasWord("fiyat")) {
      onCommandRecognized!("CMD_READ_PRICE");
      return;
    }

    // ── Nesne Bul ───────────────────────────────────────────────────
    if (hasWord("bul") || (hasWord("nerede") && words.length > 2)) {
      String objectName = command
          .replaceAll("bul", "")
          .replaceAll("lütfen", "")
          .replaceAll("bana", "")
          .replaceAll("şunu", "")
          .replaceAll("nerede", "")
          .replaceAll("bu", "")
          .trim();

      if (objectName.isNotEmpty) {
        onCommandRecognized!("CMD_FIND_OBJECT:$objectName");
        return;
      }
    }

    // ── Arama iptali ────────────────────────────────────────────────
    if (hasExactPhrase("aramayı iptal") || hasExactPhrase("aramayı bitir") ||
        hasExactPhrase("aramayı kapat") ||
        (hasWord("arama") && (hasWord("bitir") || hasWord("kapat") || hasWord("iptal")))) {
      onCommandRecognized!("CMD_CANCEL_SEARCH");
      return;
    }

    // ── SOS / Acil ──────────────────────────────────────────────────
    if (hasWord("imdat") || hasWord("düştüm") || hasWord("acil") ||
        hasExactPhrase("acil yardım") || hasExactPhrase("yardım edin")) {
      onCommandRecognized!("CMD_SOS");
      return;
    }

    // ── Konum SMS (kişi) ────────────────────────────────────────────
    if ((hasWord("konum") && (hasWord("gönder") || hasWord("at") || hasWord("paylaş") || hasWord("yaz"))) ||
        (hasWord("sms") && (hasWord("konum") || hasWord("at") || hasWord("gönder")))) {
      String target = command
          .replaceAll("konum", "")
          .replaceAll("gönder", "")
          .replaceAll("at", "")
          .replaceAll("paylaş", "")
          .replaceAll("sms", "")
          .replaceAll("lütfen", "")
          .replaceAll("bana", "")
          .replaceAll("beni", "")
          .trim();

      if (target.isNotEmpty) {
        onCommandRecognized!("CMD_SEND_LOCATION_SMS:$target");
        return;
      }
    }

    // ── Arama (kişi) ────────────────────────────────────────────────
    if (hasWord("ara") && !hasWord("arama") && !hasWord("aramayı")) {
      String target = command
          .replaceAll("ara", "")
          .replaceAll("lütfen", "")
          .trim();

      if (target.isNotEmpty) {
        onCommandRecognized!("CMD_CALL_CONTACT:$target");
        return;
      }
    }

    // ── Onay / Red ──────────────────────────────────────────────────
    if (hasWord("evet") || hasWord("onaylıyorum") || hasWord("tamam")) {
      onCommandRecognized!("CMD_CONFIRM_YES");
      return;
    }

    if (hasWord("hayır") || hasWord("iptal") || hasWord("vazgeç")) {
      onCommandRecognized!("CMD_CONFIRM_NO");
      return;
    }

    // ── Navigasyon ──────────────────────────────────────────────────
    if (hasWord("git") || hasWord("götür") || hasWord("tarifi") ||
        hasWord("harita") || hasWord("güzergah")) {
      final removeWords = [
        "gitmek istiyorum", "gideceğim", "nasıl giderim",
        "yol tarifi", "tarifi", "lütfen", "bana", "beni",
        "şuraya", "buraya", "götür", "git"
      ];
      String query = command;
      for (var w in removeWords) {
        query = query.replaceAll(w, "");
      }
      query = query.trim();
      if (query.isNotEmpty) {
        onCommandRecognized!("CMD_NAVIGATE:$query");
        return;
      }
    }
  }
}
