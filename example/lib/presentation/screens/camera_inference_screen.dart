//

import 'package:flutter/material.dart';
import 'dart:async'; // For TimeoutException
import '../controllers/camera_inference_controller.dart';
import '../widgets/camera_inference_content.dart';
import '../widgets/camera_inference_overlay.dart';
import '../widgets/camera_controls.dart';
import '../widgets/reading_content.dart';
import '../widgets/threshold_slider.dart';
import 'package:flutter/services.dart'; // For HapticFeedback
import '../../services/voice_command_service.dart'; // Import Service
import '../../services/tts_service.dart'; // Restore TTS Import
import '../widgets/help_dialog.dart'; // Import Help Dialog
import '../../services/navigation_service.dart'; // Import Navigation Service
import '../../services/location_service.dart'; // Import Location Service
import '../../services/color_service.dart'; // Import Color Service
import '../../services/sos_service.dart'; // Import SOS Service
import '../widgets/color_detection_content.dart';
import 'sos_emergency_screen.dart';

class CameraInferenceScreen extends StatefulWidget {
  const CameraInferenceScreen({super.key});

  @override
  State<CameraInferenceScreen> createState() => _CameraInferenceScreenState();
}

class _CameraInferenceScreenState extends State<CameraInferenceScreen> {
  late final CameraInferenceController _yoloController;
  final TtsService _ttsService = TtsService(); 
  final VoiceCommandService _voiceService = VoiceCommandService(); // Voice Service
  final GlobalKey<ReadingContentState> _readingKey = GlobalKey<ReadingContentState>(); // Access Reading Content
  final ColorService _colorService = ColorService(); // Color Service

  int _selectedIndex = 0; 
  String? _pendingCallNumber; // State for pending confirmation

  @override
  void initState() {
    super.initState();
    
    // Initialize YOLO
    _yoloController = CameraInferenceController(ttsService: _ttsService); 
    _yoloController.initialize().catchError((error) {
      if (mounted) _showError('Model Yükleme Hatası', error.toString());
    });

    // Initialize Voice
    _voiceService.initialize();
    _voiceService.onCommandRecognized = _handleVoiceCommand;
    
    // Welcome Message (Delayed slightly to ensure TTS engine is ready)
    Future.delayed(const Duration(seconds: 1), () {
       if (mounted) {
         HapticFeedback.heavyImpact();
         _ttsService.speak("Yürüme Asistanı başlatıldı. Komutlar için 'Yardım' diyebilirsiniz.");
       }
    });
  }

