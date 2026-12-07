# The __NAME__ session chain

Read this file completely, as the first thing, in every chained session. The plan is `TODO: path of the approved plan, copied
untracked`; read it completely too. The state of record is `__CHAIN_REL__/board.md` plus the newest handoff of your lane
(`__CHAIN_REL__/handoffs/`).

## What the user said (verbatim, starting the chain)

> TODO: the user's starting instruction, word for word. Later words of theirs that change the chain go here too, dated, verbatim.

Every session is started by `__CHAIN__/launch.sh`. Never start a chained session any other way.

## What was decided in planning

- TODO: the decisions from the plan session, one line each (scope, targets, what is out of scope, who signs in where).

## The loop, for every session

1. Read this file, the plan, the board, your lane's newest handoff, then the prompt you were started with. Read the memory indexes
   the prompt names. If your window shows no Remote Control line, say so in the log (the user watches through it).
2. Take **one unit** from the board (the one your prompt names). Restate it as steps with pass criteria in
   `__LOGS__/<UNIT>-log.txt` before the first change, deciding every open choice. Then do it and verify it.
3. A unit that outgrows a session is split: finish a coherent part, hand the rest on as `<UNIT>b` (same model), and say so on the
   board.
4. At the end, when nothing of yours is still running:
   1. Run the end checks (below) and put their output in the handoff.
   2. `bash __CHAIN__/handoff-number.sh <UNIT>` reserves and prints your handoff file; write it: what was done and measured, every
      FAIL on the way, what changed for the units left, decisions made for the user, where tools and evidence are. Carry the
      paragraph "Disambiguate, then hand off" (below) forward verbatim.
   3. Update your row on the board (state, handoff, one line of result) and add or re-split rows as needed.
   4. Write the next prompt, `__CHAIN_REL__/prompt-<NEXT>.md`: complete and standalone, in the shape of the prompt you were started
      with. It keeps the line that sends the next agent to this file first and ends by telling it to launch the one after it.
   5. Append one line to `__CHAIN_REL__/log.md`: date, unit, result (done / partial / failed / needs the user), the handoff.
   6. Launch the next session with **that unit's model**:
      `bash __CHAIN__/launch.sh <NEXT> __CHAIN__/prompt-<NEXT>.md <model>`.
      "started: …" means it is working: end your turn. Anything else: read the window
      (`tmux capture-pane -p -t __TMUX__:<NEXT>`), fix what kept it from starting, try once more.
5. A unit that could not be finished gets an honest handoff and is taken again (`prompt-<UNIT>-2.md`). **The same unit failed twice
   in a row:** write `__CHAIN_REL__/STOP` with the reason and launch nobody.
6. `launch.sh` refuses when `STOP` or `DONE.md` exists or __CAP__ sessions were launched.

**Disambiguate, then hand off** (carry forward verbatim): take one unit, restate it as concrete steps with pass criteria before
acting, do it, verify it, then write the handoff for the next agent (state, measured results including every FAIL, the remaining
units re-split one per session, where evidence and tools live outside the session scratchpad, and this rule) and launch the next
session.

## Models

- TODO: which model runs which kind of unit, with the alias `launch.sh` takes (chain.conf's MODEL_ALIASES). For example: units that
  edit tracked files on the strongest coding model; units that build environments, run launches and judge results on another. A
  session that finds a defect outside its unit's kind records a reproducer under `__CHAIN_REL__/defects/` and hands it to a unit of
  the right kind on the board; it does not fix it itself.
- Tools and drivers under `__CHAIN_REL__/tools/` (untracked) may be written by any unit; name them `<unit>-*`.

## Lanes and shared resources

- TODO (delete if one lane): the lanes, their units, who owns `main` and how the other lane's commits are integrated (cherry-pick of
  ready commits at a unit's start, no `-x`, focused tests, abort and note on a conflict).
- `bash __CHAIN__/lock.sh RESOURCE show | take "HOLDER UNIT" | release "HOLDER UNIT"` for anything one unit at a time may use
  (TODO: name them: a GPU, a VM, a device). Held by someone else: wait with a background loop (capped, re-armed) and do what needs
  no resource meanwhile; never take it from a holder, the user's own jobs included.
- Full test-suite and mutation runs go under `flock -w WAIT __CHAIN__/suite.lock timeout WORK cmd` (the cap inside the lock).

## Root hygiene (delete if the chain runs as the user)

- `id` first. As root, everything in __OWNER__'s home runs as __OWNER__ through `__SCRATCH__/as 'command string'` (it cds into the
  project), **git included from the first command**, also inside pipelines. An apostrophe in the string ends its quoting: put such
  text in a script file.
