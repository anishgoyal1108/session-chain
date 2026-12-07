#!/bin/bash
# launch.sh NAME PROMPT_FILE [MODEL]: start the next chained Claude Code session in tmux window NAME with PROMPT_FILE's text as its
# first message, and wait until it is working. Reads chain.conf beside this file. Exit 0 and "started: ..." when it is; anything else
# means it is not (read the window: tmux capture-pane -p -t SESSION:NAME).
set -u
HERE=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
# shellcheck source=/dev/null
. "$HERE/chain.conf" || { echo "no chain.conf beside $0"; exit 2; }
name=${1:?usage: launch.sh NAME PROMPT_FILE [MODEL]}; prompt=${2:?prompt file}; model=${3:-$DEFAULT_MODEL}

model_id=
for pair in $MODEL_ALIASES; do [ "${pair%%=*}" = "$model" ] && model_id=${pair#*=}; done
[ -n "$model_id" ] || model_id=$model          # a full model id or a claude CLI alias passes through
case $prompt in /*) ;; *) prompt=$PROJECT/$prompt ;; esac
[ -e "$CHAIN_DIR/STOP" ] && { echo "STOP file present; not launching"; cat "$CHAIN_DIR/STOP"; exit 3; }
[ -e "$CHAIN_DIR/DONE.md" ] && { echo "DONE.md present: the chain is finished; not launching"; exit 3; }
[ -s "$prompt" ] || { echo "no prompt at $prompt"; exit 2; }
if tmux list-windows -t "$TMUX_SESSION" -F '#{window_name}' 2>/dev/null | grep -qx -- "$name"; then
    echo "a window named $name exists already; pick another name ($name-2)"; exit 2
fi

# Every lane launches through this file: the count is taken under a lock.
exec 9>"$CHAIN_DIR/.count.lock"
flock 9
n=$(cat "$CHAIN_DIR/count" 2>/dev/null || echo 0); n=$((n + 1))
[ "$n" -gt "$CAP" ] && { echo "the chain has launched $CAP sessions; not launching"; exit 4; }
echo "$n" > "$CHAIN_DIR/count"
flock -u 9; exec 9>&-
[ "$(id -u)" = 0 ] && chown "$OWNER:$OWNER" "$CHAIN_DIR/count" "$CHAIN_DIR/.count.lock" 2>/dev/null

# A clean environment: none of the launching session's CLAUDE* or TMUX variables leak into the next one.
if [ "$(id -u)" = 0 ]; then
    run_home=/root; run_user=root; sandbox="IS_SANDBOX=1"      # Claude Code refuses to bypass permissions as root without it
else
    run_home=$HOME; run_user=$(id -un); sandbox=""
fi
rc_flag=""
[ "${REMOTE_CONTROL:-1}" = 1 ] && rc_flag="--remote-control '$TMUX_SESSION-$name'"
cmd="cd '$PROJECT' && exec env -i HOME=$run_home USER=$run_user LOGNAME=$run_user SHELL=/bin/bash \
TERM=xterm-256color LANG=${LANG:-en_US.UTF-8} PATH=/usr/local/sbin:/usr/local/bin:/usr/bin:/bin:$run_home/.local/bin \
$sandbox $CLAUDE_BIN --model $model_id $rc_flag --dangerously-skip-permissions \"\$(cat '$prompt')\""
if tmux has-session -t "$TMUX_SESSION" 2>/dev/null; then
    tmux new-window -d -t "$TMUX_SESSION" -n "$name" "$cmd"
else
    env -u CLAUDECODE -u TMUX tmux new-session -d -s "$TMUX_SESSION" -n "$name" -x 220 -y 50 "$cmd"
    tmux set-option -t "$TMUX_SESSION" remain-on-exit on >/dev/null
fi
# By window id: a name such as "12" would be read as window number 12.
target=$(tmux list-windows -t "$TMUX_SESSION" -F '#{window_id} #{window_name}' | awk -v n="$name" '$2==n{id=$1} END{print id}')
[ -n "$target" ] || { echo "no window named $name"; exit 5; }

for _ in $(seq 1 "${START_WAIT_TICKS:-90}"); do
    sleep 2
    pane=$(tmux capture-pane -p -t "$target" 2>/dev/null) || { echo "the window is gone"; exit 5; }
    # First-run dialogs of the CLI: the bypass-permissions warning, then the folder trust question.
    if printf '%s' "$pane" | grep -q 'Yes, I accept'; then
        tmux send-keys -t "$target" Down; sleep 0.5; tmux send-keys -t "$target" Enter; continue
    fi
    if printf '%s' "$pane" | grep -qiE 'Do you trust|Yes, proceed|trust this folder'; then
        tmux send-keys -t "$target" Enter; continue
    fi
    if printf '%s' "$pane" | grep -qE "${WORKING_MARK:-esc to interrupt}"; then
        echo "started: $TMUX_SESSION:$name (chain session $n, $model_id)"
        printf '%s launched #%s %s (%s) from %s\n' "$(date -Is)" "$n" "$name" "$model" "${prompt#"$PROJECT"/}" >> "$CHAIN_DIR/log.md"
        [ "$(id -u)" = 0 ] && chown "$OWNER:$OWNER" "$CHAIN_DIR/log.md" 2>/dev/null
        exit 0
    fi
done
echo "not working after $(( ${START_WAIT_TICKS:-90} * 2 )) s; the window shows:"
tmux capture-pane -p -t "$target" | tail -25
exit 6
