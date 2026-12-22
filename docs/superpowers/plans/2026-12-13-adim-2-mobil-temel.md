# Adım 2: Mobil Temel — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Hatırla mobil uygulamasının görevlerden bağımsız temelini kurmak: kayıt (kod ve QR), yerel veritabanı ve gönderim kuyruğu, 14 günlük protokol motoru, günlük hatırlatma, ön sorular ve bitiş sorusu, ses altyapısı, kalibrasyon, oturum 0 kurulumu ve gizli araştırmacı menüsü.

**Mimari:** `mobile/` altında tek bir Flutter uygulaması (Dart paketi `hatirla`). Mantık saf Dart sınıflarındadır ve ekranlardan ayrıdır: `protocol/` (bugün ne yapılacak), `data/` (SQLite ve gönderim kuyruğu), `net/` (sunucu API'si). Ekranlar yalnızca bu sınıfları çağırır. Her deneme oluştuğu anda SQLite'a yazılır; oturum bitince kuyruğa girer ve internet olduğunda Adım 1'deki `/api/v1/sessions` ucuna gönderilir. Görevlerin kendisi (dört görev, uyaran setleri, alıştırma turu) Adım 3'tedir; bu adımda oturum akışı görev listesi boş olarak çalışır.

**Teknoloji:** Flutter 3.50 (stable), Dart 3.14, sqflite, http, flutter_secure_storage, flutter_zxing (QR), flutter_local_notifications + timezone + flutter_timezone, audioplayers, wakelock_plus, device_info_plus, package_info_plus, crypto, uuid, clock. Testlerde sqflite_common_ffi, fake_async ve `package:http/testing.dart`. Ses üretimi için Python betiği (`server/tools/generate_audio.py`).

**Tasarım belgesi:** `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (Bölüm 3, 4, 6, 7.1–7.4, 8.0, 8.5, 9, 10, 11.3, 14, 16.1, 16.5, 16.7, 16.8, 18)

**Sunucu sözleşmesi:** `server/app/api/schemas.py` (`EnrollRequest`, `EnrollResponse`, `MeResponse`, `SessionUpload`). Mobil taraf bu şemalara birebir uyar; uyduğu Görev 3'teki ortak örnek dosyayla iki tarafta da test edilir.

## Kapsam

**Bu adımda yapılanlar:**
- Flutter projesi, paket kimliği, dikey kilit, yazı büyütme sınırı, GitHub Actions'ta `flutter analyze` ve `flutter test`.
- Protokol motoru: günde tek oturum, kaçırılan gün, 21 gün sınırı, yarım oturum, oturum 15, telefon değişimi.
- Yerel veritabanı, denemelerin anında kaydı, oturumun sunucu biçimine dönüştürülmesi.
- API istemcisi ve gönderim kuyruğu (giderek uzayan bekleme, kalıcı hataların saklanması).
- Kayıt ekranı (elle kod ve QR), cihaz anahtarının güvenli depoda tutulması, açılışta `/me` ile güncelleme.
- Ses altyapısı: ses kataloğu, çalar, `metinler.tr.txt`, `generate_audio.py` (yer tutucu sesler ve Piper ile gerçek sesler).
- Günlük hatırlatma ve 2 saat sonraki ikinci hatırlatma.
- Ana ekran (14 nokta, BAŞLA), ön sorular (uyku, yorgunluk), bitiş sorusu (tek başına mı), teşekkür ekranları.
- Kalibrasyon (kare ölçümü + 12 denemelik basit tepki süresi) ve oturum 0 kurulum akışı.
- Gizli araştırmacı menüsü (köşeye 5 sn basma + PIN).
- Sahte saatle 14 günlük bütünleşik test (kaçırılan, internetsiz ve yarım günlerle).
- Gerçek telefonda deneme (Sudenur ile).

**Sonraki adımlara bırakılanlar:**
- Adım 3: Dört görev, `server/tools/generate_stimuli.py` ve `assets/stimuli/v1/`, oturum 0'daki deneme turu, oturum 15'teki gecikmeli hatırlama, nesne görselleri. Seçimli tepki görevinde zamanlama altyapısı yavaş çekimle sınanır; bu adımın kalibrasyonundaki ölçüm yöntemi o zaman gerekirse iyileştirilir.
- Adım 4: Paneldeki QR üretimi. Bu plan QR içeriğini belirler (karar 2), panel ona uyar.
- Adım 5: Mağaza sürümleri (TestFlight, imzalı APK), yavaş çekim doğrulaması, internetsiz çalışma testinin gerçek cihazla yapılması.
- Arka planda gönderim yapılmaz. Veri, uygulama bir sonraki açıldığında gönderilir (karar 6).

## Bu planın verdiği kararlar

Tasarım belgesinde açık kalan noktalar. Sudenur'un kontrol etmesi gerekenler **(kontrol et)** ile işaretlidir.
1. **Yerel veritabanı:** `sqflite` ve elle yazılmış SQL. Kod üretimi (drift, build_runner) gerektirmediği için daha sadedir. Testler aynı SQL'i `sqflite_common_ffi` ile bellekte çalıştırır.
2. **QR içeriği:** Yalnızca katılımcı kodu (ör. `K7M4QX`). Uygulama okunan metni sunucuyla aynı kuralla düzeltir (boşluk ve tire silinir, harfler büyütülür). Adım 4'teki panel bu biçimde QR üretir.
3. **QR kütüphanesi:** `flutter_zxing`. Tarama tamamen telefonda yapılır. `mobile_scanner` Android'de Google ML Kit kullandığı için seçilmedi (üçüncü taraf servis yok kuralı).
4. **Oturum 15:** Oturum 14'ün ertesi günü açılır ve yapılana kadar açık kalır. 21 gün sınırı yalnızca oturum 1–14 için geçerlidir. **(kontrol et)**
5. **21 gün sınırı:** Oturum 1'in takvim günü 1. gün sayılır. 21. günün sonuna kadar oturum yapılabilir (`session1Date.daysUntil(today) <= 20`). Sınır dolunca protokol `Expired` olur ve hatırlatmalar durur.
6. **Gönderim zamanı:** Uygulama açılınca, oturum bitince, uygulama ön plana dönünce ve açıkken 5 dakikada bir. Başarısız gönderimden sonra bekleme 1 dk ile başlar ve her seferinde iki katına çıkar, en fazla 6 saattir.
7. **Kalıcı hatalar:** 409 ve 422 cevabı alan oturum silinmez ve otomatik yeniden gönderilmez. "Başarısız" olarak işaretlenir ve araştırmacı menüsünde kodu ile görünür. Menüdeki "Yeniden dene" düğmesi onu tekrar kuyruğa koyar.
8. **Cihaz iptali:** 401 (`device_revoked` ya da `invalid_token`) alınınca gönderim durur, veriler telefonda kalır. Katılımcıya "araştırmacıyla iletişime geçin" ekranı (sesli) gösterilir.
9. **Telefon değişimi:** Yeni telefon kaydolunca sunucudaki oturum sıraları (`completed_session_indices`) yerel kayıtlarla birleştirilir ve protokol kaldığı yerden devam eder. Yeni telefonda oturum 0 tekrarlanmaz (sıra 0 sunucuda dolu). Günlük saati araştırmacı menüden seçer. Yeni telefonun kalibrasyonu yapılmaz; cihaz modeli `devices` tablosunda zaten kayıtlıdır. **(kontrol et)**
10. **Saatin geri alınması:** Telefonun takvim günü son oturumun gününden önceyse yeni oturum açılmaz (`DoneToday`). Böylece aynı güne iki oturum ya da eksi `gap_days` oluşmaz.
11. **Gece yarısı:** Oturumun günü başladığı gündür. Ekranda süren bir oturum gece yarısını geçerse normal biçimde biter. Yarım oturum kapatma işi yalnızca uygulama açılırken ve ana ekrana dönülürken yapılır, oturum sürerken yapılmaz.
12. **İkinci hatırlatma:** Günlük saatten 2 saat sonradır. Gece yarısını geçecekse (günlük saat 22:00 ya da sonrası) gönderilmez. Android'de tam zamanlı alarm izni istememek için `inexactAllowWhileIdle` kullanılır; bildirim birkaç dakika gecikebilir.
13. **Kalibrasyon ayrıntıları:** 12 denemenin bekleme süreleri sabit bir listedir (aşağıda, 1000–3000 ms). Zaman aşımı 3000 ms'dir. Daire çıkmadan yapılan dokunuş kaydedilmez. Kayıt: `task='calibration'`, `set_id='calibration-v1'`, `phase='test'`.
14. **Tepki süresi saati (bu adım için):** Uyaranın başlangıcı, uyaranı gösteren karenin `addPostFrameCallback` geri çağırmasında tek bir `Stopwatch` ile alınır. Yanıt `Listener.onPointerDown` içinde aynı `Stopwatch` ile alınır. Ham `PointerDownEvent.timeStamp` ayrıca `raw_event_ms` olarak saklanır. Adım 3'te yavaş çekim doğrulamasıyla gerekirse `FrameTiming` tabanlı yönteme geçilir.
15. **Yazı büyütme sınırı:** Sistem yazı ölçeği en fazla 1,3 kat. **(kontrol et)**
16. **Ön soru ölçeği:** Beş yüz simgesi soldan sağa 1→5 değerindedir. Uyku sorusunda 1 üzgün, 5 mutlu yüz; yorgunluk sorusunda 1 mutlu, 5 üzgün yüzdür (iyi uçta mutlu yüz). Simgeler Material `sentiment_*` simgeleridir.
17. **Uygulama sürümü:** `0.1.0+1`. `X-App-Version` başlığına `pubspec.yaml`'daki sürüm gönderilir.
18. **API adresi:** Varsayılan `https://hatirla.sudenurkazan.com.tr/api/v1`. Yerel sunucuyla denemek için `--dart-define=HATIRLA_API=http://10.0.2.2:8000/api/v1`. `http://` yalnızca hata ayıklama derlemesinde ve yalnızca `localhost`, `127.0.0.1`, `10.0.2.2` için kabul edilir.
19. **Ses dosyaları:** Biçim WAV (mono, 22050 Hz, 16 bit). Gerçek sesler üretilene kadar repoda 0,4 sn sessiz yer tutucular durur. Piper ile gerçek ses üretimi Sudenur'un bilgisayarında yapılır (Görev 12); ses modelinin lisansı repoda belirtilir.
20. **Çalışma dalı:** `adim-2-mobil-temel`. `main`'e birleştirme Sudenur'un onayıyla yapılır.

## Genel kısıtlar

- Flutter 3.50.x stable, Dart 3.14. `pubspec.yaml`: `environment: sdk: ^3.14.0`, `flutter: ">=3.50.0"`.
- Paket kimliği `com.sudekazan.hatirla`, Dart paketi `hatirla`, telefonda görünen ad `Hatırla`, sürüm `0.1.0+1`.
- Klasör, dosya ve kod tanımlayıcıları ASCII ve İngilizcedir. Ekrandaki her metin Türkçedir.
- Katılımcının gördüğü her ekran yazı okumadan anlaşılır olmalıdır: simge ve ses. Her yönergenin bir ses kaydı (`Cue`) vardır. Araştırmacı ekranları (kayıt, kurulum, menü) yazı içerebilir.
- Dokunma hedefleri en az 72 dp; BAŞLA düğmesi ve yüz/simge yanıtları en az 96 dp. Açık zemin, koyu içerik, renk tek başına anlam taşımaz.
- Ekran dikey kilitlidir. Oturum ve kalibrasyon boyunca ekran kapanmaz (`wakelock_plus`).
- Duvar saati her yerde `package:clock`'taki `clock.now()` ile okunur (testlerde sahte saat). Tepki süresi yalnızca `Stopwatch` ile ölçülür; `DateTime.now()` tepki süresi için kullanılmaz.
- Sunucuya giden zamanlar UTC ve `Z` ekli ISO 8601'dir (`DateTime.toUtc().toIso8601String()`). `local_date` `YYYY-MM-DD`'dir. `tz_offset_minutes` oturum başındaki yerel saat farkıdır.
- Değerler sunucuyla birebir aynıdır: görevler `object_location`, `flanker`, `choice_rt`, `spatial_span`, `calibration`, `shape_copy`; aşamalar `practice`, `warmup`, `test`, `study`, `immediate_recall`, `delayed_recall`; platformlar `ios`, `android`; durumlar `enrolled`, `active`, `completed`, `expired`, `withdrawn`; uyaran sürümü `v1`.
- Cihaz anahtarı yalnızca güvenli depoda (`flutter_secure_storage`) tutulur; SQLite'a, günlüğe ya da hata mesajına yazılmaz. Katılımcı verisi `print`/`debugPrint` ile yazdırılmaz.
- Firebase, analitik, hata raporlama, reklam ya da bulut servis kütüphanesi eklenmez. Yeni bir bağımlılık eklemeden önce bu kurala uyduğu kontrol edilir.
- Repo herkese açıktır: imza anahtarı, `key.properties`, IP adresi, e-posta, gerçek katılımcı kodu repoya girmez. Testlerde kod olarak `K7M4QX`, `TEST01` gibi uydurma değerler kullanılır.
- Testler: `cd mobile && flutter analyze` sorunsuz, `flutter test` geçer. Sunucu tarafına dokunan görevlerde `cd server && pytest -q` da geçer.
- Commit mesajları ASCII ve Türkçedir (ör. `Mobil: protokol motoru`). Her mesaj şu iki satırla biter:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
  `Claude-Session: https://claude.ai/code/session_013HrZWMEvJHU1J2XYVqEdtb`
- Commit'ler `adim-2-mobil-temel` dalına gönderilir.
- Bu kapsayıcıda Flutter kurulu değildir. Uygulayıcı Görev 1'in başında Flutter 3.50.3'ü `~/flutter` altına indirir (`https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.3-stable.tar.xz`) ve `PATH`'e ekler. iOS/Android derlemesi burada yapılmaz; gerçek cihaz denemesi Görev 12'de Sudenur'un bilgisayarında yapılır.

## İnceleme odağı

1. **Gece yarısını geçen oturum:** 23:50'de başlayan oturum 00:10'da biterse `local_date` başladığı gün kalmalı ve oturum `completed=true` olmalı; yarım sayılmamalı. Görev 2'deki `unfinished session from yesterday is finalized` ve Görev 8'deki `session crossing midnight completes normally` testleri bunu kontrol eder.
2. **Telefon değişimi:** Sunucuda 0–5 kayıtlı, telefonda kayıt yokken protokol oturum 6'dan devam etmeli, oturum 0 kurulumu istenmemeli ve `gap_days` boş gönderilmeli. Görev 2'deki `reenrolled phone continues from server indices` ve Görev 5'teki `enroll with server history goes to home` testleri.
3. **Telefon saatinin geri alınması:** Son oturum 10 Ocak'ta yapılmışken telefonun tarihi 9 Ocak'a çekilirse yeni oturum açılmamalı ve eksi `gap_days` oluşmamalı. Görev 2'deki `clock moved back blocks new session` testi.
4. **Geç günlük saat:** Günlük saat 22:30 ise ikinci hatırlatma ertesi güne kaymamalı, hiç kurulmamalı. Görev 7'deki `second reminder skipped when it crosses midnight` testi.
5. **Kalıcı sunucu hatası:** 422 ya da 409 alan oturum silinmemeli, sonsuza kadar yeniden denenmemeli, araştırmacı menüsünde görünmeli ve "Yeniden dene" ile tekrar gönderilebilmeli. Görev 4'teki `422 marks failed and keeps data` ve `retry failed requeues` testleri.

## Dosya yapısı

```
mobile/
  pubspec.yaml
  analysis_options.yaml
  README.md
  assets/audio/                 <cue>.wav ve metinler.tr.txt
  lib/
    main.dart                   bağımlılıkların kurulması, runApp
    app.dart                    HatirlaApp, tema, yazı ölçeği sınırı, ekran yönlendirme
    app_controller.dart         AppController: açılış işleri, hangi ekranın gösterileceği
    core/local_date.dart        LocalDate
    core/time.dart              isoUtc, tzOffsetMinutes
    protocol/protocol.dart      ProtocolState, computeProtocolState, sessionsToFinalize, dailyDoneCount
    data/local_db.dart          openLocalDb (şema)
    data/models.dart            SessionRecord, TrialRecord, CalibrationSummary, SyncSummary
    data/session_store.dart     SessionStore
    data/settings_store.dart    SettingsStore
    data/token_store.dart       TokenStore, SecureTokenStore, MemoryTokenStore
    data/uploader.dart          Uploader, retryDelay
    net/api_client.dart         ApiClient, ApiException, ServerState, EnrollResult, DeviceInfoPayload
    enroll/code.dart            normalizeCode, isValidCode
    enroll/enroll_controller.dart
    enroll/enroll_screen.dart
    audio/cues.dart             Cue
    audio/cue_player.dart       CuePlayer, AssetCuePlayer
    notifications/reminders.dart        Reminder, planReminders
    notifications/reminder_scheduler.dart ReminderScheduler, LocalNotificationScheduler
    session/session_flow.dart   SessionStep, stepsFor
    session/home_screen.dart
    session/session_screen.dart
    session/widgets.dart        FaceScale, BigIconChoice, DotsRow, HiddenCorner
    calibration/frame_stats.dart summarizeFrameIntervals
    calibration/calibration_screen.dart
    setup/setup_screen.dart     oturum 0 akışı
    researcher/pin.dart         verifyPin
    researcher/researcher_menu.dart
    rt/rt_clock.dart            RtClock
  test/
    support/fake_server.dart    sunucunun bellekteki taklidi (MockClient)
    support/test_db.dart        bellekte SQLite
    fixtures/session_upload_v1.json
    ... (görevlerde adı geçen test dosyaları)
server/
  tools/__init__.py
  tools/generate_audio.py
  tests/test_mobile_contract.py
  tests/test_generate_audio.py
.github/workflows/mobile.yml
```

---

### Görev 1: Flutter projesi ve sürekli entegrasyon

**Dosyalar:**
- Oluştur: `mobile/` (`flutter create`), `mobile/analysis_options.yaml`, `mobile/lib/app.dart`, `.github/workflows/mobile.yml`
- Değiştir: `mobile/pubspec.yaml`, `mobile/lib/main.dart`, `mobile/android/app/src/main/AndroidManifest.xml`, `mobile/ios/Runner/Info.plist`
- Test: `mobile/test/app_test.dart`

**Arayüzler:**
- Üretir: `class HatirlaApp extends StatelessWidget { const HatirlaApp({super.key, required Widget home}); }` — tema ve yazı ölçeği sınırı burada. `const double maxTextScale = 1.3;`

- [ ] **Adım 1: Flutter'ı kur ve projeyi oluştur**

Run: `flutter create --org com.sudekazan --project-name hatirla --platforms ios,android mobile`
Expected: `mobile/` oluşur; `flutter --version` 3.50.3 gösterir.

- [ ] **Adım 2: Kimlik ve ayarlar**
  - Android `applicationId` ve `namespace`: `com.sudekazan.hatirla`; `android:label="Hatırla"`; `<activity android:screenOrientation="portrait">`; izinler `CAMERA`, `INTERNET`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`.
  - iOS `CFBundleDisplayName` = `Hatırla`, bundle ID `com.sudekazan.hatirla`, `UISupportedInterfaceOrientations` yalnızca `UIInterfaceOrientationPortrait`, `NSCameraUsageDescription` = `Katılımcı kodunun QR'ını okutmak için kamera kullanılır.`
  - `pubspec.yaml`: `version: 0.1.0+1`; bağımlılıklar: `sqflite ^2.4.7`, `path ^1.9.1`, `http ^1.7.0`, `uuid ^4.7.0`, `clock ^1.1.3`, `crypto ^3.0.8`, `flutter_secure_storage ^11.2.0`, `flutter_zxing ^4.2.0`, `flutter_local_notifications ^23.0.4`, `timezone ^0.11.2`, `flutter_timezone ^5.1.1`, `audioplayers ^6.8.1`, `wakelock_plus ^1.8.2`, `device_info_plus ^13.3.0`, `package_info_plus ^10.2.2`; geliştirme: `flutter_lints ^6.0.0`, `sqflite_common_ffi ^2.4.8`, `fake_async ^1.3.3`. `assets: [assets/audio/]`.
  - `analysis_options.yaml`: `include: package:flutter_lints/flutter.yaml`, ek kurallar `prefer_const_constructors`, `avoid_print`.

- [ ] **Adım 3: Testi yaz**

```dart
testWidgets('text scale is clamped to 1.3', (tester) async {
  tester.platformDispatcher.textScaleFactorTestValue = 2.0;
  late double seen;
  await tester.pumpWidget(HatirlaApp(home: Builder(builder: (c) {
    seen = MediaQuery.textScalerOf(c).scale(10) / 10;
    return const SizedBox();
  })));
  expect(seen, closeTo(1.3, 0.001));
});
testWidgets('locale is Turkish', (tester) async {
  await tester.pumpWidget(const HatirlaApp(home: SizedBox()));
  expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).locale, const Locale('tr'));
});
```

- [ ] **Adım 4: Testin başarısız olduğunu gör**

Run: `cd mobile && flutter test test/app_test.dart`
Expected: FAIL (`HatirlaApp` tanımlı değil).

- [ ] **Adım 5: `HatirlaApp`'i yaz**

`MaterialApp` (`locale: Locale('tr')`, `flutter_localizations` delegeleri, açık tema, `debugShowCheckedModeBanner: false`); `builder` içinde `MediaQuery`'nin `textScaler`'ı `clamp(maxScaleFactor: maxTextScale)` ile sınırlanır. `main.dart` şimdilik `SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp])` çağırıp `HatirlaApp(home: Placeholder())` çalıştırır.

- [ ] **Adım 6: Testleri ve analizi çalıştır**

Run: `cd mobile && flutter analyze && flutter test`
Expected: `No issues found!` ve tüm testler PASS.

- [ ] **Adım 7: CI**

`.github/workflows/mobile.yml`: `push` ve `pull_request`'te, `paths: [mobile/**, .github/workflows/mobile.yml]`; `subosito/flutter-action@v2` ile `flutter-version: 3.50.3`, `channel: stable`; adımlar `flutter pub get`, `flutter analyze`, `flutter test` (`working-directory: mobile`).

- [ ] **Adım 8: Commit**

```bash
git add mobile .github/workflows/mobile.yml
git commit -m "Mobil: Flutter iskeleti ve CI"
```

---

### Görev 2: Tarih yardımcıları ve protokol motoru

**Dosyalar:**
- Oluştur: `mobile/lib/core/local_date.dart`, `mobile/lib/core/time.dart`, `mobile/lib/protocol/protocol.dart`
- Test: `mobile/test/core/local_date_test.dart`, `mobile/test/protocol/protocol_test.dart`

**Arayüzler:**
- Üretir:
  - `class LocalDate implements Comparable<LocalDate>` — `LocalDate(int year, int month, int day)`, `factory LocalDate.fromDateTime(DateTime local)`, `factory LocalDate.parse(String iso)`, `String toIso()`, `int daysUntil(LocalDate other)` (takvim günü farkı, yaz saatinden etkilenmez), `LocalDate addDays(int n)`, `==`, `hashCode`, `<`/`>` karşılaştırmaları `compareTo` ile.
  - `String isoUtc(DateTime t)`; `int tzOffsetMinutes(DateTime local)`.
  - `const int lastDailySession = 14; const int closingSession = 15; const int maxProtocolDays = 21;`
  - `enum ParticipantStatus { enrolled, active, completed, expired, withdrawn }` ve `ParticipantStatus parseStatus(String s)`.
  - `class SessionRecord { final String id; final int index; final LocalDate localDate; final bool completed; final bool finalized; }`
  - `sealed class ProtocolState` alt sınıfları: `NeedsSetup()`, `StartSession(int index, int? gapDays)`, `ResumeSession(String id, int index)`, `DoneToday()`, `Finished()`, `Expired()`, `Withdrawn()`.
  - `ProtocolState computeProtocolState({required LocalDate today, required List<SessionRecord> local, required Set<int> serverIndices, required LocalDate? session1Date, required ParticipantStatus status})`
  - `List<String> sessionsToFinalize(LocalDate today, List<SessionRecord> local)` — bugünden önce başlamış, bitmemiş (`finalized == false`) oturumların kimlikleri.
  - `int dailyDoneCount(List<SessionRecord> local, Set<int> serverIndices)` — 1–14 arası dolu sıra sayısı (ana ekrandaki noktalar).

`computeProtocolState` kuralları, sırayla:
1. `withdrawn` → `Withdrawn`; `completed` → `Finished`; `expired` → `Expired`.
2. Sıra kümesi = yerel sıralar ∪ `serverIndices`. 0 yoksa → `NeedsSetup`.
3. Bugün başlamış, bitmemiş yerel oturum varsa → `ResumeSession`.
4. Yerel oturumların en son günü bugün ya da bugünden sonraysa → `DoneToday` (karar 10).
5. `next = max + 1`. `next > 15` → `Finished`. `next == 15` → `StartSession(15, gap)`.
6. `2 <= next <= 14` ve `session1Date.daysUntil(today) >= 21` → `Expired`.
7. Değilse `StartSession(next, gap)`. `gap`, yerel `next-1` oturumunun gününden bugüne gün sayısıdır; o oturum yerelde yoksa `null`.

Bu fonksiyon, `sessionsToFinalize`'ın döndürdüğü oturumları bitmiş sayar; onları gerçekten kapatmak çağıranın işidir (Görev 5).

- [ ] **Adım 1: Testleri yaz**

```dart
// local_date_test.dart
test('daysUntil ignores DST and month ends', () {
  expect(LocalDate(2027, 3, 27).daysUntil(LocalDate(2027, 4, 2)), 6);
  expect(LocalDate(2026, 12, 31).daysUntil(LocalDate(2027, 1, 1)), 1);
});
test('iso round trip', () => expect(LocalDate.parse('2027-01-05').toIso(), '2027-01-05'));
test('isoUtc ends with Z', () => expect(isoUtc(DateTime.utc(2027, 1, 5, 10)), '2027-01-05T10:00:00.000Z'));

// protocol_test.dart — r(i, 'YYYY-MM-DD', completed:, finalized:) kısa yardımcıdır
final d = LocalDate.parse;
test('no session 0 needs setup', () { expect(state(today: d('2027-01-05'), local: []), isA<NeedsSetup>()); });
test('session 0 today means done today', () {
  expect(state(today: d('2027-01-05'), local: [r(0, '2027-01-05')]), isA<DoneToday>());
});
test('day after session 0 starts session 1 with gap 1', () {
  final s = state(today: d('2027-01-06'), local: [r(0, '2027-01-05')]) as StartSession;
  expect((s.index, s.gapDays), (1, 1));
});
test('missed day shifts index and records gap', () {
  final s = state(today: d('2027-01-09'), local: [r(0, '2027-01-05'), r(1, '2027-01-06')],
      session1Date: d('2027-01-06')) as StartSession;
  expect((s.index, s.gapDays), (2, 3));
});
test('unfinished session today resumes', () {
  final s = state(today: d('2027-01-06'), local: [r(0, '2027-01-05'), r(1, '2027-01-06', completed: false, finalized: false)]);
  expect(s, isA<ResumeSession>());
});
test('unfinished session from yesterday is finalized and its index is used', () {
  final local = [r(0, '2027-01-05'), r(1, '2027-01-06', completed: false, finalized: false)];
  expect(sessionsToFinalize(d('2027-01-07'), local), [local[1].id]);
  expect((state(today: d('2027-01-07'), local: local) as StartSession).index, 2);
});
test('day 21 still allowed, day 22 expired', () {
  final local = [r(0, '2027-01-05'), r(1, '2027-01-06'), r(2, '2027-01-07')];
  expect(state(today: d('2027-01-26'), local: local, session1Date: d('2027-01-06')), isA<StartSession>());
  expect(state(today: d('2027-01-27'), local: local, session1Date: d('2027-01-06')), isA<Expired>());
});
test('session 15 offered after 14 even past day 21', () { /* 0..14 yerel, today = session1Date+25 */ expect(..., isA<StartSession>().having((s) => s.index, 'index', 15)); });
test('after 15 finished', () { /* 0..15 */ expect(..., isA<Finished>()); });
test('reenrolled phone continues from server indices', () {
  final s = state(today: d('2027-01-20'), local: [], serverIndices: {0, 1, 2, 3, 4, 5}, session1Date: d('2027-01-10')) as StartSession;
  expect((s.index, s.gapDays), (6, null));
});
test('clock moved back blocks new session', () {
  expect(state(today: d('2027-01-09'), local: [r(0, '2027-01-05'), r(1, '2027-01-10')]), isA<DoneToday>());
});
test('withdrawn wins', () { expect(state(today: d('2027-01-06'), local: [], status: ParticipantStatus.withdrawn), isA<Withdrawn>()); });
test('dailyDoneCount ignores 0 and 15', () { expect(dailyDoneCount([r(0, '2027-01-05'), r(1, '2027-01-06')], {1, 2, 15}), 2); });
```

- [ ] **Adım 2: Testlerin başarısız olduğunu gör**

Run: `cd mobile && flutter test test/core test/protocol`
Expected: FAIL (tanımlar yok).

- [ ] **Adım 3: Kodu yaz** — yukarıdaki imzalar ve kurallar. `daysUntil`, `DateTime.utc(...)` farkının gün sayısıyla hesaplanır.

- [ ] **Adım 4: Testleri çalıştır**

Run: `cd mobile && flutter test test/core test/protocol && flutter analyze`
Expected: PASS, `No issues found!`

- [ ] **Adım 5: Commit** — `git commit -m "Mobil: tarih yardimcilari ve protokol motoru"`

---

### Görev 3: Yerel veritabanı ve sunucu biçimi (ortak örnek dosya)

**Dosyalar:**
- Oluştur: `mobile/lib/data/local_db.dart`, `mobile/lib/data/models.dart`, `mobile/lib/data/session_store.dart`, `mobile/lib/data/settings_store.dart`, `mobile/test/support/test_db.dart`, `mobile/test/fixtures/session_upload_v1.json`, `server/tests/test_mobile_contract.py`
- Test: `mobile/test/data/session_store_test.dart`, `mobile/test/data/settings_store_test.dart`

**Arayüzler:**
- Tüketir: `LocalDate`, `SessionRecord`, `ParticipantStatus`, `isoUtc` (Görev 2).
- Üretir:
  - `Future<Database> openLocalDb({String? path, DatabaseFactory? factory})` — şema sürümü 1. Tablolar: `sessions` (id TEXT PK, session_index INTEGER UNIQUE, local_date, started_at, ended_at, tz_offset_minutes, gap_days, sleep, fatigue, alone, completed, finalized, stimulus_version, app_version, daily_time, calibration_json, upload_state TEXT CHECK in (`none`,`pending`,`sent`,`failed`), upload_error, attempts, next_attempt_at, sent_at), `task_runs` (id INTEGER PK AUTOINCREMENT, session_id, task, set_id, started_at, ended_at, interrupted, restarted), `trials` (run_id, trial_index, phase, stimulus_json, response_json, correct, onset_ms, response_ms, rt_ms, raw_event_ms, timed_out; UNIQUE(run_id, trial_index)), `settings` (key PK, value).
  - `test/support/test_db.dart`: `Future<Database> openTestDb()` — `sqfliteFfiInit()`, `databaseFactoryFfi`, `inMemoryDatabasePath`.
  - `class TrialRecord { int index; String phase; Map<String, Object?> stimulus; Map<String, Object?>? response; bool? correct; double? onsetMs, responseMs, rtMs, rawEventMs; bool timedOut; }`
  - `class CalibrationSummary { double refreshRateHz, frameIntervalMeanMs, frameIntervalSdMs, frameIntervalMaxMs; int framesMeasured; Map<String, Object> toJson(); }`
  - `class SyncSummary { int pending; List<(int index, String code)> failed; DateTime? lastSentAt; }`
  - `class SessionStore(Database db)`:
    - `Future<String> startSession({required int index, required LocalDate localDate, required DateTime startedAt, required int tzOffsetMinutes, required int? gapDays, required String appVersion, String stimulusVersion = 'v1', String? dailyTime})` → yeni UUID v4; `upload_state='none'`.
    - `Future<void> setAnswers(String id, {int? sleep, int? fatigue, bool? alone})` — verilen alanları yazar.
    - `Future<void> setCalibration(String id, CalibrationSummary c)`
    - `Future<int> startTaskRun(String sessionId, {required String task, required String setId, required DateTime startedAt, bool restarted = false})`
    - `Future<void> addTrial(int runId, TrialRecord t)` — tek INSERT, hemen.
    - `Future<void> endTaskRun(int runId, {required DateTime endedAt, bool interrupted = false})`
    - `Future<void> finishSession(String id, {required DateTime endedAt, required bool completed})` — `finalized=1`, `upload_state='pending'`, `attempts=0`, `next_attempt_at=endedAt`.
    - `Future<void> finalizeStale(String id, {required DateTime now})` — `completed=0`, `finalized=1`, `ended_at` boş, kuyruğa alır.
    - `Future<List<SessionRecord>> records()`
    - `Future<Map<String, Object?>> uploadPayload(String id)` — `SessionUpload` biçiminde; görev kayıtları id sırasıyla, denemeler `trial_index` sırasıyla; boş alanlar `null` olarak yazılır (`daily_time` ve `calibration` yoksa anahtar yazılmaz).
    - `Future<List<String>> dueUploads(DateTime now)` — `pending` ve `next_attempt_at <= now`, `session_index` artan.
    - `Future<void> markSent(String id, DateTime at)`; `Future<void> markRetry(String id, {required DateTime next, required int attempts})`; `Future<void> markFailed(String id, String code)`; `Future<int> requeueFailed(DateTime now)`; `Future<int> attemptsOf(String id)`.
    - `Future<SyncSummary> syncSummary()`; `Future<void> deleteAll()`.
  - `class SettingsStore(Database db)` — tipli alanlar: `ParticipantStatus status`, `String? dailyTime`, `String? pendingDailyTime`, `LocalDate? session1Date`, `String? pinHash`, `Set<int> serverIndices`, `int clockOffsetMs`, `bool deviceRevoked`, `bool updateRequired`, `DateTime? lastSentAt`. Her biri için `Future<T> get…()` ve `Future<void> set…(T)`. Ayrıca `Future<void> applyServerState(ServerState s, {required DateTime now})` Görev 4'te `ServerState` tanımlanınca eklenir.

- [ ] **Adım 1: Testleri yaz**

```dart
test('trial survives without finishing the session', () async {
  final db = await openTestDb(); final s = SessionStore(db);
  final id = await s.startSession(index: 1, localDate: LocalDate(2027, 1, 6), startedAt: DateTime.utc(2027, 1, 6, 7),
      tzOffsetMinutes: 180, gapDays: 1, appVersion: '0.1.0+1');
  final run = await s.startTaskRun(id, task: 'choice_rt', setId: 's01', startedAt: DateTime.utc(2027, 1, 6, 7, 1));
  await s.addTrial(run, trial(0));
  final reopened = SessionStore(db); // aynı veritabanı, yeni nesne = uygulama yeniden açıldı
  final p = await reopened.uploadPayload(id);
  expect((p['task_runs'] as List).single['trials'], hasLength(1));
  expect(p['completed'], false);
});
test('payload matches the shared fixture', () async {
  // fixture: oturum 0, kalibrasyon, 1 calibration görev kaydı, 2 deneme, daily_time "09:30"
  final p = await buildFixtureSession();
  final expected = jsonDecode(File('test/fixtures/session_upload_v1.json').readAsStringSync());
  expect(p, equals(expected));
});
test('timestamps are UTC with Z and local_date is the start day', () async { /* started 2027-01-06T20:50Z, tz +180 → local_date 2027-01-06 verilir */ });
test('dueUploads respects next_attempt_at and order', () async { /* index 3 ve 2 pending; 3'ün next_attempt_at'i ileride → yalnız [id2] */ });
test('finalizeStale marks partial and queues', () async { /* completed false, finalized true, pending */ });
test('requeueFailed puts failed back to pending', () async { /* markFailed → requeueFailed(now) == 1 → dueUploads içinde */ });
test('settings round trip', () async { /* her alan yazılıp okunur; serverIndices {0,3} */ });
```

`test/fixtures/session_upload_v1.json` elle yazılır; içinde `id` sabit bir UUID'dir (test, `startSession`'a bu kimliği verebilmek için `@visibleForTesting String? idOverride` parametresini kullanır).

