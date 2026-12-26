# Adım 4a: Doktor paneli (katılımcı yönetimi) — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Panelden katılımcı yönetimini kullanılabilir yapmak: katılımcı listesi (ilerleme, uyum, oturum yapmayan işareti), yeni katılımcı (kod, QR, PIN), katılımcı sayfası (ayarlar, cihaz iptali, geri çekme, yeni PIN, yöneticiye kalıcı silme), kullanıcı yönetimi ve denetim kaydı.

**Mimari:**
- Sayfalar sunucuda Jinja2 ile üretilir, JavaScript yoktur. Her POST formu CSRF belirteci taşır (`app/panel/auth.py` içindeki `check_csrf`).
- İş kuralları hizmet katmanındadır (`app/services/`); panel yolları yalnızca formu okur, hizmeti çağırır ve şablonu gösterir. İlerleme ve uyum hesabı veritabanından bağımsız saf fonksiyonlardır (`app/services/progress.py`).
- Panel yolları üç dosyaya ayrılır: giriş (`app/panel/__init__.py`, mevcut), katılımcılar (`app/panel/participants.py`), kullanıcılar (`app/panel/users.py`). Ortak şablon yardımcıları `app/panel/common.py`'dedir.
- Denetim kaydı yeni bir tablodur (`audit_log`, göç `0002`).
- Mobil uygulama değişmez; mobil API değişmez.

**Teknoloji:** Python 3.12 (`server/.venv`), FastAPI, SQLAlchemy 2, Alembic, Jinja2, PostgreSQL 16, pytest. Yeni bağımlılık: **segno** (QR, saf Python, bağımlılıksız).