  void _handleVoiceCommand(String command) async {
    HapticFeedback.mediumImpact();
    // Use both print and speak (temporarily for debug if needed, but print is safer)
    debugPrint("🎤 Voice Command Received: $command");
    
    // Un-comment to hear what is recognized if silent
    // _ttsService.speak("Komut: $command"); 

    // Static Commands
    switch (command) {
      case "FLASH_ON":
        if (_selectedIndex == 1) {
           _readingKey.currentState?.toggleFlash(auto: false); 
        } else {
           _yoloController.setFlashMode(true);
           _ttsService.speak("Fener açıldı");
        }
        return;
      case "FLASH_OFF":
         if (_selectedIndex == 1) {
            _readingKey.currentState?.toggleFlash(auto: false);
         } else {
            _yoloController.setFlashMode(false);
            _ttsService.speak("Fener kapatıldı");
         }
         return;
      case "CMD_STOP":
         if (_selectedIndex == 0) _yoloController.pause();
         if (_selectedIndex == 1) _readingKey.currentState?.pause();
         _ttsService.speak("Durduruldu");
         return;
      case "CMD_START":
         if (_selectedIndex == 0) _yoloController.resume();
         if (_selectedIndex == 1) _readingKey.currentState?.resume();
         _ttsService.speak("Devam ediliyor");
         return;
      case "MODE_READING":
        _onItemTapped(1);
        return;
      case "MODE_COLOR":
        _onItemTapped(2);
        return;
      case "MODE_WALKING":
        _onItemTapped(0);
        return;
      case "MODE_DEMO":
        _onItemTapped(3);
        return;
      case "CMD_SPEED_UP":
        await _ttsService.increaseSpeed();
        return;
      case "CMD_SPEED_DOWN":
        await _ttsService.decreaseSpeed();
        return;
      case "CMD_REPEAT": 
        final last = _ttsService.lastSpoken;
        if (last != null) {
          _ttsService.forceSpeak(last);
        } else {
          _ttsService.speak("Henüz bir şey söylemedim.");
        }
        return;
      case "CMD_LAST_READ":
        final last = _ttsService.lastSpoken;
        if (last != null) {
          _ttsService.forceSpeak("En son şunu söyledim: $last");
        } else {
          _ttsService.speak("Henüz bir şey okumadım.");
        }
        return;
      case "TOGGLE_TURBO":
         return;
      case "TOGGLE_DETAIL":
         if (_selectedIndex == 0) _yoloController.toggleDetailLevel();
         if (_selectedIndex == 1) _ttsService.speak("Detay modu sadece yürüme modunda aktif");
         return;
      case "CMD_TIME":
         final now = DateTime.now();
         _ttsService.speak("Saat ${now.hour} ${now.minute}");
         return;
      case "CMD_DATE":
         final now = DateTime.now();
         final listMonths = ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"];
         final listDays = ["Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi", "Pazar"];
         final month = listMonths[now.month - 1];
         final dayName = listDays[now.weekday - 1];
         _ttsService.speak("Bugün ${now.day} $month ${now.year} $dayName");
         return;
      case "CMD_HELP":
         showDialog(
           context: context,
           builder: (context) => HelpDialog(ttsService: _ttsService),
         );
         return;
      case "CMD_WHERE_AM_I":
        _ttsService.speak("Konum alınıyor, lütfen bekleyin.");
        LocationService().getCurrentAddress().then((address) {
            if (address != null) {
              _ttsService.speak("Şu anki konumunuz: $address");
            }
        });
        return;
      case "CMD_CANCEL_SEARCH":
         if (_selectedIndex == 0) {
          _yoloController.settargetObject(null);
         }
         return;
      case "CMD_DETECT_COLOR":
          debugPrint("🎨 Color detection triggered");
          _yoloController.pause(); // 🛑 Stop YOLO to free Camera/GPU resources
          
          await _ttsService.speak("Renk analizi yapılıyor...");
          
          try {
             debugPrint("📸 Attempting to capture smaller frame safely...");
             
             // Use smaller frame (200x200) for much faster processing
             final imageBytes = await _yoloController.captureSmallFrame(200, 200);
             
             debugPrint("📸 Frame captured: ${imageBytes?.length} bytes");

             if (imageBytes != null && imageBytes.isNotEmpty) {
                final colorName = await _colorService.detectColor(imageBytes);
                debugPrint("🎨 Color detected: $colorName");
                
                final objectName = _yoloController.lastCentralLabel;
                if (objectName != null) {
                   // More natural Turkish response: "Bu [nesne] [renk] renkte."
                   await _ttsService.speak("Bu $objectName $colorName renkte.");
                } else {
                   await _ttsService.speak("Bu $colorName renkte.");
                }
             } else {
                debugPrint("❌ Frame was null or empty");
                await _ttsService.speak("Görüntü alınamadı.");
             }
          } on TimeoutException {
             debugPrint("❌ Capture timed out");
             await _ttsService.speak("Kamera yanıt vermiyor.");
          } catch (e) {
             debugPrint("❌ Color Error: $e");
             await _ttsService.speak("Hata oluştu."); 
          } finally {
             _yoloController.resume(); // ▶️ Restart YOLO
          }
          return;
      case "CMD_SOS":
         Navigator.push(
           context,
           MaterialPageRoute(
             builder: (_) => SosEmergencyScreen(ttsService: _ttsService),
           ),
         );
         return;
      case "CMD_CONFIRM_YES":
         if (_pendingCallNumber != null) {
            _ttsService.speak("Aranıyor...");
            SosService().makeCall(_pendingCallNumber!);
            _pendingCallNumber = null;
         }
         return;
      case "CMD_CONFIRM_NO":
         if (_pendingCallNumber != null) {
            _ttsService.speak("Arama iptal edildi.");
            _pendingCallNumber = null;
         }
         return;
      case "CMD_READ_PRICE":
         if (_selectedIndex == 1) {
            _ttsService.speak("Fiyat aranıyor...");
         } else {
            _ttsService.speak("Okuma moduna geçiliyor...");
            _onItemTapped(1);
         }
         return;
    }

    // Dynamic Commands (startsWith)
    if (command.startsWith("CMD_NAVIGATE:")) {
        final rawDestination = command.split(":")[1];
        if (rawDestination.isNotEmpty) {
           final String destLower = rawDestination.toLowerCase().trim();
           String finalQuery = rawDestination;
           String speakLabel = rawDestination;

           // Navigasyon hedefini akıllıca en yakın konumlara eşle (Google Haritalar yürüyüş modu için)
           if (destLower.contains("eczane") || destLower.contains("eczaneye")) {
             finalQuery = "en yakın eczane";
             speakLabel = "En yakın eczane";
           } else if (destLower.contains("hastane") || destLower.contains("hastaneye") || destLower.contains("acil") || destLower.contains("doktor")) {
             finalQuery = "en yakın hastane";
             speakLabel = "En yakın hastane";
           } else if (destLower.contains("bim") || destLower.contains("bime")) {
             finalQuery = "en yakın BİM market";
             speakLabel = "En yakın BİM market";
           } else if (destLower.contains("a101") || destLower.contains("a101e") || destLower.contains("a 101")) {
             finalQuery = "en yakın A101 market";
             speakLabel = "En yakın A101 market";
           } else if (destLower.contains("şok") || destLower.contains("şoka") || destLower.contains("sok") || destLower.contains("soka")) {
             finalQuery = "en yakın ŞOK market";
             speakLabel = "En yakın ŞOK market";
           } else if (destLower.contains("market") || destLower.contains("markete") || destLower.contains("bakkal")) {
             finalQuery = "en yakın market";
             speakLabel = "En yakın market";
           }

           _ttsService.speak("$speakLabel için rota oluşturuluyor");
           NavigationService().navigateTo(finalQuery);
        } else {
           _ttsService.speak("Nereye gitmek istediğinizi anlayamadım.");
        }
    } else if (command.startsWith("CMD_FIND_OBJECT:")) {
        final objectName = command.split(":")[1];
        if (_selectedIndex == 0) {
           _yoloController.settargetObject(objectName);
        } else {
           _ttsService.speak("Nesne arama sadece yürüme modunda çalışır.");
        }
    } else if (command.startsWith("CMD_CALL_CONTACT:")) {
       final rawTarget = command.split(":")[1].toLowerCase();
       String target = rawTarget;
       if (target.endsWith("i") || target.endsWith("ı") || target.endsWith("u") || target.endsWith("ü")) {
          target = target.substring(0, target.length - 1); 
       }
       if (target.endsWith("m")) { 
          // "annem", "babam" is fine. 
       } else if (target == "anne") { target = "annem"; }
       else if (target == "baba") { target = "babam"; }
       
       _pendingCallNumber = target;
       _ttsService.speak("$target aranacak. Onaylıyor musunuz?");
    } else if (command.startsWith("CMD_SEND_LOCATION_SMS:")) {
        final rawTarget = command.split(":")[1].toLowerCase();
        String target = rawTarget;
        if (target.endsWith("e") || target.endsWith("a")) {
           target = target.substring(0, target.length - 1); 
        }
        if (target.endsWith("i") || target.endsWith("ı") || target.endsWith("u") || target.endsWith("ü")) {
           target = target.substring(0, target.length - 1); 
        }
        if (target.endsWith("m")) {
           // "annem", "babam" is fine.
        } else if (target == "anne") { target = "annem"; }
        else if (target == "baba") { target = "babam"; }

        _ttsService.speak("$target için konum bilgisi alınıyor.");
        SosService().sendLocationSms(
           target,
           onStatusUpdate: (status) {
             _ttsService.speak(status);
           },
         );
    }
  }

