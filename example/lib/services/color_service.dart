import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Renk analizi sonucu — isim ve gerçek HSL/RGB değerleriyle birlikte
class ColorAnalysisResult {
  final String colorName;
  final int hue;
  final double saturation;
  final double lightness;
  final int r;
  final int g;
  final int b;

  const ColorAnalysisResult({
    required this.colorName,
    required this.hue,
    required this.saturation,
    required this.lightness,
    required this.r,
    required this.g,
    required this.b,
  });

  String get hslDisplay =>
      'H:${hue}° S:${(saturation * 100).toStringAsFixed(0)}% L:${(lightness * 100).toStringAsFixed(0)}%';

  String get rgbDisplay => 'R:$r G:$g B:$b';
}

class ColorService {
  /// Görüntü byte'larını analiz edip dominant rengi döndürür.
  Future<String> detectColor(Uint8List? imageBytes) async {
    if (imageBytes == null) return 'Görüntü alınamadı';
    try {
      final result = await compute(_analyzeColorFull, imageBytes);
      return result.colorName;
    } catch (e) {
      debugPrint('Color Detection Error: $e');
      return 'Renk okunamadı';
    }
  }

  /// Tam analiz — isim + HSL + RGB döndürür.
  Future<ColorAnalysisResult> detectColorFull(Uint8List? imageBytes) async {
    if (imageBytes == null) {
      return const ColorAnalysisResult(
        colorName: 'Görüntü alınamadı',
        hue: 0,
        saturation: 0,
        lightness: 0,
        r: 0,
        g: 0,
        b: 0,
      );
    }
    try {
      return await compute(_analyzeColorFull, imageBytes);
    } catch (e) {
      debugPrint('Color Analysis Error: $e');
      return const ColorAnalysisResult(
        colorName: 'Renk okunamadı',
        hue: 0,
        saturation: 0,
        lightness: 0,
        r: 0,
        g: 0,
        b: 0,
      );
    }
  }

  /// Görüntünün merkez bölgesinden ağırlıklı ortalama renk alır.
  /// Sadece Isolate içinde çalışır (compute ile).
  static ColorAnalysisResult _analyzeColorFull(Uint8List imageBytes) {
    final image = img.decodeImage(imageBytes);
    if (image == null) {
      return const ColorAnalysisResult(
        colorName: 'Görüntü işlenemedi',
        hue: 0,
        saturation: 0,
        lightness: 0,
        r: 0,
        g: 0,
        b: 0,
      );
    }

    // Merkezden %40 alanı analiz et (daha geniş sample)
    final int w = image.width;
    final int imgH = image.height;
    final int cx = w ~/ 2;
    final int cy = imgH ~/ 2;
    // Merkez bölgenin yarıçapı: genişliğin %20'si kadar
    final int rx = (w * 0.20).toInt().clamp(15, 120);
    final int ry = (imgH * 0.20).toInt().clamp(15, 120);

    // Ağırlıklı toplam: merkeze yakın pikseller daha fazla ağırlık taşır
    double rSum = 0, gSum = 0, bSum = 0;
    double totalWeight = 0;

    for (int x = cx - rx; x <= cx + rx; x++) {
      for (int y = cy - ry; y <= cy + ry; y++) {
        if (x < 0 || x >= w || y < 0 || y >= imgH) continue;
        final pixel = image.getPixel(x, y);
        // Merkeze yakınlık ağırlığı (Gaussian benzeri)
        final dx = (x - cx) / rx;
        final dy = (y - cy) / ry;
        final weight = 1.0 - (dx * dx + dy * dy).clamp(0.0, 1.0);
        rSum += pixel.r.toDouble() * weight;
        gSum += pixel.g.toDouble() * weight;
        bSum += pixel.b.toDouble() * weight;
        totalWeight += weight;
      }
    }

    if (totalWeight == 0) {
      return const ColorAnalysisResult(
        colorName: 'Renk tespit edilemedi',
        hue: 0,
        saturation: 0,
        lightness: 0,
        r: 0,
        g: 0,
        b: 0,
      );
    }

    final int r = (rSum / totalWeight).round().clamp(0, 255);
    final int g = (gSum / totalWeight).round().clamp(0, 255);
    final int b = (bSum / totalWeight).round().clamp(0, 255);

    // RGB → HSL dönüşümü
    final double rN = r / 255.0;
    final double gN = g / 255.0;
    final double bN = b / 255.0;

    final double maxC = [rN, gN, bN].reduce((a, b) => a > b ? a : b);
    final double minC = [rN, gN, bN].reduce((a, b) => a < b ? a : b);
    final double delta = maxC - minC;

    final double l = (maxC + minC) / 2.0;
    double s = 0.0;
    double h = 0.0;

    if (delta > 0.001) {
      s = delta / (1.0 - (2.0 * l - 1.0).abs());

      if (maxC == rN) {
        h = ((gN - bN) / delta) % 6.0;
      } else if (maxC == gN) {
        h = (bN - rN) / delta + 2.0;
      } else {
        h = (rN - gN) / delta + 4.0;
      }
      h = h * 60.0;
      if (h < 0) h += 360.0;
    }

    final int hue = h.round() % 360;
    final String colorName = _classifyColor(r, g, b, rN, gN, bN, hue, s, l);

    debugPrint(
        '🎨 ColorService: RGB($r,$g,$b) HSL($hue°, ${(s * 100).toStringAsFixed(0)}%, ${(l * 100).toStringAsFixed(0)}%) → $colorName');

    return ColorAnalysisResult(
      colorName: colorName,
      hue: hue,
      saturation: s,
      lightness: l,
      r: r,
      g: g,
      b: b,
    );
  }

