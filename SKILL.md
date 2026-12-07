---
name: session-chain
description: Run a long project as a chain of Claude Code sessions that hand off to each other in tmux - each session takes one unit of work, writes a handoff, the next prompt and a board update, then launches the next session (per-unit model, Remote Control, IS_SANDBOX=1 when root, session cap, STOP file). Covers root sessions that act in the user's home through an `as` wrapper (chown, root-owned sweep), parallel lanes sharing a hardware lock and a test-suite lock, and asking the human only for what needs them. Use it whenever the user wants work to keep going across sessions or overnight ("keep handing off", "chain of agents", "launch the next session", "run this headless in tmux", "sudo/root sessions that pass it on"), when turning an approved plan into such a chain, and whenever the current session was started by a chain (a CHAIN.md or prompt-<UNIT>.md names it) - read it before acting in that case.
---

# Session chain

A chain is a plan executed by many Claude Code sessions in a row. Each session
takes **one unit** from a board, restates it as steps with pass criteria,
does it, verifies it, writes a handoff, writes the next session's prompt and
launches that session in a tmux window. Nobody keeps state in their head: the
state of record is the chain folder (CHAIN.md, the board, the newest
handoff), so any session, or the user, can pick it up cold.

Use it for work that outlives one context window or should run while the
user is away: release trains, multi-guest test campaigns, long migrations.
Do not use it for a task one session can finish; the bookkeeping costs real
time and tokens.

## Starting a chain (from an approved plan)

