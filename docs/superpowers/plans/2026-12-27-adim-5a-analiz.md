# Adım 5a: Analiz paketi — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Dışa aktarım ZIP'ini ya da simüle iki grubu okuyup tasarımdaki istatistiksel analizleri yapan, tablo ve grafik üreten bir komut yazmak; bu analizlerin bilerek konan etkileri bulduğunu, etki yokken de uydurmadığını göstermek.

**Mimari:**
- Her şey `server/analysis/` içindedir ve veritabanını bilmez. Ölçümler panel raporuyla aynı `metrics.py`'den gelir.
- İki giriş vardır: dışa aktarım ZIP'i (`read_export`) ve simüle kohort (`cohort_dataset`). İkisi de aynı `Dataset`'i verir; analizler hangisinden geldiğini bilmez.
- `stats.py` hesaplar, `figures.py` çizer, `run.py` komut satırıdır, `verify.py` çok sayıda simüle çalışmayla paketi sınar.
- İstatistik kitaplıkları sunucu imajına **girmez**; ayrı bir kurulum seçeneğidir. Sunucu, panel ve mobil uygulama davranışı değişmez, sunucuya yeniden kurulum gerekmez.

**Teknoloji:** Python 3.12, numpy, matplotlib, Jinja2 (hepsi var). Yeni, yalnızca `analysis` seçeneğinde: `pandas>=2.2`, `scipy>=1.13`, `statsmodels>=0.14.4`, `scikit-learn>=1.5`.

