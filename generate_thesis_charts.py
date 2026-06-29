import matplotlib.pyplot as plt
import numpy as np
import os

# Create a folder on Desktop to save charts
desktop_path = os.path.join(os.path.expanduser("~"), "Desktop")
charts_dir = os.path.join(desktop_path, "Tez_Grafikleri_GorenDost")
if not os.path.exists(charts_dir):
    os.makedirs(charts_dir)

# Set global aesthetics
plt.style.use('seaborn-v0_8-whitegrid')
plt.rcParams['font.family'] = 'sans-serif'
plt.rcParams['font.size'] = 12

def save_fig(filename):
    filepath = os.path.join(charts_dir, filename)
    plt.tight_layout()
    plt.savefig(filepath, dpi=300, bbox_inches='tight')
    print(f"Grafik kaydedildi: {filepath}")
    plt.close()

# --------------------------------------------------------------------------
# ŞEKİL 6.1: FPS Performans Karşılaştırması Grafiği
# 4 cihaz için çubuk grafik (ortalama + minimum FPS), Y ekseni 0–25 FPS, kırmızı kesikli çizgi 20 FPS hedef eşiği
# --------------------------------------------------------------------------
def fig_6_1_fps_performance():
    devices = ['Giriş Seviye\n(Android)', 'Orta Segment\n(Android)', 'Üst Segment\n(Android)', 'iPhone 13\n(iOS)']
    avg_fps = [12, 18, 22, 24]
    min_fps = [8, 14, 18, 20]

    x = np.arange(len(devices))
    width = 0.35

    fig, ax = plt.subplots(figsize=(8, 5))
    rects1 = ax.bar(x - width/2, avg_fps, width, label='Ortalama FPS', color='#3498db')
    rects2 = ax.bar(x + width/2, min_fps, width, label='Minimum FPS', color='#2ecc71')

    # Y ekseni ayarları ve Hedef Çizgisi
    ax.set_ylim(0, 26)
    ax.axhline(y=20, color='r', linestyle='--', linewidth=2, label='20 FPS (Hedef Eşik)')

    ax.set_ylabel('Saniyedeki Kare Sayısı (FPS)', fontweight='bold')
    ax.set_title('Şekil 6.1: Cihaz Segmentlerine Göre Ortalama ve Minimum FPS Değerleri', fontweight='bold', pad=15)
    ax.set_xticks(x)
    ax.set_xticklabels(devices, fontweight='bold')
    ax.legend(loc='lower right')

    # Value labels
    for rects in [rects1, rects2]:
        for rect in rects:
            height = rect.get_height()
            ax.annotate(f'{height}',
                        xy=(rect.get_x() + rect.get_width() / 2, height),
                        xytext=(0, 3),  # 3 points vertical offset
                        textcoords="offset points",
                        ha='center', va='bottom', fontweight='bold')

    save_fig('Sekil_6_1_FPS_Performans.png')

# --------------------------------------------------------------------------
# ŞEKİL 6.2: Mesafe–Doğruluk İlişkisi Grafiği
# Çizgi grafik, X: mesafe (0–10 m), Y: doğruluk (%), kırmızı kesikli: %85 hedef, yeşil gölge: güvenilir bölge (0.5–5 m)
# --------------------------------------------------------------------------
def fig_6_2_distance_accuracy():
    distances = np.linspace(0, 10, 11)  # 0 to 10 meters
    # Simulated accuracy curve dropping off after 5 meters
    accuracies = [98, 97, 95, 96, 94, 92, 85, 76, 65, 50, 40]

    fig, ax = plt.subplots(figsize=(9, 5))
    
    # Highlight reliable zone
    ax.axvspan(0.5, 5, color='#2ecc71', alpha=0.2, label='Güvenilir Tanıma Bölgesi (0.5m - 5m)')

    ax.plot(distances, accuracies, marker='o', markersize=8, linestyle='-', linewidth=3, color='#f39c12')
    
    # Target line
    ax.axhline(y=85, color='r', linestyle='--', linewidth=2, label='%85 Başarı Hedefi')

    ax.set_xlim(0, 10.5)
    ax.set_ylim(0, 105)
    ax.set_xlabel('Nesne Uzaklığı (Metre)', fontweight='bold')
    ax.set_ylabel('Doğruluk Oranı (%)', fontweight='bold')
    ax.set_title('Şekil 6.2: Nesne Mesafesinin Model Doğruluğu Üzerindeki Etkisi', fontweight='bold', pad=15)
    ax.set_xticks(np.arange(0, 11, 1))
    ax.set_yticks(np.arange(0, 101, 10))
    ax.legend(loc='lower left')

    save_fig('Sekil_6_2_Mesafe_Dogruluk.png')

