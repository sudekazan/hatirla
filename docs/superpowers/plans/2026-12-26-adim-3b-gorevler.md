# Adım 3b: Görevler (2. parça) — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Günlük oturumu ana belgedeki tam ölçüme çevirmek: nesne–konum ve uzamsal dizi görevleri, oturum 15, kurulumda deneme turu, oturum 0 ve 1'de uzun yönerge ve el gösterimi. Hepsi ekranlardan geçen 14 günlük bir testle doğrulanır.

**Mimari:**
- İki yeni görev, 3a'daki `TaskStep` arayüzünü uygular (`lib/tasks/object_location_task.dart`, `lib/tasks/spatial_span_task.dart`). Denemeleri 3a'daki `TrialSink` / `StoreTrialSink` ile yazarlar; kesinti kuralı 3a'daki gibidir.
- Dört görevin giriş ekranı tek bileşendir (`TaskIntro`). Oturum 0 ve 1'de uzun ses ve el gösterimi (`HandDemo`) kullanır, diğer oturumlarda 3a'daki kısa giriş kalır.
- Oturum 0'da görevler alıştırma kipindedir: denemeler `phase='practice'` ile yazılır ve her yanıttan sonra kısa bir ton çalar. Kip, `TaskStepContext.sessionIndex == 0` ile anlaşılır; ayrı bir bayrak yoktur.
- Kurulum ekranı kalibrasyondan sonra bir "Deneme turu" menüsü açar. Tur, dört alıştırmayı sırayla çalıştıran `PracticeTour` bileşenidir.
- Sunucu değişmez.

**Teknoloji:** Flutter 3.50.3, Dart 3.14, mevcut bağımlılıklar (yeni bağımlılık yok). Python 3.12 (`server/.venv`), pytest.

