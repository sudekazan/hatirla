# 2. Tepki süresi nasıl ölçülüyor?

**Karar:** Süre, şeklin ekrana çizildiği karenin hemen ardından başlar ve parmak ekrana **değdiği** anda biter.

**Neden?**

- "Şekli göster" komutu ile şeklin çizilmesi arasında zaman geçer. Komut anından başlasaydık bu gecikme de kişinin süresine eklenirdi.
- Parmağın kalkmasını bekleseydik, parmağını ekranda uzun tutan kişi yavaş görünürdü.
- Başlangıç ve bitiş aynı saatle ölçülür. Bu saat telefonun tarih ve saat ayarından etkilenmez.

**Nasıl sınandı?** İki telefon yandan, saniyede 240 kare ile çekildi. Uygulamanın süreleri videodakilerle karşılaştırıldı.

| Telefon | Deneme | Ortalama fark | Farkın oynaklığı (standart sapma) |
|---|---|---|---|
| Samsung SM-S901E | 31 | +74,6 ms | 10,5 ms |
| iPhone (A13 yongalı) | 30 | +89,4 ms | 5,2 ms |

Uygulama süreyi olduğundan uzun ölçüyor. Oynaklık önceden konan sınırın (bir ekran karesi, 16,7 ms) altında kaldığı için yöntem değişmedi: fark hep benzer olduğundan aynı telefondaki günler karşılaştırılabilir.

**Sınırı:** Fark telefona göre değişir. Analizde telefon modeli hesaba katılmalıdır.

**Kaynak:** Tasarım belgesi, Bölüm 9; [yavaş çekim sonucu](../validation/rt-slow-motion.md); `mobile/lib/tasks/two_choice_task.dart`.
