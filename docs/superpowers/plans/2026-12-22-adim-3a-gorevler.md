# Adım 3a: Görevler (1. parça) — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Adım 2'den kalan önemli eksikleri kapatmak, bütün oturumların uyaran setlerini üretmek ve günlük oturuma ilk iki tepki süresi görevini (oklu dikkat, seçimli tepki) eklemek. Zamanlama, gerçek telefonlarda yavaş çekimle doğrulanır.

**Mimari:**
- Uyaran setleri, sabit tohumlu bir Python betiğiyle (`server/tools/generate_stimuli.py`) oturum başına bir JSON dosyası olarak üretilir. Dosyalar uygulamayla dağıtılır.
- Uygulama açılışta bu dosyaları yükler (`lib/stimuli/`).
- İki görev ortak bir "iki düğmeli görev" motorunu kullanır (`lib/tasks/two_choice_task.dart`). Bu motor Adım 2'deki `TaskStep` arayüzüne takılır.
- Motor tepki süresini kalibrasyonla aynı yolla ölçer:
  - Uyaranın başlangıcı, uyaranın çizildiği karenin geri çağırmasında alınır.
  - Yanıt, dokunuşun `onPointerDown` olayında alınır.
  - İkisi de tek bir `RtClock` ile ölçülür.
- Denemeler oluştukları anda SQLite'a yazılır. Gönderim Adım 2'deki kuyrukla yapılır; sunucu tarafında değişiklik gerekmez.

**Teknoloji:** Flutter 3.50.3, Dart 3.14, mevcut bağımlılıklar (yeni bağımlılık yok). Python 3.12 (`server/.venv`), pytest.

