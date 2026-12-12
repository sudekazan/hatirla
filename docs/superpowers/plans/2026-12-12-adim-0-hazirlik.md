# Adım 0: Hazırlık — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Yeni `sudekazan/hatirla` reposunu "Hatırla" araştırma sürümüne hazırlamak (`.gitignore`, README, lisans, tasarım belgesi ve planlar) ve öneri metnini tasarım belgesine göre "değişiklikleri izle" açık bir Word dosyası olarak revize etmek.

**Mimari:** Bu adımda ürün kodu yazılmaz. Proje boş, yeni bir repoda başlar. Eski repo (`demans_on_teshis`) Sudenur tarafından arşivlenir, oradan hiçbir kod taşınmaz. Öneri metni repoya **girmez**: kişisel bir akademik belge olduğu ve repo herkese açık olduğu için Word çıktısı yalnızca Sudenur'a gönderilir.

**Teknoloji:** git, Markdown, Python 3 (docx XML düzenleme), docx becerisinin `merge_runs.py`, `validate.py` ve `soffice.py` betikleri.

**Tasarım belgesi:** `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (Bölüm 17, 18, 19)

**Not:** Bu plan ilk olarak eski repoda yazıldı. Sudenur yeni bir repo açmaya karar verince Görev 1 ve Görev 4 yeni repoya göre yeniden yazıldı.

## Genel kısıtlar

- Repo **herkese açık**: IP adresi, e-posta, parola, anahtar, `.env`, veri dışa aktarımı ve kod–kimlik listesi repoya girmez.
- Klasör, dosya ve paket adlarında Türkçe karakter kullanılmaz (`hatirla`). Belge içeriği Türkçedir.
- Uygulamanın adı **Hatırla**, paket kimliği `com.sudekazan.hatirla`, panel adresi `https://hatirla.sudenurkazan.com.tr`.
- Repo: `sudekazan/hatirla` (herkese açık). Bu adımın commit'leri, Sudenur'un izniyle doğrudan `main` dalına gönderilir.
- Her commit mesajı şu iki satırla biter:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
  `Claude-Session: https://claude.ai/code/session_013HrZWMEvJHU1J2XYVqEdtb`
- Word'deki izlenen değişikliklerin yazarı: `Claude`. Tarih: `2026-12-12T00:00:00Z`.

## İnceleme odağı

1. **Flutter kodunun hâlâ görmezden gelinmesi:** `mobile/lib/` altındaki bir dosya git tarafından görülmeli. Bunu Görev 1'deki `check-ignore` testi doğrular.
2. **Herkese açık repoya kişisel bilgi sızması:** IP, e-posta, öğrenci numarası gibi bilgiler. Bunu Görev 2'deki tarama komutu doğrular.
3. **Word'de izlenmeden yapılmış değişiklik:** Görünümde fark edilmez ama Sudenur'un kabul/ret kontrolünü bozar. Bunu Görev 3'te `validate.py --author Claude` doğrular.
4. **Word'ün dosyayı açmayı reddetmesi ya da tablo ve listelerin bozulması:** Bunu Görev 3'teki doğrulama ve sayfa görüntüleriyle görsel kontrol yakalar.
5. **Eski çalışmanın kaybolması:** Eski Flutter kodu yalnızca Sudenur'un bilgisayarında. Eski klasör silinmeden önce yedeklenmeli. Bu, Görev 4'teki teslim mesajında ilk madde olarak yazılır.

---

### Görev 1: `.gitignore` ve repo iskeleti

**Dosyalar:**
- Oluşturulacak: `.gitignore`
- Taşınacak (eski repodan, güncellenmiş hâliyle): `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md`, `docs/superpowers/plans/2026-12-12-adim-0-hazirlik.md`

**Arayüzler:**
- Üretir: Flutter (`mobile/`) ve Python (`server/`) kodunun görülmesini, gizli ve kişisel dosyaların ise görmezden gelinmesini sağlayan `.gitignore`. Sonraki adımlar bu dosyaya yalnızca ekleme yapar.

- [ ] **Adım 1: Kontrol betiğini yaz ve çalıştır (başarısız olmalı)**

