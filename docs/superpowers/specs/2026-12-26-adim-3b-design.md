# Adım 3b: Kalan görevler, deneme turu ve yönergeler — kısa tasarım notu

**Tarih:** 26 Aralık 2026
**Dayandığı belgeler:** [Araştırma sürümü tasarım belgesi](2026-12-12-arastirma-surumu-design.md) (Bölüm 7.1, 7.2, 7.4, 8.0, 8.1, 8.4, 16.1), [Adım 3 kısa tasarım notu](2026-12-22-adim-3-gorevler-design.md), [Adım 3a planı](../plans/2026-12-22-adim-3a-gorevler.md) (kararlar 3, 4, 6, 7, 12, 13)
**Onay:** Sudenur, 26 Aralık 2026 ("Taslak uygun")

Bu not yalnızca bu konuşmada eklenen ya da değişen kararları yazar. Görevlerin kuralları (süreler, deneme sayıları, ilerleme kuralı, zaman aşımları, ızgara ve yerleşim) ana belgede ve 3a planındadır; burada tekrarlanmaz.

## Amaç ve kullanım

- Adım 3 sonunda günlük oturum ana belgedeki tam ölçüme dönüşür: ön sorular → nesne–konum → oklu dikkat → seçimli tepki → uzamsal dizi → bitiş sorusu.
- **Kullanım (26 Aralık 2026 kararı):** Katılımcılarla çalışma yapılmaz. Uygulamayı geliştirici, danışman ve jüri görür; bitirme sunumunda canlı gösterilir. Bu yüzden deneme turu ve yönergeler bir izleyicinin görevi ilk bakışta anlayacağı kadar açık olmalı, ama araştırmacıya yönelik ek ekranlar (sonuç ekranı, eşik, otomatik tekrar) yapılmaz.

## Kapsam

1. **Nesne–konum görevi** (ana belge 8.1): gecikmeli hatırlama (oturum 2–15), çalışma, anlık hatırlama. Oturum 1'de gecikmeli hatırlama yoktur.
2. **Uzamsal dizi görevi** (ana belge 8.4): 9 kare, 3a'daki yerleşim, ilerleme kuralı ve 120 sn sınırı.
3. **Oturum 15** (ana belge 7.4): yalnızca nesne–konum gecikmeli hatırlaması, ardından "Tüm görevler tamamlandı, teşekkür ederiz."
4. **Oturum 0 deneme turu** (ana belge 7.1 madde 6): kurulumda, kalibrasyondan sonra dört görevin kısa alıştırması, geri bildirim tonlarıyla.
5. **Uzun yönergeler** (ana belge 7.2): oturum 0 ve 1'de sesli yönerge ve hareket eden el simgesi.
6. **Nesne görselleri:** Noto Emoji (Apache-2.0); lisans repoda belirtilir.
7. **14 günlük bütünleşik test** (ana belge 16.1): sahte saatle oturum 0–15, ekranlardan geçerek.

## Yaklaşımlar (deneme turu)

1. **Tek geçiş + "Deneme turunu tekrarla" düğmesi (seçilen).** Alıştırmalar bir kez, geri bildirim tonlarıyla yapılır. Kurulum ekranındaki düğmeyle tur baştan alınabilir. Sunum için yeterli, en az ekran.
2. **Araştırmacı sonuç ekranı.** Her alıştırmadan sonra "8'de 5 doğru" ve Tekrarla/Devam. Gerçek katılımcılar için anlamlıydı; demo kullanımında gereksiz.
3. **Otomatik tekrar.** Belirli doğru sayısına ulaşana kadar tekrar. Sunumda akışı uzatır ve öngörülemez kılar.

## Kararlar