- [ ] **Adım 2: Sunucu tarafı sözleşme testi**

```python
# server/tests/test_mobile_contract.py
FIXTURE = Path(__file__).resolve().parents[2] / "mobile/test/fixtures/session_upload_v1.json"

def test_mobile_fixture_is_valid_session_upload():
    payload = SessionUpload.model_validate_json(FIXTURE.read_text(encoding="utf-8"))
    assert payload.session_index == 0
    assert payload.calibration is not None
    assert payload.task_runs[0].task == "calibration"
```

- [ ] **Adım 3: Testlerin başarısız olduğunu gör**

Run: `cd mobile && flutter test test/data` ve `cd server && pytest -q tests/test_mobile_contract.py`
Expected: Dart tarafı FAIL (tanımlar yok); Python tarafı FAIL (dosya yok) — örnek dosya yazılınca Python testi geçmeli, geçmiyorsa örnek dosya sunucu şemasına uymuyordur.

- [ ] **Adım 4: Kodu yaz.** Boolean'lar SQLite'ta 0/1, JSON alanları `jsonEncode` ile metin.

- [ ] **Adım 5: Testleri çalıştır**

Run: `cd mobile && flutter test && flutter analyze` ve `cd server && pytest -q`
Expected: hepsi PASS.

- [ ] **Adım 6: Commit** — `git commit -m "Mobil: yerel veritabani ve sunucu bicimi"`