  @override
  void dispose() {
    _yoloController.dispose();
    _voiceService.dispose();
    _ttsService.dispose();
    super.dispose();
  }

  bool _isSwitching = false; // Prevents camera conflict

  void _onItemTapped(int index) async {
    if (_selectedIndex == index || _isSwitching) return;
    
    // Haptic feedback for mode switch
    HapticFeedback.selectionClick();

    // If switching FROM Reading Mode (1) TO YOLO Modes (0, 2, 3), wait for Camera release.
    if (_selectedIndex == 1 && index != 1) {
       setState(() {
         _isSwitching = true;
       });

       _ttsService.speak("Yürüme Modu");
       
       // Give time for ReadingContent to dispose camera
       await Future.delayed(const Duration(milliseconds: 800)); 

       if (!mounted) return;
       setState(() {
         _selectedIndex = index;
         _isSwitching = false;
       });
       // Force Camera Restart
       _yoloController.refreshCameraSession();

    } else {
       // Normal switch 
       setState(() {
         _selectedIndex = index;
       });
       if (index == 1) {
         _ttsService.speak("Okuma Modu");
       } else if (index == 2) {
         _ttsService.speak("Renk Modu");
       } else if (index == 3) {
         _ttsService.speak("Demo Modu");
         if (!_yoloController.isDemoMode) _yoloController.toggleDemoMode();
       } else {
         _ttsService.speak("Yürüme Modu"); 
         if (_yoloController.isDemoMode) _yoloController.toggleDemoMode();
       }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Determine content based on index
    Widget content;
    
    if (_isSwitching) {
      content = const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
             CircularProgressIndicator(color: Colors.amber),
             SizedBox(height: 20),
             Text("Kamera başlatılıyor...", style: TextStyle(color: Colors.white, fontSize: 18))
          ],
        )
      );
    } else if (_selectedIndex == 0 || _selectedIndex == 3) {
      // Walking Mode (YOLO)
      final isLandscape =
          MediaQuery.of(context).orientation == Orientation.landscape;
      
      content = ListenableBuilder(
        listenable: _yoloController,
        builder: (context, child) {
          return Stack(
            children: [
              CameraInferenceContent(controller: _yoloController),
              CameraInferenceOverlay(
                controller: _yoloController,
                isLandscape: isLandscape,
              ),
              CameraControls(
                currentZoomLevel: _yoloController.currentZoomLevel,
                isFrontCamera: _yoloController.isFrontCamera,
                activeSlider: _yoloController.activeSlider,
                onZoomChanged: _yoloController.setZoomLevel,
                onSliderToggled: _yoloController.toggleSlider,
                onCameraFlipped: _yoloController.flipCamera,
                isLandscape: isLandscape,
              ),
              ThresholdSlider(
                activeSlider: _yoloController.activeSlider,
                confidenceThreshold: _yoloController.confidenceThreshold,
                iouThreshold: _yoloController.iouThreshold,
                numItemsThreshold: _yoloController.numItemsThreshold,
                onValueChanged: _yoloController.updateSliderValue,
                isLandscape: isLandscape,
              ),
            ],
          );
        },
      );
    } else if (_selectedIndex == 2) {
      // Color Mode
      content = Stack(
         children: [
           CameraInferenceContent(controller: _yoloController),
           ColorDetectionContent(
             controller: _yoloController,
             ttsService: _ttsService,
           ),
         ],
      );
    } else {
      // Reading Mode (OCR)
      content = ReadingContent(
         key: _readingKey,
         ttsService: _ttsService
      );
    }

    return GestureDetector(
      onLongPressStart: (_) {
         HapticFeedback.heavyImpact();
         _voiceService.startListening();
      },
      onLongPressEnd: (_) {
         // Optional: Stop listening immediately or let the timeout handle it.
         // _voiceService.stopListening();
      },
      onHorizontalDragEnd: (details) {
        if (details.primaryVelocity! > 0) {
          if (_selectedIndex == 1) _onItemTapped(0);
        } else if (details.primaryVelocity! < 0) {
           if (_selectedIndex == 0) _onItemTapped(1);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
           children: [
              content,
              
              // 🎤 Microphone Overlay (Visible when listening)
              ListenableBuilder(
                listenable: _voiceService,
                builder: (context, child) {
                   if (!_voiceService.isListening) return const SizedBox.shrink();
                   return Container(
                     color: Colors.black54,
                     child: Center(
                       child: Column(
                         mainAxisSize: MainAxisSize.min,
                         children: [
                           const Icon(Icons.mic, color: Colors.red, size: 80),
                           const SizedBox(height: 10),
                           Text(
                             _voiceService.lastWords.isEmpty ? "Dinleniyor..." : _voiceService.lastWords,
                             style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                             textAlign: TextAlign.center,
                           ),
                         ],
                       ),
                     ),
                   );
                },
              ),
           ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.black,
          items: const <BottomNavigationBarItem>[
            BottomNavigationBarItem(
              icon: Icon(Icons.directions_walk),
              label: 'Yürüme\n(Sola)',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.menu_book),
              label: 'Okuma\n(Sağa)',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.palette),
              label: 'Renk',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.explore),
              label: 'Demo',
            ),
          ],
          currentIndex: _selectedIndex,
          selectedItemColor: Colors.amber[800],
          unselectedItemColor: Colors.grey,
          onTap: _onItemTapped,
          iconSize: 32,
          selectedFontSize: 12,
          unselectedFontSize: 12,
        ),
        floatingActionButton: SizedBox(
          width: 80,
          height: 80,
          child: FloatingActionButton(
            backgroundColor: Colors.blueAccent,
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => HelpDialog(ttsService: _ttsService),
              );
            },
            child: const Icon(Icons.help_outline, size: 50, color: Colors.white),
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      ),
    );
  }

  void _showError(String title, String message) => showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tamam'),
            ),
          ],
        ),
      );
}
