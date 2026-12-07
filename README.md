# session-chain

A Claude Code skill for work that does not fit in one session. It runs a project as a chain of sessions in tmux: each session takes one unit from a board, does it, verifies it, writes a handoff and the next session's prompt, and launches that session.

I wrote it after too many long jobs died with their context window. A release with a dozen test campaigns across VMs would get halfway, compact, and lose what it had already decided. With a chain the state lives in a folder, not in a session: `CHAIN.md` holds the plan and the rules, the board has one row per unit, and the newest handoff says where things stand. Any session can pick it up cold, and so can I.

<!-- screenshot: a tmux session with three or four chain windows open and board.md beside it -->

## What it does

- **One unit per session, a model per unit.** Code-editing units can run on one model and verification units on another. The launcher opens the tmux window, answers Claude Code's first-run dialogs, turns on Remote Control and waits until the session is working.
- **Stops when it should.** A `STOP` file, a session cap or `DONE.md` keeps the next session from launching.
- **Root chains that leave your home alone.** Units that need system changes run as root. Everything under your home goes through an `as` wrapper, so files stay yours, and `sweep.sh` lists any root-owned file a session left behind.
- **Parallel lanes.** Two lanes can work side by side and share a GPU, a VM or the test suite through `lock.sh`.
- **A check before every commit and push.** `history-check.py` reads the commits, their diffs and the tree for what a chain should never publish: trailers, the chain's own unit codes and bookkeeping paths, calendar dates, stray markdown and decorated comments.
- **It asks you only for what needs you.** A sign-in, a physical action, a decision to publish. Anything else it decides, and writes down under "Decided for the user" in the handoff.

## Install

```sh
git clone https://github.com/anishgoyal1108/session-chain ~/.claude/skills/session-chain
```

It needs Claude Code, tmux, `flock` (util-linux) and Python 3.

## Use

Get a plan approved, then ask for it to be turned into a session chain. Or scaffold one by hand:

```sh
bash ~/.claude/skills/session-chain/scripts/init-chain.sh \
  --project /path/to/repo --name proj-1.2 --owner "$USER"
```

That writes the chain folder (`chain.conf`, `launch.sh`, `CHAIN.md`, `board.md` and the rest) into the project, untracked. Fill in `CHAIN.md`, write the board and the first prompt, and start it:

```sh
bash plans/chain-proj-1.2/launch.sh UNIT1 plans/chain-proj-1.2/prompt-UNIT1.md
tmux attach -t proj-1.2
```

`SKILL.md` is the full manual. `references/traps.md` is the list of things that went wrong for me, so they don't have to go wrong for you.

## Files

| File | What it is |
|---|---|
| `SKILL.md` | The skill: starting a chain, being a session in one, root hygiene, lanes, the human |
| `scripts/init-chain.sh` | Scaffolds a chain folder |
| `scripts/launch.sh` | Starts the next session in a tmux window and waits until it works |
| `scripts/lock.sh`, `sweep.sh`, `handoff-number.sh` | Resource locks, the root-owned sweep, handoff numbering |
| `scripts/as-wrapper.sh` | The run-as-the-owner wrapper for root chains |
| `scripts/history-check.py` | The pre-commit and pre-push check |
| `references/` | Templates for `CHAIN.md`, the prompt and the handoff, and the traps list |