# --------------------------------------------------------------------------
# ŞEKİL 6.3: Sesli Komut Doğruluğu — Ortam Bazında Grafik
# 3 ortam için yan yana çubuk grafik, yeşil: doğru, sarı: yanlış, kırmızı: tanınamama
# --------------------------------------------------------------------------
def fig_6_3_voice_command():
    environments = ['Sessiz Ev Ortamı', 'Orta Gürültülü\n(Sokak/Kaldırım)', 'Yüksek Gürültülü\n(Trafik/AVM)']
    correct = [95, 82, 60]      # Yeşil
    wrong = [4, 12, 18]         # Sarı
    unrecognized = [1, 6, 22]   # Kırmızı

    x = np.arange(len(environments))
    width = 0.25

    fig, ax = plt.subplots(figsize=(9, 5))
    rects1 = ax.bar(x - width, correct, width, label='Doğru Algılama', color='#2ecc71')
    rects2 = ax.bar(x, wrong, width, label='Yanlış Algılama', color='#f1c40f')
    rects3 = ax.bar(x + width, unrecognized, width, label='Tanınamama', color='#e74c3c')

    ax.set_ylim(0, 110)
    ax.set_ylabel('Komut Oranı (%)', fontweight='bold')
    ax.set_title('Şekil 6.3: Farklı Gürültü Seviyelerinde Sesli Komut Modülü Performansı', fontweight='bold', pad=15)
    ax.set_xticks(x)
    ax.set_xticklabels(environments, fontweight='bold')
    ax.legend(loc='upper right')

    for rects in [rects1, rects2, rects3]:
        for rect in rects:
            height = rect.get_height()
            ax.annotate(f'%{height}',
                        xy=(rect.get_x() + rect.get_width() / 2, height),
                        xytext=(0, 3),
                        textcoords="offset points",
                        ha='center', va='bottom', fontsize=10)

    save_fig('Sekil_6_3_Sesli_Komut.png')

# --------------------------------------------------------------------------
# ŞEKİL 6.4: SUS Puan Dağılımı Grafiği
# 5 katılımcı için dikey çubuk grafik, mavi yatay çizgi: 82.4 ortalama, kırmızı kesikli: 80 hedef
# --------------------------------------------------------------------------
def fig_6_4_sus_scores():
    participants = ['K-1\n(Az Gören)', 'K-2\n(Hiç Görmeyen)', 'K-3\n(Az Gören)', 'K-4\n(Hiç Görmeyen)', 'K-5\n(Az Gören)']
    scores = [85, 78, 90, 75, 84]

    fig, ax = plt.subplots(figsize=(8, 5))
    
    bars = ax.bar(participants, scores, color='#9b59b6', width=0.5)

    ax.set_ylim(0, 100)
    # Average and Target Lines
    ax.axhline(y=82.4, color='#3498db', linestyle='-', linewidth=2, label='Ortalama Skor (82.4)')
    ax.axhline(y=80, color='r', linestyle='--', linewidth=2, label='Kabul Edilebilirlik Sınırı (80)')

    ax.set_ylabel('SUS Skoru (0-100)', fontweight='bold')
    ax.set_title('Şekil 6.4: Katılımcı Bazında Sistem Kullanılabilirlik Ölçeği (SUS) Sonuçları', fontweight='bold', pad=15)
    ax.legend(loc='lower right')

    for bar in bars:
        height = bar.get_height()
        ax.annotate(f'{height}',
                    xy=(bar.get_x() + bar.get_width() / 2, height),
                    xytext=(0, 3),
                    textcoords="offset points",
                    ha='center', va='bottom', fontweight='bold')

    save_fig('Sekil_6_4_SUS_Skorlari.png')

# --------------------------------------------------------------------------
# Main Execution
# --------------------------------------------------------------------------
if __name__ == "__main__":
    print(f"Grafikler {charts_dir} klasörüne kaydediliyor...\n")
    fig_6_1_fps_performance()
    fig_6_2_distance_accuracy()
    fig_6_3_voice_command()
    fig_6_4_sus_scores()
    print("\nTüm grafikler başarıyla oluşturuldu!")
