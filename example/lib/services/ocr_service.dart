import 'dart:ui';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrBlockData {
  final String text;
  final Rect rect;
  final double confidence;
  OcrBlockData(this.text, this.rect, this.confidence);
}

class OcrResult {
  final String text;
  final double avgBlockHeightRatio;
  final int blockCount;
  final String? productName;
  final String? price;
  final List<OcrBlockData> blocksData;

  OcrResult(this.text, this.avgBlockHeightRatio, this.blockCount, {this.productName, this.price, this.blocksData = const []});
}

class OcrService {
  final TextRecognizer _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
  
  // Regex Definitions
  final RegExp _priceRegex = RegExp(r'(\d+[\s.,]*\d{0,2})\s*(TLV|TL|T|tl|kr|lira|Lira|t|₺)');
  final RegExp _moneyRegex = RegExp(r'\b(5|10|20|50|100|200)\b');
  final RegExp _junkRegex = RegExp(r'\b(SKT|TETT|URT|P\.No|Parti|Net|Menşei|Kg|Gr|Adet|Tarih|Kod|Gıda|San)\b', caseSensitive: false);
  final RegExp _dateRegex = RegExp(r'\b\d{1,2}[./-]\d{1,2}[./-]\d{2,4}\b'); 
  // Nuke Regex: Matches "A123", "123B", or long numbers "123456"
  final RegExp _nukeRegex = RegExp(r'(\b[A-Z]+\d{3,}\b)|(\b\d{3,}[A-Z]+\b)|(\b\d{5,}\b)');

