import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../../services/sos_service.dart';
import '../../services/tts_service.dart';
import '../../services/location_service.dart';

class SosEmergencyScreen extends StatefulWidget {
  final TtsService ttsService;

  const SosEmergencyScreen({super.key, required this.ttsService});

  @override
  State<SosEmergencyScreen> createState() => _SosEmergencyScreenState();
}

class _SosEmergencyScreenState extends State<SosEmergencyScreen> {
  int _countdown = 3;
  Timer? _timer;
  final SosService _sosService = SosService();
  bool _isLocating = false;
  bool _isCountdownActive = true;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    widget.ttsService.speak('Acil durum modu aktif edildi. 3 saniye içinde 112 aranacak. İptal etmek için ekranın en üstündeki iptal kartına çift dokunun.');
    HapticFeedback.heavyImpact();

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 1) {
        setState(() {
          _countdown--;
        });
        HapticFeedback.heavyImpact();
      } else {
        _timer?.cancel();
        setState(() {
          _isCountdownActive = false;
        });
        _callEmergency('112');
      }
    });
  }

  void _cancelSos() {
    if (_timer != null && _timer!.isActive) {
      _timer?.cancel();
      setState(() {
        _isCountdownActive = false;
      });
      widget.ttsService.speak('Otomatik acil arama iptal edildi. Menüden arama veya konum gönderme yapabilirsiniz.');
    } else {
      widget.ttsService.speak('Geri dönülüyor.');
      Navigator.pop(context);
    }
  }

  void _callEmergency(String numberOrName) {
    _timer?.cancel();
    setState(() {
      _isCountdownActive = false;
    });
    
    // Announce call action
    String speakLabel = numberOrName;
    if (numberOrName == '112') {
      speakLabel = 'Ambulans 112';
    } else if (numberOrName == '155') {
      speakLabel = 'Polis 155';
    } else if (numberOrName == '110') {
      speakLabel = 'İtfaiye 110';
    }
    
    widget.ttsService.speak('$speakLabel aranıyor.');
    _sosService.makeCall(numberOrName);
  }

  void _sendLocationSms(String name) async {
    _timer?.cancel();
    setState(() {
      _isCountdownActive = false;
      _isLocating = true;
    });
    
    String speakName = name;
    if (name == 'annem') {
      speakName = 'Annem';
    } else if (name == 'babam') {
      speakName = 'Babam';
    } else if (name == 'yakinim') {
      speakName = 'Yakınım';
    }

    widget.ttsService.speak("$speakName için konum tespiti başlatıldı. Lütfen bekleyin.");

    // Fetch coordinates and address
    UserLocation? location = await LocationService().getCurrentLocation();
    
    setState(() {
      _isLocating = false;
    });

    if (location == null) {
      widget.ttsService.speak("Konum alınamadı.");
    } else {
      widget.ttsService.speak("Konum başarıyla tespit edildi.");
    }

    await _sosService.sendLocationSms(
      name,
      preloadedLocation: location,
      onStatusUpdate: (status) {
        widget.ttsService.speak(status);
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[950],
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.warning_rounded,
                        size: 70,
                        color: Colors.redAccent,
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'ACİL YARDIM',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 2,
                        ),
                      ),
                      if (_isCountdownActive) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Otomatik aramaya $_countdown saniye...',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                      const SizedBox(height: 25),
                      
                      // 1. İPTAL KARTI
                      _buildEmergencyCard(
                        title: _isCountdownActive ? 'OTOMATİK ARAMAYI İPTAL ET' : 'GERİ DÖN',
                        actionPhrase: _isCountdownActive 
                            ? 'Otomatik aramayı iptal etmek için çift dokunun.' 
                            : 'Giriş ekranına geri dönmek için çift dokunun.',
                        icon: Icons.cancel,
                        color: Colors.red[900]!,
                        onDoubleTap: _cancelSos,
                      ),
                      
                      const SizedBox(height: 15),
                      _buildSectionHeader('ACİL SERVİSLER (ARAMA)'),
                      
                      _buildEmergencyCard(
                        title: 'Ambulans (112)',
                        actionPhrase: 'Ambulansı aramak için çift dokunun.',
                        icon: Icons.local_hospital,
                        color: Colors.red[700]!,
                        onDoubleTap: () => _callEmergency('112'),
                      ),
                      _buildEmergencyCard(
                        title: 'Polis (155)',
                        actionPhrase: 'Polisi aramak için çift dokunun.',
                        icon: Icons.local_police,
                        color: Colors.blue[800]!,
                        onDoubleTap: () => _callEmergency('155'),
                      ),
                      _buildEmergencyCard(
                        title: 'İtfaiye (110)',
                        actionPhrase: 'İtfaiyeyi aramak için çift dokunun.',
                        icon: Icons.fire_truck,
                        color: Colors.orange[800]!,
                        onDoubleTap: () => _callEmergency('110'),
                      ),
                      
                      const SizedBox(height: 20),
                      _buildSectionHeader('KİŞİLERİM (ARAMA)'),
                      
                      _buildEmergencyCard(
                        title: 'Annemi Ara',
                        actionPhrase: 'Annemi aramak için çift dokunun.',
                        icon: Icons.phone_android,
                        color: Colors.teal[800]!,
                        onDoubleTap: () => _callEmergency('annem'),
                      ),
                      _buildEmergencyCard(
                        title: 'Babamı Ara',
                        actionPhrase: 'Babamı aramak için çift dokunun.',
                        icon: Icons.phone_android,
                        color: Colors.teal[800]!,
                        onDoubleTap: () => _callEmergency('babam'),
                      ),
                      _buildEmergencyCard(
                        title: 'Yakınımı Ara',
                        actionPhrase: 'Yakınımı aramak için çift dokunun.',
                        icon: Icons.people,
                        color: Colors.teal[800]!,
                        onDoubleTap: () => _callEmergency('yakinim'),
                      ),
                      
                      const SizedBox(height: 20),
                      _buildSectionHeader('KİŞİLERİM (KONUM SMS GÖNDER)'),
                      
                      _buildEmergencyCard(
                        title: 'Anneme Konum SMS\'i Gönder',
                        actionPhrase: 'Anneme konumumu kısa mesaj olarak göndermek için çift dokunun.',
                        icon: Icons.share_location,
                        color: Colors.indigo[800]!,
                        onDoubleTap: () => _sendLocationSms('annem'),
                      ),
                      _buildEmergencyCard(
                        title: 'Babama Konum SMS\'i Gönder',
                        actionPhrase: 'Babama konumumu kısa mesaj olarak göndermek için çift dokunun.',
                        icon: Icons.share_location,
                        color: Colors.indigo[800]!,
                        onDoubleTap: () => _sendLocationSms('babam'),
                      ),
                      _buildEmergencyCard(
                        title: 'Yakınıma Konum SMS\'i Gönder',
                        actionPhrase: 'Yakınıma konumumu kısa mesaj olarak göndermek için çift dokunun.',
                        icon: Icons.share_location,
                        color: Colors.indigo[800]!,
                        onDoubleTap: () => _sendLocationSms('yakinim'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            
            // 🔄 Loading overlay during location fetching
            if (_isLocating)
              Container(
                color: Colors.black87,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Colors.indigo),
                      const SizedBox(height: 24),
                      const Text(
                        'Konum Bilgisi Alınıyor...',
                        style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Lütfen bekleyin',
                        style: TextStyle(color: Colors.grey[400], fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        widget.ttsService.speak("$title bölümü");
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 15,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmergencyCard({
    required String title,
    required String actionPhrase,
    required IconData icon,
    required Color color,
    required VoidCallback onDoubleTap,
  }) {
    return Card(
      color: color,
      margin: const EdgeInsets.symmetric(vertical: 6.0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      elevation: 4,
      child: InkWell(
        borderRadius: BorderRadius.circular(16.0),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.ttsService.speak(actionPhrase);
        },
        onDoubleTap: () {
          HapticFeedback.heavyImpact();
          onDoubleTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 18.0),
          child: Row(
            children: [
              Icon(icon, size: 36, color: Colors.white),
              const SizedBox(width: 18),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white54, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}
