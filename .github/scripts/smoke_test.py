"""Start SearXNG AQUA through its launcher, use it, close it and check it is gone.

usage: smoke_test.py <folder with the unpacked release or a checkout>
"""

import ctypes
import hashlib
import http.server
import os
import pathlib
import re
import signal
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(sys.argv[1]).resolve()
BASE = "http://127.0.0.1:8855"
WINDOWS = sys.platform == "win32"
WORK = pathlib.Path(tempfile.mkdtemp())
LOG = WORK / "launcher.log"


def get(path):
    try:
        with urllib.request.urlopen(BASE + path, timeout=30) as response:
            return response.status, response.headers.get_content_type(), response.read().decode("utf-8")
    except (urllib.error.URLError, OSError) as error:
        if isinstance(error, urllib.error.HTTPError):
            return error.code, "", ""
        return 0, "", ""


def check(condition, message):
    if not condition:
        if LOG.exists():
            print(LOG.read_text("utf-8", "replace"))
        sys.exit(f"FAIL: {message}")
    print(f"ok: {message}", flush=True)


def wait_for(condition, seconds):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if condition():
            return True
        time.sleep(0.5)
    return False


def check_site(process):
    # The first start from a checkout also installs the Python packages.
    wait_for(lambda: get("/")[0] == 200 or process.poll() is not None, 420)
    status, _, home = get("/")
    check(status == 200, "home page answers with 200")
    title = re.search(r"<title>(.*?)</title>", home, re.S)
    check(title and "AQUA" in title.group(1), "home page has the AQUA title")
    check("(AQUA 1." in home, "home page shows the AQUA version")

    stylesheet = re.search(r'href="(/static/[^"]*sxng-ltr\.min\.css)', home)
    check(stylesheet, "home page links its stylesheet")
    status, content_type, css = get(stylesheet.group(1))
    check(status == 200 and content_type == "text/css" and "#482182" in css, f"{stylesheet.group(1)} is served")

    status, _, page = get("/preferences")
    check(status == 200 and "<form" in page, "/preferences works")

    # The hash plugin answers locally. The engines may or may not be reachable from here.
    status, _, page = get("/search?q=sha1+aqua&language=en")
    digest = hashlib.sha1(b"aqua").hexdigest()
    check(status == 200 and digest in page, "a search returns the hash plugin's answer")
    print(f"info: {page.count('<article')} search engine results", flush=True)


def package_processes():
    script = "Get-Process python* | Where-Object { $_.Path } | ForEach-Object { $_.Path }"
    result = subprocess.run(["powershell", "-NoProfile", "-Command", script], capture_output=True, text=True)
    return [line for line in result.stdout.splitlines() if line.lower().startswith(str(ROOT).lower())]


def check_stopped(process):
    check(wait_for(lambda: process.poll() is not None, 30), "launcher ended")
    check(wait_for(lambda: get("/")[0] == 0, 30), "server stopped with it")
    if WINDOWS:
        check(wait_for(lambda: not package_processes(), 15), "no Python process is left")


def run_launcher(env=None):
    result = subprocess.run(
        ["cmd.exe", "/c", str(ROOT / "SearXNG-AQUA.cmd")],
        stdin=subprocess.DEVNULL,
        capture_output=True,
        text=True,
        errors="replace",
        timeout=120,
        env=env,
    )
    return result.returncode, result.stdout


def console_windows():
    """Return the classic console windows whose title is the launcher's."""
    user32 = ctypes.windll.user32
    user32.FindWindowExW.restype = ctypes.c_void_p
    user32.FindWindowExW.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_wchar_p, ctypes.c_wchar_p]
    user32.GetWindowTextW.argtypes = [ctypes.c_void_p, ctypes.c_wchar_p, ctypes.c_int]
    found = []
    window = user32.FindWindowExW(None, None, "ConsoleWindowClass", None)
    while window:
        title = ctypes.create_unicode_buffer(256)
        user32.GetWindowTextW(window, title, 256)
        # Windows puts "Administrator: " in front when the console is elevated.
        if title.value.endswith("SearXNG AQUA"):
            found.append(window)
        window = user32.FindWindowExW(None, window, "ConsoleWindowClass", None)
    return found


