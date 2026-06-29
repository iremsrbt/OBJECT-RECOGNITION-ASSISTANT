import 'package:flutter/material.dart';
import '../../services/tts_service.dart';

class HelpDialog extends StatefulWidget {
  final TtsService ttsService;

  const HelpDialog({super.key, required this.ttsService});

  @override
  State<HelpDialog> createState() => _HelpDialogState();
}

class _HelpDialogState extends State<HelpDialog> {
  @override
  void initState() {
    super.initState();
    _announceHelp();
  }

  Future<void> _announceHelp() async {
    await Future.delayed(const Duration(milliseconds: 500));
    await widget.ttsService.speak(
      "Yardım Menüsü. Kullanabileceğiniz sesli komutlar: "
      "Fener aç, Fener kapat, Yürü, Okuma modu, Renk modu, Durdur, Devam et, "
      "Hızlan veya Yavaşla. Daha fazlası için ekrana bakın."
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: "Yardım Menüsü",
      focused: true,
      child: Dialog(
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: Colors.black.withOpacity(0.95), // High contrast bg
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              const Center(
                child: Text(
                  "SESLİ KOMUTLAR",
                  style: TextStyle(
                    color: Colors.yellow, // High contrast
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Commands List
              _buildCommandItem("🔦 Feneri Aç/Kapat", "Ortamı aydınlatır"),
              _buildCommandItem("🕒 Saat / Tarih", "Zamanı ve tarihi söyler"),
              _buildCommandItem("🚶 Yürü", "Yürüme moduna geçer"),
              _buildCommandItem("📖 Okuma Modu", "Metin okuma modunu açar"),
              _buildCommandItem("🎨 Renk Modu", "Renk algılama moduna geçer"),
              _buildCommandItem("📍 Neredeyim?", "Bulunduğunuz tam adresi söyler"),
              _buildCommandItem("🗺️ [Konum]a git", "Google Haritalar ile rota oluşturur"),
              _buildCommandItem("🔍 [Nesne] bul", "Kamerada belirli bir nesneyi arar"),
              _buildCommandItem("🎨 Bu ne renk?", "Objenin rengini söyler"),
              _buildCommandItem("💰 Bu ne kadar?", "Para veya fiyatı okur"),
              _buildCommandItem("🆘 İmdat / Acil", "Acil durum ekranını açar"),
              _buildCommandItem("🔄 Tekrar Et", "Son söyleneni tekrar okur"),
              _buildCommandItem("💬 Son Okunan", "Hafızadaki son cümleyi söyler"),
              _buildCommandItem("⚡ Hızlan / Yavaşla", "Konuşma hızını ayarlar"),
              _buildCommandItem("🔍 Detay", "Basit/Detaylı mod arasında geçer"),
              _buildCommandItem("⏸️ Durdur / Devam", "Taramayı duraklatır/başlatır"),

              const SizedBox(height: 24),
              
              // Close Button (Large area)
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    "KAPAT",
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommandItem(String command, String description) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.only(top: 10, right: 12),
            decoration: const BoxDecoration(
              color: Colors.yellow,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  command,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