  Future<OcrResult?> processImage(InputImage inputImage) async {
    try {
      final RecognizedText recognizedText = await _textRecognizer.processImage(inputImage);
      if (recognizedText.blocks.isEmpty) return null;

      // Calculate AVG Height for Distance Guidance
      double totalHeight = 0;
      int count = 0;
      // Image height assumed from blocks constraints or passed meta? 
      // Rect coordinates are absolute. We need relative to image size if possible.
      // Since we don't have easy access to image size here without passing it, 
      // we will use the bounding box height related to the layout or just raw pixels.
      // Better: Pass image size to processImage? 
      // For now, let's assume we return raw height avg and handle logic elsewhere 
      // OR we just return the raw average height.
      
      // Actually, let's approximate: 
      // If text is huge, height is large. If text is small, height is small.
      // We will perform the check in UI if we have screen size, OR pass InputImage metadata size if available.
      // InputImage has metadata.size
      
      double imageHeight = inputImage.metadata?.size.height ?? 1000; // Default fallback
      if (inputImage.metadata?.rotation == InputImageRotation.rotation90deg || 
          inputImage.metadata?.rotation == InputImageRotation.rotation270deg) {
          imageHeight = inputImage.metadata?.size.width ?? 1000;
      }

      for (var block in recognizedText.blocks) {
         totalHeight += block.boundingBox.height;
         count++;
      }
      double avgHeightRatio = (count > 0) ? (totalHeight / count) / imageHeight : 0;


      // 1. Convert to Mutable Blocks
      List<_OcrBlock> blocks = recognizedText.blocks.map((b) => _OcrBlock(b.text, b.boundingBox)).toList();

      // 2. LETTER GLUE (Tuned for Curved Surfaces)
      // Sort Left-to-Right, Top-to-Bottom
      blocks.sort((a, b) {
         final dy = (a.rect.top - b.rect.top).abs();
         if (dy < 30) return a.rect.left.compareTo(b.rect.left); // Same line tolerance increased
         return a.rect.top.compareTo(b.rect.top);
      });

      List<_OcrBlock> gluedBlocks = [];
      if (blocks.isNotEmpty) {
        _OcrBlock current = blocks.first;
        for (int i = 1; i < blocks.length; i++) {
           _OcrBlock next = blocks[i];
           
           // Relaxed Glue Tolerances
           bool sameLine = (current.rect.center.dy - next.rect.center.dy).abs() < 40; // Was 20
           bool nearby = (next.rect.left - current.rect.right) < 60; // Was 40
           
           if (sameLine && nearby) {
              // Merge
              current = current.merge(next);
           } else {
              gluedBlocks.add(current);
              current = next;
           }
        }
        gluedBlocks.add(current);
      }
      blocks = gluedBlocks;

      // 3. PRICE STITCHING (Spatial)
      // Sort vertically to find "129" (Head) and ",90" (Tail)
      blocks.sort((a, b) => a.rect.top.compareTo(b.rect.top)); // Top-down

      String? validPrice;
      _OcrBlock? priceBlock; // To exclude from product search

      for (int i = 0; i < blocks.length; i++) {
         if (blocks[i].consumed) continue;
         
         String text = blocks[i].cleanText;
         
         // A. Direct Match
         if (_priceRegex.hasMatch(text)) {
            validPrice = _priceRegex.firstMatch(text)?.group(0);
            blocks[i].consumed = true;
            priceBlock = blocks[i];
            break; 
         }

         // B. Split Logic: Look for Head Integer
         if (RegExp(r'^\d+$').hasMatch(text)) {
             int val = int.parse(text);
             if (val >= 2020 && val <= 2030) continue; // Skip Years

             // Search for Tail in subsequent blocks
             for (int j = 0; j < blocks.length; j++) {
                if (i == j || blocks[j].consumed) continue;
                
                final tail = blocks[j];
                String tailText = tail.cleanText;
                
                // Spatial Check: Tail must be roughly same Y or slightly below, and to the Right
                bool isValidPos = (tail.rect.top - blocks[i].rect.bottom) < 60; // Increased tolerance
                // bool isRight = tail.rect.center.dx > blocks[i].rect.left; // Rough right

                if (isValidPos) {
                   // Check for Decimal/Currency
                   if (tailText.startsWith(',') || tailText.startsWith('.') || tailText.contains('TL') || tailText.contains('₺')) {
                      // STITCH!
                      String stitched = "$text$tailText"; // "129" + ",90" = "129,90"
                      // Sanity: if tail was just numbers, force a dot?
                      // If tail is "90", make it "129.90"
                      if (RegExp(r'^\d+$').hasMatch(tailText)) {
                         stitched = "$text.$tailText";
                      }
                      
                      // Append TL if missing
                      if (!stitched.toUpperCase().contains("TL") && !stitched.contains("₺")) {
                         stitched += " TL";
                      }
                      
                      validPrice = stitched;
                      blocks[i].consumed = true;
                      blocks[j].consumed = true;
                      // Create a virtual merged block for exclusion logic
                      priceBlock = blocks[i].merge(blocks[j]); 
                      break;
                   }
                }
             }
             if (validPrice != null) break;
         }
      }

      // Fallback: Money Keywords (Banknote Logic)
      if (validPrice == null) {
         bool hasCurrencyKeyword = blocks.any((b) => 
            b.cleanText.toUpperCase().contains("TURKLIRASI") || 
            b.cleanText.toUpperCase().contains("TÜRKLİRASI") ||
            b.cleanText.toUpperCase().contains("MERKEZBANKASI")
         );

         for (var b in blocks) {
            String t = b.cleanText.toUpperCase();
            final moneyMatch = _moneyRegex.firstMatch(t);
            
            // If explicit "LIRA" is in the same block OR we found general currency keywords elsewhere
            if (moneyMatch != null) {
               if (t.contains("LIRA") || t.contains("TL") || hasCurrencyKeyword) {
                  validPrice = "${moneyMatch.group(1)} Türk Lirası";
                  b.consumed = true;
                  break;
               }
            }
         }
      }

      // 4. PRODUCT NAME SELECTION (Multi-line adjacent merging)
      List<_OcrBlock> candidates = [];
      for (var block in blocks) {
         if (block.consumed) continue;
         // If overlapped significantly by price, skip
         if (priceBlock != null && _calculateOverlap(block.rect, priceBlock.rect) > 0.5) continue;
         
         String t = block.text.trim();
         String tClean = t.replaceAll(RegExp(r'\s+'), '');
         
         // 4.1 Basic Filters
         if (tClean.length < 3) continue;
         if (!RegExp(r'[a-zA-ZğüşıöçĞÜŞİÖÇ]').hasMatch(t)) continue; // Must have letters
         
         // 4.2 Aggressive Junk Filters
         if (_junkRegex.hasMatch(t)) continue;
         if (_dateRegex.hasMatch(t)) continue;
         if (_nukeRegex.hasMatch(tClean)) continue; // NUKE serials/codes
         
         // 4.3 Digit Ratio Filter: If text has more digits than letters, reject it
         int digitCount = tClean.replaceAll(RegExp(r'[^0-9]'), '').length;
         int letterCount = tClean.replaceAll(RegExp(r'[^a-zA-ZğüşıöçĞÜŞİÖÇ]'), '').length;
         if (digitCount > letterCount && digitCount > 3) continue; 

         candidates.add(block);
      }

      String? validProduct;
      if (candidates.isNotEmpty) {
         // En büyük alana sahip bloğu (ana başlık) bul
         candidates.sort((a, b) {
            double areaA = a.rect.width * a.rect.height;
            double areaB = b.rect.width * b.rect.height;
            return areaB.compareTo(areaA);
         });
         
         _OcrBlock primary = candidates.first;
         List<_OcrBlock> mergedList = [primary];
         double primaryWidth = primary.rect.width;
         
         // Ana başlığın dikey olarak yakınında ve yatay olarak hizasında olan diğer blokları bul
         for (var cand in candidates) {
            if (cand == primary) continue;
            
            double distY = 9999;
            if (cand.rect.bottom < primary.rect.top) {
               distY = primary.rect.top - cand.rect.bottom;
            } else if (cand.rect.top > primary.rect.bottom) {
               distY = cand.rect.top - primary.rect.bottom;
            } else {
               distY = 0; // vertical overlap
            }
            
            double overlapX = 0;
            double leftBound = primary.rect.left > cand.rect.left ? primary.rect.left : cand.rect.left;
            double rightBound = primary.rect.right < cand.rect.right ? primary.rect.right : cand.rect.right;
            if (rightBound > leftBound) {
               overlapX = rightBound - leftBound;
            }
            
            // Eğer dikey mesafe 120 pikselden küçükse ve yatayda en azından 20 piksel veya genişliğin %20'si kadar örtüşüyorsa birleştir
            if (distY < 120 && (overlapX > 20 || overlapX / primaryWidth > 0.2)) {
               mergedList.add(cand);
            }
         }
         
         // Birleştirilen blokları yukarıdan aşağıya sırala
         mergedList.sort((a, b) => a.rect.top.compareTo(b.rect.top));
         
         // Metinleri birleştir
         validProduct = mergedList.map((b) => b.text.replaceAll('\n', ' ').trim()).join(' ');
      }
      
      // 5. Cleanup & Return
      if (validPrice != null) {
         if (validPrice.startsWith(',') || validPrice.startsWith('.')) validPrice = "0$validPrice";
         validPrice = validPrice.replaceAll(',', '.'); // Normalize for TTS
      }

      if (validProduct != null && validProduct.length > 50) {
         validProduct = validProduct.substring(0, 50); // Truncate huge texts
      }

      String? finalProduct = validProduct;
      String? finalPrice = validPrice;

      String? finalText;
      if (validProduct != null && validPrice != null) {
        finalText = "$validProduct, $validPrice";
      } else if (validPrice != null) {
        finalText = validPrice;
      } else if (validProduct != null) {
        finalText = validProduct;
      }
      
      // Gather Block Data for UI Painting
      // Güven skoru: metin uzunluğu ve harf oranına göre gerçekçi hesaplama
      List<OcrBlockData> uiBlocks = [];
      for (var b in blocks) {
         if (b.cleanText.isNotEmpty) {
             final String t = b.cleanText;
             final int letters = t.replaceAll(RegExp(r'[^a-zA-ZğüşıöçĞÜŞİÖÇ]'), '').length;
             final int total = t.length.clamp(1, 999);
             // Harf oranı yüksekse daha güvenilir
             final double letterRatio = letters / total;
             // Uzunluk bonusu: 3+ karakter daha güvenilir
             final double lengthBonus = total >= 5 ? 0.10 : (total >= 3 ? 0.05 : 0.0);
             // Temel skor
             double conf = (0.70 + letterRatio * 0.20 + lengthBonus).clamp(0.70, 0.99);
             uiBlocks.add(OcrBlockData(b.text, b.rect, conf));
         }
      }

      if (finalText != null) {
          return OcrResult(finalText, avgHeightRatio, count, productName: finalProduct, price: finalPrice, blocksData: uiBlocks);
      }
      
      if (count > 0) {
          return OcrResult("", avgHeightRatio, count, blocksData: uiBlocks);
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  double _calculateOverlap(Rect a, Rect b) {
    if (!a.overlaps(b)) return 0.0;
    final intersect = a.intersect(b);
    final areaA = a.width * a.height;
    return (intersect.width * intersect.height) / areaA;
  }

  void dispose() {
    _textRecognizer.close();
  }
}

// Helper Class for Mutable Logic
class _OcrBlock {
  String text;
  Rect rect;
  bool consumed = false;

  _OcrBlock(this.text, this.rect);

  String get cleanText => text.trim().replaceAll(RegExp(r'\s+'), '');

  _OcrBlock merge(_OcrBlock other) {
    return _OcrBlock(
      "$text ${other.text}",
      rect.expandToInclude(other.rect),
    );
  }
}
