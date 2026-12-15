#!/usr/bin/env bash
# Exit 0 when the live APT site already serves exactly this deb (matching
# Version AND SHA256 in Packages) => a publish run is a no-op (skip=true).
# Non-zero otherwise: missing/stale site, or unreachable site => publish
# (fail-safe: an unreachable site must never be treated as "already current").
#
# usage: apt_should_publish.sh <version> <sha256> [packages-url]
set -uo pipefail
ver=${1:?version required}
sha=${2:?sha256 required}
url=${3:-https://ytoaa.github.io/termux-chromium-sandbox/dists/stable/main/binary-aarch64/Packages}
cur=$(curl -fsSL --max-time 30 "$url" 2>/dev/null) || { echo "site unreachable -> publish"; exit 2; }
if printf '%s\n' "$cur" | grep -qx "Version: ${ver}" \
   && printf '%s\n' "$cur" | grep -qx "SHA256: ${sha}"; then
  echo "site already serves ${ver} (${sha}) -> skip"
  exit 0
fi
echo "site stale/missing for ${ver} -> publish"
exit 1