  /// Renk sınıflandırma — gelişletilmiş Türkçe renk paleti
  static String _classifyColor(
    int r, int g, int b,
    double rN, double gN, double bN,
    int hue, double s, double l,
  ) {
    // ── 1. Siyah / Beyaz / Gri (Achromatic) ─────────────────────────────
    if (s < 0.10) {
      if (l < 0.15) return 'Siyah';
      if (l > 0.85) return 'Beyaz';
      if (l < 0.38) return 'Koyu Gri';
      if (l < 0.68) return 'Gri';
      return 'Açık Gri';
    }

    // ── 2. Düşük Doygunluklu / Pastel / Krem / Bej / Gri Tonları ───────
    // Sıcak oda ışığı altında beyaz nesneler sarımsı/turuncumsu görünebilir.
    // Doygunluk düşükse parlaklık durumuna göre doğru sınıflandırma yapıyoruz.
    if (s < 0.22) {
      if (l > 0.85 && s < 0.15) return 'Beyaz';
      if (l > 0.85) return 'Krem';
      if (l > 0.75) {
        if (s < 0.12) return 'Açık Gri';
        if (hue >= 15 && hue < 60) return 'Krem';
        if (hue >= 60 && hue < 150) return 'Açık Yeşil';
        if (hue >= 150 && hue < 250) return 'Açık Mavi';
        if (hue >= 250 && hue < 300) return 'Lavanta';
        return 'Pembe';
      }
      if (l > 0.55) {
        if (s < 0.12) return 'Gri';
        if (hue >= 15 && hue < 60) return 'Bej';
        if (hue >= 60 && hue < 165) return 'Soluk Yeşil';
        if (hue >= 165 && hue < 255) return 'Açık Mavi';
        return 'Gri';
      }
      if (l < 0.18) return 'Siyah';
      if (l < 0.40) {
        if (hue >= 15 && hue < 60) return 'Koyu Kahverengi';
        return 'Koyu Gri';
      }
      // Orta parlaklık (l: 0.40 - 0.55) ve düşük doygunluk
      if (s < 0.12) return 'Gri';
      if (hue >= 15 && hue < 60) return 'Kahverengi';
      return 'Gri';
    }

    // Çok koyu renkler
    if (l < 0.08) return 'Siyah';

    // ── 3. Pembe (öncelikli kontrol) ────────────────────────────────────
    if (rN > gN && rN > bN) {
      if (l > 0.65 && s > 0.20) {
        if (hue < 15 || hue > 340) return 'Pembe';
        if (hue >= 300 && hue <= 340) return 'Pembe';
      }
      if (l > 0.55 && s > 0.30 && (hue < 20 || hue > 330)) return 'Pembe';
    }
    if (hue >= 300 && hue < 345 && l > 0.45) return 'Pembe';
    if (hue >= 345 && l > 0.55 && s > 0.35) return 'Pembe';

    // ── 4. Hue bazlı sınıflandırma ──────────────────────────────────────
    // Kırmızı: 0-10 ve 350-360
    if (hue < 10 || hue >= 350) {
      if (l < 0.25) return 'Koyu Kırmızı';
      if (l > 0.65) return 'Pembe';
      return 'Kırmızı';
    }

    // Kırmızı-Turuncu: 10-20
    if (hue < 20) {
      if (l < 0.35) return 'Kahverengi';
      if (l > 0.75) return 'Şeftali';
      return 'Kırmızımsı Turuncu';
    }

    // Turuncu: 20-42
    if (hue < 42) {
      if (l < 0.30) return 'Koyu Kahverengi';
      if (l < 0.52) return 'Kahverengi';
      if (l > 0.78) {
        if (s < 0.35) return 'Krem';
        return 'Şeftali';
      }
      if (s < 0.35) return 'Bej';
      return 'Turuncu';
    }

    // Sarı-Turuncu / Altın: 42-55
    if (hue < 55) {
      if (l < 0.35) return 'Koyu Kahverengi';
      if (l < 0.50) return 'Altın Sarısı';
      if (s < 0.35) return 'Bej';
      return 'Turuncu Sarı';
    }

    // Sarı: 55-70
    if (hue < 70) {
      if (l < 0.35) return 'Zeytin Yeşili';
      if (s < 0.35) return 'Bej';
      return 'Sarı';
    }

    // Sarı-Yeşil: 70-85
    if (hue < 85) {
      if (l < 0.30) return 'Koyu Yeşil';
      if (s < 0.30) return 'Fıstık Yeşili';
      return 'Limon Sarısı';
    }

    // Yeşil: 85-165
    if (hue < 165) {
      if (l < 0.22) return 'Koyu Yeşil';
      if (l > 0.70) return 'Açık Yeşil';
      if (s < 0.30) return 'Soluk Yeşil';
      return 'Yeşil';
    }

    // Turkuaz / Camgöbeği: 165-195
    if (hue < 195) {
      if (l < 0.30) return 'Koyu Camgöbeği';
      if (l > 0.70) return 'Açık Turkuaz';
      return 'Turkuaz';
    }

    // Açık Mavi / Gök Mavisi: 195-220
    if (hue < 220) {
      if (l < 0.30) return 'Koyu Mavi';
      if (l > 0.70) return 'Gök Mavisi';
      return 'Açık Mavi';
    }

    // Mavi: 220-255
    if (hue < 255) {
      if (l < 0.30) return 'Lacivert';
      if (l < 0.45) return 'Koyu Mavi';
      if (l > 0.70) return 'Açık Mavi';
      return 'Mavi';
    }

    // Mor-Mavi / Indigo: 255-275
    if (hue < 275) {
      if (l < 0.30) return 'Lacivert';
      return 'İndigo';
    }

    // Mor / Violet: 275-310
    if (hue < 310) {
      if (l < 0.25) return 'Koyu Mor';
      if (l > 0.70) return 'Lavanta';
      return 'Mor';
    }

    // Kırmızı-Mor / Magenta: 310-350
    if (hue < 350) {
      if (l > 0.70) return 'Pembe';
      if (l < 0.30) return 'Koyu Mor';
      return 'Fuşya';
    }

    // Varsayılan
    return 'Belirsiz';
  }
}
