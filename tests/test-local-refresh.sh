#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 kimodelle
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Regression tests for the two halves of the updates window's two-second
# refresh: --local for pacman and --aur-only for the AUR.
#
# The AUR lines have one owner, the AUR's own answer. A --local refresh must
# report none: the window keeps the lines of the last AUR answer on screen until
# --aur-only returns, so a slow or failed request leaves them alone instead of
# emptying them. --aur-only reports a pending update, reports nothing once the
# installed version has caught up, and fails without an END line, which tells
# the window to keep the list it already shows.
#
# Run with: bash tests/test-local-refresh.sh

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT/contents/bin/check-updates"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/pacman-updates-refresh.XXXXXX")"
FAILURES=0

trap 'rm -rf "$TMP"' EXIT

fail() {
    printf 'FAIL: %s\n' "$1"
    FAILURES=$((FAILURES + 1))
}

count_of() {
    printf '%s\n' "$1" | sed -n 's/^##PUPD-END\t//p'
}

# expect <description> <output> <expected count> [<expected exact line>]
expect() {
    local desc=$1 out=$2 want_count=$3 want=${4:-} count
    count=$(count_of "$out")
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
    printf 'ok: %s\n' "$desc"
}

# The window's pacman query runs next to whatever else is pending, so the cases
# compare against this baseline rather than assuming an idle system.
if ! base=$(bash "$CHECK" --local --aur ""); then
    echo "FAIL: --local exited nonzero (is another pacman holding the database?)" >&2
    exit 1
fi
base_count=$(count_of "$base")
base_names=$(printf '%s\n' "$base" | sed -n '/^##PUPD-PKG/p' | cut -f2)

# Any installed package works as the AUR fixture, but the --keep case asserts
# that its line is added, so pick one the baseline does not already list.
PKG=$(comm -23 <(pacman -Qq | sort) <(printf '%s\n' "$base_names" | sort) | sed -n '1p')
if [ -z "$PKG" ]; then
    echo "FAIL: every installed package is already pending; cannot pick a fixture" >&2
    exit 1
fi
INSTALLED="$(pacman -Q "$PKG" | awk '{print $2}')"

# The repo carry-over stays: a package a full check found remains listed while
# it is still installed at the version that check reported.
expect "--keep keeps the package the full check found" \
    "$(bash "$CHECK" --local --aur "" --keep "$(printf '%s\t%s\t99.0-1' "$PKG" "$INSTALLED")")" \
    "$((base_count + 1))" "$(printf '##PUPD-PKG\t%s\t%s\t99.0-1' "$PKG" "$INSTALLED")"

# The fixture endpoint stands in for the live service, so the cases do not
# depend on what the AUR publishes today.
printf '{"resultcount":1,"results":[{"Name":"%s","Version":"99-1"}]}' "$PKG" >"$TMP/newer.json"
printf '{"resultcount":1,"results":[{"Name":"%s","Version":"%s"}]}' "$PKG" "$INSTALLED" >"$TMP/current.json"

# A local refresh never asks the AUR, even when a pending update waits there:
# its answer carries no AUR line and the count stays the pacman one.
local_out=$(PACMAN_UPDATES_AUR_URL="file://$TMP/newer.json" bash "$CHECK" --local --aur "$PKG")
if printf '%s\n' "$local_out" | grep -q '^##PUPD-AUR'; then
    fail "--local reports no AUR line"
    printf '%s\n' "$local_out"
else
    expect "--local leaves the AUR side to --aur-only" "$local_out" "$base_count"
fi

aur_case() { # <description> <fixture> <expected count> [<expected exact line>]
    local desc=$1 fixture=$2 want_count=$3 want=${4:-}
    expect "$desc" \
        "$(PACMAN_UPDATES_AUR_URL="file://$fixture" bash "$CHECK" --aur-only --aur "$PKG")" \
        "$want_count" "$want"
}

aur_case "--aur-only reports a pending AUR update" "$TMP/newer.json" 1 \
    "$(printf '##PUPD-AUR\t%s\t%s\t99-1' "$PKG" "$INSTALLED")"

aur_case "--aur-only reports nothing once installed at that version" "$TMP/current.json" 0

# A failed request has to be distinguishable from an empty one: no END line, so
# the window keeps the list it already shows.
if PACMAN_UPDATES_AUR_URL="file://$TMP/missing.json" bash "$CHECK" --aur-only --aur "$PKG" \
        >"$TMP/failed.out" 2>&1; then
    fail "--aur-only exits nonzero when the AUR cannot be reached"
    cat "$TMP/failed.out"
elif grep -q '^##PUPD-END' "$TMP/failed.out"; then
    fail "--aur-only printed an END line for a failed request"
    cat "$TMP/failed.out"
else
    echo "ok: --aur-only fails without an END line"
fi

if [ "$FAILURES" -ne 0 ]; then
    echo "LOCAL_REFRESH_TEST=FAIL failures=$FAILURES"
    exit 1
fi
echo "LOCAL_REFRESH_TEST=PASS"
