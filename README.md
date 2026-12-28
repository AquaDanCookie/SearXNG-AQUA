<p align="center">
  <img src="packaging/searxng-aqua.svg?v=2" width="112" alt="SearXNG AQUA icon">
</p>

<h1 align="center">SearXNG AQUA</h1>

<p align="center">
  A privacy-focused SearXNG metasearch front end with the AQUA theme, a custom
  RAMA-derived interface, and desktop launchers for Linux (Konsole) and Windows.
</p>

<p align="center">
  <img alt="Python" src="https://emblem.xdan.cc/badge.svg?label=python&amp;message=3.11%2B&amp;look=connected&amp;labelColor=%233D3D3D&amp;color=%23482182&amp;icon=python">
  <img alt="Platform: Linux | Windows" src="https://emblem.xdan.cc/badge.svg?label=platform&amp;message=Linux%20%7C%20Windows&amp;look=connected&amp;labelColor=%233D3D3D&amp;color=%23482182&amp;icon=linux">
  <img alt="License" src="https://emblem.xdan.cc/badge.svg?label=license&amp;message=AGPL-3.0&amp;look=connected&amp;labelColor=%233D3D3D&amp;color=%23482182&amp;icon=material-symbols:license">
</p>

<p align="center">
  <img src="docs/images/home.jpg?v=2" alt="SearXNG AQUA home page">
</p>

---

