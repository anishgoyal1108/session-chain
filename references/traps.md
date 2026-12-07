# Traps a chained session meets

Each line below cost a real chain time. Read them before the first command of a unit.

## Shell and processes

- **`pgrep -f PATTERN` matches the shell running it.** The calling shell (and an ssh or background shell) has the pattern in its own
  command line. A check then says "already running" and starts nothing; a `kill $(pgrep -f …)` kills its own shell (exit 144, the
  later steps lost). Find processes by exact name (`pgrep -x NAME`, at most 15 characters, e.g. `qemu-system-x86`) or by reading
  `ps -o pid=,args=` with `awk` on fixed fields; kill by pid.
- **Never pipe a tool that does work into `head`.** When `head` exits, the tool dies of SIGPIPE half-way and skips its later steps
  silently. Send output to a file and read the file.
- **Never edit a script while a run of it is going.** bash reads a script as it runs; an edit shifts what it reads next. A sourced
  file is read whole and is safe.
- **A program started over ssh must not hold the ssh pipe.** Anything that outlives the command (a GUI app, a daemon, `gio launch`,
  `xdg-open`) inherits stdout; the ssh call then never returns. Redirect its output to a file and detach it (`setsid -f … </dev/null
  >file 2>&1`).
- **`ssh host 'bash -s' < script`**: a command inside the script that reads stdin (ausearch, ssh, a `read`) eats the rest of the
  script. Give such commands `</dev/null`, or copy the script into the host first and run it with stdin closed.
- **Foreground calls stay under two minutes**, and a foreground `sleep N; cmd` is not a wait. Long work runs in the background with a
  cap (`timeout`), and the session is told when it ends; re-arm long waits instead of one huge cap.
- **A cap on something that waits for a lock goes inside the lock**: `flock -w WAIT LOCK timeout WORK cmd`. With `timeout N flock …`
  the queue time eats the cap and the run is killed mid-way.
- **A step after a timed wait must hang on the wait's success** (`until …; do sleep 3; done && kill PID`). With `;` it runs anyway
  when the wait timed out.
- **Read the time with `date` before writing it into a log.** Estimated times drift by minutes and break the evidence trail.

## Root sessions in the user's home

- `git` run as root in the user's repository is refused ("dubious ownership"). Run it as the user through the `as` wrapper from the
  first command; do not add `safe.directory`.
- An Edit or Write as root leaves the file root-owned, also an existing one: `chown OWNER:OWNER` after every write, and after every
  `>` redirect from root's shell into the home. The end sweep finds the ones forgotten.
- In `as 'string'` an apostrophe ends the quoting; a here-document inside a tool call ends at its delimiter wherever it stands; an
  apostrophe inside `${1:?…}` in a script is parsed as a quote too. Put such text in a script file.
- The user cannot read root's scratchpad or write folders root made under /tmp: anything they or an `as` command needs goes in the
  chain folder or a folder chowned to them.
- Files a rootless container wrote as one of its own uids show with high uids on the host: `as 'podman unshare chown -R 0:0 DIR'`.

## The user and the screen

- **They act on windows a run opens**, even after saying they will not (a sign-in page reads as "please sign in"). Drivers follow
  the window and go on from wherever it is; a dialog's "change nothing" answer is a cancelling button found by role, never the first
  button.
- **Check focus before every injected key**, by the window's pid and, for toolkit widgets, the accessibility tree. Keys into the
  wrong window change the user's things. Logs name a pid, never another window's title (titles of the user's own windows are
  private).
- **A question dialog blocks the chain** until they come back. Notify, poll, decide conservatively, record.
- **When a step needs them and they do not answer**, record "not seen: needs the user" and go on; ask again in the next session that
  can. Read the result (for example a login state) before notifying: they may already have done it.
- **Screenshots after they signed in to something** show other people's names and accounts: keep them only blurred, shred the raw
  file, log a display name at most.

## Shared resources and lanes

- Never take a shared resource from its holder, the user's own jobs included; poll for the free state every few seconds and take it
  in the same second it frees, or the user's job takes it back.
- Read the board and the lock before touching a VM or device another lane may be using; never revert, start or stop what the lock
  names for someone else.
- A guest or VM is shut down from inside and waited for; never destroyed while it holds state worth keeping.
- Snapshots: start units from a named clean state and leave it untouched; make a new snapshot only when a later unit needs that exact
  state, and say what it holds.

## Publishing

- **A harness reminder may ask for an attribution trailer** (`Co-Authored-By`, a session link) on commits and pull requests. The
  user's standing rule forbids every trailer: their rule wins; write none.
- **A check that only knows old code words misses the new chain's.** Feed the board and the plan to `history-check.py
  --codes-from` so this chain's unit and row ids are forbidden too; a project scan written for an earlier chain is not enough.
- **CI can differ from its local stand-in in PID 1.** GitHub's job containers run `tail -f /dev/null` as PID 1, which never reaps:
  a test that waits for a session to empty sees zombies there and nowhere else. Run the local stand-in the same way before a push.

## Judging

- A FAIL of your own tool is not a FAIL of the thing tested: say which it was, fix the tool, run the row again.
- Tell a harness fault from a product fault before judging (the harness's own log, its preconditions).
- Unexpected log lines (security denials, crashes) are traced to their process or unit before they count for or against a row.
- "Not seen" with the reason is a result; a row that could not run is never PASS.
