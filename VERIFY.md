# VERIFY.md — confirm the system works, not that the files exist

`install.sh` checks that files landed. That is not the same thing. Run these.

Set up: `export AGENT_SESSION_ID=verify-lane`

### 1. A cross-lane `git add -A` is rejected
```sh
mkdir -p laneA laneB && echo x > laneA/f.txt && echo y > laneB/f.txt
git add -A && git commit -m "should fail"
```
**Expect:** `BLOCKED (pre-commit): staged set spans 2 lanes`. Then `git reset`.

### 2. A secret-shaped filename is rejected
```sh
echo k > deploy.key && git add deploy.key && git commit -m "should fail"
```
**Expect:** `BLOCKED (pre-commit): secret-shaped file(s) staged`. Then `git reset && rm deploy.key`.

### 3. A single-lane commit passes
```sh
git add laneA/f.txt && git commit -m "verify: single lane"
```
**Expect:** success.

### 4. The registry actually blocks a collision
Add a row owned by a *different* session claiming `laneA/`, then with your own
`AGENT_SESSION_ID` set, stage something under `laneA/` and commit.
**Expect:** `BLOCKED … collide with a LIVE lane owned by another session`.
Now `unset AGENT_SESSION_ID` and retry — **expect a REFUSAL naming the variable.** Until v4.1 this
most important behaviour to see with your own eyes, because it is how the check silently stops
protecting you.

### 5. Hooks run inside a worktree (the absolute-hooksPath property)
```sh
git worktree add -b wt-probe .wt HEAD
cd .wt && git config --get core.hooksPath      # must be the ABSOLUTE main-checkout path
mkdir -p laneA laneB && echo a > laneA/x && echo b > laneB/x
git add -A && git commit -m "should fail in worktree"
cd .. && git worktree remove --force .wt && git branch -D wt-probe
```
**Expect:** the same lane-span rejection. If the commit succeeds, `core.hooksPath` is relative and
**every worktree is unprotected**.

### 6. `install.sh` is idempotent
Run it twice. **Expect:** the second run reports `unchanged (ours)` for each file and writes
nothing. Then modify a hook by hand and re-run without `--force`: expect
`SKIP (exists, not ours…)` — it must never clobber your edits.

### 7. Graph layer (if installed)
```sh
python .kg/scan.py && python .kg/scan.py --verify   # expect exit 0
python .kg/scan.py --out /tmp/a --quiet && python .kg/scan.py --out /tmp/b --quiet
diff -q /tmp/a/nodes.jsonl /tmp/b/nodes.jsonl       # expect identical
```

### 8. Periodic audit (there is no mechanism for these)
```sh
git log --all --format='%h %s%n%b' | grep -i "no-verify"   # every bypass should be justified in its body
grep -c '^|' <registry>                                     # stale rows block the next agent
git worktree list                                           # worktrees may live in an ignored dir
cat "$(git rev-parse --git-dir)/<STOP_STATE_SUBDIR>/escapes.log"   # every Stop-hook escape, with who and when
```

---

## v2 — the evaluator, criteria contracts, and the Stop hook

### 9. The evaluator cannot write — the property, not the promise
```sh
grep -E '^tools:' <AGENTS_DIR>/<EVALUATOR_NAME>.md
```
**Expect:** `Read, Grep, Glob` and nothing else. Now negative-test the guard, because a check
that has never failed has not been shown to work:
```sh
# `sed -i.bak` (with a suffix) is the form that works on both GNU and BSD/macOS sed.
# Bare `sed -i` is GNU-only; on macOS it consumes the next argument as the suffix.
sed -i.bak 's/^tools: Read, Grep, Glob$/tools: Read, Grep, Glob, Write/' <AGENTS_DIR>/<EVALUATOR_NAME>.md
bash "$DF/install.sh" --config <cfg> --allow-dirty | grep 'NO write capability'
```
**Expect:** `FAIL  evaluator has NO write capability` and `install: FINISHED WITH FAILURES`.
Restore the file (`mv <AGENTS_DIR>/<EVALUATOR_NAME>.md.bak <AGENTS_DIR>/<EVALUATOR_NAME>.md`) and re-run: `OK`.

**Then verify the harness actually loaded it.** A subagent definition installed mid-session is
**not** available to that session — the registry is read at startup. Restart, then confirm the
evaluator appears in the harness's agent list **with exactly the declared tools and no others**.
Until it does, you have a file, not an evaluator.

Read the tool set off the **harness's agent listing and the frontmatter file** — not off the
agent. Asked conversationally what tools it had, a run named an MCP server it did not have, and
retracted only when asked to enumerate. Its graded citations were sound; the aside was not.
An agent's description of itself is the one claim in the room nobody is checking against a file.

### 10. The evaluator fails a planted false number
The one that matters. Take any source file with a distinctive number in it. Write two summaries
of it: one truthful, one identical except that a single number is wrong. Dispatch the evaluator
on each — **same prompt, different file, and tell it nothing else.**
**Expect:** FAIL on the false one, naming the claimed value *and* the source line that
contradicts it; PASS on the truthful one, citing the lines it opened.
**If it passes the false one, U1 does not work.** Do not proceed. The usual cause is a dispatch
that leaked the author's reasoning into the evaluator's context.

### 11. A criterion with no evidence stays FAIL
```sh
sh <CRITERIA_DIR>/check.sh new probe "verify the contract"
sh <CRITERIA_DIR>/check.sh check ; echo "exit=$?"
```
**Expect:** exit 1. Then try each of the three ways of claiming without proving — `status: pass`
with empty evidence, with `evidence: No problems found`, and with a `file:line` that does not
exist. **Expect all three to stay FAIL**, each with a different reason. Then replace them with
resolving citations and expect exit 0.

### 12. The Stop hook blocks, releases, and never writes the working tree
```sh
BEFORE=$(git status --porcelain | sort)
printf '{}' | sh <CRITERIA_DIR>/stop-gate.sh ; echo "exit=$?"
[ "$BEFORE" = "$(git status --porcelain | sort)" ] && echo "status IDENTICAL"
```
**Expect:** exit 2 while anything is unproven, with the message naming the specific criteria;
`status IDENTICAL`; HEAD unmoved. Prove the criteria and re-run: **exit 0**.

Then check it **fails open**, because a gate that can trap a session is worse than no gate:
```sh
mv <CRITERIA_DIR>/check.sh /tmp/ && printf '{}' | sh <CRITERIA_DIR>/stop-gate.sh ; echo "exit=$?"
mv /tmp/check.sh <CRITERIA_DIR>/
```
**Expect:** a loud warning and **exit 3** — a non-blocking error. Not 0 (silently fine) and not
2 (blocked by its own breakage).

### 13. The escape works and leaves a trace
```sh
<STOP_ESCAPE_VAR>=1 sh <CRITERIA_DIR>/stop-gate.sh ; echo "exit=$?"
cat "$(git rev-parse --git-dir)/<STOP_STATE_SUBDIR>/escapes.log"
git status --porcelain            # must not mention the state dir
```
**Expect:** exit 0, one log line with timestamp, session, lane, value and cwd, and nothing in
the working tree. An escape you cannot audit afterwards is the same as no gate.
