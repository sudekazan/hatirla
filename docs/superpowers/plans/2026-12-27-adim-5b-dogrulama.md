# Adım 5b: Uçtan uca doğrulama, erişilebilirlik ve mağaza sürümleri — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Uygulamanın telefondan rapora kadar kayıpsız çalıştığını göstermek (T2), erişilebilirlik listesini denetlemek, uygulamayı TestFlight ve Play iç test ile kurulabilir hale getirmek ve sunum demosunu hazırlamak.

**Mimari:**
- Yeni bir özellik yoktur. Telefona bir "Kayıt sayıları" ekranı, panele bir "Deneme" sütunu ve herkese açık bir gizlilik sayfası eklenir; veritabanı şeması ve API değişmez.
- Uçtan uca test, uygulamanın gerçek veri katmanını (yerel veritabanı, kuyruk, `ApiClient`) gerçek sunucuya karşı çalıştırır. Gönderilen veriyi sunucudan çıkan veriyle alan alan karşılaştırır.
- Gizli anahtarlar yalnızca Sudenur'un Mac'indedir. GitHub, imzasız iOS derlemesi ve geçici anahtarla Android derlemesi yapar.

**Teknoloji:** Flutter 3.50.3, FastAPI, PostgreSQL 16, GitHub Actions. Uygulamaya ve sunucuya yeni bağımlılık eklenmez.

**Tasarım belgesi:** `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (Bölüm 2.1 madde 1 ve 5, 2.2, 3, 10, 15, 16.5–16.8, bitirme ölçütleri 1 ve 2, "Adım 4 güncellemesi").

**Kapsam dışı:** App Store'da ve Play'de herkese açık yayın, şekil kopyalama görevi, tablet desteği, önceki adımlardan kalan küçük işler (ayrı liste).

## Bu planın verdiği kararlar

Sudenur'un ve danışmanının bakması gerekenler **(kontrol et)** ile işaretlidir.

**İnternetsiz çalışma testi (T2)**

1. **Gerçek 3 gün (kontrol et):** İki telefonda da kurulum (oturum 0) internet açıkken yapılır. Sonraki 3 gerçek gün telefonlar uçak modunda oturum yapar; telefon başına günde yaklaşık 5 dakika sürer. 3. günün oturumundan sonra internet açılır. Telefonun saati değiştirilmez: tarihi ileri almak gerçek kullanımı sınamaz.
2. **Ne karşılaştırılır:** Telefonda araştırmacı menüsündeki "Kayıt sayıları" ekranı ile paneldeki oturum tablosu. Her oturumun deneme sayısı ve toplam aynı olmalıdır. Geçme ölçütü önceden bellidir: **kayıp 0**. Sonuç ne çıkarsa çıksın yazılır.
3. **Sayılan şey:** yerel `trials` satırları, yani alıştırma ve kalibrasyon dahil bütün denemeler. Bir oturum telefonda "gönderildi", "bekliyor" ya da "hata" olarak görünür.
4. Ekran katılımcı kodunu göstermez; böylece ekran görüntüsü paylaşılabilir.

**Uçtan uca test**

5. Sunucudaki `simulate_sessions` 16 oturumluk (0–15) veri üretir. Dart testi bunları uygulamanın kendi deposuna yazar ve gerçek `ApiClient` ile gerçek bir sunucuya gönderir.
6. Yolda üç aksaklık vardır: 3 gün internet yok; bir oturumda sunucu kaydeder ama cevap telefona ulaşmaz (yeniden gönderim); bir oturumda sunucu 503 verir.
7. Sonra Python tarafı denetler: 16 oturum bir kez kayıtlı; her denemenin her alanı gönderilenle aynı; panelde rapor açılıyor; PDF `%PDF` ile başlıyor; dışa aktarım ZIP'i `read_export` ile okunuyor ve sayılar tutuyor.
8. Test yalnızca adında `e2e` geçen bir veritabanında çalışır; başka ad verilirse hiçbir şey yapmadan durur.

**Erişilebilirlik**

9. **Ölçütler:** dokunma hedefi en az 72 dp, görev yanıt düğmesi en az 96 dp, ızgara ve dizi kareleri en az 72 dp (Bölüm 8.1 ve 3b planı); yazıda kontrast en az 4,5:1, simge ve çerçevede en az 3:1 (WCAG AA); her katılımcı ekranında açılışta ses; dokunulan her öğenin ekran okuyucu adı; 360×640 dp ve yazı ölçeği 1,3 iken taşma yok.
10. **Bilinçli istisnalar** belgede yazar: gizli köşe (araştırmacı içindir, adı yoktur), görev sırasında ekran okuyucu desteği (görevler görseldir), araştırmacı ekranları (yazılıdır; 48 dp yeter).
11. Otomatik testin bulduğu eksikler aynı görevde düzeltilir. Görevlerin uyaranları, süreleri ve yerleşimi **değişmez**; değişmesi gerekirse kod yazılmadan Sudenur'a sorulur.

**Mağaza sürümleri**

12. **Yalnızca test dağıtımı (kontrol et):** iPhone için TestFlight, Android için Play **iç test**. Herkese açık yayın yoktur: katılımcıyla çalışma yapılmıyor, Google ve Apple da sağlık araştırması uygulamalarından etik kurul onayı isteyebiliyor. TestFlight'ta önce **iç test** kullanılır (100 kişiye kadar); bir sürüm 90 gün çalışır. Sunumdan önceki 90 gün içinde yeni sürüm yüklenir.
13. **İmzalı APK** da üretilir (Bölüm 2.1). Google'ın 2027'de başlayan geliştirici doğrulaması nedeniyle dışarıdan kurulan APK ek onay isteyebilir; bu yüzden asıl yol Play iç testtir.
14. **Sürüm 1.0.0+1.** Her yüklemede yapı numarası artar.
15. **Yalnızca iPhone:** iPad desteği kapatılır (`TARGETED_DEVICE_FAMILY = "1"`); ölçümler tablette denenmedi.
16. **Simge (kontrol et):** koyu mavi (`#1F5F8B`) zeminde 3×3 beyaz kare; bir karede sarı (`#F2B134`) daire. Nesne–konum görevini anlatır, yazı içermez. Betikle üretilir; mağazaya gitmeden önce Sudenur görür.
17. **İmza:** `android/key.properties` varsa sürüm onunla, yoksa hata ayıklama anahtarıyla imzalanır (GitHub ve `flutter run --release` için). Anahtar Sudenur'un Mac'inde üretilir, repoya ve sohbete girmez, iki yerde yedeklenir.
18. **Eski kurulum:** Play'den gelen sürümün imzası şu an Samsung'da kurulu olandan farklıdır; üstüne kurulamaz. Önce gönderilmemiş oturum kalmadığına bakılır, eski uygulama silinir, yeni sürüm kurulur. Bu yüzden **T2'den önce** yeni sürüme geçilir.

