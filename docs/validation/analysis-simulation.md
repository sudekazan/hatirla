# Analiz paketinin simülasyonla doğrulanması

Ana belge Bölüm 13 ve öneri metnindeki T4 hedefi için sonuç notu. **Buradaki bütün veriler simüledir; gerçek kişi yoktur.** Sonuç, analiz kodunun doğru çalıştığını gösterir; uygulamanın hastaları ayırt ettiğini göstermez.

## Ne yapıldı

- Tarih: 2026-12-27.
- Kod: `adim-5-analiz` dalı, `f7bdd0a`.
- Her çalışma için bilgisayarda 52 kişi üretildi: 26'sı "sağlıklı", 26'sı "HBB" gibi davranıyor. Herkesin 14 günlük bütün denemeleri telefonun gönderdiği biçimde üretildi ve panel raporundaki ölçüm koduyla (`metrics.py`) ölçüldü.
- 1000 çalışmada iki grup arasına öğrenme eğimi farkı (d = 0,8) kondu. 1000 çalışmada iki grup aynıydı.
- Her çalışmada tasarımdaki karma etkili model kuruldu; oturum × grup etkileşiminin p değeri 0,05'ten küçükse "fark bulundu" sayıldı.
- Geçme ölçütü hesaptan önce belirlendi (Adım 5a planı, karar 23) ve değiştirilmedi.

## Simüle grupların özellikleri (varsayım)

Bu değerler kodu sınamak için seçildi; literatürden ya da hastalardan gelmez.

| Özellik | Sağlıklı (ort. ± SS) | HBB farkı |
|---|---|---|
| Oturum 1'de anlık doğru olasılığı | 0,36 ± 0,07 | yok |
| Oturum 14'e kadar artış | 0,45 ± 0,15 | −0,197 |
| Oklu dikkat tepki süresi | 660 ± 60 ms | +40 ms |
| Tepki süresinin kişi içi standart sapması | 60 ± 15 ms | +25 ms |
| MoCA | 26 ± 2 | −4,5 |

Uyku ve yorgunluk doğru yanıtı ve tepki süresini etkiler. Kişilerin yaklaşık %10'u oturum 6–13 arasında bırakır; herkes 0–3 gün kaçırır. Artış farkı −0,197, grup başına 5000 kişilik ayrı bir simülasyonda ölçülen eğimde d = −0,798 verdi.

## Sonuç

Simüle veri: 1000 + 1000 çalışma (etkili + etkisiz), grup başına 26 kişi.

**Ölçüt tuttu.** Ölçüt: güç en az %80,0, yanlış pozitif oranı %3,5 – %6,5.

| | Sonuç | %95 güven aralığı | Hedef |
|---|---|---|---|
| Güç (öğrenme eğimi farkı, d = 0,8) | %87,4 | %85,2 – %89,3 | en az %80,0 |
| Yanlış pozitif oranı | %3,9 | %2,9 – %5,3 | yaklaşık %5 |

| Diğer etkiler | Sonuç |
|---|---|
| Oklu dikkat değişkenliğindeki grup farkını bulma | %95,0 |
| Aynı testte yanlış pozitif oranı | %4,7 |
| Yorgunluk katsayısının ortalaması (simülasyona konan: −0,096) | −0,094 |
| Çözülemeyen model | 0 |

## Yorum

- **Güç**, farkın gerçekten olduğu çalışmaların kaçında bulunduğudur. Bu sayı yalnızca yukarıdaki varsayımlar için geçerlidir; gerçek hastalarda fark daha küçük ya da daha büyük olabilir.
- **Yanlış pozitif oranı**, fark yokken "var" denen çalışmaların payıdır; 0,05 eşiğiyle %5 olması beklenir.
- **Yorgunluk katsayısı**, simülasyona konan etkinin modelle geri bulunduğunu gösterir.

## Sınırlılıklar

- Simüle kişiler modelin beklediği kurallara uyar. Gerçek veride öğrenme eğrisi, uç değerler ve eksik günler daha düzensizdir.
- İki grubun yaş ve eğitim dağılımı aynı alındı; grupların bu yönden ayrıldığı bir durum sınanmadı.
- Telefonlar arasındaki sabit gecikme farkı ([zamanlama doğrulaması](rt-slow-motion.md)) simülasyonda yoktur.

## Tekrarlamak için

`server/` klasöründe (kurulum: `server/README.md`):

```bash
python -m analysis.verify --studies 1000 --jobs 4 --out sinama.md
```

Tohumlar sabittir; aynı kod aynı sonucu verir.
