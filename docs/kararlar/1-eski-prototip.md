# 1. Eski prototip neden bırakıldı?

**Karar:** İlk prototip ([demans_on_teshis](https://github.com/sudekazan/demans_on_teshis)) arşivlendi. Hatırla ayrı bir repoda sıfırdan yazıldı, eski koddan hiçbir şey taşınmadı.

**Neden?**

- Eski görevler okuma ve rakam bilgisi istiyordu. Böyle bir testte düşük sonuç, bellekten değil okuma zorluğundan da kaynaklanabilir.
- Üçüncü taraf bir yapay zekâ servisi kullanıyordu. Yeni tasarımda verinin Türkiye dışına ya da üçüncü bir tarafa gitmesi başarısızlık sayılır.

**Neden eskisi düzeltilmedi?** İki sorun da temeldeydi: görevlerin kendisi ve verinin gittiği yer. Sunucu da değişti. Node.js, MongoDB ve ayrı bir Python servisi yerine tek bir Python sunucusu ve PostgreSQL seçildi; böylece panel, rapor ve analiz aynı kodu kullanıyor.

**Bedeli:** Çalışan bir prototip bırakıldı, uygulama ve sunucu yeniden yazıldı.

**Kaynak:** Tasarım belgesi, Bölüm 2.2, 2.3, 4 ve 17.
