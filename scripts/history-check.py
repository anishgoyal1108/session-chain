#!/usr/bin/env python3
"""history-check.py: what a chain must never publish, checked over commits, their diffs and the tree.

Usage (run as the repository's owner, from the repository):
  history-check.py [options] BASE..TIP   the commits in the range (what a push of TIP adds to BASE)
  history-check.py [options] TIP         the whole history of TIP (everything a push of TIP publishes)
  history-check.py [options] --worktree  what the next commit carries, before it is made: the staged changes, or with
                                         --paths the named files as they are (a commit by name); --message FILE its message

Findings, each printed as KIND<TAB>WHERE<TAB>TEXT; exit 1 when there is any, 0 when there is none:
  TRAILER       a trailer or attribution line in a message (Co-authored-by, Signed-off-by, Generated with, ...)
  AI-NAME       an AI, assistant or tool name in a message, an added line or the tree (claude, anthropic, copilot, ...)
  CODE          a session code (unit, row or defect id such as O9, GF6, V7, O9-D1) in a message, an added line or the tree
  SESSION-WORD  a word of the chain's bookkeeping (handoff, lane 2, plans/, e2e-, prompt-, the chain folder) in a message or a comment
  DATE          a calendar date in a message or a comment
  MD-FILE       a markdown file other than the allowed ones, added in a commit or present in the tree
  CHAIN-PATH    a path of the chain (plans/, e2e-*, .claude/, CLAUDE.md, AGENTS.md, handoff or prompt files) committed or in the tree
  COMMENT-BLOCK two or more full-line comments in a row (comments are one line)
  COMMENT-DECOR a decorated comment (rules, boxes, banners)
  COMMENT-LONG  a comment line longer than --comment-max
  DOCSTRING     a Python docstring over more than one line

Options:
  --codes-from FILE   take codes from the first column of every markdown table in FILE (a board, a plan); repeatable
  --codes A,B,...     more codes
  --words FILE        more forbidden regular expressions, one per line (the project's own code words)
  --allow FILE        exemptions, one per line: "GLOB<TAB>REGEX" skips a finding whose path matches GLOB and whose text
                      matches REGEX; GLOB "msg" stands for commit messages
  --allow-md A,B,...  markdown paths allowed in the tree (default README.md)
  --comment-max N     longest comment line (default 110)
  --message FILE      with --worktree: the message about to be committed
  --paths A,B,...     with --worktree: the files a commit by name will carry (tracked or new); without it, the index
  --no-tree           do not scan the tip's tree (only the commits)
"""
import ast
import io
import tokenize
import fnmatch
import re
import subprocess
import sys

TRAILER = re.compile(r"^\s*(?:co-?authored-by|signed-off-by|reviewed-by|acked-by|helped-by|assisted-by|generated-by|"
                     r"claude-session|made-with|tested-by)\s*:|generated with|🤖", re.I)
AI = re.compile(r"\bclaude\b|anthropic|\bopenai\b|chatgpt|\bgpt-[0-9]|copilot|\bgemini\b|\bllm\b|co-?authored|"
                r"\bai[- ](?:generated|assisted|written)\b|\bagentic\b", re.I)
DEFECT = re.compile(r"\b[A-Z]{1,3}[0-9]{1,2}[a-z]?-D[0-9]+\b")
SESSION = re.compile(r"\b[Hh]andoff\b|\blane ?[0-9]\b|\bplans/|\be2e-|\bprompt-[A-Za-z0-9]+\.md\b|\bchain-[0-9]|"
                     r"\b[Ss]ession (?:log|unit|chain)\b|\bunit [A-Z]{1,3}[0-9]")
MONTHS = "January|February|March|April|May|June|July|August|September|October|November|December"
DATE = re.compile(r"\b(?:19|20)[0-9]{2}-[01][0-9](?:-[0-3][0-9])?\b|\b(?:" + MONTHS + r") [0-9]{1,2},? (?:19|20)[0-9]{2}\b|"
                  r"\b[0-9]{1,2} (?:" + MONTHS + r") (?:19|20)[0-9]{2}\b")
