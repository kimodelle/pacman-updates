#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 kimodelle
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   screenshots/render-window.sh [output.png] [--confirm]
#
# Renders contents/ui/UpdateWindow.qml into the README images
# (screenshots/updates-window.png by default) with a handful of sample
# packages. --confirm renders the in-window upgrade warning instead. The window
# is drawn by a separate process on the offscreen platform, so nothing from the
# running desktop is captured.
#
# The window markup is used exactly as shipped. The harness appended to a
# temporary copy only adds i18n stubs (ki18n is not available outside
# plasmashell), the sample package list, and the grab call. Edit the sample
# list below when the picture should show something else.
#
# The palette is pinned to Breeze Dark in a throwaway config directory instead
# of being taken from the host: Plasma Components read the KDE colour scheme
# while Kirigami falls back to the Qt palette, so a dark desktop used to draw
# dark buttons on a light window. The pinning needs the KDE platform theme
# plugin (plasma-integration); the script reads Kirigami's resulting palette
# before rendering and stops if the pinning did not take.
#
# Needs Qt 6's qml runtime (qt6-declarative) and its offscreen platform plugin.
# This script is a development tool: install.sh does not ship it.
#
#   QML_BIN_OVERRIDE=/path/to/qml   force a specific Qt 6 runtime

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WINDOW="$ROOT/contents/ui/UpdateWindow.qml"
OUTPUT=""
CONFIRM=0
for arg in "$@"; do
    case "$arg" in
        --confirm) CONFIRM=1 ;;
        *) OUTPUT=$arg ;;
    esac
done
if [ -z "$OUTPUT" ]; then
    if [ "$CONFIRM" = 1 ]; then
        OUTPUT="$ROOT/screenshots/install-warning.png"
    else
        OUTPUT="$ROOT/screenshots/updates-window.png"
    fi
fi

if [ ! -r "$WINDOW" ]; then
    echo "error: $WINDOW not found" >&2
    exit 1
fi

# Locate a Qt 6 QML runtime. Some systems also ship a Qt 5 "qml" in PATH and
# that one cannot load this QML, so the version is checked rather than the name.
# Set QML_BIN_OVERRIDE to force a particular runtime.
is_qt6_qml() {
    [ -x "$1" ] && "$1" --version 2>/dev/null | head -n 1 | grep -qE '[[:space:]]6\.'
}

QML_BIN=""
CANDIDATES=()
if [ -n "${QML_BIN_OVERRIDE:-}" ]; then
    CANDIDATES+=("$QML_BIN_OVERRIDE")
fi
CANDIDATES+=(/usr/lib/qt6/bin/qml /usr/lib64/qt6/bin/qml /usr/lib/x86_64-linux-gnu/qt6/bin/qml)
if command -v qml >/dev/null 2>&1; then
    CANDIDATES+=("$(command -v qml)")
fi
for candidate in "${CANDIDATES[@]}"; do
    if is_qt6_qml "$candidate"; then
        QML_BIN="$candidate"
        break
    fi
done
if [ -z "$QML_BIN" ]; then
    echo "error: no Qt 6 qml runtime found (install qt6-declarative)" >&2
    exit 1
fi

# Qt's own QML import path, so Kirigami and Plasma Components are found.
QML_IMPORT="${QML_IMPORT_PATH:-}"
if [ -z "$QML_IMPORT" ] && command -v qtpaths6 >/dev/null 2>&1; then
    QML_IMPORT="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || true)"
fi
if [ -z "$QML_IMPORT" ]; then
    QML_IMPORT="$(dirname "$(dirname "$QML_BIN")")/qml"
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
HARNESS="$WORK/harness.qml"

# The component ends with a closing brace on its own line; the harness has to
# live inside the root object to see its properties and its id.
CLOSING_BRACE="$(grep -n '^}$' "$WINDOW" | tail -n 1 | cut -d: -f1)"
if [ -z "$CLOSING_BRACE" ]; then
    echo "error: could not find the end of $WINDOW" >&2
    exit 1
fi

