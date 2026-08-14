# ARCHITECTURE — how the pieces fit, and which failure each one exists to prevent

Every mechanism here was added after something went wrong. **A rule with its incident attached
survives contact with a new user; a rule without one gets deleted the first time it is
inconvenient.** So each section names the failure first.

---

## The problem this system solves

Multiple AI agents work on one git checkout, in parallel, unattended, with permission prompts
disabled. That combination removes every human checkpoint that normally catches a mistake before
it reaches history. The system replaces those checkpoints with mechanical ones.

Five layers, in order of how much you should trust them:

| layer | enforced by | trust |
|---|---|---|
| **Hooks** | `.githooks/pre-commit`, `prepare-commit-msg` | mechanical — actually blocks, at commit time |
| **Criteria contracts** | `<CRITERIA_DIR>/check.sh` | mechanical — exit 1 while anything is unproven (§9) |
| **The Stop hook** | `<CRITERIA_DIR>/stop-gate.sh` | mechanical but **overridable** — the harness stops honouring it after a run of consecutive blocks (§10) |
| **Registry** | `ACTIVE_AGENTS.md`, parsed by the hook | mechanical *if* `AGENT_SESSION_ID` is exported; advisory otherwise |
| **Doctrine** | the playbook | advisory — a text file cannot stop anything |

Sitting across all of them, and not a layer of its own: **the evaluator** (§8), a read-only
subagent that supplies the judgements the other layers cannot compute.

The design principle throughout: **prefer a mechanism that fails loudly to a rule that asks
nicely.** Where a rule cannot be mechanised, the docs say so explicitly rather than implying
protection that does not exist. The full set of principles, separated from the mechanics that
will outdate, is in `PRINCIPLES.md`.

---

## 1. Lanes — "one commit touches one top-level directory"

**The incident.** An agent ran `git add -A`. A concurrent data pass was writing output at that
moment. The commit swept up another agent's in-progress work, mixing two unrelated changes into
one commit that could not be reverted independently.

**The mechanism.** A *lane* is the first path component of a staged file (repo-root files share
the synthetic lane `<root>`). The hook derives the lane set from the staged paths and refuses any
commit spanning more than one:

```sh
LANES=$(printf '%s\n' "$STAGED" | awk -F/ 'NF>1{print $1; next} NF==1&&length($0)>0{print "<root>"}' | sort -u)
[ "$LANE_COUNT" -gt 1 ] && fail "staged set spans $LANE_COUNT lanes"
```

**Why it works as a proxy.** `git add -A` in a repo where anything else is dirty almost always
produces a multi-lane set, so the rule catches the dangerous habit without needing to understand
intent. The error message names the cause directly: *"(this is what `git add -A` produces — stage
explicit paths)"*.

**What it does not do.** It does not stop you *writing* into another agent's lane, only
committing across lanes. Two agents in the same lane are invisible to it. That is what the
registry is for.

## 2. The registry — a markdown table as a mutex

**The failure.** Two agents editing the same area produce semantically conflicting edits that git
merges cleanly and no test catches. Prose is the worst case: two agents can rewrite the same
paragraph on different lines and git will keep both.

**The mechanism.** `ACTIVE_AGENTS.md` holds a table of live lanes: `session_id`, `started_utc`,
`owns_path_prefixes`, `task`. The hook parses it with awk on every commit and refuses a commit
whose staged paths overlap a live row owned by a *different* session. Overlap is a two-way prefix
test — `index($0,p)==1 || index(p,$0)==1` — so claiming `src/` collides with someone holding
`src/auth/foo.py` and vice versa.

**The property that makes it work:** it is a *machine-read* file. Column order is a contract
(the parser takes fields 2 and 4). The file says so at the top, because a human tidying the table
into a different column order would silently disable the check.

**Its sharpest limitation, and it is load-bearing:** the check **blocks** only when
`AGENT_SESSION_ID` is exported. Without it the hook cannot tell your row from someone else's, so
it degrades to a warning. An agent that forgets the export gets no protection and is not told
loudly.

