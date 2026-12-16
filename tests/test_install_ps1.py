"""The Windows PowerShell one-line installer (docs/install.ps1).

Runs the real script against a fake release folder (file:// URL) with a good
hash, bad hash, missing entry, malformed entry, insecure URL scheme, and wrong
architecture. A bad or missing hash must fail and install nothing. No network,
no UAC, nothing outside tmp_path."""

from __future__ import annotations

import hashlib
import os
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "docs" / "install.ps1"
MSI = "Freefall-windows-x64.msi"

PWSH = shutil.which("pwsh") or (shutil.which("powershell") if sys.platform == "win32" else None)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_sums(release: Path, entries: dict[str, str]) -> None:
    (release / "SHA256SUMS").write_text("".join(f"{h}  {n}\n" for n, h in entries.items()), encoding="utf-8")


def run_ps1(tmp_path: Path, release_url: str, **extra: str) -> subprocess.CompletedProcess:
    if PWSH is None:
        pytest.skip("needs PowerShell")
    tmpdir = tmp_path / "t"
    tmpdir.mkdir(exist_ok=True)
    env = {
        **os.environ,
        "FREEFALL_RELEASE_URL": release_url,
        "FREEFALL_TMPDIR": str(tmpdir),
        "FREEFALL_VERIFY_ONLY": "1",
        "FREEFALL_ARCH": "X64",
        **extra,
    }
    cmd = [PWSH, "-NoProfile", "-NonInteractive"]
    if sys.platform == "win32":
        cmd += ["-ExecutionPolicy", "Bypass"]
    cmd += ["-File", str(SCRIPT)]
    return subprocess.run(
        cmd,
        env=env,
        capture_output=True,
        text=True,
        timeout=60,
    )


def leftovers(tmp_path: Path) -> list[Path]:
    return list((tmp_path / "t").iterdir())


@pytest.fixture
def win_release(tmp_path: Path) -> Path:
    release = tmp_path / "release"
    release.mkdir()
    (release / MSI).write_bytes(b"fake-msi-payload\n")
    return release


def test_script_runs_only_from_its_last_line() -> None:
    """A download cut short must run nothing: all work happens in the final call."""
    lines = [
        ln.strip()
        for ln in SCRIPT.read_text(encoding="utf-8").splitlines()
        if ln.strip() and not ln.strip().startswith("#")
    ]
    assert lines[-1].startswith("try { Invoke-FreefallInstall }")


def test_good_hash_verifies_and_cleans_up(tmp_path: Path, win_release: Path) -> None:
    expected = sha256(win_release / MSI)
    write_sums(win_release, {MSI: expected.upper()})
    r = run_ps1(tmp_path, win_release.as_uri())
    assert r.returncode == 0, r.stdout + r.stderr
    assert f"Checksum OK ({MSI}): {expected}" in r.stdout
    assert not leftovers(tmp_path)


@pytest.mark.parametrize("mode", ["bad", "missing", "malformed"])
def test_bad_or_missing_hash_fails_closed(tmp_path: Path, win_release: Path, mode: str) -> None:
    good = sha256(win_release / MSI)
    if mode == "bad":
        write_sums(win_release, {MSI: good[:-1] + ("0" if good[-1] != "0" else "1")})
    elif mode == "missing":
        write_sums(win_release, {"Freefall-other.msi": good})
    else:
        write_sums(win_release, {MSI: good[:40]})
    r = run_ps1(tmp_path, win_release.as_uri())
    assert r.returncode != 0
    assert "nothing was installed" in (r.stdout + r.stderr)
    assert not leftovers(tmp_path)


def test_insecure_http_url_is_refused(tmp_path: Path) -> None:
    r = run_ps1(tmp_path, "http://example.com/releases")
    assert r.returncode != 0
    assert "only https://" in (r.stdout + r.stderr)


def test_non_x64_arch_is_refused(tmp_path: Path, win_release: Path) -> None:
    write_sums(win_release, {MSI: sha256(win_release / MSI)})
    r = run_ps1(tmp_path, win_release.as_uri(), FREEFALL_ARCH="Arm64")
    assert r.returncode != 0
    assert "x64" in (r.stdout + r.stderr)
    assert not leftovers(tmp_path)
