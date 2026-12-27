# Hatırla sunucusunun kurulumu

Bu kılavuz, Hatırla sunucusunu boş bir Ubuntu 24.04 sunucusuna HTTPS ile kurar. Komutlar sırayla, her biri kendi kutusunda verilmiştir.

> **Şu anki yayın bu kılavuzla yapılmıyor.** Bitirme aşamasında Hatırla, başka sitelerin de çalıştığı ve ayarları özel `sunucu` reposunda tutulan bir sunucuda, oradaki ortak Caddy'nin arkasında çalışır. İmajı bu repodaki `image` iş akışı üretir (`ghcr.io/sudekazan/hatirla`). Servis tanımı, alan adı kuralı ve gizli bilgiler `sunucu` reposundadır. Bu kılavuz, Hatırla'nın kendi başına boş bir sunucuya kurulacağı durum için duruyor; örneğin Aşama 2'de ayrı bir sunucuya geçilirse.

Kılavuzda kullanılan yer tutucular:

| Yer tutucu | Anlamı |
|---|---|
| `SUNUCU_IP` | Sunucunun IP adresi. **Repoya ya da herkese açık bir yere yazılmaz.** |
| `yonetici` | Sunucuda açacağınız Linux kullanıcısı. İsterseniz başka bir ad seçin. |
| `hatirla.sudenurkazan.com.tr` | Panelin ve API'nin alan adı |

---

## 1. Ön koşullar