{
    head -n "$((CLOSING_BRACE - 1))" "$WINDOW"
    cat <<'QML'

    // ---- screenshot harness, not part of the widget ----
    function i18n(text, arg) {
        return arg === undefined ? String(text) : String(text).replace("%1", String(arg));
    }
    function i18np(singular, plural, count) {
        return String(count === 1 ? singular : plural).replace("%1", String(count));
    }

    Component.onCompleted: {
        win.updates = [
            { name: "firefox", oldVersion: "134.0.1-1", newVersion: "134.0.2-1", source: "repo" },
            { name: "glibc", oldVersion: "2.40+r16+g4b4d0f4-1", newVersion: "2.40+r18+gb5f5f9e-1", source: "repo" },
            { name: "linux", oldVersion: "6.12.4.arch1-1", newVersion: "6.12.5.arch1-1", source: "repo" },
            { name: "mesa", oldVersion: "1:24.3.1-1", newVersion: "1:24.3.2-1", source: "repo" },
            { name: "pacman", oldVersion: "7.0.0-2", newVersion: "7.0.0-3", source: "repo" },
            { name: "python", oldVersion: "3.13.0-1", newVersion: "3.13.1-1", source: "repo" },
            { name: "qt6-base", oldVersion: "6.8.0-2", newVersion: "6.8.1-1", source: "repo" },
            { name: "vim", oldVersion: "9.1.0900-1", newVersion: "9.1.0930-1", source: "repo" },
            { name: "brave-bin", oldVersion: "1:1.100.59-1", newVersion: "1:1.101.2-1", source: "aur" }
        ];
        // The window is handed its model directly here, so the counts its
        // footer and AUR note read have to be set as well: eight pacman
        // packages and one from the AUR, which brings the button that opens
        // Brave from the AUR.
        win.repoCount = 8;
        win.aurCount = 1;
        win.aurInstallerAvailable = true;
        win.lastChecked = new Date(2026, 10, 29, 16, 45, 0);
        win.visible = true;
    }

    Timer {
        interval: 1200
        running: true
        repeat: false
        onTriggered: {
            win.contentItem.grabToImage(function (result) {
                result.saveToFile("window.png");
                Qt.quit();
            });
        }
    }
QML
    tail -n +"$CLOSING_BRACE" "$WINDOW"
} >"$HARNESS"

if [ "$CONFIRM" = 1 ]; then
    sed -i 's/win.repoCount = 8;/win.repoCount = 8;\n        win.confirmPending = true;/' "$HARNESS"
fi

# Both halves of the theme read the same pinned file: the Plasma style takes
# its controls from the KDE colour scheme, Kirigami from the palette the KDE
# platform theme builds out of it.
THEME="$WORK/config"
mkdir -p "$THEME"

scheme_group() {
    cat <<EOF
[Colors:$1]
BackgroundNormal=$2
BackgroundAlternate=$3
ForegroundNormal=252,252,252
ForegroundActive=61,174,233
ForegroundInactive=161,169,177
ForegroundLink=29,153,243
ForegroundVisited=155,89,182
ForegroundNegative=218,68,83
ForegroundNeutral=246,116,0
ForegroundPositive=39,174,96
DecorationFocus=61,174,233
DecorationHover=61,174,233
EOF
}

{
    scheme_group Window 32,35,38 41,44,48
    scheme_group View 20,22,24 29,31,34
    scheme_group Button 41,44,48 30,87,116
    scheme_group Selection 61,174,233 30,87,116
    scheme_group Tooltip 41,44,48 32,35,38
    scheme_group Complementary 32,35,38 30,87,116
    scheme_group Header 41,44,48 32,35,38
    printf '[General]\nColorScheme=BreezeDark\nName=Breeze Dark\n'
} >"$THEME/kdeglobals"

ARGS=()
if [ -n "$QML_IMPORT" ] && [ -d "$QML_IMPORT" ]; then
    ARGS+=(-I "$QML_IMPORT")
fi

# The pinning only works when the KDE platform theme plugin is installed, and a
# missing one fails silently: Kirigami then keeps the Qt default palette and the
# window is drawn light while the Plasma buttons stay dark. Rather than guess
# where the plugin lives, read the palette Kirigami ends up with in the same
# environment the render uses.
cat >"$WORK/palette.qml" <<'QML'
import QtQuick
import org.kde.kirigami as Kirigami

Window {
    Component.onCompleted: {
        console.log("PINNED_BACKGROUND=" + Kirigami.Theme.backgroundColor);
        Qt.quit();
    }
}
QML

if ! ( cd "$WORK" && XDG_CONFIG_HOME="$THEME" QT_QPA_PLATFORMTHEME=kde \
        QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
        timeout 60 "$QML_BIN" "${ARGS[@]}" palette.qml >palette.log 2>&1 ); then
    echo "error: could not read the palette from the QML runtime:" >&2
    cat "$WORK/palette.log" >&2
    exit 1
fi

if ! grep -q 'PINNED_BACKGROUND=#202326' "$WORK/palette.log"; then
    echo "error: the pinned Breeze Dark palette did not reach Kirigami, so the" >&2
    echo "       render would mix a light window with dark Plasma buttons." >&2
    echo "       The KDE platform theme plugin is most likely missing: install" >&2
    echo "       plasma-integration, which provides it." >&2
    cat "$WORK/palette.log" >&2
    exit 1
fi

if ! ( cd "$WORK" && XDG_CONFIG_HOME="$THEME" QT_QPA_PLATFORMTHEME=kde \
        QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
        timeout 60 "$QML_BIN" "${ARGS[@]}" harness.qml >qml.log 2>&1 ); then
    echo "error: the offscreen render failed:" >&2
    cat "$WORK/qml.log" >&2
    exit 1
fi

if [ ! -s "$WORK/window.png" ]; then
    echo "error: the window did not produce an image:" >&2
    cat "$WORK/qml.log" >&2
    exit 1
fi

mkdir -p "$(dirname "$OUTPUT")"
cp "$WORK/window.png" "$OUTPUT"
echo "wrote $OUTPUT"