**Tasarım belgeleri:**
- `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (Bölüm 7.2, 7.3, 8.0, 8.1–8.4, 8.7, 9, 16.1, 16.4)
- `docs/superpowers/specs/2026-12-22-adim-3-gorevler-design.md` (bu adımın kısa tasarım notu)

**Sunucu sözleşmesi:** `server/app/api/schemas.py` (`SessionUpload`, `TaskRunIn`, `TrialIn`). Değişmez.

## Bu planın verdiği kararlar

Sudenur'un kontrol etmesi gerekenler **(kontrol et)** ile işaretlidir.

1. **Kapsam:** Bu plan 3a'dır.
   - 3b'ye kalanlar: uzamsal dizi ve nesne–konum ekranları, oturum 15'in görevi, oturum 0 deneme turu, ayrıntılı yönergeler ve el animasyonu, nesne görselleri, ekranlardan geçen 14 günlük test.
   - Uyaran setleri ise dört görev ve oturum 0–15 için **bu planda tamamen** üretilir. Böylece 3b'de uyaran sürümü `v1` değişmez.
2. **Uyaran dosyaları:** `mobile/assets/stimuli/v1/session_00.json` … `session_15.json`, oturum başına bir dosya. Biçim Görev 4'te sabitlenir. `set_id` biçimi `v1-sNN-<görev>` şeklindedir (ör. `v1-s03-choice_rt`).
3. **Alıştırma nesneleri (oturum 0):** elma (`apple`), kalem (`pencil`), saat (`clock`), top (`ball`). Asıl 8 nesneden farklıdırlar. **(kontrol et)**
4. **Oturum 0 alıştırma uzunlukları:** **(kontrol et)**
   - seçimli tepki: 6 deneme (3 sol, 3 sağ)
   - oklu dikkat: 8 deneme (her uyum × yön için 2)
   - uzamsal dizi: 3 dizi (uzunluklar 2, 2, 3)
   - nesne–konum: 4 çift
   - Oturum 0'da ısınma denemesi yoktur.
5. **Eşit zorluk için bekleme süreleri:**
   - Seçimli tepki: 24 bekleme süresi 800–1800 ms arasına eşit aralıklı yayılır, 10 ms'ye yuvarlanır.
   - Oklu dikkat: 32 boş ekran süresi 600–1000 ms arasına aynı şekilde yayılır.
   - Bu değerler her oturumda **aynıdır**, yalnızca sıraları karışır. Böylece oturumların ortalama beklemesi birebir eşit olur.
   - Isınma denemeleri aynı aralıklardan rastgele seçilir.
6. **Uzamsal dizi yerleşimi:** 9 karenin merkezleri, 3:4 oranlı bir alanda normalleştirilmiş (x, y) olarak sabitlenir:
   `(0.15,0.10) (0.55,0.09) (0.85,0.22) (0.35,0.30) (0.70,0.45) (0.12,0.52) (0.45,0.62) (0.85,0.75) (0.25,0.88)`.
   - (Uygulamada ikinci karenin y değeri 0,06'dan 0,09'a alındı: 0,06'da 72 dp'lik kare alanın dışına taşıyordu.)
   - **Komşu:** 360×480 dp alanda merkezleri arasındaki uzaklık 140 dp'den az olan iki kare. Kural: dizide ardışık iki kare komşu olmaz.
   - **Yol uzunluğu:** ardışık kareler arasındaki uzaklıkların toplamıdır. Oturumların toplam yol uzunluğu en büyük/en küçük oranı en fazla 1,05 olacak şekilde seçilir.
7. **Nesne–konum hücreleri:** 8 nesne 4×4 ızgarada, her satırda ve her sütunda tam 2 nesne olacak şekilde sabitlenir. Hücreler soldan sağa, yukarıdan aşağı 0–15 numaralıdır.
   - Anlık hatırlama sırası, çalışma sırasıyla aynı olamaz.
   - Gecikmeli hatırlama sırası oturum 1'de yoktur (`null`).
8. **Zaman aşımı:** Yanıt gelmezse deneme şöyle kaydedilir: `timed_out=true`, `correct=false`, `response=null`, `rt_ms=null`.
9. **Erken dokunuş:** Uyarandan önceki dokunuş (bekleme, sabitleme işareti ya da boş ekran sırasında) yok sayılır ve kaydedilmez. Kalibrasyonda da böyleydi.
   - Bir denemede yalnızca ilk dokunuş sayılır.
   - Dokunulan düğme 150 ms vurgulanır.
10. **Kesinti:**
    - **Görev sürerken uygulama arka plana geçerse:** Görev kaydı `interrupted=true` ile kapanır ve görev giriş ekranına döner. Başla'ya basılınca aynı setle baştan başlar; yeni kayıt `restarted=true` olur.
    - **Görev ikinci kez kesilirse:** Görev bırakılır ve oturum sıradaki adıma geçer.
    - **Uygulama görev sırasında kapanmışsa:** Oturuma dönülünce açık kalmış kayıt kesilmiş sayılır ve aynı kural uygulanır.
    - Bir görev için en fazla 2 kayıt açılır (`maxTaskAttempts = 2`).
11. **Tepki süresi yöntemi:** Adım 2'nin 14. kararıyla aynıdır.
    - Gerçek telefonlarda yavaş çekimle (Görev 9) ölçülür.
    - Bir cihazda sapmanın standart sapması bir ekran karesinden (60 Hz'de 16,7 ms) büyük çıkarsa, `FrameTiming` tabanlı yönteme geçmek Sudenur'la konuşulur. Bu plan içinde kendiliğinden değiştirilmez.
12. **Görev girişi:** Her görevden önce bir giriş ekranı gelir: görevi anlatan büyük bir simge, kısa sesli hatırlatma (yaklaşık 5 sn), "tekrar dinle" ve büyük Başla düğmesi. Oturum 0 ve 1'deki uzun yönerge ve el animasyonu 3b'dedir.
13. **Günlük sıra (3a):** ön sorular → oklu dikkat → seçimli tepki → bitiş sorusu. 3b'de nesne–konum oklu dikkatin önüne, uzamsal dizi seçimli tepkinin arkasına eklenir.
14. **Veritabanı göç yolu:** `localMigrations`, sırayla uygulanan SQL listelerinden oluşur. Liste şu an boştur, sürüm 1'dir.
    - Yeni kurulum: önce şema v1, sonra bütün göçler çalışır.
    - Güncelleme: yalnızca eksik göçler çalışır.
    - Daha eski bir sürüm yüklenirse veritabanına dokunulmaz.
15. **Gönderim zaman aşımı:** Oturum gönderiminde 60 sn, diğer isteklerde 20 sn.
16. **21 gün sınırı internetsiz:** Sunucudan oturum 1'in tarihi gelmemişse, telefondaki oturum 1 kaydının günü kullanılır. Hem protokol durumu hem hatırlatmalar bunu kullanır.
17. **Gece yarısı:** Ekranda açık olan oturum, yarım oturum kapatma işinden muaftır.
18. **Zamanlama denemesi ekranı:** Araştırmacı menüsünde "Zamanlama denemesi" bulunur.
    - 32 seçimli tepki denemesi çalıştırır; deneme numarası ekranın köşesinde büyük yazılır.
    - Sonuçları ekranda tablo olarak gösterir ve son sonucu ayarlarda saklar.
    - Bu veriler oturum değildir, sunucuya gönderilmez.
19. **Sesler:** Yeni yönergeler `choice_intro` ve `flanker_intro`. Sudenur Piper ile üretene kadar sessiz yer tutucu kullanılır (Görev 9).
20. **Çalışma dalı:** `adim-3a-gorevler`. `main`'e birleştirme Sudenur'un onayıyla yapılır.

## Genel kısıtlar

- Flutter 3.50.x stable, Dart 3.14. Flutter bu kapsayıcıda `~/flutter` altındadır: `export PATH=$HOME/flutter/bin:$PATH`.
- Klasör, dosya ve kod tanımlayıcıları ASCII ve İngilizcedir. Ekrandaki her metin Türkçedir.
- Katılımcının gördüğü ekranlar yazı okumadan anlaşılır olmalıdır: simge ve ses. Her yönergenin bir `Cue`'su, `metinler.tr.txt`'de bir satırı ve `assets/audio/` altında bir WAV dosyası vardır.
- Yanıt düğmeleri ekranın altındadır, ok simgelidir, en az 96 dp yüksekliktedir ve iki görevde **aynı** bileşendir. Diğer dokunma hedefleri en az 72 dp'dir.
- Uyaranlar animasyonsuz, anında belirir ve kaybolur (`AnimatedSwitcher`, geçiş, solma yok). Zemin açık, uyaran koyudur. Renk tek başına anlam taşımaz.
- Ekran dikey kilitlidir, oturum boyunca kapanmaz. Sistem yazı ölçeği en fazla 1,3'tür.
- Tepki süresi yalnızca `RtClock` ile ölçülür. Duvar saati `package:clock`'taki `clock.now()` ile okunur. `DateTime.now()` kullanılmaz.
- Değerler sunucuyla birebir aynıdır:
  - görevler: `object_location`, `flanker`, `choice_rt`, `spatial_span`, `calibration`, `shape_copy`
  - aşamalar: `practice`, `warmup`, `test`, `study`, `immediate_recall`, `delayed_recall`
  - uyaran sürümü: `v1`
- Bir görev kaydında en fazla 400 deneme, bir oturumda en fazla 12 görev kaydı olabilir (sunucu sınırı).
- Cihaz anahtarı yalnızca güvenli depoda tutulur. Katılımcı verisi `print`/`debugPrint` ile yazdırılmaz.
- Firebase, analitik, hata raporlama, reklam ya da bulut servis kütüphanesi eklenmez. Bu planda yeni bağımlılık yoktur.
- Repo herkese açıktır: IP adresi, e-posta, gerçek katılımcı kodu, PIN repoya girmez. Testlerde `K7M4QX`, `TEST01` gibi uydurma kodlar kullanılır.
- Testler:
  - `cd mobile && flutter analyze` sorunsuz, `flutter test` geçer.
  - Sunucu tarafına dokunan görevlerde `cd server && .venv/bin/python -m pytest -q` da geçer. Bu kapsayıcıda önce `service postgresql start` çalıştırılır.
- Commit mesajları ASCII ve Türkçedir (ör. `Mobil: secimli tepki gorevi`). Her mesaj şu iki satırla biter:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
  `Claude-Session: https://claude.ai/code/session_013HrZWMEvJHU1J2XYVqEdtb`
- Commit'ler `adim-3a-gorevler` dalına gönderilir.

## İnceleme odağı