**Tasarım belgeleri:**
- `docs/superpowers/specs/2026-12-26-adim-3b-design.md` (bu adımın kısa tasarım notu; bağlayıcı olan budur)
- `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (Bölüm 7.1, 7.2, 7.3, 7.4, 8.0, 8.1, 8.4, 16.1)
- `docs/superpowers/plans/2026-12-22-adim-3a-gorevler.md` (kararlar 3, 4, 6, 7, 8, 9, 10, 12, 13)

**Sunucu sözleşmesi:** `server/app/api/schemas.py` (`SessionUpload`, `TaskRunIn`, `TrialIn`, `MAX_TASK_RUNS = 12`, `MAX_TRIALS_PER_RUN = 400`). Değişmez.

## Bu planın verdiği kararlar

Sudenur'un kontrol etmesi gerekenler **(kontrol et)** ile işaretlidir.

1. **Günlük sıra:** ön sorular → nesne–konum → oklu dikkat → seçimli tepki → uzamsal dizi → bitiş sorusu. Oturum 0'daki deneme turu da aynı sırayla ilerler (nesne–konum → oklu dikkat → seçimli tepki → uzamsal dizi).
2. **Görev listesi** (`dailyTasks(lib, index)`):
   - oturum 0 ve 1–14: dört görev, yukarıdaki sırayla;
   - oturum 15: yalnızca nesne–konum (uyaran dosyasında yalnızca gecikmeli hatırlama sırası var).
3. **Nesne–konum akışı:** Uyaran dosyasında sırası `null` olmayan bölümler şu sırayla çalışır: gecikmeli hatırlama → çalışma → anlık hatırlama. Böylece oturum 0 ve 1'de gecikmeli hatırlama yoktur, oturum 15'te yalnızca o vardır.
   - Her bölümden önce kısa bir ses çalar ve 2000 ms boş ızgara gösterilir (`objectPartLeadIn`).
   - **Çalışma:** Nesne kendi hücresinde 3000 ms görünür, ardından 500 ms boşluk. Dokunuşlar yok sayılır.
   - **Hatırlama:** Nesne ızgaranın üstünde görünür, ızgara boştur. İlk dokunulan hücre yanıttır; hücre 200 ms vurgulanır, 300 ms boşluktan sonra sıradaki nesne gelir. Nesne başına 20 sn sınır vardır. Daha önce kullanılmış bir hücreye dokunmak serbesttir.
4. **Nesne–konum deneme kaydı:**
   - Çalışma: `phase='study'`, `stimulus={'object','cell'}`, `onset_ms` dolu, `response`/`correct` boş.
   - Hatırlama: `phase='immediate_recall'` ya da `'delayed_recall'`, `stimulus={'object','cell'}` (doğru hücre), `response={'cell': n}`, `correct`, `onset_ms`, `response_ms`, `rt_ms` (yerleştirme süresi), `raw_event_ms`.
   - Zaman aşımı: 3a'nın 8. kararıyla aynı (`timed_out=true`, `correct=false`, `response=null`).
   - Oturum 0'da bütün denemeler `phase='practice'`dır; hangi bölüm olduğu `stimulus['part']`'ta yazar (`'study'` ya da `'immediate_recall'`).
   - `index`, görev kaydı içinde 0'dan başlayan tek sayaçtır (bölümler boyunca artar).
5. **Uzamsal dizi akışı (ana belge 8.4):**
   - Kareler sırayla 1000 ms yanar, aralarında 500 ms boşluk; sonra `span_your_turn` sesi çalar ve yanıt başlar. Sunum sırasındaki dokunuşlar yok sayılır.
   - Dokunulan kare 200 ms yanar. Dizi, dizinin uzunluğu kadar dokunuş gelince biter; doğru olması için dokunuşların sırası dizinin aynısı olmalıdır. İlk yanlış dokunuşta erken bitmez.
   - Yanıt sırasında 15 sn hiç dokunulmazsa dizi yanlış ve `timed_out=true` olur.
   - **İlerleme:** Dosyadaki diziler uzunluğa göre ikişerlidir (2,2,3,3,…,9,9). İki diziden biri doğruysa sıradaki uzunluğa geçilir, ikisi de yanlışsa görev biter.
   - **120 sn sınırı:** İlk dizinin sunumu başladığından beri `ctx.rt.nowMs()` ile ölçülür; her dizi bittiğinde kontrol edilir, sınır aşılmışsa görev biter.
   - **Oturum 0:** Dosyadaki 3 alıştırma dizisi (2, 2, 3) her zaman sırayla çalışır; ilerleme kuralı ve 120 sn sınırı uygulanmaz.
6. **Uzamsal dizi deneme kaydı:** Dizi başına bir deneme. `stimulus={'sequence': [...], 'length': n}`, `response={'taps': [...]}`, `correct`, `onset_ms` (yanıt başlangıcı), `response_ms` (son dokunuş), `rt_ms` (aradaki süre). Zaman aşımında `response` o ana kadarki dokunuşlardır. Oturum 0'da `phase='practice'`, diğerlerinde `'test'`.
7. **Alıştırma tonları:** `tone_correct` (660 Hz 120 ms, ardından 880 Hz 120 ms) ve `tone_wrong` (220 Hz 300 ms). 44,1 kHz, 16 bit, tek kanal, baş ve sonda 10 ms yumuşatma. `server/tools/generate_tones.py` üretir. Tonlar ayrı bir `AudioPlayer`'da çalar, konuşmayı kesmez. Zaman aşımı yanlış tonudur. Test denemelerinde ton yoktur.
8. **Uzun yönerge:** `usesLongIntro(sessionIndex)` = oturum 0 ve 1. Uzun giriş ekranı: el gösterimi (bir kez oynar), "tekrar dinle" (sesi ve gösterimi baştan oynatır) ve Başla. Anahtarlar 3a'daki gibidir: `task-replay`, `task-start`. Uzun ses ekran açılınca çalar.
9. **El gösterimi:** Gösterim, görevin ekranının küçültülmüş bir örneği ve üstünde hareket eden `Icons.touch_app` elidir. Gösterim adımları tasarım notundaki gibidir. El bir konumdan ötekine 600 ms'de kayar, dokunma anında kısa bir halka gösterilir. Bu hareket yalnızca anlatımdadır; görev ekranlarında animasyon yoktur.
10. **Yeni sesler ve metinleri** **(kontrol et)**. Sudenur onaylayana ve Piper ile üretene kadar sessiz yer tutucu kullanılır.

    | Kimlik | Metin |
    |---|---|
    | `object_intro` | Önce nesnelerin yerlerini hatırlayıp dokunun. Sonra nesneleri yeniden izleyin ve yerlerine dokunun. |
    | `object_final` | Nesnelerin yerlerini hatırlayın ve her nesnenin yerine dokunun. |
    | `object_study` | Nesnelerin yerlerine dikkatle bakın. |
    | `object_recall` | Şimdi nesnenin yerine dokunun. |
    | `span_intro` | Yanan kareleri izleyin. Sonra aynı sırayla dokunun. |
    | `span_your_turn` | Şimdi siz. |
    | `object_long` | Izgarada nesneler birer birer kendi yerlerinde görünecek. Her nesnenin yerini aklınızda tutun. Sonra nesne ekranın üstünde görünecek; onun yerine dokunun. Emin değilseniz tahmin edin. |
    | `flanker_long` | Ekranda beş ok göreceksiniz. Yalnızca ortadaki oka bakın. Ortadaki ok sola bakıyorsa soldaki düğmeye, sağa bakıyorsa sağdaki düğmeye dokunun. Yandaki oklar başka yöne bakabilir, onlara aldırmayın. Hızlı ve doğru dokunun. |
    | `choice_long` | Ekranda bir daire belirecek. Daire soldaysa soldaki düğmeye, sağdaysa sağdaki düğmeye dokunun. Olabildiğince hızlı dokunun. |
    | `span_long` | Ekranda dokuz kare var. Bazı kareler sırayla yanacak. "Şimdi siz" sesini duyunca aynı karelere aynı sırayla dokunun. Diziler giderek uzayacak. |

    Oturum 15'in giriş sesi `object_final`, diğer oturumlarınki `object_intro`'dur (oturum 0 ve 1'de `object_long`).
11. **Nesne görselleri:** Noto Emoji PNG'leri (`googlefonts/noto-emoji`, `png/128`), `mobile/assets/objects/<ad>.png` olarak. Dosya adları uyaran dosyasındaki adlardır. Lisans: `mobile/assets/objects/LICENSE` (Apache-2.0 metni) ve hangi dosyanın hangi koddan geldiğini yazan `SOURCES.md`. **(kontrol et: görseller)**

    | Ad | Emoji | Kaynak dosya |
    |---|---|---|
    | `teapot` | 🫖 | `emoji_u1fad6.png` |
    | `cup` | ☕ | `emoji_u2615.png` |
    | `nazar` | 🧿 | `emoji_u1f9ff.png` |
    | `key` | 🔑 | `emoji_u1f511.png` |
    | `glasses` | 👓 | `emoji_u1f453.png` |
    | `umbrella` | ☂️ | `emoji_u2602.png` |
    | `prayer_beads` | 📿 | `emoji_u1f4ff.png` |
    | `bread` | 🍞 | `emoji_u1f35e.png` |
    | `apple` | 🍎 | `emoji_u1f34e.png` |
    | `pencil` | ✏️ | `emoji_u270f.png` |
    | `clock` | 🕰️ | `emoji_u1f570.png` |
    | `ball` | ⚽ | `emoji_u26bd.png` |
12. **Deneme turu (kurulum):**
    - Kalibrasyon bitince kurulum ekranı "Deneme turu" menüsüne geçer: `practice-start` ("Deneme turunu başlat"; en az bir tur yapıldıysa "Deneme turunu tekrarla") ve `setup-finish` ("Kurulumu bitir"). Kurulum tur yapılmadan da bitirilebilir.
    - Tur bitince menüye dönülür. Her tur yeni görev kayıtları açar; bir turun ilk kaydı `restarted=false`'tur.
    - **12 kayıt sınırı:** Sunucu bir oturumda en fazla 12 görev kaydı kabul eder; oturum 0'da kalibrasyon da bir kayıttır. Bu yüzden:
      - Tur yalnızca `kullanılan + 4 <= 12` ise başlatılabilir; değilse düğme kapalıdır ve altında "Deneme turu için yer kalmadı." yazar.
      - Tur içinde her görev başlarken `allowRestart = kullanılan + kalan görevler (bu dahil) + 1 <= 12`. `allowRestart` yanlışsa kesilen görev baştan başlatılmaz, tur sıradaki göreve geçer.
    - **Uygulama kurulumda kapanırsa:** Oturum 0'a dönülünce açık kayıtlar kesilmiş sayılır. Kalibrasyon kesintisiz bitmişse doğrudan menü açılır; bitmemişse 3a'daki gibi kalibrasyon yeniden yapılır.
13. **Kesinti (yeni görevler):** 3a'nın 10. kararıyla aynıdır. Nesne–konum baştan başlarken bütün bölümleri aynı setle yeniden yapar (gecikmeli hatırlama dahil). Bu kabul edilebilir: çiftler 14 oturum boyunca aynıdır.
14. **Yanıt dokunuşu:** Izgara hücreleri ve kareler, 3a'daki düğmeler gibi `Listener.onPointerDown` ile dinlenir; zaman `ctx.rt.nowMs()`. Aynı anda ikinci parmak, bir denemede ya da dizide fazladan yanıt sayılmaz: yanıt kaydedilir kaydedilmez sonraki dokunuşlar o hücre gösterimi bitene kadar (200 ms vurgu + boşluk) yok sayılır.
15. **Ekran boyutları:** Nesne ızgarası kare, hücre en az 72 dp. Uzamsal dizi alanı 3:4 oranlı, kareler 72 dp, merkezler 3a'nın 6. kararındaki yerleşimden. İkisi de 360×640 dp ekranda, yazı ölçeği 1,3 iken taşmadan sığar.
16. **Çalışma dalı:** `adim-3b-gorevler`. `main`'e birleştirme Sudenur'un onayıyla yapılır.

## Genel kısıtlar

- Flutter 3.50.x stable, Dart 3.14. Flutter bu kapsayıcıda `~/flutter` altındadır: `export PATH=$HOME/flutter/bin:$PATH`.
- Klasör, dosya ve kod tanımlayıcıları ASCII ve İngilizcedir. Ekrandaki her metin Türkçedir.
- Katılımcının gördüğü ekranlar yazı okumadan anlaşılır olmalıdır: simge ve ses. Her yönergenin bir `Cue`'su, `metinler.tr.txt`'de bir satırı ve `assets/audio/` altında bir WAV dosyası vardır. Tonlar `Cue` değildir (konuşma değildir), `metinler.tr.txt`'de yer almaz.
- Yanıt düğmeleri ekranın altındadır, en az 96 dp. Diğer dokunma hedefleri (hücre, kare, menü düğmeleri) en az 72 dp.
- Görev ekranlarında uyaranlar animasyonsuz, anında belirir ve kaybolur. Hareket yalnızca el gösteriminde vardır. Zemin açık, uyaran koyudur. Renk tek başına anlam taşımaz (yanan kare hem renk hem kalın kenarlıkla belli olur).
- Ekran dikey kilitlidir, oturum boyunca kapanmaz. Sistem yazı ölçeği en fazla 1,3'tür.
- Tepki ve yerleştirme süresi yalnızca `RtClock` ile ölçülür. Duvar saati `clock.now()` ile okunur. `DateTime.now()` kullanılmaz.
- Değerler sunucuyla birebir aynıdır:
  - görevler: `object_location`, `flanker`, `choice_rt`, `spatial_span`, `calibration`, `shape_copy`
  - aşamalar: `practice`, `warmup`, `test`, `study`, `immediate_recall`, `delayed_recall`
  - uyaran sürümü: `v1` (değişmez; uyaran dosyalarına dokunulmaz)
- Bir görev kaydında en fazla 400 deneme, bir oturumda en fazla 12 görev kaydı.
- Cihaz anahtarı yalnızca güvenli depoda tutulur. Katılımcı verisi `print`/`debugPrint` ile yazdırılmaz.
- Firebase, analitik, hata raporlama, reklam ya da bulut servis kütüphanesi eklenmez. Bu planda yeni bağımlılık yoktur.
- Repo herkese açıktır: IP adresi, e-posta, gerçek katılımcı kodu, PIN repoya girmez. Testlerde `K7M4QX`, `TEST01` gibi uydurma kodlar kullanılır.
- Testler:
  - `cd mobile && flutter analyze` sorunsuz, `flutter test` geçer.
  - Sunucu tarafına dokunan görevlerde `cd server && .venv/bin/python -m pytest -q` da geçer. Bu kapsayıcıda önce `service postgresql start` çalıştırılır.
- Commit mesajları ASCII ve Türkçedir. Her mesaj şu iki satırla biter:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
  `Claude-Session: https://claude.ai/code/session_013HrZWMEvJHU1J2XYVqEdtb`
