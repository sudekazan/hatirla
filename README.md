# Hatırla

**60 yaş ve üzeri, tanı almamış kişilerin bilişsel performansındaki 14 günlük değişimi evde, günde yaklaşık 5 dakikalık testlerle ölçen araştırma uygulaması.**

> ⚠️ **Hatırla bir tanı aracı değildir.** Ölçümler henüz klinik olarak doğrulanmamıştır. Uygulama "risk yüksek/düşük" gibi bir yorum yapmaz ve katılımcıya sonuç göstermez.

## Durum

Bandırma Onyedi Eylül Üniversitesi Yazılım Mühendisliği bitirme projesi (Aralık 2026 – Mayıs 2027). Sunucu, mobil uygulama, dört görev, doktor paneli ve analiz paketi tamamlandı. Telefonlarda son deneme ve mağaza test sürümleri sürüyor; bitirme raporu ve sunum Mayıs'ta.

Bağlantılar: [gizlilik sayfası](https://hatirla.sudenurkazan.com.tr/gizlilik) · [tasarım belgesi](docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md) · [sunum sırası](docs/DEMO.md)

## Görünüm

![Uygulama ekranları: ana ekran, nesne–konum, oklu dikkat, seçimli tepki süresi, uzamsal dizi](docs/gorseller/uygulama.png)

Soldan sağa: ana ekran ve dört görev. Görevler okuma ya da rakam bilgisi gerektirmez, yönergeler seslidir. Sırasıyla ilişkisel belleği, seçici dikkati, işlem hızını ve görsel-uzamsal çalışma belleğini ölçerler.

![Doktor panelinde örnek katılımcının raporu](docs/gorseller/panel-rapor.png)

Doktor ya da araştırmacı panelde öğrenme eğrisini ve tepki süresi değişkenliğini görür, PDF indirir. Görseldeki katılımcı simüledir.

## Mimari

```
Katılımcının telefonu            Sunucu (Türkiye)
+-------------------+  HTTPS   +-----------------------------+
| Flutter uygulaması| -------> | Python (FastAPI)            |
| (iOS ve Android)  |          |  - mobil API                |
+-------------------+          |  - doktor paneli + PDF      |
                               |  - analiz paketi            |
Doktorun tarayıcısı   HTTPS    |           |                 |
+-------------------+ -------> |      PostgreSQL             |
| Web paneli        |          +-----------------------------+
+-------------------+
```

**Gizlilik:** Ad, T.C. kimlik numarası, telefon, e-posta, fotoğraf ve konum toplanmaz; her katılımcıya rastgele bir kod verilir. Kod ile kimliği eşleştiren liste bu sistemin dışında tutulur. Uygulama üçüncü taraf yapay zekâ, analitik ya da reklam servisi kullanmaz. Bu repoda katılımcı verisi yoktur.

## Üç zor karar

1. **İlk prototipi bırakıp baştan başlamak.** [Eski prototip](https://github.com/sudekazan/demans_on_teshis) okuma ve rakam bilgisi gerektiriyor, üçüncü taraf bir yapay zekâ servisi kullanıyordu.
2. **Tepki süresini kareden dokunuşa ölçmek.** Süre, uyaranın çizildiği karede başlar, parmak ekrana değince biter. İki telefonda yavaş çekim videoyla sınandı; sapmanın standart sapması 10,5 ms (Samsung) ve 5,2 ms (iPhone) çıktı ([ayrıntı](docs/validation/rt-slow-motion.md)).
3. **Risk yorumu yapmamak.** Klinik doğrulama ve referans değer yok. Rapor bu yüzden yalnızca ölçümü gösterir, eşik ya da yorum içermez.

Beş kararın kısa gerekçeleri: [docs/kararlar](docs/kararlar/README.md).

## Kurulum

| Parça | Klasör | Kılavuz |
|---|---|---|
| Mobil uygulama (Flutter) | `mobile/` | [mobile/README.md](mobile/README.md) |
| Sunucu, panel, analiz (Python 3.12) | `server/` | [server/README.md](server/README.md) |
| Yayın kurulumu | `deploy/` | [deploy/KURULUM.md](deploy/KURULUM.md) |
| Mağaza test sürümleri | `docs/` | [docs/MAGAZA.md](docs/MAGAZA.md) |

## Testler

```bash
cd server && pytest          # PostgreSQL gerekir
cd mobile && flutter test    # internetsiz çalışır
```

27 Aralık 2026'da GitHub'da 424 sunucu testi geçti. Sunucu testleri her gönderimde, mobil ve uçtan uca testler ilgili kod değişince GitHub'da yeniden çalışır. Uçtan uca test, uygulamanın veri katmanını gerçek sunucuya bağlar.

Analiz kodu 2.000 simüle çalışmayla sınandı: gruplar arasına konan farkı %87,4 oranında buldu, fark yokken %3,9 oranında yanlışlıkla "var" dedi ([ayrıntı](docs/validation/analysis-simulation.md)).

## Bilinen sınırlar

- Katılımcılarla çalışma yapılmaz; panelde ve sunumda örnek ve simüle veri gösterilir.
- Simülasyon analiz kodunun doğru çalıştığını gösterir, uygulamanın hastaları ayırt ettiğini göstermez.
- Ölçülen süreler gerçekte olandan ortalama 75–90 ms uzundur. Fark telefona göre değiştiği için analizde telefon modeli hesaba katılmalıdır.
- Ses düzeyi, gün ışığı ve büyük yazı gibi [elle bakılacak maddeler](docs/validation/accessibility.md) gerçek telefonda henüz denenmedi.

## Geliştirme yöntemi

Bu proje yapay zekâ aracı Claude ile geliştirildi. 29 Aralık 2026'da 111 commit'in 109'unda yazar "Claude"dur.

- **Kararlar:** Tasarım taslaklarını Claude yazdı, Sudenur Kazan okuyup onayladı. Uygulamanın adını ve yönergelerin yapay sesle bir kez üretilmesini Sudenur seçti.
- **Aracın yazdığı:** Kodun, testlerin ve belgelerin neredeyse tamamı. Sesli yönergeleri Sudenur kendi bilgisayarında üretti.
- **Doğrulama:** Otomatik testler, gerçek sunucuyla uçtan uca test, tepki süresi için iki telefonda yavaş çekim ve analiz için simülasyon.

## Lisans

[MIT](LICENSE) © 2026 Sudenur Kazan
