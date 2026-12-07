# The next-session prompt

A prompt is the next session's whole world besides the chain folder: complete and standalone, no "as discussed". Write it in the
shape of the one you were started with. Skeleton (replace the angle brackets; keep the order):

```
You are a session in a chain of agents that <goal of the chain>. First read <chain-dir>/CHAIN.md completely (the user's
instruction, the loop, the models, the lanes and shared locks, root hygiene, the repository rules, what the user is asked for,
the system changes the chain may make and what nobody does). <One line on other lanes running beside you and the shared locks;
"look at `tail <chain-dir>/log.md` now and again while you work".>
Then read <the plan>, <chain-dir>/board.md (its Notes too) and these handoffs: <newest of your lane, with one line on what each
gives this unit: the commands, the facts, the tools>. Read the memory indexes <paths> (<the entries that matter here>).

Take unit **<UNIT>** only: <what, where, from which state, with which files/commit, the rows or deliverables, model>. You edit
<what you may edit / "no tracked file">; a defect gets a reproducer under <chain-dir>/defects/<UNIT>-<short>.txt and a line on the
board. Tools under <chain-dir>/tools/ named <unit>-* are yours to write; <earlier units' tools> are there to run or copy.

0. <The start-of-unit integration step, if lanes: pick the other lane's ready commits, focused tests, build if picked; what to do
   when a row is still running.>
1. Disambiguate first: write the unit as one table into <chain-dir>/logs/<UNIT>-log.txt (the step, what is run, what shows PASS),
   deciding every open choice (<name the open choices you know of>), before the first change, and set your board row to `running`.
2. <The resource: which lock, as which holder, how to wait, what to do meanwhile; the environment specifics that cost earlier
   units time.>
3. ... <the work, step by step, each with its pass line; "a row that cannot run is 'not seen' with the reason, never PASS".>
N. **The user.** <Only what they are asked for, how (window, one notice, poll capped), and what happens without an answer.>
N+1. **Every FAIL** gets a defect file and a board row for the unit kind that fixes it (<before which unit, if it blocks the next
   rows>, else a line under <the next fix unit>). A FAIL of your own tooling is not a row's FAIL: say which it was.
N+2. **At the end:** <cleanup, resource release, the end checks of CHAIN.md each with its output in the log>.
N+3. <What nobody does: push, tag, publish, destroy, touch the user's own setup.> Every commit: `history-check.py --worktree`
   first (no trailer, no AI or tool name, no session code, handoff number, chain word or date, no comment slop, no session or
   stray markdown: CHAIN.md's standing rule); every push: the check over everything it publishes, and no push on a finding.

<The traps that apply, as short sentences (from references/traps.md and the last handoff's FAILs): run as the owner through `as`
when root, chown after writes, no `pgrep -f` kills, caps inside locks, no output into `head`, no editing a running script, no
foreground waits over two minutes.>

When the unit is done (or honestly not done): reserve your handoff with `bash <chain-dir>/handoff-number.sh <UNIT>` and write it
(<what it must hold>, the "Disambiguate, then hand off" paragraph verbatim, and under "What is left" what is still open); update your
board row; write <chain-dir>/prompt-<NEXT>.md in this prompt's shape for unit **<NEXT>** (<model>: <one line of what it is>);
append your line to <chain-dir>/log.md; chown what you wrote; then launch: `bash <chain-dir>/launch.sh <NEXT>
<chain-dir>/prompt-<NEXT>.md <model>` and read its output ("started: ..." means it is working: end your turn). If <UNIT> is not
finished, the next unit is <UNIT>b with the rest listed; if it failed twice in a row by the log, write <chain-dir>/STOP instead.
```

What makes a prompt good, learned the hard way:
- Name the exact files, commits, hashes and paths the unit starts from; the next session cannot ask what "the files" meant.
- Put the facts that cost the last unit time into the prompt itself (the trap, the workaround, the timing), not only the handoff.
- Say what to do when the resource is held, when the user does not answer, when a precondition is not ready yet.
- Keep the user's verbatim words in CHAIN.md, not paraphrased in prompts.