1. **Görev sırasında iki kez kesinti** (ör. iki telefon çağrısı): İlk kesintide görev aynı setle ve `restarted=true` ile baştan başlamalı. İkincisinde görev bırakılıp oturum sürmeli. Uygulama kapanıp aynı gün açılırsa yarım kayıt kesilmiş sayılmalı. Testler Görev 5'te (`resume closes open run as interrupted`, `task with two attempts is skipped`) ve Görev 6'da (`interruption restarts once then gives up`).
2. **Uyarandan önce ya da iki parmakla dokunma:** Bekleme, sabitleme işareti ve boş ekran sırasındaki dokunuş kaydedilmemeli. Bir denemede ikinci dokunuş yeni deneme açmamalı. Testler Görev 6'da (`early tap is ignored`, `second tap in a trial is ignored`) ve Görev 8'de (`tap during fixation is ignored`).
3. **Gece yarısını geçen oturum:** 23:50'de başlayan oturum açıkken uygulama 00:05'te öne gelirse oturum yarım sayılıp gönderilmemeli. Test Görev 2'de (`open session is not finalized on refresh after midnight`).
4. **Hiç internete bağlanmayan katılımcı:** Sunucudan oturum 1 tarihi gelmese de 21. günden sonra protokol `Expired` olmalı ve hatırlatmalar durmalı. Test Görev 2'de (`offline participant expires after day 21`).
5. **Küçük telefon ve büyük yazı:** 360×640 dp ekranda, yazı ölçeği 1,3 iken görev ekranlarında taşma olmamalı, düğmeler en az 96 dp kalmalı. Testler Görev 6'da ve Görev 8'de (`fits 360x640 at text scale 1.3`).

## Dosya yapısı

```
server/
  tools/generate_stimuli.py         uyaran üreticisi (yeni)
  tools/rt_validation.py            yavaş çekim sonuçlarının hesaplanması (yeni)
  tests/test_generate_stimuli.py    (yeni)
  tests/test_rt_validation.py       (yeni)
  tests/test_mobile_contract.py     günlük oturum örneği eklenir
mobile/
  assets/stimuli/v1/session_NN.json (üretilir, 16 dosya)
  assets/audio/choice_intro.wav, flanker_intro.wav, metinler.tr.txt
  lib/data/local_db.dart            göç yolu
  lib/data/session_store.dart       taskAttempts, closeOpenRuns, progress
  lib/core/screen_awake.dart        keepScreenOnWithWakelock (session_screen'den taşınır)
  lib/protocol/protocol.dart        effectiveSession1Date
  lib/app_controller.dart           açık oturum muafiyeti
  lib/stimuli/stimuli.dart          StimulusLibrary, SessionStimuli, ChoiceRtSet, FlankerSet, Side
  lib/tasks/response_pad.dart       ortak iki yanıt düğmesi
  lib/tasks/two_choice_task.dart    ortak görev motoru, TrialSink
  lib/tasks/choice_rt_task.dart     seçimli tepki
  lib/tasks/flanker_task.dart       oklu dikkat
  lib/researcher/rt_validation_screen.dart  zamanlama denemesi
  test/fixtures/session_upload_daily_v1.json (yeni)
  test/support/fake_rt.dart         ManualRtClock eklenir
docs/validation/rt-slow-motion.md   yavaş çekim sonuçları (Görev 9)
```

---

### Görev 1: Yerel veritabanı göç yolu

**Dosyalar:**
- Değiştir: `mobile/lib/data/local_db.dart`
- Test: `mobile/test/data/local_db_test.dart`

**Arayüzler:**
- Üretir:
  - `const List<List<String>> localMigrations = [];` — `localMigrations[i]`, sürüm `i+1`'den `i+2`'ye geçiştir.
  - `int localDbVersionFor(List<List<String>> migrations) => 1 + migrations.length;`
  - `localDbVersion` artık `localDbVersionFor(localMigrations)`.
  - `openLocalDb({String? path, DatabaseFactory? factory, List<List<String>> migrations = localMigrations})`

- [x] **Adım 1: Testleri yaz.** Testler `sqflite_common_ffi` ile geçici bir dosyada çalışır; dosya bellekte değil diskte olmalı ki iki açılış arasında kalsın.
  - `upgrade keeps existing rows`:
    - v1 veritabanı açılır, bir oturum ve bir deneme yazılır, kapatılır.
    - Aynı dosya `migrations: [['ALTER TABLE sessions ADD COLUMN extra TEXT']]` ile açılır.
    - Satırlar yerinde olmalı, `extra` sütunu olmalı, `PRAGMA user_version` 2 olmalı.
  - `fresh install equals upgraded schema`: Aynı göç listesiyle sıfırdan kurulan veritabanının `sqlite_master` SQL'leri, güncellenenle aynı olmalı.
  - `skipped versions are applied in order`: 1 → 3 güncellemesinde iki göç sırayla çalışmalı (ikinci göç birincinin eklediği sütunu kullanır).
  - `older app keeps newer database`: v2 dosyası `migrations: []` ile açılınca hata vermemeli ve satırlar silinmemeli.
- [x] **Adım 2: Çalıştır, düştüğünü gör.** `cd mobile && flutter test test/data/local_db_test.dart`. Beklenen: `migrations` parametresi olmadığı için derleme hatası.
- [x] **Adım 3: Uygula.**
  - `onCreate`: v1 şeması, ardından bütün göçler.
  - `onUpgrade(old, new)`: `old-1 .. new-2` aralığındaki göçler, tek işlem (transaction) içinde.
  - `onDowngrade`: boş işlev. Sqflite'ın varsayılanı açmayı reddeder; `onDatabaseDowngradeDelete` kullanılmaz.
- [x] **Adım 4: Çalıştır, geçtiğini gör.** Önce aynı test dosyası, sonra `flutter analyze && flutter test`. Beklenen: hepsi geçer.
- [x] **Adım 5: Commit.** `Mobil: yerel veritabani goc yolu`

### Görev 2: Gece yarısı ve internetsiz 21 gün

**Dosyalar:**
- Değiştir: `mobile/lib/protocol/protocol.dart`, `mobile/lib/app_controller.dart`, `mobile/lib/session/session_screen.dart`, `mobile/lib/notifications/reminder_scheduler.dart`
- Test: `mobile/test/protocol/protocol_test.dart`, `mobile/test/app_controller_test.dart`, `mobile/test/notifications/reminder_scheduler_test.dart` (yeni)

**Arayüzler:**
- Üretir:
  - `LocalDate? effectiveSession1Date({required LocalDate? server, required List<SessionRecord> local})` — `server ?? local`'daki `index == 1` kaydının `localDate`'i.
  - `AppController.sessionOpened(String id)` ve `AppController.sessionClosed(String id)`; `AppController.activeSessionId` (`String?`).