def close_window(window):
    """Close a window the way its X button does."""
    post = ctypes.windll.user32.PostMessageW
    post.argtypes = [ctypes.c_void_p, ctypes.c_uint, ctypes.c_void_p, ctypes.c_void_p]
    wm_close = 0x0010
    return bool(post(window, wm_close, None, None))


def test_linux():
    opened = WORK / "opened"
    fake = WORK / "xdg-open"
    fake.write_text(f'#!/bin/sh\necho "$1" > "{opened}"\n')
    fake.chmod(0o755)
    env = dict(os.environ, PATH=f"{WORK}:{os.environ['PATH']}")
    with LOG.open("w") as log:
        process = subprocess.Popen(
            [ROOT / "bin/searxng-aqua-console"], stdout=log, stderr=log, env=env, start_new_session=True
        )
        check_site(process)
        check(wait_for(opened.exists, 10), "launcher opened the browser")
        # Konsole sends SIGHUP to the session when its window closes.
        os.killpg(process.pid, signal.SIGHUP)
        check_stopped(process)


def test_windows_errors():
    server = http.server.HTTPServer(("127.0.0.1", 8855), http.server.SimpleHTTPRequestHandler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    code, output = run_launcher()
    server.shutdown()
    server.server_close()
    check(code == 1 and "Port 8855 is already in use by python" in output, "a busy port gives a clear error")

    if not (ROOT / "python").exists() and not (ROOT / "app/venv").exists():
        env = dict(os.environ, PATH=os.environ["SystemRoot"] + r"\System32")
        code, output = run_launcher(env)
        check(code == 1 and "needs Python 3.11 or newer" in output, "missing Python gives a clear error")


def check_windows_settings():
    settings = ROOT / "app/searx/settings.yml"
    key = re.search(r'^  secret_key: "([0-9a-f]{64})"', settings.read_text("utf-8"), re.M)
    check(key, "settings.yml has a random secret key")
    acl = subprocess.run(["icacls", settings], capture_output=True, text=True, check=True).stdout
    check(acl.count(":(") == 2 and "Users" not in acl.replace(str(settings), ""), "only the user can read settings.yml")
    return key.group(1)


def test_windows():
    test_windows_errors()

    # Run once with the output in a file, so a failure shows the log.
    with LOG.open("w") as log:
        process = subprocess.Popen(
            ["cmd.exe", "/c", str(ROOT / "SearXNG-AQUA.cmd")],
            stdin=subprocess.DEVNULL,
            stdout=log,
            stderr=log,
            cwd=WORK,
        )
        check_site(process)
        key = check_windows_settings()
        code, output = run_launcher()
        check(code == 0 and "already running" in output, "a second start only opens the browser")
        # taskkill also reports an error when a child exits before its turn, so check the result below.
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(process.pid)], check=False, capture_output=True)
        check_stopped(process)
    print(LOG.read_text("utf-8", "replace"))
    LOG.unlink()

    shortcut = pathlib.Path(os.environ["APPDATA"], "Microsoft/Windows/Start Menu/Programs/SearXNG AQUA.lnk")
    subprocess.run(["cmd.exe", "/c", str(ROOT / "packaging/install-windows.cmd")], stdin=subprocess.DEVNULL, check=True)
    check(shortcut.exists(), "installer added the Start menu shortcut")

    # conhost gives the classic console window even if Windows Terminal is the default.
    process = subprocess.Popen(
        ["conhost.exe", "cmd.exe", "/c", str(shortcut)], creationflags=subprocess.CREATE_NEW_CONSOLE, cwd=WORK
    )
    check_site(process)
    check(check_windows_settings() == key, "the secret key is kept")
    windows = console_windows()
    check(len(windows) == 1, "the launcher has one console window with its title")
    check(close_window(windows[0]), "sent the close message to that window")
    check_stopped(process)

    subprocess.run(
        ["cmd.exe", "/c", str(ROOT / "packaging/uninstall-windows.cmd")], stdin=subprocess.DEVNULL, check=True
    )
    check(not shortcut.exists(), "uninstaller removed the shortcut")


check(get("/")[0] == 0, "port 8855 is free")
if WINDOWS:
    test_windows()
else:
    test_linux()