**Tasarım belgeleri:**
- `docs/superpowers/specs/2026-12-26-adim-4-panel-design.md` (bu adımın kısa tasarım notu; bağlayıcı olan budur; 4a hedefleri 1–5)
- `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (Bölüm 6, 7.3, 11.2, 12, 14)

## Bu planın verdiği kararlar

Sudenur'un kontrol etmesi gerekenler **(kontrol et)** ile işaretlidir.

1. **Adresler:**
   - `GET /panel/` katılımcı listesidir (ana sayfa). `ana.html` silinir.
   - `GET|POST /panel/katilimci/yeni`
   - `GET /panel/katilimci/{code}` ve `POST /panel/katilimci/{code}/{ayarlar|cihaz-iptal|geri-cek|pin|sil}`
   - `GET|POST /panel/kullanicilar` ve `POST /panel/kullanicilar/{user_id}/durum`
   - Adreste katılımcı kodu kullanılır (`normalize_code` ile; `k7m4qx` de bulunur).
2. **Erişim:** `clinician` yalnızca kendi oluşturduğu katılımcıları görür. Başkasının katılımcısına giden her istek (GET ve POST) **404** döner; katılımcının var olduğu belli olmaz. `admin` herkesi görür. `sil` ve `/kullanicilar` yalnızca yöneticidedir (403).
3. **Hata sayfaları:** `/panel` altında `HTTPException` JSON değil, `hata.html` ile Türkçe gösterilir (403: "Bu sayfa yalnızca yöneticiler içindir.", 404: "Katılımcı bulunamadı."). `/api` cevapları değişmez.
4. **Bugün:** Panelde "bugün" her zaman `Europe/Istanbul` takvim günüdür (`panel_today()`); tarih ve saatler de bu dilimde, `GG.AA.YYYY` ve `SS:DD` biçiminde gösterilir. Tek istisna oturum saatleridir: onlar cihazın yerel saatiyle gösterilir (karar 12).
5. **İlerleme "oturum N/14":** N, sırası 1–14 olan kayıtlı oturum sayısıdır (yarım kalanlar dahil; ana belge 7.3'e göre sırası kullanılmış sayılır).
6. **Uyum:** tamamlanan (`completed=true`) 1–14 oturum sayısı ÷ beklenen; beklenen = `min(14, (bugün − oturum1_tarihi).days + 1)`. Sonuç en fazla %100, tam sayıya yuvarlanır. `session1_date` boşsa "—".
7. **Oturum yapmayan işareti:** Durumu `enrolled` ya da `active` olan, en az bir oturumu bulunan katılımcının en son oturumunun yerel tarihi `bugün − 3` ya da daha eskiyse satır işaretlenir. İşaret yalnızca renk değildir: satırda "2 gündür oturum yok" yazısı bulunur. Not: tasarım notu "durumu active" der, ama oturum 0'ı yapıp oturum 1'i başlatmayan katılımcının durumu `enrolled` kalır (`app/services/sessions.py`); notun aynı maddedeki ikinci cümlesi bu kişiyi kapsadığı için `enrolled` da dahildir.
8. **Liste:** oluşturulma tarihine göre yeniden eskiye sıralanır. Sütunlar: Kod (katılımcı sayfasına bağlantı), Durum, İlerleme, Uyum, Son oturum, (yalnızca yönetici) Oluşturan. Liste boşsa "Henüz katılımcı yok." ve "Yeni katılımcı" düğmesi.
9. **Etiketler:** durum `enrolled` "Kayıtlı", `active` "Devam ediyor", `completed` "Tamamlandı", `expired` "Süresi doldu", `withdrawn` "Geri çekildi"; grup `saglikli` "Sağlıklı", `hbb` "HBB", `bilinmiyor` "Bilinmiyor"; cinsiyet `K` "Kadın", `E` "Erkek"; oturum 0 "Kurulum".
10. **Yeni katılımcı formu:** Yaş (18–120), Cinsiyet (Kadın/Erkek), Eğitim yılı (0–30) zorunlu; Grup (varsayılan Bilinmiyor) ve MoCA (0–30, boş olabilir) isteğe bağlı. Sayı olmayan ya da aralık dışı değerde form girilen değerlerle 400 ile yeniden gösterilir, hata alanın altında Türkçe yazar (FastAPI'nin JSON 422'si görünmez).
11. **Sonuç sayfası (bir kez):**
    - Başlık "Katılımcı oluşturuldu", ardından kod (büyük harflerle, bitişik), QR (SVG, içinde yalnızca kod) ve PIN.
    - "Bu PIN bir daha gösterilmeyecek. Yazdırın ya da not edin." uyarısı.
    - Cevap başlığı `Cache-Control: no-store`.
    - Yazdırmak için tarayıcının yazdır komutu kullanılır (JavaScript yok); `@media print` üst şeridi ve düğmeleri gizler.
    - **Tekrar gönderim:** Form GET'inde oturuma tek kullanımlık bir `form_id` yazılır, POST onu tüketir. Aynı form ikinci kez gönderilirse (yenile, geri tuşu) yeni katılımcı oluşturulmaz; listeye yönlendirilir ve "Bu form zaten gönderildi." bildirimi görünür.
12. **Katılımcı sayfası:**
    - Bilgiler: kod, durum, yaş, cinsiyet, eğitim yılı, grup, MoCA, günlük saat, oturum 1 tarihi, oluşturulma tarihi, (yönetici) oluşturan.
    - Cihaz: etkin cihazın platformu, modeli, işletim sistemi ve uygulama sürümü, kayıt tarihi, son görülme. Yoksa "Etkin cihaz yok. Telefon bu kodla kurulabilir."
    - Oturumlar tablosu: Oturum, Tarih, Saat (cihazın yerel saati: `started_at` + `tz_offset_minutes`), Durum (Tamamlandı / Yarım), Uyku, Yorgunluk, Tek başına (Evet/Hayır/—).
    - Ayarlar formu: Günlük saat (`SS:DD`; boş bırakılırsa değişmez), Grup, MoCA (boş bırakılırsa silinir).
    - Cihaz iptali: etkin cihaz varsa düğme görünür. İptalden sonra telefon aynı kodla yeniden kurulabilir.
    - Geri çekme: "Katılımcının çalışmadan çekildiğini onaylıyorum." onay kutusu işaretlenmeden yapılmaz. Durum `withdrawn` olur; cihaz iptal edilmez (telefon `/me`'de durumu görüp teşekkür ekranına geçer). Geri çekilen katılımcıda ayarlar formu ve geri çekme düğmesi görünmez; bu iki POST gelirse 400 ve "Geri çekilen katılımcıda bu işlem yapılamaz.".
    - Yeni PIN: eskisi geçersiz olur, yenisi tek seferlik bir sayfada (`no-store`) gösterilir.
    - Kalıcı silme (yalnızca yönetici): "Silmek için katılımcı kodunu yazın" alanı; `normalize_code` sonrası kod eşleşmezse hiçbir şey silinmez ve 400 ile "Kod eşleşmedi; hiçbir şey silinmedi." yazar. Eşleşirse katılımcı, cihazları, oturumları ve denemeleri silinir; listeye dönülür, "K7M4QX kalıcı olarak silindi." bildirimi görünür.
13. **Bildirim (flash):** Kısa, kişisel veri ve PIN içermeyen bir metin `request.session["bildirim"]`'e yazılır ve bir sonraki sayfada bir kez gösterilir. Oturum çerezi imzalıdır ama şifreli değildir; bu yüzden PIN asla oturuma yazılmaz.
14. **Kullanıcılar sayfası (yalnızca yönetici):**
    - Tablo: E-posta, Rol, Durum (Etkin/Kapalı), Oluşturulma, düğme (Hesabı kapat / Hesabı aç).
    - Yeni kullanıcı formu: E-posta, Rol (Araştırmacı/Yönetici), Parola, Parola (tekrar). Parola en az 12 karakter. Yönetici parolayı kullanıcıya kendisi iletir; sistem e-posta göndermez.
    - Yönetici kendi hesabını kapatamaz ("Kendi hesabınızı kapatamazsınız."). Kapatılan kullanıcının açık oturumu bir sonraki istekte düşer (mevcut `current_user` kuralı). Kapatılan kullanıcının katılımcıları silinmez; yönetici görmeye devam eder.
15. **Denetim kaydı (`audit_log`):** `id` (bigint identity), `user_id` (users, RESTRICT, boş olamaz), `action`, `participant_id` (participants, **ON DELETE SET NULL**, boş olabilir), `participant_code` (`String(6)`, boş olabilir; silmeden sonra da kaydın kimi kapsadığı okunur), `target_user_id` (users, boş olabilir), `created_at` (`now()`).
    - Eylemler (CHECK kısıtı, 4b'ninkiler de şimdiden): `create_participant`, `update_participant`, `revoke_device`, `withdraw_participant`, `reset_pin`, `delete_participant`, `create_user`, `deactivate_user`, `activate_user`, `view_report`, `download_pdf`, `export_csv`.
    - 4a'da yazılanlar: ilk dokuz eylem. Kayıt, eylemin kendisiyle aynı işlemde (transaction) yazılır; eylem başarısızsa kayıt da yoktur.
    - Panelde denetim kaydını gösteren bir sayfa yoktur (4b'de dışa aktarımda yer alır).
16. **Üst şerit:** "Hatırla" · Katılımcılar · (yönetici) Kullanıcılar · e-posta ve rol (ör. "doktor@example.org · Araştırmacı") · Çıkış yap.
17. **SUS:** Ana belgeye "Adım 4 güncellemesi" notu eklenir: SUS formu ve `sus_responses` tablosu kapsamdan çıktı (Bölüm 2.1 madde 3, 6, 11.2, 12 madde 5 ve 7). Ana belgenin metni başka türlü değiştirilmez.

## Genel kısıtlar

- Klasör, dosya ve kod tanımlayıcıları ASCII ve İngilizcedir; adresler ASCII Türkçedir (`/panel/katilimci/yeni`). Ekrandaki her metin Türkçedir.
- Panel sayfalarında JavaScript ve dışarıdan yüklenen dosya (yazı tipi, CDN) yoktur. Bütün stil `app/panel/static/panel.css`'tedir.
- Her `<input>`'un görünür bir `<label>`'ı vardır. Düğme metinleri fiille başlar ("Katılımcı oluştur", "Cihazı iptal et").
- Katılımcı için ad, telefon, T.C. kimlik numarası ya da serbest metin alanı **eklenmez** (ana belge 11.2 ve 14).
- PIN düz metin olarak yalnızca iki sonuç sayfasında görünür; veritabanına, oturum çerezine, denetim kaydına ya da günlüğe yazılmaz.
- Yeni bağımlılık yalnızca `segno>=1.6` (`server/pyproject.toml`). Başka bağımlılık eklenmez.
- Veritabanı değişikliği yalnızca Alembic göçüyle; `tests/test_models.py::test_migration_matches_models` geçmelidir.
- Repo herkese açıktır: IP adresi, gerçek e-posta, gerçek katılımcı kodu, PIN repoya girmez. Testlerde `K7M4QX`, `TEST01`, `doktor@example.org` gibi uydurma değerler kullanılır.
- Testler: `cd server && .venv/bin/python -m pytest -q` geçer. Bu kapsayıcıda önce `service postgresql start` çalıştırılır.
- Commit mesajları ASCII ve Türkçedir. Her mesaj şu iki satırla biter:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
  `Claude-Session: https://claude.ai/code/session_013HrZWMEvJHU1J2XYVqEdtb`
