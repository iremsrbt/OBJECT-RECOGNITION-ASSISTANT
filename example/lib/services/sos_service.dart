import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'location_service.dart';

class SosService {
  static const _channel = MethodChannel('com.ultralytics.yolo.example/sms');

  // Configurable contacts.
  // In a real app, these would be loaded from SharedPreferences or a database.
  final Map<String, String> contacts = {
    "112": "112",
    "polis": "155",
    "ambulans": "112",
    "itfaiye": "110",
    "babam": "05320000000", // Example
    "annem": "05330000000", // Example
    "kardeşim": "05550000000", // Example
  };

  Future<void> makeCall(String numberOrName) async {
    // Check if it's a name, get number
    String number = contacts[numberOrName.toLowerCase()] ?? numberOrName;
    
    // Simple validation (digits check could be added)
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: number,
    );
    
    try {
      // Direct launch without canLaunchUrl which is flaky on Android 11+
      final bool launched = await launchUrl(launchUri);
      if (!launched) {
         debugPrint("Could not launch call. Trying fallback...");
         await launchUrl(launchUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint("Call Error: $e");
    }
  }

  Future<void> sendLocationSms(
    String numberOrName, {
    UserLocation? preloadedLocation,
    Function(String)? onStatusUpdate,
  }) async {
    // Check if it's a name, get number
    String number = contacts[numberOrName.toLowerCase()] ?? numberOrName;

    // Check permission
    var status = await Permission.sms.status;
    if (!status.isGranted) {
      status = await Permission.sms.request();
      if (!status.isGranted) {
        onStatusUpdate?.call("SMS gönderme izni verilmedi. Mesaj uygulaması açılıyor.");
        await _fallbackSmsLaunch(number, preloadedLocation);
        return;
      }
    }

    UserLocation? location = preloadedLocation;
    if (location == null) {
      location = await LocationService().getCurrentLocation();
    }

    String message = "Acil Durum! Yardıma ihtiyacım var.";
    if (location != null) {
      message += "\nKonum bilgilerim:";
      if (location.address != null) {
        message += "\nAdres: ${location.address}";
      }
      message += "\nHarita: https://maps.google.com/?q=${location.latitude},${location.longitude}";
    } else {
      message += "\nKonum bilgisine ulaşılamadı.";
    }

    try {
      onStatusUpdate?.call("Konum SMS olarak otomatik gönderiliyor...");
      await _channel.invokeMethod('sendSMS', {
        'phoneNumber': number,
        'message': message,
      });
      onStatusUpdate?.call("Konum bilgisi SMS ile başarıyla gönderildi.");
    } catch (e) {
      debugPrint("Direct SMS Error: $e. Using fallback launcher.");
      onStatusUpdate?.call("Otomatik gönderim başarısız oldu. Mesaj uygulaması açılıyor.");
      await _fallbackSmsLaunch(number, location);
    }
  }

  Future<void> _fallbackSmsLaunch(String number, UserLocation? location) async {
    String message = "Acil Durum! Yardıma ihtiyacım var.";
    if (location != null) {
      message += "\nKonum bilgilerim:";
      if (location.address != null) {
        message += "\nAdres: ${location.address}";
      }
      message += "\nHarita: https://maps.google.com/?q=${location.latitude},${location.longitude}";
    } else {
      message += "\nKonum bilgisine ulaşılamadı.";
    }

    final Uri smsUri = Uri(
      scheme: 'sms',
      path: number,
      queryParameters: <String, String>{
        'body': message,
      },
    );

    try {
      final bool launched = await launchUrl(smsUri);
      if (!launched) {
         await launchUrl(smsUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint("Fallback SMS Launch Error: $e");
    }
  }
}
