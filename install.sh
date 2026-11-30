#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 jBot
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   ./install.sh              install or upgrade the widget for the current user
#   ./install.sh --bundle     write a .plasmoid file instead of installing it
#   ./install.sh --remove     remove it again
#
# A widget is metadata.json, contents/, README.md and LICENSE. Both installing
# and bundling take exactly those, and the screenshots, their harness and this
# script stay in the repository.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ID="io.github.pacman.updates"

version() {
    sed -n 's/^[[:space:]]*"Version":[[:space:]]*"\([^"]*\)".*/\1/p' "$ROOT/metadata.json" |
        head -n 1
}

# Install from a staging copy, so nothing else in the checkout travels into the
# installed widget or the bundle.
stage() {
    local stage
    stage="$(mktemp -d)"
    cp -a "$ROOT/metadata.json" "$ROOT/contents" "$ROOT/README.md" "$ROOT/LICENSE" "$stage/"
    chmod +x "$stage"/contents/bin/*
    printf '%s\n' "$stage"
}

# A .plasmoid file is the same files in one zip archive: kpackagetool6 installs
# it exactly like a directory.
bundle() {
    local outdir="${1:-$PWD}" stage out
    if [ ! -d "$outdir" ]; then
        echo "error: $outdir is not a directory" >&2
        exit 2
    fi

    stage="$(stage)"
    out="$outdir/$PLUGIN_ID-$(version).plasmoid"
    rm -f "$out"

    if command -v bsdtar >/dev/null 2>&1; then
        ( cd "$stage" && bsdtar --format zip -cf "$out" metadata.json contents README.md LICENSE )
    elif command -v zip >/dev/null 2>&1; then
        ( cd "$stage" && zip -qr "$out" metadata.json contents README.md LICENSE )
    else
        rm -rf "$stage"
        echo "error: bsdtar (libarchive) or zip is required to write a .plasmoid file" >&2
        exit 1
    fi
    rm -rf "$stage"

    echo "Wrote $out"
    echo "Install it with: kpackagetool6 -t Plasma/Applet -i \"$out\""
}

if ! command -v kpackagetool6 >/dev/null 2>&1; then
    echo "error: kpackagetool6 is required" >&2
    exit 1
fi

case "${1:-}" in
    "")
        STAGE="$(stage)"
        trap 'rm -rf "$STAGE"' EXIT

        # Remove first: upgrading leaves files behind that the widget no longer
        # contains, and earlier versions did install the screenshots.
        if kpackagetool6 -t Plasma/Applet -s "$PLUGIN_ID" >/dev/null 2>&1; then
            kpackagetool6 -t Plasma/Applet -r "$PLUGIN_ID"
        fi
        kpackagetool6 -t Plasma/Applet -i "$STAGE"
        echo "Installed $PLUGIN_ID. Add it from Panel > Add Widgets (search for \"Pacman Updates\")."
        ;;
    --bundle)
        bundle "${2:-$PWD}"
        ;;
    --remove)
        kpackagetool6 -t Plasma/Applet -r "$PLUGIN_ID"
        ;;
    --help|-h)
        echo "usage: $0 [--bundle [DIRECTORY]] [--remove]"
        ;;
    *)
        echo "error: unknown option $1" >&2
        exit 2
        ;;
esac