- Commit'ler `adim-4-panel` dalına gönderilir.

## İnceleme odağı

1. **Başkasının katılımcısına adresle gitmek:** Bir araştırmacı başka bir araştırmacının katılımcı kodunu adrese yazarsa (GET ya da herhangi bir POST) 404 almalı, hiçbir şey değişmemeli. Test Görev 5'te (`other clinicians participant is 404 everywhere`).
2. **Yeni katılımcı formunun iki kez gönderilmesi:** Yenile ya da geri tuşu ikinci bir katılımcı oluşturmamalı, PIN yeniden gösterilmemeli. Test Görev 4'te (`resubmitting the form creates one participant`).
3. **Silme onayında küçük harf ya da boşluk:** `k7m4qx` ya da ` K7M4QX ` kabul edilmeli; yanlış kod hiçbir şey silmemeli. Testler Görev 5'te (`delete accepts code in any case`, `delete with wrong code deletes nothing`).
4. **Gece yarısına yakın saatler:** Sunucu UTC'de çalışır; 22:30 UTC İstanbul'da ertesi gündür. "Bugün", uyum ve işaret İstanbul gününe göre hesaplanmalı. Test Görev 2'de (`panel today uses Istanbul date`).
5. **Yöneticinin kendini kilitlemesi:** Yönetici kendi hesabını kapatamamalı. Ayrıca e-posta alanında NUL karakteri 500 değil Türkçe bir hata vermeli. Testler Görev 6'da (`admin cannot deactivate self`, `nul in email is a form error`).

## Dosya yapısı

