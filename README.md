# Vakit Rehberi · Flutter ve Android

İki kişilik öğrenci projesi. Flutter ile geliştirilen Android odaklı bu uygulama günlük namaz vakitlerini, hatırlatmaları ve kıble yönünü bir araya getirir.

[![Android ve Dart kontrolleri](https://github.com/MustafaSoyy/vakit-rehberi/actions/workflows/test.yml/badge.svg)](https://github.com/MustafaSoyy/vakit-rehberi/actions/workflows/test.yml)

<img src="https://raw.githubusercontent.com/MustafaSoyy/MustafaSoyy/main/android.png" width="245" alt="Android üzerinde Vakit Rehberi ana ekranı">

## Test sonuçları

| Kontrol | Sonuç |
| --- | --- |
| Android 14 | [APK derleme ve emülatör testi](https://github.com/MustafaSoyy/vakit-rehberi/actions/runs/52993377650) geçti. Test aynı APK’yı kurup Vakitler, Ayarlar ve Kıble ekranlarını açıyor. |
| Bildirim planı | [Yıl geçişi, yinelenen günler, güneş doğuşu ve geçmiş vakitler](test/reminder_plan_test.dart) için otomatik kontroller çalışıyor. |
| Pusula | [Kuzey geçişi ve geçersiz sensör verileri](test/reminder_plan_test.dart) örnek açılarla sınanıyor. |
| Dart | [Saat ayrıştırma, geçersiz veri, güneş doğuşu filtresi ve kıble yönü kontrolleri](tool/check_domain.dart) geçti. |
| Gerçek cihaz | GPS, pusula ve arka plan bildirimleri henüz doğrulanmadı. |

APK'yı denemek için GitHub'a giriş yapın. Yukarıdaki rozete tıklayıp son başarılı çalıştırmanın **Artifacts** bölümünden **vakit-rehberi-debug** arşivini indirin. Her arşiv 7 gün saklanır. Bu paket geliştirme amaçlıdır.

## Verinin uygulamadaki akışı

```mermaid
flowchart TD
  A["Şehir veya GPS"] --> B["Koordinat kontrolü"]
  B --> C["Bugün ve yarının vakitleri"]
  C --> D["Saat biçimi ve aralık kontrolü"]
  D --> E["Takvim ve geri sayım"]
  D --> F["Gelecek namaz vakitleri"]
  F --> G["İzinli yerel bildirimler"]
  B --> H["Kıble açısı"]
  H --> I["Pusula veya sayısal açı"]
```

## Bu sürümde neler var?

- Günlük namaz vakitleri: İmsak, Güneş, Öğle, İkindi, Akşam ve Yatsı
- Sonraki vakte geri sayım
- Hazır şehir listesi ve GPS ile konum alma
- Kıble açısını hesaplama ve cihaz pusulasıyla gösterme
- İmsak, öğle, ikindi, akşam ve yatsı için yerel bildirim planlama
- Seçilen şehir ve bildirim tercihlerini cihazda saklama
- Material 3 tabanlı Türkçe arayüz

## Teknoloji yığını

- Flutter / Dart
- AlAdhan Prayer Times API
- `geolocator` — cihaz konumu
- `flutter_compass` — manyetik pusula
- `flutter_local_notifications` + `timezone` + `flutter_timezone` — yerel hatırlatmalar
- `shared_preferences` — yerel ayarlar

## Yerel geliştirme

Güncel kararlı Flutter SDK, Android SDK ve JDK 17 kullanın. [Derleme iş akışı](.github/workflows/test.yml) platform dosyalarının nasıl oluşturulduğunu gösterir.

```bash
git clone https://github.com/MustafaSoyy/vakit-rehberi.git
cd vakit-rehberi
dart tool/check_domain.dart
flutter create --no-pub --platforms=android --project-name vakit_rehberi .
flutter pub get
```

Aşağıdaki Android ayarlarını uyguladıktan sonra APK için `flutter build apk --debug`, bağlı cihazda denemek için `flutter run` komutunu kullanın.

## Android ayarları

`android/app/build.gradle.kts` dosyasında ilgili bloklara şu ayarları ekleyin.

```kotlin
android {
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
    }
}
dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
```


`android/app/src/main/AndroidManifest.xml` içindeki `<manifest>` etiketinin hemen altına izinleri ekleyin:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
<uses-permission android:name="android.permission.VIBRATE" />
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
```

Aynı dosyada `<application>` etiketinin içine bildirim alıcılarını ekleyin:

```xml
<receiver
    android:exported="false"
    android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
<receiver
    android:exported="false"
    android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
    <intent-filter>
        <action android:name="android.intent.action.BOOT_COMPLETED" />
        <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
        <action android:name="android.intent.action.QUICKBOOT_POWERON" />
        <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
    </intent-filter>
</receiver>
```

`android/app/build.gradle` veya `build.gradle.kts` içinde `compileSdk` değerinin en az 35 olduğundan emin olun. Bu sürüm kesin saat alarmı yerine Android'in pil tasarrufu kurallarına daha uyumlu olan yaklaşık zamanlı bildirim modunu kullanır. Bildirimler bazı üretici ROM'larında gecikebilir.

## iOS ayarları

`ios/Runner/Info.plist` içine konum izni açıklamasını ekleyin:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>Bulunduğunuz konuma göre namaz vakitlerini ve kıble yönünü göstermek için konum izni gerekir.</string>
```

Bildirim izni kullanıcı Ayarlar ekranından bildirimleri açtığında istenir.

## Namaz vakitleri doğruluğu — yayına çıkmadan önce zorunlu iş

Bu MVP, AlAdhan API'sindeki `method=13` (Diyanet İşleri Başkanlığı, Turkey) parametresini kullanır. AlAdhan'ın kendi `/methods` cevabında Türkiye yöntemi **experimental** olarak işaretlenmiştir. AlAdhan ayrıca hesaplanan vakitlerin yerel cami veya resmî kurum takvimiyle her zaman eşleşmeyebileceğini açıkça belirtir.

Bu nedenle:

1. Farklı şehir ve tarihler için API sonuçlarını Diyanet'in resmî namaz vakitleriyle karşılaştırın.
2. Özellikle imsak, güneş, akşam ve yatsı farklarını kaydedin.
3. Ürünü yayımlamadan önce Diyanet'in izin verdiği/resmî veri erişim yöntemini ve kullanım koşullarını araştırın.
4. Kaynak doğrulanana kadar uygulamayı “resmî Diyanet vakti” veya “kesin ezan alarmı” diye tanıtmayın.

API dokümanı: https://aladhan.com/prayer-times-api  
Hesaplama yöntemleri: https://aladhan.com/calculation-methods

## Bildirim kapsamı

Şu an uygulama, bildirimler etkinleştirildiğinde **bugün ve yarın** için beş vakte yerel bildirim planlar. Uygulama tekrar açıldığında veya öne geldiğinde vakitleri yenileyip bildirimleri yeniden planlar. Sürekli yedi/otuz günlük planlama, cihaz yeniden başlatıldıktan sonraki güvenilir yeniden eşitleme ve üretici pil optimizasyonları için ayrıca cihaz testleri yapılmalıdır.

## Gerçek cihaz test planı

Her denemede telefon modelini, Android sürümünü, uygulama sürümünü ve gözlenen sonucu kaydedin.

- [ ] Konum izni reddedildiğinde şehir listesinden seçim yapılabiliyor.
- [ ] Aynı şehir için iki farklı günde altı vakit veri kaynağıyla eşleşiyor.
- [ ] Pusula sensörü olmayan cihazda kullanıcıya anlaşılır bir uyarı gösteriliyor.
- [ ] Bildirim izni reddedildiğinde uygulama çalışmaya devam ediyor.
- [ ] Şehir değiştirildiğinde önceki şehrin bildirimleri tekrarlanmıyor.
- [ ] Telefon yeniden başlatıldığında bildirimlerin gerçek teslim saatleri kaydediliyor.

## Sonraki sürüm önerileri

1. Diyanet takviminden güvenilir veri kaynağı ve 30 günlük imsakiyye
2. Vakit başına aç/kapat ve 5/10/15 dakika önce hatırlatma
3. Ezan/uyarı sesi seçimi (lisanslı veya izinli ses dosyalarıyla)
4. Namaz takip çizelgesi ve kişisel istatistikler
5. Dua, hadis ve Esma-ül Hüsna kütüphanesi — içeriklerin kaynak/lisans kontrolüyle
6. Ana ekran widget'ı ve Android/iOS arka plan testleri
7. Türkçe/İngilizce dil desteği, koyu tema ve erişilebilirlik

## Lisans ve marka

Bu kaynak kodu eğitim amaçlı başlangıç projesidir. “Ezan Vakti Pro” adı, logosu, tasarımı veya özel sesleri bu projeye ait değildir. Uygulamayı yayımlamadan önce kendi marka adınızı, simgenizi, gizlilik metninizi ve kullanım koşullarınızı oluşturun.

## Offline timetable and reminders

A successful refresh keeps the last two calendar days of prayer times and the selected coordinates in local preferences. The screen labels cached results and only reuses them for the same coordinates and matching dates. After a day passes, only today's remaining timetable is available offline. Reconnect for new dates. Clearing app data removes the snapshot.

Reminder updates run in order. The app schedules replacements by stable ID before pruning stale reminders. A partial platform failure can leave a mixture of old and new alarms until the next successful refresh. Verify delivery on a physical phone with the screen locked.
