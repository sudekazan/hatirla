# Mağaza sürümleri: adım adım

Uygulama yalnızca **test dağıtımıyla** kurulur: iPhone için TestFlight, Android için Google Play iç test.
Herkese açık yayın yapılmaz.

- Komutlar Mac'te, Terminal'de çalışır. Her kutu tek komuttur; sırayla yapıştırın.
- **Parolaları, anahtar dosyasını ve `key.properties` dosyasını kimseye göndermeyin, sohbete ya da repoya koymayın.**
- Mağaza sayfalarındaki düğme adları değişebilir. Ekranda farklı bir şey görürseniz durup sorun.

## 0. Hazırlık (her yüklemeden önce)

```bash
cd ~/hatirla
```

Klasör başka yerdeyse o yolu yazın. Xcode'un bu Mac'te yaptığı imza ayarları yeni sürümle çakışmasın diye kenara alınır
("No local changes to save" yazarsa sorun yok):

```bash
git stash push -m "xcode imza" -- mobile/ios
```

```bash
git switch main
```

```bash
git pull
```

```bash
cd mobile
```

```bash
flutter pub get
```

Aynı sürüm mağazaya iki kez yüklenemez. **İlk yüklemede bu bölümün kalanını atlayın.** Sonraki her yüklemede yapı numarası
bir artırılır. Dosyayı açın:

```bash
nano pubspec.yaml
```

`version: 1.0.0+1` satırında yalnızca `+` işaretinden sonraki sayıyı bir artırın (`1.0.0+2`, sonra `1.0.0+3` …).
Kaydetmek için Ctrl+O, Enter; çıkmak için Ctrl+X. Sonra repoya gönderin:

```bash
git commit -m "Yapi numarasi artirildi" -- pubspec.yaml
```

```bash
git push
```

## 1. Android imza anahtarı (yalnızca bir kez)

Bu anahtar uygulamanın yeni sürümlerini sizin yüklediğinizi kanıtlar.

```bash
"/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool" -genkeypair -keystore ~/hatirla-yukleme.jks -alias yukleme -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Hatirla"
```

Parola sorar; yazarken ekranda bir şey görünmez. Yalnızca harf ve rakamdan oluşan, en az 16 karakterlik bir parola seçin
ve bir parola yöneticisine kaydedin.

**Yedek:** `hatirla-yukleme.jks` dosyasını ve parolayı iki ayrı yerde saklayın (örneğin parola yöneticisi ve bir USB bellek).
Dosya kaybolursa Play Console'dan anahtar sıfırlama istenir; bu günler sürebilir.

Şimdi uygulamaya anahtarın yerini yazın (`mobile` klasöründeyken). "Parola:" deyince aynı parolayı yazıp Enter'a basın;
ekranda görünmez:

```bash
read -s "P?Parola: " && printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=yukleme\nkeyPassword=%s\n' "$HOME/hatirla-yukleme.jks" "$P" "$P" > android/key.properties; unset P
```

Dosyayı yalnızca siz okuyabilin:

```bash
chmod 600 android/key.properties ~/hatirla-yukleme.jks
```

Repoya girmediğini denetleyin. Komut dosyanın adını yazmalıdır; hiçbir şey yazmazsa durup sorun:

```bash
git check-ignore android/key.properties
```

## 2. Android paketlerini üretme

Google Play'e yüklenecek paket:

```bash
flutter build appbundle --release
```

Çıkan dosya: `mobile/build/app/outputs/bundle/release/app-release.aab`

Doğrudan kurulabilen yedek (APK):

```bash
flutter build apk --release
```

Çıkan dosya: `mobile/build/app/outputs/flutter-apk/app-release.apk`

`key.properties eksik` hatası gelirse 1. bölümdeki `Parola:` komutunu yeniden çalıştırın.

### APK'yı Samsung'a kabloyla kurma

Play kullanılamıyorsa asıl yol budur. Önce 5. bölümdeki gibi eski uygulamadaki kaydı silip uygulamayı kaldırın.