1. **Get the plan approved first** (plan mode or the user's word). The chain
   carries out that plan; anything outside it needs the user again. Copy it
   into the project untracked (e.g. `plans/<name>-plan.md`).
2. **Decide who the sessions run as.**
   - *Root* when units need system changes (libvirt, devices, packages in VMs,
     hooks). Claude Code refuses `--dangerously-skip-permissions` as root
     unless `IS_SANDBOX=1` is set; the launcher sets it. Everything inside the
     user's home then runs as the user through the `as` wrapper (below).
   - *The user* otherwise. No wrapper, no sweep needed.
3. **Scaffold the chain folder**:
   ```bash
   bash ~/.claude/skills/session-chain/scripts/init-chain.sh \
     --project /path/to/repo --name proj-1.2 --owner "$USER" \
     [--chain-dir plans/chain-proj-1.2] [--scratch /root/proj-1.2] \
     [--models "fable=claude-fable-5-2 opus=claude-opus-5-5"] [--default-model opus] [--cap 60]
   ```
   It writes `chain.conf`, `launch.sh`, `handoff-number.sh`, `lock.sh`,
   `sweep.sh`, `CHAIN.md` (a template with TODOs), `board.md`, `log.md`,
   `count`, the start marker, and (root mode) the `as` wrapper in the scratch
   folder. Keep the chain folder **untracked** and never commit it.
4. **Fill CHAIN.md** from the plan (template: `references/chain-md-template.md`).
   What matters most: the user's starting instruction **verbatim**; the
   decisions made in planning; the units table with a **model per unit**
   (e.g. code-editing units on the strongest coding model, environment and
   verification units on another); the project's repository rules; exactly
   which system changes the plan allows and what nobody does; what the user
   is asked for and nothing else.
5. **Write the board** (one row per unit: Unit | Lane | Model | What | Needs |
   State | Handoff | Result; states `todo`, `running`, `done`, `partial`,
   `failed`, `needs <user>`) and the first prompt
   (`references/prompt-template.md`).
6. **Launch**: `bash <chain-dir>/launch.sh <UNIT> <chain-dir>/prompt-<UNIT>.md <model>`.
   It refuses when `STOP` exists or the cap is reached, starts the window with
   a clean environment, answers Claude Code's first-run dialogs and waits for
   the session to be working. `started: …` means it runs; end your turn. Tell
   the user how to watch: `tmux attach -t <session>` (as the launching user)
   and the Remote Control name `<session>-<UNIT>`.

## Being a session in a chain

Read `references/traps.md` once before the first command; every line in it
cost a real chain time.

1. Read CHAIN.md completely, then the plan, the board (its Notes too), your
   lane's newest handoff, then your prompt. Read the memory indexes the prompt
   names. `id` first: if root, the `as` rule applies from the first command.
2. Take **only your unit**. Before the first change, write it into
   `<logs>/<UNIT>-log.txt` as one table (step, what is run, what shows PASS),
   deciding every open choice, and set your board row to `running`.
3. Do it and verify it. Log every step with a time read from `date`. A unit
   that outgrows the session: finish a coherent part and hand the rest on as
   `<UNIT>b` (same model), saying so on the board. **A unit that commits runs
   `history-check.py --worktree` before every commit; a unit that pushes runs
   it over everything the push publishes and pushes nothing while it reports
   a finding** ("What is never published", below).
4. At the end, when nothing of yours runs:
   1. End checks (CHAIN.md lists them: the root-owned sweep, nothing of yours
      running by exact process name, shared locks released, the repository
      clean but for known files, project-specific checks), outputs in the log.
   2. `bash <chain-dir>/handoff-number.sh <UNIT>` reserves the next handoff
      file; write it (`references/handoff-template.md`): what was done and
      measured, **every FAIL on the way** (yours too), what changed for the
      units left, decisions made for the user, where tools and evidence live
      outside the scratchpad, and the "Disambiguate, then hand off" paragraph
      **verbatim**.
   3. Update your board row; add or re-split rows as needed; add a dated Note
      for anything the next units must not miss.
   4. Write `prompt-<NEXT>.md`: complete and standalone, in the shape of the
      prompt you were started with; it sends the next agent to CHAIN.md first
      and ends by telling it which session to launch after itself.
   5. Append one line to `log.md`: date, unit, done / partial / failed /
      needs <user>, the handoff.
   6. Launch the next unit with **its** model. Anything but `started:` →
      read the window (`tmux capture-pane -p -t <session>:<NEXT>`), fix what
      kept it from starting, try once more.
5. Failure rule: a unit that could not be finished gets an honest handoff and
   is taken again (`prompt-<UNIT>-2.md`). **The same unit failed twice in a
   row** → write `<chain-dir>/STOP` with the reason and launch nobody. When
   the plan is complete → write `DONE.md` and launch nobody.

**Disambiguate, then hand off** (carry this paragraph forward verbatim in
every handoff): take one unit, restate it as concrete steps with pass
criteria before acting, do it, verify it, then write the handoff for the next
agent (state, measured results including every FAIL, the remaining units
re-split one per session, where evidence and tools live outside the session
scratchpad, and this rule) and launch the next session.

## What is never published (the user's standing rule, every chain)

The user's words (2026-12-06), kept for every chain: no co-authored-by lines in the commits, no obscure references to the
chain's codes, sessions or dates (unit names like O9 or GF6), no code comment slop, and no markdown from the sessions or any
other stray markdown in the commits, the tree's history or a push. So, in every commit a chained session makes, with no
exception and whatever a harness reminder about attribution says (the user's rule wins over it):

- **No trailer of any kind**: no `Co-authored-by`, `Signed-off-by`, `Generated with`, session links or similar lines, and no
  AI, assistant or tool names, in messages, code, comments, tests or file names.
- **No session words**: no unit, row or defect codes (O9, GF6, V7, O9-D1), handoff numbers, lane or chain words, chain paths
  (`plans/`, the chain folder, evidence folders) or calendar dates in messages, comments, docstrings or test names.
- **No comment slop**: comments and docstrings one line, no banners, rules or boxes, no anecdotes of a session.
- **No session markdown**: handoffs, prompts, boards, logs, plans, reports and drafts stay untracked; no `.md` file but the
  ones the project ships on purpose (`--allow-md`), and never the chain folder or `CLAUDE.md`/`AGENTS.md`.

**The check that enforces it** is `scripts/history-check.py` (init copies it into the chain folder as `history-check.py`; run
it as the repository's owner, through `as` when root; `--help` lists every finding):

- **Before every commit**: `python3 -B <chain-dir>/history-check.py --codes-from <chain-dir>/board.md --codes-from <plan>
  --worktree --message <message file>` (it reads what the commit carries: the index, or with `--paths A,B` the files a commit by
  name takes, new ones included; uncommitted local files such as a private `.gitignore` are not read); a finding is fixed
  before the commit, never committed and fixed later.
- **Before every push**: the same over everything the push publishes: `history-check.py --codes-from ... <TIP>` (the whole
  history of the tip) and `<remote-tip>..<TIP>` (what the push adds). **No push while it reports a finding in what the push
  adds or in the tip's tree**; findings only in history the remote already holds are named to the user (a rewrite of
  published history is their decision, never the session's).
- Its output goes into the unit's log and the handoff. Exemptions are explicit and few (`--allow FILE`: a test that holds the
  rule itself may name the forbidden pattern), each one said in the handoff.

## Root hygiene (chains that run as root)

- Everything in the user's home runs as the user: `<scratch>/as 'command
  string'` (it `cd`s into the project and imports the user's desktop session
  environment when one runs). **git included from the first command**: git
  refuses a repository owned by someone else when run as root, and that
  refusal must not be "fixed" with `safe.directory`.
- `chown <owner>:<owner>` after every Write or Edit under the user's home and
  after any output redirected there from root's shell (an Edit as root makes
  an existing file root-owned too).
