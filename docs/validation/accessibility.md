# Erişilebilirlik denetimi

Tasarım belgesi Bölüm 16.7'nin dört maddesi, katılımcının gördüğü bütün ekranlarda denetlendi.
Denetim otomatik testtir (`mobile/test/accessibility/`) ve her değişiklikte GitHub'da yeniden çalışır.
Ekranlar küçük bir telefon boyutunda (360×640 dp) ve sistemde en büyük yazı seçiliyken açılır.

## Ölçütler

| Bölüm 16.7 maddesi | Testte aranan |
|---|---|
| Anlamak için yazı okumak gerekmez | Katılımcı ekranında hiç yazı yok |
| Dokunma alanları yeterince büyük | Her düğme en az 72×72 dp, görev yanıt düğmeleri en az 96 dp, ızgara ve dizi kareleri en az 72 dp |
| Yüksek kontrast | Simge ve çerçevede en az 3:1, yazıda en az 4,5:1 (WCAG AA) |
| Her yönergenin sesi var | Ekran açılınca o ekranın yönergesi bir kez çalınır |

Ayrıca: dokunulan her öğenin ekran okuyucu için Türkçe bir adı vardır; hiçbir öğe ekranın dışına taşmaz.

## Ekranlar

| Ekran | Yazısız | Dokunma alanı | Kontrast | Ses |
|---|---|---|---|---|
| Ana ekran (başla) | uygun | uygun | uygun | uygun |
| Ana ekran (bugün tamam) | uygun | uygun | uygun | uygun |
| Uyku sorusu | uygun | **düzeltildi** | uygun | uygun |
| Yorgunluk sorusu | uygun | **düzeltildi** | uygun | uygun |
| Tek başına mı sorusu | uygun | uygun | uygun | uygun |
| Oturum sonu | uygun | dokunma yok | uygun | uygun |
| Çalışma bitti | uygun | **düzeltildi** (adı yoktu) | uygun | uygun |
| Araştırmacıyı arayın | uygun | **düzeltildi** (adı yoktu) | uygun | uygun |
| Kalibrasyon | uygun | uygun | uygun | uygun |
| Dört görevin tanıtımı (deneme turu ve günlük) | uygun | uygun | uygun | uygun |
| Dört görevin yanıt ekranı | uygun | uygun | uygun | ses tanıtımdadır |

## Bulunan ve düzeltilen eksikler

1. Uyku ve yorgunluk yüzleri 360 dp genişlikte 61,6 dp'ye düşüyordu. Artık ekranın bütün genişliğini
   paylaşırlar ve en az 72 dp olurlar.
2. "Çalışma bitti" ve "araştırmacıyı arayın" ekranlarında sesi tekrar çalan simgenin adı yoktu; "Tekrar dinle" oldu.
3. Yüzlerin adı "1"–"5" idi; ekran okuyucuda anlamlı olsun diye "Çok kötü … Çok iyi" ve
   "Hiç yorgun değil … Çok yorgun" oldu. Kaydedilen değerler (1–5) değişmedi.

Görevlerin uyaranları, süreleri ve yerleşimi değişmedi.

## Bilinçli istisnalar

- **Gizli köşe:** Araştırmacı menüsünü açar. Katılımcı bulmasın diye görünmez ve adı yoktur.
- **Ekran okuyucuyla görev yapmak:** Görevler görsel testlerdir; görme engelli bir kişi için uygun değildir.
- **Araştırmacı ekranları** (kayıt, kurulum, menü) yazılıdır. Katılımcı bu ekranları kullanmaz.
- **Kalibrasyon** ekranında "tekrar dinle" düğmesi yoktur; kurulum sırasında araştırmacı katılımcının yanındadır.
- 360 dp'den dar telefonlar denetlenmedi.

## Gerçek telefonda elle bakılacaklar

Otomatik test bunları göremez.

| Madde | iPhone | Samsung |
|---|---|---|
| Yönergeler normal ses düzeyinde anlaşılıyor | yapılmadı | yapılmadı |
| Gün ışığında simgeler seçiliyor | yapılmadı | yapılmadı |
| Sistemde en büyük yazı seçiliyken bütün ekranlar düzgün | yapılmadı | yapılmadı |
| Beş yüzün her birine ilk denemede dokunuluyor | yapılmadı | yapılmadı |