- [x] **Adım 1: Testleri yaz.**
  - `effectiveSession1Date prefers server value` ve `falls back to local session 1`.
  - `offline participant expires after day 21`:
    - Sunucu tarihi yok, telefonda oturum 0 ve oturum 1 kaydı var (oturum 1: 2027-01-06).
    - 2027-01-27'de `AppController` durumu `Expired` olmalı.
  - `offline participant reminders stop after day 21`: Aynı durumda planlanan son hatırlatma 2027-01-26'yı geçmemeli. Test zamanlayıcının kullandığı `planReminders` girdisini ya da sahte eklentiye verilen tarihleri kontrol eder.
  - `open session is not finalized on refresh after midnight`:
    - Oturum 2027-01-10 23:50'de başlatılır, `sessionOpened(id)` çağrılır.
    - Saat 2027-01-11 00:05'e alınıp `refresh()` çağrılır.
    - Oturumun `finalized=0` ve `upload_state='none'` kalması beklenir.
    - `sessionClosed(id)` ve yeni bir `refresh()` sonrasında oturum yarım olarak kapanmalı.
- [x] **Adım 2: Çalıştır, düştüğünü gör.** Beklenen: tanımsız adlar nedeniyle derleme hatası.
- [x] **Adım 3: Uygula.**
  - `computeProtocolState`'e giden `session1Date` ve `reminderLastDay`'e giden `session1Date` artık `effectiveSession1Date(...)`.
  - `_finalizeStale`, `activeSessionId` ile aynı kimliği atlar.
  - `SessionScreen`, oturum kimliğini öğrenince `sessionOpened`, `dispose`'ta `sessionClosed` çağırır.
- [x] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`.
- [x] **Adım 5: Commit.** `Mobil: gece yarisi acik oturum ve internetsiz 21 gun siniri`

### Görev 3: Ekranın açık kalması, gönderim zaman aşımı, README notu

**Dosyalar:**
- Oluştur: `mobile/lib/core/screen_awake.dart`
- Değiştir: `mobile/lib/session/session_screen.dart`, `mobile/lib/setup/setup_screen.dart`, `mobile/lib/net/api_client.dart`, `mobile/README.md`
- Test: `mobile/test/setup/setup_screen_test.dart`, `mobile/test/net/api_client_test.dart`

**Arayüzler:**
- Üretir:
  - `Future<void> keepScreenOnWithWakelock(bool on)` artık `core/screen_awake.dart`'ta.
  - `SetupScreen({..., Future<void> Function(bool on) keepScreenOn = keepScreenOnWithWakelock})`.
  - `ApiClient({..., Duration timeout = const Duration(seconds: 20), Duration uploadTimeout = const Duration(seconds: 60)})`.

- [x] **Adım 1: Testleri yaz.**
  - `setup keeps screen on while open`: `keepScreenOn` çağrıları kaydedilir. Açılışta `[true]`, sayfa kapanınca `[true, false]` olmalı.
  - `upload waits up to 60 seconds`: `fake_async` ile `MockClient` 30 sn sonra cevap verir. `uploadSession` başarılı olmalı.
  - `upload times out after 60 seconds`: Cevap 61 sn'de gelir. `ApiException(null, 'network')` atılmalı.
  - `me still times out after 20 seconds`: 21 sn'de cevap veren `/me` `network` hatası vermeli.
- [x] **Adım 2: Çalıştır, düştüğünü gör.**
- [x] **Adım 3: Uygula.**
  - `_send` isteğe göre zaman aşımı alır; `uploadSession` `uploadTimeout`'u verir.
  - `mobile/README.md`'deki telefon değiştirme bölümüne bir satır eklenir: "Telefonun değiştirildiği gün, eski telefonda o günün oturumu yapılmışsa yeni telefonda bir oturum daha açılabilir."
- [x] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`.
- [x] **Adım 5: Commit.** `Mobil: kurulumda ekran acik, gonderim zaman asimi 60 sn`

### Görev 4: Uyaran üreticisi

**Dosyalar:**
- Oluştur: `server/tools/generate_stimuli.py`, `server/tests/test_generate_stimuli.py`, `mobile/assets/stimuli/v1/session_00.json` … `session_15.json` (betikle üretilir)
- Değiştir: `mobile/pubspec.yaml` (`assets/stimuli/v1/` eklenir)

**Arayüzler:**
- Üretir:
  - `SEED: int = 20261222`, `VERSION = "v1"`
  - `generate(seed: int = SEED) -> dict[int, dict]` — oturum numarası → dosya içeriği
  - `write(out_dir: Path) -> None`
  - Komut: `python -m tools.generate_stimuli` (dosyaları yazar) ve `python -m tools.generate_stimuli --check` (diskteki dosyalar `generate()` ile aynı değilse 1 ile çıkar)
- Dosya biçimi (oturum 1–14; JSON anahtarları tam olarak bunlardır):

```json
{
  "version": "v1",
  "session": 3,
  "tasks": {
    "object_location": {
      "set_id": "v1-s03-object_location",
      "grid": {"rows": 4, "cols": 4},
      "pairs": [{"object": "teapot", "cell": 5}],
      "study_order": ["key"],
      "immediate_recall_order": ["bread"],
      "delayed_recall_order": ["cup"]
    },
    "flanker": {
      "set_id": "v1-s03-flanker",
      "warmup": [{"target": "left", "congruent": true, "iti_ms": 800}],
      "trials": [{"target": "right", "congruent": false, "iti_ms": 650}]
    },
    "choice_rt": {
      "set_id": "v1-s03-choice_rt",
      "warmup": [{"side": "left", "wait_ms": 1300}],
      "trials": [{"side": "right", "wait_ms": 1040}]
    },
    "spatial_span": {
      "set_id": "v1-s03-spatial_span",
      "layout": [[0.15, 0.10]],
      "sequences": [[3, 7]]
    }
  }
}
```

  (Örnekte listeler kısaltılmıştır.)
  - Nesne kimlikleri: `teapot`, `cup`, `nazar`, `key`, `glasses`, `umbrella`, `prayer_beads`, `bread`. Alıştırma için `apple`, `pencil`, `clock`, `ball`.
  - **Oturum 0:** Dört görev de vardır. Uzunluklar karar 4'teki gibidir. `warmup` boş listedir, `delayed_recall_order` `null`'dır, nesneler alıştırma nesneleridir.
  - **Oturum 1:** `delayed_recall_order` `null`'dır.
  - **Oturum 15:** Yalnızca `object_location` vardır. `study_order` ve `immediate_recall_order` `null`'dır.