- `bash <chain-dir>/sweep.sh` lists root-owned files under the home newer
  than the start marker; it must print nothing of yours at the end. Name what
  is not yours (another lane, the user's own jobs) instead of touching it. It
  walks the whole home (minutes on a big one): run it in the background, and
  again after your last writes (`sed -i` and editors replace a file as root).
- An apostrophe inside an `as '…'` string ends its quoting, and a
  here-document ends at its delimiter wherever it stands: put such text in a
  script file and run that. The user cannot read root's scratchpad: what the
  user or an `as` command must read goes under the project's evidence folder
  or a world-readable tmp folder owned by the user.
- A container that wrote files as another uid of its own leaves high uids:
  `<scratch>/as 'podman unshare chown -R 0:0 FOLDER'` gives them to the user.

## Lanes and shared resources (optional)

A second lane can run beside the first (e.g. one lane codes and packages,
the other tests and fixes in VMs). Give each lane its own units, prompts and
handoff series in the same chain folder (`lane2.md` holds its rules and the
user's words for it); both launch through the same `launch.sh` (the count is
taken under a lock). Integration is explicit: the lane that owns `main`
cherry-picks the other lane's ready commits at the start of its units (no
`-x`), runs the focused tests the other lane's handoff names, and on a
conflict aborts and writes a note asking for a rebase.

Anything both lanes need exclusively gets a lock:
- **Hardware / VM / exclusive service**: `bash <chain-dir>/lock.sh RESOURCE
  show | take "HOLDER UNIT" | release "HOLDER UNIT"`. `take` succeeds only
  from the free state; optional `locks/RESOURCE.check` must pass for take and
  release (e.g. "the GPU is back on the host driver"). Waiting: a background
  loop (`until … take …; do sleep 10; done` under `timeout`), re-armed; do
  what needs no resource meanwhile; never take a resource from a holder, the
  user's own jobs included.
- **The test suite / mutation runs**: `flock -w WAIT <chain-dir>/suite.lock
  timeout WORK cmd` - the cap goes *inside* the lock, or the queue time eats
  it.

## The human

The user is asked only for what the plan says needs them (a sign-in, a
physical action, a publish decision). Everything else is decided by the
session: take what the plan recommends, or with none the most conservative
choice that keeps their data and setup as they are, and record it in the
handoff under "Decided for the user".

- **No question dialog in a chained session**: it blocks the chain until they
  come back. Say it in your window (Remote Control shows it), send one
  desktop notice (`notify-send` through `as`) and one PushNotification when
  the tool exists, then poll for the result from a capped background loop
  (e.g. 30 min). No answer: record the rows as "not seen: needs <user>",
  mark the board row, finish what needs nothing from them, and let the next
  session that can ask again.
- They may act in windows a run opens; drivers follow the window, check focus
  before every injected key, and treat a step they did as done (recorded).
- Never push, tag, publish, comment upstream, or destroy state worth keeping
  (VMs shut down cleanly, never destroyed) before they say so; system changes
  only as CHAIN.md lists them.

## Files

- `scripts/init-chain.sh` - scaffolds the chain folder (see above).
- `scripts/launch.sh`, `handoff-number.sh`, `lock.sh`, `sweep.sh` - copied
  into the chain folder by init; they read `chain.conf` beside them.
- `scripts/as-wrapper.sh` - the template init fills for root mode.
- `scripts/history-check.py` - what is never published (trailers, AI names, session codes and words, dates, comment slop,
  markdown and chain paths) over commits, their diffs and the tree; copied into the chain folder by init.
- `references/chain-md-template.md` - CHAIN.md skeleton.
- `references/prompt-template.md` - the next-session prompt skeleton.
- `references/handoff-template.md` - the handoff skeleton.
- `references/traps.md` - operational lessons; read before the first command.
