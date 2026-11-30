# Pacman Updates

A Plasma 6 widget that keeps an eye on pacman and tells you when updates are waiting. It can notify you about AUR updates without having an AUR helper or the AUR repository installed. It integrates with Brave from the AUR which exists to compile and install packages who only have pacman compatible releases in the AUR. I don't trust or use the AUR, but Brave Browser releases their Arch/Artix optimized package that way. You can add additional AUR packages to Brave from the AUR for the rare times you need and find a trustworthy package there. https://github.com/kimodelle/brave-aur-installer

![Plasma 6](https://img.shields.io/badge/Plasma-6-blue)
![Version](https://img.shields.io/badge/version-1.2.1-blue)
![License](https://img.shields.io/badge/license-GPL--3.0--or--later-green)

![The update window listing pending package updates](screenshots/updates-window.png)

![The widget's icon on a panel bar and as a system tray item](screenshots/placements.png)

## Install

Download `io.github.pacman.updates-1.2.1.plasmoid` from the
[v1.2.1 release](https://github.com/kimodelle/pacman-updates/releases/tag/v1.2.1)
(later versions are on the [releases page](https://github.com/kimodelle/pacman-updates/releases))
and install the file you saved:

```sh
kpackagetool6 -t Plasma/Applet -i ~/Downloads/io.github.pacman.updates-1.2.1.plasmoid
plasmashell --replace &
```

Or from a checkout:

```sh
git clone https://github.com/kimodelle/pacman-updates.git
cd pacman-updates
./install.sh
```

This repository is itself the KPackage (`metadata.json` sits at the root), so a
clone can be installed directly; no build step is involved.

For one file to hand around or install on another machine, write a `.plasmoid`
archive — the same files as one zip:

```sh
./install.sh --bundle ~/Downloads   # io.github.pacman.updates-1.2.1.plasmoid
kpackagetool6 -t Plasma/Applet -i ~/Downloads/io.github.pacman.updates-1.2.1.plasmoid
```

That file is the whole widget: there is no package, no build step and no root
involved, and installing the directory or the archive leaves the same thing under
`~/.local/share/plasma/plasmoids/`. `--bundle` takes the directory to write into
(the current one by default) and names the file after `KPlugin.Version` in
`metadata.json`.

Then right-click the panel → *Enter Edit Mode* → *Add Widgets* → search for
**Pacman Updates**.

The same script reinstalls after a source change:

```sh
./install.sh            # install or upgrade for the current user
./install.sh --remove   # remove the widget again
```

Plasma caches applet QML, so restart it once after installing or upgrading if the
panel still shows an old version:

```sh
plasmashell --replace &
```

## About

Pacman Updates is a Plasma 6 applet for pacman-based distributions — Arch, Artix,
EndeavourOS, Manjaro etc. It checks for pending upgrades as your normal user
and lists them in a resizable window.

- **Developer and maintainer:** kimodelle
- **Version:** 1.2.1, tagged `v1.2.1`; see [CHANGELOG.md](CHANGELOG.md) and
  [Versioning](#versioning)
- **License:** [GPL-3.0-or-later](LICENSE)
- **Screenshots:** in [`screenshots/`](screenshots), drawn by the harness described
  under [Files](#files)

## What it does

- **Checks for updates on an interval you choose** (five minutes by default, anything
  from one minute to two hours) and once at start-up.
- **The panel icon turns red** when package updates are available; otherwise it uses
  the normal theme colour. The tooltip shows the number of updates, or that the
  system is up to date, or the last check error.
- **Clicking the icon opens a normal, resizable window** with the list of pending
  packages (installed version → available version). The list gets a scrollbar on
  the right as soon as it is longer than the window; drag the window edges to resize
  it (480×480 by default, 320×240 minimum).
- **"Install updates" runs `pacman -Syu`** in one of two ways you choose in the
  settings (see [Installing updates](#installing-updates)): in your terminal, as
  before, or inside the updates window itself, where the output is shown in a box and
  the password is asked by the desktop's authentication dialog.
- **Notifies you when updates appear**: a desktop notification is sent when the number of
  pending updates changes (not on every poll), and it can be muted from the settings
  for 1, 2, 6, 12 or 24 hours, or indefinitely.
- **Also asks the AUR about the packages you watch**: pacman never upgrades an AUR
  package, and the widget neither adds a repository nor needs an AUR helper. The
  installed packages on the AUR watch list (the setting defaults to `brave-bin`) are
  looked up through the AUR's web interface and listed with an **AUR** tag when the
  AUR is ahead; *Install updates* still runs only pacman, so it leaves them alone.
  The packages built by
  [Brave from the AUR](https://github.com/kimodelle/brave-aur-installer) are on that
  list without being typed in: the check reads the list that app keeps in
  `~/.config/brave-aur-installer/packages.json`, so the app never has to run, and the
  window offers a button that opens it for them.
- **Optionally lives in the notification area** (the system tray) instead of the panel.

## Requirements

- Plasma 6 (developed and tested on plasmashell 6.8.3) with Qt 6.
- pacman — Arch Linux, Artix, EndeavourOS, Manjaro and friends.
- `bash`, `coreutils`/`util-linux` (`timeout`, `setsid`) and `kpackagetool6`
  (from `kpackage`).
- `gettext` (`msgfmt`, `msgattrib`) when installing or bundling from a checkout:
  `./install.sh` rebuilds and checks the translation catalogs first, and stops
  if one has an untranslated or fuzzy message, so neither an installed copy nor
  a `.plasmoid` can carry a `.mo` older than `translate/<lang>.po`.
- For the in-window install mode: `polkit` (`pkexec`) and a running polkit
  authentication agent, which every Plasma desktop already starts
  (`polkit-kde-agent`).
- Notifications need a notification client: `notify-send` (libnotify), or `gdbus`/
  `busctl` from the session, or `kdialog`. Plasma itself provides the notification
  service, so one of them is normally available.
- Optional: `fakeroot`, used for the unprivileged database sync when present.
- `pacman-contrib` is **not** required, and neither is root: checking updates never
  needs privileges.

## Usage

- Hover the panel icon for the current count and the last check result.
- When a check finds a different number of updates than before, a desktop
  notification names the first few packages. The bell button in the bottom-right
  corner of the window opens the pause choices, so notifications can be muted
  without leaving the window (the same choices are in [Settings](#settings)).
- Left-click to open the updates window. It lists every pending package with its
  installed and available version, and shows the time of the last check. A package
  that comes from the AUR is marked **AUR** and a line under the list says that the
  install button does not upgrade it. That line carries an **Update AUR packages**
  button when Brave from the AUR is installed: it opens that app, which is what
  builds and installs the AUR packages this window only reports.
- **Install updates** runs `pacman -Syu`. By default it opens your terminal and
  uses `sudo` there; with the in-window mode it runs in the window, shows pacman's
  output below the package list and asks for the password through the desktop's
  authentication dialog.
- The check runs in the background on the configured interval, so the icon turns red
  on its own when new packages appear.
- While the updates window is open, its list refreshes every two seconds from the
  installed package database (a local query, no downloads), so an upgrade running in
  a terminal empties it as pacman installs, and packages installed some other way
  disappear from it right away. A successful in-window upgrade clears the list
  immediately and then asks what is still pending.

## Settings

Right-click the icon → *Configure Pacman Updates…* → **General**:

- **Check for updates every:** 1 to 120 minutes, five by default. A new value applies
  immediately; every check downloads fresh sync databases, so a very short interval
  means more mirror traffic.
- **AUR packages to watch:** space-separated package names, `brave-bin` by default. A
  full check asks the AUR for their current versions; names that are not installed are
  skipped, and an empty list leaves only the packages of Brave from the AUR. The list
  is kept in the shared file like the other choices, so the panel and tray copies
  agree.
  - **Brave from the AUR** (the `brave-aur-installer` app) builds AUR packages of its
    own and keeps the ones added by name in
    `~/.config/brave-aur-installer/packages.json`. The check reads that file itself
    (its three Brave channels plus the saved names), so those packages are watched
    without being listed in this setting and without the app running. Installed ones
    with a newer version appear with the **AUR** tag, and the window's **Update AUR
    packages** button opens that app to build them.
- **Placement: Use the notification area instead of the panel** — the panel icon is
  hidden and the widget lives in the system tray (it is listed under
  *System Services* when configuring the notification area). The tray icon turns red
  the same way.
  - The tray runs a second copy of the widget, and every copy has its own applet
    configuration. The placement, check-interval, install-mode and notification-mute
    choices are therefore kept in one shared file, `~/.config/pacman-updatesrc`, that
    both copies read; the settings write it for you and a change takes effect within a
    few seconds without restarting plasmashell. This also makes those choices apply to
    whichever copy is on screen, so they keep working after moving to the tray.
  - To go back, untick the same box from the tray icon's *Configure* menu, or remove
    `~/.config/pacman-updatesrc` and restart plasmashell.
- **Notifications** — *On*, or muted for 1, 2, 6, 12 or 24 hours, or indefinitely.
  The line under it says when notifications come back. A mute is a duration plus the
  moment it was chosen, so it expires on its own; the choice is shared between the
  panel and tray copies like the other settings.
- **Installing: Run the upgrade inside the updates window** — off (the default), the
  install button opens a terminal; on, pacman runs in the window. The text under the
  checkbox says what changes; the short version is that a terminal lets pacman ask
  questions, while the in-window run answers them with their defaults. Because of
  that, the in-window run always shows a warning in the window first, with *Start
  upgrade*, *Open in terminal* and *Cancel*.

## How the check works

`contents/bin/check-updates` does the work and prints a tiny line protocol that
`main.qml` parses:

1. It downloads fresh sync databases into a throw-away `mktemp -d` dbpath, with the
   system's `/var/lib/pacman/local` symlinked in read-only, using
   `fakeroot pacman -Sy` when available (falling back to plain `pacman -Sy`). Nothing
   outside that temporary directory is written, which is why no root is needed —
   the same idea as `checkupdates`.
2. It then runs `pacman -Qu --dbpath <tmp>` against those databases.
3. If the sync fails (offline, read-only mirror, timeout), it falls back to a plain
   `pacman -Qu` against the last synced databases, so the widget still reports
   something instead of an empty list.
4. Both `name 1.0-1 -> 1.1-1` (pacman ≥ 6.1) and the older `name: 1.0-1 -> 1.1-1`
   output are understood.
5. A full check also asks the AUR's RPC interface
   (`https://aur.archlinux.org/rpc/v5/info`) about the installed packages of the watch
   list, since pacman never sees an AUR update. The watch list is `--aur` plus what
   Brave from the AUR builds: its three channels and the names in
   `~/.config/brave-aur-installer/packages.json`, read from that file so the app never
   has to start (nothing happens when it is not installed). One HTTPS request per
   check covers the whole list; every entry the AUR has a newer version of gets a
   `##PUPD-AUR` line. No repository is added to `pacman.conf`, no helper is installed
   and nothing is downloaded: `curl` comes with pacman, and `vercmp` (also from
   pacman) compares the versions. Offline, or with the AUR down, the request simply
   fails and only the AUR lines are missing.

   `check-updates --aur "brave-bin yay-bin"` runs the same check by hand; without
   `--aur` the helper watches `brave-bin`. An empty list leaves the installer's
   packages, and with neither there is no AUR request at all.

   `PACMAN_UPDATES_AUR_URL` points that one request at another endpoint, which is
   how the AUR side is tried offline: a `file://` URL to a JSON fixture stands in
   for the live service (see
   [Trying the AUR button without a real update](#trying-the-aur-button-without-a-real-update)).

`##PUPD-END` closes the list with the number of package lines printed above it,
`##PUPD-PKG` and `##PUPD-AUR` together, so it is the same total the window shows.
The widget parses the lines themselves; the number is there for scripts.

`check-updates --local` skips step 1 and queries the installed database directly, so
it needs no network and finishes in a fraction of a second. That is what the open
window uses for its two-second refresh; if another process holds the database (an
upgrade in a terminal), it exits quietly and the list stays as it was. A full check
keeps running on the configured interval, since only a synced database can reveal a
package that a mirror published after the last sync. The AUR question belongs to the
full check only — one request per interval, never one every two seconds — so the
AUR entry keeps its place in the window between full checks.

When the widget is placed in the system tray, only the copy that is currently on
screen runs the check, so the mirrors are contacted once per interval either way.

Timeouts: 120 s for the sync (`PACMAN_UPDATES_SYNC_TIMEOUT` overrides it), 30 s for
the query and 15 s for the AUR request. The widget itself gives up after 200 s and
shows a timeout error.

Nothing is ever upgraded automatically; installing is always the explicit button and
always `pacman -Syu`.

## Installing updates

Two modes, chosen with **Installing: Run the upgrade inside the updates window** in
the settings:

**Off — in a terminal (default).** `contents/bin/install-updates` uses the first
terminal it finds, in this order: `konsole`, `ptyxis`, `kgx`, `gnome-terminal`,
`xfce4-terminal`, `alacritty`, `kitty`, `foot`, `wezterm`, `xterm`, then `$TERMINAL`,
then `xdg-terminal-exec`, and runs `sudo pacman -Syu` in it. sudo asks for the
password in that terminal, the window stays open until you press Enter, and pacman
can ask its own questions (proceed, replace a package, pick a provider).

**On — in the updates window.** `contents/bin/upgrade-system` runs
`pkexec stdbuf -oL -eL pacman -Syu --noconfirm --noprogressbar`: the password is asked
by the desktop's polkit authentication agent, and stdout/stderr are streamed into the
box below the package list. pacman's stdio block-buffers when its output is a pipe,
which would deliver the whole run at the end; `stdbuf` (from coreutils) forces line
buffering so each line appears while the upgrade is running.

Because there is no terminal, the install button first shows a warning in the window
instead of starting: pacman's questions about replacing packages, choosing providers
or removing conflicting packages are answered by `--noconfirm` with their defaults,
and that cannot be undone after the fact. The warning offers *Start upgrade*, *Open
in terminal* (the same transaction, done in a terminal where pacman can ask) and
*Cancel*. There is no `pacman`-side middle ground: without `--noconfirm`, pacman
returns "no" when stdin ends, which trips the final "Proceed with installation?"
prompt and aborts every run, while provider prompts would still pick their default. There is no terminal, so pacman has nobody to ask; its
questions are answered with their defaults by `--noconfirm`. This is the trade-off
of the mode: fewer windows, but no chance to say no to a prompt. On success the
widget clears the list at once and queries the local database for whatever did not
go through, so installed packages vanish instead of lingering.

If the in-window mode cannot authenticate — `pkexec` missing, the authentication
dialog dismissed, or polkit refusing (exit codes 125–127) — the widget does not stop
there: it says why in one line under the package list and opens the normal terminal
install instead, so the upgrade is one Enter away rather than a dead end. The output
box keeps what pkexec printed.

## Files

```
metadata.json                     KPackage/applet metadata
install.sh                        install / upgrade / remove, and `--bundle` for a .plasmoid file
CHANGELOG.md                      release notes and the version history
contents/config/config.qml        settings page registration
contents/config/main.xml          settings schema (placement, interval, AUR watch list)
contents/ui/main.qml              polling, parsing, panel icon, placement
contents/ui/UpdateWindow.qml      the resizable updates window
contents/ui/configGeneral.qml     settings page
contents/bin/check-updates        update check (line protocol, watched AUR packages; --local skips both)
contents/bin/install-updates      terminal launcher for sudo pacman -Syu
contents/bin/upgrade-system       in-window upgrade via pkexec (polkit password dialog)
contents/bin/notify-updates       one desktop notification (notify-send/gdbus/busctl/kdialog)
contents/bin/open-aur-installer   opens Brave from the AUR for the AUR packages it builds
contents/bin/tray-mode            shared placement, interval, install, mute and AUR-list preferences
translate/build.sh                extracts the strings and compiles the translation catalogs
translate/plasma_applet_….pot     every translatable string (QML and helpers)
translate/de.po                   German translation, compiled into the package
contents/locale/de/…/*.mo         the catalog Plasma loads for German
screenshots/updates-window.png    the update window (README image)
screenshots/placements.png        the icon on the panel and in the tray (README image)
screenshots/render-window.sh      re-renders updates-window.png offscreen
```

`install.sh` takes only `metadata.json`, `contents/`, `README.md` and
`LICENSE`, whether it installs them or bundles them into a `.plasmoid`; the
screenshots and their harness stay in the repository.

### Regenerating the window screenshot

`bash screenshots/render-window.sh` draws `contents/ui/UpdateWindow.qml` with a
handful of sample packages and writes `screenshots/updates-window.png`. The window
is rendered by a separate process on Qt's offscreen platform, so nothing from the
running desktop is captured; the harness only adds i18n stubs, the sample package
list and a grab call to a temporary copy of the window. It needs Qt 6's `qml`
runtime (`qt6-declarative`) and its offscreen plugin. Pass an output path as the
first argument to write somewhere else, and edit the sample list inside the script
if the picture should show different packages.

`screenshots/placements.png` is not rendered by that script: the icon in it is a grab
of the running applet's own compact representation (transparent background, no
window), composited onto neutral bar strips drawn at composition time, so no part of
a desktop is in the picture.

## Translations

The widget carries its own catalogs, so a translation travels with it: German is
in `contents/locale/de/LC_MESSAGES/plasma_applet_io.github.pacman.updates.mo`,
which Plasma registers as the applet's translation domain. The updates window, the
panel tooltip, the settings page and the messages the helper scripts print follow
Plasma's language. To see one without changing the session language:

```sh
LANGUAGE=de plasmashell --replace &
```

The sources are `translate/<lang>.po` (`translate/de.po` today).
`./translate/build.sh --pot` pulls every
string out of the QML (`i18n()`) and the helpers (`gettext()`) into
`translate/plasma_applet_io.github.pacman.updates.pot` and merges it into the catalogs;
`./translate/build.sh` compiles every `translate/*.po` into `contents/locale/`. It
**fails** when a catalog has an untranslated or fuzzy message — including the ones
`msgmerge` marks fuzzy after an English string changed — and names them, so a new
string cannot reach a release with a catalog that silently lacks it; translate the
listed entries and run it again. It also fails when a translation drops, adds,
doubles or reorders a `%1`/`%2`/`%s` placeholder, which `msgfmt --check-format`
does not validate for QML strings. Adding a language is one new `.po` file and a run
of the script: the compiled `.mo` is all the widget needs, and `./install.sh` (or a
`.plasmoid` from `--bundle`) carries it along.

## Versioning

Versions are `MAJOR.MINOR.PATCH` ([Semantic Versioning](https://semver.org/)) and are
tagged in git as `vX.Y.Z`. The number is kept in two places, which must agree with
the newest entry in [CHANGELOG.md](CHANGELOG.md):

- `metadata.json` — `KPlugin.Version`, what Plasma shows in the applet's *About*
  and what `./install.sh --bundle` names the file after
- the version badge and *About* section of this README

A release is: bump those, add a CHANGELOG entry, commit, `git tag -a vX.Y.Z`, then
publish the tag as a GitHub release with the `.plasmoid` from
`./install.sh --bundle` attached (`gh release create vX.Y.Z file.plasmoid`).
The panel icon's code and the helper scripts are one unit — the applet and its
helpers always ship together, so there is nothing to version separately.

## Troubleshooting

- **No icon after installing.** Plasma only loads applet QML at start-up: run
  `plasmashell --replace &`, then add the widget again. Check the installation with
  `kpackagetool6 -t Plasma/Applet -s io.github.pacman.updates`.
- **The icon stays in the theme colour.** Run `bash contents/bin/check-updates` by
  hand: it should print `##PUPD-BEGIN`, one `##PUPD-PKG` line per package, an
  optional `##PUPD-AUR` line for every watched AUR package and `##PUPD-END <count>`,
  where the count is the number of package lines above it. A `##PUPD-ERR` line carries
  the message the widget shows.
- **"Could not find a terminal emulator".** Install one of the terminals listed
  above, or set `$TERMINAL` in the environment plasmashell starts in. Only the
  terminal install mode needs one.
- **No password dialog in the in-window mode.** `pkexec` needs a running polkit
  authentication agent; Plasma starts `polkit-kde-agent` with the session. Check
  that it is running, and that `pkexec` exists (`polkit` package). When it is
  missing, or the dialog is dismissed or refused (exit codes 125–127), the widget
  says why in one line and opens the terminal install instead.
- **No notifications.** Run `bash contents/bin/notify-updates "Test" "body"`; it
  exits non-zero when no client works. Check the Notifications setting is not muted,
  and that the session has a notification service (`busctl --user list | grep
  Notifications`).
- **A watched AUR package is not listed.** Only names on the watch list that are
  actually installed are checked, and only a version the AUR reports as newer is
  shown: run `bash contents/bin/check-updates --aur "your-package"` and look for a
  `##PUPD-AUR` line. The packages of Brave from the AUR are on the list already; if
  one of them is missing, check that the app saved it:
  `cat ~/.config/brave-aur-installer/packages.json`.
- **No "Update AUR packages" button.** It appears only while an AUR package has an
  update and Brave from the AUR is installed: `bash contents/bin/open-aur-installer
  --available` exits 0 when it can find `brave-aur-installer` in the `PATH` that
  plasmashell runs with. Without the app the window still lists the AUR packages, but
  only that app can build them.
- **The check reports a timeout.** The first sync downloads databases; on a slow
  mirror raise `PACMAN_UPDATES_SYNC_TIMEOUT` (seconds) in plasmashell's environment.

## Development

- QML is checked with `qmllint -I /usr/lib/qt6/qml contents/ui/*.qml contents/config/config.qml`.
- Shell scripts are checked with `bash -n`.
- After editing `contents/`, run `./install.sh` and restart plasmashell to reload the
  applet.

### Trying the AUR button without a real update

An AUR entry only appears while the AUR is ahead of an installed package, which is
hard to arrange on demand. `PACMAN_UPDATES_AUR_URL` sends the check's one AUR
request somewhere else, so a fixture file can stand in for the AUR:

```sh
cat >/tmp/aur-fixture.json <<'JSON'
{"resultcount": 1, "results": [{"Name": "brave-bin", "Version": "1:999.0-1"}]}
JSON

PACMAN_UPDATES_AUR_URL=file:///tmp/aur-fixture.json \
    bash contents/bin/check-updates --aur "brave-bin"
```

The reply is parsed like the real one, so the run prints
`##PUPD-AUR brave-bin <installed> 1:999.0-1` as long as `brave-bin` is installed
and `1:999.0-1` is newer than it — `vercmp` still compares the reported version
with the installed one, so pick anything above `pacman -Q brave-bin`. `curl` reads
that file itself: no server, no network, and `--local` (the window's two-second
refresh) never asks the AUR at all.

To see the button itself, give plasmashell the variable and restart it:

```sh
PACMAN_UPDATES_AUR_URL=file:///tmp/aur-fixture.json plasmashell --replace &
```

Plasma passes its environment on to the helpers the applet runs, so the updates
window lists the faked package with its **AUR** tag and the **Update AUR
packages** button. Nothing else changes: the same code parses the reply, the same
button opens Brave from the AUR. Restart plasmashell without the variable to go
back to the real `https://aur.archlinux.org/rpc/v5/info`; forgetting it is the
only thing that keeps the faked entry in the list.

The watch list still only counts installed packages, and it is `--aur` plus what
Brave from the AUR builds (see [How the check works](#how-the-check-works)).

## License

GPL-3.0-or-later. See [LICENSE](LICENSE). Source files carry SPDX headers.
