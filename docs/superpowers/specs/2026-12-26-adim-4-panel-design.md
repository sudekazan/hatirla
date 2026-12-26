# Adım 4: Doktor paneli ve rapor — kısa tasarım notu

**Tarih:** 26 Aralık 2026
**Dayandığı belge:** [Araştırma sürümü tasarım belgesi](2026-12-12-arastirma-surumu-design.md) (Bölüm 2.1, 6, 8, 11.2, 12, 13, 14)
**Onay:** Sudenur, 26 Aralık 2026 ("devam et"; aşağıdaki **(kontrol et)** maddeleri için ayrıca bakılacak)

Bu not yalnızca bu konuşmada eklenen ya da değişen kararları yazar. Sayfaların listesi, rapor şablonu, erişim kuralları ve ölçümlerin tanımı ana belgededir (Bölüm 8 ve 12); burada tekrarlanmaz.

## Amaç ve kullanım

- Adım 4 sonunda doktor paneli ana belgedeki hâline gelir. Panelde şu akış baştan sona gösterilebilir: doktor katılımcı ekler, telefon QR ile kurulur, günler geçtikçe listede ilerleme görünür, 14 gün sonunda rapor ekranda ve PDF olarak çıkar.
- **Kullanım:** Katılımcılarla çalışma yapılmaz (26 Aralık 2026 kararı). Paneli Sudenur, danışmanı ve jüri görür. Gerçek veri yalnızca Sudenur'un test telefonlarından gelir; 14 günlük raporlar **simüle örnek katılımcılarla** gösterilir.
- **Başarı:** Jüri önünde panel açılır; bir örnek katılımcının raporu ekranda ve PDF'te tutarlı, okunur ve "tanı amaçlı değildir" uyarısıyla görünür. Yeni bir katılımcı panelden eklenip telefonla kurulabilir.

## Hedefler

**4a: Katılımcı yönetimi**
1. **Katılımcılar sayfası:** kod, durum, "oturum 6/14", uyum yüzdesi, son oturum tarihi. Oturum yapmayanlar işaretli. "Yeni katılımcı" düğmesi.
2. **Yeni katılımcı:** yaş, cinsiyet, eğitim yılı; grup ve MoCA isteğe bağlı. Sonuç sayfasında kod, QR ve araştırmacı PIN'i bir kez gösterilir ve yazdırılabilir.
3. **Katılımcı sayfası:** bilgiler, oturum listesi ve ayarlar (günlük saat, grup, MoCA), cihaz iptali, geri çekme. Kalıcı silme yalnızca yöneticidedir ve katılımcı kodu yazılarak onaylanır.
4. **Kullanıcılar (yalnızca yönetici):** hesap açma ve kapatma.
5. **Denetim kaydı:** `audit_log` tablosu. Rapor görüntüleme, PDF indirme, dışa aktarım, silme ve cihaz iptali yazılır.