- Commit'ler `adim-3b-gorevler` dalına gönderilir.

## İnceleme odağı

1. **Oturum 0'da 12 kayıt sınırı:** Deneme turu tekrarlanır ve tur içinde görevler kesilirse kayıt sayısı 12'yi geçmemeli; geçerse sunucu oturum 0'ı reddeder ve kurulum hiç gönderilemez. Test Görev 7'de (`practice tour keeps session 0 within 12 runs`).
2. **Kurulumda uygulamanın kapanması:** Kalibrasyondan sonra ya da tur sırasında uygulama kapanıp açılırsa kalibrasyon tekrarlanmamalı, menü açılmalı; açık kayıt kesilmiş sayılmalı. Test Görev 7'de (`resume after calibration opens practice menu`).
3. **İki parmak ya da hızlı çift dokunuş:** Izgarada ve karelerde aynı anda iki dokunuş tek yanıt sayılmalı; sunum ve çalışma sırasındaki dokunuşlar kaydedilmemeli. Testler Görev 4'te (`taps during presentation are ignored`, `two pointers count as one tap`) ve Görev 5'te (`taps during study are ignored`, `second tap on recall is ignored`).
4. **Nesne–konum sırasında telefon çağrısı:** İlk kesintide görev aynı setle `restarted=true` ile baştan başlamalı; ikincisinde bırakılıp oturum oklu dikkatle sürmeli. Test Görev 5'te (`interruption restarts once then gives up`).
5. **Küçük telefon ve büyük yazı:** 360×640 dp, yazı ölçeği 1,3 iken ızgara hücreleri ve kareler en az 72 dp kalmalı, uzun giriş ekranında Başla düğmesi görünür olmalı. Testler Görev 3'te (`long intro fits 360x640 at text scale 1.3`), Görev 4'te ve Görev 5'te (`fits 360x640 at text scale 1.3`).

## Dosya yapısı

