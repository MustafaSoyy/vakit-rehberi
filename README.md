# Vakit Rehberi — Flutter MVP

İki kişilik öğrenci projesi. Flutter ile geliştirilen Android odaklı bu uygulama günlük namaz vakitlerini, hatırlatmaları ve kıble yönünü bir araya getirir. Bu depo başlangıç sürümünü içerir. Cihazda doğrulanmış bir sürüm değildir.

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

## Çalıştırma

Flutter SDK 3.27+ ve Dart 3.5+ kurulu olmalı. Bu teslimat kaynak kodunu içerir; çalışma ortamında Flutter SDK bulunmadığı için APK derlemesi veya gerçek cihaz testi yapılmış değildir.

```bash
# Arşivi açtıktan sonra proje klasörüne girin
cd vakit-rehberi

# Platform dosyalarını oluşturun ve aşağıdaki izinleri ekleyin
flutter create --project-name vakit_rehberi --platforms=android,ios .
flutter pub get
flutter test
# Cihazda çalıştırın

# Android emülatörü/cihazı veya iOS Simulator seçiliyken
flutter run
```

Eğer Flutter'ın Android/iOS platform klasörleri proje içinde yoksa, önce aşağıdaki komutla standart platform dosyalarını oluşturun:

```bash
flutter create --project-name vakit_rehberi --platforms=android,ios .
```

Ardından README'nin platform ayarları bölümündeki izinleri ekleyin.

## Android ayarları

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

## İki kişilik ekip için görev paylaşımı önerisi

- **Geliştirici A — veri ve platform:** vakit API'si, Diyanet doğrulaması, konum, bildirimler, testler.
- **Geliştirici B — ürün ve arayüz:** ekran tasarımı, kullanıcı akışı, kıble pusulası, ayarlar, erişilebilirlik.
- İkiniz de PR incelemesi, gerçek cihaz testi ve sürüm notlarını birlikte yapın.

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