**Tasarım belgesi:** `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (Bölüm 2.1 madde 4, 2.3, 8, 13, 16.3, 19 madde 4, 5, 10). Öneri metnindeki T4 hedefi bağlayıcıdır: öğrenme eğimi farkı d = 0,8 ve grup başına 26 kişiyle en az %80 güç; etkisiz simülasyonda yaklaşık %5 yanlış pozitif.

**Kapsam:** Adım 5'in analiz kısmı. İnternetsiz çalışma testinin telefonda yapılması (T2), uçtan uca gösterim, erişilebilirlik listesi ve mağaza sürümleri ayrı bir planda (5b) ele alınır.

## Bu planın verdiği kararlar

Sudenur'un ve danışmanının bakması gerekenler **(kontrol et)** ile işaretlidir.

**Veri**

1. **Kimler girer:** Yalnızca grubu `saglikli` ya da `hbb` olanlar grup karşılaştırmasına girer. `bilinmiyor` olanlar grup gerektirmeyen analizlerde (H4, MoCA) kalır. Her analiz kaç kişi ve kaç oturum kullandığını yazar.
2. **Örnek ve gerçek veri karışmaz:** ZIP okunurken ya yalnızca `is_demo=false` ya da (`--demo` ile) yalnızca `is_demo=true` satırlar alınır.
3. **Etiket:** Simüle ya da örnek veriden çıkan sayfanın üstünde ve **her grafiğin içinde** "Simüle veri" yazar. Her sayfada "Bu analiz tanı amaçlı değildir." yazar.
4. **Eksik değer:** Bir modelde gereken değeri eksik olan oturum o modelden çıkar, çıkan satır sayısı yazılır. Değer tahmin edilip doldurulmaz.
5. **En az kişi:** H1, H2 ve H3 için grup başına 10, H4 ve MoCA için toplam 10 kişi. Daha azsa analiz "Hesaplanmadı" der ve nedenini yazar; komut hata vermez.

**Analizler**

6. **H1, öğrenme (kontrol et):** `anlık doğru sayısı ~ oturum × grup + yaş + eğitim + uyku + yorgunluk + oturum saati + kaçırılan gün`; kişi başına rastgele sabit ve rastgele eğim; oturum 1–14. Kaçırılan gün (`gap_days − 1`) ana belge 19 madde 10'dan gelir. Asıl test oturum × grup etkileşimidir (iki yönlü, 0,05). ln(oturum) sürümü ve gecikmeli doğru sayısı (oturum 2–14; kapanışta uyku ve yorgunluk sorulmadığı için 15 girmez) ek analiz olarak verilir, asıl sonucu değiştirmez.
7. **H2, değişkenlik (kontrol et):** aynı model; sonuç ölçümleri oklu dikkat ve seçimli tepkinin SS'si ve değişim katsayısı (4 model). Asıl test dönemin ortasındaki **grup farkıdır**; etkileşim de yazılır. Dört p değeri Holm ile düzeltilir.
8. **p değerleri:** t dağılımı, serbestlik derecesi = modeldeki kişi sayısı − 2. Kütüphanenin kendi verdiği z değeri küçük gruplarda biraz fazla "anlamlı" çıkar; 400 etkisiz deneme çalışmasında yanlış pozitif oranı z ile %5,5, t ile %4,8 oldu.
9. **Modelin çözümü:** REML, en iyileme sırası Powell, sonra L-BFGS. Hesap için değişkenler ölçeklenir, sonuçlar özgün birimde (oturum başına doğru sayısı, ms) yazılır. Yakınsamazsa sonuç yerine "Model çözülemedi" yazar, p değeri gösterilmez.
10. **H3, sınıflandırma (kontrol et):** puan = anlık doğru sayısı. (a) oturum 1 puanı; (b) 14 oturum ortalaması; (c) ortalama + doğrusal eğim + oklu dikkat değişim katsayısının ortalaması. Üçünde de yaş ve eğitim bulunur. L2 cezalı lojistik regresyon (`C=1`), standartlaştırma her katmanın eğitim kümesinde yapılır. Birini dışarıda bırak, kişi düzeyindedir. AUC'nin %95 aralığı grup içinde 2000 yeniden örneklemeyle bulunur (tohum 5). Üç model de aynı kişilerle, yani hepsinin verisi tam olanlarla kurulur. Not olarak yazılır: bu yöntemde etki yokken AUC 0,5'in altına düşebilir (denemede ortalama 0,42–0,47).
11. **H4, güvenirlik:** hafta 1 ve hafta 2 ortalamaları için tutarlılık ICC'si, ICC(3,1), F dağılımıyla %95 aralık; `WEEKLY_METRICS`'teki 8 ölçümün her biri için, yanında hafta 2 − hafta 1 ortalama değişimi. Eğim güvenirliği: anlık doğru sayısının tek (1, 3 … 13) ve çift (2, 4 … 14) oturumlardan hesaplanan eğimlerinin korelasyonu, Spearman-Brown ile düzeltilmiş.
12. **Ölçüt geçerliği:** MoCA ile altı ölçümün Spearman korelasyonu: anlık ortalama, gecikmeli ortalama, anlık eğim, oklu dikkat değişim katsayısı, seçimli tepki değişim katsayısı, en uzun dizi. Holm ile düzeltilir.
13. **Cohen d:** H1–H3'teki kişi düzeyi ölçümler için, birleşik SS ile, yön `hbb − saglikli`.
14. **Telefon farkı:** Yavaş çekimde iki telefonun sabit farkı 15 ms kadar bulundu. Model bunu ayrıca düzeltmez (rastgele sabit kişi içi farkı karşılar); sınırlılık olarak sonuç sayfasında yazar.

**Simüle gruplar (kontrol et)**

15. **Bunlar varsayımdır, literatürden ya da hastadan gelen değer değildir.** Yalnızca kodu sınamak içindir; sonuç sayfasında ve belgede böyle yazar. Kişiler tohumla üretilir, aynı tohum aynı veriyi verir. Grup başına 26 kişi, yaş 60–80, eğitim 5–15 yıl, iki grupta aynı dağılım.

| Özellik | Sağlıklı (ort. ± SS) | HBB farkı |
|---|---|---|
| Oturum 1'de anlık doğru olasılığı | 0,36 ± 0,07 | yok |
| Oturum 14'e kadar artış | 0,45 ± 0,15 | −0,197 |
| Oklu dikkat tepki süresi | 660 ± 60 ms | +40 ms |
| Tepki süresinin kişi içi SS'si | 60 ± 15 ms | +25 ms |
| MoCA | 26 ± 2 | −4,5 |

Tablonun devamı: Gecikmeli hatırlama başlangıcı anlığın 0,7 katıdır, artışı aynıdır. Seçimli tepki 200 ms daha hızlı, SS'si 0,7 katıdır. MoCA'ya kişinin artışının kendi grup ortalamasından farkı × 8 puan eklenir; sonuç tam sayıya yuvarlanır, 0–30 arasında tutulur.

16. **Uyku ve yorgunluk etkisi:** o günün (uyku − yorgunluk) farkının her puanı doğru yanıt olasılığını 0,012 artırır, tepki süresini 6 ms kısaltır. Beklenen yorgunluk katsayısı: 8 nesne × 0,012 = oturum başına −0,096 doğru.
17. **Eksik oturumlar:** kişilerin %10'u oturum 6–13 arasında bırakır; herkes 0–3 kez birer gün kaçırır.
18. **d = 0,8 nasıl tanımlı:** raporun da kullandığı ölçülen doğrusal eğimin (`Slopes.immediate_linear`) iki grup arasındaki Cohen d'sidir. −0,197 değeri küçük bir denemede bunu verdi. Görev 2'de grup başına 5000 kişiyle yeniden ölçülür; d 0,78–0,82 dışındaysa yalnızca bu sayı, **güç hesabından önce**, bir kez ayarlanır ve sonra değişmez.
19. **Etkisiz simülasyon:** iki grup aynı dağılımdan üretilir; bütün HBB farkları 0'dır.

**Çıktı ve doğrulama**

20. **Komutlar** (`server/` içinde):
    - `python -m analysis.run zip DOSYA.zip --out KLASOR [--demo]`
    - `python -m analysis.run sim --out KLASOR [--seed 1] [--per-group 26] [--no-effect]`
    - `python -m analysis.verify --studies 1000 --jobs 4 --out DOSYA.md`
21. **Klasörün içi:** `sonuclar.html` (tek dosya, grafikler gömülü), `tablolar/*.csv`, `grafikler/*.png` (300 dpi, Word'e konabilir). Klasör doluysa üstüne yazılmaz, hata verilir.
22. **Grafikler:** (1) iki grubun oturuma göre ortalama anlık doğru sayısı ve %95 aralığı, (2) kişilerin oklu dikkat değişim katsayısı, gruplara göre noktalar ve ortanca, (3) üç modelin ROC eğrisi, (4) hafta 1 – hafta 2 anlık doğru sayısı. Renkler panelin denetlenmiş iki rengi; üçüncü ROC eğrisi koyu gri `#44403c`. Seriler renk dışında çizgi ya da işaretle de ayrılır.
23. **Geçme ölçütü (önceden belirlenmiştir, sonuca göre değişmez):** 1000 etkili çalışmada H1 gücü en az %80; 1000 etkisiz çalışmada yanlış pozitif oranı %3,5–%6,5. Bu plan yazılırken yapılan 400'er çalışmalık denemede güç %87,5, yanlış pozitif %4,8 çıktı; asıl sonuç bitmiş kodla yeniden hesaplanır. Tutmazsa sonuç olduğu gibi yazılır ve Sudenur'a söylenir.
24. **Sonuç notu:** `docs/validation/analysis-simulation.md`. Simüle sonuç sayfası ve grafikler repoya girmez, Sudenur'a dosya olarak verilir.

## Genel kısıtlar

- Sonuçlarda "tanı koyar", "risk yüksek", "normal/anormal" ya da simüle verinin gerçek kişilere ait olduğu izlenimi bulunmaz.
- Sunucu imajına yeni bağımlılık girmez; `app` hiçbir zaman `pandas`, `scipy`, `statsmodels` ya da `sklearn` yüklemez.
- `create-demo` verisi ve dışa aktarımın sütunları değişmez.
- Metinler Türkçe, sayılar ondalık virgülle; CSV'lerde ondalık nokta. Boş değer "—"; sayfada "nan", "None", "inf" görünmez. p < 0,001 böyle yazılır.
- Repo herkese açıktır: dışa aktarım, gerçek katılımcı kodu, e-posta ve sunucu adresi girmez.
- Sunucu testleri paralel ve birkaç on saniye içinde bitmeyi sürdürür; 1000 çalışmalık doğrulama testlere girmez, bir kez elle çalıştırılır.

## İnceleme odağı

1. Canlı sunucudan alınan bugünkü ZIP (üç örnek katılımcı, grupları `bilinmiyor`): komut çökmez, hangi analizin neden yapılmadığını yazar. → Görev 5
2. Yaşı, MoCA'sı ya da uyku yanıtı boş olan kişiler: ilgili analizden çıkar ve sayısı yazılır, sessizce kaybolmaz. → Görev 3 ve 4
3. Yanlış ya da bozuk dosya (ZIP değil, dosyası eksik ZIP): Türkçe, anlaşılır hata ve çıkış kodu 2. → Görev 1 ve 5
4. Sonucu hiç değişmeyen ölçüm (herkes 8/8): sahte bir p değeri yerine "Model çözülemedi" ya da "—". → Görev 3 ve 4
5. İçinde dosya olan çıktı klasörü: eski sonuçlar silinmez. → Görev 5

---

### Görev 1: Ortak tablolar, `Dataset` ve ZIP okuma

**Dosyalar:**
- Oluştur: `server/analysis/tables.py`, `server/analysis/dataset.py`, `server/tests/test_dataset.py`
- Değiştir: `server/app/services/export.py`, `server/pyproject.toml`

**Arayüzler:**
- Üretir (`tables.py`, pandas'sız; sunucu da kullanır): `SESSION_METRIC_COLUMNS`, `PARTICIPANT_METRIC_COLUMNS: tuple[str, ...]` (kod, uyum ve oturum sayısı sütunları hariç); `session_metric_values(m: SessionMetrics) -> tuple`; `participant_metric_values(m: ParticipantMetrics) -> tuple`
- Üretir (`dataset.py`):
  - `Dataset(participants: DataFrame, sessions: DataFrame, simulated: bool)` (frozen). `participants`: `participant_code, group, age, education_years, moca_total` + `PARTICIPANT_METRIC_COLUMNS`. `sessions` (oturum 1–15): `participant_code, session_index, gap_days, sleep, fatigue, start_hour` + `SESSION_METRIC_COLUMNS`. İkisi de koda (ve oturuma) göre sıralı, sayılar `float`, eksikler `NaN`.
  - `class DatasetError(ValueError)`
  - `read_export(path: Path, *, demo: bool = False) -> Dataset`
- `start_hour`: `started_at_utc` + `tz_offset_minutes`, ondalık saat (10:30 → 10.5).
- `pyproject`: `analysis = ["pandas>=2.2", "scipy>=1.13", "statsmodels>=0.14.4", "scikit-learn>=1.5"]`; `dev` listesine `"hatirla-server[analysis]"`.

- [ ] **Adım 1: Testleri yaz**
  - `test_export_columns_unchanged`: `COLUMNS["session_metrics.csv"]` ve `COLUMNS["participant_metrics.csv"]` bugünkü sütunların tam listesine eşittir (liste testte açık yazılır).
  - `test_read_export`: `add_demo` ile üç profil, `build_export(include_demo=True)` → `read_export(demo=True)`: 3 katılımcı, 45 oturum satırı, `simulated is True`; "Düzenli öğrenen" kişisinin `immediate_slope_linear` değeri `participant_metrics(to_session_rows(p)).slopes.immediate_linear`'a eşit; `start_hour` telefonun yerel saatidir.
  - `test_demo_and_real_never_mix`: bir örnek, bir gerçek katılımcı (K7M4QX); `demo=False` yalnızca K7M4QX'i ve `simulated False` verir, `demo=True` yalnızca örneği.
  - `test_missing_values_are_nan`: yaşı ve uykusu boş kişi → `NaN`, satır durur.
  - `test_bad_file`: metin dosyası, boş ZIP ve `sessions.csv`'si olmayan ZIP → `DatasetError`; iletide dosyanın adı ve "dışa aktarım" geçer.
  - `test_app_does_not_import_stats`: ayrı bir Python sürecinde `import app.main, app.cli` sonrası `sys.modules` içinde `pandas`, `scipy`, `statsmodels`, `sklearn` yoktur.
- [ ] **Adım 2: Çalıştır** — `pytest tests/test_dataset.py` → `ModuleNotFoundError: analysis.dataset`
- [ ] **Adım 3: Uygula** — `export.py`'deki `_session_metrics` ve `_participant_metrics` düzleştirmesini `tables.py`'ye taşı, `export.py` oradan alsın.
- [ ] **Adım 4: Çalıştır** — bütün sunucu testleri geçer.
- [ ] **Adım 5: Commit** — `Analiz: disa aktarimi okuma`

### Görev 2: İki gruplu simülasyon

**Dosyalar:**
- Oluştur: `server/analysis/cohort.py`, `server/tests/test_cohort.py`
- Değiştir: `server/analysis/simulate.py`, `server/app/services/demo.py` (`DAILY_TIME` yerine `time(profile.start_hour, 0)`)

**Arayüzler:**
- `Profile`'a yeni alanlar, hepsi bugünkü davranışı veren varsayılanla: `last_session: int = 15`; `states: Mapping[int, tuple[int, int]] = {}` (oturum → uyku, yorgunluk; varsa rastgele çekilmez); `state_p: float = 0.0`; `state_rt_ms: float = 0.0`. Etki = (uyku − yorgunluk) puanı; anlık ve gecikmeli olasılığa `+ state_p × puan` (0–1'e kırpılır), iki tepki süresi ortalamasına `− state_rt_ms × puan`.
- `simulate_sessions(..., last_date)`: `last_date`, `last_session`'ın günüdür; sonrası üretilmez.
- `cohort.py`:
  - `GroupEffect(gain, rt_mean_ms, rt_sd_ms, moca)` (frozen); `EFFECT = GroupEffect(-0.197, 40, 25, -4.5)`; `NO_EFFECT = GroupEffect(0, 0, 0, 0)`
  - `Person(code, group, moca_total, profile)` (frozen); kodlar `SIM001`…
  - `make_cohort(seed: int, effect: GroupEffect = EFFECT, *, per_group: int = 26) -> list[Person]`
  - `cohort_dataset(people: Iterable[Person], stimuli: dict[int, dict]) -> Dataset` (`simulated=True`; son gün sabit 2027-01-15)

- [ ] **Adım 1: Testleri yaz**
  - `test_demo_profiles_unchanged`: değişiklikten **önce** üç demo profilinin `simulate_sessions(..., last_date=date(2027, 1, 1))` çıktısının JSON'undan alınan SHA-256 değerleri testte sabittir ve değişmez.
  - `test_same_seed_same_cohort`, `test_group_sizes` (26 + 26, kodlar benzersiz).
  - `test_dropout_and_gaps`: `per_group=100` kohortta oturum 15'e gelmeyenlerin oranı %5–%16; bırakanların son oturumu 6–13; kaçırılan gün sayısı kişi başına 0–3.
  - `test_state_effect`: aynı tohumla bütün günler (5, 1) ve (1, 5) olan iki profilde ilkinin toplam anlık doğrusu daha çok, oklu dikkat ortalaması daha kısadır.
  - `test_measured_effect_size`: `per_group=400`, uyaranlarda yalnızca nesne–konum görevi (hız için); ölçülen eğimde d −1,0 ile −0,6 arası (standart hata 0,07). `NO_EFFECT` ile |d| < 0,25.
  - `test_cohort_equals_export` (veritabanıyla): `per_group=2` kohort `create_demo_participant` ile yazılır, dışa aktarılır, `read_export(demo=True)` ile okunur; kodlar eşlendikten sonra iki tablo `assert_frame_equal(rtol=1e-9)` ile `cohort_dataset`'e eşittir.
- [ ] **Adım 2: Çalıştır** — yeni testler `ModuleNotFoundError` ile düşer; `test_demo_profiles_unchanged` geçer.
- [ ] **Adım 3: Uygula** (karar 15–19), sonra karar 18'deki ölçümü bir kez yap (yalnızca nesne–konum görevi, 4 süreç, yaklaşık yarım dakika) ve gerekirse `EFFECT.gain`'i ayarla.
- [ ] **Adım 4: Çalıştır** — bütün sunucu testleri geçer.
- [ ] **Adım 5: Commit** — `Analiz: iki gruplu simulasyon`

### Görev 3: H1 ve H2 modelleri

**Dosyalar:** Oluştur: `server/analysis/stats.py`, `server/tests/test_stats_models.py`

**Arayüzler:**
- `class NotEnoughData(ValueError)` — iletisi kullanıcıya gösterilen Türkçe cümledir.
- `Estimate(value, low, high, p)` (frozen, `float`); `MixedResult(outcome: str, time: Literal["linear", "log"], n_people: int, n_sessions: int, n_dropped: int, interaction: Estimate | None, group: Estimate | None, covariates: dict[str, Estimate], converged: bool)`
- `fit_mixed(sessions: DataFrame, outcome: str, *, time="linear") -> MixedResult`; `sessions`, `model_table(ds: Dataset) -> DataFrame` çıktısıdır (oturum 1–14, iki grup, ortak değişkenler eklenmiş)
- `holm(ps: Sequence[float | None]) -> list[float | None]`; `cohen_d(a, b) -> float | None` (yön `b − a`)
- `h1(ds) -> list[MixedResult]` (sıra: anlık doğrusal, anlık log, gecikmeli doğrusal); `h2(ds) -> list[tuple[MixedResult, float | None]]` (Holm p'si ile)

- [ ] **Adım 1: Testleri yaz**
  - `test_holm`: `[0.01, 0.04, 0.03, 0.005]` → `[0.03, 0.06, 0.06, 0.02]`; `None` yerinde kalır ve sayılmaz.
  - `test_cohen_d`: `[1, 2, 3]`, `[3, 4, 5]` → 2.0; iki grup da sabitse `None`.
  - `test_interaction_matches_ols_slopes`: dengeli, eksiksiz ve ortak değişkenleri sabit veride etkileşim, kişilerin en küçük kareler eğimlerinin grup ortalamaları farkına eşittir (1e-6).
  - `test_h1_finds_simulated_effect`: `make_cohort(1, per_group=60)` (26 kişiyle her beş çalışmadan biri farkı kaçırabilir; test şansa kalmasın) → etkileşim −0,22 ile −0,01 arası, p < 0,05.
  - `test_h2_group_difference`: aynı kohortta oklu dikkat SS'sinde grup farkı > 0 ve Holm p < 0,05.
  - `test_missing_rows_are_counted`: bir kişinin yaşı, başka iki oturumun uykusu `NaN` → `n_dropped` tam o satırların sayısı, kişi sayısı bir eksik.
  - `test_too_few_people`: grup başına 9 → `NotEnoughData`, iletide "en az 10".
  - `test_constant_outcome`: herkes 8/8 → `converged False`, `interaction is None`; uyarı ya da istisna yok.
- [ ] **Adım 2: Çalıştır** — `ModuleNotFoundError: analysis.stats`
- [ ] **Adım 3: Uygula** — `statsmodels` `MixedLM.from_formula`, `re_formula="~oturum"`, `fit(reml=True, method=["powell", "lbfgs"])` (karar 6–9). Ölçülen denemede tek model 0,2 sn sürdü.
- [ ] **Adım 4: Çalıştır** — bütün sunucu testleri geçer, test çıktısında uyarı yoktur.
- [ ] **Adım 5: Commit** — `Analiz: ogrenme ve degiskenlik modelleri`

### Görev 4: H3, H4 ve ölçüt geçerliği

**Dosyalar:** Değiştir: `server/analysis/stats.py`; oluştur: `server/tests/test_stats_reliability.py`

**Arayüzler:**
- `person_table(ds: Dataset) -> DataFrame` (kod indeksli, kişi başına bir satır: grup, yaş, eğitim, MoCA, `immediate_s1`, `immediate_mean`, `delayed_mean`, `immediate_slope`, `flanker_cv_mean`, `choice_cv_mean`, `span_mean`)
- `loo_predictions(x: ndarray, y: ndarray) -> ndarray`; `auc_with_ci(y, scores, *, n_boot=2000, seed=5) -> tuple[float, float, float]`
- `AucResult(name, features, n_people, n_dropped, auc, low, high, y, scores)`; `h3(ds) -> list[AucResult]`
- `icc_consistency(table: ndarray) -> tuple[float, float, float] | None`; `spearman_brown(r) -> float`
- `IccResult(metric, n_people, icc, low, high, mean_change)`; `SlopeReliability(n_people, r, corrected)`; `h4(ds) -> tuple[list[IccResult], SlopeReliability]`
- `Correlation(metric, n_people, rho, p, p_holm)`; `validity(ds) -> list[Correlation]`; `effect_sizes(ds) -> dict[str, float | None]`

- [ ] **Adım 1: Testleri yaz**
  - `test_icc_known_value`: Shrout ve Fleiss (1979) tablosu (6 kişi × 4 puanlayıcı) → ICC(3,1) = 0,71 (±0,005); sabit tabloda `None`.
  - `test_spearman_brown`: 0,5 → 2/3.
  - `test_auc_ci`: kusursuz ayrımda (1, 1, 1); aynı tohum aynı aralık; alt ≤ AUC ≤ üst.
  - `test_no_leakage`: kişi *i*'nin etiketi ters çevrilince *i*'nin tahmini **değişmez**, en az bir başkasınınki değişir; `person_table` indeksinde yinelenen kod yoktur.
  - `test_h3_simulated`: aynı 60 + 60 kişilik kohort → üç model, aynı `n_people`; (c)'nin AUC'si 0,65'ten büyük.
  - `test_h4_simulated`: 8 ölçüm; `WEEKLY_METRICS` sırasıyla; `flanker_mean_ms` ICC'si 0,8'den büyük; anlık doğru sayısında `mean_change` > 0.
  - `test_validity`: MoCA'sı boş iki kişi çıkarılır ve `n_people` iki azalır; `p_holm >= p`.
  - `test_works_without_groups`: grupları `bilinmiyor` olan 52 kişi → `h4` ve `validity` çalışır, `h3` `NotEnoughData` verir.
- [ ] **Adım 2: Çalıştır** — `ImportError`
- [ ] **Adım 3: Uygula** (karar 10–13).
- [ ] **Adım 4: Çalıştır** — bütün sunucu testleri geçer.
- [ ] **Adım 5: Commit** — `Analiz: siniflandirma, guvenirlik ve MoCA`

### Görev 5: Komut, tablolar ve grafikler

**Dosyalar:** Oluştur: `server/analysis/run.py`, `server/analysis/figures.py`, `server/analysis/sonuclar.html` (Jinja2 şablonu; `pyproject`'te `package-data`), `server/tests/test_run.py`

**Arayüzler:**
- `figures.py`: `learning_figure(ds)`, `variability_figure(ds)`, `roc_figure(results: list[AucResult])`, `weeks_figure(ds)` → `Figure`; `save(fig, path: Path, *, simulated: bool)`
- `run.py`: `analyse(ds: Dataset, out: Path) -> None`; `main(argv: list[str] | None = None) -> int`

Sayfanın sırası: başlık, "Simüle veri" etiketi (ve kohortsa karar 15'in ilk cümlesi), uyarı, veri özeti (kişi, oturum, bırakan), H1, H2, H3, H4, MoCA, Cohen d, sınırlılıklar (karar 10'un notu, karar 14, nesne–konum baştan yapıldıysa gecikmeli puanın yüksek çıkabileceği). Her bölüm: ne sorulduğu tek cümleyle, tablo, varsa grafik. Bulgu cümlesi yorum içermez: "Oturum × grup etkileşimi: −0,11 doğru/oturum (%95 GA −0,18; −0,04), p = 0,003."

- [ ] **Adım 1: Testleri yaz**
  - `test_sim_run`: `main(["sim", "--out", ...])` → 0; `sonuclar.html`, 4 PNG ve boş olmayan CSV'ler var; sayfada "Simüle veri", "tanı amaçlı değildir" ve bütün bölümler var; "nan", "None", "inf" yok; `src="http` yok.
  - `test_demo_zip_run`: üç örnek katılımcının ZIP'i, `--demo` → 0; H1, H2, H3, H4 ve MoCA için "Hesaplanmadı" ve neden yazar.
  - `test_real_zip_is_not_labelled`: `is_demo=false` kişi → sayfada "Simüle veri" yok, uyarı var.
  - `test_zip_without_people`: `--demo`'suz, yalnızca örnekli ZIP → 2; iletide `--demo` önerilir.
  - `test_refuses_non_empty_folder`: → 2, içindeki dosya olduğu gibi durur.
  - `test_bad_zip_exit_code`: → 2, `Traceback` yok.
- [ ] **Adım 2: Çalıştır** — `ModuleNotFoundError: analysis.run`
- [ ] **Adım 3: Uygula** (karar 3, 20–22).
- [ ] **Adım 4: Çalıştır** — bütün sunucu testleri geçer; `sim` çıktısı tarayıcıda açılıp ekran görüntüsüyle, dört PNG tek tek gözle kontrol edilir.
- [ ] **Adım 5: Commit** — `Analiz: sonuc sayfasi, tablolar ve grafikler`

### Görev 6: Doğrulama (T4) ve belgeler

**Dosyalar:** Oluştur: `server/analysis/verify.py`, `server/tests/test_verify.py`, `docs/validation/analysis-simulation.md`; değiştir: `README.md`, `server/README.md`, ana tasarım belgesi (Bölüm 20'ye "Adım 5 güncellemesi" notu)

**Arayüzler:**
- `StudyResult(converged: bool, p_interaction: float | None, p_group_cv: float | None, fatigue: float | None)`; `one_study(seed: int, effect: GroupEffect) -> StudyResult`
- `Summary(studies, power, false_positive, power_ci, false_positive_ci, cv_power, cv_false_positive, fatigue_mean, not_converged)`; `summarise(effect: list[StudyResult], null: list[StudyResult]) -> Summary`; aralıklar Wilson
- `passed(s: Summary) -> bool` (karar 23)
- Etkili çalışmaların tohumu 1…N, etkisizlerin 100001…; yakınsamayan çalışma "bulunamadı" sayılır ve sayısı yazılır.

- [ ] **Adım 1: Testleri yaz**
  - `test_summarise`: elle yazılmış 10 sonuç → güç, oran ve yakınsamayan sayısı elle hesaplananla aynı.
  - `test_passed_limits`: güç 0,80 geçer, 0,799 kalır; yanlış pozitif 0,035 ve 0,065 geçer, 0,034 ve 0,066 kalır.
  - `test_verify_command`: `--studies 4 --jobs 2` → dosya yazılır, içinde "Simüle veri" ve iki oran bulunur; ölçüt tutmasa da çıkış kodu 0'dır, dosyada "Ölçüt tutmadı" yazar.
- [ ] **Adım 2: Çalıştır** — `ModuleNotFoundError: analysis.verify`
- [ ] **Adım 3: Uygula** — `multiprocessing.Pool(jobs)`, her süreçte tek iş parçacıklı BLAS.
- [ ] **Adım 4: Doğrulamayı çalıştır** — `python -m analysis.verify --studies 1000 --jobs 4 --out …` (arka planda; denemeye göre yaklaşık 15 dakika). Sonuç ne çıkarsa çıksın `docs/validation/analysis-simulation.md`'ye yazılır: varsayım tablosu, ölçüt, güç, yanlış pozitif oranı, yorgunluk katsayısının ortalaması (beklenen −0,096), değişkenlik farkı, yakınsamayan sayısı, tekrar komutu, sınırlılıklar.
- [ ] **Adım 5: Belgeler** — `server/README.md`: kurulum (`pip install -e '.[analysis]'`) ve üç komut. Kök `README.md`: Adım 5 satırı "Devam ediyor". Tasarım belgesi notu: kararlar 6 (kaçırılan gün), 8, 18 ve istatistik kitaplıklarının imaja girmediği.
- [ ] **Adım 6: Çalıştır** — bütün sunucu testleri geçer; GitHub'da `test` ve `docker` işleri yeşildir.
- [ ] **Adım 7: Commit** — `Analiz: simulasyonla dogrulama ve belgeler`

## Bitince

- Bütün dal için tek bir yeni inceleyici, düzeltme turu, sonra Sudenur'un onayıyla ana dala birleştirme.
- Ana dala birleşince imaj yeniden üretilir ama sunucuda davranış değişmez; Sudenur'un sunucuda bir şey yapması gerekmez.
- Sudenur'a simüle sonuç sayfası ve dört grafik dosya olarak verilir.
