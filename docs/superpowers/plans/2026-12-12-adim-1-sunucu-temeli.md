# Adım 1: Sunucu Temeli — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Hatırla sunucusunun temelini kurmak: veri modeli, mobil API (`/api/v1`), panel girişi ve sunucunun HTTPS ile kurulması için gereken dosyalar ve kılavuz.

**Mimari:** `server/` altında tek bir FastAPI uygulaması (Python paketi `app`) hem mobil API'yi hem de sunucunun ürettiği HTML paneli sunar. Veriler PostgreSQL 16'da tutulur, şema Alembic göçleriyle yönetilir. Üretimde Docker Compose üç servis çalıştırır: `caddy` (HTTPS), `app`, `db`. Testler gerçek bir PostgreSQL'e karşı çalışır.

**Teknoloji:** Python 3.12, FastAPI, SQLAlchemy 2, Alembic, psycopg 3, Pydantic 2 ve pydantic-settings, Jinja2, argon2-cffi, Starlette `SessionMiddleware` (itsdangerous), pytest ve httpx, Docker Compose, Caddy 2.

**Tasarım belgesi:** `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (Bölüm 5, 6, 7.1, 7.3, 10, 11, 12'nin 1. maddesi, 14, 15, 16.2, 16.8, 17)

## Kapsam

**Bu adımda yapılanlar:**
- Veri modeli: `users`, `participants`, `devices`, `sessions`, `task_runs`, `trials`, `calibration_results`.
- Mobil API: `POST /enroll`, `GET /me`, `POST /sessions`.
- Panel: giriş, çıkış, boş bir ana sayfa.
- Komut satırı: yönetici, kullanıcı ve katılımcı oluşturma, cihaz iptali. Adım 2'de telefon bu katılımcılarla kaydolacak.
- Dağıtım dosyaları, kurulum kılavuzu ve sunucuya HTTPS ile kurulum.

**Sonraki adımlara bırakılanlar:**
- Adım 4:
  - Panelin katılımcı sayfaları, rapor, PDF, SUS, dışa aktarım ve kullanıcı yönetimi.
  - `sus_responses` ve `audit_log` tabloları. Her tablo, onu ilk kullanan özellikle birlikte eklenir.
  - Rol bazlı erişim testleri. Bir araştırmacının başkasının katılımcısını görememesi gibi kurallar katılımcı sayfalarıyla birlikte Adım 4'te sınanır. Bu adımda yalnızca `require_admin` yardımcısı hazırlanır.
- P2: `drawing_points` tablosu.
- Adım 5:
  - Şifreli disk (LUKS) ve şifreli gece yedeği, demo kurulumuyla birlikte. Aşama 1'de gerçek katılımcı verisi olmadığı için bu adımda gerekmez. Gerçek veri gelmeden önce mutlaka kurulur.
  - Analiz paketi.

## Bu planın verdiği kararlar

Tasarım belgesinde açık bırakılan noktalar:
1. **Araştırmacı PIN'inin özeti:** PBKDF2-SHA256 ile alınır (100.000 tur, katılımcıya özel tuz). Biçimi: `pbkdf2_sha256$100000$<tuz_b64>$<özet_b64>`. Özet, kayıt ve `/me` cevabında cihaza da gönderilir. Böylece araştırmacı menüsü internet yokken de açılabilir. 4 haneli bir PIN zaten kolay tahmin edilir; PIN gizli bilgiyi değil yalnızca menüyü korur.
2. **Cihaz anahtarı:** 32 baytlık rastgele bir anahtardır (`secrets.token_urlsafe(32)`). Sunucuda SHA-256 özeti saklanır. Anahtar yüksek entropili olduğu için Argon2 gerekmez.
3. **Günlük saat:** Cihazda seçilir. Yalnızca seçildiği ya da değiştirildiği oturumun gönderiminde `daily_time` alanıyla gelir. Panelde değiştirilirse cihaz yeni değeri `/me` cevabından alır.
4. **Yeniden gönderim:** Aynı oturum tekrar gönderilirse o oturumun görev kayıtları ve denemeleri tamamen yenisiyle değiştirilir. Cihaz her seferinde oturumun tamamını gönderir.
5. **Sınırlar:**
   - Panel girişi: üst üste 5 hatalı denemede hesap 15 dakika kilitlenir.
   - Kayıt ucu: IP başına dakikada 10 istek.
   - Uygulama tek bir uvicorn süreciyle çalışır. Sınırlama bellekte tutulur ve bu çalışma için yeterlidir.
6. **Panel oturumu:** İmzalı çerez kullanılır (Starlette `SessionMiddleware`). Ayarları: çerez adı `hatirla_panel`, yolu `/panel`, `Secure`, `HttpOnly`, `SameSite=Strict`, süresi 8 saat. Her istekte kullanıcının hâlâ etkin olduğu veritabanından kontrol edilir.
7. **Seçenekli alanlar:** PostgreSQL ENUM yerine `String` ve adlandırılmış `CHECK` kısıtı kullanılır, çünkü göçleri daha kolaydır.
   - Cinsiyet: `K`/`E`.
   - Yaş: 18–120. Çalışmanın 60 yaş ölçütü panelde uyarı olarak eklenir (Adım 4). Veritabanı yalnızca yazım hatasını yakalar.
8. **Çalışma dalı:** `adim-1-sunucu`. `main`'e birleştirme Sudenur'un onayıyla yapılır.

## Genel kısıtlar

- Python ≥ 3.12. Docker imajı `python:3.12-slim`. PostgreSQL 16.
- Klasör, dosya ve paket adları ASCII'dir (`hatirla`, `app`). Kod tanımlayıcıları İngilizcedir. Panelde kullanıcıya görünen her metin Türkçedir ve `<html lang="tr">` kullanılır.
- Veritabanındaki değerler tasarım belgesindekiyle birebir aynıdır:
  - Roller: `admin`, `clinician`
  - Durumlar: `enrolled`, `active`, `completed`, `expired`, `withdrawn`
  - Gruplar: `saglikli`, `hbb`, `bilinmiyor`
  - Görevler: `object_location`, `flanker`, `choice_rt`, `spatial_span`, `calibration`, `shape_copy`
  - Aşamalar: `practice`, `warmup`, `test`, `study`, `immediate_recall`, `delayed_recall`
  - Platformlar: `ios`, `android`
- Katılımcı tablosunda **serbest metin alanı yoktur**. Ad, T.C. kimlik numarası, telefon, e-posta, fotoğraf ve konum hiçbir tabloda tutulmaz.
- Tüm zamanlar `timestamptz` olarak saklanır. API'deki tarih-saatler saat dilimi bilgisi içermek zorundadır (ISO 8601). Saat dilimi olmayan değer 422 ile reddedilir.
- Üçüncü taraf servis, analitik ya da hata raporlama kütüphanesi kullanılmaz.
- Repo herkese açıktır: `.env`, parola, anahtar, IP adresi ve e-posta repoya girmez. Örnek dosyalarda yalnızca `CHANGE_ME` gibi yer tutucular bulunur. Testlerde `example.org` adresleri kullanılır.
- API hataları `{"detail": {"code": "<kod>"}}` biçimindedir. Kodlar "API sözleşmesi" bölümündeki tablodadır. Doğrulama hataları FastAPI'nin standart 422 cevabıyla döner.
- Commit mesajları ASCII ve Türkçedir (ör. `Sunucu: veri modeli ve ilk goc`). Her mesaj şu iki satırla biter:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
  `Claude-Session: https://claude.ai/code/session_013HrZWMEvJHU1J2XYVqEdtb`
- Commit'ler `adim-1-sunucu` dalına gönderilir.

## İnceleme odağı