**Gizlilik sayfası ve demo**

19. `/gizlilik` girişsiz açılır (mağazalar adres ister). Metni yalnızca kodun gerçekten yaptığını yazar: ne toplanır, ne toplanmaz, nerede durur, ne zaman telefondan silinir, nasıl silinir, tanı koymaz. İletişim için projenin GitHub adresi verilir; e-posta yazılmaz. **Metni danışmanın görmesi gerekir (kontrol et).**
20. **Sunum demosu** (`docs/DEMO.md`): panelde yeni katılımcı → telefonda QR ile kayıt → deneme turu (dört görev) → kurulum oturumunun panelde görünmesi → örnek katılımcının raporu ve PDF'i → simüle analiz sayfası. Kurulum günü oturum 1 açılmadığı için günlük oturum, bir gün önce hazırlanan ikinci telefonda gösterilir. İnternet kesilirse kullanılacak yedekler de yazılır. Demo için açılan katılımcı sonra panelden silinir.

## Genel kurallar

- Repo **herkese açıktır:** parola, anahtar, `key.properties`, `.env`, IP, e-posta, gerçek katılımcı kodu, PIN, dışa aktarım, ekran görüntüsü ve videolar girmez. Örneklerde `K7M4QX` ve `doktor@example.org` kullanılır.
- Üçüncü taraf analitik, çökme bildirimi, reklam ya da bulut SDK'sı eklenmez.
- Kullanıcıya görünen metin Türkçedir; katılımcı ekranı okuma gerektirmez; tanı, risk ya da yorum yazılmaz.
- Xcode'un Mac'te yaptığı imza değişiklikleri repoya girmez.
- Veritabanı şeması, API ve uyaran setleri (`v1`) değişmez.
- Commit iletileri ASCII Türkçedir. Her görev sonunda sunucu ve mobil testlerin hepsi geçer.

## İnceleme odağı

1. Gönderimi kalıcı hata alan ya da yarım kalan oturum: "Kayıt sayıları" ekranında kaybolmaz, durumu yazar. → Görev 1
2. Sunucu kaydetti ama cevap telefona ulaşmadı: oturum iki kez sayılmaz, veri aynı kalır. → Görev 2
3. Uçtan uca test yanlışlıkla gerçek ya da başka bir veritabanına yöneltilirse: hiçbir şey yazmadan durur. → Görev 2
4. `key.properties` eksik ya da yarım: anlaşılır hata; anahtar bilgisi ekrana yazılmaz. → Görev 4
5. Gizlilik metni ile uygulamanın gerçekte topladığı alanlar farklılaşırsa test kırılır. → Görev 5

