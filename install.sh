#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 jBot
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   ./install.sh           install or upgrade the widget for the current user
#   ./install.sh --remove  remove it again
#
# Only metadata.json, contents/, README.md and LICENSE are installed. The
# screenshots and their render harness stay in the repository.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ID="io.github.pacman.updates"

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    echo "error: kpackagetool6 is required" >&2
    exit 1
fi

case "${1:-}" in
    "")
        chmod +x "$ROOT/contents/bin/check-updates" "$ROOT/contents/bin/install-updates" "$ROOT/contents/bin/upgrade-system" "$ROOT/contents/bin/notify-updates" "$ROOT/contents/bin/tray-mode" "$ROOT/contents/bin/open-aur-installer"

        # Install from a staging copy so nothing else in the checkout travels
        # into the package.
        STAGE="$(mktemp -d)"
        trap 'rm -rf "$STAGE"' EXIT
        cp -a "$ROOT/metadata.json" "$ROOT/contents" "$ROOT/README.md" "$ROOT/LICENSE" "$STAGE/"

        # Remove first: upgrading leaves files behind that the package no
        # longer contains, and earlier versions did install the screenshots.
        if kpackagetool6 -t Plasma/Applet -s "$PLUGIN_ID" >/dev/null 2>&1; then
            kpackagetool6 -t Plasma/Applet -r "$PLUGIN_ID"
        fi
        kpackagetool6 -t Plasma/Applet -i "$STAGE"
        echo "Installed $PLUGIN_ID. Add it from Panel > Add Widgets (search for \"Pacman Updates\")."
        ;;
    --remove)
        kpackagetool6 -t Plasma/Applet -r "$PLUGIN_ID"
        ;;
    --help|-h)
        echo "usage: $0 [--remove]"
        ;;
    *)
        echo "error: unknown option $1" >&2
        exit 2
        ;;
esac
