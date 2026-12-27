# Tasarım Belgesi: Dijital Kısa Testlerle Bilişsel Bozulma Taraması (Araştırma Sürümü)

- **Tarih:** 12 Aralık 2026
- **Durum:** Taslak, onay bekliyor
- **Bitirme teslimi:** Mayıs 2027
- **Güncelleme (26 Aralık 2026):** Katılımcılarla çalışma yapılmayacak. Uygulamayı yalnızca geliştirici, danışman ve jüri kullanır; panelde ve sunumda örnek ve simüle veri gösterilir. Bu belgedeki "katılımcı" sözcüğü uygulamanın kullanıcısını anlatır. Öneri metni de buna göre yeniden yazıldı (yazılım geliştirme ve teknik doğrulama).
- **Dayandığı metin:** *Akıllı Telefon Tabanlı Tekrarlı Kısa Testlerle Ölçülen Öğrenme Eğrisi ve Tepki Süresi Değişkenliğinin Bilişsel Bozulmanın Erken Taranmasındaki Ayırt Ediciliği* (bitirme projesi önerisi, Sudenur Kazan)

Bu belgede **"(öneri)"** ile işaretli maddeler belgeyi yazanın verdiği kararlardır. Onaylanmadan kesinleşmez. Hepsi Bölüm 20'de toplu olarak listelenmiştir.

---

## 1. Amaç ve gerekçe

Bu proje, 60 yaş ve üzeri, **henüz tanı almamış** kişilerin evde 14 gün boyunca, günde yaklaşık 5 dakika kullanacağı bir mobil uygulama geliştirir. Uygulamada okuma gerektirmeyen dört kısa görev bulunur. Uygulamanın yanında, doktorun ya da araştırmacının sonuçları web üzerinden gördüğü bir panel yer alır.

Klinikteki kâğıt-kalem testleri tek seferde yapılır. Eğitimden, yorgunluktan ve o günkü durumdan etkilenirler. Bu uygulama tek bir puan yerine 14 gün boyunca kişinin:
- **ne kadar öğrendiğini** (öğrenme eğrisi) ve
- **tepkilerinin ne kadar tutarlı olduğunu** (tepki süresi değişkenliği)

ölçer. Doktor bu 14 günlük veriyi panelde görür ve PDF olarak indirir. Bu veri, "bu kişi ileri incelemeye gönderilmeli mi?" kararına yardımcı olur.

**Uygulama tanı koymaz.** Katılımcı kendi sonucunu görmez. Rapor ölçümleri ve eğrileri gösterir ama yorum yapmaz ("risk yüksek" gibi bir etiket yoktur). Yorum için gereken referans değerler bu projenin kapsamında değildir.

**Proje yalnızca yazılım ve teknik doğrulamadır.** Katılımcılarla çalışma yapılmaz. Uygulama geliştiricinin ve danışmanın cihazlarında denenir; sunumda örnek ve simüle veriyle gösterilir.

## 2. Kapsam

### 2.1 Hedefler: Mayıs 2027'de teslim edilecekler

1. **Mobil uygulama** (Flutter). iPhone'da TestFlight ile, Android'de imzalı APK ve Play iç test ile çalışır. İçerdikleri:
   - Dört görev: nesne–konum eşleştirme, oklu dikkat, seçimli tepki süresi, uzamsal bellek dizisi
   - Kalibrasyon
   - Uyku ve yorgunluk soruları
   - Sesli yönergeler
   - 14 günlük protokol ve günlük hatırlatma bildirimi
   - İnternet yokken çalışma (veriyi cihazda saklayıp sonra gönderme)
   - Her denemenin ayrı ayrı kaydı
2. **Sunucu** (Python + PostgreSQL). Kendi sanal sunucumuzda, HTTPS ile çalışır:
   - Katılımcı kayıt API'si
   - Veri yükleme API'si
3. **Doktor/araştırmacı web paneli:**
   - Katılımcı ekleme (kod ve QR üretimi)
   - Katılımcı listesi ve uyum takibi
   - Katılımcı raporu (HTML ve PDF)
   - SUS formu girişi
   - CSV dışa aktarım
4. **Analiz paketi** (Python):
   - Veri temizleme ve ölçüm hesapları (raporla aynı kod)
   - Önerideki istatistiksel analizler (karma model, ICC, ROC + birini dışarıda bırak çapraz doğrulama, Spearman, Holm, Cohen d)
   - Sahte (simüle) veriyle doğrulanmış olması
5. **Teknik doğrulama:**
   - Tepki süresi ölçümünün yavaş çekim videoyla doğrulanması
   - İnternetsiz çalışma testi
   - 14 günlük sürecin otomatik testi
6. **Belgeler:**
   - README
   - Kurulum kılavuzu
   - Açık kaynak lisans (MIT, öneri)
   - Revize edilmiş öneri metni

### 2.2 Kapsam dışı

- Tanı, risk etiketi, "normal/anormal" yorumu ve referans değer gösterimi.
- Katılımcıya sonuç, puan ya da grafik gösterilmesi.
- Gemini ya da herhangi bir üçüncü taraf yapay zekâ servisi.
- Firebase, Crashlytics, analitik SDK'ları gibi veriyi yurt dışına gönderen servisler.
- Akıllı saat ve kalp atım değişkenliği (HRV) verisi. Bunlar "gelecek çalışmalar" kısmına taşınır.
- Hasta yakını uygulaması ve yakına rapor.
- Uyarlanır zorluk. Her gün eşit zorlukta set kullanma ilkesiyle çeliştiği için yapılmaz.
- Çoklu dil. Uygulama yalnızca Türkçe olacaktır.
- Katılımcılarla herhangi bir çalışma (klinik doğrulama, kullanılabilirlik denemesi, MoCA uygulaması).

### 2.3 Anti-hedefler: çalışsa bile başarısızlık sayılacak durumlar

- Katılımcının endişe verici bir sonuç görmesi.
- Verinin Türkiye dışına ya da üçüncü bir tarafa gitmesi.
- Tepki süresinin güvenilmez yöntemle ölçülmesi. Örneğin dokunuşu bırakma anına göre ölçmek, ya da uyaranın ekrana çıktığı kareyi değil komutun verildiği anı başlangıç saymak.
- Verinin sessizce kaybolması.
- Herhangi bir görevin okuma bilgisi gerektirmesi.
- Katılımcıların aynı oturumda farklı zorlukta set görmesi.

## 3. Kısıtlar

- **Okuma gerektirmeme:**
  - Katılımcının göreceği her ekran ses, simge ve görsel gösterimle anlaşılır olmalı.
  - Ekranda yazı bulunabilir ama anlam için gerekli olamaz.
  - Rakam gerektiren bir görev yoktur.
- **Yaşlı kullanıcı:**
  - Dokunma hedefleri en az 72 dp, görev yanıt düğmeleri en az 96 dp.
  - Yüksek kontrast.
  - Hareket olarak sadece dokunma (şekil kopyalamada ise sürükleme).
  - Ekran dikey olarak kilitlenir.
  - Oturum boyunca ekran kapanmaz.
- **Gizlilik ve KVKK:**
  - Ad, T.C. kimlik numarası, telefon, e-posta, fotoğraf ve konum toplanmaz.
  - Katılımcıya kod verilir.
  - Kod–kimlik listesi sistemin dışında, danışman sorumluluğunda tutulur.
  - Veriler Türkiye'deki sunucuda saklanır.
- **Altyapı:**
  - Oculeth sanal sunucusu: Türkiye, 6 vCPU, 8 GB RAM, 60 GB NVMe.
  - Alan adı: `sudenurkazan.com.tr` (bir alt alan adı kullanılacak).
  - Apple geliştirici ve Google Play hesapları mevcut.
- **Ekip ve süre:** Tek geliştirici (öğrenci). Mimari, jüride anlatılabilecek kadar sade olmalı. Süre: Aralık 2026 – Mayıs 2027.
- **Repo herkese açık:** Gizli bilgi (parola, anahtar, `.env`, veri dışa aktarımı, kod–kimlik listesi) repoya asla girmez.

## 4. Değerlendirilen yaklaşımlar ve seçilenler

