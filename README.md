# Görme Engelliler İçin YOLOv8 Tabanlı Gerçek Zamanlı Nesne Tanıma Asistanı

> TÜBİTAK onaylı proje. Uluslararası Bilimsel Araştırmalar Kongresi'nde "YOLOv8 Tabanlı Nesne Tanıma Asistanı" başlığıyla bildiri olarak sunuldu (2026).

## 📌 Proje Hakkında

Bu proje, görme engelli bireylerin günlük yaşamlarını kolaylaştırmak amacıyla geliştirilmiş yapay zekâ destekli bir Flutter mobil uygulamasıdır. Uygulama, kamera görüntüsünü gerçek zamanlı olarak YOLOv8 ile analiz eder; çevredeki nesneleri, tahmini uzaklıklarını ve risk durumlarını **Türkçe sesli geri bildirim** ile kullanıcıya iletir. Metin okuma, renk tanıma, sesli komut ve acil durum özellikleriyle yalnızca nesne tespitinin ötesine geçer.

## 🚀 Özellikler

**Nesne tanıma ve çevre farkındalığı**
* Kamera üzerinden gerçek zamanlı YOLOv8 nesne tespiti (güven ve IoU eşikleri ayarlanabilir)
* Nesne sınırlayıcı kutusundan tahmini uzaklık hesabı
* Nesnenin türüne ve uzaklığına göre risk skoru (araç, kişi, engel vb.)
* Yaklaşan nesneler için titreşimli uyarı
* Nesne etiketlerinin Türkçeye çevrilmesi ve sesli okunması (TTS); aynı bilginin sürekli tekrarını önleyen konuşma sınırlama
* Basit / detaylı anlatım modu

**Okuma ve renk tanıma**
* OCR ile metin okuma (Google ML Kit Text Recognition)
* Etiket/fiyat okuma: fiyatı ve ürün adını ayıklama
* Yazıya uzaklık yönlendirmesi ve son okunanı tekrar etme
* Baskın rengi Türkçe isimle söyleyen renk tanıma

**Sesli komut**
* Mod değiştirme (okuma, renk, yürüyüş), el feneri, saat/tarih, yardım
* "Neredeyim?" komutuyla adres bilgisi
* Belirli bir nesneyi arama
* Konuşma hızını değiştirme

**Acil durum (SOS)**
* Kayıtlı kişiye tek komutla arama
* Konum bilgisini Google Haritalar bağlantısıyla birlikte SMS olarak gönderme
* Güvenlik için evet/hayır onay adımı

**Geliştirme**
* Uygulama içi performans ölçümü (ortalama / minimum / maksimum FPS ve gecikme)
* Servisler için birim testleri (TTS ve sesli komut servisleri)

## 🛠️ Kullanılan Teknolojiler

| Alan | Teknoloji |
|---|---|
| Mobil uygulama | Flutter, Dart |
| Nesne tespiti | YOLOv8 (Ultralytics) |
| Metin okuma (OCR) | Google ML Kit Text Recognition |
| Ses | flutter_tts, speech_to_text |
| Konum | geolocator, geocoding |
| Kamera ve cihaz | camera, vibration, permission_handler |
| Test | flutter_test, mockito |
| Grafik / analiz | Python, Matplotlib |

## 🧠 Model ve Eğitim

| | |
|---|---|
| Model | YOLOv8n (COCO ön eğitimli ağırlıklardan başlandı) |
| Eğitim | Google Colab, COCO128 alt kümesi, 20 epoch, 640×640 |
| Sınıflar | kişi, bisiklet, araba, motosiklet, otobüs |
| Dönüştürme | TensorFlow Lite (float32, yaklaşık 12,3 MB) |
| Doğrulama (COCO128) | Precision 0,88 · Recall 0,61 · mAP50 0,73 · mAP50-95 0,58 |

> **Not:** COCO128'de eğitim ve doğrulama aynı 128 görüntüyü kullandığı için bu değerler modelin yeni verideki başarısını göstermez. Bağımsız bir test setinde ölçüm yapılması planlanmaktadır. Cihaz üzerindeki FPS değerleri cihaza bağlıdır; uygulama içindeki FPS göstergesinden okunabilir.

## 🧩 Proje Yapısı

```
lib/                      YOLO Flutter eklentisi (Ultralytics tabanlı)
example/lib/
├── presentation/         Ekranlar ve arayüz bileşenleri (kamera, SOS, tek görsel)
├── services/             OCR, TTS, sesli komut, SOS, konum, renk, model yönetimi
├── utils/                Sabitler ve Türkçe etiket çevirileri
└── models/
test/, example/test/      Birim testleri
```

## ▶️ Kurulum

```bash
git clone https://github.com/iremsrbt/OBJECT-RECOGNITION-ASSISTANT.git
cd OBJECT-RECOGNITION-ASSISTANT/example
flutter pub get
flutter run
```

* Gereksinimler: Flutter ≥ 3.32.1, Dart ≥ 3.8.1
* Model dosyaları depoda bulunmaz; uygulama ilk çalıştırmada ilgili YOLO modelini indirip yerel olarak saklar.
* Gerekli izinler: kamera, mikrofon, konum, SMS (Android) ve telefon araması.

Testleri çalıştırmak için:

```bash
flutter test
```

## 🎯 Projenin Amacı

Görme engelli bireylerin çevrelerini daha güvenli ve bağımsız şekilde algılayabilmelerine, günlük işlerini (okuma, alışveriş, yön bulma) ve acil durumlarını daha kolay yönetebilmelerine yardımcı olacak erişilebilir bir mobil çözüm geliştirmektir.

## 🙏 Katkı ve Atıf

Bu çalışma, Ultralytics'in açık kaynak [yolo-flutter-app](https://github.com/ultralytics/yolo-flutter-app) Flutter eklentisini temel alır. Uygulama katmanı (arayüz, Türkçe sesli geri bildirim, OCR, sesli komut, SOS, konum ve renk servisleri, uzaklık ve risk hesabı) bu proje kapsamında geliştirilmiştir. Eklentinin lisans koşullarına uyunuz.

## 👩‍💻 Geliştirici

**İrem Şerbetçioğlu**
Bilgisayar Mühendisi
[LinkedIn](https://linkedin.com/in/irem-serbetcioglu-4809573aa) · [GitHub](https://github.com/iremsrbt)