- [x] **Adım 1: Testleri yaz** (`server/tests/test_generate_stimuli.py`). Her test `generate()` çıktısı üzerinde çalışır.
  - `test_deterministic`: iki çağrı eşit.
  - `test_files_match_generator`: `mobile/assets/stimuli/v1/` altındaki 16 dosya `generate()` ile birebir aynı.
  - `test_choice_rt_rules`, oturum 1–14 için:
    - 2 ısınma (1 sol, 1 sağ), 24 deneme, 12 sol / 12 sağ.
    - Aynı taraf üst üste en fazla 3.
    - Bütün `wait_ms` değerleri 800–1800 arasında.
    - Sıralanmış `wait_ms` listesi her oturumda aynı.
  - `test_flanker_rules`, oturum 1–14 için:
    - 2 ısınma (biri uyumlu, biri uyumsuz; biri sol, biri sağ), 32 deneme.
    - Her (uyum, yön) çiftinden 8.
    - Aynı doğru yön üst üste en fazla 3.
    - `iti_ms` değerleri 600–1000 arasında; sıralanmış liste her oturumda aynı.
  - `test_spatial_span_rules`, oturum 1–14 için:
    - Uzunluklar sırayla `[2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9]`.
    - Dizide tekrar eden kare yok.
    - Ardışık kareler komşu değil (karar 6).
    - Oturum toplam yol uzunluklarında en büyük/en küçük ≤ 1,05.
  - `test_spatial_layout_fits`: Yerleşim bütün oturumlarda aynı. 360×480 dp alanda 72 dp'lik kareler arasında en az 12 dp boşluk var.
  - `test_object_location_rules`:
    - Oturum 1–15'te `pairs` aynı: 8 farklı hücre, her satır ve sütunda 2 nesne.
    - Sıralar 8 nesnenin permütasyonu.
    - `immediate_recall_order != study_order`.
    - `delayed_recall_order` oturum 1'de `None`, 2–15'te permütasyon.
  - `test_sessions_differ`: Oturum 1–14'te seçimli tepki taraf dizileri, oklu dikkat dizileri ve uzamsal diziler birbirinden farklı.
  - `test_session0_and_15_shapes`: karar 4'teki uzunluklar; oturum 15'te yalnızca `object_location`.
  - `test_set_ids`: her `set_id` `v1-sNN-<görev>` biçiminde ve 64 karakterden kısa.
- [x] **Adım 2: Çalıştır, düştüğünü gör.** `cd server && .venv/bin/python -m pytest -q tests/test_generate_stimuli.py`. Beklenen: `ModuleNotFoundError: tools.generate_stimuli`.
- [x] **Adım 3: Uygula.**
  - Tek bir `random.Random(seed)` sırayla kullanılır. Kurala uymayan aday reddedilip yeniden çekilir.
  - Uzamsal dizide yol uzunluğu kuralı için: her oturumda çok sayıda aday küme üretilir, oturumların ortak hedefine (ilk adayların ortancası) en yakın olan seçilir.
  - JSON `indent=2`, `ensure_ascii=False`, `sort_keys` yok, sonda yeni satır.
  - Sonra `python -m tools.generate_stimuli` ile dosyalar yazılır ve `pubspec.yaml`'a `- assets/stimuli/v1/` eklenir.
- [x] **Adım 4: Çalıştır, geçtiğini gör.** `pytest -q` (bütün sunucu testleri) ve `python -m tools.generate_stimuli --check` (0 ile çıkar).
- [x] **Adım 5: Commit.** `Sunucu araclari: uyaran ureticisi ve v1 setleri`

### Görev 5: Uyaran yükleyici ve görev kesintisi altyapısı

**Dosyalar:**
- Oluştur: `mobile/lib/stimuli/stimuli.dart`
- Değiştir: `mobile/test/support/fake_rt.dart`
- Değiştir: `mobile/lib/session/session_flow.dart`, `mobile/lib/session/session_screen.dart`, `mobile/lib/data/session_store.dart`, `mobile/lib/main.dart`
- Test: `mobile/test/stimuli/stimuli_test.dart`, `mobile/test/data/session_store_test.dart`, `mobile/test/session/session_screen_test.dart`

**Arayüzler:**
- Tüketir: Görev 4'teki JSON biçimi.
- Üretir:
  - `enum Side { left, right }`
    - `Side.fromJson(String)`, `String get json` (`'left'`/`'right'`)
  - `class ChoiceRtTrial { final Side side; final int waitMs; Map<String, Object?> toJson(); }`
    - `toJson` → `{'side': 'left', 'wait_ms': 1300}`
  - `class FlankerTrial { final Side target; final bool congruent; final int itiMs; Map<String, Object?> toJson(); }`
    - `toJson` → `{'target': 'left', 'congruent': false, 'iti_ms': 800}`
  - `class ChoiceRtSet { final String setId; final List<ChoiceRtTrial> warmup, trials; }`
  - `class FlankerSet { final String setId; final List<FlankerTrial> warmup, trials; }`
  - `class SessionStimuli { final int session; final ChoiceRtSet? choiceRt; final FlankerSet? flanker; final Map<String, Object?> raw; }`
    - `raw`, 3b'deki görevler için dosyanın tamamıdır.
  - `class StimulusLibrary`
    - `static Future<StimulusLibrary> load(AssetBundle bundle)`: 16 dosyanın hepsini yükler.
    - `SessionStimuli session(int index)`
    - `StimulusLibrary.fromMaps(Map<int, Map<String, Object?>>)`: testler için.
  - `TaskStepContext`'e eklenenler: `required int sessionIndex`, `required RtClock rt`, `required int priorAttempts`.
  - `const int maxTaskAttempts = 2;` (`session_flow.dart`)
  - `SessionStore`'a eklenenler:
    - `Future<Map<String, int>> taskAttempts(String sessionId)`
    - `Future<void> closeOpenRuns(String sessionId, {required DateTime now})`
  - `SessionProgress.finishedTasks` artık şunları içerir: kesintisiz biten görevler ve `maxTaskAttempts` kayda ulaşmış görevler (bırakılan).
  - `SessionScreen({..., required RtClock rt, List<TaskStep> Function(int index) tasksFor = _noTasks})`. Mevcut `dailyTasks`/`closingTasks` yerine geçer. `stepsFor`, oturum 15 için `closingTasks` olarak `tasksFor(15)`'i kullanır.
  - `test/support/fake_rt.dart`'a eklenen: `class ManualRtClock extends RtClock { double t = 0; @override double nowMs() => t; }`. Mevcut `FakeRtClock` (sahte `clock` ile ilerleyen) kalır.