```
server/
  pyproject.toml                         segno
  app/models/choices.py                  AUDIT_ACTIONS
  app/models/audit.py                    AuditLog (yeni)
  app/models/__init__.py                 AuditLog
  migrations/versions/0002_denetim_kaydi.py (yeni)
  app/services/audit.py                  log_action (yeni)
  app/services/progress.py               panel_today, ParticipantProgress, compute_progress (yeni)
  app/services/participants.py           visible_participants, get_visible, update_settings, withdraw, reset_pin, delete_participant
  app/services/users.py                  list_users, set_active; create_user NUL kontrolü
  app/panel/__init__.py                  ana sayfa listeye döner; alt yönlendiriciler eklenir
  app/panel/common.py                    render, flash, labels, tarih biçimleri (yeni)
  app/panel/qr.py                        qr_svg (yeni)
  app/panel/participants.py              katılımcı yolları (yeni)
  app/panel/users.py                     kullanıcı yolları (yeni)
  app/main.py                            /panel için HTML hata sayfası
  app/panel/templates/                   base.html (üst şerit), katilimcilar.html, katilimci_yeni.html,
                                         katilimci_olustu.html, katilimci.html, pin.html, kullanicilar.html, hata.html;
                                         ana.html silinir
  app/panel/static/panel.css             tablo, işaret, tehlikeli işlem kutusu, yazdırma stili
  tests/test_audit.py, tests/test_progress.py, tests/test_panel_participants.py,
  tests/test_panel_participant_page.py, tests/test_panel_users.py (yeni)
  tests/panel_helpers.py                 login_as, csrf_from (test_panel_auth.py'den taşınır)
docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md   SUS güncelleme notu
README.md                                durum tablosu
```

---

### Task 1 (Görev 1): Denetim kaydı tablosu

**Dosyalar:**
- Oluştur: `server/app/models/audit.py`, `server/migrations/versions/0002_denetim_kaydi.py`, `server/app/services/audit.py`
- Değiştir: `server/app/models/choices.py`, `server/app/models/__init__.py`
- Test: `server/tests/test_audit.py` (yeni); mevcut `tests/test_models.py::test_migration_matches_models`