| Konu | Seçenekler | Seçilen | Gerekçe |
|---|---|---|---|
| Sunucu | (A) Python FastAPI + PostgreSQL, kendi sunucumuzda; (B) mevcut Node.js + MongoDB + ayrı Python servisi; (C) Firebase/Supabase | **A** | Sunucu, panel, PDF ve analiz tek dilde olur. Rapor ve analiz aynı kodu kullanır. İlişkisel tablolar ve CSV dışa aktarımı kolaydır. B'de iki servis birbirine bağlanmak zorundadır. C'de veri yurt dışında tutulur, bu da metne ve KVKK'ya aykırıdır. |
| Mobil | Flutter; Swift + Kotlin (iki ayrı uygulama); React Native | **Flutter** | Tek kodla iki platform. Görevler her cihazda birebir aynı olur. Öğrenci Flutter biliyor. Zamanlama hassasiyeti pratikte telefonun kendi diliyle yazılmış uygulamaya denktir (Bölüm 9). |
| Panel | Sunucunun ürettiği HTML sayfaları; Flutter Web; ayrı bir SPA (React vb.) | **Sunucunun ürettiği HTML** (Jinja2) | En sade seçenek. Grafikler aynı şablonla hem ekranda hem PDF'te kullanılır. Doktor yalnızca tarayıcıyla girer. |
| Sesli yönerge | Cihazın kendi seslendirmesi (TTS); önceden kaydedilmiş ses dosyası | **Yapay sesle bir kez üretilip kaydedilmiş ses dosyası** | Bazı Android cihazlarda Türkçe TTS sesi yok. Herkesin aynı yönergeyi aynı sesle duyması ölçümün standart olması için gerekli. |
| Bildirim | Sunucudan push (FCM/APNs); cihazın kendi yerel bildirimi | **Yerel bildirim** | Sunucuya ve üçüncü taraf servise gerek yoktur. İnternet olmasa da çalışır. |

## 5. Sistem genel görünümü

```
 Katılımcının telefonu                     Oculeth VPS (Türkiye)
+---------------------------+   HTTPS   +-------------------------------------+
| Flutter uygulaması        | --------> | Caddy (HTTPS sertifikası kendiliğin- |
|  - görevler, protokol     |           |  den alınır/yenilenir)              |
|  - yerel SQLite (önce     |           |        |                            |
|    buraya yazılır)        |           |        v                            |
|  - gönderim kuyruğu       |           | FastAPI uygulaması                  |
|  - yerel bildirim         |           |  /api/v1/...  (mobil API)           |
+---------------------------+           |  /panel/...   (doktor paneli)       |
                                        |  analiz paketi (rapor hesapları)    |
 Doktorun tarayıcısı       HTTPS        |        |                            |
+---------------------------+ --------> |        v                            |
| Panel: liste, rapor, PDF  |           | PostgreSQL (dışarıya kapalı,        |
+---------------------------+           |  şifreli birimde)                   |
                                        | Gece yedeği (şifreli)               |
                                        +-------------------------------------+
```

- **Adres:** `https://hatirla.sudenurkazan.com.tr` (uygulamanın adıyla uyumlu).
  - Mobil API: `/api/v1/`
  - Panel: `/panel/`

## 6. Kullanıcılar ve roller

| Rol | Nerede | Ne yapar |
|---|---|---|
| **Katılımcı** | Mobil uygulama | Günlük oturumu yapar. Sonuç görmez. |
| **Araştırmacı/doktor** (`clinician`) | Panel + mobil uygulamanın gizli araştırmacı menüsü | Katılımcı ekler, kurulumu yapar, kendi eklediği katılımcıların raporlarını görür, SUS girer. |
| **Yönetici** (`admin`) | Panel | Hesap açar, tüm katılımcıları görür, CSV dışa aktarır, veri siler. İlk yönetici sunucuda bir komutla oluşturulur. |

**Araştırmacı menüsüne giriş (öneri):** Uygulama ana ekranının sağ üst köşesine 5 saniye basılı tutulur. Ardından panelde o katılımcı için gösterilen 4 haneli araştırmacı PIN'i girilir. Bu menüden şunlar yapılır:
- Bildirim saatini değiştirmek
- Senkron durumunu görmek
- Oturum 0'ı başlatmak

## 7. Katılımcı akışı (protokol)

### 7.1 Oturum 0: kurulum (araştırmacıyla birlikte, klinikte ya da aile sağlığı merkezinde)

1. Araştırmacı panelde **yeni katılımcı** oluşturur. Girilen bilgiler: yaş (yıl), cinsiyet, eğitim yılı. İsteğe bağlı olarak grup ve MoCA puanı da girilebilir. Panel şunları üretir:
   - 6 karakterlik bir katılımcı kodu. Karışmasın diye 0/O ve 1/I gibi karakterler kullanılmaz (ör. `K7M4QX`).
   - Bu kodun QR'ı.
   - 4 haneli araştırmacı PIN'i. Sunucuda yalnızca özeti saklandığı için PIN sadece oluşturulduğu anda gösterilir. Unutulursa panelden yenisi üretilir.
2. Uygulama kurulur. iPhone için TestFlight genel bağlantısı, Android için araştırmacının yüklediği imzalı APK kullanılır.
3. Uygulama ilk açılışta QR okutur ya da kodu elle alır. Ardından sunucuya kaydolur ve cihaza özel gizli bir anahtar alır.
4. Bildirim izni istenir ve katılımcıyla birlikte **günlük saat** seçilir. Varsayılan değer, kurulumun yapıldığı saattir.
5. **Kalibrasyon** yapılır (Bölüm 8.5).
6. **Deneme turu** yapılır: dört görevin kısa alıştırma sürümleri, geri bildirimli olarak. Nesne–konum alıştırmasında asıl 8 nesneden **farklı** alıştırma nesneleri kullanılır.
7. Oturum 0 sunucuya gönderilir. Ertesi gün oturum 1 başlar.

### 7.2 Oturum 1–14: evde, günde bir kez (yaklaşık 5 dakika)

Seçilen saatte yerel bildirim gelir. Bildirime dokununca ana ekran açılır:

```
+----------------------------------+
|                          [gizli] |
|                                  |
|        ●●●●●○○○○○○○○○            |  <- 14 nokta: tamamlanan oturumlar
|                                  |
|      +--------------------+      |
|      |                    |      |
|      |     ▶  BAŞLA       |      |  <- tek büyük düğme
|      |                    |      |
|      +--------------------+      |
|                                  |
|            (🔊 tekrar dinle)      |
+----------------------------------+
```

Bu ekran açıldığında ses çalar: "Bugünkü görevlere başlamak için büyük düğmeye dokunun."

**Oturum akışı (sabit sıra):**

