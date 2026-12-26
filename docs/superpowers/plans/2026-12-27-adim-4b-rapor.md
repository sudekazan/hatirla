# Adım 4b: Rapor, dışa aktarım ve örnek veri — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Bir katılımcının 14 günlük sonuçlarını ekranda ve PDF'te gösteren raporu, yönetici için veri dışa aktarımını ve raporu gösterebilmek için simüle örnek katılımcıları eklemek.

**Mimari:**
- `server/analysis/` veritabanını ve FastAPI'yi bilmeyen saf Python paketidir: temizleme, ölçümler ve simülasyon. Panel raporu ve Adım 5'teki analizler aynı kodu kullanır.
- `app/services/report.py` veritabanındaki kayıtları `analysis` kayıtlarına çevirir ve şablonun göstereceği `ReportData`'yı kurar. Ölçümler saklanmaz, her açılışta ham denemelerden hesaplanır.
- Rapor gövdesi tek şablondur (`rapor_govde.html`); ekran sayfası ve PDF onu içerir. Grafikler sunucuda matplotlib ile çizilir, PDF'i WeasyPrint üretir. JavaScript yoktur.
- Örnek veri, telefonun gönderdiği biçimde üretilir, `SessionUpload` ile doğrulanır ve `store_session` ile (telefonla aynı yoldan) yazılır.
- Mobil uygulama ve mobil API değişmez.

**Teknoloji:** Python 3.12 (`server/.venv`), FastAPI, SQLAlchemy 2, Alembic, Jinja2, PostgreSQL 16, pytest. Yeni bağımlılıklar: `numpy>=2`, `matplotlib>=3.9`, `weasyprint>=68`; yalnızca testler için `pypdf>=5`.

