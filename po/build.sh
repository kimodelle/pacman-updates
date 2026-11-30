#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 jBot
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   ./po/build.sh          compile every po/<lang>.po into the applet's locale tree
#   ./po/build.sh --pot    re-extract the strings from the sources first
#
# Plasma registers the catalogs in the applet package as the translation domain
# plasma_applet_<plugin id>, so a widget keeps its translations inside itself:
# contents/locale/<lang>/LC_MESSAGES/<domain>.mo. Needs gettext's xgettext,
# msgfmt and msgmerge --pot.

set -euo pipefail
shopt -s nullglob

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

metadata() {
    sed -n "s/^[[:space:]]*\"$1\":[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p" "$ROOT/metadata.json" | head -n 1
}

DOMAIN="plasma_applet_$(metadata Id)"
POT="$ROOT/po/$DOMAIN.pot"

# QML strings go through i18n(), the helpers' through gettext() in the shell.
extract() {
    local common=(
        --from-code=UTF-8
        --add-location=file
        --package-name="Pacman Updates"
        --package-version="$(metadata Version)"
        --msgid-bugs-address="https://github.com/kimodelle/pacman-updates/issues"
    )

    xgettext "${common[@]}" --language=JavaScript \
        --keyword=i18n --keyword=i18nc:1c,2 --keyword=i18np:1,2 --keyword=i18ncp:1c,2,3 \
        -o "$POT" "$ROOT"/contents/ui/*.qml "$ROOT"/contents/config/config.qml
    xgettext "${common[@]}" --language=Shell --keyword=gettext -j \
        -o "$POT" "$ROOT"/contents/bin/*

    for po in "$ROOT"/po/*.po; do
        msgmerge --quiet --update --backup=none "$po" "$POT"
    done
}

if [ "${1:-}" = "--pot" ]; then
    extract
fi

for po in "$ROOT"/po/*.po; do
    lang="$(basename "$po" .po)"
    dir="$ROOT/contents/locale/$lang/LC_MESSAGES"
    mkdir -p "$dir"
    msgfmt --check --check-format -o "$dir/$DOMAIN.mo" "$po"
    echo "contents/locale/$lang/LC_MESSAGES/$DOMAIN.mo"
done