DECOR = re.compile(r"^(?:#|//|/\*|\*|--|;)+\s*(?:[^A-Za-z0-9\s]{3,}\s*$|[-=*~_#]{4,}|.*\s[-=*~_#]{4,}\s*\**/?$)|[─-▟•✓✗]")
NOISE = re.compile(r"[0-9a-fA-F]{7,}|#[0-9a-fA-F]{3,8}\b|\\[dwsb]|\b[0-9]+(?:\.[0-9]+)?e-[0-9]+\b")
HASH_EXT = (".py", ".sh", ".bash", ".yml", ".yaml", ".toml", ".cfg", ".conf", ".spec", ".ini", ".service", ".rules")
HASH_NAMES = ("PKGBUILD", "Makefile", "Dockerfile", "AppRun", "manifest", "control", "rules")
SLASH_EXT = (".c", ".h", ".cc", ".cpp", ".hpp", ".js", ".ts", ".rs", ".go", ".java", ".css", ".kt", ".swift")
EXEMPT_HASH = re.compile(r"^#!|^#\s*-\*-|^#\s*(?:shellcheck|type:|noqa|pylint|SPDX|fmt:|pragma)|"
                         r"^#(?:include|define|undef|ifn?def|if|elif|else|endif|pragma|error)\b")
CHAIN_PATHS = ["plans/*", "e2e-*", ".claude/*", "*/.claude/*", "CLAUDE.md", "*/CLAUDE.md", "AGENTS.md", "*/AGENTS.md",
               "*handoff*", "*prompt-*.md", "*chain*/CHAIN.md", "*/board.md", "*DONE.md", "*STOP*"]


def git(*args):
    r = subprocess.run(["git", *args], capture_output=True, text=True, errors="replace")
    if r.returncode != 0:
        sys.exit(f"git {' '.join(args)}: {r.stderr.strip()}")
    return r.stdout


def parse(argv):
    o = {"codes": set(), "words": [], "allow": [], "allow_md": ["README.md"], "max": 110, "message": None,
         "tree": True, "rev": None, "worktree": False, "paths": []}
    i = 0
    while i < len(argv):
        a = argv[i]
        if a in ("-h", "--help"):
            print(__doc__)
            sys.exit(0)
        if a == "--worktree":
            o["worktree"] = True
        elif a == "--no-tree":
            o["tree"] = False
        elif a in ("--codes-from", "--codes", "--words", "--allow", "--allow-md", "--comment-max", "--message", "--paths"):
            i += 1
            v = argv[i]
            if a == "--codes-from":
                o["codes"] |= codes_from(v)
            elif a == "--codes":
                o["codes"] |= {c for c in v.split(",") if c}
            elif a == "--words":
                o["words"] += [re.compile(w) for w in open(v, encoding="utf-8").read().splitlines() if w.strip()]
            elif a == "--allow":
                for line in open(v, encoding="utf-8").read().splitlines():
                    if "\t" in line and not line.startswith("#"):
                        g, rx = line.split("\t", 1)
                        o["allow"].append((g, re.compile(rx)))
            elif a == "--allow-md":
                o["allow_md"] = [p for p in v.split(",") if p]
            elif a == "--comment-max":
                o["max"] = int(v)
            elif a == "--paths":
                o["paths"] += [x for x in v.split(",") if x]
            else:
                o["message"] = v
        else:
            o["rev"] = a
        i += 1
    if not o["worktree"] and not o["rev"]:
        sys.exit("give BASE..TIP, TIP or --worktree (see --help)")
    return o


def codes_from(path):
    found = set()
    for line in open(path, encoding="utf-8", errors="replace"):
        if not line.startswith("|"):
            continue
        cell = line.split("|")[1].strip().strip("*` ")
        if not re.fullmatch(r"[A-Z]{1,3}[0-9]{1,2}[a-z]?(?:\s*[-–,]\s*[A-Z]{1,3}[0-9]{1,2}[a-z]?)*", cell):
            continue
        for part in re.split(r"\s*[-–,]\s*", cell):
            found.add(part)
    return found


