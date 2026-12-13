"""Dağıtım dosyalarının gizlilik ve disk kuralları.

Katılımcıların IP adresi kişisel veridir ve yaklaşık konum verir; tasarım konum
tutulmamasını ister. Uygulama erişim günlüğü yazmaz, konteyner günlükleri döndürülür.
"""

from pathlib import Path

import yaml

REPO = Path(__file__).resolve().parents[2]


def test_app_does_not_write_access_log():
    dockerfile = (REPO / "server" / "Dockerfile").read_text()
    cmd = next(line for line in dockerfile.splitlines() if line.startswith("CMD"))
    assert "--no-access-log" in cmd


def test_container_logs_are_rotated():
    compose = yaml.safe_load((REPO / "deploy" / "docker-compose.yml").read_text())
    for name, service in compose["services"].items():
        logging = service.get("logging") or {}
        options = logging.get("options") or {}
        assert logging.get("driver") == "json-file", name
        assert "max-size" in options and "max-file" in options, name
