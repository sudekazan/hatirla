# Tepki süresi ölçümünün yavaş çekimle doğrulanması

Ana belge 16.4 ve Adım 3a planı Görev 9 (Adım 6–10) için sonuç notu.

## Ne yapıldı

- Tarih: 2026-12-25.
- Uygulama sürümü: `adim-3a-gorevler` dalı, `9bead93`, `--release` derlemesi.
- Her telefonda araştırmacı menüsünden "Zamanlama denemesi (yavaş çekim)" açıldı. 32 deneme yapıldı; daire bir sağda bir solda, 800–1800 ms bekleme ile çıkar.
- Diğer telefon ekranı ve parmağı **yandan**, ekran hizasından 240 fps yavaş çekimle kaydetti.
- Uygulamanın ölçtüğü süreler (sonuç tablosu) videodan ya da ekran görüntüsünden okundu.
- Her deneme için iki kare bulundu:
  - **başlangıç**: dairenin ekranda ilk göründüğü kare;
  - **dokunma**: parmağın ekrana inip durduğu kare.
- Sapma = uygulamanın süresi − videodaki süre ((dokunma − başlangıç) × kare süresi). Hesap `server/tools/rt_validation.py` ile yapıldı.
- Videolar, kare tabloları ve CSV'ler repoya girmez.

| | Samsung ölçümü | iPhone ölçümü |
|---|---|---|
| Ölçülen telefon | Samsung SM-S901E, Android 16 | iPhone (A13 yongalı), iOS 27.2.1 |
| Çeken kamera | iPhone, ağır çekim | Samsung SM-S901E, ağır çekim |
| Video | 1920×1080, 240,37 fps özgün dosya | 1920×1080, 240 fps (dosyada 30 fps, 8 kat yavaşlatılmış) |
| Kare süresi | 4,16 ms | 4,17 ms |
| Ekran yenileme | ayar kayda alınmadı | 60 Hz |

iPhone videosunda kare süresi ayrıca denetlendi: uygulama süreleri ile daire görünme süreleri arasındaki eğim kare başına 4,15 ms çıktı (240 fps'te beklenen 4,17 ms).

## Sonuç

| Telefon | n | Ortalama sapma | Sapmanın standart sapması | En küçük / en büyük |
|---|---|---|---|---|
| Samsung SM-S901E | 31 | +74,6 ms | **10,5 ms** | +40,9 / +97,9 ms |
| iPhone | 30 | +89,4 ms | **5,2 ms** | +80,4 / +101,4 ms |

Karar 11'deki eşik bir ekran karesidir (60 Hz'de 16,7 ms). İki telefonda da sapmanın standart sapması bu eşiğin altında. **Ölçüm yöntemi değişmez** (`FrameTiming` tabanlı yönteme geçilmez).

## Yorum

- **Sabit fark.** Uygulama süreleri videodakinden ortalama 75–90 ms uzun. Bunun büyük kısmı dokunmatik ekranın dokunuşu bildirme gecikmesi ve görüntünün ekrana çıkma gecikmesidir. Fark her denemede hemen hemen aynı olduğu için aynı telefondaki kişi içi ve günler arası karşılaştırmaları bozmaz. Telefonlar arasında fark 15 ms kadar; analizde telefon modeli hesaba katılmalıdır.
- **iPhone'da süreler kare adımlı.** iPhone'daki süreler yaklaşık 16,7 ms'lik adımlarla dağılıyor (ör. 301,5 / 318,0 / 335,0 / 351,0). iOS dokunuşları ekran karesiyle birlikte bildiriyor. Bu, en fazla ±8 ms'lik bir yuvarlama demek ve standart sapmaya dahil.
- **Ekrandan kalkış ile karşılaştırma.** Dokunma karesi yerine "dairenin ekrandan kalktığı kare" alınınca:
  - iPhone: n=30, ortalama +12,2 ms, standart sapma 2,5 ms.
  - Samsung: n=31, ortalama +15,4 ms, standart sapma 22,5 ms. Samsung'daki yüksek değerin nedeni 2. ve 8. denemede dairenin dokunuştan yaklaşık 125 ms sonra kalkması. Bu bir görüntü takılmasıdır. Süre dokunuşun geldiği anda alındığı için ölçülen süreyi etkilemez; dokunmaya dayalı sonuçlar da bunu gösteriyor.

## Dışarıda bırakılan denemeler

- Samsung, 1. deneme: uygulamada "zaman aşımı" (yanıt verilmedi).
- iPhone, 28. ve 30. deneme (uygulama 84,4 ve 34,4 ms): parmak daire çıkmadan önce zaten düğmenin üstündeydi. Temas anı videodan belirlenemiyor.

## Yöntem notları (plandan farklar)

- Plan, kareleri QuickTime'da elle okumayı öngörüyordu. Bunun yerine kareler küçültülmüş videodan (640 piksel genişlik, tüm kareler korunarak) programla bulundu:
  - başlangıç: daire alanındaki koyu piksel sayısının yükseldiği ilk kare;
  - dokunma: daire kalkmadan önceki 40 kare içinde, parmak hareketinin (ten rengi alandaki değişimin) en yüksek noktasından sonra durduğu kare.
- Sonra her telefonda uç değerli denemeler kare şeritleriyle gözle denetlendi. Samsung'da 2. ve 14. denemede ilk arama aralığı (60 kare) yanlış kare seçmişti; 40 kareye daraltılınca düzeldi.
- Yukarıdan yapılan ilk Samsung çekiminde (n=23) sapmanın standart sapması 19,8 ms çıkmıştı. O açıdan parmağın ekrana değdiği an görülemiyordu. Bu yüzden çekim yandan yinelendi; yukarıdaki sonuçlar yandan çekime aittir.
- Dokunma anının videodan belirlenmesindeki belirsizlik birkaç karedir (yaklaşık 4–12 ms). Bu belirsizlik de standart sapmanın içindedir; gerçek ölçüm oynaklığı tablodakinden küçük ya da ona eşittir.