Betik scratchpad'de durur, repoya girmez:
```bash
must_track="mobile/lib/main.dart server/app/main.py server/analysis/metrics.py mobile/assets/stimuli/v1/s01.json deploy/.env.example"
must_ignore="deploy/.env server/.env exports/a.csv backups/x.age mobile/android/key.properties kod_kimlik_listesi.xlsx mobile/build/x server/.venv/x mobile/.dart_tool/x server/app/__pycache__/x.pyc"
for f in $must_track; do git check-ignore -q "$f" && echo "YANLIS gizleniyor: $f"; done
for f in $must_ignore; do git check-ignore -q "$f" || echo "EKSIK: $f"; done
echo bitti
```
Beklenen (şu an, `.gitignore` yokken): `EKSIK:` satırları ve `bitti`.

- [ ] **Adım 2: `.gitignore` yaz**

Bölümler:
- İşletim sistemi ve editör (`.DS_Store`, `.idea/`, `.vscode/`)
- Flutter/Dart (`.dart_tool/`, `build/`, `.flutter-plugins*`, `*.iml`, `**/ios/Pods/`, `**/android/.gradle/`, `**/ios/Flutter/ephemeral/`)
- Python (`__pycache__/`, `*.py[cod]`, `.venv/`, `venv/`, `.pytest_cache/`, `.coverage`, `htmlcov/`)
- "Hatırla: gizli ve kişisel veri": `.env*` (`!.env.example` hariç), `exports/`, `backups/`, `*.age`, `*.dump`, `*.sql.gz`, `*.key`, `*.pem`, `*.p12`, `*.jks`, `*.keystore`, `**/android/key.properties`, `*.mobileprovision`, `kod_kimlik*`

Genel `lib/` kuralı **yazılmaz**.

- [ ] **Adım 3: Kontrol betiğini tekrar çalıştır**

Beklenen: Yalnızca `bitti` satırı.

- [ ] **Adım 4: Tasarım belgesi ve planı yerleştir**

İki dosya `docs/superpowers/` altına kopyalanır. Tasarım belgesinin Bölüm 17'si ve Bölüm 18'deki "0. Hazırlık" satırı yeni repoya göre güncellenir.

Kontrol: Tasarım belgesinde eski etiket ve klasör adı geçmemeli (`grep -cE "eski[-_]prototip" docs/superpowers/specs/*.md` çıktısı `0`).

### Görev 2: README ve lisans

**Dosyalar:**
- Oluşturulacak: `README.md`, `LICENSE`

**Arayüzler:**
- Kullanır: tasarım belgesi yolu (Görev 1).

- [ ] **Adım 1: `LICENSE` dosyasını yaz**

Standart MIT metni. Telif satırı: `Copyright (c) 2026 Sudenur Kazan`.

- [ ] **Adım 2: `README.md` dosyasını yaz (Türkçe)**

Bölümler sırasıyla şöyle:
1. **Başlık:** "Hatırla — Dijital Kısa Testlerle Bilişsel Bozulma Taraması (araştırma sürümü)"
2. **Uyarı kutusu:** "Hatırla bir tanı aracı değildir. Ölçümler henüz klinik olarak doğrulanmamıştır."
3. **Ne yapar:**
   - 60 yaş ve üzeri, tanı almamış kişiler.
   - 14 gün boyunca, günde yaklaşık 5 dakika.
   - Okuma gerektirmeyen 4 görev: nesne–konum eşleştirme, oklu dikkat, seçimli tepki süresi, uzamsal bellek dizisi.
   - Ölçülenler: öğrenme eğrisi ve tepki süresi değişkenliği.
   - Doktor/araştırmacı web paneli ve PDF rapor. Katılımcı sonuç görmez.
4. **Proje aşamaları:**
   - Aşama 1: bitirme projesi, Mayıs 2027.
   - Aşama 2: bitirme sonrasında klinik doğrulama çalışması.
5. **Durum ve yol haritası:** Tasarım belgesindeki Bölüm 18 tablosunun kısa hali. Her adımın durumu (Adım 0: tamamlandı, diğerleri: planlandı). Tasarım belgesine bağlantı.
6. **Mimari:** Flutter, Python (FastAPI), PostgreSQL, kendi sunucumuz (Türkiye). Planlanan klasör yapısı (`mobile/`, `server/`, `deploy/`, `docs/`).
7. **Gizlilik ilkeleri:**
   - Ad, kimlik numarası, fotoğraf toplanmaz. Katılımcıya kod verilir.
   - Veriler Türkiye'de saklanır.
   - Üçüncü taraf yapay zekâ ya da analitik servis kullanılmaz.