- [x] **Adım 1: Testleri yaz.**
  - `library loads all sixteen sessions` (gerçek asset dosyalarıyla, `rootBundle`):
    - Oturum 3: seçimli tepki 2+24, oklu dikkat 2+32.
    - `setId == 'v1-s03-choice_rt'`.
    - Oturum 15'te `choiceRt == null`.
  - `trial toJson matches stimulus format`: Seçimli tepki ve oklu dikkat için yukarıdaki biçim.
  - `resume closes open run as interrupted`: Bitmemiş bir kayıt `closeOpenRuns` sonrası `ended_at` dolu ve `interrupted=1` olmalı.
  - `task with two attempts is skipped`:
    - İkisi de kesilmiş iki `flanker` kaydı varken `progress().finishedTasks` `flanker`'ı içermeli.
    - Tek kesilmiş kayıt varken içermemeli.
  - `session screen passes attempts and index to tasks`:
    - Sahte bir `TaskStep` kendine gelen `TaskStepContext`'i saklar.
    - Önceden bir kesilmiş kaydı olan oturuma dönülünce `priorAttempts == 1` ve doğru `sessionIndex` görülmeli.
- [x] **Adım 2: Çalıştır, düştüğünü gör.**
- [x] **Adım 3: Uygula.**
  - `SessionScreen._begin`, `ResumeSession`'da `progress`'ten önce `closeOpenRuns` çağırır.
  - `main.dart` kütüphaneyi açılışta yükler ve `SessionScreen`'e `rt` ile `tasksFor` verir. Bu görevde `tasksFor` boş liste döner; görevler Görev 6 ve 8'de eklenir.
- [x] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`.
- [x] **Adım 5: Commit.** `Mobil: uyaran yukleyici ve gorev kesintisi altyapisi`

### Görev 6: Seçimli tepki görevi ve ortak görev motoru

**Dosyalar:**
- Oluştur: `mobile/lib/tasks/response_pad.dart`, `mobile/lib/tasks/two_choice_task.dart`, `mobile/lib/tasks/choice_rt_task.dart`, `mobile/test/fixtures/session_upload_daily_v1.json`
- Değiştir: `mobile/lib/audio/cues.dart`, `mobile/assets/audio/metinler.tr.txt`, `mobile/lib/main.dart`, `server/tests/test_mobile_contract.py`
- Test: `mobile/test/tasks/choice_rt_task_test.dart`, `mobile/test/data/session_store_test.dart`

**Arayüzler:**
- Tüketir: Görev 5'teki `ChoiceRtSet`, `TaskStepContext`, `maxTaskAttempts`, `ManualRtClock`.
- Üretir:
  - `const int responseTimeoutMs = 3000; const int pressHighlightMs = 150;`
  - `ResponsePad({required void Function(Side side, PointerDownEvent e) onDown, Side? highlighted})`:
    - Alt kenarda iki düğme, her biri en az 96 dp yüksek.
    - Sol düğmede `Icons.arrow_back`, sağda `Icons.arrow_forward`.
    - Anahtarlar `pad-left` / `pad-right`. Vurgulu düğmenin anahtarı `pad-left-pressed` / `pad-right-pressed`.
  - `abstract class TrialSink`:
    - `Future<void> startRun({required bool restarted})`
    - `Future<void> addTrial(TrialRecord t)`
    - `Future<void> endRun({required bool interrupted})`
    - `StoreTrialSink(SessionStore, String sessionId, String task, String setId)`: oturum kaydına yazar.
  - `class TwoChoiceTrial`:
    - `final Side correct; final Duration before; final bool fixation; final Duration after; final Map<String, Object?> stimulus;`
    - `before`: uyarandan önceki boş ekran ya da sabitleme süresi. `after`: yanıttan sonraki boş ekran süresi.
  - `TwoChoiceTaskView`:
    - Parametreler: `{required List<TwoChoiceTrial> warmup, required List<TwoChoiceTrial> trials, required String warmupPhase, required String trialPhase, required Widget Function(TwoChoiceTrial t) stimulus, required TrialSink sink, required RtClock rt, required CuePlayer cues, required Cue intro, required IconData introIcon, required int priorAttempts, required VoidCallback onDone, ValueListenable<int>? interruptions, bool showTrialNumber = false}`
    - Akış: giriş ekranı (simge, tekrar dinle, Başla) → ısınma → test → `onDone`.
    - Deneme indeksleri ısınma dahil 0'dan başlar.
  - `ChoiceRtTask implements TaskStep`: `task == 'choice_rt'`, kurucusu `ChoiceRtTask(ChoiceRtSet set)`.
    - `before = waitMs`, `fixation=false`, `after = 0`.
    - Uyaran, dokunulacak düğmenin üstünde 120 dp çaplı koyu bir dairedir.
  - `Cue.choiceIntro('choice_intro')`. Metin satırı: `choice_intro<TAB>Daire hangi taraftaysa, o taraftaki düğmeye hızlıca dokunun.`
  - Oturum 1–14 için `tasksFor(i)` → `[ChoiceRtTask(library.session(i).choiceRt!)]`.
- Deneme kaydı:
  - `stimulus = trial.toJson()`
  - `response = {'side': 'left'|'right'}`
  - `correct = (side == trial.side)`
  - `onset_ms`: uyaranın çizildiği karenin geri çağırmasında `rt.nowMs()`
  - `response_ms`: `onPointerDown` içinde `rt.nowMs()`
  - `rt_ms = response_ms - onset_ms`
  - `raw_event_ms = e.timeStamp.inMicroseconds / 1000`
  - Aşama: ısınmada `warmup`, testte `test`.

- [x] **Adım 1: Testleri yaz** (`choice_rt_task_test.dart`). `ManualRtClock` ve küçük bir setle (2 ısınma + 3 deneme); zamanlayıcılar `tester.pump` ile ilerletilir.
  - `records warmup then test trials`:
    - 5 deneme yazılmalı, indeksler 0–4, aşamalar `warmup, warmup, test, test, test`.
    - Uyaran ve yanıt JSON'u doğru; `correct` doğru.
    - `rt_ms == response_ms - onset_ms` (`ManualRtClock` ile tam değer, ör. 412.0).
  - `early tap is ignored`: Bekleme sırasında dokunuş yeni deneme yazmamalı. Daire belirdikten sonraki dokunuş yazmalı.
  - `second tap in a trial is ignored`: Aynı denemede iki hızlı dokunuştan yalnızca biri kaydedilmeli.
  - `no tap times out after 3000 ms`: `timed_out=true`, `correct=false`, `response=null`, `rt_ms=null`. Sonraki deneme başlamalı.
  - `pressed button is highlighted for 150 ms`.
  - `interruption restarts once then gives up`:
    - İlk `interruptions` sinyalinde kayıt `interrupted=true` ile kapanmalı ve giriş ekranı dönmeli.
    - Başla'ya basınca yeni kayıt `restarted=true` olmalı ve indeksler 0'dan başlamalı.
    - İkinci sinyalde `onDone` çağrılmalı.
  - `starts as restart when a prior attempt exists`: `priorAttempts=1` ile açılan görevin ilk kaydı `restarted=true` olmalı. Bu kayıt kesilirse görev bırakılmalı.
  - `fits 360x640 at text scale 1.3`: Taşma hatası yok, iki düğme en az 96 dp yüksek, daire ekranın içinde.
  - Ayrıca `session_store_test.dart`'a `daily payload matches fixture` eklenir:
    - Oturum 3; bir kesilmiş ve bir `restarted` `choice_rt` kaydı içerir.
    - `uploadPayload` çıktısı `session_upload_daily_v1.json` ile aynı olmalı.
    - Sunucuda `test_mobile_contract.py`'ye `test_daily_fixture_is_valid_session_upload` eklenir.
- [x] **Adım 2: Çalıştır, düştüğünü gör.**
- [x] **Adım 3: Uygula.**
  - Uyaran `setState` ile görünür olur. Başlangıç zamanı, o çizimden sonraki `addPostFrameCallback` içinde alınır.
  - Zaman aşımı sayacı başlangıç zamanı alındığında başlar.
  - Yanıt düğmeleri `Listener(onPointerDown:)` ile dinlenir (`onTap` değil).
  - `TaskStep.onInterrupted` görünümün dinlediği `ValueNotifier<int>`'i artırır.
  - Yer tutucu ses: `cd server && .venv/bin/python -m tools.generate_audio --placeholder --only choice_intro`.
- [x] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`, `cd server && .venv/bin/python -m pytest -q`.
- [x] **Adım 5: Commit.** `Mobil: secimli tepki gorevi ve ortak gorev motoru`