---

### Görev 4: API istemcisi ve gönderim kuyruğu

**Dosyalar:**
- Oluştur: `mobile/lib/net/api_client.dart`, `mobile/lib/data/uploader.dart`, `mobile/lib/data/token_store.dart`, `mobile/test/support/fake_server.dart`
- Değiştir: `mobile/lib/data/settings_store.dart` (`applyServerState`)
- Test: `mobile/test/net/api_client_test.dart`, `mobile/test/data/uploader_test.dart`

**Arayüzler:**
- Tüketir: `SessionStore`, `SettingsStore` (Görev 3), `ParticipantStatus`, `LocalDate` (Görev 2).
- Üretir:
  - `const String apiBase = String.fromEnvironment('HATIRLA_API', defaultValue: 'https://hatirla.sudenurkazan.com.tr/api/v1');`
  - `Uri checkedApiBase(String raw, {required bool debug})` — `https` değilse ve (debug değilse ya da host `localhost`/`127.0.0.1`/`10.0.2.2` değilse) `ArgumentError`.
  - `class DeviceInfoPayload { String platform, osVersion, model, appVersion; double? refreshRateHz; Map<String, Object?> toJson(); }`
  - `class ServerState { ParticipantStatus status; String? dailyTime; String pinHash; LocalDate? session1Date; Set<int> completed; DateTime serverTime; factory ServerState.fromJson(Map<String, Object?> j); }`
  - `class EnrollResult { String deviceToken; ServerState state; }`
  - `class ApiException implements Exception { final int? status; final String code; }` — ağ hatası ve zaman aşımı: `status == null`, `code == 'network'`; 422: `code == 'validation_error'`; diğerleri `detail.code`.
  - `abstract interface class TokenStore { Future<String?> read(); Future<void> write(String token); Future<void> clear(); }`; `SecureTokenStore` (flutter_secure_storage) ve `MemoryTokenStore`.
  - `class ApiClient({required Uri baseUrl, required http.Client client, required String appVersion, required TokenStore tokens, Duration timeout = const Duration(seconds: 20)})`:
    - `Future<EnrollResult> enroll(String code, DeviceInfoPayload info)`
    - `Future<ServerState> me()`
    - `Future<int> uploadSession(Map<String, Object?> payload)` — `trial_count` döner.
    - Her istekte `X-App-Version: <appVersion>`; `me` ve `uploadSession`'da `Authorization: Bearer <token>`.
  - `Duration retryDelay(int attempts)` — `attempts` ≥ 1; `min(1 dk × 2^(attempts−1), 6 sa)`.
  - `enum UploadRunResult { idle, allSent, someLeft, stopped }`
  - `class Uploader(SessionStore store, SettingsStore settings, ApiClient api)` — `Future<UploadRunResult> runOnce()`; aynı anda tek çalışma (ikinci çağrı ilkini bekler ve onun sonucunu döner).
  - `test/support/fake_server.dart`: `class FakeServer { MockClient get client; bool online; Map<String, Map<String, Object?>> sessions; Set<String> revokedTokens; int? forceStatus; String? forceCode; }` — `/enroll`, `/me`, `/sessions` uçlarını sunucunun kurallarıyla taklit eder: id'ye göre "varsa değiştir", aynı sıra farklı id → 409 `session_index_conflict`, eksik zorunlu alan → 422. `online == false` iken `http.ClientException` fırlatır.