8. **Eski prototip:** Arşivlenmiş `sudekazan/demans_on_teshis` reposuna bağlantı ve bir cümlelik açıklama (okuma ve rakam gerektiren görevler ile üçüncü taraf yapay zekâ kullandığı için bırakıldı).
9. **Lisans:** MIT.

Kurulum komutları **yazılmaz**, çünkü henüz kod yok. Kurulum Adım 1–2'de eklenecek.

- [ ] **Adım 3: Yasaklı içerik ve kişisel bilgi taraması**

Çalıştır:
```bash
grep -nE "Gemini|Stroop|Digit Span|Sayı Dizisi|%85|XGBoost|Isolation" README.md
grep -rnE "([0-9]{1,3}\.){3}[0-9]{1,3}|@gmail|[0-9]{9,}" --include=*.md . | grep -v "docs/superpowers/plans"
```
Beklenen: İki komut da hiçbir çıktı vermez.

- [ ] **Adım 4: Tek commit ve gönderim**

Görev 1 ve Görev 2'nin dosyaları yeni reponun ilk commit'idir:
```bash
git add .gitignore README.md LICENSE docs && git commit -m "Hatirla: depo iskeleti, tasarim belgesi ve Adim 0 plani"
git push -u origin main
```
Ardından oturuma `register_repo_root` ile repo kaydedilir.

---

### Görev 3: Öneri metninin "değişiklikleri izle" açık revizyonu

