"""Paket sürümleri kilitli olmalı: aynı koddan her derlemede aynı sürümler kurulur.

Kilit dosyalarını yenilemek için: server/README.md, "Paket sürümleri".
"""

import re
import tomllib
from importlib.metadata import version
from pathlib import Path

import pytest
from packaging.requirements import Requirement
from packaging.utils import canonicalize_name

SERVER = Path(__file__).resolve().parents[1]
WORKFLOWS = SERVER.parent / ".github" / "workflows"
RUNTIME, DEV = "requirements.txt", "requirements-dev.txt"


def _locked(name: str) -> dict[str, Requirement]:
    lines = (SERVER / name).read_text().splitlines()
    found = [Requirement(line.rstrip("\\").strip()) for line in lines if re.match(r"[A-Za-z0-9]", line)]
    return {canonicalize_name(r.name): r for r in found}


def _pin(requirement: Requirement) -> str:
    (spec,) = requirement.specifier
    assert spec.operator == "==", requirement
    return spec.version


def _declared(*extras: str) -> list[Requirement]:
    project = tomllib.loads((SERVER / "pyproject.toml").read_text())["project"]
    lines = project["dependencies"] + [d for e in extras for d in project["optional-dependencies"][e]]
    return [r for r in map(Requirement, lines) if r.name != project["name"]]


@pytest.mark.parametrize(("name", "extras"), [(RUNTIME, ()), (DEV, ("analysis", "dev"))])
def test_every_declared_package_is_locked(name, extras):
    locked = _locked(name)
    for requirement in _declared(*extras):
        pinned = locked.get(canonicalize_name(requirement.name))
        assert pinned is not None, f"{requirement.name} {name} içinde yok"
        assert requirement.specifier.contains(_pin(pinned)), requirement


def test_tests_run_with_the_versions_of_the_image():
    dev = _locked(DEV)
    for name, requirement in _locked(RUNTIME).items():
        assert _pin(dev[name]) == _pin(requirement), name


def test_installed_versions_match_the_lock():
    for name, requirement in _locked(DEV).items():
        if requirement.marker is None or requirement.marker.evaluate():
            assert version(name) == _pin(requirement), name


def test_image_and_ci_install_from_the_lock():
    assert f"--require-hashes -r {RUNTIME}" in (SERVER / "Dockerfile").read_text()
    for workflow in ("server.yml", "e2e.yml"):
        assert f"--require-hashes -r server/{DEV}" in (WORKFLOWS / workflow).read_text(), workflow