Gönderim kuralları (`runOnce`): `deviceRevoked` doğruysa hiç denemez. `dueUploads(clock.now())` sırasıyla:
- 200 → `markSent`, `settings.lastSentAt`.
- `network`, 5xx, 429 → `markRetry(next: now + retryDelay(attempts+1))`, döngüyü bitir (`someLeft`).
- 426 → `settings.updateRequired = true`, `markRetry`, döngüyü bitir.
- 401 → `settings.deviceRevoked = true`, döngüyü bitir (`stopped`); oturum `pending` kalır.
- 403 `participant_withdrawn` → `settings.status = withdrawn`, `stopped`.
- 409, 422 → `markFailed(code)`, sıradakiyle devam et.

- [ ] **Adım 1: Testleri yaz**

```dart
test('enroll sends code and device info with version header', () async { /* MockClient isteği yakalar: path /api/v1/enroll, X-App-Version 0.1.0+1, body.code K7M4QX; cevaptan pinHash, completed {0,1} okunur */ });
test('error detail code is surfaced', () async { /* 409 {"detail":{"code":"device_already_enrolled"}} → ApiException(409, device_already_enrolled) */ });
test('422 list detail becomes validation_error', () async {});
test('network failure becomes network code', () async {});
test('http base rejected outside debug localhost', () {
  expect(() => checkedApiBase('http://example.org/api/v1', debug: true), throwsArgumentError);
  expect(checkedApiBase('http://10.0.2.2:8000/api/v1', debug: true).host, '10.0.2.2');
  expect(() => checkedApiBase('http://10.0.2.2:8000/api/v1', debug: false), throwsArgumentError);
});
test('retryDelay doubles and caps', () {
  expect(retryDelay(1), const Duration(minutes: 1));
  expect(retryDelay(3), const Duration(minutes: 4));
  expect(retryDelay(20), const Duration(hours: 6));
});
test('offline keeps session pending and schedules retry', () async { /* online=false → someLeft; attemptsOf == 1; dueUploads(now) boş; now+1dk'da dolu */ });
test('resend of same session is stored once on server', () async { /* aynı id iki kez gönderilir → fake.sessions.length == 1 */ });
test('422 marks failed and keeps data', () async { /* forceStatus 422 → syncSummary.failed == [(1,'validation_error')], uploadPayload hâlâ okunur, sonraki runOnce bu oturumu denemez */ });
test('retry failed requeues', () async { /* requeueFailed → runOnce allSent */ });
test('revoked device stops and keeps pending', () async { /* 401 device_revoked → stopped, settings.deviceRevoked true, oturum pending */ });
test('withdrawn participant stops', () async {});
test('concurrent runOnce does not double send', () async { /* iki runOnce aynı anda → fake'e tek istek */ });
```

