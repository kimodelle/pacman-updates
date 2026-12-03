# Changelog

Pacman Updates follows [Semantic Versioning](https://semver.org/). Versions are
tagged `vX.Y.Z`; `KPlugin.Version`, the README badge and the newest entry below
must agree.

## [1.2.3] - 2026-12-03

### Fixed

- An AUR package leaves the open window once it is installed, instead of
  staying listed until the next full check.

### Added

- `tests/test-keep-aur.sh`, a regression test for the AUR refresh.

## [1.2.2] - 2026-12-01

### Fixed

- Keep newly published updates visible until they are installed or removed.
- Resolve relative `./install.sh --bundle` output directories.
- Fail translation builds on untranslated, fuzzy, missing-source or
  mismatched-placeholder entries.

### Added

- `tests/test-translate-build.sh`, a regression test for the translation guard.

## [1.2.1] - 2026-11-30

### Added

- German interface, using KDE's Plasma terminology.

### Changed

- Translation sources live in `translate/`; `translate/build.sh` extracts strings
  and compiles the catalog into the widget.

## [1.2.0] - 2026-11-30

### Added

- Configurable AUR watch list and Brave from the AUR integration.
- **Update AUR packages** button.
- `PACMAN_UPDATES_AUR_URL` for testing the AUR request offline.

### Fixed

- The AUR parser no longer drops the last package in a response.
- AUR package names are URL-encoded correctly.

## [1.1.1] - 2026-11-30

### Fixed

- `##PUPD-END` counts AUR packages too.
- The screenshot harness now sets the counts needed by the install button.

## [1.1.0] - 2026-11-30

### Added

- AUR update checks for Brave packages, without an AUR helper or repository.
- Repository link in the applet's About page.

## [1.0.0] - 2026-11-30

### Added

- Plasma 6 panel and system tray widget with a resizable updates window.
- Terminal and in-window `pacman -Syu` install modes.
- Desktop notifications with a mute timer.
- Shared settings and an offscreen screenshot harness.