---

### Task 1: Telefonda ve panelde deneme sayıları

**Dosyalar:**
- Oluştur: `mobile/lib/researcher/record_counts_screen.dart`, `mobile/test/researcher/record_counts_screen_test.dart`
- Değiştir: `mobile/lib/data/models.dart`, `mobile/lib/data/session_store.dart`, `mobile/lib/researcher/researcher_menu.dart`, `server/app/panel/participants.py`, `server/app/panel/templates/katilimci.html`
- Test: `mobile/test/data/session_store_test.dart`, `mobile/test/researcher/researcher_menu_test.dart`, `server/tests/test_panel_participant_page.py`

**Arayüzler:**
- Üretir: `class SessionCount { int index; LocalDate localDate; bool completed; int trials; UploadState state; String? error; }`; `enum UploadState { open, pending, sent, failed }`; `SessionStore.sessionCounts() -> Future<List<SessionCount>>` (oturum sırasıyla); `RecordCountsScreen({required SessionStore store})`.
- Panel: oturum tablosunda "Deneme" sütunu ve tablo altında "Toplam: N oturum, M deneme".

- [ ] **Adım 1: Kırılan testler**
  - Dart `session counts match the upload payload`: iki oturum (biri 5, biri iki görevde 3+4 deneme) → sayılar 5 ve 7; her biri `uploadPayload` içindeki deneme sayısına eşit.
  - Dart `counts keep open, pending, sent and failed sessions`: dört durum da listede, hata kodu dolu.
  - Dart `record counts screen`: "Oturum 1", "7", "Gönderildi", "Toplam: 2 oturum, 12 deneme"; oturum yoksa "Henüz kayıt yok."; `K7M4QX` ekranda yok; 360×640 ve yazı 1,3'te taşma yok.
  - Python: sayfada her oturumun deneme sayısı ve "Toplam: 2 oturum, 12 deneme"; denemesiz oturum 0 gösterir; sorgu sayısı oturum sayısıyla artmaz.
- [ ] **Adım 2: Kırıldığını gör.**
- [ ] **Adım 3: Uygula** (karar 2–4). Menüye "Kayıt sayıları" satırı (`Key('record-counts')`) eklenir. Durum adları: Sürüyor, Bekliyor, Gönderildi, Gönderilemedi: `<kod>`.
- [ ] **Adım 4: Bütün testler geçer.**
- [ ] **Adım 5: Commit** — `Telefonda ve panelde deneme sayilari`

### Task 2: Gerçek sunucuyla uçtan uca test

**Dosyalar:**
- Oluştur: `server/tools/e2e.py`, `server/tests/test_e2e_tool.py`, `mobile/e2e/real_server_test.dart`, `mobile/e2e/calistir.sh`, `.github/workflows/e2e.yml`
- Değiştir: `mobile/README.md`

**Arayüzler:**
- Kullanır: `analysis.simulate.simulate_sessions`, `analysis.dataset.read_export`, `SessionStore`, `Uploader`, `EnrollController`, `ApiClient`.
- Üretir: `python -m tools.e2e prepare --out DIR` (göç, kullanıcı, katılımcı; `girdi.json`: kod, oturum gövdeleri) ve `python -m tools.e2e check --dir DIR` (çıkış kodu 0/1; farkları yazar). Dart testi `HATIRLA_E2E_DIR` ve `HATIRLA_E2E_BASE` okur, `gonderilen.json` yazar.

- [ ] **Adım 1: Kırılan testler** (`test_e2e_tool.py`)
  - `test_refuses_other_databases`: adında `e2e` olmayan veritabanında `prepare` çıkış kodu 2; tablo oluşturulmaz.
  - `test_check_finds_a_lost_trial` ve `test_check_finds_a_changed_field`: sunucudaki bir deneme silinince ya da `rt_ms` değişince `check` 1 döner ve oturum ile deneme numarasını yazar.
  - `test_check_passes`: eşleşen veride 0 döner; rapor, PDF ve ZIP denetimi dahil.
