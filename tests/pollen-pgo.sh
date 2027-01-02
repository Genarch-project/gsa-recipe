#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
source "$root/lib/pgo.sh"

arch-meson() {
  [[ $* == *'-Dtests=enabled -Db_pgo=generate -Db_lto=false' ]] || return 1
  mkdir -p "$2/umbriel/tests"
}

ninja() {
  [[ $* == "-C $work/build meson-test-prereq" ]] || return 1
  printf '%s\n' "$*" >> "$work/prereqs"
}

meson() {
  printf '%s\n' "$*" >> "$work/phases"
}

pgo_train_meson() {
  test -s "$work/prereqs" || return 1
  [[ $2 == 180 && $3 == --suite && $4 == umbriel ]] || return 1
  touch "$1/umbriel/one.gcda" "$1/umbriel/tests/test-only.gcda"
}

: > "$work/phases"
if (pgo_build_pollen_umbriel source "$work/build" 2) > "$work/thin.log" 2>&1; then
  printf 'Thin profile passed the PGO gate\n' >&2
  exit 1
fi
grep -Fq 'PGO profile incomplete: 1 Umbriel .gcda files, need 2' "$work/thin.log"
if grep -Fq 'configure ' "$work/phases"; then
  printf 'Thin profile entered the profile-use phase\n' >&2
  exit 1
fi

pgo_build_pollen_umbriel source "$work/build" 1
grep -Fxq "configure $work/build -Dtests=disabled -Db_pgo=use -Db_lto=true" "$work/phases"

for base in pollen pollen-spicy; do
  recipe="$root/packages/$base-pgo-umbriel-git/PKGBUILD"
  grep -Fq 'pgo_build_pollen_umbriel' "$recipe"
  grep -Fxq '  verify_no_profile_instrumentation "$pkgdir"' "$recipe"
done