- **Deneme turu:**
  - Kurulum ekranında kalibrasyon bitince "Deneme turu" adımı açılır. Sıra günlük sırayla aynıdır: nesne–konum → oklu dikkat → seçimli tepki → uzamsal dizi.
  - Uzunluklar ve alıştırma nesneleri 3a planındaki gibidir (karar 3 ve 4; elma, kalem, saat, top). Uyaranlar `session_00.json`'dan gelir; uyaran sürümü `v1` değişmez.
  - Denemeler `phase='practice'` ile kaydedilir ve oturum 0 ile birlikte gönderilir.
  - "Deneme turunu tekrarla" turu baştan başlatır; yeni koşu ayrı görev kaydı olarak eklenir.
  - Kurulum, deneme turu yapılmadan da bitirilebilir. Tur atlanırsa bir uyarı gösterilmez; bu bir demo kullanımıdır.
- **Geri bildirim tonları (yalnızca alıştırma):** Bir "doğru" ve bir "yanlış" tonu, konuşma değil kısa sentez ses (yaklaşık 200–300 ms). Repodaki bir betikle üretilir, Piper gerekmez. Nesne–konumda her yerleştirmeden sonra, uzamsal dizide her dizinin sonunda, iki seçimli görevde her yanıttan sonra çalar. Zaman aşımı yanlış sayılır. Test denemelerinde ton yoktur (ana belge 8.0).
- **Yönergeler:**
  - Oturum 0 ve 1'de her görevden önce **uzun yönerge ekranı** gelir: uzun sesli anlatım, ardından bir kez oynayan el gösterimi, "tekrar dinle" ve Başla. Oturum 2–15'te 3a'daki kısa giriş ekranı kalır.
  - El gösterimi, görevin gerçek ekranının küçük bir örneği üzerinde hareket eden bir el simgesidir. Uyaran ve el, gerçek görevdeki gibi animasyonsuz belirmez; burada hareket bilerek vardır, çünkü bu bir anlatımdır, ölçüm değildir.
    - Oklu dikkat: bir uyumsuz örnek (`→ → ← → →`). El önce ortadaki oka gider, ok vurgulanır, sonra el soldaki düğmeye dokunur.
    - Seçimli tepki: daire sağda belirir, el sağ düğmeye dokunur.
    - Nesne–konum: bir nesne kendi hücresinde görünür ve kaybolur; sonra üstte sorulur, el o hücreye dokunur.
    - Uzamsal dizi: iki kare sırayla yanar, el aynı sırayla dokunur.
  - Yönerge metinleri `metinler.tr.txt`'ye eklenir. Metinleri Claude yazar, Sudenur onaylar ve Mac'inde Piper `tr_TR-dfki-medium` ile üretir (Adım 2'deki gibi). Onaylanana kadar yer tutucu sesler kullanılır.
- **Oturum 15:** Ana ekrandaki Başla düğmesiyle açılır, yalnızca gecikmeli hatırlama yapılır, ardından teşekkür ekranı gelir ve protokol biter.
- **Nesne görselleri:** 8 asıl ve 4 alıştırma nesnesi için Noto Emoji görselleri, PNG olarak `mobile/assets/` altına konur ve lisans dosyası eklenir. Çaydanlık 🫖, fincan ☕, nazar boncuğu 🧿, anahtar 🔑, gözlük 👓, şemsiye ☂️, tespih 📿, ekmek 🍞; elma 🍎, kalem ✏️, saat 🕰️, top ⚽. Seçilen görseller Sudenur'a gösterilir.
- **Sunucu:** Değişiklik beklenmiyor. Görev adları (`object_location`, `spatial_span`) ve aşamalar (`practice`, `study`, `immediate_recall`, `delayed_recall`) Adım 1'den beri tanımlı.

## Kapsam dışı

- Araştırmacıya alıştırma sonucu gösteren ekran, başarı eşiği, otomatik tekrar.
- Şekil kopyalama görevi (P2, Adım 5'te zaman kalırsa).
- Uyaran setlerinde ya da görev zorluk ayarlarında değişiklik.

## Planı yazana bırakılanlar

- Görev ekranlarının kod yapısı; 3a'daki deneme döngüsü ve kesinti kuralının yeni görevlere nasıl uygulanacağı.
- El gösteriminin çizim ve zamanlama ayrıntıları.
- Tonların tam frekansı ve süresi.
- 14 günlük bütünleşik testin nasıl kurulacağı.