```
server/
  tools/generate_tones.py              alıştırma tonları (yeni)
  tests/test_generate_tones.py         (yeni)
  tests/test_mobile_contract.py        tam oturum örneği eklenir
mobile/
  pubspec.yaml                         assets/objects/ eklenir
  assets/audio/                        yeni sesler, tone_correct.wav, tone_wrong.wav, metinler.tr.txt
  assets/objects/                      12 PNG, LICENSE, SOURCES.md (yeni)
  lib/audio/cues.dart                  yeni Cue'lar, Tone
  lib/audio/cue_player.dart            playTone
  lib/data/models.dart                 maxTaskRunsPerSession
  lib/stimuli/stimuli.dart             ObjectLocationSet, ObjectPair, SpatialSpanSet
  lib/session/session_flow.dart        allowRestart, usesLongIntro, isPracticeSession
  lib/tasks/task_intro.dart            ortak giriş ekranı (two_choice_task'tan taşınır)
  lib/tasks/hand_demo.dart             DemoStep, HandDemo (yeni)
  lib/tasks/two_choice_task.dart       alıştırma kipi, allowRestart
  lib/tasks/flanker_task.dart          uzun giriş ve gösterim
  lib/tasks/choice_rt_task.dart        uzun giriş ve gösterim
  lib/tasks/object_images.dart         nesne adı → görsel yolu (yeni)
  lib/tasks/object_location_task.dart  (yeni)
  lib/tasks/spatial_span_task.dart     (yeni)
  lib/tasks/daily_tasks.dart           dört görev, oturum 15
  lib/setup/practice_tour.dart         (yeni)
  lib/setup/setup_screen.dart          deneme turu menüsü
  test/support/task_driver.dart        görevleri ekrandan doğru yanıtlayan yardımcılar (yeni)
  test/fixtures/session_upload_full_v1.json (yeni)
  test/integration/fourteen_days_screens_test.dart (yeni)
```

---

### Task 1 (Görev 1): Alıştırma tonları ve yeni sesler

**Dosyalar:**
- Oluştur: `server/tools/generate_tones.py`, `server/tests/test_generate_tones.py`, `mobile/assets/audio/tone_correct.wav`, `mobile/assets/audio/tone_wrong.wav`, karar 10'daki 10 sesin yer tutucu WAV'ları
- Değiştir: `mobile/lib/audio/cues.dart`, `mobile/lib/audio/cue_player.dart`, `mobile/assets/audio/metinler.tr.txt`
- Test: `mobile/test/audio/cues_test.dart`

**Arayüzler:**
- Üretir:
  - `enum Tone { correct('tone_correct'), wrong('tone_wrong') }` — `String get assetPath => 'audio/$id.wav'`.
  - `CuePlayer.playTone(Tone t) → Future<void>`. `AssetCuePlayer` ikinci bir `AudioPlayer` kullanır. `RecordingCuePlayer.tones` (`List<Tone>`).
  - Yeni `Cue`'lar: `objectIntro('object_intro')`, `objectFinal('object_final')`, `objectStudy('object_study')`, `objectRecall('object_recall')`, `spanIntro('span_intro')`, `spanYourTurn('span_your_turn')`, `objectLong('object_long')`, `flankerLong('flanker_long')`, `choiceLong('choice_long')`, `spanLong('span_long')`.
  - `python -m tools.generate_tones --out <klasör>`; içinde `tone_samples(kind: str) -> list[int]` (16 bit örnekler).

- [ ] **Adım 1: Testleri yaz.**
  - Sunucu: `test_tones_have_expected_length` (doğru tonu 240 ms ± 1 ms, yanlış tonu 300 ms ± 1 ms, 44 100 Hz, tek kanal, 16 bit); `test_tones_fade_in_and_out` (ilk ve son örnek 0, ilk 10 ms'nin en büyük genliği son 10 ms'den önceki bölümden küçük); `test_cli_writes_both_files` (`--out tmp_path` iki dosyayı yazar).
  - Mobil `cues_test.dart`: `every tone has an asset file`; `recording player keeps tones apart` (`playTone(Tone.correct)` → `tones == [Tone.correct]`, `played` boş). Mevcut `every cue has a text line and an asset file` testi yeni `Cue`'ları kapsar.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `cd server && .venv/bin/python -m pytest tests/test_generate_tones.py -q` (modül yok) ve `cd mobile && flutter test test/audio/cues_test.dart` (tanımsız adlar).
- [ ] **Adım 3: Uygula.** Tonlar yalnızca standart kütüphaneyle (`wave`, `math`, `struct`) üretilir. Metinler karar 10'daki tablodan `metinler.tr.txt`'ye eklenir. Yer tutucular `python -m tools.generate_audio --placeholder --only <yeni kimlikler>` ile yazılır. Tonlar `--out ../mobile/assets/audio` ile üretilir ve repoya eklenir.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** Sunucu testleri (önce `service postgresql start`) ve `flutter analyze && flutter test`.
- [ ] **Adım 5: Commit.** `Mobil: alistirma tonlari ve 3b sesleri`

### Task 2 (Görev 2): Uyaran modelleri ve nesne görselleri

**Dosyalar:**
- Oluştur: `mobile/assets/objects/*.png` (12), `mobile/assets/objects/LICENSE`, `mobile/assets/objects/SOURCES.md`, `mobile/lib/tasks/object_images.dart`
- Değiştir: `mobile/lib/stimuli/stimuli.dart`, `mobile/pubspec.yaml`
- Test: `mobile/test/stimuli/stimuli_test.dart`, `mobile/test/tasks/object_images_test.dart` (yeni)