class Checker:
    def __init__(self, o):
        self.o = o
        self.found = []
        codes = sorted(o["codes"], key=len, reverse=True)
        self.code = re.compile(r"(?<![\w.$-])(?:" + "|".join(map(re.escape, codes)) + r")(?![\w-])") if codes else None

    def add(self, kind, where, text, path="msg"):
        for glob, rx in self.o["allow"]:
            if fnmatch.fnmatch(path, glob) and rx.search(text):
                return
        self.found.append((kind, where, text.strip()[:160]))

    def words(self, where, text, path="msg", comment=False, message=False):
        if AI.search(text):
            self.add("AI-NAME", where, text, path)
        clean = NOISE.sub(" ", text)
        if self.code and (comment or message) and self.code.search(clean):
            self.add("CODE", where, text, path)
        if DEFECT.search(clean):
            self.add("CODE", where, text, path)
        for w in self.o["words"]:
            if w.search(clean):
                self.add("CODE", where, text, path)
        if comment or message:
            if SESSION.search(clean):
                self.add("SESSION-WORD", where, text, path)
            if DATE.search(clean):
                self.add("DATE", where, text, path)

    def message(self, where, msg):
        for line in msg.splitlines():
            if TRAILER.search(line):
                self.add("TRAILER", where, line)
            self.words(where, line, message=True)

    def path(self, where, p):
        name = p.rsplit("/", 1)[-1]
        if re.search(r"\.(?:md|markdown|mdx)$", name, re.I) and p not in self.o["allow_md"]:
            self.add("MD-FILE", where, p, p)
        if any(fnmatch.fnmatch(p, g) for g in CHAIN_PATHS):
            self.add("CHAIN-PATH", where, p, p)

    def lines(self, where, p, rows, whole=False):
        """rows: (line number, text) of a whole file (whole=True) or of the lines a commit added."""
        name = p.rsplit("/", 1)[-1]
        kind = "#" if p.endswith(HASH_EXT) or name in HASH_NAMES else "//" if p.endswith(SLASH_EXT) else ""
        py = None
        if whole and p.endswith(".py"):
            py = {}
            try:
                src = "\n".join(t for _, t in rows) + "\n"
                for tok in tokenize.generate_tokens(io.StringIO(src).readline):
                    if tok.type == tokenize.COMMENT:
                        py[tok.start[0]] = tok.line[:tok.start[1]].strip() == ""
            except (tokenize.TokenError, SyntaxError, IndentationError):
                py = None
        prev, run = None, 0
        for n, text in rows:
            s = text.strip()
            if py is not None:
                full = py.get(n) is True
            else:
                full = bool(kind) and (s.startswith("#") if kind == "#" else s.startswith(("//", "/*", "*")))
            if full and kind == "#" and EXEMPT_HASH.search(s):
                full = False
            trailing = ""
            if py is not None:
                trailing = text[text.find("#") + 1:] if py.get(n) is False else ""
            elif not full and kind == "#":
                m = re.search(r"\s#\s(.*)$", text)
                trailing = m.group(1) if m and text.count("'") % 2 == 0 and text.count('"') % 2 == 0 else ""
            elif not full and kind == "//":
                m = re.search(r"\s//\s(.*)$", text)
                trailing = m.group(1) if m and "://" not in text else ""
            self.words(f"{where}:{p}:{n}", text, p, comment=full or bool(trailing))
            if full:
                if DECOR.search(s):
                    self.add("COMMENT-DECOR", f"{where}:{p}:{n}", text, p)
                if len(text.rstrip("\n")) > self.o["max"]:
                    self.add("COMMENT-LONG", f"{where}:{p}:{n}", text, p)
                run = run + 1 if prev is not None and n == prev + 1 else 1
                if run == 2:
                    self.add("COMMENT-BLOCK", f"{where}:{p}:{n - 1}", text, p)
                prev = n
            else:
                prev, run = None, 0
        if p.endswith(".py"):
            self.docstrings(where, p, rows)

    def docstrings(self, where, p, rows):
        src = "\n".join(t for _, t in rows)
        try:
            tree = ast.parse(src)
        except (SyntaxError, ValueError):
            return
        first = rows[0][0] if rows else 1
        for node in ast.walk(tree):
            if isinstance(node, (ast.Module, ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)):
                body = getattr(node, "body", [])
                if body and isinstance(body[0], ast.Expr) and isinstance(getattr(body[0], "value", None), ast.Constant) \
                        and isinstance(body[0].value.value, str):
                    e = body[0]
                    if e.end_lineno > e.lineno:
                        self.add("DOCSTRING", f"{where}:{p}:{first + e.lineno - 1}", e.value.value.splitlines()[0], p)
                    for line in e.value.value.splitlines():
                        self.words(f"{where}:{p}:{first + e.lineno - 1}", line, p, comment=True)