**Tasarım belgeleri:**
- `docs/superpowers/specs/2026-12-26-adim-4-panel-design.md` (bağlayıcı; 4b hedefleri 6–9)
- `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (Bölüm 2.2, 2.3, 7.3, 8, 11.2, 12, 13, 14, 16.2, 16.3)

## Bu planın verdiği kararlar

Sudenur'un kontrol etmesi gerekenler **(kontrol et)** ile işaretlidir.

**Ölçümler**

1. **Hangi görev kaydı kullanılır:** Bir oturumda her görev için kesilmemiş (`interrupted=false`) ve bitmiş (`ended_at` dolu) **son** kayıt kullanılır. Böyle bir kayıt yoksa o görevin o oturumdaki ölçümü boştur; grafikte boşluk, tabloda "—" görünür. Kesilen kayıtlar yalnızca "Bağlam" bölümünde sayılır.
2. **Hangi denemeler sayılır:** `practice`, `warmup` ve `study` denemeleri hiçbir ölçüme girmez. Oturum 0 günlük ölçümlere girmez.
3. **Temizleme (oklu dikkat ve seçimli tepki):** Doğru ve zaman aşımı olmayan `test` denemelerinin tepki süreleri alınır. Önce 150 ms'den kısalar, sonra kalanların ortalamasından 3 örneklem standart sapmasından fazla uzak olanlar atılır (bir kez, tekrarlanmaz). İki sayı ayrı raporlanır. **(kontrol et)** Doğruluk ve zaman aşımı sayısı temizlemeden etkilenmez.
4. **Doğruluk:** doğru `test` denemesi ÷ bütün `test` denemeleri (zaman aşımı yanlış sayılır).
5. **Ortalama, standart sapma, değişim katsayısı:** Ortalama en az 1, standart sapma ve değişim katsayısı en az 2 tepki süresi ister; yoksa boştur. Standart sapma `ddof=1`.
6. **Dikkat dağıtıcı etkisi:** temizlenmiş uyumsuz ortalaması − temizlenmiş uyumlu ortalaması; biri boşsa boştur.
7. **Nesne–konum:** anlık ve gecikmeli doğru sayısı (0–8) ve ortalama yerleştirme süresi (zaman aşımı dışındaki yanıtlar, temizleme uygulanmaz). O aşamada hiç deneme yoksa değer boştur (oturum 1'de gecikmeli, oturum 15'te anlık yoktur); hepsi yanlışsa **0**'dır.
8. **Uzamsal dizi:** en uzun doğru dizi (hiç doğru yoksa 0) ve toplam doğru dizi sayısı.
9. **Öğrenme eğimi:** doğru sayısının oturum sırasına göre en küçük kareler eğimi; doğrusal (x = sıra) ve logaritmik (x = ln sıra). Anlık için oturum 1–14, gecikmeli için 2–15. En az 3 nokta ister, yoksa "—".
10. **Haftalık ortalamalar:** oturum 1–7 ve 8–14. Yalnızca dışa aktarımda bulunur, raporda gösterilmez.

**Rapor**

11. **Adresler:** `GET /panel/katilimci/{code}/rapor` ve `GET /panel/katilimci/{code}/rapor.pdf`. Katılımcı sayfasında "Raporu aç", rapor sayfasında "PDF indir" düğmesi. Dosya adı `hatirla-rapor-K7M4QX.pdf`. İkisi de `Cache-Control: no-store`.
12. **Erişim ve denetim:** Başkasının katılımcısı 404. Başarılı görüntülemede `view_report`, PDF'te `download_pdf` kaydı yazılır; 404'te yazılmaz.
13. **Başlık:** kod, yaş, cinsiyet, eğitim yılı; ilk ve son günlük oturumun tarihleri; "N/14 oturum (uyum %X)"; telefonun platformu ve modeli. Grup ve MoCA raporda **yer almaz** (şablonda yok, yanlış yorum doğurabilir). **(kontrol et)**
14. **Uyarı (aynen):** "Bu rapor tanı amaçlı değildir. Ölçümler henüz klinik olarak doğrulanmamıştır; referans değer bulunmamaktadır."
15. **Örnek veri etiketi (aynen):** "Örnek (simüle) veri". Katılımcı listesinde, katılımcı sayfasında, raporun üstünde ve PDF'in **her sayfasının** üst kenarında görünür.
16. **Bölümler:** ana belgedeki beş bölüm, aynı sırayla ve adla: "Nesne–konum öğrenme eğrisi", "Tepki süresi ve değişkenliği", "Uzamsal bellek dizisi", "Bağlam", "Cihaz ve kalibrasyon". Her grafiğin altında aynı değerlerin oturum bazında tablosu bulunur (grafiği göremeyen de okuyabilsin).
17. **Bağlam:** oturum başına tarih, telefonun saatiyle başlama saati, uyku, yorgunluk, önceki oturumdan sonra kaçırılan gün (`gap_days − 1`, en az 0), kesilen görev kaydı sayısı, "Tek başına" (Evet/Hayır/—).
18. **Cihaz ve kalibrasyon:** platform, model, işletim sistemi, uygulama sürümü, ekran yenileme hızı, kare aralığı ortalaması / standart sapması / en uzunu, basit tepki süresi (kalibrasyon denemeleri; karar 3'teki temizleme) ortalaması ve standart sapması.
19. **Sayı biçimi:** ondalık virgül (`+0,31`); süreler tam ms; değişim katsayısı iki basamak; doğruluk tam yüzde. Boş değer "—". Sayfada hiçbir durumda "nan", "None" ya da "inf" görünmez.
20. **Günlük oturum yoksa:** başlık ve uyarı görünür, bölümler yerine "Rapor için en az bir günlük oturum gerekir." yazar. PDF aynı içerikle üretilir.
21. **Yorum yok:** raporda eşik, renkli değerlendirme, "normal/anormal", "risk" ya da "iyi/kötü" sözü geçmez.
22. **Grafikler:** 4 çizgi grafik: nesne–konum (anlık ve gecikmeli; y 0–8, x 1–15), tepki süresi (iki görevin ortalaması ± SS), en uzun dizi (y 0–9), uyku ve yorgunluk (y 1–5). İki seri yalnızca renkle değil işaret ve çizgi biçimiyle de ayrılır. Boş oturumda çizgi kesilir. SVG, yazılar yola çevrilerek (`svg.fonttype="path"`) üretilir ve `<img src="data:image/svg+xml;base64,…" alt="…">` olarak gömülür; böylece ekran ve PDF aynı görünür, dışarıdan dosya yüklenmez.
23. **PDF güvenliği:** WeasyPrint'in dosya ve ağ erişimi kapatılır; yalnızca `data:` adresleri açılır. Sayfa A4, altta sayfa numarası, kod ve oluşturulma tarihi.
24. **Eşzamanlılık:** matplotlib aynı anda birden çok istekte güvenli değildir; çizim tek bir kilitle (`threading.Lock`) sırayla yapılır.

**Dışa aktarım**

25. **Adres:** `GET|POST /panel/disa-aktar`, yalnızca yönetici (403), üst şeritte "Dışa aktar". Formda "Örnek (simüle) katılımcıları dışarıda bırak" kutusu vardır, başta işaretsizdir. POST ZIP indirir ve `export_csv` kaydı yazar. Dosya adı `hatirla-veri-YYYYAAGG.zip` (İstanbul tarihi).
26. **Dosyalar:** `participants.csv`, `sessions.csv`, `task_runs.csv`, `trials.csv`, `session_metrics.csv`, `participant_metrics.csv` ve sütunları Türkçe açıklayan `OKUBENI.txt`. UTF-8, virgülle ayrılmış, ondalık nokta, boş değer boş hücre. Sütun adları İngilizcedir, çünkü Adım 5'teki analiz kodu okuyacak. Katılımcı yalnızca `participant_code` ile gösterilir.
27. **Girmeyenler:** PIN özeti, cihaz anahtarı özeti, form kimliği, oluşturan kullanıcının e-postası, denetim kaydı.
28. **Hücre güvenliği:** telefondan gelen metinler (`device_model`, `os_version`, `app_version`, `set_id`, `stimulus_version`) `=`, `+`, `-`, `@` ya da sekmeyle başlıyorsa başına `'` konur; Excel bunları formül sanmaz.

**Örnek veri**

