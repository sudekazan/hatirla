# 3. İnternet yokken ne oluyor?

**Karar:** Uygulama önce telefona yazar, sonra sunucuya gönderir. Günlük oturum internetsiz de yapılır.

**Neden?** Uygulama evde, 14 gün boyunca kullanılmak için tasarlandı. İnternet kesildi diye bir gün kaybolursa öğrenme eğrisinde boşluk oluşur. Verinin sessizce kaybolması bu projede başarısızlık sayılır.

**Nasıl çalışır?**

1. Her yanıt, oluştuğu anda telefondaki veritabanına yazılır.
2. Oturum bitince gönderim sırasına girer.
3. Gönderilemezse 1, 2, 4 dakika diye uzayan aralıklarla, en fazla 6 saatte bir yeniden denenir.
4. Her oturumun telefonda üretilen benzersiz bir numarası vardır. Aynı oturum ikinci kez gelirse sunucu yeni kayıt açmaz, eskisinin yerine yazar.

Dördüncü madde şunun için gerekli: sunucu kaydı alır ama "aldım" cevabı yolda kaybolursa telefon aynı oturumu yeniden gönderir.

**Nasıl sınandı?** Uçtan uca testte 16 oturum gönderilir. Bu sırada 3 gün internet yoktur, bir cevap kaybolur, sunucu bir kez hata verir. Sonunda telefondaki ve sunucudaki kayıtlar alan alan karşılaştırılır.

**Sınırı:** Sunucu bir oturumu kalıcı olarak reddederse veri telefonda kalır, ama kendiliğinden yeniden gönderilmez. Araştırmacı menüsünden elle yeniden denenebilir.

**Kaynak:** Tasarım belgesi, Bölüm 10; `mobile/lib/data/uploader.dart`; `server/app/services/sessions.py`; `mobile/e2e/`.
