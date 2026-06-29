import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';

class UserLocation {
  final double latitude;
  final double longitude;
  final String? address;

  UserLocation({required this.latitude, required this.longitude, this.address});
}

class LocationService {
  /// Gets the current coordinates and resolved address.
  Future<UserLocation?> getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint("Location service disabled");
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint("Location permission denied");
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint("Location permission denied forever");
        return null;
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      String? address;
      try {
        List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );

        if (placemarks.isNotEmpty) {
          Placemark place = placemarks.first;
          String addr = "";
          if (place.thoroughfare != null && place.thoroughfare!.isNotEmpty) {
             addr += "${place.thoroughfare}, ";
          }
          if (place.subLocality != null && place.subLocality!.isNotEmpty) {
             addr += "${place.subLocality}, ";
          }
          if (place.subThoroughfare != null && place.subThoroughfare!.isNotEmpty) {
             addr += "No: ${place.subThoroughfare}, ";
          }
          if (place.administrativeArea != null) {
             addr += place.administrativeArea!;
          }
          address = addr.isEmpty ? null : addr;
        }
      } catch (e) {
        debugPrint("Geocoding failed: $e");
      }

      return UserLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        address: address,
      );
    } catch (e) {
      debugPrint("Error getting current location: $e");
      return null;
    }
  }

  /// Gets the current address as a readable string.
  /// Returns null if location is disabled or permission denied.
  Future<String?> getCurrentAddress() async {
    try {
      // 1. Check permissions
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return "Konum servisi kapalı.";
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return "Konum izni reddedildi.";
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return "Konum izni kalıcı olarak reddedildi.";
      }

      // 2. Get Position
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      // 3. Reverse Geocode
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        // Format: Mahalle, Cadde/Sokak, No, İlçe, İl
        String address = "";
        if (place.thoroughfare != null && place.thoroughfare!.isNotEmpty) {
           address += "${place.thoroughfare}, ";
        }
        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
           address += "${place.subLocality}, ";
        }
        // House number often in subThoroughfare
        if (place.subThoroughfare != null && place.subThoroughfare!.isNotEmpty) {
           address += "No: ${place.subThoroughfare}, ";
        }
        
        if (place.administrativeArea != null) {
           address += place.administrativeArea!;
        }
        
        return address.isEmpty ? "Adres bulunamadı" : address;
      } else {
        return "Adres bilgisi alınamadı.";
      }
    } catch (e) {
      debugPrint("Location Error: $e");
      return "Konum alınırken hata oluştu.";
    }
  }
}