- [ ] **Adım 2: Başarısız olduğunu gör** — Run: `cd mobile && flutter test test/net test/data/uploader_test.dart` → FAIL.
- [ ] **Adım 3: Kodu yaz.** `SettingsStore.applyServerState(s, now:)`: durum, günlük saat (yalnızca `pendingDailyTime` boşsa), PIN özeti, oturum 1 günü, `serverIndices`, `clockOffsetMs = s.serverTime − now`.
- [ ] **Adım 4: Testleri çalıştır** — Run: `cd mobile && flutter test && flutter analyze` → PASS.
- [ ] **Adım 5: Commit** — `git commit -m "Mobil: API istemcisi ve gonderim kuyrugu"`

---

### Görev 5: Kayıt ekranı ve uygulama yönlendirmesi

**Dosyalar:**
- Oluştur: `mobile/lib/enroll/code.dart`, `mobile/lib/enroll/enroll_controller.dart`, `mobile/lib/enroll/enroll_screen.dart`, `mobile/lib/app_controller.dart`
- Değiştir: `mobile/lib/main.dart`, `mobile/lib/app.dart`
- Test: `mobile/test/enroll/code_test.dart`, `mobile/test/enroll/enroll_controller_test.dart`, `mobile/test/app_controller_test.dart`

**Arayüzler:**
- Tüketir: `ApiClient`, `TokenStore`, `ServerState`, `ApiException` (Görev 4); `SessionStore`, `SettingsStore` (Görev 3); `computeProtocolState`, `sessionsToFinalize` (Görev 2).
- Üretir:
  - `String normalizeCode(String raw)` — sunucudaki `normalize_code` ile aynı: boşluk ve `-` silinir, yalnızca ASCII `a–z` büyütülür.
  - `bool isValidCode(String normalized)` — `^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{6}$`.
  - `String enrollErrorMessage(ApiException e)` — kod → Türkçe metin:
    - `invalid_code`: "Kod bulunamadı. Kodu kontrol edin."
    - `device_already_enrolled`: "Bu katılımcının başka bir telefonu kayıtlı. Önce panelden eski telefonu iptal edin."
    - `participant_withdrawn`: "Bu katılımcı çalışmadan ayrılmış."
    - `rate_limited`: "Çok fazla deneme yapıldı. Bir dakika sonra tekrar deneyin."
    - `update_required`: "Uygulamanın yeni sürümünü yükleyin."
    - `network`: "Sunucuya ulaşılamadı. İnternet bağlantısını kontrol edin."
    - diğer: "Beklenmeyen bir hata oluştu (<kod>)."
  - `class EnrollController({required ApiClient api, required TokenStore tokens, required SettingsStore settings, required Future<DeviceInfoPayload> Function() deviceInfo})` — `Future<String?> enroll(String raw)`: geçersiz koda istek göndermez ve "Kod 6 karakter olmalı." döner; başarıda anahtarı yazar, `applyServerState` çağırır, `null` döner; hatada `enrollErrorMessage`.
  - `enum AppScreen { enroll, setup, home, revoked, thanks }`
  - `abstract interface class ReminderScheduler { Future<void> reschedule(); }` ve `class NoopReminderScheduler` (Görev 7 gerçeğini yazar).
  - `class AppController extends ChangeNotifier({required SessionStore sessions, required SettingsStore settings, required TokenStore tokens, required ApiClient api, required Uploader uploader, required ReminderScheduler reminders})`:
    - `AppScreen get screen`, `ProtocolState get state`, `int get dotsDone`.
    - `Future<void> start()` — sırayla: anahtar yoksa `enroll`; `sessionsToFinalize` → `finalizeStale`; `/me` (hata yutulur, 401'de `deviceRevoked`); `uploader.runOnce()`; `reminders.reschedule()`; ekranı hesapla.
    - `Future<void> refresh()` — `/me` olmadan, yerel veriden yeniden hesaplar (oturum bitince ve ön plana dönünce çağrılır).
    - Ekran kuralı: anahtar yok → `enroll`; `deviceRevoked` → `revoked`; `Withdrawn`/`Finished`/`Expired` → `thanks`; `NeedsSetup` ya da `ResumeSession(index: 0)` → `setup`; diğerleri → `home`.
    - Protokol bitmiş, bekleyen gönderim yok ve son oturumun bitişinden 7 gün geçmişse `sessions.deleteAll()` (tasarım belgesi Bölüm 10).
  - `main.dart`: bağımlılıkları kurar (`openLocalDb`, `SecureTokenStore`, `ApiClient(checkedApiBase(apiBase, debug: kDebugMode))`, `PackageInfo` sürümü, `DeviceInfoPlugin` ile `DeviceInfoPayload`), `AppController.start()`; uygulama ön plana dönünce `uploader.runOnce()` + `refresh()`, açıkken 5 dakikada bir `runOnce()`.
  - `EnrollScreen`: araştırmacı ekranı. Üstte QR okuyucu (`flutter_zxing` `ReaderWidget`, yalnızca QR biçimi); okunan metin `normalizeCode` ile kod alanına yazılır ve kayıt başlar. Altta 6 karakterlik kod alanı (büyük harf, otomatik düzeltme kapalı) ve "Kaydet" düğmesi. Hata metni alanın altında.

- [ ] **Adım 1: Testleri yaz**

```dart
test('normalizeCode matches server rules', () {
  expect(normalizeCode(' k7m4-qx '), 'K7M4QX');
  expect(normalizeCode('k7 m4 qx'), 'K7M4QX');
});
test('isValidCode rejects ambiguous characters', () {
  expect(isValidCode('K7M4QX'), isTrue);
  expect(isValidCode('K7M4Q0'), isFalse); // 0 alfabede yok
  expect(isValidCode('K7M4Q'), isFalse);
});
test('invalid code is not sent', () async { /* enroll('12') → mesaj, fake.requests boş */ });
test('enroll stores token and server state', () async { /* token okunur, settings.pinHash dolu, serverIndices {} */ });
test('device_already_enrolled message', () async {});
test('enroll with server history goes to home', () async {
  // FakeServer bu kod için {0..5} döner → AppController.start() sonrası screen == home, state StartSession(6, null)
});
test('fresh enrollment goes to setup', () async { /* screen == setup */ });
test('stale unfinished session is finalized on start', () async { /* dünden kalan bitmemiş oturum → start() sonrası completed false, pending */ });
test('revoked device shows revoked screen', () async {});
test('withdrawn status shows thanks', () async {});
```

- [ ] **Adım 2: Başarısız olduğunu gör** — `cd mobile && flutter test test/enroll test/app_controller_test.dart` → FAIL.
- [ ] **Adım 3: Kodu yaz.** `HatirlaApp`'in `home`'u `AppController.screen`'e göre `EnrollScreen`, `SetupScreen` (Görev 9'a kadar yer tutucu), `HomeScreen` (Görev 8'e kadar yer tutucu), `RevokedScreen`, `ThanksScreen` (Görev 8) seçer.
- [ ] **Adım 4: Testleri çalıştır** — `cd mobile && flutter test && flutter analyze` → PASS.
- [ ] **Adım 5: Commit** — `git commit -m "Mobil: kayit ekrani ve uygulama yonlendirmesi"`

---

### Görev 6: Ses altyapısı

**Dosyalar:**
- Oluştur: `mobile/lib/audio/cues.dart`, `mobile/lib/audio/cue_player.dart`, `mobile/assets/audio/metinler.tr.txt`, `mobile/assets/audio/*.wav` (yer tutucu), `mobile/assets/audio/LISANS.md`, `server/tools/__init__.py`, `server/tools/generate_audio.py`
- Test: `mobile/test/audio/cues_test.dart`, `server/tests/test_generate_audio.py`

**Arayüzler:**
- Üretir:
  - `enum Cue { homeStart, doneToday, qSleep, qFatigue, qAlone, sessionThanks, allDone, calibIntro, calibDone, contactResearcher }`; `String get id` → `home_start`, `done_today`, `q_sleep`, `q_fatigue`, `q_alone`, `session_thanks`, `all_done`, `calib_intro`, `calib_done`, `contact_researcher`; `String get assetPath` → `audio/<id>.wav`.
  - `abstract interface class CuePlayer { Future<void> play(Cue cue); Future<void> stop(); }`; `class AssetCuePlayer implements CuePlayer` (audioplayers, `AssetSource`, önceki sesi durdurup yenisini çalar); `class RecordingCuePlayer implements CuePlayer { final List<Cue> played; }` (testler için, `lib/audio/` altında).
  - `metinler.tr.txt` biçimi: her satır `<id>\t<metin>`; `#` ile başlayan satır açıklamadır. Metinler:
    - `home_start`: Bugünkü görevlere başlamak için büyük düğmeye dokunun.
    - `done_today`: Bugünkü görevler tamam. Yarın görüşmek üzere.
    - `q_sleep`: Dün gece nasıl uyudunuz? Size uyan yüze dokunun.
    - `q_fatigue`: Şu an ne kadar yorgunsunuz? Size uyan yüze dokunun.
    - `q_alone`: Görevleri tek başınıza mı yaptınız? Tek başınıza yaptıysanız tek kişiye, yardım aldıysanız iki kişiye dokunun.
    - `session_thanks`: Teşekkürler, bugünkü görevler bitti.
    - `all_done`: Tüm görevler tamamlandı. Teşekkür ederiz.
    - `calib_intro`: Ekranın ortasında büyük bir daire belirince ekranın herhangi bir yerine hemen dokunun.
    - `calib_done`: Teşekkürler.
    - `contact_researcher`: Lütfen araştırmacıyla iletişime geçin.
  - `server/tools/generate_audio.py`: `def read_texts(path: Path) -> dict[str, str]` (tekrarlı id ya da boş metin → `ValueError`); `def write_placeholder(path: Path, seconds: float = 0.4) -> None` (mono, 22050 Hz, 16 bit sessiz WAV, `wave` modülü); `def synthesize_piper(text: str, out: Path, model: Path) -> None` (`piper --model <model> --output_file <out>`, metin stdin'den); komut satırı: `python -m tools.generate_audio (--placeholder | --piper-model PATH) [--only ID ...]`, çıktı `mobile/assets/audio/<id>.wav`.

- [ ] **Adım 1: Testleri yaz**

```dart
test('every cue has a text line and an asset file', () {
  final lines = File('assets/audio/metinler.tr.txt').readAsLinesSync()
      .where((l) => l.trim().isNotEmpty && !l.startsWith('#'))
      .map((l) => l.split('\t').first).toSet();
  for (final c in Cue.values) {
    expect(lines, contains(c.id));
    expect(File('assets/${c.assetPath}').existsSync(), isTrue, reason: c.id);
  }
});
```

```python
def test_read_texts_rejects_duplicates(tmp_path): ...  # iki "home_start" satırı → ValueError
def test_placeholder_is_valid_wav(tmp_path):
    out = tmp_path / "x.wav"; write_placeholder(out)
    with wave.open(str(out)) as w:
        assert (w.getnchannels(), w.getframerate(), w.getsampwidth()) == (1, 22050, 2)
def test_repo_texts_parse():
    texts = read_texts(REPO / "mobile/assets/audio/metinler.tr.txt")
    assert "home_start" in texts
```

- [ ] **Adım 2: Başarısız olduğunu gör** — Dart ve Python testleri FAIL.
- [ ] **Adım 3: Kodu yaz ve yer tutucuları üret** — Run: `cd server && python -m tools.generate_audio --placeholder` → 10 WAV dosyası. `LISANS.md`: "Şu an yer tutucu (sessiz) dosyalar. Gerçek sesler Piper ile üretilecek; kullanılan ses modelinin adı ve lisansı buraya yazılacak."
- [ ] **Adım 4: Testleri çalıştır** — `cd mobile && flutter test && flutter analyze` ve `cd server && pytest -q` → PASS.
- [ ] **Adım 5: Commit** — `git commit -m "Mobil: ses altyapisi ve ses uretim betigi"`

---

### Görev 7: Günlük hatırlatma

**Dosyalar:**
- Oluştur: `mobile/lib/notifications/reminders.dart`, `mobile/lib/notifications/reminder_scheduler.dart`
- Değiştir: `mobile/lib/main.dart` (`NoopReminderScheduler` yerine gerçeği)
- Test: `mobile/test/notifications/reminders_test.dart`

**Arayüzler:**
- Tüketir: `LocalDate` (Görev 2), `SettingsStore`, `SessionStore` (Görev 3), `computeProtocolState` (Görev 2), `ReminderScheduler` (Görev 5).
- Üretir:
  - `enum ReminderKind { first, second }`; `class Reminder { final int id; final DateTime at; final ReminderKind kind; }` — `at` yerel saattir.
  - `List<Reminder> planReminders({required DateTime now, required String dailyTime, required bool doneToday, required LocalDate? lastDay, int horizonDays = 21})`:
    - Günler: bugünden başlayarak `horizonDays` gün, `lastDay` varsa onu geçmeden.
    - Her gün: ilk hatırlatma `dailyTime`'da, ikinci 2 saat sonra; ikinci gece yarısını geçiyorsa eklenmez.
    - Bugün: `doneToday` ise ikisi de eklenmez; saati geçmiş olan eklenmez.
    - `id = gün_sırası * 2 + (kind == second ? 1 : 0)`; `gün_sırası`, bugünden itibaren 0, 1, 2…
  - `LocalDate? reminderLastDay(ProtocolState s, LocalDate? session1Date, LocalDate today)` — `Finished`/`Expired`/`Withdrawn` → bugünden önceki gün (hiç hatırlatma yok); oturum 15 bekleniyorsa → bugün + 7; `session1Date` varsa → `session1Date + 20`; yoksa `null`.
  - `class LocalNotificationScheduler implements ReminderScheduler` — `Future<void> init()` (`tz.initializeTimeZones()`, `FlutterTimezone.getLocalTimezone()`), `Future<bool> requestPermission()`, `reschedule()`: önce `cancelAll`, sonra plandaki her hatırlatma için `zonedSchedule` (`AndroidScheduleMode.inexactAllowWhileIdle`, kanal `daily`, başlık "Hatırla", metin "Bugünkü görevler sizi bekliyor."). Günlük saat yoksa hiçbir şey kurmaz.

- [ ] **Adım 1: Testleri yaz**

```dart
test('two reminders per day from today', () {
  final r = planReminders(now: DateTime(2027, 1, 6, 8), dailyTime: '09:30', doneToday: false, lastDay: LocalDate(2027, 1, 7));
  expect(r.map((x) => (x.id, x.at)), [
    (0, DateTime(2027, 1, 6, 9, 30)), (1, DateTime(2027, 1, 6, 11, 30)),
    (2, DateTime(2027, 1, 7, 9, 30)), (3, DateTime(2027, 1, 7, 11, 30)),
  ]);
});
test('done today skips today', () { /* doneToday true → ilk id 2 */ });
test('past times today are skipped', () { /* now 10:00 → today yalnız 11:30 */ });
test('second reminder skipped when it crosses midnight', () {
  final r = planReminders(now: DateTime(2027, 1, 6, 8), dailyTime: '22:30', doneToday: false, lastDay: LocalDate(2027, 1, 6));
  expect(r.map((x) => x.kind), [ReminderKind.first]);
});
test('finished protocol plans nothing', () { /* reminderLastDay(Finished(), ...) bugünden önce → planReminders boş */ });
```

- [ ] **Adım 2: Başarısız olduğunu gör** — FAIL.
- [ ] **Adım 3: Kodu yaz.** `reschedule()`, `AppController`'ın kullandığı aynı protokol hesabını kullanır: `doneToday = state is DoneToday`.
- [ ] **Adım 4: Testleri çalıştır** — `cd mobile && flutter test && flutter analyze` → PASS.
- [ ] **Adım 5: Commit** — `git commit -m "Mobil: gunluk hatirlatma"`

---

### Görev 8: Ana ekran ve günlük oturum akışı

**Dosyalar:**
- Oluştur: `mobile/lib/session/session_flow.dart`, `mobile/lib/session/home_screen.dart`, `mobile/lib/session/session_screen.dart`, `mobile/lib/session/widgets.dart`, `mobile/lib/session/simple_screens.dart` (`ThanksScreen`, `RevokedScreen`)
- Test: `mobile/test/session/session_flow_test.dart`, `mobile/test/session/home_screen_test.dart`, `mobile/test/session/session_screen_test.dart`

**Arayüzler:**
- Tüketir: `AppController`, `ProtocolState` (Görev 2, 5), `SessionStore` (Görev 3), `Uploader` (Görev 4), `CuePlayer`, `Cue` (Görev 6), `ReminderScheduler` (Görev 5/7).
- Üretir:
  - `abstract class TaskStep { String get task; Widget build(TaskStepContext ctx); void onInterrupted(); }` — Adım 3'teki görevler bunu uygular. `class TaskStepContext { SessionStore store; String sessionId; CuePlayer cues; VoidCallback done; }`
  - `sealed class SessionStep`: `PreQuestions()`, `RunTask(TaskStep step)`, `EndQuestion()`, `Thanks(Cue cue)`.
  - `List<SessionStep> stepsFor(int index, {required bool answered, required Set<String> finishedTasks, required List<TaskStep> dailyTasks, required List<TaskStep> closingTasks})`:
    - 1–14: `answered` değilse `PreQuestions`; `dailyTasks`'tan bitmemişler sırayla `RunTask`; `EndQuestion`; `Thanks(Cue.sessionThanks)`.
    - 15: `closingTasks`'tan bitmemişler, `Thanks(Cue.allDone)`.
    - Bu adımda `dailyTasks` ve `closingTasks` boş listedir.
  - `HomeScreen` (`StartSession`/`ResumeSession` durumunda): üstte 14 nokta (`DotsRow(done: dotsDone)`), ortada en az 96 dp yüksekliğinde tek büyük ▶ düğmesi, altta 🔊 "tekrar dinle" düğmesi (en az 72 dp). Açılışta `Cue.homeStart` çalar. `DoneToday` durumunda düğme yoktur; noktalar ve `Cue.doneToday`. Sağ üstte görünmez `HiddenCorner` (72×72 dp, 5 sn basılı tutulunca `onUnlock`).
  - `HiddenCorner({required VoidCallback onUnlock, Duration hold = const Duration(seconds: 5)})` — `Listener` ile basma başında zamanlayıcı başlar, parmak kalkınca ya da iptalde durur.
  - `FaceScale({required ValueChanged<int> onSelected, required bool happyIsHigh})` — 5 düğme, soldan sağa 1→5, her biri en az 96 dp; simgeler `sentiment_very_dissatisfied` … `sentiment_very_satisfied`, `happyIsHigh == false` iken sıra ters.
  - `BigIconChoice` — bitiş sorusu: `Icons.person` (tek başına → `alone: true`) ve `Icons.people` (`alone: false`), her biri en az 96 dp.
  - `SessionScreen({required AppController app, required ProtocolState start})` — `StartSession` ise `startSession(index, localDate: bugün, startedAt: clock.now().toUtc(), tzOffsetMinutes, gapDays, dailyTime: pendingDailyTime)` ve `pendingDailyTime` temizlenir; `ResumeSession` ise kaldığı adımdan sürer. Ekran açıkken `WakelockPlus.enable()`. Uygulama arka plana geçerse o anki `TaskStep.onInterrupted()` çağrılır. Son adımdan sonra `finishSession(completed: true)`, `uploader.runOnce()`, `reminders.reschedule()`, `app.refresh()`.
  - `ThanksScreen(cue: Cue.allDone)` ve `RevokedScreen(cue: Cue.contactResearcher)`: büyük simge + ses, düğme yok (yalnızca `HiddenCorner`).

- [ ] **Adım 1: Testleri yaz**

```dart
test('daily session steps without tasks', () {
  expect(stepsFor(3, answered: false, finishedTasks: {}, dailyTasks: [], closingTasks: []).map((s) => s.runtimeType),
      [PreQuestions, EndQuestion, Thanks]);
});
test('resume skips answered questions', () { /* answered true → [EndQuestion, Thanks] */ });
test('closing session thanks with allDone', () { /* index 15 → [Thanks(allDone)] */ });
testWidgets('home start button is at least 96 dp and plays cue', (t) async { /* getSize(find.byKey(Key('start'))).height >= 96; player.played == [Cue.homeStart] */ });
testWidgets('done today shows no start button', (t) async {});
testWidgets('hidden corner needs 5 seconds', (t) async { /* 4 sn basılı → onUnlock yok; 5 sn → var */ });
testWidgets('fatigue scale puts happy face at 1', (t) async {});
testWidgets('full daily session is stored and queued', (t) async {
  // uyku 4, yorgunluk 2, tek başına → oturum completed true, sleep 4, fatigue 2, alone true, pending; uploader çağrıldı
});
testWidgets('session crossing midnight completes normally', (t) async {
  // withClock: 23:50'de başlat, 00:10'da bitir → local_date başlangıç günü, completed true
});
```

- [ ] **Adım 2: Başarısız olduğunu gör** — FAIL.
- [ ] **Adım 3: Kodu yaz.** Ön sorular: önce `Cue.qSleep` + `FaceScale(happyIsHigh: true)`, sonra `Cue.qFatigue` + `FaceScale(happyIsHigh: false)`; cevaplar anında `setAnswers` ile yazılır.
- [ ] **Adım 4: Testleri çalıştır** — `cd mobile && flutter test && flutter analyze` → PASS.
- [ ] **Adım 5: Commit** — `git commit -m "Mobil: ana ekran ve gunluk oturum akisi"`

---

### Görev 9: Kalibrasyon ve oturum 0 kurulumu

**Dosyalar:**
- Oluştur: `mobile/lib/rt/rt_clock.dart`, `mobile/lib/calibration/frame_stats.dart`, `mobile/lib/calibration/calibration_screen.dart`, `mobile/lib/setup/setup_screen.dart`
- Test: `mobile/test/calibration/frame_stats_test.dart`, `mobile/test/calibration/calibration_screen_test.dart`, `mobile/test/setup/setup_screen_test.dart`

**Arayüzler:**
- Tüketir: `SessionStore`, `TrialRecord`, `CalibrationSummary` (Görev 3), `Uploader` (Görev 4), `AppController` (Görev 5), `CuePlayer` (Görev 6), `LocalNotificationScheduler` (Görev 7).
- Üretir:
  - `class RtClock { RtClock([Stopwatch? sw]); double nowMs(); }` — tek, sürekli çalışan `Stopwatch`; milisaniye (ondalıklı, mikrosaniyeden).
  - `const List<int> calibrationWaitsMs = [1500, 2700, 1200, 2100, 2900, 1000, 1800, 2400, 1300, 2600, 2000, 1600];`
  - `const int calibrationTimeoutMs = 3000;`
  - `CalibrationSummary summarizeFrameIntervals(List<double> intervalsMs)` — ortalama, örneklem standart sapması, en büyük değer, `framesMeasured = intervals.length + 1`, `refreshRateHz = 1000 / ortanca`. Boş liste → `ArgumentError`.
  - `Future<List<double>> measureFrameIntervals(Duration window)` — süre boyunca her karede yeniden çizim ister ve `SchedulerBinding.addTimingsCallback` ile gelen `FrameTiming`'lerin `vsyncStart` zamanları arasındaki farkları toplar.
  - `CalibrationScreen({required SessionStore store, required String sessionId, required CuePlayer cues, required RtClock rt, required VoidCallback onDone})` — önce kare ölçümü (2 sn, katılımcı bir şey yapmaz), `setCalibration`; sonra `Cue.calibIntro`; sonra 12 deneme. Her denemede `calibrationWaitsMs[i]` bekler, ortada en az 200 dp'lik koyu daire gösterir, başlangıcı daireyi çizen karenin `addPostFrameCallback`'inde `rt.nowMs()` ile alır; ekranın tamamını kaplayan `Listener.onPointerDown` yanıtı `rt.nowMs()` ile alır ve `event.timeStamp`'i `raw_event_ms` olarak saklar. Daire çıkmadan dokunuş yok sayılır. 3000 ms'de yanıt yoksa `timed_out: true`. Her deneme anında `addTrial(phase: 'test', stimulus: {'wait_ms': w}, response: {'tap': true} ya da null, correct: null)`. Görev kaydı: `task: 'calibration'`, `setId: 'calibration-v1'`. Bitince `Cue.calibDone`.
  - `SetupScreen({required AppController app, ...})` — araştırmacı ekranı, sırayla: (1) bildirim izni ve günlük saat seçimi (`showTimePicker`, 24 saat, varsayılan şimdiki saatin bir sonraki 5 dakikası); (2) "Kalibrasyonu başlat" → `startSession(index: 0, gapDays: null, dailyTime: seçilen)` ve `CalibrationScreen`; (3) Adım 3'te deneme turu buraya eklenecek (şimdilik adım yok); (4) `finishSession(completed: true)`, `settings.dailyTime` yazılır, `uploader.runOnce()`, `reminders.reschedule()`, `app.refresh()` → ana ekran (`DoneToday`). Durum `ResumeSession(index: 0)` ise (kurulum yarıda kaldıysa) mevcut oturum 0 kullanılır ve kalibrasyon yeni bir görev kaydıyla (`restarted: true`) baştan yapılır.

- [ ] **Adım 1: Testleri yaz**

```dart
test('frame stats for steady 60 Hz', () {
  final s = summarizeFrameIntervals(List.filled(119, 16.667));
  expect(s.refreshRateHz, closeTo(60, 0.1)); expect(s.frameIntervalSdMs, closeTo(0, 1e-9)); expect(s.framesMeasured, 120);
});
test('frame stats max and sd', () { /* [10, 20] → mean 15, sd 7.0711, max 20 */ });
test('waits are within 1000..3000 and there are 12', () {
  expect(calibrationWaitsMs, hasLength(12));
  expect(calibrationWaitsMs.every((w) => w >= 1000 && w <= 3000), isTrue);
});
testWidgets('calibration records 12 trials with rt from the same clock', (t) async {
  // sahte RtClock ve kare ölçümü; her daire çıktıktan 300 ms sonra dokun → 12 deneme, rt 300±1, raw_event_ms dolu
});
testWidgets('tap before the circle is ignored', (t) async {});
testWidgets('no tap times out after 3000 ms', (t) async { /* timed_out true, rt null, response null */ });
testWidgets('setup saves session 0 with daily time and calibration', (t) async {
  // uploadPayload: session_index 0, daily_time '09:30', calibration dolu, task_runs[0].task == 'calibration'
});
```

- [ ] **Adım 2: Başarısız olduğunu gör** — FAIL.
- [ ] **Adım 3: Kodu yaz.** Ekran testlerinde kare ölçümü bir parametreyle (`measure:`) taklit edilir.
- [ ] **Adım 4: Testleri çalıştır** — `cd mobile && flutter test && flutter analyze` → PASS.
- [ ] **Adım 5: Commit** — `git commit -m "Mobil: kalibrasyon ve oturum 0 kurulumu"`

---

### Görev 10: Araştırmacı menüsü

**Dosyalar:**
- Oluştur: `mobile/lib/researcher/pin.dart`, `mobile/lib/researcher/researcher_menu.dart`
- Değiştir: `mobile/lib/session/home_screen.dart`, `mobile/lib/session/simple_screens.dart` (`HiddenCorner` → PIN → menü)
- Test: `mobile/test/researcher/pin_test.dart`, `mobile/test/researcher/researcher_menu_test.dart`

**Arayüzler:**
- Tüketir: `SettingsStore`, `SessionStore`, `SyncSummary` (Görev 3), `Uploader`, `ApiClient` (Görev 4), `AppController` (Görev 5), `ReminderScheduler` (Görev 7).
- Üretir:
  - `bool verifyPinSync(String pin, String encoded)` — biçim `pbkdf2_sha256$<tur>$<tuz_b64>$<özet_b64>`; PBKDF2-HMAC-SHA256 (`package:crypto` `Hmac` ile, 32 bayt); algoritma farklı ya da biçim bozuksa `false`; karşılaştırma sabit sürelidir.
  - `Future<bool> verifyPin(String pin, String encoded)` — `Isolate.run(() => verifyPinSync(...))`.
  - `PinDialog` — 4 haneli sayı tuş takımı; yanlışta "PIN yanlış".
  - `ResearcherMenu({required AppController app, ...})` — gösterir: katılımcı durumu, uygulama sürümü, cihaz modeli, `SyncSummary` (bekleyen sayısı, başarısız oturumlar ve kodları, son gönderim), `deviceRevoked`/`updateRequired` uyarıları. Eylemler:
    - "Günlük saati değiştir" → `settings.dailyTime` ve `settings.pendingDailyTime` yazılır, `reminders.reschedule()`.
    - "Şimdi gönder" → `uploader.runOnce()`.
    - "Başarısızları yeniden dene" → `requeueFailed` + `runOnce()`.
    - "Sunucudan güncelle" → `api.me()` + `applyServerState` + `app.refresh()`.
    - "Oturum 0'ı başlat" → yalnızca durum `NeedsSetup` iken görünür, `SetupScreen` açar.

- [ ] **Adım 1: Testleri yaz** (değerler sunucudaki `hash_pin` ile, tuz `bytes(range(16))` kullanılarak üretildi)

```dart
const h100k = r'pbkdf2_sha256$100000$AAECAwQFBgcICQoLDA0ODw==$hp5sg1DFvrCsw5n7qsO2DSIEM4lrJqZHc00NjxWG4fo=';
const h1k = r'pbkdf2_sha256$1000$AAECAwQFBgcICQoLDA0ODw==$7fZMZOgrMijVeb0ydS7z7gIyRgWGPAnD0qgDV4cltsQ=';
test('server hash verifies', () { expect(verifyPinSync('1234', h100k), isTrue); expect(verifyPinSync('0042', h1k), isTrue); });
test('wrong pin fails', () => expect(verifyPinSync('1235', h100k), isFalse));
test('other algorithm or broken string fails', () {
  expect(verifyPinSync('1234', h100k.replaceFirst('pbkdf2_sha256', 'md5')), isFalse);
  expect(verifyPinSync('1234', 'bozuk'), isFalse);
});
testWidgets('changing daily time sets pending value and reschedules', (t) async {});
testWidgets('failed sessions are listed with their code', (t) async { /* [(4, 'session_index_conflict')] metin olarak görünür */ });
testWidgets('session 0 button only when setup is needed', (t) async {});
```

- [ ] **Adım 2: Başarısız olduğunu gör** — FAIL.
- [ ] **Adım 3: Kodu yaz.**
- [ ] **Adım 4: Testleri çalıştır** — `cd mobile && flutter test && flutter analyze` → PASS.
- [ ] **Adım 5: Commit** — `git commit -m "Mobil: arastirmaci menusu"`

---

### Görev 11: 14 günlük bütünleşik test ve belgeler

**Dosyalar:**
- Oluştur: `mobile/test/integration/fourteen_days_test.dart`, `mobile/README.md`
- Değiştir: `README.md` (kök: mobil klasörün kısa tanımı)
- Test: `mobile/test/integration/fourteen_days_test.dart`

**Arayüzler:**
- Tüketir: `AppController`, `SessionStore`, `SettingsStore`, `Uploader`, `ApiClient`, `FakeServer`, `computeProtocolState`, `planReminders`, `reminderLastDay`.
- Üretir: test yardımcısı `Future<void> doDailySession(AppController app, SessionStore s, {int trials = 5, bool finish = true})` — durum `StartSession`/`ResumeSession` iken oturumu açar, cevapları yazar, `choice_rt` adlı tek bir sahte görev kaydına `trials` deneme ekler, `finish` ise bitirir ve `uploader.runOnce()` çağırır.

Senaryo A (sahte saat `withClock`, gün gün ilerler):
- 5 Ocak: kayıt + oturum 0 (çevrimiçi).
- 6–8 Ocak: oturum 1–3 (çevrimiçi).
- 9 Ocak: kaçırılır.
- 10–12 Ocak: oturum 4–6, **çevrimdışı** (`fake.online = false`).
- 13 Ocak: çevrimiçi, oturum 7; açılışta bekleyen 4–6 gönderilir.
- 14 Ocak: oturum 8 başlar ama bitirilmez.
- 15 Ocak: `start()` oturum 8'i yarım kapatır; oturum 9 yapılır.
- 16–20 Ocak: oturum 10–14.
- 21 Ocak: oturum 15.
- 22 Ocak: durum `Finished`, ekran `thanks`, plan edilen hatırlatma yok.

Senaryo B (süre sınırı): oturum 1 6 Ocak; seyrek oturumlarla 26 Ocak'ta oturum 10 yapılır; 27 Ocak'ta durum `Expired`, ekran `thanks`, yeni oturum açılamaz.

- [ ] **Adım 1: Testleri yaz**

```dart
test('scenario A: 16 sessions reach the server exactly once with all trials', () async {
  // ... senaryo ...
  expect(fake.sessions.values.map((s) => s['session_index']).toList()..sort(), List.generate(16, (i) => i));
  for (final id in fake.sessions.keys) {
    expect(trialCount(fake.sessions[id]!), localTrialCount(id)); // kayıp 0
  }
  expect(sessionByIndex(4)['gap_days'], 2);        // 8 → 10 Ocak
  expect(sessionByIndex(8)['completed'], false);   // yarım
  expect(sessionByIndex(9)['local_date'], '2027-01-15');
  expect((await store.syncSummary()).pending, 0);
});
test('scenario B: day 22 expires and blocks new sessions', () async {});
```

- [ ] **Adım 2: Çalıştır** — Run: `cd mobile && flutter test test/integration`. Daha önceki görevler doğruysa bu test ilk çalıştırmada da geçebilir; geçmiyorsa hata, ilgili görevin koduna geri dönülerek `superpowers:systematic-debugging` ile çözülür (testin beklentisi değiştirilmez).
- [ ] **Adım 3: `mobile/README.md`** — Sudenur'un kendi bilgisayarında kullanacağı komutlar: `flutter pub get`, `flutter test`, telefonda çalıştırma (`flutter run`), yerel sunucuya bağlanma (`--dart-define=HATIRLA_API=...`), gerçek sesleri üretme (Görev 12), test katılımcısı oluşturma (`docker compose exec hatirla python -m app.cli create-participant ...`, sunucu reposundaki kılavuza bağlantı).
- [ ] **Adım 4: Tüm testler** — `cd mobile && flutter analyze && flutter test` ve `cd server && pytest -q` → PASS.
- [ ] **Adım 5: Commit** — `git commit -m "Mobil: 14 gunluk butunlesik test ve belgeler"`

---

### Görev 12: Gerçek telefonda deneme (Sudenur ile)

Bu görev Sudenur'un bilgisayarında ve telefonlarında yapılır. Claude adımları tek tek anlatır, çıktıları birlikte okuruz. Sunucuda elle dosya değiştirilmez.

- [x] **Adım 1:** Sudenur'un bilgisayarında `git fetch` ve `git switch adim-2-mobil-temel`; `cd mobile && flutter pub get && flutter test`. Expected: tüm testler PASS.
- [x] **Adım 2:** Sunucuda test katılımcısı: `create-participant --age 70 --sex E --education-years 5` (kod ve PIN not edilir, repoya yazılmaz).
- [x] **Adım 3:** Android telefonda `flutter run --release`; iPhone'da Xcode ile imzalayıp `flutter run --release`. Her iki telefonda: kodu elle girerek kayıt, bildirim izni, günlük saat, kalibrasyon. Expected: ana ekranda "bugün tamam" durumu; sunucuda oturum 0 ve 12 kalibrasyon denemesi (`sessions`, `trials` tablolarında).
- [x] **Adım 4:** Uçak modunda bir günlük oturum (ertesi gün ya da test katılımcısının `session1_date`'i uygun olduğunda), sonra internet açılınca gönderim. Expected: sunucuda deneme sayısı telefondakiyle aynı.
- [x] **Adım 5:** Araştırmacı menüsü: köşeye 5 sn bas, PIN, "Gönderim durumu" ve "Günlük saati değiştir".
- [x] **Adım 6:** İkinci telefonun kaydı reddedilmeli (`device_already_enrolled` mesajı). Panelden ya da `revoke-device` komutuyla ilk telefon iptal edilince ikinci telefon kaydolmalı ve protokol kaldığı yerden sürmeli.
- [x] **Adım 7:** Gerçek sesler: Sudenur'un bilgisayarında `pip install piper-tts`, bir Türkçe Piper ses modeli indirilir, modelin lisansının dağıtıma izin verdiği kontrol edilir, `cd server && python -m tools.generate_audio --piper-model <model.onnx>`; sesler dinlenir. Uygunsa commit edilir ve `LISANS.md`'ye model adı ve lisansı yazılır. Uygun değilse bulut ses seçeneği konuşulur (tasarım belgesi Bölüm 10).
- [x] **Adım 8:** Test katılımcısı ve cihazları sunucudan silinir ya da Adım 4'teki temizlikte silinmek üzere not edilir.

**Sonuçlar (18–22 Aralık 2026):**
- Adım 1–3: iPhone'da (iOS 27) kayıt, bildirim izni, günlük saat, kalibrasyon ve oturum 0 tamam; oturum 0 sunucuda. iPhone derlemesi Xcode'dan değil Terminal'de `flutter run` ile yapılmalı (Xcode'dan derleyince `audioplayers_darwin` modülü bulunamıyor).
- Adım 4: Uçak modunda yapılan oturum telefonda bekledi. Aynı gece barındırma firması sunucunun IP adresini değiştirdiği için sunucuya birkaç saat ulaşılamadı (`network` hatası); DNS güncellenince oturum uygulama açılışında kendiliğinden gönderildi. Veri kaybı olmadı.
- Adım 5: Araştırmacı menüsü, PIN, gönderim durumu, "Şimdi gönder" ve "Günlük saati değiştir" çalışıyor; hatırlatma bildirimi yeni saatte geldi.
- Adım 6: Android telefon (Samsung, Android 16) iPhone kayıtlıyken `device_already_enrolled` mesajıyla reddedildi. `revoke-device` sonrasında kaydoldu, kalibrasyon ve kurulum istemeden kaldığı oturumdan devam etti; günlük oturum sunucuya gitti. İptal edilen iPhone "araştırmacıyla iletişime geçin" ekranına geçti. Android'de hatırlatma bildirimi geldi (telefon tarihi ileri alınarak denendi).
- Adım 7: Piper `tr_TR-dfki-medium` sesleri üretildi ve dinlendi; lisans `mobile/assets/audio/LISANS.md`'de (CC BY-NC-SA 4.0).
- Adım 8: Test katılımcıları Adım 4'teki temizlikte silinmek üzere not edildi.
- Bulunan sorun: AGP 9.3'ün lint aracı JDK 21 istiyor; Mac'teki JDK 17 ile release APK derlemesi `lintVitalAnalyzeRelease` adımında düştü. Mac'te Android Studio'nun JDK'sı kullanıldı (`flutter config --jdk-dir`); CI artık JDK 21 ile release APK da derliyor.
- Denenmeyenler: Android'de kalibrasyon ve oturum 0 (telefon değişiminde atlandığı için); telefon değiştirilen gün ikinci oturum (bilinen küçük eksik).

---

## Öz denetim notları

- Tasarım belgesi Bölüm 16.1'deki mobil testlerin hepsi bir göreve bağlıdır: protokol (Görev 2), kaydedici (Görev 3), gönderim kuyruğu (Görev 4), bütünleşik test (Görev 11). "Uyaran yükleme" ve görev ekran testleri Adım 3'tedir.
- Bölüm 10'daki modüllerden `tasks/` ve `stimuli/` Adım 3'e kalmıştır; `enroll/`, `protocol/`, `audio/`, `data/`, `notifications/`, `researcher/` bu adımdadır.
- Bölüm 16.8'deki CI önerisi Görev 1'dedir; sunucu CI'ı zaten vardı ve Görev 3'ün sözleşme testini çalıştırır.
