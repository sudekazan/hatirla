# Hatırla

**Dijital kısa testlerle bilişsel bozulma taraması — araştırma sürümü**

> ⚠️ **Hatırla bir tanı aracı değildir.** Ölçümler henüz klinik olarak doğrulanmamıştır. Uygulama "risk yüksek/düşük" gibi bir yorum yapmaz ve katılımcıya sonuç göstermez.

Bu repo, Bandırma Onyedi Eylül Üniversitesi Yazılım Mühendisliği Bölümü bitirme projesi kapsamında geliştirilmektedir.

## Ne yapar?

Hatırla, 60 yaş ve üzeri, **henüz tanı almamış** kişilerin evde **14 gün boyunca, günde yaklaşık 5 dakika** kullandığı bir mobil uygulamadır. Uygulamadaki dört kısa görev okuma ya da rakam bilgisi gerektirmez. Yönergeler sesli ve görsel olarak verilir.

| Görev | Ölçtüğü alan |
|---|---|
| Nesne–konum eşleştirme | İlişkisel / epizodik bellek |
| Oklu dikkat | Seçici dikkat, dikkat dağıtıcıları bastırma |
| Seçimli tepki süresi | İşlem hızı |
| Uzamsal bellek dizisi | Görsel-uzamsal çalışma belleği |

Tek seferlik bir puan yerine kişinin 14 gün içindeki değişimi ölçülür:

- **Öğrenme eğrisi:** Kişi aynı görevi tekrarladıkça ne kadar gelişiyor?
- **Tepki süresi değişkenliği:** Tepkileri denemeden denemeye ne kadar tutarlı?

Uyku ve yorgunluk her oturumdan önce iki kısa soruyla kaydedilir.

**Sonuçları kim görür?** Doktor ya da araştırmacı, web panelinden katılımcının 14 günlük ölçümlerini ve grafiklerini görür ve PDF rapor olarak indirir. Rapor, "bu kişi ileri incelemeye gönderilmeli mi?" kararına yardımcı olmak içindir, tanı koymaz.

## Proje aşamaları

| Aşama | Zaman | İçerik |
|---|---|---|
| **Bitirme projesi** | Aralık 2026 – Mayıs 2027 | Uygulama, doktor paneli, analiz kodu ve teknik doğrulama |

Katılımcılarla çalışma yapılmaz. Uygulama geliştiricinin ve danışmanın telefonlarında denenir; panelde ve sunumda örnek ve simüle veri gösterilir.

## Durum ve yol haritası

| Adım | Zaman | İçerik | Durum |
|---|---|---|---|
| 0. Hazırlık | Aralık | Repo, tasarım belgesi, öneri metni revizyonu | Tamamlandı |
| 1. Sunucu temeli | Aralık – Ocak | Veri modeli, mobil API, panel girişi, sunucu kurulumu | Tamamlandı |
| 2. Mobil temel | Ocak | Kayıt, internetsiz çalışma, 14 günlük protokol, bildirim, ses, kalibrasyon | Tamamlandı |
| 3. Görevler | Şubat – Mart | Dört görev ve eşit zorlukta uyaran setleri | Tamamlandı |
| 4. Panel ve rapor | Mart – Nisan | Katılımcı listesi, rapor, PDF, dışa aktarım | Tamamlandı |
| 5. Analiz ve doğrulama | Nisan | Analiz paketi, zamanlama doğrulaması, uçtan uca test | Devam ediyor (telefonlarda son deneme ve mağaza test sürümleri kaldı) |
| 6. Teslim | Mayıs | Bitirme raporu, sunum | Planlandı |

Tüm ayrıntılar tasarım belgesindedir: [docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md](docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md)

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

Klasör yapısı:

```
mobile/    Flutter uygulaması (kurulum ve çalıştırma: mobile/README.md)
server/    Python sunucu, panel ve analiz paketi
deploy/    sunucu kurulum dosyaları
docs/      tasarım belgeleri, planlar, doğrulama sonuçları, mağaza ve demo kılavuzu
```

Sunucu kurulumu [deploy/KURULUM.md](deploy/KURULUM.md), mobil uygulama [mobile/README.md](mobile/README.md) dosyasındadır. Mağaza test sürümleri [docs/MAGAZA.md](docs/MAGAZA.md), sunum sırası [docs/DEMO.md](docs/DEMO.md) dosyasındadır.

## Gizlilik ilkeleri

- Ad, T.C. kimlik numarası, telefon, e-posta, fotoğraf ve konum **toplanmaz**. Her katılımcıya rastgele bir kod verilir.
- Kod ile kimliği eşleştiren liste sistemin ve bu reponun dışında, danışman sorumluluğunda tutulur.
- Veriler Türkiye'deki bir sunucuda saklanır, aktarım HTTPS ile şifrelenir.
- Üçüncü taraf yapay zekâ, analitik ya da reklam servisi kullanılmaz.
- Bu repoda hiçbir katılımcı verisi bulunmaz.
- Toplanan her bilgi uygulamanın [gizlilik sayfasında](https://hatirla.sudenurkazan.com.tr/gizlilik) yazar.

## Eski prototip

Projenin ilk prototipi [sudekazan/demans_on_teshis](https://github.com/sudekazan/demans_on_teshis) reposunda arşivlenmiştir. O prototip okuma ve rakam bilgisi gerektiren görevler ve üçüncü taraf bir yapay zekâ servisi kullandığı için bırakılmış, Hatırla bu tasarıma göre baştan geliştirilmektedir.

## Lisans

[MIT](LICENSE) © 2026 Sudenur Kazan