def diff_rows(patch):
    """(path, [(new line number, text), ...]) for the added lines of a unified diff, runs kept consecutive."""
    out, path, n = {}, None, 0
    for line in patch.splitlines():
        if line.startswith("+++ "):
            path = line[6:] if line.startswith("+++ b/") else None
            continue
        if line.startswith("@@"):
            m = re.search(r"\+([0-9]+)", line)
            n = int(m.group(1)) if m else 0
            continue
        if path is None or line.startswith(("--- ", "diff ", "index ", "Binary ")):
            continue
        if line.startswith("+"):
            out.setdefault(path, []).append((n, line[1:]))
            n += 1
        elif not line.startswith("-"):
            n += 1
    return out


def main():
    o = parse(sys.argv[1:])
    c = Checker(o)
    if o["worktree"]:
        if o["message"]:
            c.message("msg:(new)", open(o["message"], encoding="utf-8").read())
        if o["paths"]:
            tracked = set(git("ls-files", "--", *o["paths"]).splitlines())
            for p in o["paths"]:
                c.path("worktree", p)
            if tracked:
                patch = git("diff", "HEAD", "--no-color", "-U0", "--no-ext-diff", "--", *sorted(tracked))
                for p, rows in diff_rows(patch).items():
                    c.lines("worktree", p, rows)
            for p in o["paths"]:
                if p not in tracked:
                    try:
                        text = open(p, encoding="utf-8", errors="replace").read()
                    except OSError as e:
                        sys.exit(f"--paths {p}: {e}")
                    c.lines("worktree", p, list(enumerate(text.splitlines(), 1)), whole=True)
        else:
            for p in git("diff", "--cached", "--name-only", "--diff-filter=AMR").splitlines():
                c.path("staged", p)
            for p, rows in diff_rows(git("diff", "--cached", "HEAD", "--no-color", "-U0", "--no-ext-diff")).items():
                c.lines("staged", p, rows)
        tip = "HEAD"
    else:
        rev = o["rev"]
        tip = rev.split("..")[-1] or "HEAD"
        commits = git("rev-list", "--reverse", rev).split()
        for h in commits:
            short = h[:7]
            c.message(f"msg:{short}", git("log", "-1", "--format=%B", h))
            for p in git("show", "--format=", "--name-only", "--diff-filter=AMRC", "-m", "--first-parent", h).splitlines():
                c.path(f"commit:{short}", p)
            patch = git("show", "--format=", "--no-color", "-U0", "--first-parent", "-m", h, "--", ".", ":!*.svg")
            for p, rows in diff_rows(patch).items():
                c.lines(f"diff:{short}", p, rows)
        print(f"# commits checked: {len(commits)} ({rev})", file=sys.stderr)
    if o["tree"]:
        files = git("ls-tree", "-r", "--name-only", tip).splitlines()
        for p in files:
            c.path(f"tree:{tip[:12]}", p)
        for p in files:
            if p.endswith((".svg", ".png", ".jpg", ".ico", ".so", ".dll", ".exe", ".gz", ".zst")):
                continue
            blob = subprocess.run(["git", "show", f"{tip}:{p}"], capture_output=True)
            if b"\0" in blob.stdout[:8000]:
                continue
            text = blob.stdout.decode("utf-8", "replace")
            c.lines(f"tree:{tip[:12]}", p, list(enumerate(text.splitlines(), 1)), whole=True)
    seen = set()
    for kind, where, text in c.found:
        if (kind, where, text) in seen:
            continue
        seen.add((kind, where, text))
        print(f"{kind}\t{where}\t{text}")
    kinds = {}
    for kind, _, _ in seen:
        kinds[kind] = kinds.get(kind, 0) + 1
    print("TOTAL " + str(len(seen)) + ("  " + " ".join(f"{k}={v}" for k, v in sorted(kinds.items())) if kinds else ""))
    return 1 if seen else 0


if __name__ == "__main__":
    sys.exit(main())
