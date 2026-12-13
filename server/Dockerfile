FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

RUN useradd --create-home --shell /usr/sbin/nologin app

WORKDIR /srv
COPY . /srv
RUN pip install --no-cache-dir .

USER app
EXPOSE 8000

# Göçler her açılışta uygulanır. app dışarıya bağlantı noktası açmaz, yalnızca Caddy
# ona ulaşır; bu yüzden --forwarded-allow-ips='*' güvenlidir.
# Erişim günlüğü kapalıdır: her satır katılımcının IP adresini (kişisel veri) içerirdi.
# Hatalar yine günlüğe yazılır.
CMD ["sh", "-c", "alembic upgrade head && exec uvicorn --factory app.main:create_app --host 0.0.0.0 --port 8000 --proxy-headers --forwarded-allow-ips='*' --no-access-log"]
