# Görme Engelliler İçin Nesne Tanıma Asistanı

Bu proje, görme engelli bireylerin çevrelerindeki nesneleri tanımasına, gece yürüyüşlerinde feneri sesle kontrol etmesine ve güvenli bir şekilde hareket etmesine yardımcı olmak amacıyla geliştirilmiş bir **Flutter** uygulamasıdır. **YOLO (You Only Look Once)** yapay zeka modeli kullanılarak gerçek zamanlı nesne tespiti yapılır.

## 🌟 Öne Çıkan Özellikler

*   **🗣️ Sesli Komut Desteği**: Uygulamayı dokunmadan, sadece konuşarak kontrol edin.
    *   *"Feneri Aç"* -> Flaş açılır.
    *   *"Feneri Kapat"* -> Flaş kapanır.
    *   *"Yürü"* -> Yürüme moduna geçer (Sürekli tarama).
    *   *"Okuma Modu"* -> Metin okuma moduna geçer (Geliştirme aşamasında).
    *   *"Dur"* -> Taramayı duraklatır.
*   **👁️ Gerçek Zamanlı Nesne Tanıma**: Kameradan alınan görüntüyü analiz eder ve nesneleri sesli olarak bildirir (Örn: *"Tam karşınızda masa var"*).
*   **📍 Konumsal Bildirim**: Nesnenin nerede olduğunu söyler (Sağda, solda, yer, vb.).
*   **🔦 Akıllı Fener**: Karanlık ortamda veya sesli komutla feneri açarak görünürlüğü artırır.
*   **🇹🇷 Türkçe Dil Desteği**: Tamamen Türkçe arayüz ve sesli geri bildirim.

## 🚀 Kurulum ve Başlangıç

### Gereksinimler
*   Flutter SDK (3.0+)
*   Android Studio veya VS Code
*   Android Cihaz (Kamera ve Mikrofon izinleri gereklidir)

### Adım Adım Kurulum

1.  **Projeyi Klonlayın**:
    ```bash
    git clone https://github.org/ultralytics/yolo-flutter-app.git
    cd yolo-flutter-app/example
    ```

2.  **Paketleri Yükleyin**:
    ```bash
    flutter pub get
    ```

3.  **Uygulamayı Çalıştırın**:
    Cihazınızı bilgisayara bağlayın ve aşağıdaki komutu çalıştırın:
    ```bash
    flutter run
    ```

## 📱 Kullanım Kılavuzu

Uygulama açıldığında **Kamera İzni** ve **Mikrofon İzni** isteyecektir. Lütfen bu izinleri verin.

### Ana Ekran
*   **Nesne Tespiti**: Kamera açıldığında uygulama otomatik olarak çevredeki nesneleri tanımaya başlar.
*   **Sesli Geri Bildirim**: Algılanan nesneler size sesli olarak okunur.
    *   *Örnek*: "Sağınızda Sandalye"

### Sesli Komutlar
Ekranın herhangi bir yerine basmanıza gerek yoktur. Sadece konuşun:
*   **"Fener aç"**: Önünüzü aydınlatmak için flaşı açar.
*   **"Durdur"**: Sesli bildirimleri geçici olarak durdurur.
*   **"Devam et"**: Taramayı tekrar başlatır.

## 🛠️ Geliştiriciler İçin

### Test Etme
Projenin testlerini çalıştırmak için terminalde şu komutu kullanın:
```bash
flutter test
```
Bu komut, `VoiceCommandService` ve `TtsService` gibi kritik servislerin doğru çalıştığını doğrular.

### Proje Yapısı
*   `lib/services/`: Ses tanıma (`voice_command_service.dart`) ve Metin okuma (`tts_service.dart`) servisleri.
*   `lib/presentation/`: Ekranlar ve UI bileşenleri.
*   `lib/utils/`: Sabitler ve yardımcı fonksiyonlar.

## 🤝 Katkıda Bulunma
Projeye katkıda bulunmak isterseniz Lütfen 'Pull Request' gönderin veya bir 'Issue' açın.

---
*Bu proje, görme engellilerin hayatını kolaylaştırmak için sevgiyle kodlanmıştır.* ❤️