SearXNG AQUA is a local fork and customisation of
[SearXNG](https://github.com/searxng/searxng) and the
[SearXNG RAMA](https://github.com/Nomadcxx/searxng-RAMA) theme. It is not
affiliated with or endorsed by either upstream project.

## Features

- AQUA wordmark, page title and footer.
- Five colour controls for accent, background, cards, text and muted text.
  Values are stored in the browser and applied on every page.
- Search UI fixes for the image viewer, infobox spacing, category pill borders,
  pagination boxes and Previous/Next alignment.
- A back-to-top button that scrolls the page, with Left and Right placement
  under Preferences > User Interface.
- Home glow and favicon that follow the chosen accent.
- A launcher with live logs for Konsole on Linux and for the Windows console.
  Closing the window stops the server.
- Desktop entry and systemd template for Linux, Start menu shortcut for Windows.

## Quick start on Windows

You need 64-bit Windows 10 or 11 on an x86-64 PC. The zip includes Python and
every package, so there is nothing else to install.

1. Download `SearXNG-AQUA-<version>-x86_64-windows.zip` from
   [Releases](https://github.com/AquaDanCookie/SearXNG-AQUA/releases) and
   extract all of it to a folder you can write to, such as Documents.
2. Double-click `SearXNG-AQUA.cmd`. The script is unsigned, so Windows may show
   a SmartScreen or security warning the first time. Choose More info > Run
   anyway, or Run.

The first start creates `app\searx\settings.yml` with a random `secret_key` that
only your Windows account can read. The launcher opens <http://localhost:8855/>
once the server is ready. Closing the window stops the server.

To add SearXNG AQUA to the Start menu, run `packaging\install-windows.cmd`. To
uninstall, run `packaging\uninstall-windows.cmd` and delete the folder.

### Windows from source

With Python 3.11 or newer and Git installed:

```bat
git clone https://github.com/AquaDanCookie/SearXNG-AQUA.git
cd SearXNG-AQUA
SearXNG-AQUA.cmd
```

The first start creates `app\venv`, installs the packages from
`app\requirements.txt` and writes `settings.yml`. Later starts reuse them.

## Quick start on Linux

Requirements: Python 3.11 or newer, a C toolchain and the SearXNG system
libraries (`libxml2`, `libxslt`, `libffi`, `openssl`, `zlib`). On Arch Linux,
the packages used by `searxng-rama` cover these.

Clone the repository, or download `SearXNG-AQUA-<version>-linux.tar.gz` from
[Releases](https://github.com/AquaDanCookie/SearXNG-AQUA/releases), extract it
and run the same commands from its folder.

```bash
git clone https://github.com/AquaDanCookie/SearXNG-AQUA.git
cd SearXNG-AQUA

python3 -m venv app/venv
app/venv/bin/pip install -r app/requirements.txt

cp app/searx/settings.example.yml app/searx/settings.yml
# Edit app/searx/settings.yml and set server.secret_key to a unique value.

./bin/searxng-aqua-console
```

The launcher opens <http://localhost:8855/> once the server is ready and keeps
the server attached to its Konsole window. Closing the window stops it.

The example settings bind to `127.0.0.1` and use port `8855`. Change
`server.bind_address` only if you want LAN access.

### Desktop shortcut

```bash
./packaging/install-desktop.sh
```

This installs a per-user KDE/XDG desktop entry, an AQUA icon, and a
`~/.local/bin/searxng-aqua-console` symlink. The app then appears as
SearXNG AQUA in the application menu.

## Configuration

The active configuration is `app/searx/settings.yml` (ignored by git). Start
from `app/searx/settings.example.yml` and set at least the values below. The
Windows launcher creates the file for you.

```yaml
general:
  instance_name: "SearXNG AQUA Edition"
server:
  port: 8855
  bind_address: "127.0.0.1"
  limiter: false
  secret_key: "CHANGE_ME"
```

The active `settings.yml` is excluded from the repository so personal keys and
engine choices stay local.

The launchers open port `8855`. If you change `server.port`, also set the
`SEARXNG_AQUA_URL` environment variable, for example to
`http://localhost:9000/`.

### Theme colours and layout

Open Preferences > User Interface.

Theme colours provides five colour pickers and a Reset to theme button. The
values are stored in browser storage for the `http://localhost:8855/` origin.
The shipped default accent is the AQUA purple `#482182`; Reset to theme returns
to it.

Back to top button offers Left side and Right side.

### systemd (optional)

`packaging/searxng-aqua.service.in` is a template for a system service. Replace
`@USER@` and `@APP_DIR@`, install the unit, and enable it only if you do not
want to use the Konsole launcher.

### Arch / AUR base (optional)

The repository is a full source tree and does not require the AUR package.
`packaging/` contains the desktop entry, icon and systemd template.

## Project layout

```text
app/                 SearXNG source tree with the prebuilt theme
bin/                 Konsole launcher and Windows launcher script
SearXNG-AQUA.cmd     Starts the Windows launcher
fixes/               Reapplied UI-fix CSS and JS source
packaging/           Desktop, systemd, Windows and icon helpers, release script
docs/images/         README screenshot
```

The UI fix CSS and JS are in `fixes/` and already applied to the shipped theme
bundles under `app/searx/static/themes/simple/`. No build step is required.

## Updating

```bash
git pull
app/venv/bin/pip install -r app/requirements.txt
```

Your `app/searx/settings.yml` is ignored by git and is preserved. In a Windows
checkout, `git pull` is enough: the launcher installs changed packages on the
next start.

To update the Windows zip, extract the new one to a new folder and copy
`app\searx\settings.yml` from the old folder to the same place in the new one.
Run `packaging\install-windows.cmd` again if you use the Start menu shortcut.

## Known limitations

- Upstream SearXNG does not officially support Windows. GitHub's Windows runner
  starts each build, opens the home and preferences pages and runs a search.
- Both launchers use Flask's built-in server, which is meant for local use. Do
  not expose it to the internet.
- In the classic Windows console, selecting text pauses the server until you
  press Enter or Esc.
- The systemd template and the server scripts in `app/utils` are for Linux. The
  Windows zip leaves out `app/utils` and `app/docs`.

## Version

- AQUA 1.2.0
- Based on SearXNG RAMA 1.1.3 and SearXNG `2026.11.5+3e95f6cd2`

The user-facing brand is AQUA. The packaging and upstream source still use the
`searxng-rama` package name, the `/opt` path, theme variant file names and
`RAMA-UI-FIX` marker names for compatibility.

## Credits

- [SearXNG](https://github.com/searxng/searxng): the metasearch engine, AGPL-3.0.
- [SearXNG RAMA](https://github.com/Nomadcxx/searxng-RAMA): the RAMA theme and
  package base, AGPL-3.0.
- AQUA branding, UI fixes and local integration in this fork.

## License

Distributed under the GNU Affero General Public License v3.0. See
[LICENSE](LICENSE). SearXNG and SearXNG RAMA are also AGPL-3.0 projects.

The Windows zip also contains Python and other open source packages. Their
licences are listed in
[THIRD-PARTY-NOTICES.txt](packaging/windows/THIRD-PARTY-NOTICES.txt).
