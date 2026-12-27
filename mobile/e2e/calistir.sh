#!/usr/bin/env bash
# Uçtan uca test: uygulamanın veri katmanı + gerçek sunucu + gerçek PostgreSQL.
#
#   mobile/e2e/calistir.sh
#
# DİKKAT: HATIRLA_DATABASE_URL'deki veritabanının içi silinir. Araç bu yüzden adında "e2e"
# geçmeyen bir veritabanında çalışmaz. Boş bir veritabanı yeter: createdb hatirla_e2e
set -euo pipefail

repo=$(cd "$(dirname "$0")/../.." && pwd)
python=${PYTHON:-$repo/server/.venv/bin/python}
[ -x "$python" ] || python=python
port=${HATIRLA_E2E_PORT:-8765}
export HATIRLA_DATABASE_URL=${HATIRLA_DATABASE_URL:-postgresql+psycopg://hatirla:hatirla@localhost:5432/hatirla_e2e}
HATIRLA_SECRET_KEY=$($python -c 'import secrets; print(secrets.token_urlsafe(48))')
export HATIRLA_SECRET_KEY

# Kapı doluysa test yanlışlıkla başka bir sunucuya gider; en başta durulur.
if ! $python -c "import socket; socket.socket().bind(('127.0.0.1', $port))" 2>/dev/null; then
  echo "Hata: $port numaralı bağlantı noktası dolu. HATIRLA_E2E_PORT ile başka bir numara verin." >&2
  exit 1
fi

HATIRLA_E2E_DIR=$(mktemp -d)
export HATIRLA_E2E_DIR HATIRLA_E2E_BASE="http://127.0.0.1:$port/api/v1"

server=
finish() {
  [ -z "$server" ] || kill "$server" 2>/dev/null || true
  rm -rf "$HATIRLA_E2E_DIR"
}
trap finish EXIT

cd "$repo/server"
$python -m tools.e2e prepare --out "$HATIRLA_E2E_DIR"
$python -m uvicorn --factory app.main:create_app --port "$port" --no-access-log --log-level warning &
server=$!
ready=
for _ in $(seq 60); do
  kill -0 "$server" 2>/dev/null || break
  if $python -c "import urllib.request as u; u.urlopen('http://127.0.0.1:$port/healthz', timeout=2)" 2>/dev/null; then
    ready=1
    break
  fi
  sleep 0.5
done
if [ -z "$ready" ]; then
  echo "Hata: sunucu açılmadı." >&2
  exit 1
fi

(cd "$repo/mobile" && flutter test e2e/real_server_test.dart)
cd "$repo/server"
$python -m tools.e2e check --dir "$HATIRLA_E2E_DIR"