**Arayüzler:**
- Üretir:
  - `choices.AUDIT_ACTIONS` (karar 15'teki 12 eylem, bu sırayla).
  - `class AuditLog(Base)`, `__tablename__ = "audit_log"`, alanlar karar 15'teki gibi; CHECK kısıtı `in_check("action", AUDIT_ACTIONS)`, adı `action`.
  - `log_action(db: Session, *, user: User, action: str, participant: Participant | None = None, target_user: User | None = None) -> AuditLog` — satırı ekler (`db.add`), **commit etmez**; `participant` verilirse `participant_id` ve `participant_code` doldurulur. Bilinmeyen eylemde `ValueError`.

- [ ] **Adım 1: Testleri yaz** (`tests/test_audit.py`).
  - `test_log_action_records_participant_and_code`: `log_action(..., action="revoke_device", participant=p)` + `db.commit()` → satırda `user_id`, `participant_id == p.id`, `participant_code == "K7M4QX"`, `created_at` dolu.
  - `test_deleting_participant_keeps_audit_row`: kayıttan sonra katılımcı silinir → satır durur, `participant_id is None`, `participant_code == "K7M4QX"`.
  - `test_unknown_action_rejected`: `log_action(..., action="hack")` → `ValueError`.
  - `test_log_action_does_not_commit`: `log_action` sonrası `db.rollback()` → tabloda satır yok.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `.venv/bin/python -m pytest tests/test_audit.py -q`. Beklenen: içe aktarma hatası.
- [ ] **Adım 3: Uygula.** Göç `0002` (`down_revision = '0001'`), `alembic revision --autogenerate -m "denetim kaydi"` ile üretilip `0002_denetim_kaydi.py` adıyla kaydedilir; `downgrade` tabloyu siler.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q` (tümü; `test_migration_matches_models` dahil).
- [ ] **Adım 5: Commit.** `Sunucu: denetim kaydi tablosu`

### Task 2 (Görev 2): İlerleme, uyum ve işaret hesabı

**Dosyalar:**
- Oluştur: `server/app/services/progress.py`
- Test: `server/tests/test_progress.py` (yeni)

**Arayüzler:**
- Üretir:
  - `PANEL_TZ = ZoneInfo("Europe/Istanbul")`; `panel_today(now: datetime | None = None) -> date` (`now` verilmezse `datetime.now(UTC)`).
  - `@dataclass(frozen=True) class SessionFact: index: int; local_date: date; completed: bool`
  - `@dataclass(frozen=True) class ParticipantProgress: done: int; compliance_pct: int | None; last_session: date | None; missing: bool`
  - `compute_progress(sessions: Sequence[SessionFact], *, status: str, session1_date: date | None, today: date) -> ParticipantProgress` — kurallar karar 5, 6 ve 7.

- [ ] **Adım 1: Testleri yaz.**
  - `test_no_sessions`: `done == 0`, `compliance_pct is None`, `last_session is None`, `missing is False`.
  - `test_done_counts_daily_sessions_including_partial`: oturum 0 (tamam), 1 (tamam), 2 (yarım) → `done == 2`.
  - `test_compliance_counts_completed_over_expected`: `session1_date = 1 Mart`, `today = 4 Mart`, oturum 1, 2, 4 tamam, 3 yarım → beklenen 4, `compliance_pct == 75`.
  - `test_compliance_capped_at_14_and_100`: `today`, oturum 1'den 30 gün sonra, 14 tamam oturum → `100`; 7 tamam → `50`.
  - `test_compliance_rounds`: beklenen 3, tamam 2 → `67`.
  - `test_missing_after_two_empty_days`: son oturum 1 Mart, `today` 3 Mart → `missing False`; `today` 4 Mart → `True`.
  - `test_missing_only_for_enrolled_or_active`: aynı tarihlerle `status` `completed`, `withdrawn`, `expired` → `False`; `enrolled` (yalnızca oturum 0 var) → `True`.
  - `test_panel_today_uses_istanbul_date`: `panel_today(datetime(2027, 3, 1, 22, 30, tzinfo=UTC)) == date(2027, 3, 2)`; `21:00 UTC` → `date(2027, 3, 2)`; `20:59 UTC` → `date(2027, 3, 1)`.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `.venv/bin/python -m pytest tests/test_progress.py -q`.
- [ ] **Adım 3: Uygula** `app/services/progress.py`. Yuvarlama `round(100 * completed / expected)`, ardından `min(100, …)`.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q`.
- [ ] **Adım 5: Commit.** `Sunucu: panel icin ilerleme, uyum ve oturum yapmayan isareti`

### Task 3 (Görev 3): Katılımcı listesi, üst şerit ve HTML hata sayfası

**Dosyalar:**
- Oluştur: `server/app/panel/common.py`, `server/app/panel/participants.py`, `server/app/panel/templates/katilimcilar.html`, `server/app/panel/templates/hata.html`, `server/tests/panel_helpers.py`, `server/tests/test_panel_participants.py`
- Değiştir: `server/app/panel/__init__.py`, `server/app/panel/templates/base.html`, `server/app/panel/static/panel.css`, `server/app/main.py`, `server/app/services/participants.py`, `server/app/models/participant.py` (`created_by` ilişkisi), `server/tests/test_panel_auth.py` (yardımcılar `panel_helpers.py`'den içe aktarılır), `server/tests/factories.py` (`add_session`'a `local_date: date = date(2027, 3, 1)` ve `completed: bool = True` anahtar sözcükleri)
- Sil: `server/app/panel/templates/ana.html`

**Arayüzler:**
- Tüketir: Görev 2'den `panel_today`, `SessionFact`, `compute_progress`.
- Üretir:
  - `services/participants.py`: `visible_participants(db, user: User) -> list[Participant]` (karar 2 ve 8; `sessions` ve `created_by` önceden yüklenir); `get_visible(db, user: User, raw_code: str) -> Participant | None` (görünmüyorsa `None`); `progress_of(p: Participant, today: date) -> ParticipantProgress`.
  - `Participant.created_by` ilişkisi (`relationship(User)`, göç gerektirmez).
  - `panel/common.py`: `STATUS_LABELS`, `GROUP_LABELS`, `SEX_LABELS` (karar 9); `render(request, user: User | None, template: str, context: dict | None = None, *, status: int = 200) -> HTMLResponse` (bağlama `user`, `role_label`, `csrf`, `is_admin`, `bildirim` ekler); `flash(request, text: str) -> None`; Jinja süzgeçleri `tarih` (`GG.AA.YYYY`), `saat` (İstanbul `SS:DD`), `oturum_adi` (0 → "Kurulum", diğerleri sayı).
  - `panel/participants.py`: `router = APIRouter(prefix="/panel")`, `GET /panel/` (`katilimcilar.html`).
  - `tests/panel_helpers.py`: `PASSWORD`, `csrf_from(html) -> str`, `login(client, email, password)`, `login_as(client, db, *, role="clinician", email="doktor@example.org") -> User` (kullanıcıyı `create_user` ile oluşturur ve giriş yapar), `post_form(client, url, data, *, page_url) -> Response` (önce `page_url`'den CSRF alır).

- [ ] **Adım 1: Testleri yaz** (`tests/test_panel_participants.py`; katılımcılar `tests/factories.py` ile).
  - `test_clinician_sees_only_own_participants`: iki araştırmacı, birer katılımcı (`K7M4QX`, `TEST01`) → birinci yalnızca `K7M4QX`'i görür; "Oluşturan" sütunu yok.
  - `test_admin_sees_all_with_creator`: yönetici iki kodu ve iki araştırmacının e-postasını görür.
  - `test_list_shows_progress_and_compliance`: oturum 1–3 tamam (yerel tarihleri bugün−2, bugün−1, bugün; bugün = `panel_today()`), `session1_date` = bugün−2 → satırda "3/14" ve "%100"; `session1_date` boş katılımcıda "—".
  - `test_missing_row_is_flagged`: son oturumu 3 gün önce olan `active` katılımcının satırında "2 gündür oturum yok" yazar ve satırın `class`'ında `isaretli` bulunur; dün oturum yapan katılımcıda yazmaz.
  - `test_empty_list_shows_call_to_action`: "Henüz katılımcı yok." ve `/panel/katilimci/yeni` bağlantısı.
  - `test_header_shows_nav_for_role`: araştırmacıda "Katılımcılar" var, `/panel/kullanicilar` bağlantısı yok; yöneticide var.
  - `test_panel_http_errors_are_html`: araştırmacı `GET /panel/kullanicilar` → 403, `text/html`, "Bu sayfa yalnızca yöneticiler içindir."; `/api/v1/me` anahtarsız → JSON (değişmedi).
  - Mevcut `test_panel_auth.py` testleri değişmeden geçer (ana sayfa e-postayı ve rol etiketini gösterir).
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `.venv/bin/python -m pytest tests/test_panel_participants.py -q`.
- [ ] **Adım 3: Uygula.**
  - Oturum tarihleri için sorgu tekrarını önlemek üzere `visible_participants` `selectinload(Participant.sessions)` kullanır.
  - Hata sayfası: `app/main.py`'de `StarletteHTTPException` için bir işleyici; yol `/panel` ile başlıyorsa `hata.html` (oturumdaki kullanıcı varsa üst şeritle), değilse FastAPI'nin varsayılan işleyicisine (`fastapi.exception_handlers.http_exception_handler`) devreder.
  - `test_require_admin`'in `r.json()` beklentisi yönetici için 200 cevabıdır; değişmez.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q`.
- [ ] **Adım 5: Commit.** `Panel: katilimci listesi, ust serit, HTML hata sayfasi`

### Task 4 (Görev 4): Yeni katılımcı, QR ve PIN

**Dosyalar:**
- Oluştur: `server/app/panel/qr.py`, `server/app/panel/templates/katilimci_yeni.html`, `server/app/panel/templates/katilimci_olustu.html`
- Değiştir: `server/pyproject.toml` (`"segno>=1.6"`), `server/app/panel/participants.py`, `server/app/panel/static/panel.css`
- Test: `server/tests/test_panel_participants.py`

**Arayüzler:**
- Tüketir: Görev 1'den `log_action`; Görev 3'ten `render`, `flash`, `panel_helpers`; mevcut `create_participant`.
- Üretir:
  - `qr_svg(code: str) -> str` — `segno.make(code, error="m")`, `svg_inline(scale=8, border=4)`; dönen metin `<svg` ile başlar.
  - `GET /panel/katilimci/yeni`, `POST /panel/katilimci/yeni` (form alanları: `csrf_token`, `form_id`, `age`, `sex`, `education_years`, `group`, `moca`).

- [ ] **Adım 1: Testleri yaz.**
  - `test_new_participant_form_has_labels`: "Yaş", "Cinsiyet", "Eğitim yılı", "Grup", "MoCA puanı" `<label>`'ları; `<form id="katilimci-formu">` içindeki `name` değerleri tam olarak `{csrf_token, form_id, age, sex, education_years, group, moca}` (ad, telefon gibi bir alan yok).
  - `test_create_participant_shows_code_qr_and_pin_once`: geçerli form → 200; sayfada oluşan kodun kendisi, `qr_svg(code)`'un tamamı, 4 haneli bir PIN ve "Bu PIN bir daha gösterilmeyecek." var; `Cache-Control` `no-store`; veritabanında `created_by_id` giriş yapan kullanıcı; `verify_pin(<sayfadaki PIN>, p.researcher_pin_hash)` doğru; denetim kaydında `create_participant` ve kod; PIN denetim tablosunda ve `set-cookie`'de geçmez.
  - `test_invalid_values_rerender_form`: `age="yetmiş"` → 400, `text/html`, "Yaş bir sayı olmalı." ve diğer alanlar girilen değerle dolu; `age="15"` → "Yaş 18 ile 120 arasında olmalı."; `moca="31"` → aralık hatası; hiçbirinde katılımcı oluşmaz.
  - `test_resubmitting_the_form_creates_one_participant`: aynı `form_id` ile iki POST → ikincisi 303 `/panel/`, listede "Bu form zaten gönderildi.", veritabanında tek katılımcı.
  - `test_moca_and_group_optional`: `moca=""` → `moca_total is None`, grup verilmezse `bilinmiyor`.
  - `test_qr_svg_encodes_only_code`: `qr_svg("K7M4QX") == segno.make("K7M4QX", error="m").svg_inline(scale=8, border=4)`.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `.venv/bin/python -m pytest tests/test_panel_participants.py -q`.
- [ ] **Adım 3: Uygula.** `.venv/bin/pip install -e '.[dev]'` ile segno kurulur. Sayı alanları `Form(str)` olarak okunup elle çevrilir; aralık hataları `create_participant`'ın `ValueError` metninden gelir. Hata sayfasında `form_id` yenilenir. QR şablona `|safe` ile konur (içeriği sunucunun ürettiği SVG'dir).
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q`.
- [ ] **Adım 5: Commit.** `Panel: yeni katilimci, QR ve PIN`

### Task 5 (Görev 5): Katılımcı sayfası ve işlemleri

**Dosyalar:**
- Oluştur: `server/app/panel/templates/katilimci.html`, `server/app/panel/templates/pin.html`, `server/tests/test_panel_participant_page.py`
- Değiştir: `server/app/services/participants.py`, `server/app/panel/participants.py`, `server/app/panel/static/panel.css`

**Arayüzler:**
- Tüketir: Görev 1'den `log_action`; Görev 3'ten `get_visible`, `render`, `flash`; mevcut `active_device`, `revoke_active_device`, `hash_pin`, `new_pin`, `normalize_code`.
- Üretir (hizmetler commit eder, denetim kaydını aynı işlemde yazar):
  - `update_settings(db, p: Participant, *, by: User, daily_time: time | None, group: str, moca_total: int | None) -> None` (`daily_time=None` → değişmez).
  - `withdraw(db, p, *, by: User) -> None`
  - `reset_pin(db, p, *, by: User) -> str` (yeni düz PIN).
  - `revoke_device(db, p, *, by: User, now: datetime) -> bool` (`revoke_active_device` + kayıt; cihaz yoksa `False`, kayıt yok).
  - `delete_participant(db, p, *, by: User) -> str` (silinen kodu döner; denetim satırı silmeden önce eklenir, `participant_code` korunur).
  - Yollar: karar 1'deki `GET /panel/katilimci/{code}` ve beş POST.

- [ ] **Adım 1: Testleri yaz.**
  - `test_page_shows_info_device_and_sessions`: yaş, "Kadın", eğitim yılı, "Bilinmiyor", cihaz modeli `Pixel 7`, oturum 0 satırında "Kurulum", oturum 1 satırında tarih `01.03.2027` ve cihaz saati `12:00` (`started_at` 09:00 UTC + `tz_offset_minutes` 180).
  - `test_page_without_device`: "Etkin cihaz yok. Telefon bu kodla kurulabilir." ve iptal düğmesi yok.
  - `test_update_settings`: `daily_time="09:30"`, `group="hbb"`, `moca="24"` → 303 katılımcı sayfasına, değerler kaydedilir, `update_participant` denetim kaydı; `daily_time=""` → saat değişmez; `moca=""` → `None`; `daily_time="25:00"` → 400 ve "Saat SS:DD biçiminde olmalı.".
  - `test_revoke_device_allows_reenroll`: iptalden sonra `revoked_at` dolu, `revoke_device` kaydı ve `factories.enroll(client, "K7M4QX")` 200 döner.
  - `test_withdraw_needs_confirmation`: onay kutusu olmadan 400, durum değişmez; onayla `withdrawn`, `withdraw_participant` kaydı; sayfada ayarlar formu ve geri çekme düğmesi yok; sonradan gelen `ayarlar` POST'u 400 ve "Geri çekilen katılımcıda bu işlem yapılamaz."; `/api/v1/me` durumu `withdrawn` döner.
  - `test_reset_pin_invalidates_old_pin`: yeni PIN sayfası `no-store`; `verify_pin(<yeni>, hash)` doğru, eski PIN yanlış; `reset_pin` kaydında PIN geçmez.
  - `test_delete_requires_admin`: araştırmacı kendi katılımcısını silmeye çalışınca 403, katılımcı durur; sayfada silme kutusu görünmez.
  - `test_delete_accepts_code_in_any_case`: yönetici `onay_kodu=" k7m4qx "` → 303 `/panel/`, bildirim "K7M4QX kalıcı olarak silindi.", katılımcı, cihaz, oturumlar ve denemeler yok; `delete_participant` kaydı `participant_code == "K7M4QX"`.
  - `test_delete_with_wrong_code_deletes_nothing`: `onay_kodu="TEST01"` → 400, "Kod eşleşmedi; hiçbir şey silinmedi.", katılımcı durur, denetim kaydı yok.
  - `test_other_clinicians_participant_is_404_everywhere`: ikinci araştırmacının katılımcısı için `GET` ve beş POST'un hepsi 404; katılımcıda hiçbir alan değişmez, denetim tablosu boş.
  - `test_unknown_code_is_404`: `GET /panel/katilimci/ZZZZZZ` → 404 HTML "Katılımcı bulunamadı.".
  - `test_post_without_csrf_rejected`: `ayarlar` POST'u belirteçsiz → 403, değişiklik yok.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `.venv/bin/python -m pytest tests/test_panel_participant_page.py -q`.
- [ ] **Adım 3: Uygula.** Bütün POST'lar önce `check_csrf`, sonra `get_visible` (yoksa 404), sonra (silmede) rol kontrolü yapar. Başarılı POST'lar 303 ile katılımcı sayfasına (silmede listeye) yönlenir ve `flash` ile kısa bir bildirim bırakır ("Ayarlar kaydedildi.", "Cihaz iptal edildi.", "Katılımcı geri çekildi."). Yeni PIN sayfası yönlenmez, doğrudan 200 döner.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q`.
- [ ] **Adım 5: Commit.** `Panel: katilimci sayfasi, ayarlar, cihaz iptali, geri cekme, yeni PIN, silme`

### Task 6 (Görev 6): Kullanıcılar sayfası

**Dosyalar:**
- Oluştur: `server/app/panel/users.py`, `server/app/panel/templates/kullanicilar.html`, `server/tests/test_panel_users.py`
- Değiştir: `server/app/services/users.py`, `server/app/panel/__init__.py`

**Arayüzler:**
- Tüketir: Görev 1'den `log_action`; Görev 3'ten `render`, `flash`, `require_admin`.
- Üretir:
  - `list_users(db) -> list[User]` (e-postaya göre).
  - `set_active(db, target: User, *, by: User, active: bool) -> None` — `by.id == target.id` ise `ValueError("Kendi hesabınızı kapatamazsınız.")`; `deactivate_user` / `activate_user` kaydı (`target_user`), commit.
  - `create_user(..., by: User | None = None)` — `by` verilirse `create_user` kaydı aynı işlemde yazılır (komut satırı `by` vermez, kayıt yazmaz). E-posta `is_clean_text` değilse `ValueError("Geçerli bir e-posta adresi girin.")`.
  - Yollar: `GET /panel/kullanicilar`, `POST /panel/kullanicilar` (`email`, `role`, `password`, `password2`), `POST /panel/kullanicilar/{user_id}/durum` (`active`: `"1"` ya da `"0"`).

- [ ] **Adım 1: Testleri yaz.**
  - `test_users_page_lists_users`: yönetici iki kullanıcıyı, "Araştırmacı"/"Yönetici", "Etkin" görür; parola özeti sayfada yok.
  - `test_admin_creates_user`: geçerli form → 303, yeni kullanıcı o parolayla giriş yapabilir; `create_user` kaydı; bildirim "Kullanıcı oluşturuldu: yeni@example.org".
  - `test_create_user_errors_rerender`: parolalar farklı → 400 "Parolalar eşleşmiyor."; 11 karakter → "Parola en az 12 karakter olmalı."; aynı e-posta → "Bu e-posta zaten kayıtlı"; girilen e-posta ve rol korunur, parola alanları boş gelir.
  - `test_nul_in_email_is_a_form_error`: `email="a\x00@example.org"` → 400 HTML, 500 değil.
  - `test_deactivate_and_activate`: kapatılan kullanıcı giriş yapamaz; açıldıktan sonra yapabilir; iki denetim kaydı.
  - `test_admin_cannot_deactivate_self`: 400 "Kendi hesabınızı kapatamazsınız.", hesap etkin kalır.
  - `test_clinician_cannot_use_users_pages`: GET ve iki POST 403, hiçbir şey değişmez.
- [ ] **Adım 2: Çalıştır, düştüğünü gör.** `.venv/bin/python -m pytest tests/test_panel_users.py -q`.
- [ ] **Adım 3: Uygula.** Bilinmeyen `user_id` → 404.
- [ ] **Adım 4: Çalıştır, geçtiğini gör.** `.venv/bin/python -m pytest -q` (komut satırı testleri `tests/test_cli.py` dahil).
- [ ] **Adım 5: Commit.** `Panel: kullanicilar sayfasi`

### Task 7 (Görev 7): Belgeler ve ekran görüntüleri (Sudenur'a)

**Dosyalar:**
- Değiştir: `docs/superpowers/specs/2026-12-12-arastirma-surumu-design.md` (karar 17), `README.md` (durum tablosunda Adım 4: "4a tamamlandı, 4b sürüyor"), `server/README.md` (panel sayfalarının bir satırlık listesi, varsa ilgili bölümde)
- Test: yok (belge görevi); ekran görüntüleri repoya girmez.

- [ ] **Adım 1: Belgeleri güncelle.** Ana belgeye Bölüm 20'nin başına "Adım 4 güncellemesi (26 Aralık 2026)" alt başlığıyla karar 17'deki not eklenir.
- [ ] **Adım 2: Paneli yerelde çalıştır.** Test veritabanından ayrı bir `hatirla_demo` veritabanında `alembic upgrade head`, komut satırıyla bir yönetici ve bir araştırmacı (uydurma e-postalar), panelden iki katılımcı; birine `factories`'deki gibi elle birkaç oturum eklenir (biri işaretli görünecek şekilde). Uvicorn `localhost:8000`'de.
- [ ] **Adım 3: Ekran görüntüleri.** Playwright (Chromium, 1280×800, `deviceScaleFactor: 2`) ile: giriş, katılımcı listesi, yeni katılımcı formu (bir hatayla), sonuç sayfası (QR ve PIN — uydurma), katılımcı sayfası, kullanıcılar. Görüntüler kapsayıcının geçici klasörüne kaydedilir ve Sudenur'a gönderilir. Onay beklemeden son incelemeye geçilir; itiraz gelirse düzeltme turunda ele alınır.
- [ ] **Adım 4: Bütün testler.** `cd server && .venv/bin/python -m pytest -q`. Beklenen: hepsi geçer.
- [ ] **Adım 5: Commit.** `Belge: Adim 4a panel, SUS kapsamdan cikti`

## Yayına alma (birleştirmeden sonra, Sudenur ile)

Dal Sudenur'un onayıyla `main`'e birleştirildikten sonra `image` iş akışı yeni imajı üretir. Göç `0002`, konteyner açılırken kendiliğinden uygulanır (`Dockerfile` CMD'deki `alembic upgrade head`). Sudenur sunucuda imajı çekip `hatirla` servisini yeniden başlatır; komutlar o anda ona kendi kutularında verilir. Ardından panelde bir katılımcı oluşturup telefonla QR okutarak dener. Sunucuda elle dosya değiştirilmez.