1. Telefonda **Otomatik Engelleyici**'yi kapatın, geliştirici seçeneklerinden **USB hata ayıklama**'yı açın, kabloyu takın,
   "USB hata ayıklamasına izin verilsin mi?" sorusuna **İzin ver** deyin.
2. Kurun; `Success` yazmalıdır:

   ```bash
   ~/Library/Android/sdk/platform-tools/adb install ~/hatirla/mobile/build/app/outputs/flutter-apk/app-release.apk
   ```

3. **USB hata ayıklama**'yı kapatın, **Otomatik Engelleyici**'yi yeniden açın.

Aynı anahtarla imzalanan yeni APK, `adb install -r` ile eskisinin üstüne kurulur; kayıtlar silinmez.

## 3. Google Play iç test

1. [Play Console](https://play.google.com/console) → **Uygulama oluştur**. Ad: `Hatırla`, dil: Türkçe, tür: Uygulama, ücretsiz.
2. **Test etme → Dahili test → Test kullanıcıları:** yeni bir e-posta listesi oluşturun; kendi Google hesabınızı,
   danışmanınkini ve gerekirse jürininkini ekleyin.
3. **Yeni sürüm oluştur:** Play uygulama imzalamayı kabul edin, `app-release.aab` dosyasını yükleyin,
   sürüm notuna "İlk deneme sürümü" yazın, kaydedip dahili teste gönderin.
4. **Test kullanıcıları** sekmesindeki katılım bağlantısını kopyalayın. Samsung'da bu bağlantıyı açın, teste katılın,
   Play Store'dan kurun. Bağlantının çalışması ilk seferde birkaç saat sürebilir.

Play'den kurulan sürüm Google'ın anahtarıyla, 2. bölümdeki APK sizin anahtarınızla imzalıdır. **Biri diğerinin üstüne kurulmaz.**
Sunuma kadar yalnızca Play sürümünü kullanın; APK yedektir. Google'ın 2027'de başlayan geliştirici doğrulaması nedeniyle
APK kurulumu ek onay ve bekleme isteyebilir.

## 4. iPhone: TestFlight

1. Xcode'da projeyi açın:

   ```bash
   open ios/Runner.xcworkspace
   ```

2. Solda **Runner** → **Signing & Capabilities** → **Team** listesinden ücretli geliştirici hesabınızı seçin.
   Bundle Identifier `com.sudekazan.hatirla` kalmalıdır. Xcode'u kapatın. Bu değişiklik repoya gönderilmez.
   Xcode'da **Run** ya da **Build** düğmesine basmayın; "Module 'audioplayers_darwin' not found" hatası verir.
   Derlemeyi her zaman Terminal'deki `flutter` komutu yapar.
3. [App Store Connect](https://appstoreconnect.apple.com) → **Uygulamalar → + → Yeni Uygulama:** platform iOS, ad `Hatırla`,
   dil Türkçe, paket kimliği `com.sudekazan.hatirla`, SKU `hatirla`. "Hatırla" adı alınmışsa `Hatırla: günlük görevler` yazın;
   telefonda görünen ad değişmez.
4. Paketi üretin:

   ```bash
   flutter build ipa
   ```

5. Mac App Store'dan ücretsiz **Transporter** uygulamasını kurun, geliştirici hesabınızla girin,
   `mobile/build/ios/ipa/` klasöründeki `.ipa` dosyasını içine sürükleyip gönderin.
6. App Store Connect → **TestFlight:** sürüm işlenince (genellikle yarım saat içinde) **Dahili Test** grubu oluşturun,
   kendinizi ekleyin. Başka biri eklenecekse önce **Kullanıcılar ve Erişim** bölümünden hesabı açılmalıdır.
   Dahili test Apple incelemesi beklemez.
7. iPhone'a App Store'dan **TestFlight** uygulamasını kurun, daveti kabul edin, Hatırla'yı yükleyin.

**TestFlight sürümü 90 gün çalışır.** Sunumdan önceki 90 gün içinde yeni bir sürüm yükleyin
(sunum mayıstaysa **mart sonunda**: 90 gün haziran sonuna kadar yeter).
Nisan 2027'den sonra Apple yalnızca Xcode 27 ile üretilen paketleri kabul edecek; o tarihten sonra yükleme gerekirse önce
Xcode güncellenmelidir.

## 5. Telefonlardaki eski uygulamadan geçiş

T2 denemesinden **önce** yapılır.

**Araştırmacı menüsü nasıl açılır?** Menü yazısızdır ve görünmez: ana ekranın **sağ üst köşesine 5 saniye basılı tutun**, sonra araştırmacı PIN'ini yazın.
PIN yalnızca katılımcı oluşturulunca bir kez gösterilir; o anda not edin. Unutulduysa paneldeki katılımcı sayfasından
**Yeni PIN üret**, sonra telefonu internete bağlayıp uygulamayı yeniden açın.

1. Telefon internetteyken eski uygulamada araştırmacı menüsünü açın.
2. **Bekleyen gönderim** 0 değilse **Şimdi gönder**'e dokunun. "Gönderilemedi" satırı varsa
   **Başarısızları yeniden dene**'ye dokunun.
3. **Bu telefondaki kaydı sil**'e dokunun. Uygulama "gönderilmemiş oturum var" derse yarım kalmış bir oturum vardır:
   aynı gün içindeyseniz oturumu bitirin, değilse uygulamayı kapatıp internet açıkken yeniden açın ve bir daha deneyin.
   **Kayıt silinmeden uygulamayı kaldırmayın;** gönderilmemiş oturum kaybolur.
4. **Samsung:** eski uygulamayı kaldırın, sonra Play'den kurun (imzası farklı olduğu için üstüne kurulmaz).
   **iPhone:** eski uygulamayı kaldırın, sonra TestFlight'tan kurun.
5. Panelde yeni katılımcı oluşturun, PIN'i not edin, yeni uygulamayla kaydolun.

## 6. Mağaza metinleri

**Ad:** Hatırla

**Kısa açıklama (en çok 80 karakter):** Bellek, dikkat ve tepki süresi için kısa günlük görevler. Tanı koymaz.

**Uzun açıklama:**

> Hatırla, Bandırma Onyedi Eylül Üniversitesi Yazılım Mühendisliği Bölümü'nde geliştirilen bir bitirme projesidir.
> Günde yaklaşık 5 dakika süren dört kısa görevle bellek, dikkat ve tepki süresini ölçer. Görevler okuma gerektirmez;
> yönergeler sesli ve görsel verilir.
>
> Uygulama tanı koymaz, tıbbi öneri vermez ve kullanana sonuç göstermez. Kullanmak için proje ekibinin verdiği kod gerekir.

**TestFlight test notu:** Uygulama kod ister. Kodu proje ekibinden alın; kurulum internet açıkken yapılır.

**Gizlilik adresi:** https://hatirla.sudenurkazan.com.tr/gizlilik

## 7. Formlarda sorulursa

İç testte bu formların çoğu istenmez. İstenirse yanıtlar:

| Soru | Yanıt |
|---|---|
| Reklam var mı? | Hayır |
| Hedef yaş | 18 ve üzeri |
| Uygulamanın bir bölümü girişle mi açılıyor? | Evet, tamamı: katılımcı kodu gerekir |
| Toplanan veriler | Sağlık bilgisi (görev sonuçları, uyku ve yorgunluk yanıtları), kullanıcı kimliği (rastgele kod), tanılama (telefon modeli, ekran ölçümü) |
| Veriler neden toplanıyor? | Uygulamanın çalışması için; reklam ya da izleme için değil |
| Veriler başkalarıyla paylaşılıyor mu? | Hayır |
| Aktarım şifreli mi? | Evet (HTTPS) |
| Silme istenebilir mi? | Evet; gizlilik sayfasında anlatılır |
| Tıbbi cihaz mı? | Hayır; tanı koymaz |
| Şifreleme kullanıyor mu? (Apple) | Yalnızca muaf olan standart HTTPS; uygulamanın içinde yanıtlıdır, sorulmamalıdır |

Emin olmadığınız bir soru çıkarsa yanıtlamadan önce sorun.
