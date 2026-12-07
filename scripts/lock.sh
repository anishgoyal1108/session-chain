#!/bin/bash
# lock.sh RESOURCE show | take HOLDER | release HOLDER: who holds a shared resource (a GPU, a VM, a device, a service) across lanes.
# The lock file holds one line: "free" or the holder ("<what> <UNIT>", e.g. "vm-fedora O6" or "host JOB-3"). take succeeds only from
# "free"; release only by the holder. An executable locks/RESOURCE.check beside it, when present, must exit 0 for take and for release
# (e.g. "the card is back on the host driver"). rc 0 done, 1 held by someone else, 2 usage, 3 the check failed.
set -u
HERE=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# shellcheck source=/dev/null
. "$HERE/chain.conf" || exit 2
res=${1:?usage: lock.sh RESOURCE show|take HOLDER|release HOLDER}; act=${2:-show}
D=$CHAIN_DIR/locks; mkdir -p "$D"
L=$D/$res.lock; C=$D/$res.check
[ -e "$L" ] || echo free > "$L"
exec 9>"$L.flock"; flock 9
cur=$(cat "$L")
check() { [ -x "$C" ] || return 0; "$C" >/dev/null 2>&1; }
case $act in
show)
    echo "lock $res: $cur$([ -x "$C" ] && { check && echo "; check ok" || echo "; check FAILS"; })" ;;
take)
    h=${3:?holder, e.g. "vm-fedora O6"}
    [ "$cur" = "$h" ] && { echo "already yours: $cur"; exit 0; }
    [ "$cur" = free ] || { echo "held: $cur"; exit 1; }
    check || { echo "free by the file, but $C fails"; exit 3; }
    echo "$h" > "$L"; echo "taken: $h"
    printf '%s take %s\n' "$(date -Is)" "$h" >> "$L.log" ;;
release)
    h=${3:?holder}
    [ "$cur" = "$h" ] || { echo "not yours: $cur"; exit 1; }
    check || { echo "$C fails; put the resource back first"; exit 3; }
    echo free > "$L"; echo "released by $h"
    printf '%s release %s\n' "$(date -Is)" "$h" >> "$L.log" ;;
*)
    echo "usage: lock.sh RESOURCE show | take HOLDER | release HOLDER"; exit 2 ;;
esac
[ "$(id -u)" = 0 ] && chown "$OWNER:$OWNER" "$L" "$L.flock" "$L.log" 2>/dev/null
exit 0
