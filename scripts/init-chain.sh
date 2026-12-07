#!/bin/bash
# init-chain.sh --project DIR --name NAME [--owner USER] [--chain-dir REL] [--scratch DIR] [--tmux SESSION] [--cap N]
#               [--models "alias=id ..."] [--default-model ALIAS] [--handoff-prefix REL] [--no-remote-control] [--claude BIN] [--force]
# Scaffold a session chain in a project: chain.conf, launch.sh, handoff-number.sh, lock.sh, sweep.sh, CHAIN.md (template), board.md,
# log.md, count, logs/ evidence/ tools/ folders, the start marker, and in root mode the `as` wrapper in the scratch folder. Changes nothing outside
# the chain folder, the scratch folder and the marker. Prints what to fill in next.
set -eu
SKILL=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
project= name= owner= chain_rel= scratch= session= cap=60 models= default_model= hprefix= rc=1 claude_bin=claude force=0
while [ $# -gt 0 ]; do
    case $1 in
        --project) project=$2; shift 2 ;;
        --name) name=$2; shift 2 ;;
        --owner) owner=$2; shift 2 ;;
        --chain-dir) chain_rel=$2; shift 2 ;;
        --scratch) scratch=$2; shift 2 ;;
        --tmux) session=$2; shift 2 ;;
        --cap) cap=$2; shift 2 ;;
        --models) models=$2; shift 2 ;;
        --default-model) default_model=$2; shift 2 ;;
        --handoff-prefix) hprefix=$2; shift 2 ;;
        --no-remote-control) rc=0; shift ;;
        --claude) claude_bin=$2; shift 2 ;;
        --force) force=1; shift ;;
        -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
        *) echo "unknown option: $1"; exit 2 ;;
    esac
done
[ -n "$project" ] && [ -n "$name" ] || { echo "usage: init-chain.sh --project DIR --name NAME [options] (--help)"; exit 2; }
project=$(cd "$project" && pwd)
case $name in *[!A-Za-z0-9._-]*) echo "--name takes letters, digits, '.', '_' and '-' only"; exit 2 ;; esac
[ -n "$owner" ] || owner=$(stat -c %U "$project")
H=$(getent passwd "$owner" | cut -d: -f6); [ -n "$H" ] || { echo "no user $owner"; exit 2; }
[ -n "$chain_rel" ] || chain_rel=plans/chain-$name
[ -n "$session" ] || session=$name
[ -n "$hprefix" ] || hprefix=$chain_rel/handoffs/handoff-
[ -n "$default_model" ] || default_model=opus
[ -n "$models" ] || models="opus=opus sonnet=sonnet"
root_mode=0; [ "$(id -u)" = 0 ] && root_mode=1
[ -n "$scratch" ] || { [ $root_mode = 1 ] && scratch=/root/chain-$name || scratch=$H/.cache/session-chain/$name/scratch; }
CD=$project/$chain_rel
[ -e "$CD/chain.conf" ] && [ $force = 0 ] && { echo "$CD/chain.conf exists: this chain is set up already (--force rewrites the scripts and chain.conf only)"; exit 3; }
top=$project/${chain_rel%%/*}; top_new=0; [ -e "$top" ] || top_new=1
mkdir -p "$CD/locks" "$CD/logs" "$CD/evidence" "$CD/tools" "$scratch"
marker=$H/.cache/session-chain/$name/marker
mkdir -p "$(dirname "$marker")"; [ -e "$marker" ] || touch "$marker"

cat > "$CD/chain.conf" <<EOF
# chain.conf: read by launch.sh, handoff-number.sh, lock.sh and sweep.sh (bash syntax). Written by session-chain's init-chain.sh.
CHAIN_NAME=$name
PROJECT=$project
CHAIN_DIR=$CD
LOGS=$CD/logs
EVIDENCE=$CD/evidence
TOOLS=$CD/tools
TMUX_SESSION=$session
OWNER=$owner
SCRATCH=$scratch
CAP=$cap
HANDOFF_PREFIX=$project/$hprefix
HANDOFF_FIRST=1
MODEL_ALIASES="$models"
DEFAULT_MODEL=$default_model
REMOTE_CONTROL=$rc
CLAUDE_BIN=$claude_bin
MARKER=$marker
EOF
for s in launch.sh handoff-number.sh lock.sh sweep.sh history-check.py; do install -m 0755 "$SKILL/scripts/$s" "$CD/$s"; done
if [ $force = 0 ] || [ ! -e "$CD/CHAIN.md" ]; then
    sed -e "s#__NAME__#$name#g; s#__PROJECT__#$project#g; s#__CHAIN__#$CD#g; s#__CHAIN_REL__#$chain_rel#g; s#__OWNER__#$owner#g; \
            s#__SCRATCH__#$scratch#g; s#__TMUX__#$session#g; s#__CAP__#$cap#g; s#__MARKER__#$marker#g; s#__LOGS__#$chain_rel/logs#g" \
        "$SKILL/references/chain-md-template.md" > "$CD/CHAIN.md"
fi
[ -e "$CD/board.md" ] || cat > "$CD/board.md" <<'EOF'
# Board

One row per unit. States: `todo`, `running`, `done`, `partial`, `failed`, `needs <user>`. Each session edits its own row at the start
(`running`) and at the end, and adds rows when it splits a unit. "Needs" lists what must be `done` first.

| Unit | Lane | Model | What | Needs | State | Handoff | Result |
|---|---|---|---|---|---|---|---|

Notes:

EOF
[ -e "$CD/log.md" ] || : > "$CD/log.md"
[ -e "$CD/count" ] || echo 0 > "$CD/count"
if [ $root_mode = 1 ]; then
    sed -e "s#__OWNER__#$owner#g; s#__PROJECT__#$project#g" "$SKILL/scripts/as-wrapper.sh" > "$scratch/as"
    chmod 0755 "$scratch/as"
    chown -R "$owner:$owner" "$CD" "$H/.cache/session-chain"
    [ $top_new = 1 ] && chown -R "$owner:$owner" "$top"
fi
tracked=$(cd "$project" && { [ $root_mode = 1 ] && sudo -u "$owner" git ls-files -- "$chain_rel" || git ls-files -- "$chain_rel"; } 2>/dev/null | head -1)
echo "chain folder: $CD"
echo "  chain.conf launch.sh handoff-number.sh lock.sh sweep.sh history-check.py CHAIN.md board.md log.md count locks/ logs/ evidence/ tools/"
echo "marker:       $marker"
[ $root_mode = 1 ] && echo "as wrapper:   $scratch/as   (root mode: run everything in $H through it, git included)"
[ -n "$tracked" ] && echo "WARNING: git tracks files under $chain_rel; a chain folder must stay untracked"
cat <<EOF
next:
  1. fill the TODOs in $CD/CHAIN.md from the approved plan (the user's words verbatim, units and models, allowed system changes)
  2. add the units to board.md; write $CD/prompt-<FIRST>.md ($SKILL/references/prompt-template.md)
  3. bash $CD/launch.sh <FIRST> $CD/prompt-<FIRST>.md <model>
EOF
