#!/bin/bash
# handoff-number.sh UNIT: reserve the next handoff file (HANDOFF_PREFIX NN .md) for UNIT and print its path. Every lane writes handoffs;
# the lock keeps the numbers apart. Reads chain.conf beside this file.
set -u
HERE=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# shellcheck source=/dev/null
. "$HERE/chain.conf" || exit 2
unit=${1:?usage: handoff-number.sh UNIT}
exec 9>"$CHAIN_DIR/.handoff.lock"; flock 9
n=${HANDOFF_FIRST:-1}
while [ -e "${HANDOFF_PREFIX}$(printf %02d "$n").md" ]; do n=$((n + 1)); done
f=${HANDOFF_PREFIX}$(printf %02d "$n").md
mkdir -p "$(dirname "$f")"
printf '# %s: handoff %02d (%s)\n' "$CHAIN_NAME" "$n" "$unit" > "$f"
[ "$(id -u)" = 0 ] && chown "$OWNER:$OWNER" "$f" "$(dirname "$f")" "$CHAIN_DIR/.handoff.lock"
echo "$f"