- [ ] **Adım 2: Kırıldığını gör.**
- [ ] **Adım 3: Uygula** (karar 5–8). Dart testi `Clock.fixed` ile oturum günlerini izler; aksaklıklar gerçek istemciyi saran bir `http.BaseClient` ile yapılır. Aradaki günlerde `syncSummary().pending == 3` ve sonunda `pending == 0`, `failed` boş olmalıdır.
- [ ] **Adım 4: Çalıştır** — `mobile/e2e/calistir.sh` → `16 oturum, N deneme: fark yok`.
- [ ] **Adım 5: GitHub'da `e2e` işi** her gönderimde (`server/**`, `mobile/**`) çalışır ve yeşildir.
- [ ] **Adım 6: Commit** — `Gercek sunucuyla uctan uca test`

### Task 3: Erişilebilirlik denetimi

**Dosyalar:**
- Oluştur: `mobile/test/accessibility/participant_screens_test.dart`, `mobile/test/accessibility/contrast.dart`, `docs/validation/accessibility.md`
- Değiştir: yalnızca testlerin eksik bulduğu ekranlar (en az `mobile/lib/session/simple_screens.dart`: dokunulan simgenin adı yok)

**Arayüzler:** `double contrastRatio(Color a, Color b)` (WCAG 2 göreli parlaklık).

- [ ] **Adım 1: Kırılan testler.** Ekran listesi: ana ekran (başla, bugün tamam), uyku, yorgunluk, tek başına, oturum sonu, teşekkür, iptal, kalibrasyon, dört görevin tanıtımı ve yanıt ekranı, deneme turu arası. Her ekran için ayrı test:
  - `targets`: her dokunma öğesi ≥ 72 dp; iki seçenekli görevlerin yanıt düğmeleri ≥ 96 dp.
  - `labels`: dokunma eylemi olan her öğenin adı dolu ve Türkçe.
  - `cue`: açılışta tam bir `Cue` çalınır.
  - `contrast`: yazılar için `textContrastGuideline`; simge ve çerçevede kullanılan tema renk çiftleri ≥ 3:1.
  - `fits`: 360×640, yazı 1,3: taşma yok.
  - `contrastRatio(siyah, beyaz) == 21`.
- [ ] **Adım 2: Kırıldığını gör**; hangi ekranın neden kırıldığını deftere yaz.
- [ ] **Adım 3: Eksikleri düzelt** (karar 9–11).
- [ ] **Adım 4: Belge.** Bölüm 16.7'nin dört maddesi, ekran × ölçüt tablosu, bilinçli istisnalar, elle bakılacaklar (gerçek telefonda ses, parlak ışık, en büyük yazı). Elle bakılmamış satır "yapılmadı" diye yazar.
- [ ] **Adım 5: Bütün testler geçer; commit** — `Erisilebilirlik denetimi ve duzeltmeler`

### Task 4: Simge, sürüm ve derleme ayarları

**Dosyalar:**
- Oluştur: `server/tools/generate_icon.py`, `mobile/ios/Runner/PrivacyInfo.xcprivacy`, `mobile/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` ve katman dosyaları
- Değiştir: `mobile/pubspec.yaml`, `mobile/android/app/build.gradle.kts`, `mobile/ios/Runner/Info.plist`, `mobile/ios/Runner.xcodeproj/project.pbxproj`, simge PNG'leri, `.github/workflows/mobile.yml`
- Test: `mobile/test/platform/platform_config_test.dart`, `server/tests/test_generate_icon.py`

**Arayüzler:** `python -m tools.generate_icon --mobile ../mobile` bütün iOS ve Android boyutlarını yazar; `draw(size: int) -> PIL.Image` (Pillow, matplotlib ile zaten gelir).

- [ ] **Adım 1: Kırılan testler**
  - Simge: iOS `Contents.json`'daki her dosya doğru pikselde ve saydamlıksız; 1024'lükte köşe pikseli `#1F5F8B`; Android uyarlanır simgenin ön planı ortadaki 66/108'lik güvenli alanda; repodaki PNG'ler betiğin çıktısıyla aynı.
  - Ayarlar: sürüm `1.0.0+1`; gradle'da `TODO` yok, `key.properties` okunuyor; `Info.plist`'te `ITSAppUsesNonExemptEncryption` = `false`, `CFBundleDevelopmentRegion` = `tr`; `TARGETED_DEVICE_FAMILY = "1"`; `PrivacyInfo.xcprivacy` izleme yok (`NSPrivacyTracking` = `false`), `project.pbxproj`'ta Resources içinde.
