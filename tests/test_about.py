"""Tests for `freefall about` (text and JSON output)."""

from __future__ import annotations

import json

from freefall import __version__
from freefall.cli import main


def test_about_text_prints_description_platforms_and_safety(capsys) -> None:
    assert main(["about"]) == 0
    out = capsys.readouterr().out
    assert f"Freefall {__version__}" in out
    assert "Windows 11" in out
    assert "Ubuntu" in out and "Rocky Linux" in out and "Oracle Linux" in out
    assert "Esc twice" in out
    assert "MIT" in out


def test_about_json_is_structured(capsys) -> None:
    assert main(["about", "--json"]) == 0
    data = json.loads(capsys.readouterr().out)
    assert data["name"] == "Freefall"
    assert data["version"] == __version__
    assert set(data["platforms"]) == {"macos", "windows", "linux"}
    assert "dry-run" in data["modes"]
    assert data["license"] == "MIT"
    assert data["links"]["website"] == "https://freefall.run"
