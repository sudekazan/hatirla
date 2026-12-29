# Hatırla sunucusu

Mobil uygulamanın API'si (`/api/v1`) ve hekim paneli (`/panel`) tek bir FastAPI uygulamasıdır. Veriler PostgreSQL 16'da tutulur, şema Alembic göçleriyle yönetilir.

Panel sayfaları: giriş, katılımcı listesi (ana sayfa), yeni katılımcı (kod, QR, PIN), katılımcı sayfası (ayarlar, cihaz iptali, geri çekme, yeni PIN, yöneticiye kalıcı silme), kullanıcılar (yalnızca yönetici), katılımcı raporu (ekran ve PDF) ve dışa aktarma (yalnızca yönetici). Panel işlemleri `audit_log` tablosuna yazılır.

Sunucuya kurulum için: [`deploy/KURULUM.md`](../deploy/KURULUM.md).

## Rapor, dışa aktarma ve örnek veri

- **Rapor:** `/panel/katilimci/<kod>/rapor` ve `/panel/katilimci/<kod>/rapor.pdf`. Ölçümler saklanmaz; her açılışta ham denemelerden `analysis/` paketiyle hesaplanır. Rapor yorum, eşik ya da referans değer içermez.
- **Dışa aktarma:** `/panel/disa-aktar`, CSV dosyalarından oluşan bir ZIP indirir. Sütunların açıklaması ZIP içindeki `OKUBENI.txt` dosyasındadır.
- **Örnek veri:** Raporu göstermek için 14 günü dolu üç simüle katılımcı oluşturulabilir. Her yerde "Örnek (simüle) veri" etiketiyle görünürler ve gerçek bir kişiyi temsil etmezler.

Örnek katılımcıları oluşturmak için (e-posta, örneklerin ait olacağı panel hesabınındır):

```bash
python -m app.cli create-demo --created-by doktor@example.org
```

Bütün örnek katılımcıları silmek için (gerçek katılımcılara dokunmaz):

```bash
python -m app.cli delete-demo
```

## İstatistiksel analiz

`analysis/` paketindeki komutlar sunucuda değil, geliştirme bilgisayarında çalışır; kitaplıkları sunucu imajında yoktur. Kurulum (`server/` klasöründe, sanal ortam açıkken):

```bash
pip install --require-hashes -r requirements-dev.txt
pip install --no-deps -e .
```

Panelden indirilen dışa aktarımı incelemek için (`--demo`: yalnızca örnek katılımcılar; bu seçenek yoksa örnekler dışarıda kalır):

```bash
python -m analysis.run zip hatirla-veri-20270220.zip --out sonuc
```

İki sahte grup (sağlıklı ve HBB gibi davranan 26'şar kişi) üretip incelemek için:

```bash
python -m analysis.run sim --out sonuc
```

Klasörde `sonuclar.html` (tarayıcıda açılır), `tablolar/` (CSV) ve `grafikler/` (PNG, 300 dpi) oluşur. Dolu bir klasörün üstüne yazılmaz. `tablolar/kisiler.csv` kişi düzeyinde veri içerir; klasör bu yüzden git'e eklenmez, elle de eklemeyin. Grup karşılaştırmaları her grupta en az 10, diğerleri toplam en az 10 kişi ister; yetmezse sayfada "Hesaplanmadı" ve nedeni yazar.

Paketin bilinen etkiyi bulduğunu, etki yokken uydurmadığını sınamak için (4 çekirdekte yaklaşık 15 dakika):

```bash
python -m analysis.verify --studies 1000 --jobs 4 --out sinama.md
```

Son sonuç: [`docs/validation/analysis-simulation.md`](../docs/validation/analysis-simulation.md).

## Geliştirme ortamı

Python 3.12 ya da daha yenisi gerekir.

### 1. Test veritabanını aç

Testler gerçek bir PostgreSQL'e karşı çalışır. **Test veritabanındaki her şey her test çalıştırmasında silinir**, bu yüzden başka bir veritabanını göstermeyin.

Docker varsa (depo kökünden):

```bash
docker compose -f deploy/docker-compose.dev.yml up -d
```

Docker yoksa yerel PostgreSQL 16 ile:

```bash
sudo -u postgres psql -c "CREATE ROLE hatirla LOGIN PASSWORD 'hatirla'" -c "CREATE DATABASE hatirla_test OWNER hatirla"
```

Bu parola yalnızca yerel test veritabanı içindir.

### 2. Paketleri kur

```bash
cd server
python3 -m venv .venv
. .venv/bin/activate
pip install --require-hashes -r requirements-dev.txt
pip install --no-deps -e .
```

PDF raporu için Pango kitaplıkları ve DejaVu yazı tipi gerekir (Docker imajında hazırdır):

```bash
sudo apt-get install -y --no-install-recommends libpango-1.0-0 libpangoft2-1.0-0 libharfbuzz-subset0 fonts-dejavu-core
```

Mac'te: `brew install pango`.

### Paket sürümleri

`pyproject.toml` en düşük sürümleri, kilit dosyaları ise kurulacak kesin sürümleri yazar. Docker imajı `requirements.txt`, testler ve geliştirme ortamı `requirements-dev.txt` kullanır. Paket eklenince ya da sürümler yenilenecekse ([uv](https://docs.astral.sh/uv/) gerekir):

```bash
uv pip compile pyproject.toml --upgrade --universal --python-version 3.12 --generate-hashes -o requirements.txt
uv pip compile pyproject.toml --upgrade --extra dev -c requirements.txt --universal --python-version 3.12 --generate-hashes -o requirements-dev.txt
```

Analiz sonucu etkilenebileceği için yenilemeden sonra testler çalıştırılır.

### 3. Testleri çalıştır

```bash
pytest -q
```

Test veritabanı farklı bir adresteyse:

```bash
HATIRLA_TEST_DATABASE_URL=postgresql+psycopg://kullanici:parola@sunucu:5432/veritabani pytest -q
```

## Ortam değişkenleri

| Değişken | Zorunlu | Varsayılan | Açıklama |
|---|---|---|---|
| `HATIRLA_DATABASE_URL` | evet | | Veritabanı adresi, ör. `postgresql+psycopg://kullanici:parola@db:5432/hatirla` |
| `HATIRLA_SECRET_KEY` | evet | | Panel çerezini imzalayan gizli anahtar, en az 32 karakter |
| `HATIRLA_MIN_APP_VERSION` | hayır | `0.0.0` | Kabul edilen en düşük uygulama sürümü, `1.2.3` biçiminde; daha eskisi 426 alır. Biçim yanlışsa uygulama açılmaz |
| `HATIRLA_ENROLL_RATE_LIMIT_PER_MINUTE` | hayır | `10` | Kayıt ucunda IP başına dakikada en fazla istek |
| `HATIRLA_LOGIN_RATE_LIMIT_PER_MINUTE` | hayır | `10` | Panel girişinde IP başına dakikada en fazla deneme |
| `HATIRLA_SESSION_MAX_AGE_SECONDS` | hayır | `28800` | Panel oturumunun süresi (saniye, 8 saat) |
| `HATIRLA_API_DOCS` | hayır | `false` | `true` ise `/api/docs` (Swagger) açılır. Swagger üçüncü taraf CDN'den betik yüklediği için yalnızca geliştirmede açın. Sözleşme her zaman `/api/openapi.json` adresindedir |
| `HATIRLA_TEST_DATABASE_URL` | yalnızca testler | `postgresql+psycopg://hatirla:hatirla@localhost:5432/hatirla_test` | Test veritabanı |
