# Hatırla — mobil uygulama

Katılımcının telefonunda çalışan Flutter uygulaması (Android ve iOS).

- Kayıt (kod ya da QR), kurulum günü (bildirim, saat, ekran ölçümü, deneme turu) ve 14 günlük protokol
- Dört görev: nesne–konum, oklu dikkat, seçimli tepki süresi, uzamsal dizi
- İnternetsiz çalışma: oturumlar telefonda bekler, bağlantı gelince gönderilir
- Yazısız katılımcı ekranları, sesli yönergeler ([erişilebilirlik denetimi](../docs/validation/accessibility.md))
- PIN ile açılan araştırmacı menüsü (gönderim durumu, kayıt sayıları, zamanlama denemesi)

Sürüm hazırlama ve mağazaya yükleme: [docs/MAGAZA.md](../docs/MAGAZA.md).
Sunum sırası: [docs/DEMO.md](../docs/DEMO.md).

## Gerekenler

- Flutter 3.50 veya üstü (`flutter --version` ile kontrol edin)
- Android için Android Studio ve bir telefon ya da emülatör
- iOS için bir Mac ve Xcode

## İlk kurulum

```bash
cd mobile
flutter pub get
```

## Testleri çalıştırma

```bash
flutter analyze
flutter test
```

Tüm testler internetsiz çalışır; gerçek sunucuya bağlanmaz.

## Telefonda çalıştırma

Telefonu USB ile bağlayın (Android'de "USB hata ayıklama" açık olmalı), sonra:

```bash
flutter run
```

Uygulama varsayılan olarak üretim sunucusuna bağlanır. Kendi bilgisayarınızdaki
sunucuyu denemek için adresi `--dart-define` ile verin. Android emülatöründe
bilgisayarın adresi `10.0.2.2`'dir:

```bash
flutter run --dart-define=HATIRLA_API=http://10.0.2.2:8000/api/v1
```

Güvenlik için uygulama `http` adresini yalnızca hata ayıklama sürümünde ve yalnızca
`localhost`, `127.0.0.1` ve `10.0.2.2` için kabul eder; başka her adres `https` olmalıdır.
USB ile bağlı gerçek bir Android telefonu yerel sunucuya bağlamak için telefonun
8000 numaralı kapısını bilgisayara yönlendirin:

```bash
adb reverse tcp:8000 tcp:8000
```

```bash
flutter run --dart-define=HATIRLA_API=http://127.0.0.1:8000/api/v1
```

## Test katılımcısı oluşturma

Bu komut bir katılımcı oluşturur ve kodunu ile araştırmacı PIN'ini ekrana yazar.
Komutun biçimi sunucunun nasıl kurulduğuna bağlıdır.

Sunucu bu repodaki `deploy/` kılavuzuyla kurulduysa (servisin adı `app`),
`hatirla/deploy` klasöründe:

```bash
docker compose exec app python -m app.cli create-participant --created-by <panel-e-postası> --age 70 --sex K --education-years 8
```

Sunucu ortak bir compose dosyasıyla kurulduysa (servisin adı `hatirla`):

```bash
docker compose -f <compose-dosyası> exec hatirla python -m app.cli create-participant --created-by <panel-e-postası> --age 70 --sex K --education-years 8
```

Kod ve PIN'i bir kâğıda not edin; repoya, ekran görüntüsüne ya da mesaja koymayın.
Sunucu kurulumunun ayrıntıları için: [../deploy/KURULUM.md](../deploy/KURULUM.md)

## Uçtan uca test

`e2e/calistir.sh`, uygulamanın gerçek veri katmanını (telefondaki veritabanı, gönderim
kuyruğu, API istemcisi) bilgisayarda açılan gerçek sunucuya karşı çalıştırır. 16 oturum
gönderir; bu sırada 3 gün internet yoktur, bir oturumun cevabı kaybolur, bir oturumda
sunucu 503 verir. Sonra telefondaki ve sunucudaki kayıtları alan alan karşılaştırır,
panelden raporu, PDF'i ve dışa aktarımı açar.

Boş bir PostgreSQL veritabanı gerekir (adında `e2e` geçmelidir, **içi silinir**):

```bash
createdb hatirla_e2e
```

```bash
mobile/e2e/calistir.sh
```

## Telefon değiştirme

Katılımcı telefonunu değiştirirse eski telefonun kaydı sunucuda iptal edilir,
sonra yeni telefon aynı kodla kaydedilir:

```bash
docker compose -f <compose-dosyası> exec hatirla python -m app.cli revoke-device --code <katılımcı-kodu>
```

Eski telefon "araştırmacıyla iletişime geçin" ekranını gösterir. Yeni telefon,
sunucuya gönderilmiş oturumları bilir ve kaldığı yerden devam eder; kalibrasyon
yeniden yapılmaz.

Telefonun değiştirildiği gün, eski telefonda o günün oturumu yapılmışsa yeni
telefonda bir oturum daha açılabilir. Bu yüzden telefonu, o günün oturumundan
sonra değil, bir sonraki günün oturumundan önce değiştirmek daha iyidir.

## Sesli yönergeler

`assets/audio/` klasöründeki konuşma sesleri Piper ile `tr_TR-dfki-medium` sesiyle
üretilmiştir (lisansı: `assets/audio/LISANS.md`). `tone_correct.wav` ve
`tone_wrong.wav` konuşma değil, alıştırma tonlarıdır; `server/tools/generate_tones.py`
üretir. Yönerge metinleri `assets/audio/metinler.tr.txt` dosyasındadır. Gerçek sesleri
Piper (internetsiz çalışan, açık lisanslı bir metinden sese aracı) ile üretmek için:

1. Piper'ı kurun: `pip install piper-tts`
2. Türkçe bir ses modeli (`.onnx` ve `.onnx.json` dosyaları) indirin.
3. Sesleri üretin:

```bash
cd server
python -m tools.generate_audio --piper-model <model.onnx>
```

Kullandığınız modelin adını ve lisansını `assets/audio/LISANS.md` dosyasına yazın.

## Uygulama simgesi

Simge betikle üretilir; iOS ve Android boyutlarının hepsini yazar (`server/` klasöründen):

```bash
python -m tools.generate_icon --mobile ../mobile
```

## Klasörler

```
lib/core/           tarih ve saat yardımcıları
lib/protocol/       14 günlük protokol kuralları
lib/data/           telefondaki veritabanı, ayarlar, gönderim kuyruğu
lib/net/            sunucu ile konuşma
lib/enroll/         kod ya da QR ile kayıt
lib/setup/          bildirim izni, saat seçimi, kalibrasyon
lib/calibration/    ekran ve dokunma ölçümü
lib/tasks/          dört görev
lib/rt/             ekran ve dokunma zamanlaması
lib/stimuli/        uyaran setlerini okuma
lib/session/        ana ekran ve günlük oturum akışı
lib/notifications/  günlük hatırlatmalar
lib/audio/          sesli yönergeler
lib/researcher/     PIN ile açılan araştırmacı menüsü
test/               birim, ekran ve 14 günlük bütünleşik testler
e2e/                gerçek sunucuyla uçtan uca test
```
