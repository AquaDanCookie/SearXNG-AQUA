# SPDX-License-Identifier: AGPL-3.0-or-later
"""Checks for code that differs between Linux and Windows."""

import asyncio
import pathlib
import zoneinfo

from searx import settings, valkeydb, webutils
from searx.network import client

REPO = pathlib.Path(__file__).parents[2]


def test_static_files_use_forward_slashes():
    files = webutils.get_static_file_list()
    assert "themes/simple/sxng-ltr.min.css" in files
    assert not [name for name in files if "\\" in name]


def test_result_templates_use_forward_slashes():
    templates = webutils.get_result_templates(settings["ui"]["templates_path"])
    assert "simple/result_templates/images.html" in templates


def test_network_loop_supports_add_reader():
    assert isinstance(client.get_loop(), asyncio.SelectorEventLoop)


def test_time_zones_are_available():
    assert zoneinfo.ZoneInfo("Asia/Tokyo").key == "Asia/Tokyo"


def test_valkey_failure_is_logged(monkeypatch):
    url = "valkey://127.0.0.1:1/0"
    monkeypatch.setattr(valkeydb, "get_setting", lambda name: url if name == "valkey.url" else None)
    assert valkeydb.initialize() is False


def test_file_names_are_valid_on_windows():
    names = [path.name for path in (REPO / "app" / "utils").rglob("*")]
    assert names
    assert not [name for name in names if set(name) & set('<>:"|?*')]


def test_launcher_knows_the_example_key():
    example = (REPO / "app/searx/settings.example.yml").read_text("utf-8")
    launcher = (REPO / "bin/searxng-aqua-console.ps1").read_text("utf-8")
    assert 'secret_key: "CHANGE_ME_BEFORE_STARTING"' in example
    assert "$Placeholder = 'CHANGE_ME_BEFORE_STARTING'" in launcher