1. **Gece yarısına yakın oturum:** Türkiye saatiyle 00:30'da başlayan bir oturum, UTC'de önceki güne düşer. `local_date` cihazın gönderdiği gibi saklanmalı, `started_at` ise aynı anı göstermelidir. Görev 5'teki `test_near_midnight_local_date_preserved` testi bunu kontrol eder.
2. **Kodun farklı yazılması:** Araştırmacı kodu küçük harfle, boşlukla ya da tireyle girebilir (` k7m4-qx `). Kayıt yine başarılı olmalıdır. Görev 3'teki `test_normalize_code` ve Görev 4'teki `test_enroll_normalizes_code` bunu kontrol eder.
3. **İptal edilmiş cihazdan gönderim:** Telefon değiştirildikten sonra eski telefonda bekleyen gönderimler olabilir. Sunucu bunlara `invalid_token`'dan ayrı bir kodla (`device_revoked`, 401) cevap vermelidir. Böylece uygulama, verinin sessizce kaybolması yerine araştırmacıya durumu gösterebilir. Görev 4'teki `test_me_revoked_device` testi bunu kontrol eder.
4. **Aynı oturum sırasının farklı kimlikle gelmesi** (uygulama yeniden kurulduysa ya da iki telefon varsa): 409 `session_index_conflict` dönmeli. Mevcut veri değişmemeli ve 500 hatası oluşmamalı. Görev 5'teki `test_session_index_conflict` testi bunu kontrol eder.
5. **Panelde e-postanın büyük harfle yazılması ve kilidin süresinin dolması:** `Doktor@Example.org` ile giriş yapılabilmeli. 15 dakikalık kilit dolunca doğru parola tekrar kabul edilmeli. Görev 3'teki `test_authenticate_case_insensitive_email` ve `test_authenticate_lockout` testleri bunu kontrol eder.

## Dosya yapısı

```
server/
  pyproject.toml            bağımlılıklar, pytest ayarı
  README.md                 geliştirme ortamı ve testler (Türkçe)
  Dockerfile, .dockerignore
  alembic.ini
  migrations/env.py, script.py.mako, versions/0001_ilk_sema.py
  app/
    config.py               Settings, get_settings()
    db.py                   make_engine(), get_db()
    main.py                 create_app(): uygulamayı kurar, /healthz
    security.py             kod, PIN, cihaz anahtarı, parola özetleri
    ratelimit.py            SlidingWindowLimiter
    models/                 base.py, choices.py, user.py, participant.py, session.py
    services/               users.py, participants.py, sessions.py
    api/                    __init__.py (router), deps.py, schemas.py, enroll.py, sessions.py
    panel/                  __init__.py (router), auth.py, templates/, static/panel.css
    cli.py                  python -m app.cli ...
  tests/                    conftest.py, factories.py, test_*.py
deploy/
  docker-compose.yml        caddy + app + db (üretim)
  docker-compose.dev.yml    yalnızca db (yerel test)
  Caddyfile, .env.example, KURULUM.md
.github/workflows/server.yml
```

## API sözleşmesi (`/api/v1`)

Bu sözleşme Görev 4 ve 5'te uygulanır ve Adım 2'de mobil uygulama bu sözleşmeye göre yazılır. Alan açıklamaları Pydantic `Field(description=...)` ile OpenAPI'ye de yazılır (`/api/docs`).

**Her istek için kurallar:**
- `X-App-Version: MAJOR.MINOR.PATCH` başlığı zorunludur. Başlık yoksa, okunamıyorsa ya da `HATIRLA_MIN_APP_VERSION` değerinden küçükse cevap 426 `update_required` olur. Karşılaştırma sayısal yapılır (`1.10.0 > 1.9.0`).
- `/enroll` dışındaki uçlarda `Authorization: Bearer <device_token>` başlığı zorunludur.
- Gövdelerde bilinmeyen alan kabul edilmez (`extra="forbid"`).

| Uç nokta | Gövde | Başarılı cevap |
|---|---|---|
| `POST /enroll` | `{code, device_info: {platform, os_version, model, app_version, refresh_rate_hz?}}` | 200 `{device_token, participant_settings, completed_session_indices, server_time}` |
| `GET /me` | yok | 200 `{participant_settings, completed_session_indices, server_time}` |
| `POST /sessions` | Oturum gövdesi (aşağıda) | 200 `{session_id, trial_count}` |

`participant_settings` şu alanlardan oluşur:
- `status`
- `daily_time`: `"HH:MM"` ya da `null`
- `researcher_pin_hash`
- `session1_date`: `YYYY-MM-DD` ya da `null`

`completed_session_indices`, sunucuda kaydı olan oturum sıralarının artan listesidir.

**Hata kodları:**

| HTTP | `code` | Ne zaman |
|---|---|---|
| 401 | `invalid_token` | Anahtar yok ya da tanınmıyor |
| 401 | `device_revoked` | Anahtarın cihazı iptal edilmiş |
| 403 | `participant_withdrawn` | Geri çekilmiş katılımcı kaydolmaya ya da oturum göndermeye çalışıyor (`/me` yine çalışır) |
| 404 | `invalid_code` | Kod yok |
| 409 | `device_already_enrolled` | Katılımcının iptal edilmemiş bir cihazı var |
| 409 | `session_index_conflict` | Bu katılımcının bu sırada başka kimlikli bir oturumu var |
| 409 | `session_owned_by_other` | Oturum kimliği başka bir katılımcıya ait |
| 426 | `update_required` | Uygulama sürümü eski ya da başlık eksik |
| 429 | `rate_limited` | Kayıt ucunda sınır aşıldı |

**Oturum gövdesi:**

| Alan | Tür ve kural |
|---|---|
| `id` | UUID (cihazda üretilir) |
| `session_index` | tamsayı, 0–15 |
| `local_date` | tarih (cihazın takvim günü) |
| `started_at` | saat dilimli tarih-saat |
| `ended_at` | saat dilimli tarih-saat ya da `null`; `started_at`'ten önce olamaz |
| `tz_offset_minutes` | tamsayı, −720 ile 840 arası |
| `gap_days` | tamsayı ≥ 0 ya da `null` |
| `sleep`, `fatigue` | tamsayı, 1–5, ya da `null` |
| `alone` | mantıksal değer ya da `null` |
| `completed` | mantıksal değer |
| `stimulus_version` | metin, 1–16 karakter |
| `app_version` | metin, 1–32 karakter |
| `daily_time` | `"HH:MM"` ya da `null`. Yalnızca saat seçildiğinde ya da değiştiğinde gönderilir |
| `calibration` | `{refresh_rate_hz (1–1000), frame_interval_mean_ms, frame_interval_sd_ms, frame_interval_max_ms (≥0), frames_measured (≥1)}` ya da `null` |
| `task_runs` | liste, en fazla 12 öğe: `{task, set_id (1–64 karakter), started_at, ended_at?, interrupted=false, restarted=false, trials}` |
| `trials` | liste, en fazla 400 öğe: `{index (≥0, görev kaydı içinde benzersiz), phase, stimulus (nesne), response (nesne ya da null), correct (mantıksal ya da null), onset_ms, response_ms, rt_ms (≥0), raw_event_ms (her biri ondalıklı sayı ya da null), timed_out=false}` |

**Katılımcı durumuna etkisi:**
- Sıra numarası 1 ya da daha büyük bir oturum gelince `enrolled` durumu `active` olur.
- Sıra 1 geldiğinde `session1_date` boşsa `local_date` ile doldurulur.
- Sıra 15 `completed=true` olarak gelince durum `completed` olur.

---

### Task 1 (Görev 1): Sunucu iskeleti, ayarlar, sağlık ucu ve test altyapısı

**Dosyalar:**
- Oluştur:
  - `server/pyproject.toml`, `server/README.md`, `server/alembic.ini`
  - `server/migrations/env.py`, `server/migrations/script.py.mako`, `server/migrations/versions/.gitkeep`
  - `server/app/__init__.py`, `server/app/config.py`, `server/app/db.py`, `server/app/main.py`
  - `server/app/models/__init__.py`, `server/app/models/base.py`
  - `deploy/docker-compose.dev.yml`, `.github/workflows/server.yml`
- Test: `server/tests/conftest.py`, `server/tests/test_health.py`

