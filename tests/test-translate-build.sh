#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 kimodelle
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Regression test for translate/build.sh. It builds a small throwaway applet
# around the real build script, then checks that a valid catalog passes and
# that untranslated, fuzzy, missing-source and placeholder mistakes fail.
#
# Run with: bash tests/test-translate-build.sh

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$ROOT/translate/build.sh"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/pacman-updates-translate.XXXXXX")"
FIXTURE="$TMP/project"
DOMAIN="plasma_applet_io.github.test.guard"
MO="$FIXTURE/contents/locale/de/LC_MESSAGES/$DOMAIN.mo"
FAILURES=0

trap 'rm -rf "$TMP"' EXIT

for tool in msgfmt msgattrib xgettext msgmerge; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "FAIL: $tool is required to test the translation guard" >&2
        exit 1
    fi
done

new_fixture() {
    rm -rf "$FIXTURE"
    mkdir -p "$FIXTURE/translate" \
             "$FIXTURE/contents/ui" \
             "$FIXTURE/contents/config" \
             "$FIXTURE/contents/bin"

    cp "$BUILD" "$FIXTURE/translate/build.sh"
    chmod +x "$FIXTURE/translate/build.sh"

    cat >"$FIXTURE/metadata.json" <<'EOF'
{
    "KPlugin": {
        "Id": "io.github.test.guard",
        "Version": "1.0.0"
    }
}
EOF

    cat >"$FIXTURE/contents/ui/main.qml" <<'EOF'
import QtQuick

Item {
    Component.onCompleted: console.log(i18n("Base string"))
}
EOF

    cat >"$FIXTURE/contents/config/config.qml" <<'EOF'
import QtQuick
Item {}
EOF

    cat >"$FIXTURE/contents/bin/helper" <<'EOF'
#!/bin/sh
exit 0
EOF
    chmod +x "$FIXTURE/contents/bin/helper"

    cat >"$FIXTURE/translate/de.po" <<'EOF'
msgid ""
msgstr ""
"Project-Id-Version: translation guard fixture 1.0\n"
"Content-Type: text/plain; charset=UTF-8\n"
"Language: de\n"
"Plural-Forms: nplurals=2; plural=(n != 1);\n"

msgid "Base string"
msgstr "Basiszeichenkette"
EOF
}

append_source() {
    cat >>"$FIXTURE/contents/ui/main.qml" <<EOF
Item {
    Component.onCompleted: console.log(i18n("$1"))
}
EOF
}

append_po() {
    cat >>"$FIXTURE/translate/de.po" <<EOF

msgid "$1"
msgstr "$2"
EOF
}

append_fuzzy_po() {
    cat >>"$FIXTURE/translate/de.po" <<EOF

#, fuzzy
msgid "$1"
msgstr "$2"
EOF
}

run_build() {
    "$FIXTURE/translate/build.sh" >"$TMP/build.out" 2>"$TMP/build.err"
}

fail() {
    echo "FAIL $1"
    FAILURES=$((FAILURES + 1))
}

expect_pass() {
    local name=$1

    if ! run_build; then
        fail "$name (build failed)"
        cat "$TMP/build.err" >&2
        return
    fi
    if [ ! -f "$MO" ]; then
        fail "$name (catalog was not written)"
        return
    fi
    echo "PASS $name"
}

expect_fail() {
    local name=$1 message=$2

    if run_build; then
        fail "$name (build unexpectedly succeeded)"
        return
    fi
    if ! grep -Fq -- "$message" "$TMP/build.err"; then
        fail "$name (missing error: $message)"
        cat "$TMP/build.err" >&2
        return
    fi
    if [ -e "$MO" ]; then
        fail "$name (wrote a catalog despite the error)"
        return
    fi
    echo "PASS $name"
}

new_fixture
expect_pass "valid catalog"

new_fixture
append_source "Untranslated string"
append_po "Untranslated string" ""
expect_fail "untranslated message" "untranslated or fuzzy"

new_fixture
append_source "Fuzzy string"
append_fuzzy_po "Fuzzy string" "Unscharfe Zeichenkette"
expect_fail "fuzzy message" "untranslated or fuzzy"

new_fixture
append_source "Brand new source string"
expect_fail "missing source string" "untranslated or fuzzy"

new_fixture
append_source "Placeholder %1"
append_po "Placeholder %1" "Platzhalter"
expect_fail "placeholder mismatch" "placeholders differ"

if [ "$FAILURES" -ne 0 ]; then
    echo "TRANSLATION_GUARD_TEST=FAIL failures=$FAILURES"
    exit 1
fi
echo "TRANSLATION_GUARD_TEST=PASS"
