# Sunum demosu

Amaç: jüriye uygulamanın telefondan rapora kadar çalıştığını yaklaşık 12 dakikada göstermek.
Bütün katılımcılar örnektir; gerçek kişi verisi kullanılmaz. Süreler tahmindir, provada ölçülüp düzeltilir.

**Kullanılacaklar**

- **A telefonu:** jüri önünde kaydolacak telefon
- **B telefonu:** kurulumu bir gün önce yapılmış telefon (kurulum günü günlük oturum açılmaz)
- Panelin açık olduğu bilgisayar

## Bir gün önce

- [ ] İki telefonda da aynı ve son sürüm kurulu. TestFlight sürümünün süresi dolmamış.
- [ ] İki telefonda da tarih ve saat otomatik.
- [ ] **B telefonu:** panelde yeni katılımcı oluşturun, QR'ı okutun, kurulumu sonuna kadar yapın.
- [ ] **A telefonu:** araştırmacı menüsünden **Bu telefondaki kaydı sil**. Kod ekranı görünmeli.
- [ ] Panelde "Örnek (simüle) veri" etiketli üç katılımcı var; birinin raporu ve PDF'i açılıyor.
- [ ] Simüle analiz sayfasını bilgisayarda üretin (`server` klasöründe, sanal ortam açıkken):

```bash
python -m analysis.run sim --out sonuc
```

- [ ] Yedekler bilgisayarda, internetsiz açılıyor: örnek katılımcının PDF'i, `sonuc/sonuclar.html`,
      uygulamanın ekran kaydı (kayıt, bir görev, oturum sonu).

## Bir saat önce

- [ ] Telefonlar şarjlı, ses açık, "rahatsız etmeyin" açık, ekran parlaklığı yüksek.
- [ ] Telefonlar ve bilgisayar internette (okul ağı olmazsa telefondan bağlantı).
- [ ] Panele giriş yapılmış. Oturumun süresi dolabilir; sunumdan hemen önce sayfayı yenileyin.
- [ ] Tarayıcıda ayrı sekmelerde: katılımcı listesi, örnek rapor, `sonuclar.html`.
- [ ] B telefonunda bugünün oturumu **başlatılmamış**.

## Sunum sırası

| Süre | Ne yapılır | Ne söylenir |
|---|---|---|
| 1 dk | Panelde **Yeni katılımcı**: yaş, cinsiyet, eğitim yılı | Ad ve kimlik bilgisi yok; yalnızca rastgele kod |
| 1 dk | A telefonuyla QR okutulur | Kod bir telefona bağlanır; panelden iptal edilebilir |
| 4 dk | A telefonunda kurulum: bildirim izni, saat, ekran ölçümü, deneme turu (dört görev) | Yazısız ve sesli; okuma bilmeyen biri de yapabilir |
| 1 dk | Panelde katılımcı sayfası yenilenir | Kurulum oturumu ve deneme sayısı göründü |
| 2 dk | B telefonunda günlük oturum başlatılır, sorular ve ilk görev gösterilir | Evde günde yaklaşık 5 dakika; internet yoksa telefonda bekler |
| 2 dk | Örnek katılımcının raporu ve PDF'i | Öğrenme eğrisi ve tepki süresi değişkenliği; rapor tanı koymaz |
| 1 dk | `sonuclar.html` | İki grup **simüledir**; bu sayfa hastalar hakkında değil, analiz kodunun doğruluğu hakkında bilgi verir |

Süre azsa B telefonu atlanır. Oturum ortada bırakılabilir; veri bozulmaz.

## Bir şey ters giderse

| Sorun | Yapılacak |
|---|---|
| İnternet yok | Ekran kaydını, PDF'i ve `sonuclar.html` dosyasını açın. B telefonunda oturum internetsiz de çalışır; bunu özellik olarak gösterin. |
| QR okunmuyor | Kodu elle yazın. |
| A telefonunda kurulum takılıyor | B telefonuyla devam edin. |
| Panel açılmıyor | PDF ve `sonuclar.html` ile devam edin; sunucuyu sunum sırasında onarmaya çalışmayın. |
| Ses çıkmıyor | Sessiz modu ve ses düzeyini kontrol edin. |

## Sonrasında

Önce telefon, sonra panel: panelden silinen katılımcının telefonu bekleyen oturumunu gönderemez ve kaydı silmez.

- [ ] İki telefonda da araştırmacı menüsünden **Bu telefondaki kaydı sil**.
- [ ] Panelde demo için açılan iki katılımcıyı **kalıcı olarak silin** (yönetici hesabıyla; onay için kod yazılır).
- [ ] Örnek (simüle) katılımcılar kalabilir.