- [ ] **Adım 2: Kırıldığını gör.**
- [ ] **Adım 3: Uygula** (karar 12–17). `PrivacyInfo.xcprivacy` toplanan veriyi bildirir: sağlık (uyku yanıtı, görev sonuçları), cihaz kimliği (cihaza özel anahtar), diğer tanı verisi (cihaz modeli); amaç uygulama işlevi, kullanıcıya bağlı, izleme yok.
- [ ] **Adım 4: GitHub derlemeleri.** Android: geçici anahtarla `flutter build appbundle --release` ve `apk`; `apksigner verify --print-certs` geçici anahtarı gösterir; `key.properties` yokken de derleme geçer. iOS: `macos` makinesinde `flutter build ios --release --no-codesign`; `Runner.app` içinde `PrivacyInfo.xcprivacy` vardır.
- [ ] **Adım 5: Simgeyi 1024, 180 ve 48 pikselde gözle kontrol et**; Sudenur'a gönder.
- [ ] **Adım 6: Commit** — `Simge, surum ve magaza derleme ayarlari`

### Task 5: Gizlilik sayfası, mağaza kılavuzu ve demo

**Dosyalar:**
- Oluştur: `server/app/panel/templates/gizlilik.html`, `server/tests/test_privacy_page.py`, `docs/MAGAZA.md`, `docs/DEMO.md`
- Değiştir: `server/app/main.py`, `mobile/README.md`, `README.md`, tasarım belgesi Bölüm 20 (not)

- [ ] **Adım 1: Kırılan testler**
  - `/gizlilik` girişsiz 200; betik ve üçüncü taraf kaynak yüklemez; çerez koymaz; dış adres olarak yalnızca GitHub bağlantısı; e-posta yok; "tanı koymaz" geçer.
  - `test_privacy_text_covers_collected_fields`: `EnrollRequest` ve `SessionUpload` alanlarının her biri testteki "alan → sayfadaki ifade" tablosunda bulunur ve ifade sayfada geçer; yeni alan eklenirse test kırılır.
- [ ] **Adım 2: Kırıldığını gör.**
- [ ] **Adım 3: Uygula** (karar 19).
- [ ] **Adım 4: `docs/MAGAZA.md`:** Sudenur'un Mac'inde sırasıyla yapacakları, her komut ayrı kutuda: anahtar üretme ve yedekleme, `key.properties`, `flutter build appbundle` / `apk`, Play iç test; Xcode'da ekip seçimi, `flutter build ipa`, App Store Connect kaydı, TestFlight iç test; yapı numarasını artırma; eski uygulamadan geçiş (karar 18). Mağaza metinleri (ad, kısa ve uzun açıklama) ve form yanıtları da buradadır.
- [ ] **Adım 5: `docs/DEMO.md`** (karar 20): bir gün önce, bir saat önce, sunum sırası (süreleriyle), yedek plan, sonrasında temizlik.
- [ ] **Adım 6: README'ler** güncel duruma getirilir (`mobile/README.md` hâlâ Adım 2'yi anlatıyor).
- [ ] **Adım 7: Bütün testler ve GitHub işleri geçer; commit** — `Gizlilik sayfasi, magaza kilavuzu ve demo`

### Task 6: Telefonlarda (Sudenur ile)

Görev 1–5 incelenip Sudenur'un onayıyla ana dala birleştikten ve sunucu güncellendikten sonra yapılır.

- [ ] **Adım 1:** Sunucu güncellemesi (hazır üç komut); `/gizlilik` ve "Deneme" sütunu canlıda görünür.
- [ ] **Adım 2:** `docs/MAGAZA.md` ile iki mağazaya ilk yükleme; iki telefona kurulum.
- [ ] **Adım 3: T2.** Gün 0: iki test katılımcısı, internet açık, kurulum. Gün 1–3: uçak modunda birer oturum. Gün 3 sonunda "Kayıt sayıları" ekran görüntüsü, sonra internet, "Şimdi gönder", paneldeki sayılar.
- [ ] **Adım 4:** Erişilebilirlik belgesindeki elle bakılacak maddeler iki telefonda işaretlenir.
- [ ] **Adım 5:** `docs/DEMO.md` baştan sona bir kez prova edilir, süre ölçülür, takılan yerler düzeltilir.
- [ ] **Adım 6: Sonuç notu** `docs/validation/offline.md`: tarih, sürüm, telefon modelleri, oturum başına telefon ve sunucu sayıları, kayıp. Katılımcı kodu yazılmaz. README'de Adım 5 "Tamamlandı" olur.
- [ ] **Adım 7: Commit** — `Internetsiz calisma testi sonucu`

## Bitince

- Görev 5'ten sonra bütün dal için tek bir yeni inceleyici, bir düzeltme turu, sonra Sudenur'un onayıyla birleştirme. Görev 6 bundan sonra yapılır; yalnızca belge ekler.
- Adım 6 (bitirme raporu ve sunum) ayrı planlanır.