**Dosyalar** (hepsi scratchpad'de, repoya girmez):
- Girdi: `oneri_orijinal.docx`
- Çalışma klasörü: `docx_work/`
- Yardımcı betik: `track.py`
- Çıktı: `Bitirme_Projesi_Onerisi_Sudenur_Kazan_revize.docx` ve okumayı kolaylaştırmak için değişiklikleri kabul edilmiş PDF `..._revize_onizleme.pdf`

**Arayüzler:** `track.py`, `word/document.xml` üzerinde şu işlemleri yapar. Her işlem orijinal run biçimini (`w:rPr`) korur ve her `w:ins`/`w:del` öğesine benzersiz `w:id`, `w:author="Claude"` ve `w:date` ekler.
- `replace(anchor: str, old: str, new: str)`: `anchor` metnini içeren tek paragraf ya da hücrede `old` → `w:del`, `new` → `w:ins`.
- `insert_after(anchor: str, after: str, new: str)`: `after` metninden hemen sonra `w:ins` ekler.
- `insert_paragraph_after(anchor: str, new: str)`: `anchor` paragrafının biçimini kopyalayan yeni bir paragraf ekler. Paragraf işareti de eklenmiş olarak (`w:rPr/w:ins`) işaretlenir.
- `insert_row_after(table_anchor: str, row_anchor: str, cells: list[str])`: Satır `w:trPr/w:ins` ile işaretlenir, hücre metinleri `w:ins` içindedir.

`anchor` birden fazla yerde ya da hiç bulunmazsa betik hata verip durur. Hiçbir şeyi sessizce atlamaz.

- [ ] **Adım 1: Aç ve run'ları birleştir**

```bash
python3 -I -c "import sys,zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" oneri_orijinal.docx docx_work
python3 $DOCX/scripts/merge_runs.py docx_work/
```
Burada `$DOCX` = docx becerisinin klasörü.

- [ ] **Adım 2: `track.py` için başarısız olan küçük bir test yaz ve çalıştır**

Test, 3 paragraflık bir örnek XML üzerinde şunları kontrol eder:
- `replace` çağrısından sonra eski metin `w:delText` içinde, yeni metin `w:ins/w:r/w:t` içindedir.
- Paragrafın kabul edilmiş metni beklenen metindir.
- Belirsiz bir `anchor` `ValueError` fırlatır.

Beklenen (şimdilik): FAIL.

- [ ] **Adım 3: `track.py` dosyasını yaz, testi geçir**

- [ ] **Adım 4: Değişiklikleri uygula**

Değişiklikler aşağıdaki tabloya göre yapılır. Paragraf numaraları orijinal belgedeki sırayı gösterir (P = paragraf, T = tablo). Metinler Türkçe, akademik ve önerinin üslubunda yazılır. Değişmeyen cümlelere dokunulmaz. Kırmızı köşeli parantezli yer tutucular (`[Fakülte adı]` vb.) Sudenur'a aittir ve **değiştirilmez**.

| # (tasarım §19) | Yer | Yapılacak |
|---|---|---|
| 1 Kapsam | T011 "Proje süresi" | "12 ay" → "Aşama 1 (bitirme projesi): Aralık 2026 – Mayıs 2027; Aşama 2 (doğrulama çalışması): bitirme sonrasında 9 ay" |
| 1 | P016 sonu, P017 | Özete iki aşama eklenir. Uygulamanın adı (Hatırla) ve doktor paneli anılır. Başarı ölçütü cümlesi ikiye ayrılır: Aşama 1 ölçütleri (tasarım §16) ve Aşama 2'nin hipotez hedefleri |
| 1 | P035 Amaç | Sonuna iki aşamayı açıklayan bir cümle eklenir |
| 1 | P037 Hedef 1 | "ilk 3 ay içinde" → "bitirme projesi kapsamında Mayıs 2027'ye kadar (Aşama 1)". Eklenenler: doktor/araştırmacı web paneli ve PDF rapor (tanı amaçlı değil), analiz kodu, teknik doğrulama (yavaş çekim zamanlama testi, internetsiz veri kaybı testi). "10 kişiyle ön deneme … SUS ≥ 68" cümlesi Aşama 2'ye taşınır |
| 1 | P038–P042 | Her hedefin başına "(Aşama 2)" eklenir |
| 1 | P044 | Sona eklenir: "Bu bölümde anlatılan çalışma Aşama 2'de yürütülecektir; Aşama 1'de uygulama bu protokolü yürütecek şekilde geliştirilip teknik olarak doğrulanacaktır." |
| 1 | P050 | "Mevcut prototip, araştırmada kullanılacak sürüme dönüştürülecektir." → "Uygulamanın araştırma sürümü (Hatırla) Aşama 1'de baştan geliştirilecektir." |
| 1 | P075 | İP1'in Aşama 1'de, İP2–İP4'ün Aşama 2'de yürütüleceği eklenir |
| 1, 6 | T079 (Tablo 2) | **İP1:** Süre "Aralık 2026 – Mayıs 2027 (bitirme)". İş paketi metninde "ekran gecikmesi kalibrasyonu" → "cihaz zamanlama kontrolü ve basit tepki süresi ölçümü". "10 kişiyle ön kullanılabilirlik denemesi" silinir. "doktor/araştırmacı paneli ve rapor, analiz kodu, teknik doğrulama" eklenir. Başarı ölçütü: "Dört görevin ve 14 günlük protokolün iki işletim sisteminde hatasız çalışması; internetsiz testte veri kaybı olmaması; zamanlama doğrulamasının raporlanması; analiz kodunun simüle veride etkileri geri bulması". **İP2:** Süre "Aşama 2, 1.–2. ay". **İP3:** Süre "Aşama 2, 3.–8. ay". İş paketine "10 kişiyle ön kullanılabilirlik denemesi (SUS ≥ 68, veri kaybı < %5)" eklenir. **İP4:** Süre "Aşama 2, 7.–9. ay". Başarı ölçütü → "H1–H4 analizlerinin tamamlanması ve etki büyüklükleri ile %95 güven aralıklarıyla raporlanması; analiz kodunun açık paylaşılması". **Toplam:** "12 ay" → "Aşama 1: ~6 ay; Aşama 2: 9 ay" |
| 1 | P081 | "8. ve 9. aylarda" → "Aşama 2'nin 7. ve 8. aylarında", "12. ay" → "Aşama 2'nin 9. ayı". Bitirme teslim cümlesi eklenir |
| 2 | P047 | "Orta veya ileri evre demans tanısı almış olmak" → "Herhangi bir evrede demans tanısı almış olmak" |
| 3 | P048 | Grup belirleme yeniden yazılır. Birincil ölçüt: nöroloğun güncel klinik ölçütlere göre koyduğu HBB tanısı. Sağlıklı grup: bilişsel yakınması olmayan ve eğitime göre düzeltilmiş MoCA kesme puanının üstünde kalanlar. MoCA ikincil ölçüttür ve eğitimden etkilendiği belirtilir. "Katılımcının klinik HBB tanısı varsa bu bilgi ikincil gruplama olarak kullanılacaktır" cümlesi silinir. Kesme puanının danışmanla belirleneceği eklenir |
| 4 | P031 (H3), P068 | Üç model: (a) 1. oturum, (b) 14 oturum ortalaması, (c) ortalama + eğim + değişkenlik. Asıl karşılaştırma (c) ile (b) arasındadır. Modeldeki değişken sayısının küçük tutulacağı eklenir |
| 5 | P032 (H4), P040, P069 | "mutlak uyum" → "tutarlılık (consistency)". Haftalar arası ortalama değişimin ayrıca raporlanacağı eklenir. Öğrenme eğiminin güvenirliği için tek ve çift oturumlardan hesaplanan eğimlerin Spearman-Brown düzeltmesiyle karşılaştırılacağı eklenir |
| 7 | P074 | KVKK cümlesi eklenir: sağlık verisi özel nitelikli kişisel veridir, aydınlatma metni sunulur ve açık rıza alınır. "şifreli olarak saklanacak" ifadesi şöyle açılır: aktarım HTTPS ile, sunucuda şifreli disk ve şifreli yedek. Katılımcının uygulamada sonuç görmeyeceği; ölçümlerin yalnızca panelde, "tanı amaçlı değildir" uyarısıyla gösterileceği eklenir |
| 7 | T084 r8 | "Uçtan uca şifreleme kullanılır" → "Aktarımda HTTPS (TLS), sunucuda şifreli disk ve şifreli yedek kullanılır" |
| 8 | P054 son cümle | Kalibrasyon cümlesi şu içerikle değiştirilir: cihaz zamanlama kontrolü (ekran yenileme hızı, cihaz modeli) ve 12 denemelik basit tepki süresi. Gerçek dokunmatik gecikme dış ekipmansız ölçülemez, ama ana çıktılar kişi içi olduğundan sabit cihaz gecikmesi büyük ölçüde birbirini götürür. Ölçüm hatası 240 fps yavaş çekim videoyla doğrulanır |
| 9 | P054 | "aynı 8 nesne–konum çifti gösterilecektir" sonrasına tavan etkisi cümlesi eklenir |
| 10 | P062, P063, P066, P064 | "gün (1–14)" → "oturum sırası (1–14)". Ortak değişkenlere "iki oturum arasındaki gün sayısı" eklenir. H1 modelinde "gün" → "oturum". P064'teki 3 SS ayıklamasına "(her katılımcının her görev ve oturumu içinde)" eklenir |
| 10 | T084 r5 B planı | "Kaçırılan günler sona eklenerek 14 oturum tamamlanır." sonrasına "(en fazla 21 gün içinde)" eklenir |
| 11, 13 | P058 | Yakının yalnızca kurulum ve hatırlatmada yardım edeceği, görevler sırasında yardım etmeyeceği eklenir. Uygulamanın her oturum sonunda görevlerin tek başına yapılıp yapılmadığını sorduğu eklenir. Oturumların her gün yaklaşık aynı saatte yapılacağı eklenir |
| 12 | T052 (Tablo 1) | Süre sütunu: oklu dikkat "~75 sn (32 deneme)", seçimli tepki "~50 sn (24 deneme)", uzamsal dizi "60–120 sn", nesne–konum "~90 sn (8 çift)". Uzamsal dizinin çıktısına "toplam doğru dizi sayısı" eklenir |
| 14 | P059 | SUS'u araştırmacının sesli okuyacağı ve yanıtları panelden gireceği eklenir. Son 24 saatlik nesne–konum hatırlamasının da kapanışta yapılacağı eklenir |
| 15 | P072 | Köşeli parantezli not silinir. Yerine gerçek durum yazılır: Yürütücü daha önce Flutter, Node.js ve Python ile bir prototip geliştirmiştir. Bu prototip okuma ve rakam gerektiren görevlere dayandığı için bu öneriye uygun bulunmamış, Hatırla baştan geliştirilmektedir. Prototip; mobil tepki süresi ölçümü, mobil–sunucu veri aktarımı ve Flutter ile çoklu platform geliştirme konularında deneyim sağlamıştır. Araştırma sürümünün tasarım belgesi hazırdır ve kod açık kaynak olarak GitHub'da yayımlanmaktadır. "3 ay içinde" → "Mayıs 2027'ye kadar" |
| 15 | T088 r2 | "Mevcut prototip [gerçekte var olan kısımlar]" → "Önceki prototip ve araştırma sürümünün tasarım belgesi" |
| 16 | T084 | Yeni satırlar eklenir. (İP1) Zamanlama doğrulamasında ölçüm hatasının büyük çıkması → Ölçüm yöntemi düzeltilir; düzeltilemezse doğrulanan cihaz modelleriyle sınırlanır ve cihaz modeli ortak değişken olur. (İP1) TestFlight incelemesinde gecikme → Android APK ve önceden kurulmuş test cihazlarıyla devam edilir. (Tüm İP'ler) Sunucu arızası ya da veri kaybı → Gece alınan şifreli yedek, düzenli geri yükleme testi ve kurulum kılavuzu |
| 16 | T084 r2 | İP sütunu "İP1" → "İP3", çünkü ön deneme Aşama 2'ye taşındı |
| 17 | T088 r4 | "[Üniversite sunucusu veya Türkiye'de barındırılan bulut sunucusu]" → "Türkiye'de barındırılan sanal sunucu (yürütücüye ait) ve hatirla.sudenurkazan.com.tr alan adı". Kullanım: "Verilerin şifreli olarak saklanması; doktor/araştırmacı paneli" |
| 17 | T088 | Yeni satır: "Apple Developer ve Google Play geliştirici hesapları (yürütücüye ait)" → "Uygulamanın iOS (TestFlight) ve Android'de dağıtılması" |
| 18 | T093 r4 | "açık lisansla yayımlanması" → "MIT lisansıyla GitHub'da yayımlanması" |

- [ ] **Adım 5: Paketle ve doğrula**

```bash
(cd docx_work && rm -f ../revize.docx && zip -XrDy ../revize.docx .)
python3 $DOCX/scripts/office/validate.py revize.docx --original oneri_orijinal.docx --author "Claude"
```
Beklenen: Şema hatası yok. "İzlenmeyen değişiklik" uyarısı yok.

- [ ] **Adım 6: Görsel kontrol**

`soffice.py` ile PDF'e çevir, `pdftoppm` ile sayfa görüntülerini üret ve her sayfaya bak. Kontrol edilecekler:
- Tablo 1, 2, 3 ve 4 bozulmamış olmalı.
- Numaralı listeler sürmeli.
- Kırmızı yer tutucular aynen kalmalı.

Ayrıca `accept_changes.py` ile değişiklikleri kabul edilmiş kopyayı üret ve onun PDF'ini önizleme olarak sakla.

- [ ] **Adım 7: Kabul edilmiş metni gözden geçir**

`pandoc -t plain` ile kabul edilmiş kopyanın metnini çıkar. Değiştirilen paragrafları oku. Kontrol edilecekler:
- Dil bilgisi doğru olmalı.
- Aşama 1/Aşama 2 tutarlı kullanılmalı.
- "12 ay" ve "3 ay" ifadeleri yalnızca bilinçli bırakılan yerlerde kalmalı (`grep -n "12 ay\|3 ay"`).

- [ ] **Adım 8: Dosyaları Sudenur'a gönder**

Gönderilecekler: `Bitirme_Projesi_Onerisi_Sudenur_Kazan_revize.docx` ve önizleme PDF'i.

---

### Görev 4: Teslim ve Sudenur'a kalan işler

- [ ] **Adım 1: Son kontrol**

Çalıştır: `git -C /home/user/hatirla status --short && git -C /home/user/hatirla log --oneline origin/main -5`
Beklenen: Çalışma ağacı temiz. Commit'ler `origin/main` üzerinde.

- [ ] **Adım 2: Sudenur'a kalan işler (mesajla)**

1. **Eski Flutter kodunu yedeklemek:** Bilgisayarındaki eski `demans_on_teshis` klasörünü silmeden önce zip'leyip güvenli bir yerde saklamak (Drive vb.).
2. **Eski repoyu arşivlemek:** GitHub → `demans_on_teshis` → Settings → "Archive this repository".
3. **Yeni repoyu indirmek:** Eski klasörü silmek ve `git clone https://github.com/sudekazan/hatirla.git` ile yeni repoyu indirmek.
4. **Word dosyası:** Revize Word dosyasındaki değişiklikleri tek tek kabul ya da reddetmek. Danışmanla teyit edilecekler: MoCA kesme puanı, etik kurul, tablet.
5. **Sunucu:** Oculeth'ten Ubuntu 24.04 kurulumu ve otomatik yenilemenin açılması. Bunlar Adım 1'in ön koşulu.
