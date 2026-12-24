#!/usr/bin/env bash
# Builds .release/Pugilist-<version>.zip: the Pugilist/ folder with the version written into the TOC.
# Publishes nothing.
#
# Usage: scripts/package.sh [version]   (default: git describe)
# Needs: git, zip.
set -euo pipefail

root="$(git rev-parse --show-toplevel)"
version="${1:-$(git -C "$root" describe --tags --always --dirty)}"
out="$root/.release"
addon="$out/Pugilist"

rm -rf "$out"
mkdir -p "$addon"
cp -R "$root/Pugilist/." "$addon/"
cp "$root/LICENSE" "$addon/LICENSE"

sed -i "s/@project-version@/$version/" "$addon/Pugilist.toc"
if grep -q '@project-version@' "$addon/Pugilist.toc"; then
  echo "Version token was not replaced" >&2
  exit 1
fi

(cd "$out" && zip -qr "Pugilist-$version.zip" Pugilist)
echo "$out/Pugilist-$version.zip"
