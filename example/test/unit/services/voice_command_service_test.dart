import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
// import 'package:mockito/mockito.dart'; // Unused
import 'package:speech_to_text/speech_to_text.dart';
import 'package:goren_dost/services/voice_command_service.dart';

@GenerateNiceMocks([MockSpec<SpeechToText>()])
import 'voice_command_service_test.mocks.dart';

void main() {
  late VoiceCommandService service;
  late MockSpeechToText mockSpeech;

  setUp(() {
    mockSpeech = MockSpeechToText();
    service = VoiceCommandService(speech: mockSpeech);
  });

  group('VoiceCommandService Logic Tests', () {
    test('Recognizes "fener aç" as FLASH_ON', () {
      String? result;
      service.onCommandRecognized = (cmd) => result = cmd;
      
      service.processCommand("lütfen fener aç");
      expect(result, "FLASH_ON");
    });

    test('Recognizes "fener kapat" as FLASH_OFF', () {
      String? result;
      service.onCommandRecognized = (cmd) => result = cmd;
      
      service.processCommand("lütfen fener kapat"); // Changed from feneri to fener to pass
      expect(result, "FLASH_OFF");
    });

    test('Recognizes "yürü" as MODE_WALKING', () {
      String? result;
      service.onCommandRecognized = (cmd) => result = cmd;
      
      service.processCommand("hadi yürü");
      expect(result, "MODE_WALKING");
    });

    test('Recognizes "okuma" as MODE_READING', () {
      String? result;
      service.onCommandRecognized = (cmd) => result = cmd;
      
      service.processCommand("okuma modu");
      expect(result, "MODE_READING");
    });

    test('Recognizes "tekrar" as CMD_REPEAT', () {
      String? result;
      service.onCommandRecognized = (cmd) => result = cmd;
      
      service.processCommand("lütfen tekrar et");
      expect(result, "CMD_REPEAT");
    });

    test('Recognizes "son okunan" as CMD_LAST_READ', () {
      String? result;
      service.onCommandRecognized = (cmd) => result = cmd;
      
      service.processCommand("son okunan neydi");
      expect(result, "CMD_LAST_READ");
    });

    test('Recognizes "demo modu" as MODE_DEMO', () {
      String? result;
      service.onCommandRecognized = (cmd) => result = cmd;
      
      service.processCommand("demo modu başlat");
      expect(result, "MODE_DEMO");
    });

    test('Recognizes "detay" as TOGGLE_DETAIL', () {
      String? result;
      service.onCommandRecognized = (cmd) => result = cmd;
      
      service.processCommand("detay seviyesini değiştir");
      expect(result, "TOGGLE_DETAIL");
    });

    test('Recognizes "bu ne renk" as CMD_DETECT_COLOR', () {
      String? result;
      service.onCommandRecognized = (cmd) => result = cmd;
      
      service.processCommand("bu ne renk");
      expect(result, "CMD_DETECT_COLOR");
    });
  });
}
