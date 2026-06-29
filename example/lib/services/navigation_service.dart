import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart';

class NavigationService {
  /// Opens the default map application with walking directions to the [destination].
  ///
  /// Uses a universal Google Maps URL scheme that works on both Android and iOS
  /// (if Google Maps is installed, or falls back to browser).
  Future<void> navigateTo(String destination) async {
    // Use 'google.navigation' intent for direct turn-by-turn on Android
    // Fallback to 'maps/dir' for other platforms or if app not found.
    final Uri directNavUrl = Uri.parse(
      'google.navigation:q=${Uri.encodeComponent(destination)}&mode=w',
    );
    
    final Uri fallbackUrl = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${Uri.encodeComponent(destination)}&travelmode=walking&dir_action=navigate',
    );

    try {
      if (await canLaunchUrl(directNavUrl)) {
         await launchUrl(directNavUrl);
      } else if (await canLaunchUrl(fallbackUrl)) {
         await launchUrl(fallbackUrl, mode: LaunchMode.externalApplication);
      } else {
        debugPrint('Could not launch navigation to $destination');
      }
    } catch (e) {
      debugPrint('Error launching navigation: $e');
    }
  }
}
