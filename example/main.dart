import 'package:flutter/material.dart';
import 'package:akil_yolo/ultralytics_yolo.dart';
import 'package:flutter_tts/flutter_tts.dart'; // Konuşma kütüphanesi eklendi

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Uygulamanın görünen adını değiştirdik
      title: 'Görme Engelli Asistanı', 
      debugShowCheckedModeBanner: false, // Sağ üstteki "Debug" bandını kaldırdık
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const YOLOScreen(),
    );
  }
}

class YOLOScreen extends StatefulWidget {
  const YOLOScreen({super.key});

  @override
  State<YOLOScreen> createState() => _YOLOScreenState();
}

class _YOLOScreenState extends State<YOLOScreen> {
  final FlutterTts flutterTts = FlutterTts(); // Konuşmacı nesnesi
  DateTime? _lastSpokenTime; // Son konuşma zamanını tutar (Spam engellemek için)
  bool _isSpeaking = false; // Şu an konuşuyor mu?

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  // Konuşma ayarlarını yapıyoruz (TÜBİTAK hedefi: Türkçe Sesli Geri Bildirim)
  Future<void> _initTts() async {
    await flutterTts.setLanguage("tr-TR"); // Dili Türkçe yaptık
    await flutterTts.setSpeechRate(0.5); // Konuşma hızı (0.5 normaldir)
    await flutterTts.setPitch(1.0); // Ses tonu
  }

  // 9 Bölgeli Konum Analizi Yapan Fonksiyon [Proje Kaynağı: 8, 24]
  String _konumuBul(Rect box, Size screenSize) {
    double x = box.center.dx; // Nesnenin merkez X noktası
    double y = box.center.dy; // Nesnenin merkez Y noktası
    
    // Ekranı 3'e bölüyoruz (Genişlik ve Yükseklik)
    double w3 = screenSize.width / 3;
    double h3 = screenSize.height / 3;

    String yatay = "Ortada";
    String dikey = "Ortada";

    // Yatay Konum (Sol - Orta - Sağ)
    if (x < w3) {
      yatay = "Solda";
    } else if (x > 2 * w3) {
      yatay = "Sağda";
    }

    // Dikey Konum (Üst - Orta - Alt)
    if (y < h3) {
      dikey = "Yukarıda";
    } else if (y > 2 * h3) {
      dikey = "Aşağıda";
    }

    // Eğer tam ortadaysa sadece "Tam Ortada" desin
    if (yatay == "Ortada" && dikey == "Ortada") {
      return "Tam Karşınızda";
    }

    return "$yatay $dikey"; // Örnek: "Sağda Yukarıda"
  }

  @override
  Widget build(BuildContext context) {
    // Ekran boyutunu alıyoruz (Hesaplama için lazım)
    final Size screenSize = MediaQuery.of(context).size;

    return Scaffold(
      appBar: AppBar(
        // Başlığı senin projenin adıyla değiştirdik
        title: const Text('Nesne Tanıma Asistanı'),
        backgroundColor: Colors.blueAccent,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // 1. KAMERA VE NESNE TANIMA KATMANI
          YOLOView(
            modelPath: 'yolo11n', // Model dosyası
            task: YOLOTask.detect,
            onResult: (results) {
              // Eğer sonuç yoksa veya şu an konuşuyorsa işlem yapma
              if (results.isEmpty) return;

              // Spam koruması: En son 3 saniye önce konuştuysa tekrar konuşsun
              if (_lastSpokenTime != null && 
                  DateTime.now().difference(_lastSpokenTime!) < const Duration(seconds: 3)) {
                return;
              }

              // En yüksek ihtimalli nesneyi bul (Karmakarışık konuşmasın, en net olanı söylesin)
              final enNetNesne = results.reduce((curr, next) => 
                  curr.confidence > next.confidence ? curr : next);

              // Eğer emin değilse (%50 altı) konuşmasın
              if (enNetNesne.confidence < 0.50) return;

              // Konumu Hesapla
              String konumMetni = _konumuBul(enNetNesne.rect, screenSize);
              
              // Nesne ismini al (labels.txt dosyasından Türkçe gelecek)
              String nesneIsmi = enNetNesne.className;

              // Cümleyi oluştur: "Sağ üstte, Sandalye"
              String soylenecekMetin = "$konumMetni, $nesneIsmi";

              // Konuş! 🗣️
              flutterTts.speak(soylenecekMetin);
              
              // Son konuşma zamanını kaydet
              _lastSpokenTime = DateTime.now();
            },
          ),
          
          // 2. ARAYÜZ TEMİZLİĞİ (Ekranda yazı olmasın dedin)
          // Buraya hiçbir yazı eklemiyorum, sadece kamera görüntüsü olacak.
        ],
      ),
    );
  }
}
