#!/bin/sh
set -eu

die() {
    printf "%s\n" "$1" >&2
    exit 1
}

target="${1:-$(command -v ani-cli || true)}"
[ -f "$target" ] || die "ani-cli not found. Usage: $0 [path/to/ani-cli]"
unrecognised="Unrecognised ani-cli version, $target is unchanged"
version="$(sed -n 's/^version_number="\([^"]*\)"$/\1/p' "$target")"
[ -n "$version" ] || die "$unrecognised"

tmp="$target.tmp"
trap 'rm -f "$tmp"' EXIT
cp -p "$target" "$tmp"

sed 's/sort -n -r -s/sort -s -k1,1nr/' "$target" >"$tmp"
grep -qF 'sort -s -k1,1nr' "$tmp" || die "$unrecognised"
sh -n "$tmp"

if cmp -s "$target" "$tmp"; then
    printf "Nothing to fix in %s (ani-cli %s)\n" "$target" "$version"
    exit 0
fi
mv "$tmp" "$target"
printf "Patched %s (ani-cli %s)\n" "$target" "$version"
