# Matchday

**Matchday**, macOS için tamamen yerel (Swift + SwiftUI + AppKit) geliştirilmiş, masaüstü duvar kağıdının renklerine otomatik uyum sağlayan, **Liquid Glass** tasarımlı canlı maç skoru ve Formula 1 masaüstü widget uygulamasıdır.

Bilgisayarı her açtığında otomatik olarak masaüstünde belirir; önceki günün önemli maç skorlarını, maç özet linklerini, bugünün karşılaşmalarını, canlı skorları ve F1 yarış sonuçlarını tek bakışta sunar.

---

## Özellikler

- **Duvar Kağıdına Otomatik Uyumlu Tasarım:** Mevcut masaüstü duvar kağıdının renk paletini analiz eder ve macOS cam/blur efektiyle harmanlar. Duvar kağıdını değiştirdiğinde veya widget'ı başka bir ekrana taşıdığında renkler kendiliğinden güncellenir.
- **Canlı Skorlar, Bugün, Dün & Formula 1:**
  - **Türk Futbolu:** Trendyol Süper Lig
  - **Avrupa Futbolu:** UEFA Şampiyonlar Ligi, Avrupa Ligi, Konferans Ligi, Premier League, La Liga, Serie A, Bundesliga, Ligue 1
  - **Milli Takımlar:** UEFA Uluslar Ligi, FIFA Dünya Kupası, Milli Maçlar
  - **Formula 1:** Yarış, Sprint, Sıralama seansları ve podyum sonuçları
- **Maç Özetleri ve Detaylar:** Biten maçlarda tek tıkla **YouTube Özet** araması açılır. Herhangi bir maça tıklayarak **gol atan oyuncuları, dakikaları, kırmızı kartları** ve **maç raporu** linkini görebilirsin.
- **Akıllı Otomatik Güncelleme:**
  - Canlı maç varken **45 saniyede bir**
  - Canlı maç yokken **10 dakikada bir**
  - Bilgisayar uykudan uyandığında **anında** güncellenir.
  - Dün maç oynanmamışsa (ör. milli ara / tatil günü), "Dün" sekmesi boş kalmaz ve en son oynanan önemli maçları tarih etiketiyle gösterir.
- **Serbest Taşıma & Boyutlandırma:** Üst başlıktan veya alt çubuktan sürükleyerek masaüstünde istediğin yere taşıyabilir, kenarlardan veya sağ alt tutamaçtan boyutunu dilediğin gibi ayarlayabilirsin. Konum ve boyut otomatik hatırlanır.
- **Masaüstüne Sabit + Menü Çubuğu Kontrolü:** Dock'ta yer kaplamaz; masaüstüne sabitlenir (istersen tek tıkla *Her Zaman Üstte* moduna geçebilirsin). Menü Çubuğundaki ikonda aktif canlı maç sayısı görünür.
- **Otomatik Başlatma & Sıfır API Anahtarı:** `LaunchAgent` ile her oturum açılışında otomatik başlar; ek API anahtarı veya hesap gerektirmez.

---

## Gereksinimler

- **macOS 14 (Sonoma)** veya üzeri
- **Xcode Command Line Tools** (yalnızca ilk derleme için gerekir; tam Xcode kurulu olması gerekmez)

Command Line Tools kurulu değilse Terminal'de şu komutla kurabilirsin:

```bash
xcode-select --install
```

---

## Kurulum

Depoyu klonlayıp kurulum betiğini çalıştırman yeterli:

```bash
git clone https://github.com/berkeroner/Matchday.git
cd Matchday
chmod +x scripts/build_and_install.sh
./scripts/build_and_install.sh
```

Bu komut sırasıyla:
1. Uygulamayı `release` modunda derler (`swift build -c release`).
2. `Matchday.app` paketini oluşturur ve `~/Applications/Matchday.app` konumuna kurar.
3. Bilgisayar her açıldığında otomatik başlaması için `~/Library/LaunchAgents/com.matchday.widget.plist` dosyasını oluşturup yükler.
4. Uygulamayı masaüstünde hemen başlatır.

---

## Kullanım

- **Taşıma:** Üst başlık alanından (`Matchday`, skor veya tarih bölümü) ya da alt çubuktan sürükleyip masaüstünde istediğin yere bırak.
- **Boyutlandırma:** Herhangi bir kenar/köşeden veya sağ alt köşedeki çizgili tutamaçtan sürükle.
- **Maç Detayı ve Özet:** Herhangi bir maça tıklayarak gol atanları, kırmızı kartları, **YouTube Özet** ve **Maç Raporu** butonlarını aç.
- **Hızlı Kontroller:** Fareyle widget'ın üzerine geldiğinde sağ üstte **Sabitle / Her Zaman Üstte**, **Yenile** ve **Ayarlar** ikonları görünür.
- **Ayarlar & Favori Takımlar:** Ayarlar penceresinden takip etmek istediğin ligleri seçebilir, favori takımlarını virgülle ayırarak en üstte öne çıkarabilir, cam yoğunluğunu ayarlayabilir ve otomatik başlatmayı açıp kapatabilirsin.
- **Menü Çubuğu:** Üst menü çubuğundaki saha ikonuna tıklayarak widget'ı gizleyip gösterebilir, konumu/boyutu sıfırlayabilir veya uygulamadan çıkabilirsin.

---

## Kaldırma (Uninstall)

Uygulamayı ve otomatik başlatma kaydını tamamen kaldırmak için:

```bash
chmod +x scripts/uninstall.sh
./scripts/uninstall.sh
```

Kayıtlı tüm tercihleri (`UserDefaults`) de sıfırlamak istersen:

```bash
./scripts/uninstall.sh --reset-settings
```

---

## Proje Yapısı

```text
Matchday/
├── Package.swift
├── scripts/
│   ├── build_and_install.sh        # Derleme, .app paketleme, kurulum ve LaunchAgent
│   └── uninstall.sh                # Temiz kaldırma betiği
└── Sources/Matchday/
    ├── App/
    │   ├── MatchdayApp.swift       # Uygulama giriş noktası (LSUIElement)
    │   └── DesktopWidgetController.swift  # Masaüstü penceresi, sürükleme/boyutlandırma, Menü Çubuğu
    ├── Models/
    │   ├── SportsModels.swift      # Ligler, futbol maçları ve F1 veri modelleri
    │   └── AppSettings.swift       # Kalıcı ayarlar ve pencere konumu
    ├── Services/
    │   ├── SportsDataService.swift # Canlı skor, fikstür, F1 ve önem sıralaması servisi
    │   ├── WallpaperPaletteEngine.swift   # Duvar kağıdından canlı renk paleti çıkarıcı
    │   └── LaunchAgentManager.swift       # macOS oturum açılışında otomatik başlatma
    └── Views/
        ├── WidgetRootView.swift    # Liquid Glass ana widget arayüzü
        ├── MatchRowView.swift      # Maç satırı, detay çekmecesi ve F1 kartı
        ├── SettingsView.swift      # Ayarlar penceresi
        └── VisualEffectView.swift  # macOS arka plan cam/blur katmanı
```

---

## Veri Kaynağı ve Notlar

- Skorlar, fikstürler ve Formula 1 seans verileri ESPN'in herkese açık scoreboard uç noktalarından çekilir; özet butonları ilgili maç/yarış için YouTube arama sonuçlarına ve maç raporlarına yönlendirir.
- Herhangi bir API anahtarı veya üyelik gerektirmez.

## Lisans

Bu proje [MIT Lisansı](LICENSE) ile lisanslanmıştır.