29. **Alan:** `participants.is_demo` (boolean, boş olamaz, varsayılan `false`), göç `0003`. Panelden örnek katılımcı oluşturulamaz.
30. **Komutlar:** `python -m app.cli create-demo --created-by E-POSTA` üç katılımcı oluşturur, kodlarını ve profil adlarını yazar (PIN yazmaz). O kullanıcının zaten örnek katılımcısı varsa hiçbir şey yapmaz, hata verir (çıkış kodu 2). `python -m app.cli delete-demo` **yalnızca** `is_demo=true` katılımcıları siler ve sayısını yazar.
31. **Profiller (kontrol et):**
    - *Düzenli öğrenen:* her gün oturum; anlık doğru yaklaşık 3'ten 8'e çıkar; tepki süreleri kararlı.
    - *Değişken tepki süreli:* tepki süresi standart sapması belirgin yüksek; uyku ve yorgunluk oynak; oturum 5'te oklu dikkat bir kez kesilip baştan yapılmış; oturum 10'da "tek başına" Hayır.
    - *Gün kaçıran:* oturum 4'ten önce 2, oturum 9 ve 12'den önce 1'er gün kaçırılmış; oturum 9'da seçimli tepki iki kez kesilmiş ve oturum yarım kalmış.
32. **Tarihler:** Son oturum (15) komutun çalıştığı günden bir gün öncedir, geri kalanlar geriye doğru yerleşir. Üçünün de durumu "Tamamlandı" olur; oluşturulma tarihi oturum 0'ın günüdür.
33. **Uyaranlar:** `tools.generate_stimuli.generate()` çıktısı kullanılır (telefondaki setlerin aynısı); JSON dosyaları kopyalanmaz. Her profilin sabit bir tohumu vardır; aynı tarih ve tohum aynı veriyi üretir.
34. **Cihaz:** örnek katılımcıya `model="Örnek telefon (simüle)"` olan bir cihaz kaydı eklenir. Anahtarı üretilip atılır; kimse bu kayıtla sunucuya bağlanamaz.

## Genel kısıtlar