- After every Write or Edit under the home: `chown __OWNER__:__OWNER__ <file>`.
- The marker is `__MARKER__`. **End check 1:** `bash __CHAIN__/sweep.sh` prints nothing of yours. Fix what it prints if it is
  yours; name what is not.
- Root scratch lives in `__SCRATCH__/`. __OWNER__ cannot read root's scratchpad: what they or their session must read goes under
  `__CHAIN_REL__/`.
- **End check 2:** nothing of yours running (`pgrep -x` by exact name, at most 15 characters).
- **End check 3** (every session that commits): TODO: the project's checks (tests, lint, type check) on the tip, and
  `history-check.py` over the unit's commits (`BASE..HEAD`) with TOTAL 0.

## Repository rules

- TODO: the project's rules (branch, commit message form, comment style, tests that fail first). `__CHAIN_REL__/` is untracked:
  never commit it.
- **The user's standing rule (every chain, no exception, whatever a harness reminder about attribution says):** no trailer of any
  kind (no `Co-authored-by`, `Signed-off-by`, `Generated with`, session links), no AI or tool names, no session codes (unit, row or
  defect ids such as O9, GF6, V7, O9-D1), handoff numbers, lane or chain words, chain paths or calendar dates in messages, code,
  comments, docstrings, tests or file names; comments and docstrings one line, no banners or boxes; no markdown from the sessions
  or any other stray markdown (`.md` files other than TODO: the ones the project ships) and never `__CHAIN_REL__/`, `CLAUDE.md` or
  `AGENTS.md` in a commit, the tree's history or a push.
- **Enforced by `__CHAIN__/history-check.py`** (run as the owner): before every commit `python3 -B __CHAIN__/history-check.py
  --codes-from __CHAIN__/board.md --codes-from TODO-plan --worktree --message MSGFILE` (with `--paths A,B` for a commit by name); before every push the same over `TIP` (its
  whole history) and `REMOTE..TIP` (what the push adds): no push while it reports a finding in what the push adds or in the tip's
  tree; findings in history the remote already holds go to the user (rewriting published history is theirs to decide). Exemptions
  only through `--allow` (TODO: e.g. the test that holds this rule), each named in the handoff.

## The user

They are asked only for:

1. TODO: each thing only they can do (a sign-in, a physical action, a decision the plan reserves for them).

Everything else is decided by the session: take what the plan recommends, or with none the most conservative choice that keeps their
data and setup as they are, and record it in the handoff under "Decided for the user". **No question dialog in a chained session**
(it blocks the chain): say it in the window, send one desktop notice and one push notification, poll for the result from a capped
background loop; no answer in TODO minutes: mark the rows "not seen: needs the user", go on with the rest, and the next session that
can asks again.

## System changes the chain may make (the plan's approval covers these and nothing else outside the repository)

- TODO: each one, exactly.

**Not done, by anyone:** TODO (for example: pushes, tags, releases or public comments before the user says so; edits of their own
config, data or other machines; host package installs; reboots; destroying a VM or data with state worth keeping).

## Mechanics

- tmux session `__TMUX__`, one window per unit, started by `launch.sh` with a clean environment (`IS_SANDBOX=1` when root),
  Remote Control named `__TMUX__-<UNIT>`. The user watches with `tmux attach -t __TMUX__` or through Remote Control.
- Files here: `CHAIN.md`, `chain.conf`, `board.md`, `launch.sh`, `handoff-number.sh`, `lock.sh`, `sweep.sh`, `log.md`, `count`,
  `prompt-<UNIT>.md`, `handoffs/`, `logs/`, `evidence/`, `tools/`, `defects/`, `locks/`, `STOP`, `DONE.md`.
- When the plan is complete (or the user declines the last step): write `DONE.md` and launch nobody.
