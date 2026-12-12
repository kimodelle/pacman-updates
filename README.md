# Pacman Updates

A Plasma 6 applet for pacman systems. It checks for updates, lists them in a
window and installs them, and can watch AUR packages, integrating with
[Brave from the AUR](https://github.com/kimodelle/brave-aur-installer), which exists for the rare times you want a package from the AUR but refuse to install an AUR helper or enable the repository.

![Plasma 6](https://img.shields.io/badge/Plasma-6-blue)
![Version](https://img.shields.io/badge/version-1.2.4-blue)
![License](https://img.shields.io/badge/license-GPL--3.0--or--later-green)

![The updates window](screenshots/updates-window.png)

![The in-window upgrade warning](screenshots/install-warning.png)

![The panel icon and system tray placement](screenshots/placements.png)

## Install

Download `io.github.pacman.updates-1.2.4.plasmoid` from
[Releases](https://github.com/kimodelle/pacman-updates/releases/latest), then:

```sh
kpackagetool6 -t Plasma/Applet -i ~/Downloads/io.github.pacman.updates-1.2.4.plasmoid
plasmashell --replace &
```

Or run `./install.sh` in a checkout. `--bundle [DIR]` writes a `.plasmoid`
instead of installing; `--remove` uninstalls.

Add **Pacman Updates** from *Panel → Enter Edit Mode → Add Widgets*.

## Features

- Checks every 1–120 minutes; the panel icon turns red while updates are pending.
- Resizable list of installed and available versions.
- `pacman -Syu` in a terminal or inside the window.
- Notifications when the count changes, with a mute timer.
- Optional system tray placement and AUR watch list.

## Requirements

Plasma 6, `pacman` and `kpackagetool6`; `gettext` for checkout installs;
`polkit` with an agent for in-window upgrades; `notify-send`, `gdbus`, `busctl`
or `kdialog` for notifications; optional `fakeroot` for the unprivileged sync.
Checking for updates needs no root.

## Usage

Hover the icon for the count and last result; click to open the window.
**Install updates** runs `pacman -Syu`. The bell mutes notifications for 1, 2, 6,
12 or 24 hours, or indefinitely. The list refreshes every two seconds without
downloading the sync databases.

## Settings

- **Check for updates every:** 1–120 minutes; default 5.
- **AUR packages to watch:** space-separated; default `brave-bin`. Uninstalled
  names are skipped; an empty list watches only Brave from the AUR.
- **Use the notification area instead of the panel** and **Run the upgrade
  inside the updates window** (off by default).
- **Notifications:** on or muted.

Panel and tray share `~/.config/pacman-updatesrc`.

## How it works

`contents/bin/check-updates` syncs fresh databases into a temporary dbpath and
runs `pacman -Qu` against them, falling back to the installed ones. It never
writes to the system database, adds nothing to `pacman.conf` and installs no
helper. The AUR list is one request to `aur.archlinux.org/rpc/v5/info`.

The open window runs `--local` every two seconds, which queries the installed
database and keeps the last check's results until those packages are upgraded or
removed, then `--aur-only` for the AUR side.

## Installing updates

Off, the installer opens a terminal and runs `sudo pacman -Syu`. On, `pkexec`
runs pacman in the window with `--noconfirm`, after a warning and an *Open in
terminal* option. Without `pkexec`, it explains why and uses the terminal.

## Files

```text
metadata.json                     applet metadata
install.sh                        install, remove, bundle
contents/ui/                      panel logic, updates window, settings
contents/bin/                     check, install, notify, tray mode, AUR
translate/                        string extraction and German catalog
tests/                            regression tests
screenshots/                      README images and their harness
```

`./install.sh` packages only `metadata.json`, `contents/`, `README.md` and
`LICENSE`.

## Development

```sh
qmllint -I /usr/lib/qt6/qml contents/ui/*.qml contents/config/config.qml
bash -n install.sh translate/build.sh screenshots/render-window.sh
bash tests/test-translate-build.sh
bash tests/test-local-refresh.sh
```

`bash screenshots/render-window.sh` rebuilds `updates-window.png`; add
`--confirm` for `install-warning.png`. After changing `contents/`, run
`./install.sh` and restart plasmashell.

## Translations

Edit `translate/de.po`, then run `./translate/build.sh` (`--pot` extracts the
strings first). The build fails on untranslated, fuzzy, missing-source or
mismatched-placeholder entries.

## Release

Bump `KPlugin.Version`, the README badge and `CHANGELOG.md`, run
`./install.sh --bundle .`, then tag `vX.Y.Z` and publish the `.plasmoid` and
screenshots. Notes are in [RELEASE_NOTES.md](RELEASE_NOTES.md).

## Troubleshooting

- **No icon:** run `plasmashell --replace &` and add the widget again.
- **No update list:** run `bash contents/bin/check-updates` and look for
  `##PUPD-ERR`.
- **No terminal found:** install one from `contents/bin/install-updates`, or set
  `$TERMINAL`.
- **No password dialog:** install `pkexec` and a polkit agent.
- **No notifications:** test
  `bash contents/bin/notify-updates "Test" "body"`.
- **AUR package missing:** check that it is installed and watched; test with
  `bash contents/bin/check-updates --aur name`.
- **Check timeout:** raise `PACMAN_UPDATES_SYNC_TIMEOUT`.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
