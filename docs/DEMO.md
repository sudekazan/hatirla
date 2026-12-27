# Sunum demosu

Amaç: jüriye uygulamanın telefondan rapora kadar çalıştığını yaklaşık 12 dakikada göstermek.
Bütün katılımcılar örnektir; gerçek kişi verisi kullanılmaz. Süreler tahmindir, provada ölçülüp düzeltilir.

**Kullanılacaklar**

- **A telefonu:** jüri önünde kaydolacak telefon
- **B telefonu:** kurulumu bir gün önce yapılmış telefon (kurulum günü günlük oturum açılmaz)
- Panelin açık olduğu bilgisayar
- İki katılımcının araştırmacı PIN'leri (kâğıtta; jüriye gösterilmez)

**Araştırmacı menüsü nasıl açılır?** Menü yazısızdır ve görünmez: ana ekranın **sağ üst köşesine 5 saniye basılı tutun**, sonra araştırmacı PIN'ini yazın.
PIN yalnızca katılımcı oluşturulunca bir kez gösterilir; o anda not edin. Unutulduysa paneldeki katılımcı sayfasından
**Yeni PIN üret**, sonra telefonu internete bağlayıp uygulamayı yeniden açın.

## Bir gün önce

- [ ] İki telefonda da aynı ve son sürüm kurulu. TestFlight sürümünün süresi dolmamış.
- [ ] İki telefonda da tarih ve saat otomatik.
- [ ] **B telefonu:** panelde yeni katılımcı oluşturun, PIN'i not edin, QR'ı okutun, kurulumu
      **Kurulumu bitir** düğmesine kadar yapın.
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
| 1 dk | Panelde **Yeni katılımcı**: yaş, cinsiyet, eğitim yılı | Ad ve kimlik bilgisi yok; yalnızca rastgele kod (PIN'i not edin) |
| 1 dk | A telefonuyla QR okutulur | Kod bir telefona bağlanır; panelden iptal edilebilir |
| 4 dk | A telefonunda kurulum: bildirim izni, saat, ekran ölçümü, deneme turu (dört görev), **Kurulumu bitir** | Yazısız ve sesli; okuma bilmeyen biri de yapabilir |
| 1 dk | Panelde katılımcı sayfası yenilenir | Kurulum oturumu ve deneme sayısı göründü |
| 2 dk | B telefonunda günlük oturum başlatılır, sorular ve ilk görev gösterilir | Evde günde yaklaşık 5 dakika; internet yoksa telefonda bekler |
| 2 dk | Örnek katılımcının raporu ve PDF'i | Öğrenme eğrisi ve tepki süresi değişkenliği; rapor tanı koymaz |
| 1 dk | `sonuclar.html` | İki grup **simüledir**; bu sayfa hastalar hakkında değil, analiz kodunun doğruluğu hakkında bilgi verir |

Oturum, **Kurulumu bitir**'e basılmadan panelde görünmez. Süre azsa B telefonu atlanır.
B'deki oturumu sunumda yarıda bırakabilirsiniz; sunumdan sonra aynı gün bitirilir (aşağıda).

## Bir şey ters giderse

| Sorun | Yapılacak |
|---|---|
| İnternet yok | Ekran kaydını, PDF'i ve `sonuclar.html` dosyasını açın. B telefonunda oturum internetsiz de çalışır; bunu özellik olarak gösterin. |
| QR okunmuyor | Kodu elle yazın. |
| A telefonunda kurulum takılıyor | B telefonuyla devam edin. |
| Panel açılmıyor | PDF ve `sonuclar.html` ile devam edin; sunucuyu sunum sırasında onarmaya çalışmayın. |
| Ses çıkmıyor | Sessiz modu ve ses düzeyini kontrol edin. |

## Sonrasında

Sıra önemlidir. Panelden silinen katılımcının telefonu, bekleyen oturumunu artık gönderemez ve telefondaki kaydı silmez.

- [ ] B telefonunda yarım kalan oturumu **aynı gün sonuna kadar bitirin** (yaklaşık 5 dakika, internet açıkken).
      Bitmemiş oturum varken uygulama kaydı silmez.
- [ ] İki telefonda da araştırmacı menüsünden **Bu telefondaki kaydı sil**. Kod ekranı görünmeli.
      A telefonunda kurulum bitirilmediyse menü açılmaz: uygulamayı kaldırıp yeniden kurun.
- [ ] İki telefon da kod ekranına döndükten sonra panelde demo için açılan iki katılımcıyı **kalıcı olarak silin** (yönetici hesabıyla; onay için kod yazılır).
- [ ] Örnek (simüle) katılımcılar kalabilir.
