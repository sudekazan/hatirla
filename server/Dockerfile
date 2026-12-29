FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    MPLCONFIGDIR=/tmp/matplotlib

# PDF raporu (WeasyPrint) için sistem kitaplıkları ve yazı tipi.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        libpango-1.0-0 libpangoft2-1.0-0 libharfbuzz-subset0 fonts-dejavu-core \
    && rm -rf /var/lib/apt/lists/*

RUN useradd --create-home --shell /usr/sbin/nologin app

WORKDIR /srv
# Sürümler kilit dosyasından gelir; aynı koddan her derlemede aynı paketler kurulur.
COPY requirements.txt /srv/
RUN pip install --no-cache-dir --require-hashes -r requirements.txt
COPY . /srv
RUN pip install --no-cache-dir --no-deps .

USER app
EXPOSE 8000

# Göçler her açılışta uygulanır. app dışarıya bağlantı noktası açmaz, yalnızca Caddy
# ona ulaşır; bu yüzden --forwarded-allow-ips='*' güvenlidir.
# Erişim günlüğü kapalıdır: her satır katılımcının IP adresini (kişisel veri) içerirdi.
# Hatalar yine günlüğe yazılır.
CMD ["sh", "-c", "alembic upgrade head && exec uvicorn --factory app.main:create_app --host 0.0.0.0 --port 8000 --proxy-headers --forwarded-allow-ips='*' --no-access-log"]
