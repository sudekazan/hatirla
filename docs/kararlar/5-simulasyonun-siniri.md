# 5. Simülasyon neyi kanıtlamıyor?

**Karar:** Simülasyon yalnızca analiz kodunun kontrolü olarak sunulur. Hastalar hakkında kanıt olarak kullanılmaz.

**Ne yapıldı?** Bilgisayarda, her birinde 52 sahte kişi olan 2.000 çalışma üretildi. 1.000 çalışmada iki grup arasına bilerek bir öğrenme farkı kondu, 1.000 çalışmada fark yoktu.

| | Sonuç | Hedef |
|---|---|---|
| Fark varken bulma | %87,4 | en az %80 |
| Fark yokken yanlışlıkla "var" deme | %3,9 | yaklaşık %5 |

**Neyi gösterir?** Analiz kodu, verinin içine konan farkı buluyor ve olmayan farkı nadiren uyduruyor.

**Neyi göstermez?**

- Uygulamanın hastaları sağlıklı kişilerden ayırt ettiğini.
- Gerçek hastalarda farkın bu büyüklükte olduğunu. Farkı biz seçtik; literatürden ya da hastalardan gelmiyor.
- Gerçek verinin bu kadar düzenli olacağını. Sahte kişiler modelin beklediği kurallara uyar.

**Neden yine de yapıldı?** Gerçek veride doğru cevap bilinmez, bu yüzden kodun hatası fark edilmeyebilir. Simülasyonda cevabı baştan biz koyduğumuz için kod sınanabilir.

**Kaynak:** [Simülasyon sonucu](../validation/analysis-simulation.md); tasarım belgesi, Bölüm 13.