**A consequence discovered while testing:** the registry is a shared mutex over one *file*, so a
lane that owns the registry blocks any other lane from registering. Lane registration is
therefore inherently serial. That is correct, but it means you cannot simulate a second lane's
full lifecycle while a real lane is live.

## 3. The amend ban — the incident that started all of it

**The incident.** On 2026-07-22 an agent ran `git commit --amend` on a commit that had **already
been pushed**. Amending rewrote it; local and remote diverged. The only ways forward were a
force-push (destroying the remote) or an unpick. Recovered without data loss. It should never
have been possible.

**Why advice failed.** The rule already existed in prose. The permission system ran with
`bypassPermissions`, which makes every *ask*-type rule inert, and its deny-list matched
`push --force` and `reset --hard` but **not** `--amend`. The amend passed through every layer
that was supposed to catch it.

**The mechanism, in two parts, because one is not enough:**

- `prepare-commit-msg` uses git's own signal: git passes `$2="commit"` and `$3=<sha>` when a
  message is reused; if that sha resolves to HEAD, it is an amend. Portable, no `/proc`.
  **But it only fires for the message-reusing forms** — `git commit --amend -m "..."` looks
  byte-identical to a normal commit from there. Verified: it sailed straight through.
- `pre-commit` therefore reads the invoking git process's own argv from `/proc/$PPID/cmdline`,
  parsing arguments properly so that `git commit -m "ban --amend"` is not a false positive.
  **Linux/WSL only.** On macOS this degrades silently to the weaker check.

Both print a louder message when `git branch -r --contains HEAD` shows the commit is already
pushed — the exact shape of the original incident.

## 4. Secrets — filename patterns, checked first

Refused in every lane, unconditionally, before any other check: `.env`, `.key`, `.pem`, `.p12`,
`.pfx`, `id_rsa`, `id_ed25519`, `credential(s)`, `secret`, `.netrc`, `.htpasswd`.

**Filenames only, never contents.** That is a deliberate limitation: content scanning is slow and
this hook is performance-critical (see §7). It catches the common accident — staging a key file —
and does not pretend to catch a token pasted into a source file.

`secret` and `credential` are unanchored substrings, so `docs/secrets_policy.md` is a false
positive. Left as-is: a false positive here costs one `--no-verify` conversation, a false negative
costs a rotated credential.

## 5. Worktrees, and the absolute-path requirement

Parallel sessions run in `git worktree`s, each with its own index, so two agents never collide on
staging. A worktree does **not** give you your own shared prose or branch history — it removes the
staging-collision class, not the lane-collision class. Worktree sessions therefore still register.

**The trap.** `core.hooksPath` must be an **absolute** path. A relative value is resolved against
each worktree's own checkout, so a worktree on a branch that predates `.githooks/` runs **no hooks
at all, silently**. `setup-hooks.sh` sets the absolute path, and falls back to the main checkout
when invoked from a worktree whose branch lacks the directory.

**The second trap.** `core.hooksPath` is *local config*. It is never committed. **A fresh clone
runs zero hooks until someone runs `setup-hooks.sh`** — the gate exists in the tree and simply
does not fire. This is the single highest-probability silent failure in the whole system.

## 6. The knowledge graph — orientation, and the convergence bug

An optional layer: a generated map of the repo (files as nodes, relationships as edges) so an
agent can orient without grepping the whole tree. Two properties make it maintainable:

- **Deterministic.** Output is a pure function of (working-tree content, git HEAD). No wall clock
  anywhere in the committed artifacts, all JSON sorted. Two scans produce byte-identical files, so
  a diff is reviewable and a spurious rebuild is visible as *no diff at all*.
- **Never hand-edited, never directly written by agents.** Agents append deltas to a gitignored
  `pending/` drop-box; one program folds them under a lockfile. A shared sorted JSONL file edited
  by parallel worktrees is a merge-conflict generator.

