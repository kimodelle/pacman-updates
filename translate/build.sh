#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 kimodelle
# SPDX-License-Identifier: GPL-3.0-or-later
#
#   ./translate/build.sh          compile every translate/<lang>.po into the applet's locale tree
#   ./translate/build.sh --pot    re-extract the strings from the sources first
#
# Plasma registers the catalogs in the applet package as the translation domain
# plasma_applet_<plugin id>, so a widget keeps its translations inside itself:
# contents/locale/<lang>/LC_MESSAGES/<domain>.mo. Building needs gettext's msgfmt
# and msgattrib, --pot adds xgettext and msgmerge.
#
# The build fails when a catalog has an untranslated or fuzzy message, so a new
# English string cannot end up in a release whose German catalog silently lacks
# it: extract with --pot, translate the new entries, then build again.

set -euo pipefail
shopt -s nullglob

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

pot=0
[ "${1:-}" = "--pot" ] && pot=1

required=(msgfmt msgattrib)
[ "$pot" = 1 ] && required+=(xgettext msgmerge)

missing=()
for tool in "${required[@]}"; do
    command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
 done

if [ ${#missing[@]} -gt 0 ]; then
    if [ "$pot" = 1 ]; then
        echo "error: gettext is not installed, so the strings cannot be re-extracted" >&2
        echo "       from the sources and the translation catalogs cannot be built." >&2
    else
        echo "error: gettext is not installed, so the translation catalogs cannot" >&2
        echo "       be built." >&2
    fi
    echo "       Missing: ${missing[*]}" >&2
    echo "       Install the gettext package — 'sudo pacman -S gettext' on Artix/Arch —" >&2
    echo "       and run this again." >&2
    echo "       The build refuses a catalog with untranslated or fuzzy messages, so an" >&2
    echo "       English string cannot reach a release without its translation; that" >&2
    echo "       check, like the build itself, needs gettext." >&2
    exit 1
fi

metadata() {
    sed -n "s/^[[:space:]]*\"$1\":[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p" "$ROOT/metadata.json" | head -n 1
}

DOMAIN="plasma_applet_$(metadata Id)"
POT="$ROOT/translate/$DOMAIN.pot"

# QML strings go through i18n(), the helpers' through gettext() in the shell.
extract() {
    local common=(
        --from-code=UTF-8
        --add-location=file
        --package-name="Pacman Updates"
        --package-version="$(metadata Version)"
        --msgid-bugs-address="https://github.com/kimodelle/pacman-updates/issues"
    )

    # Run from the repository root so the catalogs carry relative references
    # (contents/ui/main.qml) instead of this machine's absolute paths.
    (
        cd "$ROOT"
        xgettext "${common[@]}" --language=JavaScript \
            --keyword=i18n --keyword=i18nc:1c,2 --keyword=i18np:1,2 --keyword=i18ncp:1c,2,3 \
            -o "$POT" contents/ui/*.qml contents/config/config.qml
        xgettext "${common[@]}" --language=Shell --keyword=gettext -j \
            -o "$POT" contents/bin/*
    )

    for po in "$ROOT"/translate/*.po; do
        msgmerge --quiet --update --backup=none "$po" "$POT"
    done
}

# msgfmt happily compiles a catalog that is missing messages, and --check only
# looks at format strings, so the gaps are found with msgattrib: every entry the
# PO file does not translate, plus everything msgmerge flagged fuzzy because the
# English source changed.
check_catalog() {
    local po=$1 pending

    # msgattrib counts the header as untranslated, so msgid "" is dropped. Its
    # filters are exclusive, hence both runs: a fuzzy entry is not necessarily an
    # empty one.
    pending="$(
        {
            msgattrib --no-wrap --untranslated "$po"
            msgattrib --no-wrap --only-fuzzy "$po"
        } | grep '^msgid ' | grep -v '^msgid ""$' || true
    )"
    if [ -z "$pending" ]; then
        return 0
    fi

    echo "error: $(basename "$po") has untranslated or fuzzy messages:" >&2
    printf '%s\n' "$pending" | sed 's/^msgid /  /' >&2
    return 1
}

# msgfmt --check-format only looks at entries flagged c-format, and QML strings
# are not flagged, so %1/%2 are checked here: a translation must use exactly the
# placeholders of its English text, in the same order, none dropped, none added.
check_placeholders() {
    local po=$1

    msgattrib --no-wrap "$po" | awk '
        function tokens(s,   out, t) {
            out = ""
            while (match(s, /%([0-9]+|[sd])/)) {
                t = substr(s, RSTART, RLENGTH)
                out = out (out == "" ? "" : " ") t
                s = substr(s, RSTART + RLENGTH)
            }
            return out
        }
        /^msgid "/ {
            id = $0; sub(/^msgid "/, "", id); sub(/"$/, "", id); plural = ""; next
        }
        /^msgid_plural "/ {
            plural = $0; sub(/^msgid_plural "/, "", plural); sub(/"$/, "", plural); next
        }
        /^msgstr "/ {
            if (id == "") next            # the header has no placeholders
            s = $0; sub(/^msgstr "/, "", s); sub(/"$/, "", s)
            if (tokens(id) != tokens(s)) bad[++n] = id " -> " s
            next
        }
        /^msgstr\[[0-9]+\] "/ {
            idx = $0; sub(/^msgstr\[/, "", idx); sub(/\].*/, "", idx)
            s = $0; sub(/^msgstr\[[0-9]+\] "/, "", s); sub(/"$/, "", s)
            src = ((idx + 0) == 0 || plural == "") ? id : plural
            if (tokens(src) != tokens(s)) bad[++n] = src " -> " s
            next
        }
        END {
            if (n) {
                print "error: placeholders differ from the English text:" > "/dev/stderr"
                for (i = 1; i <= n; i++) print "  " bad[i] > "/dev/stderr"
                exit 1
            }
        }
    '
}

if [ "$pot" = 1 ]; then
    extract
fi

failed=0
for po in "$ROOT"/translate/*.po; do
    lang="$(basename "$po" .po)"
    if ! check_catalog "$po" || ! check_placeholders "$po"; then
        failed=1
        continue
    fi
    dir="$ROOT/contents/locale/$lang/LC_MESSAGES"
    mkdir -p "$dir"
    msgfmt --check --check-format -o "$dir/$DOMAIN.mo" "$po"
    echo "contents/locale/$lang/LC_MESSAGES/$DOMAIN.mo"
done

# Every catalog is reported before the build gives up.
exit "$failed"