| # | Adım | Yaklaşık süre |
|---|---|---|
| 1 | Ön sorular: "Dün gece nasıl uyudunuz?" ve "Şu an ne kadar yorgunsunuz?". Sesle sorulur, 5 yüz ifadesiyle (1–5) yanıtlanır | 20 sn |
| 2 | Nesne–konum: **gecikmeli hatırlama** (dünkü oturumdan; oturum 1'de yapılmaz) → **çalışma** → **anlık hatırlama** | 90 sn |
| 3 | Oklu dikkat | 75 sn |
| 4 | Seçimli tepki süresi | 50 sn |
| 5 | Uzamsal bellek dizisi | en fazla 120 sn |
| 6 | Bitiş sorusu: "Görevleri tek başınıza mı yaptınız?" (iki simge: tek kişi / iki kişi) | 5 sn |
| 7 | "Teşekkürler, bugünkü görevler bitti." 14 nokta güncellenir | 5 sn |
| (8) | **Yalnızca oturum 1 ve 8:** şekil kopyalama (P2, zaman kalırsa) | 60 sn |

Ön sorulardaki ölçek yönü şöyle:
- Uyku: 1 = çok kötü, 5 = çok iyi.
- Yorgunluk: 1 = hiç yorgun değil, 5 = çok yorgun.

Yüz ifadesi, iyi olan uçta mutlu yüz olacak şekilde seçilir.

**Görev öncesi yönergeler:**
- Oturum 0 ve 1'de her görevden önce tam sesli yönerge ve görsel gösterim (hareket eden el simgesi) verilir.
- Oturum 2–14'te kısa sesli hatırlatma (yaklaşık 5 sn) ve "tekrar dinle" düğmesi vardır.

**Ana ekrandaki diğer durumlar:**
- Bugünün oturumu bittiyse: "Bugünkü görevler tamam, yarın görüşmek üzere" mesajı ve 14 nokta gösterilir. Başla düğmesi yoktur.

### 7.3 Kaçırılan günler, kesintiler, zaman kuralları

- **Gün sınırı:** Cihazın yerel takvim günü. Bir takvim gününde en fazla **bir** oturum başlatılabilir.
- **Oturum sırası:** Takvim gününden bağımsızdır, başlatılan her oturum sırayı bir artırır. Kaçırılan gün oturumu kaydırır, yani kaçırılan oturum sona eklenmiş olur. Her oturuma bir önceki oturumdan bu yana geçen gün sayısı (`gap_days`) kaydedilir.
- **Süre sınırı (öneri):** Oturum 1'den itibaren en fazla 21 takvim günü. 14 oturum ya da 21 gün dolunca protokol biter.
- **Yarım kalan oturum:**
  - Başlanan oturum aynı gün içinde, kaldığı görevden devam ettirilebilir.
  - Gün biterse oturum yarım olarak kaydedilir ve sıra numarası kullanılmış sayılır. Gerekçe: nesne–konum çalışması zaten yapılmış olabilir.
- **Görev sırasında uygulama arka plana geçerse** (telefon çağrısı vb.):
  - O görevin denemeleri `interrupted` olarak işaretlenir.
  - Görev, **aynı uyaran setiyle** en fazla bir kez baştan başlatılır (`restarted=true`).
  - Aynı görev ikinci kez kesilirse yarım olarak kaydedilir ve oturum bir sonraki görevle devam eder.
- **Hatırlatma:** Seçilen saatte bildirim gelir. Oturum yapılmadıysa 2 saat sonra ikinci bir hatırlatma gelir (öneri).
- **Haftalık telefon araması** uygulamanın dışındadır. Panel, 2 gün üst üste oturum yapmayan katılımcıyı işaretler (Bölüm 12).

### 7.4 Oturum 15: kapanış

- **Oturum 14'ün ertesi günü**, uygulama yalnızca nesne–konum **gecikmeli hatırlamasını** (yaklaşık 30 sn) içeren kısa bir oturum sunar. Ardından "Tüm görevler tamamlandı, teşekkür ederiz" mesajı gösterilir.
- **Kapanış görüşmesi:** SUS anketini araştırmacı sesli okur ve yanıtları **panelden** girer. Anket uygulamada değildir, çünkü okuma gerektirir. Kısa geri bildirim görüşmesi uygulamanın dışındadır.

## 8. Görevler

### 8.0 Ortak kurallar

- **Yanıt yöntemi:** Oklu dikkat ve seçimli tepki süresinde ekranın alt kısmında iki büyük yanıt düğmesi bulunur (sol / sağ). Düğmeler ok simgeli, en az 96 dp yüksekliktedir ve iki görevde aynıdır.
- **Isınma:** Her gün oklu dikkat ve seçimli tepki süresinin başında 2 ısınma denemesi yapılır. Bunlar puanlanmaz (`phase='warmup'`).
- **Geri bildirim:** Test denemelerinde doğru/yanlış geri bildirimi verilmez. Yalnızca dokunulan düğme 150 ms vurgulanır. Oturum 0'daki alıştırmalarda olumlu ya da olumsuz kısa ses verilir.
- **Ekran:**
  - Uyaranlar animasyonsuz, anında belirir ve kaybolur.
  - Arka plan düz ve koyu değildir: açık zemin, koyu uyaran.
  - Renk tek başına anlam taşımaz (renk körlüğü nedeniyle).
- **Yazı boyutu:** Sistemin yazı büyütme ayarı ekran düzenini bozmayacak şekilde sınırlanır.

### 8.1 Nesne–konum eşleştirme (ilişkisel/epizodik bellek, H1'in görevi)

```
  hatırlama ekranı
+----------------------------------+
|            [ 🫖 ]                |  <- sorulan nesne
|                                  |
|   +----+----+----+----+          |
|   |    |    |    |    |          |
|   +----+----+----+----+          |  <- 4x4 ızgara (16 hücre, boş)
|   |    |    |    |    |          |
|   +----+----+----+----+          |
|   |    |    |    |    |          |
|   +----+----+----+----+          |
|   |    |    |    |    |          |
|   +----+----+----+----+          |
+----------------------------------+
```

- **Izgara ve nesneler:** 4×4 ızgara (16 hücre) üzerinde **8 nesne**. Hücreler en az 72 dp.
- **Sabit çiftler:** Aynı 8 nesne–konum çifti **tüm katılımcılar ve 14 oturum için sabittir.** Bu, uyaran sürümüne kilitlidir.
- **Nesne seçimi (öneri):** Kültüre tanıdık nesneler, örneğin çaydanlık, fincan, nazar boncuğu, anahtar, gözlük, şemsiye, tespih, ekmek. Görseller açık lisanslı **Noto Emoji** (Apache-2.0) setinden alınır, lisansı repoda belirtilir. Alıştırma nesneleri bu 8 nesneden farklıdır.
- **Gecikmeli hatırlama** (oturum 2–15 başı):
  - Ekranın üstünde bir nesne gösterilir, katılımcı ızgarada onun yerine dokunur.
  - Geri bildirim verilmez.
  - 8 nesne o oturumun önceden belirlenmiş sırasıyla sorulur.
  - Nesne başına 20 sn sınır vardır. Süre dolarsa yanıt boş sayılır.
- **Çalışma:** Nesneler tek tek kendi hücrelerinde 3000 ms gösterilir, aralarında 500 ms boşluk vardır. Sunum sırası oturuma göre önceden belirlenmiştir.
- **Anlık hatırlama:** Gecikmeli hatırlamayla aynı biçimde, çalışmadan hemen sonra yapılır.
- **Oturum başına çıktılar:**
  - Anlık doğru sayısı (0–8)
  - Gecikmeli doğru sayısı (0–8)
  - Nesne başına yerleştirme süresi
- **Katılımcı başına çıktılar:**
  - Anlık doğru sayısının oturum sırasına göre öğrenme eğimi (doğrusal ve log(oturum) ile)
  - Gecikmeli hatırlamanın eğimi
- **Zorluk ayarı:** Çift sayısı, gösterim süresi ve ızgara boyutu bir yapılandırma dosyasındadır. Bunlar değişirse uyaran sürümü artar. Tavan etkisi görülürse bu ayarlarla giderilebilir.

### 8.2 Oklu dikkat (seçici dikkat ve ketleme)

- **Uyaran:** Ekran ortasında yatay 5 ok (ör. `← ← → ← ←`). Toplam genişlik ekran genişliğinin yaklaşık %70'i kadardır.
- **Görev:** **Ortadaki** okun yönündeki düğmeye dokunmak.
- **Akış:**
  - Sabitleme işareti "+" 500 ms görünür.
  - Uyaran, yanıt gelene kadar ya da en fazla 3000 ms ekranda kalır.
  - Ardından boş ekran gelir. Süresi 600–1000 ms arasındadır ve önceden belirlenmiştir.
- **Deneme sayısı:** 32 deneme: 16 uyumlu (tüm oklar aynı yönde), 16 uyumsuz (yan oklar ters yönde). Her iki türde 8 sol, 8 sağ doğru yanıt vardır. Aynı doğru yanıt üst üste en fazla 3 kez gelir.
- **Çıktılar:**
  - Doğruluk
  - Ortalama tepki süresi (doğru denemeler)
  - Standart sapma
  - Değişim katsayısı (SS / ortalama)
  - Dikkat dağıtıcı etkisi (uyumsuz − uyumlu ortalama tepki süresi)
  - Zaman aşımı sayısı

### 8.3 Seçimli tepki süresi (işlem hızı)

- **Uyaran:** Sol ya da sağ yanıt düğmesinin üstünde büyük bir daire belirir.
- **Görev:** Dairenin olduğu taraftaki düğmeye dokunmak.
- **Bekleme süresi:** Dairenin belireceği an 800–1800 ms arasında, önceden belirlenmiş şekilde değişir. Böylece tahminle erken basma önlenir.
- **Deneme sayısı:** 24 deneme: 12 sol, 12 sağ. Aynı taraf üst üste en fazla 3 kez gelir. Zaman aşımı 3000 ms'dir.
- **Çıktılar:**
  - Doğruluk
  - Ortalama tepki süresi
  - Standart sapma
  - Değişim katsayısı

### 8.4 Uzamsal bellek dizisi (görsel-uzamsal çalışma belleği)

- **Ekran:** 9 kare, sabit ve düzensiz bir yerleşimde. Yerleşim klasik Corsi düzeninden telefon ekranına uyarlanmıştır. Her kare en az 72 dp'dir.
- **Sunum:**
  - Dizideki her kare 1000 ms yanar, kareler arasında 500 ms boşluk vardır.
  - Sonra kısa bir ses gelir ("şimdi siz").
  - Katılımcı aynı sırayla dokunur. Dokunulan kare 200 ms yanar.
- **İlerleme kuralı:**
  - Dizi uzunluğu 2'den başlar, her uzunlukta 2 dizi vardır.
  - İkisinden en az biri doğruysa uzunluk 1 artar.
  - İkisi de yanlışsa görev biter.
  - En fazla uzunluk 9'dur. Toplam süre 120 sn'yi aşarsa, o anki dizi bitince görev durur.
  - Yanıt sırasında 15 sn hiç dokunulmazsa dizi yanlış sayılır.
- **Çıktılar:**
  - En uzun doğru dizi uzunluğu
  - Toplam doğru dizi sayısı

### 8.5 Kalibrasyon (yalnızca oturum 0)

Gerçek dokunmatik ekran gecikmesi dış bir ekipman olmadan ölçülemez. Bu yüzden kalibrasyon iki parçadan oluşur:
- **Otomatik cihaz kontrolü:** Katılımcı bir şey yapmaz. Şunlar kaydedilir:
  - Ekran yenileme hızı (2 sn boyunca kare aralıkları ölçülür)
  - Kare süresi oynaklığı
  - Cihaz modeli, işletim sistemi ve uygulama sürümü
- **Basit tepki süresi:** 12 deneme. Ekranın ortasında büyük bir daire belirince ekranın herhangi bir yerine dokunulur. Bekleme 1000–3000 ms arasındadır.

Bu yöntemin geçerliliği şuna dayanır: Ana çıktılar, yani öğrenme eğimi ve kişi içi değişkenlik, **aynı kişinin aynı cihazdaki** ölçümlerinden hesaplanır. Bu nedenle cihaza özgü sabit gecikme bu çıktılarda büyük ölçüde birbirini götürür. Kişiler arası ortalama tepki süresi karşılaştırmalarında ise cihaz modeli ortak değişken olarak kullanılır.

Uygulamanın gerçek ölçüm hatası Bölüm 16'daki yavaş çekim doğrulamasıyla raporlanır.

### 8.6 Şekil kopyalama (P2: zaman kalırsa, oturum 1 ve 8)

- **Ekran:** Üst yarıda model şekil, alt yarıda çizim alanı.
- **Kayıt:** Parmağın izlediği noktalar (x, y, zaman) cihazın sağladığı sıklıkta kaydedilir.
- **Çıktılar:**
  - Çizime başlama süresi
  - Toplam süre
  - Duraksama sayısı ve süresi (300 ms'den uzun hareketsizlik)
  - Ortalama hız
- **Şekil:** Rakam ya da harf içermeyen basit bir şekil olacak. Seçimi uygulamayı yazana bırakılmıştır.

### 8.7 Eşdeğer uyaran setleri (paralel formlar)

- **Üretim:** Bir Python betiği (`server/tools/generate_stimuli.py`) **sabit bir tohumla** setleri üretir. Üretilen setler:
  - Oturum 0 (alıştırma)
  - Oturum 1–14
  - Oturum 15 (kapanış)
- **Kısıtlar:** Bölüm 8.1–8.4'teki tüm kurallar uygulanır: denge, art arda tekrar sınırı, bekleme süreleri. Uzamsal dizilerde ek kurallar var:
  - Bir dizide aynı kare iki kez geçmez.
  - Ardışık iki kare komşu değildir.
  - Her oturumun toplam yol uzunluğu birbirine yakındır.
- **Saklama:** Setler `mobile/assets/stimuli/v1/` altına JSON olarak yazılır ve uygulamayla birlikte dağıtılır.
- **Ortak setler:** **Herkes aynı oturum sırasında aynı seti görür.** Her görev kaydında set kimliği ve uyaran sürümü (`v1`) saklanır.
- **Tutarlılık testi:** Betiğin çıktısı otomatik testle doğrulanır. Kısıtların sağlandığı ve setlerin eşit zorlukta olduğu (aynı sayıda uyumlu/uyumsuz deneme, aynı dizi uzunlukları vb.) kontrol edilir.

## 9. Tepki süresi ölçümü (ölçümün kalbi)

Zorunlu kurallar:

1. **Yanıt anı = parmağın ekrana değdiği an.** Ham dokunuş olayı kullanılır (Flutter'da `Listener.onPointerDown`). Parmağı kaldırma ya da hareket tanıma mantığıyla gelen "tap" olayı **kullanılmaz**, çünkü bu yöntem gecikme ve oynaklık ekler.
2. **Uyaranın başlangıcı = uyaranın ilk çizildiği karenin zamanı.** Kare çizildikten sonra çalışan geri çağırma ile alınır. "Uyaranı göster" komutunun verildiği an başlangıç sayılmaz.
3. **Tek saat kullanılır.** Başlangıç ve yanıt aynı tekdüze (monoton) saatle ölçülür. Duvar saati (`DateTime.now`) tepki süresi için kullanılmaz.
4. **Her deneme için kaydedilenler:**
   - Başlangıç zamanı
   - Yanıt zamanı
   - Hesaplanan tepki süresi (ms)
   - Zaman aşımı olup olmadığı
   - Platformun dokunuş olayı zaman damgası (ham)
5. **Oturum boyunca:**
   - Ekran kapanmaz.
   - Ekran dikey kilitlenir.
   - Uyaranlarda animasyon yoktur.
   - Arka plana geçiş algılanır ve işaretlenir (Bölüm 7.3).
6. **Doğrulama:** Bölüm 16.4'teki yavaş çekim testiyle yapılır. Sapma ortalaması ve standart sapması bitirme raporunda verilir.

## 10. Mobil uygulama mimarisi

- **Teknoloji:** Flutter (stable).
- **Ad ve kimlik:**
  - Telefonda görünen ad: **Hatırla**.
  - Paket kimliği (iOS bundle ID ve Android applicationId): `com.sudekazan.hatirla`.
  - Dart paket adı: `hatirla`.
  - Paket kimliklerinde Türkçe karakter kullanılamaz, bu yüzden "ı" yerine "i" yazılır. Görünen adda Türkçe karakter sorun değildir.
  - App Store'da uygulama adları benzersiz olmak zorundadır. "Hatırla" adı alınmışsa mağaza adı olarak "Hatırla – Günlük Görevler" kullanılır. Telefonda görünen ad yine "Hatırla" kalır.
- **Modüller:**
  - `enroll/`: QR okutma ya da kod girişi, kayıt
  - `protocol/`: bugün hangi oturum yapılacak, sıra numarası, süre sınırı, yarım oturum (durum makinesi)
  - `tasks/`: her görev ayrı bir ekran ve kaydedici
  - `stimuli/`: uyaran setlerinin yüklenmesi
  - `audio/`: ses dosyalarının çalınması
  - `data/`: yerel veritabanı ve gönderim kuyruğu
  - `notifications/`
  - `researcher/`: gizli araştırmacı menüsü
- **İnternetsiz çalışma ve veri kaybını önleme:**
  - Her deneme oluştuğu anda yerel SQLite veritabanına yazılır. Uygulama çökse bile o ana kadarki denemeler kaybolmaz.
  - Oturum bitince (ya da yarım kalınca) gönderim kuyruğuna girer. İnternet varken gönderilir, başarısız olursa giderek uzayan aralıklarla yeniden denenir.
  - Sunucu kaydı onayladıktan sonra yerel kopya "gönderildi" olarak işaretlenir. Protokol bittikten 7 gün sonra cihazdan silinir (öneri).
  - Her oturumun kimliği cihazda üretilen bir UUID'dir. Aynı oturum iki kez gönderilirse sunucu bunu tek kayıt olarak tutar.
- **Saat:** Kayıt sırasında sunucu saati alınır ve cihaz saatiyle arasındaki fark kaydedilir. Tüm zamanlar UTC ve yerel saat dilimi farkıyla birlikte saklanır.
- **Gizli anahtar:** Cihaza özel anahtar güvenli depoda tutulur (iOS Keychain / Android Keystore).
- **Ses:**
  - Ses dosyaları uygulamayla birlikte gelir. Telefonun kendi seslendirmesi kullanılmaz.
  - Sesler **yapay sesle bir kez üretilir** (Sudenur'un kararı).
  - Ses metinleri `mobile/assets/audio/metinler.tr.txt` dosyasında, üretim betiği `server/tools/generate_audio.py` dosyasında durur. Metin değişirse sesler betikle yeniden üretilir.
  - Seslendirme motoru (öneri): Önce ücretsiz ve çevrimdışı çalışan **Piper** Türkçe sesi denenir. Sudenur dinler, kalitesi yetersiz bulursa sesler bulut tabanlı bir Türkçe sesle (ör. Google Cloud TTS) bir kez üretilir.
  - Bu motora yalnızca yönerge metinleri gider, katılımcı verisi gitmez.
  - Seçilen motorun lisansı, üretilen seslerin dağıtımına izin vermelidir. Bu, repoda belirtilir.

## 11. Sunucu: veri modeli ve API

### 11.1 Teknoloji

Python 3.12, FastAPI, SQLAlchemy 2 ve Alembic, PostgreSQL 16, Jinja2, matplotlib (SVG grafik), WeasyPrint (PDF), argon2 (parola), pytest.

### 11.2 Tablolar

| Tablo | Alanlar (özet) |
|---|---|
| `users` (panel kullanıcıları) | id, e-posta, parola özeti (Argon2id), rol (`admin`/`clinician`), aktif mi, oluşturulma |
| `participants` | id (uuid), **kod** (benzersiz), oluşturan kullanıcı, oluşturulma, durum (`enrolled`/`active`/`completed`/`expired`/`withdrawn`), yaş (yıl), cinsiyet, eğitim yılı, grup (`saglikli`/`hbb`/`bilinmiyor`), MoCA toplam (boş olabilir), klinik HBB tanısı (boş olabilir), günlük saat, araştırmacı PIN özeti, oturum 1 tarihi. **Serbest metin alanı yoktur**, çünkü kimlik bilgisi yazılabilir. |
| `devices` | id, katılımcı, anahtar özeti, platform, işletim sistemi sürümü, cihaz modeli, uygulama sürümü, ekran yenileme hızı, kayıt zamanı, iptal zamanı |
| `sessions` | id (cihazın ürettiği uuid), katılımcı, cihaz, **oturum sırası** (0–15), yerel tarih, başlangıç ve bitiş (UTC + saat dilimi farkı), `gap_days`, uyku (1–5), yorgunluk (1–5), tek başına mı, tamamlandı mı, uyaran sürümü, uygulama sürümü |
| `task_runs` | id, oturum, görev (`object_location`/`flanker`/`choice_rt`/`spatial_span`/`calibration`/`shape_copy`), set kimliği, başlangıç, bitiş, kesildi mi, yeniden başlatıldı mı |
| `trials` | id, görev kaydı, deneme sırası, aşama (`practice`/`warmup`/`test`/`study`/`immediate_recall`/`delayed_recall`), uyaran (JSON, ör. `{"target":"left","congruent":false}`), yanıt (JSON, ör. `{"side":"left"}` ya da `{"cell":5}`), doğru mu, başlangıç (ms), yanıt (ms), tepki süresi (ms), zaman aşımı mı |
| `calibration_results` | cihaz bilgileri, kare süresi istatistikleri (basit tepki süresi denemeleri `trials` tablosunda) |
| `drawing_points` (P2) | görev kaydı, sıra, x, y, zaman |
| `sus_responses` | katılımcı, 10 madde (1–5), toplam puan (0–100), giren kullanıcı, tarih |
| `audit_log` | kullanıcı, eylem (`view_report`/`download_pdf`/`export_csv`/`delete_participant`…), katılımcı, zaman |

Ölçüm sonuçları (doğruluk, eğim, değişim katsayısı vb.) veritabanında saklanmaz. Rapor ya da analiz istendiğinde analiz paketiyle **ham denemelerden** hesaplanır, böylece tek doğru kaynak ham veridir. Gerekirse önbelleğe alınabilir.

### 11.3 Mobil API (`/api/v1`)

| Uç nokta | Ne yapar |
|---|---|
| `POST /enroll` | Gövde: `{code, device_info}`. Cevap: `{device_token, participant_settings, completed_session_indices, server_time}`. Kod geçersizse ya da katılımcı geri çekildiyse hata döner. Aynı kodla yeni cihaz kaydı yalnızca araştırmacı eski cihazı iptal ettikten sonra yapılabilir. Böylece telefon değişse bile protokol kaldığı yerden devam eder. |
| `POST /sessions` | Bir oturumu, içindeki görev kayıtları ve denemelerle birlikte gönderir. Oturum kimliğine göre "varsa güncelle, yoksa ekle" çalışır. Gövde doğrulanır, geçersiz veri 422 ile reddedilir. |
| `GET /me` | Protokol durumunu döner: tamamlanan oturumlar, günlük saat, katılımcı durumu. Geri çekilen katılımcıda uygulama durur ve teşekkür ekranı gösterir. |

- **Yetkilendirme:** `Authorization: Bearer <device_token>`. Sunucu yalnızca anahtarın özetini saklar.
- **Diğer:**
  - Kayıt ucunda istek sınırlaması vardır.
  - Uygulama sürümü çok eskiyse "güncelleyin" cevabı döner.

## 12. Doktor paneli ve rapor

Panel Türkçedir ve sunucunun ürettiği sayfalardan oluşur. Sayfalar:

1. **Giriş:** E-posta ve parola. Çok sayıda hatalı denemede geçici kilit uygulanır.
2. **Katılımcılar:** Her katılımcı için şunlar listelenir: kod, durum, "oturum 6/14", uyum yüzdesi, son oturum tarihi. **2 gün üst üste oturum yapmayanlar işaretlenir** (araştırmacının araması için). Bu sayfada "Yeni katılımcı" düğmesi bulunur.
3. **Yeni katılımcı:** Yaş, cinsiyet ve eğitim yılı girilir. Grup ve MoCA isteğe bağlıdır. Sonuçta kod, QR ve araştırmacı PIN'i gösterilir ve yazdırılabilir.
4. **Katılımcı raporu** (aynı şablon hem ekranda hem PDF'te kullanılır):

```
+--------------------------------------------------------------+
| Katılımcı K7M4QX · 67 yaş · E · 5 yıl eğitim                 |
| 03.02.2027 – 18.02.2027 · 14/14 oturum (uyum %100) · iPhone  |
+--------------------------------------------------------------+
| ⚠ Bu rapor tanı amaçlı değildir. Ölçümler henüz klinik       |
|   olarak doğrulanmamıştır; referans değer bulunmamaktadır.   |
+--------------------------------------------------------------+
| 1. Nesne–konum öğrenme eğrisi                                |
|    [çizgi grafik: anlık ve gecikmeli doğru sayısı, oturum 1-14]|
|    Öğrenme eğimi: +0,31 doğru/oturum                         |
| 2. Tepki süresi ve değişkenliği                              |
|    [grafik: oklu dikkat ve seçimli tepki ortalama + SS]      |
|    Değişim katsayısı, dikkat dağıtıcı etkisi (oturum bazında)|
| 3. Uzamsal bellek dizisi                                     |
|    [grafik: en uzun dizi, oturum bazında]                    |
| 4. Bağlam                                                    |
|    Uyku/yorgunluk (oturum bazında), oturum saatleri,         |
|    kaçırılan günler, kesintiler, "yardım aldı" yanıtları     |
| 5. Cihaz ve kalibrasyon                                      |
+--------------------------------------------------------------+
|                                        [ PDF indir ]         |
+--------------------------------------------------------------+
```

5. **SUS girişi:** 10 madde (1–5). Puan otomatik hesaplanır.
6. **Katılımcı ayarları:**
   - Günlük saat, grup ve MoCA güncelleme
   - Cihaz iptali
   - Katılımcıyı geri çekme
   - (Yalnızca yönetici) **verileri kalıcı olarak silme**. Silme işleminde katılımcı kodunun yazılarak onaylanması istenir.
7. **Dışa aktarım (yalnızca yönetici):** CSV dosyaları içeren bir ZIP (katılımcılar, oturumlar, görev kayıtları, denemeler, hesaplanmış ölçümler, SUS). Kimlik bilgisi içermez.
8. **Kullanıcılar (yalnızca yönetici):** Hesap açma ve kapatma.

**Erişim:**
- `clinician` yalnızca kendi oluşturduğu katılımcıları görür. `admin` herkesi görür.
- Rapor görüntüleme, PDF indirme, dışa aktarım ve silme işlemleri `audit_log` tablosuna yazılır.

## 13. Analiz paketi (`server/analysis/`)

| Modül | İçerik |
|---|---|
| `cleaning.py` | 150 ms'den kısa tepki sürelerini atar. Ortalamadan 3 SS'den fazla sapan tepki sürelerini atar: bu hesap **katılımcı × görev × oturum** içinde yapılır (öneri), böylece öğrenmeye bağlı düşüş tüm günlere yayılıp sınırı bozmaz. Atılan deneme sayıları raporlanır. |
| `metrics.py` | Görev kaydı başına ölçümler (Bölüm 8). Katılımcı başına: öğrenme eğimi (doğrusal ve log), haftalık ortalamalar, uyum. |
| `stats.py` | Önerideki analizler (aşağıda). |
| `simulate.py` | Bilinen etkilere sahip sahte iki grup üretir (sağlıklı / HBB). Etkiler: öğrenme eğimi farkı, değişkenlik farkı, uyku/yorgunluk etkisi, eksik oturumlar. |
| `run.py` (komut satırı) | Dışa aktarım ZIP'ini okur ve tüm analizleri çalıştırıp tablo ve grafik üretir. |

**`stats.py` içindeki analizler:**
- **H1:** Karma etkili model: `skor ~ oturum × grup + yaş + eğitim + uyku + yorgunluk + oturum saati`. Her katılımcı için rastgele sabit ve rastgele eğim vardır. Ayrıca log(oturum) sürümü denenir (statsmodels MixedLM).
- **H2:** Aynı yapıda değişkenlik modeli. Hem SS hem değişim katsayısı için kurulur.
- **H3:** Üç lojistik model:
  - (a) 1. oturum puanı
  - (b) 14 oturum ortalaması
  - (c) ortalama + eğim + değişkenlik

  Hepsi yaş ve eğitime göre düzeltilir. **Birini dışarıda bırak çapraz doğrulama katılımcı düzeyinde** yapılır, yani bir kişinin verisi asla hem eğitim hem test kümesinde olmaz (bunun için ayrı bir test vardır). AUC ve bootstrap ile %95 güven aralığı hesaplanır.
- **H4:** İlk hafta ve ikinci hafta ortalamaları için **tutarlılık** ICC'si. Her görevin her ana ölçümü için ayrı hesaplanır. Haftalar arası ortalama değişim ayrıca raporlanır. Öğrenme eğiminin güvenirliği için tek ve çift oturumlardan hesaplanan eğimler karşılaştırılır (Spearman-Brown düzeltmeli).
- **Ölçüt geçerliği:** Uygulama ölçümleri ile MoCA arasında Spearman korelasyonu.
- **Genel:** Cohen d, Holm düzeltmesi.

**Doğrulama:** Simülasyonda bilinen etkiler analizle geri bulunmalıdır. Örnekler:
- Simüle edilen eğim farkı, karma modelde anlamlı çıkmalıdır.
- Etkisiz simülasyonda yanlış pozitif oranı yaklaşık %5 olmalıdır.

Rapor, `metrics.py` dosyasının **aynısını** kullanır.

## 14. Güvenlik ve KVKK

- **Toplanmayan veriler:** Ad, T.C. kimlik numarası, telefon, e-posta (katılımcı için), fotoğraf, konum, serbest metin. Panel kullanıcılarının e-postası yalnızca giriş için tutulur.
- **Bağlantı:** HTTPS zorunludur (Caddy ve Let's Encrypt, HSTS açık). Uygulama yalnızca HTTPS ile bağlanır.
- **Veritabanı:**
  - Dış dünyaya kapalıdır, yalnızca uygulama erişir.
  - Veri klasörü **şifreli bir disk birimindedir** (LUKS). Sunucu yeniden başlarsa birimin anahtarla elle açılması gerekir ve bu kurulum kılavuzunda anlatılır.
- **Yedek:** Her gece alınır ve şifrelenir (`age`). 14 gün saklanır. Sudenur yedekleri belirli aralıklarla kendi bilgisayarına indirir.
- **Panel:**
  - Parolalar Argon2id ile saklanır.
  - Oturum çerezi güvenli ayarlarla kullanılır (Secure, HttpOnly, SameSite=Strict).
  - Formlarda CSRF koruması vardır.
  - Hatalı girişler sınırlanır.
  - Denetim kaydı tutulur.
- **Cihaz:** Gizli anahtar güvenli depoda tutulur ve panelden iptal edilebilir.
- **Üçüncü taraf:** Yoktur. Uygulamada analitik, hata raporlama ya da reklam SDK'sı bulunmaz.
- **Silme hakkı:** Yönetici panelden bir katılımcının tüm verisini kalıcı olarak silebilir.
- **Repo:** `.gitignore` şunları dışarıda bırakır: `.env`, dışa aktarım dosyaları (`*.zip`, `exports/`), yedekler, anahtarlar. Kod–kimlik listesi hiçbir koşulda sisteme ya da repoya girmez.

## 15. Kurulum: sunucu ve dağıtım

- **İşletim sistemi:** Ubuntu 24.04 LTS.
  - Sunucu 12.12.2026'da yeni açıldı ve üzerinde başka bir şey yok. Mevcut işletim sistemi bilinmiyor; Oculeth paneli "Windows / Uzak Masaüstü" diyor.
  - Bu yüzden 1. adımın başında sunucu, Oculeth panelinden (yoksa destek talebiyle) **Ubuntu 24.04 ile yeniden kurulur**.
- **Docker Compose servisleri:**
  - `caddy`
  - `app` (FastAPI)
  - `db` (PostgreSQL 16)
  - `backup` (zamanlanmış yedek)
- **DNS:** `hatirla.sudenurkazan.com.tr` ve `demo-hatirla.sudenurkazan.com.tr` için A kaydı, VPS'in IP'sine.
- **Sunucu sıkılaştırma:**
  - SSH yalnızca anahtarla, parolayla root girişi kapalı.
  - Güvenlik duvarında yalnızca 22, 80 ve 443 numaralı bağlantı noktaları açık.
  - Otomatik güvenlik güncellemeleri açık.
- **İlk yönetici:** `docker compose exec app python -m app.cli create-admin`
- **Kurulum kılavuzu:** `deploy/KURULUM.md`. Her komut sırasıyla yazılır, yedekten geri yükleme dahil.
- **Mobil dağıtım:**
  - iPhone: TestFlight **genel bağlantısı**. Katılımcıdan e-posta toplanmaz.
  - Android: Katılımcılar için araştırmacının kurduğu imzalı APK. Geliştirici ve demo cihazları için Play iç test.
- **İşletim notu:** VPS'in otomatik yenilemesi kapalı ve bir sonraki ödeme 18.01.2027'de. Sunucu süresi dolarsa veriler kaybolur. Otomatik yenileme açılmalı ya da tarih takip edilmelidir.

## 16. Test ve doğrulama planı

### 16.1 Mobil
- **Birim testleri:**
  - Protokol durum makinesi: bir günde tek oturum, kaçırılan gün, 21 gün sınırı, yarım oturum, oturum 15
  - Uyaran yükleme
  - Kaydedici
  - Gönderim kuyruğu: yeniden deneme, aynı oturumun tekrar gönderilmesi
- **Ekran testleri (her görev için):** Dokunuşlar taklit edilir ve kaydedilen denemelerin doğru olduğu kontrol edilir.
- **Bütünleşik test:** Sahte saatle 14 günlük süreç baştan sona çalıştırılır. Bu test kaçırılan günleri, internetsiz günleri ve sonradan gönderimi içerir.

### 16.2 Sunucu
- **API:**
  - Kayıt (tek seferlik)
  - Yetkilendirme
  - Aynı oturumun tekrar gönderilmesi
  - Geçersiz gövdenin reddedilmesi
- **Panel:**
  - Giriş
  - Rol bazlı erişim (bir araştırmacı başkasının katılımcısını göremez)
  - CSRF
- **Rapor:** HTML ve PDF üretiminin hatasız çalışması.
- **Dışa aktarım:** CSV içeriği doğru olmalı.

### 16.3 Analiz
- **`metrics.py`:** Elle hesaplanmış küçük örneklerle birim testleri.
- **Uyaran üreticisi:** Kısıt testleri.
- **Simülasyon:** Simülasyonda bilinen etkiler analizle geri bulunmalı (Bölüm 13).
- **Veri sızıntısı:** Çapraz doğrulamada aynı katılımcının iki kümeye düşmediği test edilir.

### 16.4 Tepki süresi doğrulaması (yavaş çekim)
- **Kurulum:** 1 iPhone ve 1 Android cihaz kullanılır. Ekran ve parmak 240 fps yavaş çekimle filme alınır.
- **Ölçüm:** Her cihazda seçimli tepki görevinde en az 30 dokunuş yapılır.
- **Karşılaştırma:** Videodaki "uyaran göründü" ve "parmak değdi" kareleri uygulamanın kaydıyla karşılaştırılır.
- **Raporlanan:** Ortalama sapma ve sapmanın standart sapması.

### 16.5 İnternetsiz çalışma testi
- 3 gün uçak modunda oturum yapılır, sonra internet açılır.
- Sunucudaki deneme sayısı cihazdakiyle **birebir** aynı olmalıdır (kayıp 0, hedef < %5).

### 16.6 Uçtan uca demo
- Simülatör, 20 sahte katılımcıyı **gerçek API üzerinden** demo sunucusuna yükler.
- Demo, gerçek veriden **ayrı** bir kurulumdur: aynı VPS'te ayrı bir Docker Compose projesi, ayrı veritabanı ve `demo-hatirla.sudenurkazan.com.tr` alt alan adı (öneri). Böylece sahte veri gerçek veriye karışmaz.
- Panelde raporların ve PDF'lerin doğru oluştuğu kontrol edilir.
- Bitirme sunumunda bu veriler kullanılır.

### 16.7 Erişilebilirlik kontrol listesi
- Hiçbir ekran anlam için yazıya ihtiyaç duymaz.
- Dokunma hedefleri yeterince büyük.
- Kontrast yüksek.
- Her yönergenin sesi var.

### 16.8 Sürekli entegrasyon (öneri)
GitHub Actions her gönderimde şunları çalıştırır:
- Sunucu testleri
- `flutter analyze`
- `flutter test`

### Bitirme başarı ölçütleri
1. Dört görev, kalibrasyon, ön sorular ve 14 günlük protokol iPhone'da ve Android'de hatasız çalışmalı (bütünleşik test ve gerçek cihaz).
2. İnternetsiz çalışma testinde veri kaybı olmamalı.
3. Tepki süresi doğrulaması yapılıp raporlanmalı.
4. Panel her katılımcı için rapor ve PDF üretmeli.
5. Analiz paketi simüle edilen etkileri geri bulmalı.
6. Kod MIT lisansıyla açık olmalı, kurulum kılavuzu bulunmalı.

## 17. Repo yapısı ve eski kod

**Yeni repo:** Proje, sıfırdan açılan `sudekazan/hatirla` reposunda geliştirilir (herkese açık). Repo adında ve klasör adlarında Türkçe karakter kullanılmaz, çünkü GitHub repo adlarında kabul etmiyor ve bazı derleme araçları (Gradle, CocoaPods) Türkçe karakterli yollarda hata verebiliyor.

**Eski prototip:**
- Eski repo `sudekazan/demans_on_teshis` silinmez, **arşivlenir** (salt okunur). Öneri metnindeki "Ön çalışma" bölümü bu prototipe dayanır.
- Eski Flutter kodu (`mobile/lib`) yalnızca Sudenur'un bilgisayarındaydı. Eski klasör silinmeden önce sıkıştırılıp (zip) güvenli bir yerde saklanır.
- Eski koddan yeni repoya hiçbir şey taşınmaz. Yalnızca bu tasarım belgesi ve planlar taşınır.

**Yapı:**

```
hatirla/
  mobile/                 Flutter uygulaması (Adım 2'de oluşturulur)
    assets/stimuli/v1/    eşdeğer uyaran setleri (JSON)
    assets/audio/         sesli yönergeler
    assets/images/        nesne görselleri (Noto Emoji, Apache-2.0)
  server/                 (Adım 1'de oluşturulur)
    app/                  FastAPI: api/, panel/ (şablonlar), report/, models/, cli.py
    analysis/             cleaning, metrics, stats, simulate, run
    tools/                generate_stimuli.py, generate_audio.py
    tests/
  deploy/                 docker-compose.yml, Caddyfile, backup/, KURULUM.md
  docs/                   tasarım belgeleri ve planlar
  .gitignore              Flutter, Python ve gizli/kişisel veri kuralları
  LICENSE                 MIT
  README.md
```

## 18. Takvim (Aralık 2026 – Mayıs 2027)

| Adım | Tarih | İçerik |
|---|---|---|
| 0. Hazırlık | 14–20 Ara | Yeni `hatirla` reposu: `.gitignore`, README, lisans, tasarım belgesi ve planlar. **Öneri metninin revizyonu** (Word, değişiklik izlemeli). Eski reponun arşivlenmesi. |
| 1. Sunucu temeli | 21 Ara – 10 Oca | Veri modeli, mobil API, panel girişi, VPS kurulumu ve HTTPS. |
| 2. Mobil temel | 11 – 31 Oca | Kayıt (QR), yerel veritabanı ve gönderim kuyruğu, protokol motoru, bildirim, ön sorular, ses altyapısı, kalibrasyon. |
| 3. Görevler | 1 Şub – 15 Mar | Uyaran üreticisi → seçimli tepki (en basit görev; zamanlama altyapısını burada doğrularız) → oklu dikkat → uzamsal dizi → nesne–konum. |
| 4. Panel ve rapor | 16 Mar – 5 Nis | Katılımcı listesi, yeni katılımcı, rapor, PDF, SUS, dışa aktarım. |
| 5. Analiz ve doğrulama | 6 – 26 Nis | Analiz paketi ve simülasyon, yavaş çekim doğrulaması, internetsiz test, uçtan uca demo, mağaza sürümleri. Zaman kalırsa şekil kopyalama. |
| 6. Teslim | 27 Nis – Mayıs | Bitirme raporu, sunum, demo. |

Ocak'taki sınav dönemi düşünülerek 2. adıma pay bırakılmıştır. Her adımın ayrıntılı uygulama planı o adım başlarken yazılır.

## 19. Öneri metnine yansıyacak değişiklikler

Bu maddeler Word dosyasına "değişiklikleri izle" açıkken işlenir.

1. **Kapsam:** *(26 Aralık 2026: Katılımcı çalışması tümüyle çıkarıldı; öneri metni yazılım geliştirme ve teknik doğrulamaya göre yeniden yazıldı. Bu bölümdeki diğer maddeler o tarihten önceki revizyonu anlatır.)* Bitirme projesi = uygulamanın araştırma sürümü (İP1) + teknik doğrulama. 52 kişilik geçerlik-güvenirlik çalışması (İP2–İP4) bitirme sonrasında, danışman yürütücülüğünde yapılacak çalışma olarak anlatılır. Takvim ve iş paketi tablosu buna göre güncellenir.
2. **Dışlanma ölçütü:** "Orta veya ileri evre demans" yerine **"demans tanısı almış olmak"** yazılır. Bilişsel bozulma grubu yalnızca HBB'dir.
3. **Okuryazarlık ve MoCA:** Grup belirlemede nöroloğun klinik HBB tanısı esas alınır. MoCA ikincil ölçüttür ve eğitime göre düzeltilmiş kesme puanıyla kullanılır (öneri, danışmanla teyit edilecek).
4. **H3:** Üç model karşılaştırılır (1. oturum / 14 oturum ortalaması / ortalama + eğim + değişkenlik).
5. **H4:** Tutarlılık ICC'si kullanılır, ortalama değişim ayrı raporlanır. Eğim güvenirliği tek ve çift oturumlardan hesaplanır.
6. **İP başarı ölçütleri:** Sonuca bağlı olmayacak şekilde yeniden yazılır. Sayısal hedefler hipotezlerde kalır.
7. **Şifreleme:** "Uçtan uca şifreleme" yerine "aktarımda HTTPS, sunucuda şifreli depolama ve şifreli yedek" yazılır. KVKK, özel nitelikli kişisel veri ve açık rıza ifadeleri eklenir.
8. **Kalibrasyon:** "Dokunmatik gecikmeyi tahmin eden görev" yerine "cihaz zamanlama kontrolü + basit tepki süresi" yazılır. Ana çıktıların kişi içi olduğu ve yavaş çekim doğrulaması anlatılır.
9. **Tavan etkisi:** Nesne–konum zorluğunun ön denemede ayarlanacağı cümlesi eklenir.
10. **Kaçırılan günler:** Modelde oturum sırası kullanılır, `gap_days` ortak değişkendir, süre sınırı 21 gündür.
11. **Yakının desteği:** Yakın yalnızca kurulum ve hatırlatmada yardım eder. Uygulama "tek başınıza mı yaptınız?" diye sorar.
12. **Tablo 1:** Deneme sayıları ve süreler bu belgeye göre güncellenir.
13. **Sabit saat:** Oturumlar her gün yaklaşık aynı saatte yapılır.
14. **SUS:** Araştırmacı soruları sesli okur ve yanıtları panelden girer.
15. **Ön çalışma:** Gerçek duruma göre yeniden yazılır (eski prototip ve bu araştırma sürümü).
16. **Risk tablosu:**
    - iPhone dağıtım riski kaldırılır, çünkü geliştirici hesabı mevcut.
    - Yeni riskler eklenir: zamanlama doğrulamasının kötü çıkması, sunucu arızası/yedek, mağaza onayında gecikme.
17. **Araştırma olanakları:** Türkiye'de barındırılan VPS, alan adı, Apple ve Google geliştirici hesapları eklenir.
18. **Lisans:** Yaygın etki bölümünde açık kaynak lisansın adı (MIT) belirtilir.

## 20. Kararlar ve açık sorular

### Adım 4 güncellemesi (26 Aralık 2026)

Katılımcılarla çalışma yapılmadığı için (Bölüm 2.2) **SUS formu ve `sus_responses` tablosu kapsamdan çıktı.** Bu belgede SUS'tan söz eden yerler (Bölüm 2.1 madde 3, Bölüm 6, Bölüm 11.2, Bölüm 12 madde 5 ve 7) bu notla birlikte okunmalıdır: panelde SUS girişi yoktur, dışa aktarımda SUS dosyası yoktur. Ayrıntılar: [Adım 4 kısa tasarım notu](2026-12-26-adim-4-panel-design.md).

**Demo verisi ayrı bir kurulumda tutulmaz.** Bölüm 15'teki `demo-hatirla` DNS kaydı ve Bölüm 16.6'daki ayrı kurulum ile 20 sahte katılımcı bu notla birlikte okunmalıdır: üç simüle örnek katılımcı aynı kurulumda `is_demo` alanıyla işaretlenir ve panelde, raporda, PDF'te ve dışa aktarımda "Örnek (simüle) veri" olarak ayrılır (`create-demo`, `delete-demo`).

### Adım 5 güncellemesi (27 Aralık 2026)

Bölüm 13'teki analizler [Adım 5a planındaki](../plans/2026-12-27-adim-5a-analiz.md) kararlarla uygulandı. Bu belgeden ayrılan ya da burada yazmayan noktalar:

- **Ortak değişkenlere kaçırılan gün eklendi** (`gap_days − 1`; Bölüm 19 madde 10).
- **p değerleri t dağılımındandır**, serbestlik derecesi kişi sayısı − 2; küçük gruplarda daha temkinlidir.
- **d = 0,8**, raporda da gösterilen ölçülen doğrusal öğrenme eğiminin iki simüle grup arasındaki farkıdır.
- **Simüle grupların özellikleri varsayımdır**, literatürden ya da hastalardan gelmez.
- **İstatistik kitaplıkları sunucu imajına girmez**; analiz komutları geliştirme bilgisayarında çalışır (`server/README.md`).

### Adım 5b güncellemesi (27 Aralık 2026)

Ayrıntılar [Adım 5b planındadır](../plans/2026-12-27-adim-5b-dogrulama.md). Bu belgeden ayrılan noktalar:

- **Dağıtım yalnızca testtir:** TestFlight dahili test ve Play dahili test. Herkese açık yayın yoktur.
- **Yalnızca telefon:** iPad desteği kapatıldı; ölçümler tablette denenmedi.
- **Herkese açık gizlilik sayfası** (`/gizlilik`) eklendi. Metni, toplanan alanlarla testte karşılaştırılır.
- **Bölüm 14'teki şifreli disk ve gece yedeği sunucuda kurulu değildir.** Katılımcı verisi toplanmadığı için ertelendi; gizlilik sayfası bunları vaat etmez. Gerçek veri toplanacaksa önce bunlar kurulur.

### Belgeyi yazanın verdiği kararlar (kontrol et)
1. ~~Alt alan adı~~ → `hatirla.sudenurkazan.com.tr` (Sudenur onayladı)
2. MIT lisansı
3. Nesne görselleri için Noto Emoji
4. Paket kimliği `com.sudekazan.hatirla` (Sudenur'un seçtiği `hatırla`, Türkçe karakter kullanılamadığı için `hatirla` yazıldı)
5. Ubuntu 24.04
6. 21 günlük süre sınırı ve 2 saat sonra ikinci hatırlatma
7. Yarım oturumun sıra numarasını kullanması
8. Araştırmacı menüsüne giriş: köşeye 5 sn basılı tutma + PIN
9. 3 SS ayıklamasının katılımcı × görev × oturum içinde yapılması
10. Deneme sayıları, süreler ve zaman aşımları (Bölüm 8)
11. Android katılımcı dağıtımının APK ile yapılması
12. Cihazdaki verinin protokol bittikten 7 gün sonra silinmesi
13. Postgres için LUKS şifreli birim
15. ~~Demo verisinin ayrı bir kurulumda (`demo-hatirla` alt alan adı) tutulması~~ → aynı kurulumda `is_demo` işaretiyle (Adım 4 güncellemesi)
16. Seslendirme motoru: önce Piper, yetersizse bulut tabanlı Türkçe ses
14. Okuryazarlık ve MoCA konusunda (b) seçeneği (Bölüm 19, madde 3)

### Sudenur'un cevaplaması gerekenler
1. ~~Sunucunun işletim sistemi~~ → Bilinmiyor. Sunucu yeni ve boş olduğu için 1. adımda Ubuntu 24.04 ile yeniden kurulacak (cevaplandı).
2. ~~Uygulamanın telefonda görünen adı~~ → **Hatırla** (cevaplandı).
3. ~~App Store Connect kaydı~~ → Henüz yok. Paket kimliği `com.sudekazan.hatirla` (cevaplandı).
4. ~~Seslendirme~~ → Yapay sesle bir kez üretilecek (cevaplandı).
