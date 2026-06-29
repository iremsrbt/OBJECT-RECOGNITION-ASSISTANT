import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:goren_dost/services/tts_service.dart';

@GenerateNiceMocks([MockSpec<FlutterTts>()])
import 'tts_service_test.mocks.dart';

void main() {
  late TtsService service;
  late MockFlutterTts mockTts;

  setUp(() {
    mockTts = MockFlutterTts();
    service = TtsService(tts: mockTts);
  });

  group('TtsService Tests', () {
    test('Initialization sets language and rate', () {
       // Initialization happens in constructor.
       // We verify that the setters were called on the mock.
       verify(mockTts.setLanguage("tr-TR")).called(1);
       verify(mockTts.setSpeechRate(0.5)).called(1);
       verify(mockTts.awaitSpeakCompletion(true)).called(1);
    });

    test('speak() calls flutter_tts speak', () async {
      await service.speak("Merhaba");
      verify(mockTts.speak("Merhaba")).called(1);
    });

    test('stop() calls flutter_tts stop', () async {
      await service.stop();
      verify(mockTts.stop()).called(1);
    });
  });
}
