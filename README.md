# YILDIRIM HAFRİYAT PRO

Android için Flutter/Dart ile yazılmış, çevrimdışı çalışan hafriyat işletme yönetim uygulaması.
Yerel SQLite veri tabanı, PIN/biyometrik kilit, PDF teklif, JSON yedek, Excel/CSV dışa aktarma içerir.
İnternet izni yoktur, reklam ve abonelik yoktur.

## APK nasıl oluşturulur

### Yol 1 – Bilgisayarınızda (Windows / macOS / Linux)

1. Flutter SDK (stable) kurun: https://docs.flutter.dev/get-started/install
   Android Studio veya yalnızca Android SDK komut satırı araçları da gerekir (`flutter doctor` her şeyi kontrol eder).
2. Bu klasörde:
   ```
   flutter pub get
   flutter test
   flutter build apk --release
   ```
3. APK dosyası: `build/app/outputs/flutter-apk/app-release.apk`
   Telefona aktarıp kurun (Ayarlar > bilinmeyen kaynaklardan kuruluma izin verin).

Bir sorun çıkarsa (ör. eksik `.metadata`): klasörde bir kez `flutter create --platforms=android .` çalıştırıp tekrar deneyin; mevcut dosyalarınız korunur.

### Yol 2 – Bilgisayar kurmadan (GitHub Actions)

1. Klasörü yeni bir GitHub deposuna yükleyin (`.github/workflows/build-apk.yml` dosyası içindedir).
2. Depoda **Actions > APK Derle > Run workflow** çalıştırın.
3. İş bitince **Artifacts > YildirimHafriyatPRO-apk** altından `app-release.apk` dosyasını indirin.

## İmzalama

`android/key.properties` ve `android/app/yildirim-release.jks` **deneme amaçlı** bir anahtardır (şifre: `Yildirim2026`).
Google Play'e yüklemeden önce kendi anahtarınızı üretip bu iki dosyayı değiştirin ve anahtarı güvenle saklayın;
anahtarı kaybederseniz uygulamayı güncelleyemezsiniz.

## Başlangıç

1. **Ayarlar** > firma bilgileri, KDV ve kâr oranı.
2. **Yakıt > Fiyat geçmişi** > güncel mazot litre fiyatını girin (tüm maliyetler bunu kullanır).
3. **Kepçe / Kamyon** profillerinde (JCB 3CX ve 10 teker kamyon örnek olarak gelir) bakım kalemi bedellerini ve diğer boş alanları doldurun.
   Girilmeyen kalemler sıfır sayılıp gizlenmez; sonuç ekranında sarı uyarı kutusunda listelenir.

## Mimari

| Klasör | İçerik |
|---|---|
| `lib/core/calc/` | Saf Dart hesap motoru (UI'dan bağımsız, testli): makine, kamyon, hafriyat, amortisman, fiyat, senaryo, finans, hesap makinesi |
| `lib/core/` | Veri tabanı (`db.dart`), kayıt modeli, alan tanımları, ayarlar, bakım uyarıları |
| `lib/services/` | PDF, yedekleme, dışa aktarma, bildirim, kilit |
| `lib/ui/` | Tema, ortak bileşenler ve tüm ekranlar |
| `test/` | Hesap formülü, finans, biçimlendirme ve yedekleme testleri |

## Hesap kuralları (özet)

- Aylık sabit giderler saatlik/km/sefer paylarına **yalnızca bir kez** dağıtılır; değişken giderler (yakıt, saat/km periyotlu bakım, saat/km amortisman) ayrı toplanır.
- Kepçe süresi, birden fazla kamyon çalışsa da bir kez hesaplanır.
- Kredi anapara ödemesi gider/amortisman değildir; faiz ayrı gider kalemidir.
- KDV kâr sayılmaz. Vergi sonrası kâr yalnızca vergi oranı girilmişse hesaplanır.
- Depodan araca verilen yakıt ikinci kez gider yazılmaz.
- Mazot fiyatı değişince yeni hesaplar güncellenir; "Bu hesabı bugünkü fiyatlarla kaydet" ile saklananlar değişmez.
- Müşteriye giden teklif PDF'inde maliyet ve kâr oranı yer almaz.

## Yedekleme

Ayarlar > Yedekleme: günlük otomatik yerel yedek (son 10 saklanır), elle yedek, paylaşma (JSON) ve geri yükleme.
Geri yükleme öncesinde otomatik güvenlik yedeği alınır. PIN, yedeğe yazılmaz.