**The convergence bug, found by running the contract on itself.** The end-of-lane sequence
originally read *"refresh the graph, then remove your registry row"*. That ordering guarantees the
row-removal commit is never scanned, so `--verify` reports drift **forever** — and a check that
always fails is a check everyone learns to ignore. Corrected to refresh **last**:

```
content commits → remove registry row → refresh graph → done
```

This converges precisely because the graph directory is excluded from its own scan, so the refresh
commit changes nothing the graph describes. Proven over two consecutive simulated lifecycles.

## 7. Performance is a design constraint, not a nicety

The system was developed on a Windows drvfs mount (`/mnt/c` under WSL) where `git status` is slow and
recursive walks over a large tree take minutes. The hook is therefore **fast by construction**:
one `git diff --cached --name-only`, parsed in awk, no `git status`, no per-file subprocess.

If you port this to a fast filesystem you may relax that. Do not relax it *and* add content
scanning without measuring — a pre-commit hook that takes three seconds is a hook people bypass.

The same constraint governs the Stop hook, harder: it runs at **every turn boundary**, not once
per commit. See §10.

---

## 8. The fresh-context evaluator — because self-grading is lenient

**The incident.** A generated summary asserted `p=0.66` for a file that states `p=0.001`, twice,
in plain text. It survived **two self-reviewed passes**. Separately, the mechanical claim-checker
written specifically to catch fabricated numbers returned `ok` on that exact fabrication. Both
were caught by accident and by honesty afterwards, not by any gate.

**Why the obvious fix does not work.** Telling the same agent to "now review this critically"
changes nothing. It still holds the plan, the rationale, and its own earlier confident
assertions. Self-assessment measures the strength of the justification, not the work — and the
justification is the most available thing in the window at the moment the question is asked.

**The mechanism.** A subagent definition installed at `<AGENTS_DIR>/<EVALUATOR_NAME>.md`, with
three load-bearing properties:

- **Read-only tools.** `Read, Grep, Glob` — no `Write`, no `Edit`, no `Bash`. Not for safety:
  an evaluator that can fix what it finds *will*, and from the second fix onward it is grading
  its own work again. `install.sh` has a verify check that FAILS if a write-capable tool ever
  appears in that frontmatter line, so the property is tested rather than asserted.
- **A context that never saw the reasoning.** It is given the artifact and the criteria contract.
  It is *not* given the plan, the rationale, or the author's self-assessment, and its prompt tells
  it to ignore and report them if a dispatch tries to hand them over.
- **Default FAIL with cited evidence.** A criterion it cannot check is FAIL with the reason, never
  an assumption. Numbers are verified character by character against the source — present or
  absent, never "plausible".

**The part people get wrong.** Its prompt also carries hard scope discipline: report only gaps
affecting correctness or a stated requirement; naming, formatting and "could be more robust" are
never findings. A reviewer told to find problems always finds some, and chasing all of them
produces defensive code, needless abstraction, and tests for impossible cases — while burying the
one finding that mattered. That instruction is in the **subagent prompt itself**, not only in the
docs, because the docs are not in its context window.

**What it does not do.** It cannot tell you whether the criteria are the *right* criteria. A
contract full of easy statements passes cleanly and proves nothing.

## 9. Criteria contracts — the default is what you get when nobody looks

**The incident.** This system's own audit tool prints `precision 0.893 (gate 0.90) FAIL` and then
returns **exit 0**. The gate was real, the measurement was real, the failure was printed — and
every automated consumer of that exit code read success. The gate defaulted to pass in the only
place that was actually machine-checked.

**The mechanism.** One contract file per lane, under `<CRITERIA_DIR>/lanes/`. Every criterion
starts FALSE:

```
[criterion]
id: q1-determinism
statement: Two independent full scans produce byte-identical nodes.jsonl and edges.jsonl.
status: fail
evidence:
verified_by:
timestamp:
```

`check.sh` exits non-zero while anything is unproven. `status: pass` is accepted only with
evidence matching one of four citation shapes — a repo-relative `file:line`, a `$ ` command **with
its output**, a hash, or a `name=number` measurement — plus a non-empty `verified_by` and
`timestamp`.