**Arayüzler:**
- Üretir:
  - `Settings(BaseSettings)`, `env_prefix="HATIRLA_"`. Alanlar:
    - `database_url: str`
    - `secret_key: SecretStr` (en az 32 karakter, yoksa `ValidationError`)
    - `min_app_version: str = "0.0.0"`
    - `enroll_rate_limit_per_minute: int = 10`
    - `session_max_age_seconds: int = 28800`
  - `get_settings() -> Settings` (`lru_cache`)
  - `make_engine(url: str) -> Engine` (`pool_pre_ping=True`)
  - `get_db(request: Request) -> Iterator[Session]`: `request.app.state.sessionmaker`'dan oturum açar ve kapatır.
  - `create_app(settings: Settings | None = None) -> FastAPI`:
    - `app.state.settings`, `app.state.engine` ve `app.state.sessionmaker`'ı kurar.
    - OpenAPI: `docs_url="/api/docs"`, `openapi_url="/api/openapi.json"`, `redoc_url=None`.
  - `Base` (`app/models/base.py`): `DeclarativeBase`. `MetaData` şu adlandırma kuralını kullanır:
    - `ix_%(column_0_label)s`
    - `uq_%(table_name)s_%(column_0_name)s`
    - `ck_%(table_name)s_%(constraint_name)s`
    - `fk_%(table_name)s_%(column_0_name)s_%(referred_table_name)s`
    - `pk_%(table_name)s`
  - Test fikstürleri (`conftest.py`):
    - `settings`: test veritabanı ve `secret_key="test-" + "x" * 40`, `min_app_version="1.0.0"`, `enroll_rate_limit_per_minute=1000`
    - `engine` (oturum boyunca bir kez): `public` şemasını silip yeniden oluşturur, ardından `alembic upgrade head` çalıştırır
    - `db`: arka arkaya hazırlık yapmak için bir SQLAlchemy `Session`
    - `app`
    - `client`: `TestClient(app, base_url="https://testserver", follow_redirects=False, headers={"X-App-Version": "1.0.0"})`
    - Otomatik fikstür: her testten sonra `Base.metadata` içindeki tüm tabloları `TRUNCATE ... RESTART IDENTITY CASCADE` ile boşaltır.
  - Test veritabanının adresi `HATIRLA_TEST_DATABASE_URL` ortam değişkeninden alınır. Varsayılan: `postgresql+psycopg://hatirla:hatirla@localhost:5432/hatirla_test`.

- [ ] **Adım 1: `pyproject.toml` dosyasını yaz**

Proje adı `hatirla-server`, `requires-python = ">=3.12"`.

Bağımlılıklar (alt sınırlar):
- `fastapi>=0.115`
- `uvicorn[standard]>=0.30`
- `sqlalchemy>=2.0.30`
- `alembic>=1.13`
- `psycopg[binary]>=3.2`
- `pydantic>=2.8`
- `pydantic-settings>=2.4`
- `jinja2>=3.1`
- `python-multipart>=0.0.9`
- `itsdangerous>=2.2`
- `argon2-cffi>=23.1`

`dev` ekstraları: `pytest>=8`, `httpx>=0.27`.

Paketleme (setuptools):
- `[tool.setuptools.packages.find]`: `include = ["app*"]`
- `[tool.setuptools.package-data]`: `app = ["panel/templates/*.html", "panel/static/*"]`

Kod, şablon ve statik klasörleri `Path(__file__).parent` üzerinden bulur.

`[tool.pytest.ini_options]`: `testpaths = ["tests"]`.

- [ ] **Adım 2: Test veritabanını çalıştır ve paketleri kur**

`deploy/docker-compose.dev.yml`:
- Tek servis: `db`, imajı `postgres:16`.
- Ortam: `POSTGRES_USER=hatirla`, `POSTGRES_PASSWORD=hatirla`, `POSTGRES_DB=hatirla_test`.
- Bağlantı noktası: `127.0.0.1:5432:5432`.

Bu parola yalnızca yerel test içindir ve dosyada açıkça yazılır.

```bash
docker compose -f deploy/docker-compose.dev.yml up -d
```

Docker yoksa yerel PostgreSQL 16 kullanılır:
```bash
pg_ctlcluster 16 main start
```
```bash
su postgres -c "psql -c \"CREATE ROLE hatirla LOGIN PASSWORD 'hatirla'\" -c \"CREATE DATABASE hatirla_test OWNER hatirla\""
```
Paketleri kur:
```bash
cd server && python3 -m venv .venv && . .venv/bin/activate && pip install -e '.[dev]'
```

- [ ] **Adım 3: Başarısız testleri yaz** (`tests/test_health.py`)

```python
def test_healthz_ok(client):
    r = client.get("/healthz")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}

def test_healthz_db_down(settings):
    bad = settings.model_copy(update={"database_url": "postgresql+psycopg://hatirla:hatirla@127.0.0.1:1/yok"})
    with TestClient(create_app(bad), base_url="https://testserver") as c:
        r = c.get("/healthz")
    assert r.status_code == 503
    assert r.json() == {"status": "db_unavailable"}

def test_short_secret_key_rejected():
    with pytest.raises(ValidationError):
        Settings(database_url="postgresql+psycopg://x@y/z", secret_key="kisa")
```

- [ ] **Adım 4: Çalıştır, başarısız olduğunu gör**

Komut: `cd server && pytest -q`
Beklenen: FAIL (`app.main` ya da `create_app` bulunamadı).

- [ ] **Adım 5: Uygula**

- `config.py`, `db.py`, `main.py` ve `models/base.py` dosyalarını yukarıdaki arayüzlere göre yaz.
- `/healthz`: `SELECT 1` çalıştırır. Başarılıysa 200 `{"status":"ok"}`, veritabanına ulaşamazsa 503 `{"status":"db_unavailable"}` döner.
- `migrations/env.py`:
  - Adres önce `config.get_main_option("sqlalchemy.url")`'den, o boşsa `HATIRLA_DATABASE_URL` ortam değişkeninden alınır.
  - `target_metadata = Base.metadata`.
  - `import app.models` satırı, tüm modellerin kaydolması içindir.
- `alembic.ini`: `script_location = migrations`, `sqlalchemy.url` boş.

- [ ] **Adım 6: Çalıştır, geçtiğini gör**

Komut: `pytest -q`
Beklenen: `3 passed`.

- [ ] **Adım 7: Sürekli entegrasyon ve README**

`.github/workflows/server.yml`:
- Tetikleyici: `push` ve `pull_request`.
- `ubuntu-latest` üzerinde `postgres:16` servisi (`hatirla`/`hatirla`/`hatirla_test`, sağlık kontrolü `pg_isready`).
- Python 3.12 kurulur. Ardından `pip install -e 'server[dev]'` ve `cd server && pytest -q` çalıştırılır.