**4b: Rapor ve veri**
6. **Ölçüm hesapları:** `server/analysis/` altında temizleme ve ölçümler (ana belge Bölüm 8 ve 13'teki `cleaning.py` ve `metrics.py`). Rapor bu kodu kullanır; Adım 5'teki analizler de aynı kodu kullanacak.
7. **Katılımcı raporu:** ana belgedeki beş bölüm, aynı şablonla ekranda ve PDF'te.
8. **Dışa aktarım (yalnızca yönetici):** CSV dosyaları içeren ZIP: katılımcılar, oturumlar, görev kayıtları, denemeler, hesaplanmış ölçümler. Kimlik bilgisi, PIN özeti ve cihaz anahtarı içermez.
9. **Örnek veri komutu:** sunucuda bir komut, 14 oturumu (oturum 0–15) dolu birkaç simüle katılımcı oluşturur.

## Anti-hedefler

- Raporda tanı, risk etiketi, "normal/anormal" ya da referans değer (ana belge 2.2 ve 2.3).
- Örnek (simüle) verinin gerçek veriymiş gibi görünmesi.
- Klinisyenin kendi oluşturmadığı bir katılımcıyı görebilmesi.
- PIN'in ya da cihaz anahtarının bir daha gösterilmesi, dışa aktarıma ya da kayıtlara girmesi.

## Yaklaşımlar

**14 günlük rapor için veri (seçilen: 1)**
1. **Simüle örnek katılımcılar (seçilen).** Bir komut, telefonun gönderdiği biçimde oturumlar üretir ve aynı kayıt yolundan veritabanına yazar. Hızlı ve tekrarlanabilir; birkaç farklı profil gösterilebilir. Veri gerçek değildir, bu yüzden her yerde "örnek veri" diye işaretlenir.
2. **Sudenur'un telefon verisi.** Tarih değiştirerek 14 oturum yapılır. Veri gerçektir, ama hazırlaması uzun sürer ve tek kişiyle sınırlıdır. Telefonla yapılan oturumlar panelde yine görünür; bu yol ayrıca kapalı değildir.

**Grafikler ve PDF (seçilen: 1, ana belgedeki seçim)**
1. **Sunucuda matplotlib ile SVG, WeasyPrint ile PDF (seçilen).** Ekrandaki sayfa ile PDF aynı HTML şablonundan çıkar. Tarayıcıda JavaScript gerekmez.
2. **Tarayıcıda bir JavaScript grafik kütüphanesi.** Etkileşimli olurdu, ama PDF için ikinci bir çizim yolu gerekir ve dışarıdan dosya yükleme eğilimi var.
3. **Elle yazılmış SVG.** Bağımlılık eklemez, ama eksenler, ölçekler ve okunurluk için çok kod gerekir.

**İşin bölünmesi (seçilen: 1)**
1. **4a sonra 4b (seçilen).** 4a, panelden katılımcı eklemeyi hemen kullanılabilir yapar (şu an sunucuda komutla ekleniyor). 4b rapor ve veri tarafıdır.
2. **Tek parça.** Plan çok uzun olur; Adım 3'teki gibi bölmek daha güvenli.

## Kararlar

- **SUS formu çıkarılır.** SUS katılımcıların doldurduğu bir kullanılabilirlik anketidir; katılımcı çalışması olmadığı için girilecek veri yoktur. `sus_responses` tablosu oluşturulmaz, dışa aktarımda SUS dosyası olmaz. Ana belgeye bir güncelleme notu eklenir (Bölüm 2.1 madde 3, Bölüm 6, 11.2, 12 madde 5 ve 7). **(kontrol et: öneri metni de bu yönde mi?)**
- **Oturum yapmayan işareti** **(kontrol et):** Durumu `active` olan bir katılımcının son oturumunun yerel tarihi bugünden en az 3 gün önceyse (yani dün ve evvelsi gün oturum yoksa) satır işaretlenir. Oturum 0'ı yapılmış ama oturum 1'i hiç başlamamış katılımcıda oturum 0'ın tarihi kullanılır.
- **Uyum yüzdesi** **(kontrol et):** tamamlanan günlük oturum sayısı (1–14) ÷ o güne kadar beklenen oturum sayısı. Beklenen sayı, oturum 1'in tarihinden bugüne geçen gün sayısı + 1'dir, en fazla 14. Oturum 1 yapılmamışsa uyum "—" gösterilir.
- **QR:** QR'ın içinde yalnızca katılımcı kodu yazar (telefondaki okuyucu bunu bekliyor). QR sunucuda üretilir (dışarıya istek yok).
- **PIN:** Yalnızca yeni katılımcı sonuç sayfasında bir kez gösterilir. Kaybolursa katılımcı sayfasında "Yeni PIN üret" düğmesi vardır; eski PIN geçersiz olur.
- **Örnek katılımcılar:**
  - Örnek katılımcı, veritabanında ayrı bir alanla (`is_demo`) işaretlenir. Listede, katılımcı sayfasında ve raporun üstünde (PDF dahil) "Örnek (simüle) veri" etiketi görünür.
  - Komut 3 katılımcı oluşturur: biri düzgün öğrenen, biri değişken tepki süreli, biri birkaç günü kaçıran. Profiller yalnızca görünüş içindir; tanı ya da grup iddiası taşımaz. **(kontrol et: sayı ve profiller)**
  - Dışa aktarımda `is_demo` sütunu bulunur; örnek katılımcılar ayrı bir seçenekle dışarıda bırakılabilir.
  - Örnek katılımcılar komutla toplu silinebilir.
- **Rapor:** Ölçümler her açılışta ham denemelerden hesaplanır (ana belge 11.2). Bölüm 8'deki çıktılar kullanılır; temizleme kuralları Bölüm 13'teki gibidir ve atılan deneme sayısı raporda yazar. Oturum 0'daki alıştırma denemeleri ölçümlere girmez.
- **Erişim:** Ana belgedeki gibi: `clinician` yalnızca kendi oluşturduğu katılımcıları görür, `admin` herkesi. Örnek katılımcılar komutu çalıştırırken verilen kullanıcıya ait olur.
- **Yeni bağımlılıklar** (sunucu): matplotlib, WeasyPrint, numpy ve bir QR kütüphanesi. Hepsi sunucunun içinde çalışır, dışarıya veri göndermez. WeasyPrint için Docker imajına gerekli sistem kütüphaneleri eklenir.
- **Yayına alma:** Her parçanın sonunda yeni imaj sunucuya Sudenur'la birlikte alınır. Sunucuda elle dosya değiştirilmez; sunucu ayarları kendi reposundan değişir. Veritabanı değişiklikleri Alembic göçüyle yapılır.

## Kapsam dışı

- Adım 5'teki istatistiksel analizler (karma model, ICC, ROC vb.) ve simülasyonun analizle doğrulanması. Örnek veri komutu Adım 5'te genişletilebilir.
- Katılımcıya sonuç gösterme, rapor üzerinde yorum ya da eşik.
- SUS ve şekil kopyalama.
- Panelde iki aşamalı giriş, parola sıfırlama e-postası (e-posta gönderimi yok).
- Mobil uygulamada değişiklik (gerekirse yalnızca küçük uyum düzeltmeleri).

## Planı yazana bırakılanlar

- Sayfaların adresleri, yerleşimi ve CSS'i (mevcut `panel.css` üzerine).
- Yeni kullanıcının ilk parolasının nasıl verileceği (yönetici belirler ve kullanıcıya kendisi iletir; sistem e-posta göndermez).
- Grafiklerin çizim ayrıntıları ve PDF sayfa düzeni.
- Simüle denemelerin sayısal dağılımları (tepki süreleri, doğruluklar), yeter ki ana belgedeki deneme sayılarına ve görev kurallarına uysun ve telefonun gönderdiği biçimle aynı olsun.
- 4a ve 4b planlarının görev bölümü.
