# Changelog

## [1.2.0] (2026-12-28)

### Added

- Windows release zip with Python and all packages included. Extract it and
  double-click `SearXNG-AQUA.cmd`.
- Windows launcher that shows the live log, creates `settings.yml` with a random
  secret key, opens the browser when the server answers, and stops the server
  when its window closes. It says so when port 8855 is taken or, in a source
  checkout, when Python 3.11 or newer is missing.
- Start menu shortcut for Windows: `packaging\install-windows.cmd` adds it and
  `packaging\uninstall-windows.cmd` removes it.

### Changed

- The default accent is now the AQUA purple `#482182` instead of red. The
  wordmark, icons, favicon and home glow use it too. A custom accent saved in
  your browser is kept.
- The Linux download is now named `SearXNG-AQUA-v1.2.0-linux.tar.gz`. There is no
  separate `.sha256` file; GitHub shows the checksum next to each download.
- Four server templates in `app/utils/templates` end in `.socket` instead of
  `:socket`, because Windows does not allow a colon in file names.

### Fixed

- The repository could not be checked out on Windows.
- The server did not start on Windows because it imported a Unix-only module.
- Pages on Windows linked to theme files that do not exist, so they had no
  styling.

## [1.1.3] (2026-11-06)

### Added

- AQUA wordmark, page title and footer.
- Five colour controls for accent, background, cards, text and muted text.
  The favicon and home glow follow the chosen accent.
- Back-to-top placement preference (Left or Right) alongside the working
  back-to-top control.
- Portable Konsole launcher, desktop installer and systemd template.
- Sanitised `settings.example.yml`; the active settings file is excluded from
  the repository.

### Changed

- Replaced user-facing RAMA strings with AQUA.
- Adjusted pagination boxes and Previous/Next alignment.
- Adjusted category pill borders, viewer toolbar, infobox spacing and result
  layout.

### Fixed

- Category pill bottom borders on selected chips.
- Back-to-top changed only the URL hash instead of scrolling the page.
- Home glow and favicon ignored the custom accent.
- Pagination rendered a box inside a box, and chevrons sat below centre.
- The launcher left the server running when its Konsole window closed.
