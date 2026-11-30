# Changelog

All notable changes to Pacman Updates are listed here. The project follows
[Semantic Versioning](https://semver.org/): `MAJOR.MINOR.PATCH`, tagged `vX.Y.Z`.
The number lives in `metadata.json` (`KPlugin.Version`) and in the README and must
match the newest entry below.

## [1.2.1] - 2026-11-30

### Added

- A German interface. The widget carries its own catalog
  (`contents/locale/de/LC_MESSAGES/plasma_applet_io.github.pacman.updates.mo`),
  which Plasma registers as the applet's translation domain, so the updates
  window, the panel tooltip, the pause menu, both settings pages, the messages the
  helper scripts print and the description in the widget chooser follow Plasma's
  language. The wording uses KDE's own German Plasma terms — *Kontrollleiste*,
  *Systemabschnitt*, *Miniprogramm*, *Aktualisierungen*, *Nicht stören* — and the
  `de` catalog covers every string (67 messages), plurals included.

### Changed

- The translation sources live in `translate/`: `de.po`, the extracted
  `plasma_applet_io.github.pacman.updates.pot` and `build.sh`, which pulls the
  strings out of the QML (`i18n()`) and the helper scripts (`gettext()`) and
  compiles every catalog into `contents/locale/`. A new language is one `.po`
  file plus that script; nothing else has to change.

## [1.2.0] - 2026-11-30

### Added

- The AUR watch list is a setting instead of a fixed package name: *AUR packages
  to watch* (`brave-bin` by default, space-separated). A full check asks the AUR
  for those names, an installed one the AUR is ahead on is listed with an **AUR**
  tag, and names that are not installed are skipped. The list is kept in the
  shared preference file like the placement and the interval, so the panel and
  tray copies agree, and an empty list leaves only the packages of Brave from the
  AUR.
- [Brave from the AUR](https://github.com/kimodelle/brave-aur-installer) is part
  of the check. Its three Brave channels and the names it saved in
  `~/.config/brave-aur-installer/packages.json` are watched without typing them
  in, and the app never has to run: the check reads that file itself (a missing
  file simply adds nothing).
- The updates window has an **Update AUR packages** button for those packages,
  shown while an AUR package has an update and that app is installed; it opens
  it, since it is what builds and installs them. The check for it is one
  `command -v` when the window opens.
- `PACMAN_UPDATES_AUR_URL` points the AUR request at another endpoint, so a
  `file://` JSON fixture can stand in for the AUR and bring the AUR button up on
  demand; the README has the recipe under *Development*.

### Fixed

- The AUR reply parser dropped the last package of every response, because the
  reply has no trailing newline, so one watched package was never checked.
- AUR package names are URL-encoded in the request, so a name containing `+` or
  `@` reaches the AUR intact, and names that are not valid package names are
  skipped instead of being sent.

## [1.1.1] - 2026-11-30

### Fixed

- `##PUPD-END` now counts the AUR lines too, so its number matches the package
  lines printed above it and the total the window shows.
- `screenshots/render-window.sh` sets the window's `repoCount` and `aurCount`, so
  a regenerated README picture keeps an enabled *Install updates* button.

## [1.1.0] - 2026-11-30

### Added

- Brave updates from the AUR. pacman never upgrades an AUR package, so a full
  check asks the AUR's web interface about the installed Brave (`brave-bin`,
  `brave`, the beta and nightly packages) and lists a newer version with an
  **AUR** tag. No repository is added to `pacman.conf` and no AUR helper is
  installed: the check is one HTTPS request, and the AUR entry keeps its place
  while the window refreshes every two seconds from the local database.
- The applet's *About* page links to the GitHub repository (`KPlugin.Website`
  in `metadata.json`).

## [1.0.0] - 2026-11-30

First public release.

### Added

- Plasma 6 panel applet that lists pending pacman upgrades and turns red while
  they are waiting; it can also live in the notification area instead of the panel.
- Resizable updates window with the installed and available version of every
  package, a scrollbar for long lists, and a refresh every two seconds while it
  is open (a local query, no downloads).
- Two install modes: `sudo pacman -Syu` in the terminal, or inside the window
  through `pkexec` with pacman's output streamed line by line and a warning
  before it starts.
- Fallback to the terminal install when `pkexec` is missing, the dialog is
  dismissed or polkit refuses (exit codes 125–127), with the reason in the window.
- Desktop notifications when the number of pending updates changes, plus a mute
  for 1, 2, 6, 12 or 24 hours or indefinitely, available from the window's bell
  button and from the settings page.
- Settings for the check interval, placement and install mode, kept in one shared
  file (`~/.config/pacman-updatesrc`) so the panel and tray copies agree.
- `PKGBUILD` for building an Artix/Arch package, and a screenshot harness that
  renders the window offscreen.