- Ubuntu 24.04 ile yeniden kurulmuş bir sunucu
- Sunucuya `root` olarak giriş (sağlayıcının verdiği parola ya da anahtar)
- Alan adının DNS ayarlarını değiştirebildiğiniz panel
- Kendi bilgisayarınızda bir terminal (Windows'ta PowerShell da olur)

## 2. DNS

Alan adı panelinde `hatirla` için bir **A kaydı** ekleyin ve değerini sunucunun IP adresi yapın. Kaydın yayılması birkaç dakika sürebilir. Kendi bilgisayarınızda kontrol edin:

```bash
nslookup hatirla.sudenurkazan.com.tr
```

Cevapta sunucunun IP adresi görünmelidir. Caddy HTTPS sertifikasını ancak bu kayıt doğruysa alabilir.

## 3. Kullanıcı ve SSH

Sunucuya `root` olarak bağlanın:

```bash
ssh root@SUNUCU_IP
```

Kendi kullanıcınızı oluşturun (parola sorar; güçlü bir parola seçin, `sudo` için gerekecek):

```bash
adduser yonetici
```

```bash
usermod -aG sudo yonetici
```

Bağlantıyı kapatın. **Kendi bilgisayarınızda** bir SSH anahtarı oluşturun (zaten varsa bu adımı atlayın):

```bash
ssh-keygen -t ed25519
```

Anahtarı sunucuya kopyalayın:

```bash
ssh-copy-id yonetici@SUNUCU_IP
```

Windows'ta `ssh-copy-id` yoksa, `C:\Users\<ad>\.ssh\id_ed25519.pub` dosyasının içeriğini sunucuda `/home/yonetici/.ssh/authorized_keys` dosyasına ekleyin.

**Yeni bir terminalde** anahtarla giriş yapabildiğinizi deneyin. Parola sormadan girmelidir:

```bash
ssh yonetici@SUNUCU_IP
```

Bu çalışmadan devam etmeyin; aksi halde sunucunun dışında kalabilirsiniz.

Anahtarla giriş çalışıyorsa parola ile ve `root` olarak girişi kapatın. Dosya adı `00-` ile başlar, çünkü SSH bir ayar için okuduğu ilk değeri kullanır. Ubuntu'nun kendi `50-cloud-init.conf` dosyası parola girişini açık bırakabilir; bizim dosyamız ondan önce okunmalıdır.

```bash
printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin no\n' | sudo tee /etc/ssh/sshd_config.d/00-hatirla.conf
```

Geçerli ayarları kontrol edin. Üç satırın da `no` olması gerekir:

```bash
sudo sshd -T | grep -E '^(passwordauthentication|kbdinteractiveauthentication|permitrootlogin) '
```

SSH servisini yeniden başlatın:

```bash
sudo systemctl restart ssh
```

Açık oturumu kapatmadan, **yeni bir terminalde** tekrar giriş yapabildiğinizi deneyin:

```bash
ssh yonetici@SUNUCU_IP
```

## 4. Güvenlik duvarı

```bash
sudo ufw allow OpenSSH
```

```bash
sudo ufw allow 80/tcp
```

```bash
sudo ufw allow 443/tcp
```

```bash
sudo ufw allow 443/udp
```

```bash
sudo ufw enable
```

```bash
sudo ufw status
```

Not: Docker, yayımladığı bağlantı noktaları için `ufw` kurallarını atlar. Bu kurulumda dışarıya yalnızca Caddy'nin 80 ve 443 numaralı bağlantı noktaları yayımlanır; bunlar zaten açıktır. Uygulama ve veritabanı yalnızca Docker'ın iç ağındadır, dışarıdan erişilemez.

## 5. Otomatik güvenlik güncellemeleri

```bash
sudo apt-get update
```

```bash
sudo apt-get install -y unattended-upgrades
```

```bash
sudo dpkg-reconfigure -plow unattended-upgrades
```

Soruya **Evet** cevabı verin.

## 6. Docker kurulumu (resmî apt deposu)

```bash
sudo apt-get install -y ca-certificates curl git
```

```bash
sudo install -m 0755 -d /etc/apt/keyrings
```

```bash
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
```

```bash
sudo chmod a+r /etc/apt/keyrings/docker.asc
```

```bash
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
```

```bash
sudo apt-get update
```

```bash
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

Docker komutlarını `sudo` olmadan çalıştırmak için kullanıcınızı `docker` grubuna ekleyin. Bu grup sunucuda `root` yetkisine eşdeğerdir; yalnızca kendi kullanıcınızı ekleyin.

```bash
sudo usermod -aG docker yonetici
```

Grubun geçerli olması için çıkış yapıp yeniden bağlanın, ardından deneyin:

```bash
docker run --rm hello-world
```

## 7. Kodun indirilmesi ve ayarlar

```bash
git clone https://github.com/sudekazan/hatirla.git
```

```bash
cd hatirla/deploy
```

Adım 1 henüz `main` dalına birleştirilmediyse çalışma dalına geçin:

```bash
git switch adim-1-sunucu
```

Ayar dosyasını oluşturun:

```bash
cp .env.example .env
```

Rastgele bir veritabanı parolası ve gizli anahtar üretip dosyaya yazın. Parola iki yere aynı biçimde yazılır:

```bash
PW=$(openssl rand -hex 32); KEY=$(openssl rand -hex 32); sed -i "s/^POSTGRES_PASSWORD=CHANGE_ME/POSTGRES_PASSWORD=$PW/; s/hatirla:CHANGE_ME@/hatirla:$PW@/; s/^HATIRLA_SECRET_KEY=CHANGE_ME/HATIRLA_SECRET_KEY=$KEY/" .env; unset PW KEY
```

Yalnızca açıklama satırında `CHANGE_ME` kalmalıdır. Aşağıdaki komut `1` yazmalıdır:

```bash
grep -c CHANGE_ME .env
```

Dosyayı yalnızca sizin okuyabileceğiniz hale getirin:

```bash
chmod 600 .env
```

`HATIRLA_DOMAIN` satırının alan adınızı gösterdiğini kontrol edin:

```bash
grep HATIRLA_DOMAIN .env
```

`.env` dosyası repoya girmez; kopyasını parola yöneticinizde saklayın. Veritabanı parolası yalnızca veritabanı **ilk kez** oluşturulurken uygulanır; sonradan `.env`'de değiştirmek mevcut veritabanının parolasını değiştirmez.

## 8. Başlatma

```bash
docker compose up -d --build
```

Uygulamanın günlüğünü izleyin. `Running upgrade` (göç) ve `Uvicorn running` satırlarını görünce `Ctrl+C` ile çıkın:

```bash
docker compose logs -f app
```

Üç servisin durumunu görün (`db` ve `app` bir süre sonra `healthy` olur):

```bash
docker compose ps
```

Caddy'nin sertifikayı aldığını görmek için:

```bash
docker compose logs caddy
```

## 9. İlk yönetici

E-posta adresini kendi adresinizle değiştirin. Parola iki kez sorulur; en az 12 karakter olmalıdır.

```bash
docker compose exec app python -m app.cli create-admin --email ad.soyad@example.org
```

Diğer komutlar (`create-user`, `create-participant`, `revoke-device`, `create-demo`, `delete-demo`) için:

```bash
docker compose exec app python -m app.cli --help
```

## 10. Doğrulama

Sağlık ucu `{"status":"ok"}` dönmelidir:

```bash
curl -s https://hatirla.sudenurkazan.com.tr/healthz
```

HSTS başlığı görünmelidir:

```bash
curl -s -D - -o /dev/null https://hatirla.sudenurkazan.com.tr/panel/giris | grep -i strict-transport-security
```

HTTP istekleri HTTPS'e yönlendirilmelidir (`308`):

```bash
curl -s -o /dev/null -w "%{http_code}\n" http://hatirla.sudenurkazan.com.tr/healthz
```

Son olarak tarayıcıda `https://hatirla.sudenurkazan.com.tr/panel/giris` adresini açın ve 9. adımda oluşturduğunuz yöneticiyle giriş yapın.

## 11. Güncelleme

`hatirla/deploy` klasöründe:

```bash
git pull
```

```bash
docker compose up -d --build
```

Veritabanı göçleri uygulama açılırken kendiliğinden uygulanır.

## 12. Unutulmaması gerekenler

- **Gerçek katılımcı verisi gelmeden önce** şifreli disk (LUKS) ve şifreli gece yedeği kurulmalıdır (Adım 5). Aşama 1'de sunucuda yalnızca deneme verisi bulunur.
- Sağlayıcı panelinde VPS'in **otomatik yenilemesi** açık olmalıdır; süre dolarsa sunucu ve veriler silinebilir.
- `.env` dosyasını, IP adresini ve parolaları repoya, ekran görüntülerine ya da herkese açık bir yere koymayın.
