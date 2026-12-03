#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 kimodelle
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Regression test for --keep-aur in contents/bin/check-updates.
#
# The updates window refreshes with a local query every two seconds, which
# cannot ask the AUR, so an AUR line lingered there after "Brave from the AUR"
# installed the update. The refresh now hands each AUR line back and the helper
# reprints it only while the AUR version it knows is still newer than what is
# installed, which is what these cases pin down.
#
# Run with: bash tests/test-keep-aur.sh

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/contents/bin/check-updates"
# Any installed package works as the AUR fixture: only its version matters, and
# bash is a dependency of pacman.
PKG=bash
INSTALLED="$(pacman -Q "$PKG" | awk '{print $2}')"
FAILURES=0

fail() {
    printf 'FAIL: %s\n' "$1"
    FAILURES=$((FAILURES + 1))
}

# run_case <description> <expected ##PUPD-END count> <expected line or "">
#          <check-updates options...>
run_case() {
    local desc=$1 want_count=$2 want=$3
    shift 3
    local out count
    out=$(bash "$CHECK" --local --aur "" "$@")
    count=$(printf '%s\n' "$out" | sed -n 's/^##PUPD-END\t//p')
    if [ "$count" != "$want_count" ]; then
        fail "$desc (count ${count:-none}, want $want_count)"
        printf '%s\n' "$out"
        return
    fi
    if [ -n "$want" ] && ! printf '%s\n' "$out" | grep -qxF -- "$want"; then
        fail "$desc (missing: $want)"
        printf '%s\n' "$out"
        return
    fi
    if [ -z "$want" ] && printf '%s\n' "$out" | grep -q '^##PUPD-AUR'; then
        fail "$desc (unexpected AUR line)"
        printf '%s\n' "$out"
        return
    fi
    printf 'ok: %s\n' "$desc"
}

run_case "AUR line still pending is kept" 1 \
    "$(printf '##PUPD-AUR\t%s\t%s\t99-1' "$PKG" "$INSTALLED")" \
    --keep-aur "$(printf '%s\t%s\t99-1' "$PKG" "$INSTALLED")"

run_case "AUR line dropped once that version is installed" 0 "" \
    --keep-aur "$(printf '%s\t%s\t%s' "$PKG" "$INSTALLED" "$INSTALLED")"

run_case "rebuilt but still behind keeps its line at the installed version" 1 \
    "$(printf '##PUPD-AUR\t%s\t%s\t99-1' "$PKG" "$INSTALLED")" \
    --keep-aur "$(printf '%s\t1.0-1\t99-1' "$PKG")"

run_case "package that is no longer installed is dropped" 0 "" \
    --keep-aur "$(printf 'pacman-updates-fixture-absent\t1\t2')"

run_case "invalid name is ignored" 0 "" \
    --keep-aur "$(printf 'bad name\t1\t2')"

run_case "nothing kept without --keep-aur" 0 ""

run_case "repo --keep is unchanged" 1 \
    "$(printf '##PUPD-PKG\t%s\t%s\t99-1' "$PKG" "$INSTALLED")" \
    --keep "$(printf '%s\t%s\t99-1' "$PKG" "$INSTALLED")"

if [ "$FAILURES" -ne 0 ]; then
    echo "KEEP_AUR_TEST=FAIL failures=$FAILURES"
    exit 1
fi
echo "KEEP_AUR_TEST=PASS"