`server/README.md` dosyasına kısaca yazılacaklar (Türkçe):
- Test veritabanının nasıl açılacağı (Adım 2'deki iki yol)
- Paket kurulumu
- `pytest` komutu
- Ortam değişkenleri tablosu (`HATIRLA_*`)

- [ ] **Adım 8: Commit**

`adim-1-sunucu` dalı bu planla birlikte açıldı; çalışmaya o dalda devam edilir.

```bash
git add server deploy/docker-compose.dev.yml .github
git commit -m "Sunucu: iskelet, ayarlar, saglik ucu ve test altyapisi"
```

---

### Task 2 (Görev 2): Veri modeli ve ilk göç

**Dosyalar:**
- Oluştur:
  - `server/app/models/choices.py`, `server/app/models/user.py`, `server/app/models/participant.py`, `server/app/models/session.py`
  - `server/migrations/versions/0001_ilk_sema.py`
- Değiştir: `server/app/models/__init__.py` (tüm sınıfları dışa açar)
- Test: `server/tests/factories.py`, `server/tests/test_models.py`

**Arayüzler:**
- Tüketir: `Base` (Görev 1).
- Üretir:
  - `choices.py` (demetler): `ROLES`, `PARTICIPANT_STATUSES`, `GROUPS`, `SEXES = ("K", "E")`, `TASKS`, `PHASES`, `PLATFORMS`.
  - Modeller ve tablolar aşağıdaki tablodadır. `sessions` tablosunun sınıfı `StudySession`'dır, çünkü SQLAlchemy'nin `Session` adıyla çakışmasın.

| Sınıf / tablo | Sütunlar ve kısıtlar |
|---|---|
| `User` / `users` | `id` int pk; `email` String(254) benzersiz, küçük harf saklanır; `password_hash`; `role` (`ROLES` CHECK); `is_active` bool varsayılan true; `failed_login_count` int varsayılan 0; `locked_until` timestamptz null; `created_at` |
| `Participant` / `participants` | `id` uuid pk; `code` String(6) benzersiz; `created_by_id` → users (RESTRICT); `created_at`; `status` (CHECK, varsayılan `enrolled`); `age` (18–120 CHECK); `sex` (CHECK); `education_years` (0–30 CHECK); `group` (CHECK, varsayılan `bilinmiyor`); `moca_total` null (0–30 CHECK); `clinical_mci_diagnosis` bool null; `daily_time` time null; `researcher_pin_hash`; `session1_date` date null |
| `Device` / `devices` | `id` uuid pk; `participant_id` → participants (CASCADE); `token_hash` String(64) benzersiz; `platform` (CHECK); `os_version`; `model`; `app_version`; `refresh_rate_hz` double null; `enrolled_at`; `revoked_at` null; `last_seen_at` null. **Kısmi benzersiz dizin:** `participant_id` üzerinde, `WHERE revoked_at IS NULL` (`uq_devices_one_active`) |
| `StudySession` / `sessions` | `id` uuid pk (cihazdan gelir); `participant_id` → participants (CASCADE); `device_id` → devices (RESTRICT); `session_index` smallint (0–15 CHECK); benzersiz (`participant_id`, `session_index`); `local_date`; `started_at`; `ended_at` null; `tz_offset_minutes` smallint (−720–840 CHECK); `gap_days` null (≥0 CHECK); `sleep`, `fatigue` null (1–5 CHECK); `alone` null; `completed`; `stimulus_version`; `app_version`; `received_at`; `updated_at` |
| `TaskRun` / `task_runs` | `id` bigint identity pk; `session_id` → sessions (CASCADE); `task` (CHECK); `set_id`; `started_at`; `ended_at` null; `interrupted`; `restarted` |
| `Trial` / `trials` | `id` bigint identity pk; `task_run_id` → task_runs (CASCADE); `trial_index`; benzersiz (`task_run_id`, `trial_index`); `phase` (CHECK); `stimulus` JSONB; `response` JSONB null; `correct` null; `onset_ms`, `response_ms`, `rt_ms`, `raw_event_ms` double null; `timed_out` |
| `CalibrationResult` / `calibration_results` | `id` int pk; `session_id` → sessions (CASCADE) benzersiz; `refresh_rate_hz`; `frame_interval_mean_ms`; `frame_interval_sd_ms`; `frame_interval_max_ms`; `frames_measured` |

İlişkiler (ORM), `cascade="all, delete-orphan"` ile kurulur:
- `Participant.devices`, `Participant.sessions`
- `StudySession.task_runs` (`order_by` `TaskRun.id`), `StudySession.calibration`
- `TaskRun.trials` (`order_by` `Trial.trial_index`)

Tüm `*_at` sütunları `DateTime(timezone=True)`'dur. Sunucu tarafında varsayılanı `func.now()`'dur.

- Test yardımcıları (`tests/factories.py`): ORM'e doğrudan yazar ve hizmet katmanını kullanmaz.
  - `add_user(db, *, email="doktor@example.org", role="clinician", password_hash="x") -> User`
  - `add_participant(db, created_by, *, code="K7M4QX", status="enrolled", pin_hash="x") -> Participant`
  - `add_device(db, participant, *, token_hash=None, revoked=False) -> Device`
  - `add_session(db, participant, device, index, *, id=None) -> StudySession`

- [ ] **Adım 1: Başarısız testleri yaz** (`tests/test_models.py`)

```python
def test_migration_matches_models(engine):
    with engine.connect() as conn:
        assert compare_metadata(MigrationContext.configure(conn), Base.metadata) == []

def test_participant_code_unique(db): ...            # aynı kodla ikinci katılımcı → IntegrityError
def test_one_active_device_per_participant(db): ...  # iptal edilmemiş ikinci cihaz → IntegrityError;
                                                     # birincinin revoked_at'i doldurulunca ikinci eklenebilir
def test_session_index_unique_per_participant(db): ... # aynı katılımcı, aynı sıra, farklı id → IntegrityError

@pytest.mark.parametrize("field,value", [("sleep", 6), ("fatigue", 0), ("session_index", 16), ("tz_offset_minutes", 900)])
def test_session_check_constraints(db, field, value): ...  # → IntegrityError

@pytest.mark.parametrize("field,value", [("age", 17), ("sex", "X"), ("group", "mci"), ("moca_total", 31)])
def test_participant_check_constraints(db, field, value): ...  # → IntegrityError

def test_delete_participant_cascades(db):
    # bir katılımcı, cihaz, oturum, görev kaydı ve deneme oluşturulur, katılımcı silinir.
    # devices, sessions, task_runs, trials ve calibration_results tablolarında kayıt kalmamalı.
```

- [ ] **Adım 2: Çalıştır, başarısız olduğunu gör**

Komut: `pytest tests/test_models.py -q`
Beklenen: FAIL (modeller yok).

- [ ] **Adım 3: Modelleri yaz ve göçü üret**

Modelleri tablodaki gibi yaz. Ardından boş bir veritabanına karşı göçü üret:

```bash
HATIRLA_DATABASE_URL=postgresql+psycopg://hatirla:hatirla@localhost:5432/hatirla_test \
  alembic revision --autogenerate -m "ilk sema" --rev-id 0001
```

Üretilen dosyayı `versions/0001_ilk_sema.py` olarak adlandır ve oku. Dosyada şunlar bulunmalı:
- `CHECK` kısıtları
- `uq_devices_one_active` kısmi dizini (`postgresql_where`)
- `ON DELETE CASCADE`'ler

Eksik olanı elle ekle.

- [ ] **Adım 4: Çalıştır, geçtiğini gör**

Komut: `pytest -q`
Beklenen: tümü PASS. `test_migration_matches_models` boş fark dönmeli.

- [ ] **Adım 5: Commit**

```bash
git add server && git commit -m "Sunucu: veri modeli ve ilk goc"
```

---

### Task 3 (Görev 3): Güvenlik yardımcıları, hizmetler ve komut satırı

**Dosyalar:**
- Oluştur:
  - `server/app/security.py`
  - `server/app/services/__init__.py`, `server/app/services/users.py`, `server/app/services/participants.py`
  - `server/app/cli.py`
- Test: `server/tests/test_security.py`, `server/tests/test_services.py`, `server/tests/test_cli.py`

**Arayüzler:**
- Tüketir: modeller (Görev 2), `get_settings`, `make_engine` (Görev 1).
- Üretir:
  - `security.py`:
    - `CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"`, `CODE_LENGTH = 6`
    - `new_participant_code() -> str` (`secrets.choice`)
    - `normalize_code(raw: str) -> str`: boşluk ve `-` silinir, ASCII büyük harfe çevrilir
    - `new_pin() -> str`: 4 rakam
    - `hash_pin(pin: str) -> str`, `verify_pin(pin: str, encoded: str) -> bool`: "Bu planın verdiği kararlar" 1. maddedeki biçim; `hashlib.pbkdf2_hmac`, `hmac.compare_digest`
    - `new_device_token() -> str`; `hash_token(token: str) -> str` (SHA-256, onaltılık)
    - `hash_password(pw: str) -> str`, `verify_password(stored: str, pw: str) -> bool` (`argon2.PasswordHasher`, argon2id)
  - `services/users.py`:
    - `MAX_FAILED_LOGINS = 5`, `LOCK_MINUTES = 15`
    - `class AccountLocked(Exception)`, alanı `until: datetime`
    - `create_user(db, *, email: str, password: str, role: str) -> User`: e-postayı küçük harfe çevirir. Parola 12 karakterden kısaysa, rol geçersizse ya da e-posta zaten kayıtlıysa `ValueError` fırlatır.
    - `authenticate(db, email: str, password: str, *, now: datetime) -> User | None`:
      - E-posta büyük/küçük harfe duyarsız aranır.
      - Kilitliyse `AccountLocked` fırlatır.
      - Hatalı parolada sayaç artar. 5. hatada `locked_until = now + 15 dk` olur ve sayaç sıfırlanır.
      - Başarılı girişte sayaç ve kilit sıfırlanır.
      - Etkin olmayan kullanıcı için `None` döner.
  - `services/participants.py`:
    - `create_participant(db, *, created_by: User, age: int, sex: str, education_years: int, group: str = "bilinmiyor", moca_total: int | None = None) -> tuple[Participant, str]`: katılımcıyı ve düz PIN'i döner. Kod çakışırsa en fazla 5 kez yeni kod dener.
    - `get_by_code(db, raw_code: str) -> Participant | None`
    - `active_device(db, participant) -> Device | None`
    - `revoke_active_device(db, participant, *, now: datetime) -> Device | None`
    - `completed_session_indices(db, participant) -> list[int]`
  - `cli.py`: `main(argv: list[str] | None = None) -> int`. Ayarları `get_settings()`'den alır. Komutlar ve çıktıları:

| Komut | Başarılı çıktı (stdout) |
|---|---|
| `create-admin --email E [--password-stdin]` | `Yönetici oluşturuldu: E` |
| `create-user --email E --role {admin,clinician} [--password-stdin]` | `Kullanıcı oluşturuldu: E (rol)` |
| `create-participant --created-by E --age N --sex {K,E} --education-years N [--group G] [--moca N]` | iki satır: `Kod: XXXXXX` ve `PIN: 1234` |
| `revoke-device --code C` | `Cihaz iptal edildi.` (etkin cihaz yoksa `Etkin cihaz yok.` ve çıkış kodu 1) |

  - `--password-stdin` verilmezse parola `getpass` ile iki kez sorulur.
  - Hatalar stderr'e Türkçe yazılır ve çıkış kodu 2 olur.
  - `python -m app.cli` için `if __name__ == "__main__": sys.exit(main())`.

- [ ] **Adım 1: Başarısız testleri yaz**

`test_security.py`:
```python
def test_code_alphabet_and_length():
    codes = {new_participant_code() for _ in range(300)}
    assert all(len(c) == 6 and set(c) <= set(CODE_ALPHABET) for c in codes)
    assert not set("".join(codes)) & set("01IO")

def test_normalize_code():
    assert normalize_code(" k7m4-qx ") == "K7M4QX"

def test_pin_roundtrip():
    h = hash_pin("4821")
    assert h.startswith("pbkdf2_sha256$100000$")
    assert verify_pin("4821", h) and not verify_pin("4822", h)
    assert hash_pin("4821") != h            # tuz her seferinde farklı

def test_token_hash():
    t = new_device_token()
    assert len(t) >= 43 and hash_token(t) == hash_token(t) and len(hash_token(t)) == 64

def test_password_hash_is_argon2id():
    h = hash_password("uzun-bir-parola-123")
    assert h.startswith("$argon2id$") and verify_password(h, "uzun-bir-parola-123")
    assert not verify_password(h, "yanlis")
```

`test_services.py`:
```python
def test_create_participant_returns_pin(db): ...
    # PIN 4 rakam; verify_pin(pin, p.researcher_pin_hash) True; durum "enrolled"; kod alfabeye uygun
def test_create_participant_retries_on_code_collision(db, monkeypatch): ...
    # new_participant_code önce var olan kodu, sonra "ABCDEF" döner → katılımcının kodu "ABCDEF"
def test_create_user_rules(db): ...
    # e-posta küçük harfe çevrilir; 11 karakterlik parola → ValueError; aynı e-posta → ValueError
def test_authenticate_case_insensitive_email(db): ...
    # "doktor@example.org" ile oluşturulan kullanıcı "Doktor@Example.org" ile girebilir
def test_authenticate_lockout(db):
    now = datetime(2027, 1, 5, 10, 0, tzinfo=UTC)
    # 5 hatalı deneme → user.locked_until == now + 15 dk
    # kilitliyken doğru parola → AccountLocked
    # now + 15 dk + 1 sn'de doğru parola → kullanıcı döner, failed_login_count == 0
def test_inactive_user_cannot_authenticate(db): ...
def test_revoke_active_device(db): ...   # revoked_at dolar; tekrar çağrılınca None döner
```

`test_cli.py`: `monkeypatch.setenv` ile `HATIRLA_DATABASE_URL` ve `HATIRLA_SECRET_KEY` ayarlanır ve `get_settings.cache_clear()` çağrılır. Parola `sys.stdin`'e `io.StringIO` ile verilir.
```python
def test_create_admin_and_participant(capsys, monkeypatch): ...
    # create-admin → 0 ve "Yönetici oluşturuldu: admin@example.org"
    # create-participant --created-by admin@example.org ... → 0; çıktıda r"Kod: [A-Z2-9]{6}" ve r"PIN: \d{4}"
def test_create_participant_unknown_creator(capsys): ...   # → 2, stderr boş değil
def test_revoke_device_without_device(capsys): ...         # → 1, "Etkin cihaz yok."
```

- [ ] **Adım 2: Çalıştır, başarısız olduğunu gör**

Komut: `pytest tests/test_security.py tests/test_services.py tests/test_cli.py -q`
Beklenen: FAIL (modüller yok).

- [ ] **Adım 3: `security.py`, `services/` ve `cli.py` dosyalarını arayüzlere göre yaz** (komut satırı `argparse` kullanır)

- [ ] **Adım 4: Çalıştır, geçtiğini gör**

Komut: `pytest -q`
Beklenen: tümü PASS.

- [ ] **Adım 5: Commit**

```bash
git add server && git commit -m "Sunucu: guvenlik yardimcilari, hizmetler ve komut satiri"
```

---

### Task 4 (Görev 4): Mobil API — kayıt, yetkilendirme ve `/me`

**Dosyalar:**
- Oluştur:
  - `server/app/ratelimit.py`
  - `server/app/api/__init__.py`, `server/app/api/deps.py`, `server/app/api/schemas.py`, `server/app/api/enroll.py`
- Değiştir:
  - `server/app/main.py`: router'ı `/api/v1` önekiyle ekler; `app.state.enroll_limiter`'ı kurar.
  - `server/tests/factories.py`: `enroll(client, code="K7M4QX") -> str` ekler. Bu yardımcı `/enroll`'u çağırıp anahtarı döner.
- Test: `server/tests/test_ratelimit.py`, `server/tests/test_api_enroll.py`

**Arayüzler:**
- Tüketir: `services.participants.*`, `security.hash_token`, `security.new_device_token`.
- Üretir:
  - `SlidingWindowLimiter(limit: int, window_seconds: float, clock: Callable[[], float] = time.monotonic)`, `.hit(key: str) -> bool`: istek izinliyse `True` döner.
  - `api_error(status: int, code: str) -> HTTPException`
  - `parse_version(v: str) -> tuple[int, int, int]`: okunamazsa `ValueError`.
  - `require_app_version(request)`: router'a bağımlılık olarak eklenir; uygun değilse 426 döner.
  - `current_device(request, db) -> Device`: 401 hatalarını üretir ve `last_seen_at` alanını günceller.
  - `schemas.py`: `DeviceInfo`, `EnrollRequest`, `ParticipantSettings`, `EnrollResponse`, `MeResponse` (sözleşmedeki alanlar, `extra="forbid"`).
  - `build_participant_settings(p: Participant) -> ParticipantSettings`
- Kayıt ucunda sınırlamanın anahtarı `request.client.host`'tur. Üretimde uvicorn `--proxy-headers` ile çalıştığı için bu değer gerçek istemci IP'sidir (Görev 7).

- [ ] **Adım 1: Başarısız testleri yaz**

`test_ratelimit.py`:
```python
def test_sliding_window():
    t = [0.0]
    lim = SlidingWindowLimiter(2, 60, clock=lambda: t[0])
    assert lim.hit("a") and lim.hit("a") and not lim.hit("a")
    assert lim.hit("b")
    t[0] = 61.0
    assert lim.hit("a")
```

`test_api_enroll.py`. Her testte bir kullanıcı ve `K7M4QX` kodlu bir katılımcı `factories` ile hazırlanır. Gövde örneği:
`{"code": "K7M4QX", "device_info": {"platform": "android", "os_version": "14", "model": "Pixel 7", "app_version": "1.0.0", "refresh_rate_hz": 90.0}}`
```python
def test_enroll_success(client, db): ...
    # 200; device_token var; participant_settings == {"status": "enrolled", "daily_time": None,
    #   "researcher_pin_hash": p.researcher_pin_hash, "session1_date": None}
    # completed_session_indices == []; server_time şimdiden en fazla 5 sn farklı
    # veritabanında token_hash == hash_token(token) ve düz anahtar hiçbir sütunda yok
def test_enroll_normalizes_code(client, db): ...        # code=" k7m4-qx " → 200
def test_enroll_invalid_code(client, db): ...           # → 404, detail.code == "invalid_code"
def test_enroll_withdrawn(client, db): ...              # status withdrawn → 403 "participant_withdrawn"
def test_enroll_second_device(client, db): ...
    # ikinci kayıt → 409 "device_already_enrolled"
    # 0 ve 1 sıralı iki oturum add_session ile eklenir, revoke_active_device çağrılır
    # yeni kayıt → 200 ve completed_session_indices == [0, 1]
@pytest.mark.parametrize("header", [None, "0.9.9", "abc"])
def test_enroll_requires_app_version(app, header): ...  # → 426 "update_required"
def test_parse_version_numeric():
    assert parse_version("1.10.0") > parse_version("1.9.0")
def test_enroll_rate_limited(settings, db): ...
    # enroll_rate_limit_per_minute=2 olan bir uygulama: 3. istek → 429 "rate_limited"
def test_me_requires_valid_token(client, db): ...       # başlık yok ya da yanlış anahtar → 401 "invalid_token"
def test_me_revoked_device(client, db): ...             # kayıt + iptal → 401 "device_revoked"
def test_me_returns_settings(client, db): ...
    # daily_time 08:30 → "08:30"; status ve completed listesi doğru; cihazın last_seen_at'i dolu
def test_me_works_for_withdrawn(client, db): ...        # kayıttan sonra geri çekilen → 200, status "withdrawn"
```

- [ ] **Adım 2: Çalıştır, başarısız olduğunu gör**

Komut: `pytest tests/test_ratelimit.py tests/test_api_enroll.py -q`
Beklenen: FAIL.

- [ ] **Adım 3: Uygula**

Uç noktalar eşzamanlı (`def`) yazılır. Ayrıntılar:
- 401 cevaplarına `WWW-Authenticate: Bearer` başlığı eklenir.
- Kayıt tek bir veritabanı işleminde yapılır:
  1. Katılımcı satırı `with_for_update()` ile kilitlenir.
  2. Etkin cihaz kontrol edilir.
  3. Cihaz oluşturulur.
- Uç noktaların docstring'leri Türkçe yazılır.

- [ ] **Adım 4: Çalıştır, geçtiğini gör**

Komut: `pytest -q`
Beklenen: tümü PASS.

- [ ] **Adım 5: Commit**

```bash
git add server && git commit -m "Sunucu: mobil API kayit, yetkilendirme ve /me"
```

---

### Task 5 (Görev 5): Mobil API — oturum gönderimi

**Dosyalar:**
- Oluştur: `server/app/services/sessions.py`, `server/app/api/sessions.py`
- Değiştir:
  - `server/app/api/schemas.py`: `CalibrationIn`, `TrialIn`, `TaskRunIn`, `SessionUpload`, `SessionUploadResponse` eklenir.
  - `server/app/api/__init__.py`
  - `server/tests/factories.py`: `session_payload(index=1, **overrides) -> dict` eklenir. Gövdede iki görev kaydı bulunur: `choice_rt` (3 deneme, `phase="test"`) ve `object_location` (2 deneme, `phase="immediate_recall"`). Kalibrasyon `None`'dır.
- Test: `server/tests/test_api_sessions.py`

**Arayüzler:**
- Tüketir: `current_device`, `api_error`, `build_participant_settings` (Görev 4), modeller (Görev 2).
- Üretir:
  - `store_session(db, device: Device, payload: SessionUpload, *, now: datetime) -> int`: kaydedilen deneme sayısını döner. Sırasıyla:
    1. Katılımcı satırı `with_for_update()` ile kilitlenir (aynı anda gelen yeniden denemeler sırayla işlenir).
    2. Katılımcı `withdrawn` ise `participant_withdrawn` hatası verilir.
    3. Oturum kimliği başka bir katılımcıya aitse `session_owned_by_other` hatası verilir.
    4. Aynı sırada başka kimlikli bir oturum varsa `session_index_conflict` hatası verilir.
    5. Oturum varsa alanları güncellenir; görev kayıtları ve kalibrasyon silinip yeniden eklenir. Yoksa eklenir. `device_id` her seferinde gönderen cihaza ayarlanır.
    6. Katılımcının durumu sözleşmedeki kurallara göre güncellenir.
    7. `daily_time` geldiyse kaydedilir.
    8. Cihazın `app_version` alanı güncellenir.

    Hatalar `ApiConflict(code)` ve `ApiForbidden(code)` istisnalarıyla API katmanına iletilir ve orada `api_error`'a çevrilir.
  - `POST /api/v1/sessions` → 200 `{"session_id": ..., "trial_count": n}`

- [ ] **Adım 1: Başarısız testleri yaz** (`test_api_sessions.py`, kayıtlı bir cihaz ve anahtarla)

```python
def test_upload_stores_everything(client, db): ...
    # 200, trial_count == 5; veritabanında 1 oturum, 2 görev kaydı, 5 deneme;
    # stimulus JSON'u gönderildiği gibi okunur
def test_reupload_replaces_not_duplicates(client, db): ...
    # aynı id ile ikinci gönderimde choice_rt 4 deneme → trial_count 6; veritabanında yalnızca 6 deneme
def test_session_index_conflict(client, db): ...
    # aynı sıra, farklı id → 409 "session_index_conflict"; ilk oturumun denemeleri değişmemiş
def test_session_owned_by_other(client, db): ...
    # başka bir katılımcının cihazı aynı id ile gönderiyor → 409 "session_owned_by_other"
@pytest.mark.parametrize("patch", [
    {"sleep": 6}, {"session_index": 16}, {"started_at": "2027-02-03T09:00:00"},   # saat dilimi yok
    {"ended_at": "2027-02-03T08:00:00+03:00"},                                    # başlangıçtan önce
    {"unknown_field": 1},
    "task:stroop", "phase:bad", "duplicate_trial_index", "too_many_trials",       # yardımcı bu durumları üretir
])
def test_invalid_payload_rejected(client, db, patch): ...   # → 422 ve veritabanında oturum yok
def test_near_midnight_local_date_preserved(client, db): ...
    # started_at "2027-02-03T00:30:00+03:00", local_date "2027-02-03", tz_offset_minutes 180
    # → started_at == datetime(2027, 2, 2, 21, 30, tzinfo=UTC) ve local_date == date(2027, 2, 3)
def test_status_transitions(client, db): ...
    # sıra 0 → durum "enrolled"; sıra 1 → "active" ve session1_date == sıra 1'in local_date'i;
    # sıra 15 completed=true → "completed"
def test_withdrawn_cannot_upload(client, db): ...           # → 403 "participant_withdrawn"
def test_daily_time_only_when_sent(client, db): ...
    # daily_time "09:15" → participant.daily_time 09:15; alan olmadan gönderim → değişmez
def test_calibration_stored(client, db): ...                # sıra 0 kalibrasyonla → calibration_results'ta 1 satır
def test_me_lists_uploaded_sessions(client, db): ...        # 0 ve 1 gönderilince /me → [0, 1]
def test_revoked_device_cannot_upload(client, db): ...      # → 401 "device_revoked"
```

- [ ] **Adım 2: Çalıştır, başarısız olduğunu gör**

Komut: `pytest tests/test_api_sessions.py -q`
Beklenen: FAIL.

- [ ] **Adım 3: Şemaları, `store_session`'ı ve uç noktayı yaz**

Şemalar "API sözleşmesi"ndeki oturum gövdesine göre yazılır:
- Sınırlar `Field(ge=..., le=..., max_length=...)` ile verilir.
- Tarih-saatler `AwareDatetime` türündedir.
- `ended_at >= started_at` kuralı ve görev kaydı içinde benzersiz deneme sırası kuralı `model_validator` ile denetlenir.
- `daily_time` alanı `^([01]\d|2[0-3]):[0-5]\d$` kalıbına uymalıdır.

- [ ] **Adım 4: Çalıştır, geçtiğini gör**

Komut: `pytest -q`
Beklenen: tümü PASS.

- [ ] **Adım 5: Commit**

```bash
git add server && git commit -m "Sunucu: mobil API oturum gonderimi"
```

---

### Task 6 (Görev 6): Panel girişi

Uygularken `vectorlab-ux-skills:forms` ve `vectorlab-ux-skills:labels` becerilerine uy. Görünür etiketler kullanılır, yer tutucu etiketin yerine geçmez. Panelin görsel tasarımı Adım 4'te genişletilecek; bu adımda sade ve erişilebilir tek bir form yeterlidir.

**Dosyalar:**
- Oluştur:
  - `server/app/panel/__init__.py` (router, `prefix="/panel"`)
  - `server/app/panel/auth.py`
  - `server/app/panel/templates/base.html`, `giris.html`, `ana.html`
  - `server/app/panel/static/panel.css`
- Değiştir: `server/app/main.py`
  - `SessionMiddleware(secret_key, session_cookie="hatirla_panel", path="/panel", max_age=settings.session_max_age_seconds, same_site="strict", https_only=True)`
  - `/panel/static` için `StaticFiles` bağlanır.
  - Panel router'ı eklenir.
  - `GET /` isteği 303 ile `/panel/`'e yönlendirilir.
- Test: `server/tests/test_panel_auth.py`

**Arayüzler:**
- Tüketir: `services.users.authenticate`, `AccountLocked` (Görev 3).
- Üretir (Adım 4'teki panel sayfaları bunları kullanacak):
  - `csrf_token(request) -> str`: oturumda yoksa üretir ve döner.
  - `check_csrf(request, token: str) -> None`: uyuşmazsa 403.
  - `current_user(request, db) -> User`: oturumda kullanıcı yoksa ya da kullanıcı etkin değilse `LoginRequired` fırlatır. `LoginRequired` istisna yakalayıcısında 303 ile `/panel/giris`'e yönlendirilir.
  - `require_admin(user = Depends(current_user)) -> User`: yönetici değilse 403.
  - `templates: Jinja2Templates`. `base.html` şunları içerir: `lang="tr"`, `<title>Hatırla Paneli</title>`, `panel.css` bağlantısı ve oturum açıkken çıkış formu.
- Rotalar:
  - `GET /panel/giris`: form alanları `email`, `password`, `csrf_token`.
  - `POST /panel/giris`:
    - Başarılıysa oturum temizlenir; `user_id` ve yeni bir `csrf` yazılır; 303 ile `/panel/`'e gidilir.
    - Başarısızsa form 400 ile yeniden gösterilir.
  - `POST /panel/cikis`: CSRF zorunlu; oturum temizlenir; 303 ile `/panel/giris`'e gidilir.
  - `GET /panel/`: e-posta ve rol etiketi (`admin` → "Yönetici", `clinician` → "Araştırmacı") gösterilir.
- Metinler:
  - Hatalı giriş: `E-posta veya parola hatalı.`
  - Kilit: `Hesap geçici olarak kilitlendi. Lütfen 15 dakika sonra tekrar deneyin.`

- [ ] **Adım 1: Başarısız testleri yaz** (`test_panel_auth.py`)

Yardımcı `login(client, email, password) -> Response`: önce `GET /panel/giris`, ardından `name="csrf_token" value="([^"]+)"` kalıbıyla belirteci alıp formu gönderir. Kullanıcı `create_user` ile oluşturulur.
```python
def test_login_page_renders(client): ...
    # 200; 'lang="tr"', 'name="csrf_token"', '<label' ile "E-posta" ve "Parola" var
def test_login_success_sets_secure_cookie(client, db): ...
    # 303, Location "/panel/"; set-cookie'de (büyük/küçük harf duyarsız)
    # "secure", "httponly", "samesite=strict", "path=/panel" var; ardından GET /panel/ → 200 ve e-posta sayfada
def test_login_wrong_password(client, db): ...
    # 400 ve "E-posta veya parola hatalı."; ardından GET /panel/ → 303, Location "/panel/giris"
def test_login_without_csrf_rejected(client, db): ...      # → 403
def test_logout(client, db): ...
    # belirteçsiz POST /panel/cikis → 403; belirteçle → 303 /panel/giris; ardından /panel/ → 303
def test_lockout_message(client, db): ...                  # 5 hatalı giriş → 6. denemede kilit metni
def test_deactivated_user_logged_out(client, db): ...      # giriş + is_active=False → /panel/ → 303
def test_root_redirects_to_panel(client): ...              # GET / → 303, Location "/panel/"
```

- [ ] **Adım 2: Çalıştır, başarısız olduğunu gör**

Komut: `pytest tests/test_panel_auth.py -q`
Beklenen: FAIL.

- [ ] **Adım 3: Uygula**

Şablonlar `extends "base.html"` kullanır. Jinja2'nin otomatik kaçışı açık kalır. CSS:
- Tek sütun, en fazla 28rem genişlik.
- Giriş alanları en az 44px yüksekliğinde.
- Yüksek kontrast, görünür odak çerçevesi.

- [ ] **Adım 4: Çalıştır, geçtiğini gör**

Komut: `pytest -q`
Beklenen: tümü PASS.

- [ ] **Adım 5: Commit**

```bash
git add server && git commit -m "Sunucu: panel girisi, cikis ve CSRF"
```

---

### Task 7 (Görev 7): Dağıtım dosyaları ve kurulum kılavuzu

**Dosyalar:**
- Oluştur:
  - `server/Dockerfile`, `server/.dockerignore`
  - `deploy/docker-compose.yml`, `deploy/Caddyfile`, `deploy/.env.example`, `deploy/KURULUM.md`

**Arayüzler:**
- Tüketir: `create_app` (fabrika), `python -m app.cli`, Alembic.
- Üretir: Görev 8'in izleyeceği kurulum.

- [ ] **Adım 1: `Dockerfile` ve `.dockerignore` dosyalarını yaz**

`Dockerfile`:
- `python:3.12-slim` imajı.
- Kök olmayan `app` kullanıcısı.
- Çalışma klasörü `/srv`. Önce `COPY . /srv`, sonra `pip install --no-cache-dir .` çalıştırılır. Böylece `alembic.ini` ve `migrations/` imajda `/srv` altında kalır.
- Komut:
  ```
  sh -c "alembic upgrade head && exec uvicorn --factory app.main:create_app --host 0.0.0.0 --port 8000 --proxy-headers --forwarded-allow-ips='*'"
  ```
  `--forwarded-allow-ips='*'` güvenlidir, çünkü `app` dışarıya bağlantı noktası açmaz. Yalnızca Caddy ona ulaşabilir.

`.dockerignore`: `.venv`, `tests`, `__pycache__`, `.pytest_cache`, `*.pyc`.

- [ ] **Adım 2: Compose dosyasını, Caddyfile'ı ve `.env.example`'ı yaz**

`docker-compose.yml`:
- `db`:
  - `postgres:16`
  - `POSTGRES_USER=hatirla`, `POSTGRES_DB=hatirla`, `POSTGRES_PASSWORD=${POSTGRES_PASSWORD}`
  - `db_data` birimi
  - `pg_isready` sağlık kontrolü
  - Bağlantı noktası **açılmaz**
- `app`:
  - `build: ../server`
  - `env_file: .env`
  - `depends_on: db (service_healthy)`
  - Bağlantı noktası **açılmaz**
- `caddy`:
  - `caddy:2`
  - `80:80`, `443:443`, `443:443/udp`
  - `HATIRLA_DOMAIN` ortam değişkeni
  - `./Caddyfile`, `caddy_data` ve `caddy_config` birimleri
- Tüm servisler `restart: unless-stopped` ile çalışır.

`Caddyfile`:
```
{$HATIRLA_DOMAIN} {
	encode zstd gzip
	request_body {
		max_size 5MB
	}
	header {
		Strict-Transport-Security "max-age=31536000"
		X-Content-Type-Options "nosniff"
		X-Frame-Options "DENY"
		Referrer-Policy "same-origin"
		-Server
	}
	reverse_proxy app:8000
}
```

`.env.example` (yalnızca yer tutucular):
- `HATIRLA_DOMAIN=hatirla.sudenurkazan.com.tr`
- `POSTGRES_PASSWORD=CHANGE_ME`
- `HATIRLA_DATABASE_URL=postgresql+psycopg://hatirla:CHANGE_ME@db:5432/hatirla`
- `HATIRLA_SECRET_KEY=CHANGE_ME`
- `HATIRLA_MIN_APP_VERSION=0.0.0`

Dosyadaki açıklama satırları: anahtarın `openssl rand -hex 32` ile üretileceği ve iki `CHANGE_ME` parolasının aynı olması gerektiği.

- [ ] **Adım 3: Yerelde doğrula**

```bash
docker build -t hatirla-app server
```
```bash
cd deploy && cp .env.example .env.local
```
`.env.local` içinde şunları yap: `HATIRLA_DOMAIN=localhost` yaz, `CHANGE_ME`'leri yerel değerlerle değiştir. Ardından:
```bash
docker compose --env-file .env.local -p hatirla-yerel up -d --build
```
Sonra şunları kontrol et:
```bash
curl -sk https://localhost/healthz
```
Beklenen: `{"status":"ok"}`
```bash
curl -skI https://localhost/panel/giris | grep -i strict-transport-security
```
Beklenen: başlık satırı görünür.
```bash
curl -s -o /dev/null -w "%{http_code}\n" http://localhost/healthz
```
Beklenen: `308` (HTTPS'e yönlendirme).

Bitince temizle: `docker compose -p hatirla-yerel down -v`, `rm .env.local`.

Bu ortamda Docker sunucusu çalışmıyorsa:
- `docker compose --env-file .env.example config` ile yalnızca yapılandırmanın geçerliliği denetlenir.
- Bu durum commit mesajında not edilir.
- Çalıştırma doğrulaması Görev 8'de sunucuda yapılır.

- [ ] **Adım 4: `KURULUM.md` dosyasını yaz** (Türkçe, her komut kendi kod bloğunda, sırasıyla)

1. Ön koşullar: Ubuntu 24.04 ile yeniden kurulmuş sunucu, root erişimi, alan adı paneli.
2. DNS: `hatirla` için A kaydı sunucunun IP'sine. Bu IP repoya yazılmaz.
3. Kullanıcı ve SSH:
   - `adduser`
   - `usermod -aG sudo`
   - Kendi bilgisayarında `ssh-keygen -t ed25519` ve `ssh-copy-id`
   - `/etc/ssh/sshd_config.d/90-hatirla.conf` içinde `PasswordAuthentication no` ve `PermitRootLogin no`
   - SSH servisinin yeniden başlatılması. **Önce yeni oturumla anahtarlı girişin çalıştığı denenir.**
4. Güvenlik duvarı: `ufw allow OpenSSH`, `80/tcp`, `443/tcp`, `443/udp`, `ufw enable`. Docker'ın yalnızca Caddy'nin açtığı 80/443 bağlantı noktalarını yayımladığı, veritabanının dışarıya kapalı olduğu not edilir.
5. Otomatik güvenlik güncellemeleri: `unattended-upgrades`.
6. Docker'ın resmî apt deposundan kurulumu.
7. Kodun indirilmesi: `git clone`, `cd hatirla/deploy`, `cp .env.example .env`. Anahtar ve parola `openssl rand -hex 32` ile üretilir. Ardından `chmod 600 .env`.
8. Başlatma: `docker compose up -d --build`, `docker compose logs -f app`.
9. İlk yönetici: `docker compose exec app python -m app.cli create-admin --email ...`
10. Doğrulama: Görev 7 Adım 3'teki üç `curl` komutu, gerçek alan adıyla. Tarayıcıdan `/panel/giris` açılır.
11. Güncelleme: `git pull` ve `docker compose up -d --build`.
12. Hatırlatma: Gerçek katılımcı verisi gelmeden önce şifreli disk (LUKS) ve şifreli gece yedeği kurulmalıdır (Adım 5). VPS'in otomatik yenilemesi açık olmalıdır.

- [ ] **Adım 5: Gizli bilgi taraması ve commit**

```bash
git add server/Dockerfile server/.dockerignore deploy
git grep -nE "([0-9]{1,3}\.){3}[0-9]{1,3}|@gmail|BEGIN .*PRIVATE" -- deploy server || echo temiz
```
Beklenen: `temiz`. Yalnızca `127.0.0.1` ve `0.0.0.0` geçiyorsa bu da kabul edilir.

```bash
git commit -m "Dagitim: Docker, Caddy ve kurulum kilavuzu"
git push -u origin adim-1-sunucu
```
Push'tan sonra GitHub Actions'taki sunucu testlerinin yeşil olduğu kontrol edilir:
`gh api repos/sudekazan/hatirla/actions/runs?branch=adim-1-sunucu`

---

### Task 8 (Görev 8): Sunucuya kurulum (Sudenur yapar, Claude yardım eder)

Ön koşul: Oculeth sunucuyu Ubuntu 24.04 ile yeniden kurmuş olmalı (Adım 0, Görev 4'ün 5. maddesi). Claude sunucuya bağlanamaz. Komutları Sudenur `deploy/KURULUM.md` dosyasından sırayla çalıştırır, takıldığı yerde çıktıyı paylaşır.

- [ ] **Adım 1: KURULUM.md'nin 1–9. maddelerini uygula**

- [ ] **Adım 2: Doğrula**

```bash
curl -s https://hatirla.sudenurkazan.com.tr/healthz
```
Beklenen: `{"status":"ok"}`
```bash
curl -sI https://hatirla.sudenurkazan.com.tr/panel/giris | grep -i strict-transport-security
```
Beklenen: başlık satırı görünür.

Tarayıcıda şunlar denenir:
- Oluşturulan yöneticiyle giriş ve çıkış.
- Yanlış parolayla hata mesajı.

Komut satırından sahte bir katılımcı oluşturulur (`create-participant`, yaş 70, `E`, 5 yıl). Ardından kayıt ucu denenir:
```bash
curl -s -X POST https://hatirla.sudenurkazan.com.tr/api/v1/enroll -H "Content-Type: application/json" -H "X-App-Version: 0.1.0" -d '{"code":"KOD","device_info":{"platform":"android","os_version":"14","model":"deneme","app_version":"0.1.0"}}'
```
Beklenen: cevapta `device_token` bulunur. Deneme katılımcısının cihazı `revoke-device` ile iptal edilir.

- [ ] **Adım 3: README'yi güncelle ve birleştirmeyi sor**

`README.md`'deki yol haritasında Adım 0 ve Adım 1 "Tamamlandı" yapılır. Sonra commit atılır ve dala gönderilir. Sudenur'a `adim-1-sunucu` dalını `main`'e birleştirmek isteyip istemediği sorulur.