Two details that carry most of the value:

- **Assertion phrases are rejected by name.** `no problems found`, `looks correct`, `verified`,
  `checked`, `n/a`, `ok`, `done` and friends fail with a message saying *which* shape is needed.
  An agent told "invalid" writes something else invalid; an agent told the shape fixes it.
- **Citations are resolved.** The cited file must exist and be at least that many lines long. **A
  fabricated citation is worse than a missing one**, because it reads as proof and stops the
  reader from looking.

**Why it is a directory and not a field in the registry.** `<CRITERIA_DIR>` is a top-level
directory, so contract commits form their own lane — the same shape as the registry and the graph,
and for the same reason: a file every lane must touch cannot live inside any one lane.

## 10. The Stop hook — closing the lane-that-never-commits gap

**The gap.** The pre-commit hook is the enforcement layer, and it only fires on a commit. A lane
that ends *without* committing — ran out of turn, decided it was done, simply stopped — passes
through every mechanical check in the repository untouched. Both self-graded failures above
escaped through exactly that shape.

**The mechanism.** A `Stop` hook, wired in the harness settings, that runs `check.sh` plus a
configured cheap repo verification and exits **2** to refuse the end of the turn, with stderr fed
back to the agent.

Four properties are non-negotiable, and each is a design constraint rather than a nicety:

1. **It is a strong default, not an inescapable gate.** The harness stops honouring a Stop hook
   after a run of consecutive blocks (documented as 8). Designed for: every block message names
   the *specific* unproven criterion and the exact command that proves it, and the message
   escalates from the third block to point at the escape. Thrashing to the cap and giving up
   silently is the failure mode being engineered against.
2. **A documented escape that logs.** `<STOP_ESCAPE_VAR>=1` releases the turn and appends
   `timestamp, session, lane, value, cwd` to a log. An undocumented escape gets invented by a
   frustrated agent and leaves no trace; a documented one leaves a line you can grep.
3. **It never writes the working tree.** Its only writes — the escape log and the per-session
   block counter — go under `$(git rev-parse --git-dir)/<STOP_STATE_SUBDIR>/`, i.e. inside
   `.git/`: never staged, never committed, invisible to `git status`.
4. **It cannot lose work.** Blocking a turn does not discard anything: files, index and HEAD are
   untouched. And any exit code other than 0 or 2 is a *non-blocking* error, so a hook that
   crashes **fails open** — the checker missing, or exiting with an internal error, releases the
   turn with a loud warning rather than trapping the session.

**The speed constraint is sharper here than for pre-commit**, because this runs at every turn
boundary rather than once per commit. Anything expensive belongs in a criterion — run once,
deliberately, with its output cited as evidence — not in the hook. In the source repository the
full graph verification measures **81 s** and is deliberately *not* wired in; what is wired in is
the check whose failure would silently disable everything else (do the hooks still parse), at
about 50 ms.

**What it does not do.** It does not fire if the harness is not running (a script, a CI job, a
human at a terminal), and `STOP_REQUIRE_CRITERIA` decides how aggressive it is:
`never` (only block on an existing unproven contract) → `session` (default: a lane with
`AGENT_SESSION_ID` exported must *have* a contract) → `dirty` → `always`. `session` is the
default because it targets exactly the population the gap is about — registered lanes — without
making every conversational turn pay for it.

---

## The flow, end to end

```
   agent starts
        │
        ├─ sh setup-hooks.sh                  (absolute hooksPath, exec bits)
        ├─ export AGENT_SESSION_ID=<lane-id>  (without it a colliding commit is REFUSED)
        ├─ append row to ACTIVE_AGENTS.md     ── BEFORE the first write
        │
        ├─ work ─── commit ─── hook: amend? secrets? excluded? >1 lane? registry collision?
        │                            └─ on success: queue changed paths for the graph
        ├─ remove registry row ─── commit
        └─ refresh graph ─── commit           ── LAST, or --verify fails forever
```