### Görev 7: Zamanlama denemesi ekranı ve hesaplama aracı

**Dosyalar:**
- Oluştur: `mobile/lib/researcher/rt_validation_screen.dart`, `server/tools/rt_validation.py`, `server/tests/test_rt_validation.py`
- Değiştir: `mobile/lib/researcher/researcher_menu.dart`, `mobile/lib/data/settings_store.dart`
- Test: `mobile/test/researcher/rt_validation_screen_test.dart`, `mobile/test/researcher/researcher_menu_test.dart`

**Arayüzler:**
- Tüketir: Görev 6'daki `TwoChoiceTaskView`, `TrialSink`, `ChoiceRtTrial`.
- Üretir:
  - `List<ChoiceRtTrial> validationTrials()`: 32 deneme (16 sol, 16 sağ), sabit bir listedir. Bekleme süreleri 800–1800 ms. Kod içinde sabittir, uyaran dosyalarına girmez.
  - `MemoryTrialSink implements TrialSink`
  - `RtValidationScreen({required RtClock rt, required CuePlayer cues, required SettingsStore settings})`:
    - `TwoChoiceTaskView`'u `showTrialNumber: true` ile çalıştırır. Deneme numarası köşede en az 48 dp yazıyla görünür.
    - Sonunda tablo gösterir: deneme no, taraf, tepki süresi (ms, 1 ondalık), zaman aşımı.
  - `SettingsStore.setRtValidationResult(String json)` / `getRtValidationResult()`
  - Menü eylemi: anahtar `rt-validation`, etiket "Zamanlama denemesi (yavaş çekim)"; ayrıca "Son zamanlama sonucu".
  - `server/tools/rt_validation.py`:
    - `report(rows: list[dict], fps: float) -> dict` → `{n, mean_diff_ms, sd_diff_ms, min_diff_ms, max_diff_ms}`
    - Fark tanımı: `app_rt_ms - (touch_frame - onset_frame) * 1000 / fps`
    - Komut: `python -m tools.rt_validation <csv> --fps 240`. CSV sütunları: `trial,app_rt_ms,onset_frame,touch_frame`. Boş satırlar ve zaman aşımı satırları (`app_rt_ms` boş) atlanır.

- [x] **Adım 1: Testleri yaz.**
  - `validation run records 32 trials in memory and shows table`: Oturum veritabanına hiçbir şey yazılmamalı.
  - `trial number is visible during the run`
  - `last result is kept`: Ekran kapanıp menüden "Son zamanlama sonucu" açılınca aynı tablo görünmeli.
  - Python: `test_report_known_values`:
    - fps 240.
    - Üç satır: uygulama 400, video 96 kare → fark 0. Uygulama 410, 96 kare → +10. Uygulama 390, 96 kare → −10.
    - `mean_diff_ms == 0`, `sd_diff_ms == 10` (örneklem SS).
  - Python: `test_report_skips_timeouts`.
- [x] **Adım 2: Çalıştır, düştüğünü gör.**
- [x] **Adım 3: Uygula.**
- [x] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`, `pytest -q`.
- [x] **Adım 5: Commit.** `Mobil: zamanlama denemesi ekrani; arac: yavas cekim hesabi`

### Görev 8: Oklu dikkat görevi

**Dosyalar:**
- Oluştur: `mobile/lib/tasks/flanker_task.dart`
- Değiştir: `mobile/lib/audio/cues.dart`, `mobile/assets/audio/metinler.tr.txt`, `mobile/lib/main.dart`, `mobile/test/fixtures/session_upload_daily_v1.json`, `mobile/test/data/session_store_test.dart`
- Test: `mobile/test/tasks/flanker_task_test.dart`

**Arayüzler:**
- Tüketir: Görev 6'daki `TwoChoiceTaskView` ve `ResponsePad`; Görev 5'teki `FlankerSet`.
- Üretir:
  - `const int flankerFixationMs = 500;`
  - `FlankerTask implements TaskStep`: `task == 'flanker'`, kurucusu `FlankerTask(FlankerSet set)`.
    - Her deneme: `before = 500 ms`, `fixation = true`, `after = itiMs`.
    - Uyaran: ortada yatay 5 ok. Ortadaki ok `target` yönünü gösterir. Yan oklar `congruent` ise aynı, değilse ters yöndedir. Toplam genişlik ekran genişliğinin yaklaşık %70'idir.
  - `Cue.flankerIntro('flanker_intro')`. Metin satırı: `flanker_intro<TAB>Ortadaki ok hangi yönü gösteriyorsa, o taraftaki düğmeye hızlıca dokunun.`
  - `tasksFor(i)` (oturum 1–14) → `[FlankerTask(...), ChoiceRtTask(...)]`.
  - Deneme kaydı Görev 6'daki gibidir; `stimulus = trial.toJson()`, `correct = (side == trial.target)`.

- [x] **Adım 1: Testleri yaz.**
  - `shows fixation then arrows`: 500 ms boyunca yalnızca "+" görünmeli, sonra 5 ok.
  - `arrows match target and congruency`: Uyumsuz denemede ortadaki ok `target` yönünde, diğer dördü ters yönde olmalı (ok simgelerinin yönüne bakılır).
  - `tap during fixation is ignored` ve `tap during blank interval is ignored`.
  - `records warmup then test trials`: Aşamalar ve JSON doğru, `correct` hedef yönüne göre.
  - `arrow row spans about 70 percent of width`: Genişlik 0,65–0,75 arasında.
  - `fits 360x640 at text scale 1.3`.
  - `session runs flanker before choice rt`: Oturum ekranında görev sırası.
  - `daily payload matches fixture`: Örnek dosyaya bir `flanker` kaydı eklenir. Sunucu sözleşme testi bunu da doğrular.
- [x] **Adım 2: Çalıştır, düştüğünü gör.**
- [x] **Adım 3: Uygula.** Yer tutucu ses: `python -m tools.generate_audio --placeholder --only flanker_intro`.
- [x] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`, `pytest -q`.
- [x] **Adım 5: Commit.** `Mobil: oklu dikkat gorevi`

