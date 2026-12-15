#!/usr/bin/env bash
# Exit 0 when the live APT site's Packages file is byte-identical to the
# locally generated one (nothing to deploy), 1 when it differs (publish),
# 2 when the site is unreachable, 3 when the local file is missing
# (fail-safe: anything other than an exact match publishes).
#
# usage: apt_should_publish.sh <local-Packages-file> [packages-url]
set -uo pipefail
local_file=${1:?local Packages file required}
url=${2:-https://ytoaa.github.io/termux-chromium-sandbox/dists/stable/main/binary-aarch64/Packages}
[ -f "$local_file" ] || { echo "local Packages file missing -> publish"; exit 3; }
tmp=$(mktemp "${TMPDIR:-/tmp}/aptsite.XXXXXX") || { echo "mktemp failed -> publish"; exit 2; }
trap 'rm -f "$tmp"' EXIT
if ! curl -fsSL --max-time 30 "$url" -o "$tmp" 2>/dev/null; then
  echo "site unreachable -> publish"
  exit 2
fi
if cmp -s "$local_file" "$tmp"; then
  echo "site matches local Packages -> skip"
  exit 0
fi
echo "site differs from local Packages -> publish"
exit 1
