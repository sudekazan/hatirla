# Adım 3: Görevler — kısa tasarım notu

**Tarih:** 22 Aralık 2026
**Dayandığı belge:** [Araştırma sürümü tasarım belgesi](2026-12-12-arastirma-surumu-design.md) (Bölüm 7, 8, 9, 16.4)
**Onay:** Sudenur, 22 Aralık 2026 ("Liste uygun, tasarım da uygun")

Bu not, ana tasarım belgesinin Adım 3 için verdiği kararlara yalnızca bu konuşmada eklenenleri yazar. Görevlerin kuralları (deneme sayıları, süreler, zaman aşımları, ekran düzeni) ana belgedeki gibidir ve burada tekrarlanmaz.

## Amaç

Günlük oturum şu an yalnızca sorulardan oluşuyor. Adım 3 sonunda oturum, ana belgedeki yaklaşık 5 dakikalık gerçek ölçüme dönüşür. Sıra şöyledir: ön sorular → nesne–konum → oklu dikkat → seçimli tepki → uzamsal dizi → bitiş sorusu. Bitirme projesinin asıl çıktısı bu ölçümdür. Tepki süresinin doğru ölçülmesi, görevlerin çalışmasından daha önemlidir.

## Yaklaşımlar

1. **İki parça (seçilen).**
   - 3a: Adım 2'den kalan önemli eksikler, uyaran üreticisi, seçimli tepki, yavaş çekim doğrulaması, oklu dikkat.
   - 3b: Uzamsal dizi, nesne–konum (oturum 15 dahil), oturum 0 deneme turu ve yönergeler, ekranlardan geçen 14 günlük test.
   - Her parçanın kendi planı ve sonunda kendi incelemesi olur.
   - Zamanlama altyapısı en basit görevde (seçimli tepki) doğrulanır. Diğer görevler ancak bundan sonra aynı altyapı üzerine kurulur.
2. **Tek büyük plan.** Altı haftalık iş tek planda olur. İnceleme en sonda yapılır; zamanlama hatası geç fark edilirse dört görevin hepsini etkiler.
3. **Her görev için ayrı plan.** Uyaran üreticisi ve görev altyapısı ortak olduğu için planlar birbirine sürekli dayanır. Yükü fazla, kazancı az.

## Kararlar

- **Nesneler (nesne–konum, 8 tane):** çaydanlık, fincan, nazar boncuğu, anahtar, gözlük, şemsiye, tespih, ekmek. Görseller Noto Emoji'den (Apache-2.0) alınır.
  - Sudenur'a tespih–nazar boncuğu ve çaydanlık–fincan benzerliği hatırlatıldı. Sudenur listeyi bu hâliyle onayladı.
  - Alıştırma nesneleri bu 8 nesneden farklıdır (3b'de seçilir).
- **Uyaran setleri:** `server/tools/generate_stimuli.py`, sabit tohumla, `mobile/assets/stimuli/v1/` altına JSON yazar. Kurallar ana belgedeki Bölüm 8.7'dedir; otomatik testle denetlenir. 3a'da setin tamamı (dört görev, oturum 0–15) üretilir. Böylece 3b'de uyaran sürümü değişmez.
- **Sunucu:** Değişiklik beklenmiyor. Görev adları ve aşamalar Adım 1'de tanımlandı. Bir değişiklik gerekirse plana ayrı bir görev olarak yazılır.
- **Sesler:** Yeni yönerge sesleri `metinler.tr.txt`'ye eklenir. Sudenur kendi Mac'inde Piper `tr_TR-dfki-medium` ile üretir, Adım 2'deki gibi.
- **Yavaş çekim doğrulaması (3a):** Sudenur iPhone'un yavaş çekim kaydıyla seçimli tepki görevini çeker. Videodaki kareler sayılarak uygulamanın ölçtüğü tepki süreleriyle karşılaştırılır. Gerekirse sonuç, kalibrasyondaki ölçüm yöntemini iyileştirmek için kullanılır.

## 3a'ya alınan Adım 2 eksikleri

1. **Veri göç yolu:** Uygulama güncellenince telefondaki veritabanı korunarak yeni yapıya geçer. Sürüm atlamaları da (1 → 3 gibi) desteklenir.
2. **Ekranın açık kalması:** Kalibrasyon ve kurulum ekranlarında da ekran kapanmaz. Oturum ekranında zaten var.
3. **Gece yarısı:** Gece yarısını geçen ve hâlâ süren oturum, uygulamaya dönülünce yanlışlıkla "yarım" olarak gönderilmez.
4. **21 günden sonra hatırlatma:** İnternet olmasa da süre sınırı geçince hatırlatmalar durur.
5. **Büyük gönderimlerde zaman aşımı:** Görevlerle birlikte bir oturumun verisi büyür. Gönderim zaman aşımı buna göre ayarlanır.
6. **Belge:** Telefon değiştirilen gün yeni telefonda ikinci bir oturum açılabildiği README'ye yazılır.

Diğer küçük eksikler sonraya bırakıldı: mağaza öncesi işler Adım 5'te; ekranlardan geçen 14 günlük test 3b'de; geri kalanlar ileride.

## Planı yazana bırakılanlar

- Görev ekranlarının kod yapısı ve ortak deneme döngüsünün nasıl kurulacağı.
- JSON şemasının ayrıntısı (ana belgedeki kuralları taşıdığı sürece).
- Yavaş çekim doğrulamasının adım adım yönergesi ve sonuçların hesaplanma biçimi.
- Eksiklerin nasıl giderileceği.