- Raporda tanı, risk etiketi, "normal/anormal" ya da referans değer bulunmaz. Örnek veri hiçbir yerde etiketsiz görünmez.
- Üçüncü taraf hizmet, CDN, dış yazı tipi ya da dış istek yoktur. Bu plandaki dört paket dışında bağımlılık eklenmez.
- Repo herkese açıktır: gerçek kod, PIN, e-posta, IP, parola, dışa aktarım ya da ekran görüntüsü girmez. Testlerde `K7M4QX`, `TEST01` ve `@example.org` kullanılır.
- PIN ve cihaz anahtarı hiçbir sayfaya (PIN'in tek seferlik sayfaları dışında), günlüğe ya da dosyaya yazılmaz.
- Panel metinleri Türkçedir. Kod adları İngilizce, yorumlar Türkçedir (mevcut düzen).
- Testler: `cd server && .venv/bin/python -m pytest -q` (önce `service postgresql start`). Commit mesajları ASCII Türkçedir.

## Review Focus

1. **Az veri:** yalnızca kurulumu yapmış, 1 oturumu olan ya da hiç oturumu olmayan katılımcının raporu ve PDF'i hatasız açılmalı; eğimler "—" olmalı. (Görev 4 `test_report_with_little_data`, Görev 5 `test_pdf_without_sessions`)
2. **Kesilen ve yeniden başlayan görev:** aynı oturumdaki iki kayıt birlikte sayılmamalı; iki kez kesilen görev 0 değil boş görünmeli. (Görev 1 `test_picks_last_finished_run`, `test_interrupted_only_gives_no_metric`)
3. **Hepsi yanlış ya da zaman aşımı:** ortalama tepki süresi boş, doğruluk %0 olmalı; sayfada "nan" görünmemeli. (Görev 1 `test_all_timeouts`, Görev 4 `test_report_never_shows_nan`)
4. **Örnek verinin gerçek sanılması:** etiket PDF'in her sayfasında, dışa aktarımda `is_demo` sütununda olmalı; `delete-demo` gerçek katılımcıya dokunmamalı. (Görev 3, 5, 6)
5. **Yetkisiz erişim:** başka araştırmacı rapora ya da PDF'e giderse 404 almalı ve denetim kaydı oluşmamalı; araştırmacı dışa aktaramamalı. (Görev 4, 5, 6)

---

### Task 1 (Görev 1): Temizleme ve ölçümler

**Dosyalar:**
- Oluştur: `server/analysis/__init__.py`, `server/analysis/records.py`, `server/analysis/cleaning.py`, `server/analysis/metrics.py`, `server/tests/test_metrics.py`
- Değiştir: `server/pyproject.toml` (`numpy>=2`; paket listesine `analysis*` ve `tools*`)

**Arayüzler:**
- Tüketir: yok.
- Üretir (hepsi `@dataclass(frozen=True)`, değerler `None` olabilir):
  - `records.TrialRow(phase: str, stimulus: dict, response: dict | None, correct: bool | None, rt_ms: float | None, timed_out: bool)`
  - `records.RunRow(task: str, finished: bool, interrupted: bool, restarted: bool, trials: tuple[TrialRow, ...])`
  - `records.SessionRow(index: int, completed: bool, runs: tuple[RunRow, ...])`
  - `cleaning.CleanRts(kept: tuple[float, ...], dropped_fast: int, dropped_outlier: int)` ve `cleaning.clean_rts(rts: Iterable[float], *, min_ms=150.0, sd_limit=3.0) -> CleanRts`
  - `metrics.RtMetrics(n_test, accuracy, timeouts, mean_ms, sd_ms, cv, dropped_fast, dropped_outlier)`
  - `metrics.FlankerMetrics(rt: RtMetrics, distractor_ms)`
  - `metrics.ObjectMetrics(immediate_correct, delayed_correct, immediate_rt_ms, delayed_rt_ms)`
  - `metrics.SpanMetrics(longest, correct_count)`
  - `metrics.SessionMetrics(index, objects: ObjectMetrics | None, flanker: FlankerMetrics | None, choice: RtMetrics | None, span: SpanMetrics | None, interrupted_runs: int)`
  - `metrics.Slopes(immediate_linear, immediate_log, delayed_linear, delayed_log)`
  - `metrics.ParticipantMetrics(sessions: tuple[SessionMetrics, ...], slopes: Slopes, weekly: dict[str, tuple[float | None, float | None]])`
  - `metrics.pick_run(session: SessionRow, task: str) -> RunRow | None`
  - `metrics.rt_metrics(trials: Iterable[TrialRow]) -> RtMetrics`
  - `metrics.session_metrics(session: SessionRow) -> SessionMetrics`
  - `metrics.participant_metrics(sessions: Iterable[SessionRow]) -> ParticipantMetrics` (oturum 0'ı atar, sıraya dizer). `weekly` anahtarları: `immediate_correct`, `delayed_correct`, `flanker_mean_ms`, `flanker_cv`, `distractor_ms`, `choice_mean_ms`, `choice_cv`, `span_longest`.

- [ ] **Adım 1: Testleri yaz** (elle hesaplanmış değerlerle).

```python
def test_clean_drops_fast_then_outlier():
    r = clean_rts([100.0] + [500.0] * 20 + [5000.0])
    assert (r.dropped_fast, r.dropped_outlier) == (1, 1)
    assert r.kept == (500.0,) * 20

def test_clean_keeps_150_and_empty():
    assert clean_rts([150.0]).kept == (150.0,)
    assert clean_rts([]) == CleanRts((), 0, 0)

def test_rt_metrics_by_hand():
    # doğrular 400, 500, 600; bir yanlış (900), bir zaman aşımı
    m = rt_metrics([ok(400), ok(500), ok(600), wrong(900), timeout()])
    assert (m.n_test, m.accuracy, m.timeouts) == (5, 0.6, 1)
    assert (m.mean_ms, m.sd_ms, m.cv) == (500.0, 100.0, 0.2)
```

  - `test_distractor_effect`: uyumlu 400 ve 500, uyumsuz 550 ve 650 → `150.0`; uyumsuz doğru yoksa `None`.
  - `test_all_timeouts`: 24 zaman aşımı → doğruluk `0.0`, `mean_ms`, `sd_ms`, `cv` `None`.
  - `test_single_rt_has_mean_but_no_sd`.
  - `test_warmup_practice_study_are_ignored`.
  - `test_object_metrics`: 8 anlık denemenin 5'i doğru → 5; gecikmeli deneme yok → `None`; 8 gecikmelinin hepsi yanlış → 0; yerleştirme süresi zaman aşımını katmaz.
  - `test_span_metrics`: uzunluk 2 doğru, 2 doğru, 3 yanlış, 3 doğru, 4 yanlış, 4 yanlış → `longest=3`, `correct_count=3`; hepsi yanlış → 0 ve 0.
  - `test_picks_last_finished_run`: kesilmiş kayıt ve ardından `restarted` kayıt → ikincisi kullanılır, `interrupted_runs == 1`.
  - `test_interrupted_only_gives_no_metric`: iki kesilmiş `choice_rt` → `choice is None`; `finished=False` kayıt da kullanılmaz.
  - `test_linear_and_log_slope`: anlık doğru `i` (1–8) → doğrusal `1.0`; `2·ln(i)+1` → logaritmik `2.0` (`pytest.approx`).
  - `test_slope_needs_three_points`: iki oturum → dört eğim de `None`.
  - `test_session_zero_is_excluded` ve `test_closing_session_counts_for_delayed`: oturum 15 gecikmeli eğime girer, anlık eğime girmez.
  - `test_weekly_means`: hafta 1 boşsa ilk değer `None`.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `.venv/bin/python -m pytest tests/test_metrics.py -q` → `ModuleNotFoundError: analysis`.
- [ ] **Adım 3: Uygula.** `analysis` içinden `app` içe aktarılmaz. Aykırı değer eşiği `abs(x − ort) > sd_limit · sd`.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q`.
- [ ] **Adım 5: Commit.** `Analiz: temizleme ve olcumler`

### Task 2 (Görev 2): Örnek katılımcı işareti

**Dosyalar:**
- Oluştur: `server/migrations/versions/0003_ornek_katilimci.py`
- Değiştir: `server/app/models/participant.py`, `server/app/services/participants.py`, `server/app/panel/common.py`, `server/app/panel/templates/katilimcilar.html`, `server/app/panel/templates/katilimci.html`, `server/app/panel/static/panel.css`, `server/tests/factories.py`, `server/tests/test_panel_participants.py`, `server/tests/test_panel_participant_page.py`

**Arayüzler:**
- Üretir:
  - `Participant.is_demo: Mapped[bool]` (`default=False`, `server_default` false).
  - `create_participant(..., is_demo: bool = False)`.
  - `common.DEMO_LABEL = "Örnek (simüle) veri"`; `render` bunu her şablona `DEMO_LABEL` adıyla verir.
  - `factories.add_participant(..., is_demo: bool = False)`.

- [ ] **Adım 1: Testleri yaz.**
  - `test_demo_label_in_list_and_page`: `is_demo=True` katılımcının satırında ve sayfasında "Örnek (simüle) veri" bir kez geçer; gerçek katılımcınınkinde geçmez.
  - `test_new_participant_form_cannot_set_demo`: POST'a `is_demo=1` eklenir → oluşan katılımcıda `is_demo is False`.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.**
- [ ] **Adım 3: Uygula.** Göç geçici bir veritabanına karşı `alembic revision --autogenerate --rev-id 0003` ile üretilir ve gözden geçirilir; `downgrade` sütunu siler.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q` (göç ile modelin eşleştiğini denetleyen mevcut test dahil).
- [ ] **Adım 5: Commit.** `Panel: ornek katilimci isareti (is_demo)`

### Task 3 (Görev 3): Simülasyon ve örnek veri komutları

**Dosyalar:**
- Oluştur: `server/analysis/simulate.py`, `server/app/services/demo.py`, `server/tests/test_simulate.py`, `server/tests/test_demo.py`
- Değiştir: `server/app/cli.py`

**Arayüzler:**
- Tüketir: Görev 1 `participant_metrics`; Görev 2 `is_demo`; mevcut `SessionUpload`, `store_session`, `tools.generate_stimuli.generate`.
- Üretir:
  - `simulate.Profile` (dondurulmuş veri sınıfı: ad, tohum, yaş, cinsiyet, eğitim yılı, sayısal parametreler, kaçırılan günler, kesintiler) ve `simulate.DEMO_PROFILES: tuple[Profile, Profile, Profile]` (adlar: "Düzenli öğrenen", "Değişken tepki süreli", "Gün kaçıran").
  - `simulate.simulate_sessions(profile: Profile, stimuli: dict[int, dict], *, last_date: date) -> list[dict]`: oturum 0–15 için 16 gövde, `POST /sessions` biçiminde, tarih sırasıyla.
  - `demo.create_demo(db, *, created_by: User, today: date) -> list[tuple[Participant, str]]` (katılımcı ve profil adı); örnek varsa `ValueError("Bu kullanıcının zaten örnek katılımcıları var. Önce delete-demo komutunu çalıştırın.")`.
  - `demo.delete_demo(db) -> int`.

**Sayısal ayarlar** (tepki süresi = normal + üstel kuyruk, 180 ms'den kısa olamaz; denemelerin %1'i 110–140 ms'lik erken dokunuş):

| | Düzenli öğrenen | Değişken tepki süreli | Gün kaçıran |
|---|---|---|---|
| Yaş, cinsiyet, eğitim | 68, K, 8 | 72, E, 5 | 65, K, 11 |
| Anlık doğru olasılığı, oturum 1 → 14 | 0,38 → 0,97 | 0,35 → 0,75 | 0,35 → 0,85 |
| Gecikmeli doğru olasılığı, oturum 2 → 15 | 0,25 → 0,92 | 0,20 → 0,65 | 0,20 → 0,75 |
| Oklu dikkat ortalaması / normal SS / kuyruk (ms) | 640 / 60 / 50 | 700 / 150 / 140 | 660 / 80 / 60 |
| Uyumsuz denemede ek süre (ms) | 70 | 95 | 80 |
| Seçimli tepki ortalaması / normal SS / kuyruk (ms) | 440 / 40 / 35 | 500 / 110 / 100 | 460 / 50 / 45 |
| Doğruluk, zaman aşımı olasılığı | 0,97, 0,002 | 0,92, 0,02 | 0,95, 0,01 |
| Dizi: bu uzunluğa kadar 0,9, sonrası 0,25 doğru olasılığı | 5 | 4 | 5 |

- [ ] **Adım 1: Simülasyon testlerini yaz** (üç profil için parametreli).
  - `test_payloads_are_valid_uploads`: 16 gövdenin hepsi `SessionUpload.model_validate` geçer; `set_id` ve `stimulus` değerleri `generate()` ile aynıdır.
  - `test_trial_counts`: oturum 2: oklu dikkat 2 `warmup` + 32 `test`, seçimli tepki 2 + 24, nesne–konum 8 + 8 + 8. Oturum 1'de gecikmeli yok. Oturum 15'te yalnızca 8 gecikmeli. Oturum 0'da kalibrasyon (12 deneme ve `calibration`) ve `practice` denemeleri.
  - `test_trial_shape_matches_phone`: her görev için anahtar kümeleri `mobile/test/fixtures/session_upload_full_v1.json` içindeki denemelerle aynı; `rt_ms == response_ms − onset_ms`; zaman aşımında `response`, `response_ms`, `rt_ms` boş (dizide `response.taps` kalır); `onset_ms` kayıt içinde artar.
  - `test_span_follows_stop_rule`: aynı uzunlukta iki yanlıştan sonra deneme yok; bir doğru varsa uzunluk artar.
  - `test_dates_and_gaps`: oturum 15'in tarihi `last_date`; `gap_days` tarih farkına eşit; "Gün kaçıran" için oturum 1–14 en çok 21 takvim gününe sığar.
  - `test_same_seed_same_data`.
  - Gövdeleri ölçüm kayıtlarına çeviren küçük yardımcı (`rows_from_payloads`) test dosyasındadır.
  - `test_profiles_look_as_described`: "Düzenli öğrenen"in anlık doğrusal eğimi `> 0.2`; "Değişken"in 14 oturumluk ortalama `flanker_cv` değeri "Düzenli"ninkinin en az 1,5 katı; "Gün kaçıran"ın oturum 9 `choice` ölçümü boş.
- [ ] **Adım 2: Komut testlerini yaz.**
  - `test_create_demo`: 3 katılımcı, hepsi `is_demo`, durum `completed`, 16'şar oturum; çıktıda üç kod ve profil adı var, "PIN" yok; çıkış kodu 0.
  - `test_create_demo_twice_is_refused`: ikinci çalıştırma 2 döner, katılımcı sayısı 3 kalır.
  - `test_create_demo_unknown_user`: çıkış kodu 2, hiçbir şey yazılmaz.
  - `test_create_demo_failure_leaves_nothing`: `store_session` ikinci katılımcıda hata verirse hiçbir örnek katılımcı kalmaz.
  - `test_delete_demo_keeps_real`: gerçek katılımcı ve oturumları durur, örnekler gider, "3 örnek katılımcı silindi." yazar; örnek yokken "0 örnek katılımcı silindi.".
- [ ] **Adım 3: Çalıştır, düştüklerini gör.**
- [ ] **Adım 4: Uygula.** `store_session` her oturumda commit eder; bu yüzden hata olursa o çalıştırmada oluşan örnekler silinerek geri alınır. `simulate.py` yalnızca standart kitaplığı kullanır (`random.Random(tohum)`).
- [ ] **Adım 5: Çalıştır, geçtiklerini gör.** `.venv/bin/python -m pytest -q`.
- [ ] **Adım 6: Commit.** `Ornek veri: simulasyon ve create-demo, delete-demo komutlari`

### Task 4 (Görev 4): Rapor ekranı

**Dosyalar:**
- Oluştur: `server/app/services/report.py`, `server/app/panel/charts.py`, `server/app/panel/reports.py`, `server/app/panel/templates/rapor.html`, `server/app/panel/templates/rapor_govde.html`, `server/app/panel/static/rapor.css`, `server/tests/test_report.py`, `server/tests/test_charts.py`
- Değiştir: `server/pyproject.toml` (`matplotlib>=3.9`), `server/app/panel/__init__.py`, `server/app/panel/common.py` (sayı filtreleri), `server/app/panel/templates/katilimci.html` ("Raporu aç")

**Arayüzler:**
- Tüketir: Görev 1 ölçümleri, Görev 2 `DEMO_LABEL`, Görev 3 `create_demo` (testlerde dolu rapor için); mevcut `get_visible`, `progress_of`, `log_action`, `render`, `no_store`.
- Üretir:
  - `report.to_session_rows(p: Participant) -> tuple[SessionRow, ...]` (`finished` = `ended_at` dolu).
  - `report.load_for_report(db, participants: Sequence[Participant]) -> None`: oturum, görev kaydı ve denemeleri sabit sayıda sorguyla yükler.
  - `report.build_report(db, p: Participant, *, now: datetime) -> ReportData`. `ReportData` alanları: `participant`, `is_demo`, `progress`, `first_date`, `last_date`, `device`, `calibration`, `simple_rt: RtMetrics | None`, `metrics: ParticipantMetrics`, `context: list[ContextRow]`, `has_daily: bool`, `generated_at`.
  - `charts.report_charts(data: ReportData) -> dict[str, Chart]`; `Chart(src: str, alt: str)`; anahtarlar `objects`, `rt`, `span`, `context`.
  - Jinja filtreleri: `sayi(value, basamak=0, isaretli=False)`, `yuzde(value)`; `None` ve sonlu olmayan sayı → "—".
  - `rapor_govde.html` şablonu `r` (`ReportData`), `charts`, `DEMO_LABEL` ve etiket sözlüklerini bekler.

- [ ] **Adım 1: Testleri yaz.**
  - `test_report_shows_sections_and_warning`: örnek katılımcının raporunda karar 14'teki uyarı aynen, beş bölüm başlığı sırayla, "14/14 oturum", etiket, dört `data:image/svg+xml` resmi ve boş olmayan dört `alt` var; "HBB", "MoCA", "normal", "risk" geçmez.
  - `test_report_values_match_metrics`: `participant_metrics` ile hesaplanan eğim sayfada `+0,31` biçiminde yazar.
  - `test_report_with_little_data`: üç durum (oturum yok, yalnızca oturum 0, yalnızca oturum 1) → 200; ilk ikisinde "Rapor için en az bir günlük oturum gerekir.", üçüncüde eğimler "—".
  - `test_report_never_shows_nan`: bütün denemeleri zaman aşımı olan oturum → sayfada `nan`, `None`, `inf` geçmez, doğruluk `%0`.
  - `test_interrupted_task_shows_dash`: iki kez kesilen görev tabloda "—", Bağlam'da kesinti 2.
  - `test_report_writes_audit`: 200'den sonra bir `view_report` kaydı.
  - `test_other_clinician_gets_404_without_audit`; yönetici 200 alır.
  - `test_report_is_no_store`.
  - `test_real_participant_has_no_demo_label`.
  - `test_report_query_count_is_constant`: 3 ve 15 oturumlu iki raporda SQL sorgusu sayısı aynı.
  - `test_charts.py`: `test_svg_has_no_external_reference` (çözülen SVG'de `http` yalnızca ad alanı bildirimlerinde), `test_gap_breaks_line` (boş oturum NaN olarak çizilir, hata vermez), `test_same_data_same_svg`, `test_charts_in_parallel` (8 iş parçacığı, hepsi aynı sonucu verir).
- [ ] **Adım 2: Çalıştır, düştüğünü gör.**
- [ ] **Adım 3: Uygula.** Çizime başlamadan önce `dataviz` becerisi okunur (renk, işaret, eksen kuralları). `matplotlib.figure.Figure` doğrudan kullanılır, `pyplot` kullanılmaz; `svg.hashsalt` sabittir ve SVG'ye tarih yazılmaz.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q`.
- [ ] **Adım 5: Commit.** `Panel: katilimci raporu`

### Task 5 (Görev 5): PDF ve Docker imajı

**Dosyalar:**
- Oluştur: `server/app/panel/pdf.py`, `server/app/panel/templates/rapor_pdf.html`, `server/tests/test_report_pdf.py`
- Değiştir: `server/pyproject.toml` (`weasyprint>=68`; `dev`: `pypdf>=5`), `server/app/panel/reports.py`, `server/app/panel/templates/rapor.html` ("PDF indir"), `server/app/panel/static/rapor.css` (`@page`), `server/Dockerfile`, `.github/workflows/server.yml`, `server/README.md` (yerelde gereken sistem paketleri)

**Arayüzler:**
- Tüketir: Görev 4 `build_report`, `report_charts`, `rapor_govde.html`.
- Üretir: `pdf.html_to_pdf(html: str) -> bytes` (`data:` dışındaki her adresi reddeder, istek göndermez); `GET /panel/katilimci/{code}/rapor.pdf`.

- [ ] **Adım 1: Testleri yaz** (metin `pypdf` ile okunur).
  - `test_pdf_has_same_content`: `application/pdf`, `Content-Disposition: attachment; filename="hatirla-rapor-….pdf"`, `no-store`; metinde uyarı, beş bölüm başlığı ve ekrandakiyle aynı eğim değeri.
  - `test_pdf_turkish_letters`: "Öğrenme eğimi", "değişkenliği", "Çalışma"daki ğ, ş, ı, İ, ç, ö, ü harfleri metinde doğru.
  - `test_demo_label_on_every_page`: örnek katılımcıda her sayfanın metninde etiket var; gerçek katılımcıda hiçbirinde yok.
  - `test_pdf_without_sessions`: 200 ve "Rapor için en az bir günlük oturum gerekir.".
  - `test_pdf_does_not_fetch`: `file:///etc/passwd` ve `http://127.0.0.1:<yerel sunucu>/x` resimli HTML → PDF üretilir, yerel sunucuya istek gelmez.
  - `test_pdf_audit_and_access`: `download_pdf` kaydı; başka araştırmacı 404 ve kayıt yok.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.**
- [ ] **Adım 3: Uygula.** Dockerfile'a `libpango-1.0-0 libpangoft2-1.0-0 libharfbuzz-subset0 fonts-dejavu-core` (`--no-install-recommends`, ardından apt listeleri silinir) ve `MPLCONFIGDIR=/tmp/matplotlib` eklenir. PDF yazı tipi DejaVu Sans'tır.
- [ ] **Adım 4: Sürekli entegrasyonu güncelle.** `server.yml`: testlerden önce aynı apt paketleri kurulur. Yeni `docker` işi `docker build -t hatirla-deneme server` ve imajın içinde `app.panel.pdf.html_to_pdf("<p>ğşİ</p>")` çalıştırıp çıktının `%PDF` ile başladığını denetler. Böylece PDF'i üretemeyen bir imaj ana dala girmeden yakalanır.
- [ ] **Adım 5: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q`; dal gönderilir ve iki CI işi de yeşil olur.
- [ ] **Adım 6: Commit.** `Panel: rapor PDF'i, Docker imajina PDF kitapliklari`

### Task 6 (Görev 6): Dışa aktarım

**Dosyalar:**
- Oluştur: `server/app/services/export.py`, `server/app/panel/exports.py`, `server/app/panel/templates/disa_aktar.html`, `server/tests/test_export.py`
- Değiştir: `server/app/panel/__init__.py`, `server/app/panel/templates/base.html`

**Arayüzler:**
- Tüketir: Görev 1 `participant_metrics`; Görev 4 `to_session_rows`, `load_for_report`; mevcut `require_admin`, `check_csrf`, `log_action`.
- Üretir: `export.build_export(db, *, include_demo: bool, now: datetime) -> bytes` (ZIP); sütunlar `export.COLUMNS: dict[str, tuple[str, ...]]` içinde sabittir:

| Dosya | Sütunlar |
|---|---|
| `participants.csv` | `participant_code, is_demo, status, age, sex, education_years, group, moca_total, clinical_mci_diagnosis, daily_time, session1_date, created_date` |
| `sessions.csv` | `participant_code, session_index, local_date, started_at_utc, ended_at_utc, tz_offset_minutes, gap_days, sleep, fatigue, alone, completed, stimulus_version, app_version, device_platform, device_model, os_version, refresh_rate_hz, frame_interval_mean_ms, frame_interval_sd_ms, frame_interval_max_ms, frames_measured` |
| `task_runs.csv` | `participant_code, session_index, run_index, task, set_id, started_at_utc, ended_at_utc, interrupted, restarted` |
| `trials.csv` | `participant_code, session_index, run_index, trial_index, phase, stimulus_json, response_json, correct, onset_ms, response_ms, rt_ms, raw_event_ms, timed_out` |
| `session_metrics.csv` | `participant_code, session_index, immediate_correct, delayed_correct, immediate_rt_ms, delayed_rt_ms, flanker_accuracy, flanker_mean_ms, flanker_sd_ms, flanker_cv, flanker_distractor_ms, flanker_timeouts, flanker_dropped_fast, flanker_dropped_outlier, choice_accuracy, choice_mean_ms, choice_sd_ms, choice_cv, choice_timeouts, choice_dropped_fast, choice_dropped_outlier, span_longest, span_correct_count, interrupted_runs` |
| `participant_metrics.csv` | `participant_code, sessions_done, compliance_pct, immediate_slope_linear, immediate_slope_log, delayed_slope_linear, delayed_slope_log` ve her haftalık ölçüm için `<ölçüm>_week1, <ölçüm>_week2` |

- [ ] **Adım 1: Testleri yaz.**
  - `test_zip_contents`: yedi dosya; başlık satırları `COLUMNS` ile aynı; bir gerçek ve bir örnek katılımcıyla satır sayıları veritabanındakiyle aynı.
  - `test_trial_values_round_trip`: bir denemenin `rt_ms` ve `stimulus_json` değerleri okunup veritabanıyla karşılaştırılır; boş değer boş hücredir.
  - `test_metrics_match_report`: `session_metrics.csv` değerleri `participant_metrics` ile aynı.
  - `test_no_secrets`: bütün dosyalarda PIN özeti, cihaz anahtarı özeti, form kimliği ve kullanıcı e-postası geçmez.
  - `test_exclude_demo`: kutu işaretliyken örnek katılımcı hiçbir dosyada yok; işaretsizken `is_demo` sütunu `true`.
  - `test_formula_cells_are_escaped`: `model="=1+1"` → hücre `'=1+1`; negatif sayılar değişmez.
  - `test_export_requires_admin_and_csrf`: araştırmacı GET ve POST 403; yanlış belirteç 403; ikisinde de kayıt yok.
  - `test_export_audit_and_headers`: `export_csv` kaydı, `application/zip`, `no-store`, dosya adı İstanbul tarihiyle.
  - `test_empty_database`: ZIP yalnızca başlık satırlarıyla üretilir.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.**
- [ ] **Adım 3: Uygula.**
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q`.
- [ ] **Adım 5: Commit.** `Panel: disa aktarim (CSV)`

### Task 7 (Görev 7): Belgeler ve ekran görüntüleri (Sudenur'a)

**Dosyalar:**
- Değiştir: `README.md` (Adım 4 "tamamlandı"), `server/README.md` (rapor, dışa aktarım, `create-demo` ve `delete-demo`), ana tasarım belgesi Bölüm 20 (karar 15'in yerini `is_demo` aldı: demo verisi ayrı kurulumda değil, aynı kurulumda etiketli)

- [ ] **Adım 1: Belgeleri güncelle.**
- [ ] **Adım 2: Yerelde çalıştır.** Ayrı `hatirla_demo` veritabanı, uydurma iki kullanıcı, `create-demo`.
- [ ] **Adım 3: Görüntüleri al ve incele.** Playwright (1280×800, `deviceScaleFactor: 2`) ile üç rapor, örnek etiketli liste ve dışa aktarma sayfası; PDF sayfaları resme çevrilip bakılır: kesilen tablo, taşan yazı, sayfa sonunda yalnız kalan başlık olmamalı. Görüntüler ve bir örnek PDF Sudenur'a gönderilir; repoya girmez.
- [ ] **Adım 4: Bütün testler.** `cd server && .venv/bin/python -m pytest -q`.
- [ ] **Adım 5: Commit.** `Belge: Adim 4b rapor, disa aktarim ve ornek veri`

## Kapsam dışı

- Adım 5'in istatistikleri (`stats.py`, `run.py`) ve iki gruplu simülasyon.
- 21 gün dolunca durumun `expired` yapılması.
- 4a son incelemesinden ertelenen küçük notlar.

## Yayına alma (birleştirmeden sonra, Sudenur ile)

Dal Sudenur'un onayıyla `main`'e birleştirilir, `image` iş akışı yeni imajı üretir. Sudenur sunucuda imajı çeker ve `hatirla` servisini yeniden başlatır; göç `0003` açılışta kendiliğinden uygulanır. Ardından `create-demo` komutunu panel hesabının e-postasıyla çalıştırır, örnek raporu ekranda ve PDF'te açar. İmaj, grafik ve PDF kitaplıkları yüzünden belirgin büyür; sunucunun belleği de o sırada kontrol edilir. Komutlar o anda ona kendi kutularında verilir. Sunucuda elle dosya değiştirilmez.
