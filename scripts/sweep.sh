#!/bin/bash
# sweep.sh: the root-owned sweep of a root chain: files under the owner's home owned by root and newer than the chain's start marker.
# Prints them and exits 1 when there are any (fix yours with chown; name the ones that are not yours). Reads chain.conf beside this file.
set -u
HERE=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# shellcheck source=/dev/null
. "$HERE/chain.conf" || exit 2
H=$(getent passwd "$OWNER" | cut -d: -f6)
[ -e "$MARKER" ] || { echo "no marker at $MARKER"; exit 2; }
out=$(find "$H" -xdev -user root -newer "$MARKER" 2>/dev/null)
[ -z "$out" ] && { echo "sweep: nothing root-owned under $H newer than the marker"; exit 0; }
printf '%s\n' "$out"; exit 1