### Görev 9: Gerçek telefonlarda deneme ve yavaş çekim doğrulaması (Sudenur ile)

Bu görev Sudenur'un Mac'inde ve iki telefonunda (iPhone, Samsung) yapılır. Claude adımları tek tek anlatır, çıktıları birlikte okuruz. Sunucuda elle dosya değiştirilmez. Kodlar ve PIN sohbete yazılmaz.

- [x] **Adım 1:** Mac'te dal güncellenir, testler çalışır: `git fetch origin adim-3a-gorevler:adim-3a-gorevler && git switch adim-3a-gorevler`, `cd mobile && flutter test`. Beklenen: hepsi geçer. Xcode'un değiştirdiği iOS dosyaları commit edilmez.
- [x] **Adım 2:** Yeni sesler üretilir ve dinlenir: `cd server && PATH="$HOME/piper/venv/bin:$PATH" python3 -m tools.generate_audio --piper-model ~/piper/tr_TR-dfki-medium.onnx --only choice_intro flanker_intro`. Uygunsa commit edilip gönderilir.
- [x] **Adım 3:** Uygulama iki telefona `flutter run --release` ile yüklenir. Android'de Mac'in JDK'sı Android Studio'nunkidir (Adım 2'deki not).
- [x] **Adım 4:** Test katılımcısıyla Samsung'da bir günlük oturum yapılır. Beklenenler:
  - Oklu dikkat ve seçimli tepki görevleri sesli giriş ekranıyla gelir.
  - Oturum gönderilir; araştırmacı menüsünde "Bekleyen 0" görünür.
  - Sunucuda o oturumun deneme sayısı 60'tır (34 + 26), kesinti olduysa daha fazla.
  - Sunucu denetimi Adım 2'de kullanılan salt okunur sorguyla yapılır.
- [x] **Adım 5:** Kesinti denemesi: Oklu dikkat sırasında ana ekrana gidilir ve geri dönülür. Görev giriş ekranına dönmeli ve baştan başlamalı. Sunucuda o görev için iki kayıt görünmeli; biri `interrupted`, diğeri `restarted`.
- [x] **Adım 6:** Yavaş çekim kaydı. Her telefonda araştırmacı menüsünden "Zamanlama denemesi" açılır. Diğer telefon 240 fps yavaş çekimle ekranı ve parmağı yandan çeker (iPhone: Ayarlar → Kamera → Ağır Çekim Kaydet → 1080p 240 fps). 32 deneme tamamlanır, sonuç tablosunun fotoğrafı çekilir.
- [x] **Adım 7:** Kareler okunur.
  - Mac'te videoya kare numarası yazdırılır: `ffmpeg -i video.mov -vf "drawtext=text='%{n}':x=20:y=20:fontsize=64:fontcolor=white:box=1" -r 240 numarali.mp4` (Homebrew ile `brew install ffmpeg`).
  - QuickTime'da kare kare ilerlenir. Her deneme için iki kare not edilir: "daire ilk göründü" ve "parmak ekrana ilk değdi".
  - `trial,app_rt_ms,onset_frame,touch_frame` sütunlarıyla bir CSV'ye yazılır. Her cihaz için ayrı CSV; en az 30 deneme.
- [x] **Adım 8:** Hesaplanır: `cd server && .venv/bin/python -m tools.rt_validation iphone.csv --fps 240` ve aynısı Samsung için. Videolar ve CSV'ler repoya girmez.
- [x] **Adım 9:** Sonuç `docs/validation/rt-slow-motion.md`'ye yazılır:
  - tarih, cihaz modelleri, işletim sistemi sürümleri, ekran yenileme hızı, fps
  - her cihaz için n, ortalama sapma, sapmanın standart sapması, en küçük/en büyük değer
  - kısa yorum (karar 11'deki eşiğe göre)
- [x] **Adım 10:** Karar 11'deki eşik aşıldıysa Sudenur'la konuşulur ve sonuç yazılır. Aşılmadıysa yöntem değişmez.

---

## Öz denetim notları

- **Kapsam:** Kısa tasarım notundaki 3a eksikleri Görev 1–3'te.
  - Uyaran üreticisi Görev 4'te; ana belge 8.1–8.4 ve 8.7 kuralları testleriyle birlikte.
  - Seçimli tepki Görev 6'da, oklu dikkat Görev 8'de; ana belge 8.0, 8.2, 8.3 ve 9.
  - Kesinti kuralı (ana belge 7.3) Görev 5 ve 6'da.
  - Yavaş çekim doğrulaması (ana belge 16.4) Görev 7 ve 9'da.
  - Ana belgedeki "ekran testleri her görev için" kuralı Görev 6 ve 8'de karşılanır.
- **Bilerek dışarıda bırakılanlar:** Alıştırma geri bildirim sesleri, el animasyonu, nesne görselleri ve oturum 0 deneme turu 3b'dedir. Oturum 0 setleri bu planda üretilir ama kullanılmaz.
- **Ad tutarlılığı:** `TaskStepContext` (`sessionIndex`, `rt`, `priorAttempts`), `TrialSink`, `TwoChoiceTrial`, `TwoChoiceTaskView`, `StimulusLibrary`, `maxTaskAttempts`, `responseTimeoutMs` görevler arasında aynıdır.