**Arayüzler:**
- Üretir:
  - `class ObjectPair { final String object; final int cell; }`
  - `class ObjectLocationSet { final String setId; final int rows, cols; final List<ObjectPair> pairs; final List<String>? studyOrder, immediateOrder, delayedOrder; int cellOf(String object); }`
  - `class SpatialSpanSet { final String setId; final List<Offset> layout; final List<List<int>> sequences; }` (`layout` normalleştirilmiş (x, y)).
  - `SessionStimuli.objectLocation` (`ObjectLocationSet?`) ve `SessionStimuli.spatialSpan` (`SpatialSpanSet?`).
  - `String objectImage(String name)` → `'assets/objects/$name.png'`; `const List<String> knownObjects` (karar 11'deki 12 ad).

- [ ] **Adım 1: Testleri yaz.**
  - `parses object location of session 2`: 8 çift, `rows == cols == 4`, üç sıra da dolu, `cellOf('teapot') == 1`.
  - `session 1 has no delayed order` ve `session 15 has only delayed order` (`studyOrder` ve `immediateOrder` `null`, `delayedOrder` 8 nesne).
  - `parses spatial span of session 0`: 9 nokta, `sequences == [[8, 7], [6, 8], [1, 7, 3]]`.
  - `session 15 has no other tasks`: `flanker`, `choiceRt`, `spatialSpan` `null`.
  - `object_images_test`: `every object in every session has an image` (oturum 0–15'teki bütün nesne adları `knownObjects` içinde ve dosyası var) ve `license file is present`.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `flutter test test/stimuli test/tasks/object_images_test.dart`. Beklenen: tanımsız adlar.
- [ ] **Adım 3: Uygula.** Görseller `https://raw.githubusercontent.com/googlefonts/noto-emoji/main/png/128/<dosya>` adresinden indirilip karar 11'deki adlarla kaydedilir; `LICENSE` aynı reponun kökündeki lisanstır. `SOURCES.md` her dosyanın kaynak adını ve indirme tarihini yazar. `pubspec.yaml`'a `- assets/objects/` eklenir.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`.
- [ ] **Adım 5: Görselleri göster.** 12 görseli adlarıyla tek bir resimde birleştir (kapsayıcının geçici klasöründe, repoya girmez) ve Sudenur'a gönder. Onay beklemeden sonraki göreve geç; itiraz gelirse yalnızca PNG değişir.
- [ ] **Adım 6: Commit.** `Mobil: nesne-konum ve uzamsal dizi uyaran modelleri, Noto Emoji gorselleri`

### Task 3 (Görev 3): Ortak giriş ekranı, el gösterimi ve iki düğmeli görevlerde alıştırma

**Dosyalar:**
- Oluştur: `mobile/lib/tasks/task_intro.dart`, `mobile/lib/tasks/hand_demo.dart`
- Değiştir: `mobile/lib/session/session_flow.dart`, `mobile/lib/data/models.dart`, `mobile/lib/tasks/two_choice_task.dart`, `mobile/lib/tasks/flanker_task.dart`, `mobile/lib/tasks/choice_rt_task.dart`
- Test: `mobile/test/tasks/task_intro_test.dart` (yeni), `mobile/test/tasks/flanker_task_test.dart`, `mobile/test/tasks/choice_rt_task_test.dart`

**Arayüzler:**
- Tüketir: Görev 1'den `Tone`, `CuePlayer.playTone`, `Cue.flankerLong`, `Cue.choiceLong`.
- Üretir:
  - `session_flow.dart`: `const int practiceSession = 0;` `bool isPracticeSession(int i) => i == practiceSession;` `bool usesLongIntro(int i) => i <= 1;` `TaskStepContext.allowRestart` (`bool`, varsayılan `true`).
  - `models.dart`: `const int maxTaskRunsPerSession = 12;` (sunucudaki `MAX_TASK_RUNS`).
  - `hand_demo.dart`: `class DemoStep { const DemoStep({required this.scene, this.hand, this.press = false, required this.duration}); final Widget scene; final Alignment? hand; final bool press; final Duration duration; }` ve `class HandDemo extends StatefulWidget { const HandDemo({super.key, required List<DemoStep> steps}); }` (bir kez oynar, son adımda durur; yeni `key` ile baştan oynar).
  - `task_intro.dart`: `class TaskIntro extends StatefulWidget { const TaskIntro({super.key, required IconData icon, required Cue cue, required CuePlayer cues, required VoidCallback onStart, List<DemoStep>? demo}); }` — açılınca `cue`'yu çalar; `task-replay` sesi (ve varsa gösterimi) baştan oynatır; `task-start` `onStart`'ı çağırır. `demo` yoksa 3a'daki büyük simge gösterilir.
  - `TwoChoiceTaskView`'a eklenenler: `bool feedback` (her yanıtta ve zaman aşımında ton), `bool allowRestart`, `List<DemoStep>? demo`. `intro` ve `introIcon` kalır.
  - `List<DemoStep> flankerDemo()` (`flanker_task.dart`), `List<DemoStep> choiceRtDemo()` (`choice_rt_task.dart`).

- [ ] **Adım 1: Testleri yaz.**
  - `task_intro_test.dart`:
    - `plays cue on open and on replay` (`played == [cue, cue]`).
    - `start calls onStart once` (iki hızlı dokunuşta da bir kez).
    - `long intro fits 360x640 at text scale 1.3`: `demo` verilmiş giriş ekranında taşma yok, `task-start` görünür ve en az 72 dp.
    - `demo plays once and stops on last step`: adım sürelerinin toplamı kadar pompalanınca son adımın sahnesi görünür; bir kez daha bekleyince değişmez; `task-replay` sonrası ilk adımın sahnesi yeniden görünür.
  - `flanker_task_test.dart`:
    - `session 0 records practice phase and plays tones`: oturum 0 bağlamında doğru yanıt `Tone.correct`, yanlış yanıt ve zaman aşımı `Tone.wrong` çalar; bütün denemeler `phase == 'practice'`.
    - `test trials play no tone`: oturum 3'te `tones` boş.
    - `sessions 0 and 1 use long intro`: oturum 1'de ilk çalan `Cue.flankerLong`, oturum 2'de `Cue.flankerIntro`.
    - `no restart when not allowed`: `allowRestart: false` iken kesinti görevi bitirir (`done` çağrılır, ikinci kayıt açılmaz).
  - `choice_rt_task_test.dart`: aynı dört test, `Cue.choiceLong` / `Cue.choiceIntro` ile.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `flutter test test/tasks`. Beklenen: tanımsız adlar.
- [ ] **Adım 3: Uygula.**
  - `_Intro`, `TaskIntro` olarak `task_intro.dart`'a taşınır; `TwoChoiceTaskView.initState`'teki ses çalma `TaskIntro`'ya geçer.
  - `FlankerTask` ve `ChoiceRtTask`: oturum 0'da `trialPhase: 'practice'`, `feedback: true`; `usesLongIntro` ise uzun ses ve gösterim; `allowRestart: ctx.allowRestart`.
  - Gösterim adımları tasarım notundaki gibidir. Oklu dikkat: `→ → ← → →` örneği, el ortadaki oka gider (ok kalınlaşır), sonra sol düğmeye dokunur. Seçimli tepki: daire sağda belirir, el sağ düğmeye dokunur.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`. 3a'nın mevcut görev testleri ses sırasına bağlıysa ve giriş sesi artık `TaskIntro`'dan çalıyorsa, testin beklediği sıra değişmemeli; değişiyorsa sebebini ledger'a yaz.
- [ ] **Adım 5: Commit.** `Mobil: ortak giris ekrani, el gosterimi, iki dugmeli gorevlerde alistirma`

### Task 4 (Görev 4): Uzamsal dizi görevi

**Dosyalar:**
- Oluştur: `mobile/lib/tasks/spatial_span_task.dart`
- Test: `mobile/test/tasks/spatial_span_task_test.dart` (yeni)

**Arayüzler:**
- Tüketir: Görev 2'den `SpatialSpanSet`; Görev 3'ten `TaskIntro`, `DemoStep`, `isPracticeSession`, `usesLongIntro`, `TaskStepContext.allowRestart`; 3a'dan `TrialSink`, `StoreTrialSink`, `MemoryTrialSink`.
- Üretir:
  - `const String spatialSpanTask = 'spatial_span';`
  - Süreler: `spanLitMs = 1000`, `spanGapMs = 500`, `spanTapLitMs = 200`, `spanIdleTimeoutMs = 15000`, `spanTimeLimitMs = 120000`, `spanSquareSize = 72` (dp).
  - `class SpatialSpanTask implements TaskStep { SpatialSpanTask(SpatialSpanSet set, {TrialSink Function(TaskStepContext)? sinkFor}); }`
  - `List<DemoStep> spatialSpanDemo()`.
  - Kare anahtarları: `Key('span-square-$i')`; yanan kare `Key('span-lit-$i')`.

- [ ] **Adım 1: Testleri yaz.** `MemoryTrialSink` ve `ManualRtClock` ile.
  - `presents each square 1000 ms with 500 ms gaps`: ilk dizinin kareleri sırayla yanar; 1000 ms sonra söner; 500 ms sonra sıradaki yanar; son kareden sonra `Cue.spanYourTurn` çalar.
  - `correct taps make a correct trial`: kayıt `stimulus == {'sequence': [0, 1], 'length': 2}`, `response == {'taps': [0, 1]}`, `correct == true`, `phase == 'test'`, `rt_ms` = son dokunuş − yanıt başlangıcı.
  - `wrong order is wrong and does not stop early`: `[1, 0]` dokununca kayıt `correct == false`, iki dokunuştan sonra biter.
  - `two wrong at a length ends the task`: 2 uzunluğundaki iki dizi yanlış → 2 deneme, görev biter (`done`).
  - `one correct at a length moves on`: biri doğru → sıradaki 3 uzunluğundaki dizi sunulur.
  - `idle 15 s makes the trial wrong`: yanıt sırasında 15 000 ms dokunuş yok → `timed_out == true`, `correct == false`, `response == {'taps': []}`.
  - `stops after 120 s when the sequence ends`: `ManualRtClock` 120 001 ms ileri alınınca, o anki dizi bittikten sonra görev biter.
  - `taps during presentation are ignored` ve `two pointers count as one tap` (aynı anda iki parmak → tek dokunuş).
  - `session 0 runs all practice sequences with tones`: oturum 0'da 3 dizi de çalışır (hepsi yanlış olsa da), her dizinin sonunda bir ton, `phase == 'practice'`.
  - `interruption restarts once then gives up` (3a'daki kural; ikinci kayıt `restarted == true`).
  - `fits 360x640 at text scale 1.3`: 9 kare görünür, her biri en az 72 dp, birbirine ve alan dışına taşmaz.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `flutter test test/tasks/spatial_span_task_test.dart`.
- [ ] **Adım 3: Uygula.** Karar 5, 6 ve 14'e göre. Alan `AspectRatio(3/4)` içinde, kare merkezleri `layout`'tan. Yanan kare koyu dolgu ve kalın kenarlıkla belli olur. Gösterim: iki kare sırayla yanar, el aynı sırayla dokunur.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`.
- [ ] **Adım 5: Commit.** `Mobil: uzamsal dizi gorevi`

### Task 5 (Görev 5): Nesne–konum görevi

**Dosyalar:**
- Oluştur: `mobile/lib/tasks/object_location_task.dart`
- Test: `mobile/test/tasks/object_location_task_test.dart` (yeni)

**Arayüzler:**
- Tüketir: Görev 2'den `ObjectLocationSet`, `objectImage`; Görev 3'ten `TaskIntro`, `DemoStep`, `isPracticeSession`, `usesLongIntro`, `allowRestart`; 3a'dan `TrialSink`.
- Üretir:
  - `const String objectLocationTask = 'object_location';`
  - Süreler: `objectStudyMs = 3000`, `objectStudyGapMs = 500`, `objectRecallTimeoutMs = 20000`, `objectCellLitMs = 200`, `objectRecallGapMs = 300`, `objectPartLeadIn = Duration(milliseconds: 2000)`, `objectCellMinSize = 72` (dp).
  - `class ObjectLocationTask implements TaskStep { ObjectLocationTask(ObjectLocationSet set, {TrialSink Function(TaskStepContext)? sinkFor}); }`
  - `List<DemoStep> objectLocationDemo()`.
  - Hücre anahtarları: `Key('object-cell-$i')`; sorulan nesne `Key('object-prompt')`; çalışmada gösterilen nesne `Key('object-study-$name')`.

- [ ] **Adım 1: Testleri yaz.** `MemoryTrialSink` ve `ManualRtClock` ile.
  - `session 1 runs study then immediate recall`: 8 `study` + 8 `immediate_recall` denemesi, `index` 0–15; `delayed_recall` yok.
  - `session 2 starts with delayed recall`: ilk 8 deneme `delayed_recall`, `delayedOrder` sırasıyla.
  - `session 15 runs only delayed recall`: 8 deneme, hepsi `delayed_recall`; giriş sesi `Cue.objectFinal`.
  - `study shows each object 3000 ms in its cell`: nesne doğru hücrede görünür, 3000 ms sonra kaybolur, 500 ms sonra sıradaki görünür; kayıt `stimulus == {'object': ..., 'cell': ...}`, `response == null`.
  - `recall records cell and placement time`: doğru hücre → `correct == true`, `response == {'cell': n}`, `rt_ms` = dokunuş − nesnenin göründüğü an; yanlış hücre → `correct == false`.
  - `recall times out after 20 s`: `timed_out == true`, `correct == false`, `response == null`; sıradaki nesne gelir.
  - `taps during study are ignored` ve `second tap on recall is ignored` (aynı nesne için ikinci dokunuş yeni deneme açmaz, sıradaki nesneye de sayılmaz).
  - `each part starts with its cue`: çalışma öncesi `Cue.objectStudy`, hatırlama öncesi `Cue.objectRecall`, ardından 2000 ms boş ızgara.
  - `session 0 is practice with tones`: bütün denemeler `phase == 'practice'`, `stimulus['part']` `'study'` ya da `'immediate_recall'`; her hatırlama yanıtında bir ton, çalışmada ton yok.
  - `interruption restarts once then gives up`: çalışma sırasında kesinti → kayıt `interrupted`, giriş ekranı; Başla → yeni kayıt `restarted == true`, gecikmeli hatırlamadan (varsa) başlar; ikinci kesinti → `done`.
  - `fits 360x640 at text scale 1.3`: 16 hücre ve sorulan nesne görünür, hücreler en az 72 dp.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `flutter test test/tasks/object_location_task_test.dart`.
- [ ] **Adım 3: Uygula.** Karar 3, 4 ve 14'e göre. Nesne görseli `Image.asset(objectImage(name))`, hücreyi dolduracak boyutta. Gösterim: bir nesne kendi hücresinde görünür ve kaybolur; sonra üstte sorulur, el o hücreye dokunur.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`.
- [ ] **Adım 5: Commit.** `Mobil: nesne-konum gorevi`

### Task 6 (Görev 6): Günlük sıra, oturum 15 ve tam oturum örneği

**Dosyalar:**
- Değiştir: `mobile/lib/tasks/daily_tasks.dart`, `server/tests/test_mobile_contract.py`
- Oluştur: `mobile/test/fixtures/session_upload_full_v1.json`
- Test: `mobile/test/tasks/daily_tasks_test.dart` (yeni), `mobile/test/session/session_screen_test.dart`, `mobile/test/data/session_store_test.dart`

**Arayüzler:**
- Tüketir: Görev 4 ve 5'teki görevler; 3a'dan `FlankerTask`, `ChoiceRtTask`, `stepsFor`.
- Üretir: `List<TaskStep> dailyTasks(StimulusLibrary lib, int index)` — karar 2'deki listeler; diğer sıra numaralarında boş liste.

- [ ] **Adım 1: Testleri yaz.**
  - `daily_tasks_test.dart`: `sessions 0 to 14 have four tasks in order` (görev adları `['object_location', 'flanker', 'choice_rt', 'spatial_span']`) ve `session 15 has only object location`.
  - `session_screen_test.dart`: `session 15 runs delayed recall then all done` (oturum 15'te ön soru yok, nesne–konum biter bitmez `Cue.allDone` çalar, oturum `completed` olur).
  - `session_store_test.dart`: `full daily payload matches fixture`: 3a'daki günlük örnek kuran yardımcının yanına, dört görevli (nesne–konum üç bölümüyle, uzamsal dizi iki denemeyle) bir oturum kurulur; `uploadPayload` çıktısı `test/fixtures/session_upload_full_v1.json` ile aynı olmalı.
  - `test_mobile_contract.py`: `test_full_daily_fixture_is_valid` (`SessionUpload.model_validate`) ve görev adlarının sırasının `object_location, flanker, choice_rt, spatial_span` olduğu.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `flutter test test/tasks/daily_tasks_test.dart test/session test/data` ve sunucu testi (örnek dosya yok).
- [ ] **Adım 3: Uygula.** `dailyTasks` listeleri; örnek dosya, mobil testin ürettiği çıktıdan bir kez yazılıp elle kontrol edilir (uydurma `id`, sabit tarihler).
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test` ve sunucu testleri.
- [ ] **Adım 5: Commit.** `Mobil: tam gunluk sira ve oturum 15`

### Task 7 (Görev 7): Kurulumda deneme turu

**Dosyalar:**
- Oluştur: `mobile/lib/setup/practice_tour.dart`
- Değiştir: `mobile/lib/setup/setup_screen.dart`, `mobile/lib/main.dart` (kurulum ekranına `tasksFor` verilir)
- Test: `mobile/test/setup/practice_tour_test.dart` (yeni), `mobile/test/setup/setup_screen_test.dart`

**Arayüzler:**
- Tüketir: Görev 6'dan `dailyTasks(lib, 0)`; Görev 3'ten `maxTaskRunsPerSession`, `TaskStepContext.allowRestart`; 3a'dan `SessionStore.taskAttempts`, `closeOpenRuns`, `progress`.
- Üretir:
  - `class PracticeTour extends StatefulWidget { const PracticeTour({super.key, required SessionStore store, required String sessionId, required List<TaskStep> tasks, required CuePlayer cues, required RtClock rt, required VoidCallback onDone}); }` — görevleri sırayla çalıştırır, arka plana geçişte o anki göreve `onInterrupted()` iletir, her görevde `priorAttempts` turun kendi kayıtlarından ve `allowRestart` karar 12'deki formülden gelir.
  - `bool canStartPracticeTour(int usedRuns) => usedRuns + 4 <= maxTaskRunsPerSession;`
  - `bool practiceAllowsRestart({required int usedRuns, required int remainingTasks}) => usedRuns + remainingTasks + 1 <= maxTaskRunsPerSession;`
  - `SetupScreen`'e `required List<TaskStep> Function() practiceTasks`. Anahtarlar: `practice-start`, `setup-finish`, menü metni `practice-full` ("Deneme turu için yer kalmadı.").

- [ ] **Adım 1: Testleri yaz.**
  - `practice_tour_test.dart`:
    - `budget rules`: `canStartPracticeTour(8) == true`, `canStartPracticeTour(9) == false`; `practiceAllowsRestart(usedRuns: 7, remainingTasks: 4) == true`, `(usedRuns: 8, remainingTasks: 4) == false`.
    - `runs four practice tasks in order then calls onDone` (görev adları sırası `object_location, flanker, choice_rt, spatial_span`; bütün denemeler `practice`).
    - `practice tour keeps session 0 within 12 runs`: kalibrasyon kaydından (1) sonra birinci tur kesintisiz biter (5). İkinci turda her görev bir kez kesilir: ilk üç görev baştan başlar (11), dördüncüde `allowRestart` yanlıştır ve tur biter (12). Kayıt sayısı hiçbir anda 12'yi geçmez; üçüncü tur başlatılamaz (`practice-start` kapalı, `practice-full` görünür).
  - `setup_screen_test.dart`:
    - `after calibration shows practice menu` (`practice-start` metni "Deneme turunu başlat", `setup-finish` var).
    - `after a tour the button says repeat` ("Deneme turunu tekrarla").
    - `setup can finish without practice` (oturum 0 yalnızca kalibrasyon kaydıyla `completed` gönderilir).
    - `resume after calibration opens practice menu`: kalibrasyon bitmiş, bir alıştırma kaydı açık kalmış oturum 0'a dönülünce kalibrasyon ekranı açılmaz, menü açılır ve açık kayıt `interrupted` olur.
    - `resume during calibration recalibrates` (3a davranışı korunur).
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `flutter test test/setup`.
- [ ] **Adım 3: Uygula.** Kurulum ekranının aşamaları: form → kalibrasyon → menü ⇄ tur. Menü metni araştırmacıya yöneliktir: "4. Deneme turu: telefonu katılımcıya verin." Kalibrasyonun bitip bitmediği `progress(id).finishedTasks.contains('calibration')` ile anlaşılır.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `flutter analyze && flutter test`.
- [ ] **Adım 5: Commit.** `Mobil: kurulumda deneme turu`

### Task 8 (Görev 8): Ekranlardan geçen 14 günlük test

**Dosyalar:**
- Oluştur: `mobile/test/support/task_driver.dart`, `mobile/test/integration/fourteen_days_screens_test.dart`

**Arayüzler:**
- Tüketir: bütün görevlerin anahtarları (Görev 3–5, 7), `StimulusLibrary`, `test/support/app_env.dart`, `fake_server.dart`.
- Üretir (yalnızca testte):
  - `Future<void> completeObjectLocation(WidgetTester t, ObjectLocationSet set)` — her soruda doğru hücreye dokunur.
  - `Future<void> completeTwoChoice(WidgetTester t)` — her uyaranda doğru düğmeye dokunur.
  - `Future<void> completeSpatialSpan(WidgetTester t, SpatialSpanSet set, {required bool practice})` — her diziyi doğru dokunur, görev bitene kadar.
  - `Future<void> completeSession(WidgetTester t, StimulusLibrary lib, int index)` — giriş ekranlarında Başla'ya basar, soruları yanıtlar, görevleri yukarıdakilerle bitirir.

- [ ] **Adım 1: Testi yaz.** `fourteen days through the screens`:
  - Uygulama sahte sunucuyla kaydolmuş olarak açılır. Kurulumda kalibrasyon, bir deneme turu ve "Kurulumu bitir".
  - Ardından 14 gün boyunca her gün saat 10:00'da ana ekrandan Başla ve `completeSession`; 15. gün oturum 15.
  - Beklenenler (sahte sunucunun aldığı gövdelerden):
    - 16 oturum gönderilmiş, `session_index` 0–15, hepsi `completed`.
    - Oturum 0: bir `calibration` ve dört alıştırma kaydı, bütün denemeleri `practice`.
    - Oturum 1: nesne–konumda `delayed_recall` yok; oturum 2–14: 8 `delayed_recall`, 8 `study`, 8 `immediate_recall`, hepsi doğru.
    - Oturum 1–14: oklu dikkat ve seçimli tepkide ısınma ve test denemeleri 3a'daki sayılarda, hepsi doğru; uzamsal dizide en uzun doğru dizi ya 9 olur ya da 120 sn sınırına kadar bütün diziler doğrudur.
    - Oturum 15: yalnızca bir `object_location` kaydı, 8 `delayed_recall`.
    - Hiçbir oturumda 12'den fazla görev kaydı yok.
- [ ] **Adım 2: Çalıştır.** `flutter test test/integration/fourteen_days_screens_test.dart`. Bu test yeni kod istemez; düşerse önceki görevlerdeki bir hatayı gösterir. Hata `superpowers:systematic-debugging` ile ilgili görevin dosyasında giderilir ve o görevin testine bir kopyası eklenir.
- [ ] **Adım 3: Tam çalıştırma.** `flutter analyze && flutter test`. Beklenen: hepsi geçer.
- [ ] **Adım 4: Commit.** `Mobil: ekranlardan gecen 14 gunluk test`

### Task 9 (Görev 9): Telefonlarda deneme ve sesler (Sudenur ile)

**Dosyalar:**
- Değiştir: `mobile/assets/audio/*.wav` (Piper çıktıları), `README.md` (durum tablosu, "sessiz yer tutucu" cümlesi)

- [ ] **Adım 1: Metin onayı.** Karar 10'daki metinleri Sudenur'a göster. Düzeltme isterse `metinler.tr.txt` değişir; `cues_test` yeniden çalıştırılır.
- [ ] **Adım 2: Piper.** Sudenur Mac'inde Adım 2'deki gibi `--piper-model ... --only <yeni kimlikler>` ile 10 sesi üretip `git push` eder. Kapsayıcıda çekilir, dosyaların süresi kontrol edilir (yer tutucu 0,4 sn değil).
- [ ] **Adım 3: Telefonlarda deneme.** Sudenur Samsung'da ve iPhone'da kurulum → deneme turu → günlük oturum yapar (tarih ayarıyla oturum 2 ve oturum 15 de). Kontrol listesi: görseller net mi; el gösterimi anlaşılır mı; tonlar duyuluyor mu; ızgara ve kareler parmakla rahat mı; görevler arasında takılma var mı.
- [ ] **Adım 4: Belgeler.** README durum tablosunda Adım 3 "Tamamlandı"; artık geçerli olmayan "sessiz yer tutucu" cümlesi düzeltilir.
- [ ] **Adım 5: Commit.** `Mobil: 3b sesleri (Piper) ve belgeler`
