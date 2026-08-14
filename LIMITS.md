# LIMITS.md — what does NOT transfer

Stated as constraints with their failure symptoms, not solved. Inventing a cross-platform version
I cannot test would be worse than saying so.

## Non-portable by nature

| thing | why | symptom when violated |
|---|---|---|
| **`/proc`-based amend guard** | Linux/WSL only | On macOS the primary guard silently does nothing; `git commit --amend -m "…"` is not caught. The `prepare-commit-msg` backstop still catches the message-reusing forms. **Fails silently — no warning.** |
| **Exec-bit repair** | drvfs/`/mnt/c` drops exec bits; `core.filemode=false` hides it | On a normal filesystem the repair is a harmless no-op. On a Windows mount without it, git **silently ignores** the hook. |
| **Case-insensitive filesystem** | Windows/macOS default | Two files differing only in case cannot coexist; a Linux-authored tree clobbers on checkout. |
| **Windows reparse points for data roots** | verified through `cmd.exe` from WSL | On Linux use a symlink; on macOS the `fsutil` check is a hard error. Do not port the check. |
| **Harness state keyed by path-mangled cwd** | the agent harness derives its per-project state directory from the absolute repo path | Moving the repo silently orphans accumulated project memory. No warning. |

## Platform support — what was actually tested

**Run on two platforms, with this build's numbers:**

| platform | result | notes |
|---|---|---|
| **WSL2** (Linux 6.x under Windows, git 2.34, GNU coreutils, gawk) | **38 passed, 0 failed, 3 skipped-harness** | the reference platform |
| **Git Bash / MSYS** (git 2.46 for Windows, bash 5.2) | **38 passed, 0 failed, 3 skipped-harness** | two proofs pass by asserting a *documented degradation* rather than the full property — `P13` and `P26`; see the rows below. `P15` ran and passed here, but will report `SKIPPED` on a Windows box where `python3` resolves to the Store stub |
| **macOS** | **not run — statically audited only** | every row below marked "yes" was checked by reading the shipped shell, not by executing it |
| **native Linux** | **not run** | expected to match WSL2; nothing here depends on the WSL layer |
| **OpenBSD / busybox** | **not run**, and `P25` is expected to FAIL loudly there (no `tar --exclude`) | failing loudly is the intended behaviour, not a defect to route around |

The three `SKIPPED-harness` proofs are not passes. See "What a green suite does not mean" below.

Everything not in the table above is a *static* audit of what the shipped shell does. The CI
workflow runs the proof suite on `ubuntu-latest` and `macos-latest`; until those have run at
least once, treat both as unverified.

| construct | where | portable? | symptom if not |
|---|---|---|---|
| `sed -i.bak` (suffix form) | `proofs/run-all.sh`, `VERIFY.md` | **yes** — GNU and BSD both accept it | — |
| bare `sed -i` | *removed* | no — GNU only | on macOS, `sed` eats the next argument as the backup suffix and edits the wrong file |
| `date -u +%Y-%m-%dT%H:%M:%SZ` | `stop-gate.sh`, `pre-commit` | **yes** — POSIX format specifiers only | — |
| `mktemp` / `mktemp -d` | `install.sh`, `proofs/run-all.sh` | **yes** | — |
| `awk` with `[[:space:]]`, `gsub`, `split` | `pre-commit` | **yes** — POSIX awk | — |
| `grep -qxF`, `grep -qiE` | throughout | **yes** — POSIX | — |
| `git worktree` | `proofs/run-all.sh` P05 | needs **git ≥ 2.31** | proof P05 reports SKIPPED below that version rather than failing |
| `/proc/$PPID/cmdline` amend guard | `pre-commit` | **Linux/WSL only** | on macOS **and Git Bash/MSYS** the primary amend guard is **inert**: inside a hook, `$PPID` is `1` and `/proc/1` does not exist (measured, not inferred — `P13` probes it from inside a real hook). Consequence: **`git commit --amend -m "..."` gets through.** The `prepare-commit-msg` backstop still refuses the message-reusing forms (`--amend`, `--amend --no-edit`), because those carry git's own signal. So the ban holds for the two common forms and has a hole for the `-m` form. `P13` asserts both directions and names which leg is live |
| `[ -x file ]` | `install.sh` verify, `doctor.sh` | **answers the wrong question on MSYS/NTFS** | Git Bash reports executability from the file's **shebang**, not from a permission bit NTFS does not carry. `[ -x .criteria/stop-gate.sh ]` is true for any file starting `#!`, including one that was never made executable. The check is not wrong so much as vacuous there; the `doctor.sh` probe commit is what actually establishes the hook runs |
| `timeout` | `stop-gate.sh` | **absent on stock macOS** | the guard falls back to running the repo's own `STOP_VERIFY_CMD` **unbounded**. A slow or hanging verification then hangs the turn boundary instead of being cut off at `STOP_VERIFY_TIMEOUT`. Install `coreutils` (`gtimeout`) or keep `STOP_VERIFY_CMD` genuinely cheap, which §4.3 of `ADOPT.md` asks for anyway |
| `tar --exclude` | `proofs/run-all.sh` P25 | **absent on OpenBSD tar** | `P25` FAILS there rather than skipping. Deliberate: P25 exists to prove a Windows-default clone gets runnable LF shell, and a proof that cannot run should say so loudly |
| `sub(/\r$/, "")` CR strip in the criteria parser | `check.sh` | **needed on Linux; redundant on MSYS** | Git Bash's grep pre-strips `\r`, so `P26-M1` (deleting the strip) is **RED on WSL and green on Git Bash**. The redundancy is load-bearing on purpose — see D22. A second mutation narrowing `trim()`'s character classes stays green on both, because the line-level strip removes the byte first; recorded in D23 as a mutation this suite does **not** independently kill |
| `setup-hooks.sh` index-mode repair | `setup-hooks.sh` | **gated on the hook being tracked** | the repair sets git's `core.filemode`/index exec bit, and it can only do that for a file git already tracks. On a fresh install the hooks are written but **not yet committed**, so the repair is a no-op and the exec bit lives only in the working tree. **Commit the hooks, then re-run `sh setup-hooks.sh`.** Also stated in `ADOPT.md` §7 |
| exec bit on hook files | `setup-hooks.sh` | filesystem-dependent | on a Windows drvfs mount the bit does not persist and **git skips the hook silently**. `setup-hooks.sh` repairs it; on a normal filesystem the repair is a no-op |
| `case $p in /*)` absoluteness test | `doctor.sh`, `install.sh` verify | **fixed in v3** — the predicate now accepts `C:/...` and `C:\...` as absolute | Before the fix this reported `FAIL core.hooksPath is absolute` on a correctly configured Git Bash install, `install.sh` exited non-zero, and **17 of the then-22 proofs failed with "install failed"** while nothing was actually misconfigured. That is why Git Bash was previously documented as unsupported. `P23` pins the predicate in **both** files that carry it, with 7 path vectors, because the two copies drifting apart is how it broke the first time |
| `python3` | optional graph layer, one settings-merge step | absence is loud | the merge step prints a fragment and a FAIL rather than skipping quietly; proof P15 reports SKIPPED |

No `grep -P`, no `readlink -f`, no `stat -c`, no `echo -e`, no `[[ ]]`, no `<<<`, no `mapfile`,
no GNU-only `find` predicates anywhere in the shipped shell. That was audited by grep, not by
assumption — the commands are in `BUILD_LOG.md`.

## The orchestrator layer (`START-HERE.md`, `METHOD.md`, `EFFICIENCY.md`)

- **ADVISORY mode enforces nothing, by construction.** The method is prose an agent chooses to
  follow. It is worth having — three fresh-agent runs followed it from the docs alone — but calling
  voluntary discipline "enforcement" would be the exact substitution this project exists to catch.
  Only `install.sh` makes any of it mechanical.
- **ADVISORY mode's grading step is voluntary and self-performed. It supplies no grader.**
  `install.sh` renders the `evaluator` subagent; advisory mode installs nothing, so there is no
  evaluator and **no mechanism obliges the agent to grade at all**. `METHOD.md` §9 asks it to
  "dispatch a fresh reader", and whether that happens is the agent's choice, using whatever its
  harness offers. What one clean run measured — a fresh agent, a real cloned repo, **no evaluator
  reachable by any route** (verified: global agents dir empty, no project agents dir, none in
  settings or plugins, none in the harness registry):
  - **It did not self-grade and did not skip.** It improvised: dispatched a generic
    `general-purpose` subagent as a fresh-context grader, gave it the artifact and the criteria and
    not its own reasoning, and did it **twice** — an initial grade and a re-grade after revising.
  - **The improvised grader was not lenient.** It rejected a first draft that satisfied all three
    criteria on its face, naming four claims the author could not substantiate (a causal claim
    about maintainer intent recorded nowhere, an unfalsifiable negative, an unhedged install claim
    contradicted by a dependency pin, and CI facts attributed to the wrong file). Comparable in
    kind to the enforced run's evaluator, which caught a one-line citation error on the same task.
  - **It knew it had no independent grader and said so.** It named ADVISORY mode with the command
    output that proved it, recorded "the criteria passed on a dispatched grader's reading, not a
    mechanical check", and led its report with "gates were self-imposed". It never implied an
    evaluator existed. *This is the failure mode that did not occur: it did not self-grade while
    believing it had an independent check.*
  - **It caught itself pre-filling criteria as `pass` before any verification ran**, and reset them
    to `fail` — self-reported, unprompted. Nothing would have caught it if it had not.
  - **One run is one run.** This says advisory-mode grading *can* work without `install.sh`; it
    does not say it reliably will. It also depends on the harness offering some way to dispatch a
    subagent — which is not something this repository provides or can check.
- **The token budget is a DECLARATION, not a ceiling, and two of three runs breached it.** Nothing
  here can read your token meter — no hook, no script, no proof — and **no agent can read its own**.
  That is a property of agents in general, not a defect in this implementation: **enforcement
  requires an external harness watching the meter, and nothing in this repository can provide one.**
  Measured, against a 60k declaration each time: 48.7k (within); **68.2k, 14% over, unnoticed**; and
  **61.9k while the agent's own ledger said "~38 000 — no (~63%)"**, which also excluded the 45.9k
  spent by a subagent it dispatched. Treat the number as a reporting convention. The budget
  mechanism that *does* hold is staged tranches (`EFFICIENCY.md` §1) — a decision point, not a
  measurement.
- **No efficiency mechanism has a measured saving.** `EFFICIENCY.md` §0 says so in its own first
  section: there is no A/B baseline for any of them. What is measured is one run's accounting
  against a declared budget — and §3 records how badly that accounting can miss.
- **Method-following cannot be unit-tested.** Proof `H03` is `SKIPPED-harness` and always will be.
  Prose is tested by giving it to a reader who shares none of your context — the procedure is in
  the proof's skip message, and both runs are recorded in `BUILD_LOG.md`.
- **Parallel multi-agent operation is untested.** See `README.md` § "What this is not".

## Deliberately cut, not generalised

- **The provenance spine.** The source repo has a deterministic prose→result chain (a `@figure`
  block whose `file:` value is byte-identical to the producing script's output constant). That is
  a *project convention*, not a mechanism. The blueprint's scanner ships the generic extractors
  (Python AST, path literals, markdown links, LaTeX refs, config paths, registry rows) and **cuts**
  the project-specific ones. Add your own in `parse_file()`.
- **Component-directory semantics.** `results/<name>_v0` as the unit a document cites is a project
  naming convention. Cut.
- **Domain topic tags.** Cut to three generic ones.
- **Project doctrine.** Roughly one third of the source playbook was specific to one project,
  its domain and its people. `MANIFEST.md` marks which sections survive templating and which must be replaced
  with your own content.

## Known weaknesses inherited from the source

- **Secret detection is filename-only.** A token pasted into a `.py` file passes. Deliberate: the
  hook is performance-critical.
- **`secret`/`credential` are unanchored substrings** → `docs/secrets_policy.md` is a false
  positive. Left as-is; a false positive costs a conversation, a false negative costs a credential.
- **The registry blocks only when `AGENT_SESSION_ID` is exported.** Otherwise it warns. An agent
  that forgets the export is unprotected and is not told loudly.
- **`--no-verify` bypasses everything.** There is no server-side enforcement. This system assumes
  cooperating agents and catches mistakes, not adversaries.
- **Lane = first path component only.** A monorepo where all work happens under `src/` gets one
  lane and no protection from the lane check. **If that describes your repo, the lane mechanism
  is the wrong shape and you should change the derivation, not the config.**
- **The config reader is a flat `key: value` grep.** No nesting, no anchors, no multi-line values.
  Chosen so `install.sh` has zero dependencies. Genuinely limiting; replace with `yq` if you
  prefer a real parser and are willing to add the dependency.

## v2 limits — evaluator, criteria, Stop hook

- **A subagent definition is not available to the session that installed it.** The harness reads
  its agent registry at startup, so the evaluator exists as a file and cannot be dispatched until
  the session restarts. Measured, not assumed: dispatching it in the installing session returns
  `Agent type '<name>' not found`. **Fails loudly, which is the good direction** — but plan for it:
  an install lane cannot grade itself with the evaluator it just installed. After a restart the
  harness does register it with exactly the declared tool set (verified in the source repository).
- **An evaluator's statements about its own capabilities are not evidence.** Asked in passing
  which tools it had, a run answered `Read, Grep, Glob ... plus MCP weather tools`. It has no MCP
  tools. Asked to *enumerate* rather than describe, it retracted, unprompted, and named the
  failure correctly: "a specific, plausible-sounding detail asserted without opening the source."
  Its graded citations were all sourced; the fabrication was in the one part of the answer nobody
  was checking against a file. **Verify the tool set from the harness's agent registry and the
  frontmatter, never by asking the agent.** The general form of this is `PRINCIPLES.md` §7: the
  fresh context makes the grader reliable about the artifact it opens, and about nothing else.
- **The Stop hook is registered at harness startup too.** Same class as the subagent registry
  above: writing `hooks.Stop` into the settings file mid-session does not arm it for that session.
  So the session that *installs* this system is the one session it does not protect — which is
  exactly the session doing the most unusual writes. Restart, then confirm the hook fires before
  believing it is on. **Confirmed live in the source repository** — see `FINDINGS.md` §3;
  the check that distinguishes a live hook from a hook that merely exists is the harness
  `session_id` in `.git/blueprint/counter`, which a hand-run does not supply.
- **An agent cannot observe its own release from inside the turn being released.** A block is
  observable — the harness feeds the hook's stderr back and the turn continues. A release ends
  the turn, so nothing downstream of it runs. So the release leg can only be proven with a
  replayed payload rather than a real harness fire: it is genuinely unobservable from within,
  not skipped. `proofs/run-all.sh` reports the live-fire check as `SKIPPED-harness` (H02) for
  the same reason. It is confirmable one turn later —
  `ls "$(git rev-parse --git-dir)/blueprint/counter"` must report no such file. Design
  consequence: a contract cannot state a criterion about its own release being harness-invoked
  and expect the lane to prove it.
- **The Stop hook only fires under the harness.** A script, a CI job, or a human at a terminal
  ends its work without ever triggering it. It narrows the "lane ends without committing" gap for
  agent sessions; it does not close it for anything else.
- **The harness overrides a Stop hook after a run of consecutive blocks** (documented as 8). This
  is a design constraint, not a bug to route around — see `ARCHITECTURE.md` §10. It means the
  Stop hook is a strong default and never a guarantee.
- **`STOP_VERIFY_CMD` cannot contain a single quote.** It is substituted into a `sh`
  single-quoted string. Use a script path if you need one.
- **The citation resolver cannot tell a citation from a quotation.** Evidence that *quotes* a
  non-resolving path — e.g. output proving that the checker rejects a bad citation — is itself
  rejected. Deliberate, and the same trade as the unanchored `secret`/`credential` patterns
  above: a false positive costs one rephrasing, a false negative lets a fabricated citation
  through, and a fabricated citation reads as proof. Workarounds: rephrase so the unresolvable
  path is not reproduced verbatim, or run `check.sh check --no-citations`.
- **Evidence about a deliberately transient artifact cannot cite it.** A proof that plants a
  scratch file, tests against it, and deletes it leaves evidence whose citation no longer
  resolves — and the checker rejects the criterion, correctly. Hit during the v2 build, when the
  planted-false-number proof cited a node the proof itself required be removed. The discipline
  this forces is right: **cite the durable record** (the transcript that reproduces the artifact's
  content verbatim), not the thing you deleted. Worth knowing before it bites.
- **The evaluator's *invocation* is not templated, only its definition.** No shell script can
  dispatch a subagent; that is a harness action. So the one mechanism here that most needs to run
  on every lane is the one the system cannot run for you — it stays a documented step. Everything
  else installs and then works; U1 installs and then waits to be called.
- **`STOP_REQUIRE_CRITERIA=dirty` costs a `git diff --quiet HEAD` at every turn boundary.**
  Measured at **5.8 s** on a Windows drvfs mount (`/mnt/c` under WSL). That is why the
  default is `session`, which needs no git call at all. On a fast filesystem `dirty` is cheap
  and strictly better.
- **Nothing checks that the criteria are the *right* criteria.** A contract of easy statements
  passes cleanly and proves nothing. `check.sh` guarantees only that whatever you claimed, you
  cited — never that you claimed enough. This is the ceiling described in `PRINCIPLES.md` §7 and
  it is not fixable by adding checks to the checker.
- **The evaluator is a language model.** It can still be wrong. It is much harder to make it
  lenient about a specific number, because the fresh context removes the justification that makes
  leniency feel reasonable — but "harder" is not "impossible", and a second evaluator with a
  different lens is the escalation when a verdict matters.
- **Nothing prevents an agent from rewriting its own criteria file.** `check.sh` rejects unproven
  claims, so the cheap laundering (flip `status` to `pass`) fails — but deleting an inconvenient
  criterion outright succeeds silently. The contract is versioned in git, so it is auditable
  after the fact; it is not tamper-proof. Same assumption as the rest of the system: cooperating
  agents, mechanically caught mistakes, not adversaries.

---

## What a green suite does not mean

`38 passed, 0 failed` is a real number and it is narrower than it looks.

**Three of the most important properties are not in it.** They report `SKIPPED-harness`, they are
counted as neither passes nor failures, and each prints the manual steps to run it by hand:

- **`H01` — the evaluator actually catches a planted false claim.** Nothing has verified that the
  grader grades. This is the component the whole project argues for, and it is the least tested
  thing here.
- **`H02` — the Stop hook actually fires at a real turn boundary.** A Stop hook present on disk
  and a Stop hook that is armed look identical from a shell.
- **`H03` — a fresh agent can follow the method from the docs alone.** Prose cannot be
  unit-tested. The nearest substitute is running `ADOPT.md` against repositories it was not
  written for, which is where four of v4's mechanism defects came from.

Faking any of the three green would make the whole number meaningless, which is the failure this
repository is about.

**And a green suite is only evidence about the checks that exist.** Two of the seven hook rules —
the bulk-output exclusion and the protected-deletion guard — were **completely dead from v1 to
v3** while the suite was green, because no proof had ever staged a file they were supposed to
refuse (D28, now `P32`). The suite did not weaken; it had a hole shaped exactly like the thing
nobody thought to test. Assume there are others.

---

## Harness compatibility — what needs a harness, and what you get without one

**Claude Code is the only harness this has been run in.** Everything in the "needs" column below
was tested against exactly one implementation, and nothing here implements support for a harness
that could not be tested. Where a property needs something a harness may not have, the fallback
is stated — and the fallback is always "you do this by hand and write down that you did", never
a silent downgrade.

| property | pure git + shell? | what it needs from a harness | on a harness without it |
|---|---|---|---|
| **Lane hook** (one commit, one top-level dir) | **yes** — `core.hooksPath` + a POSIX `pre-commit` | nothing | works identically. Proofs `P01`, `P03`, `P30` |
| **Registry mutex** (claim a lane by adding a table row) | **yes** — the hook parses the markdown table | nothing, but it reads **`AGENT_SESSION_ID` from the environment**. A harness that resets shell state between tool calls loses a one-off `export` | the commit is **REFUSED**, naming the variable and the per-command form. It used to warn and let the commit through; see "the AGENT_SESSION_ID trap" below. A human bypasses with `HUMAN_COMMIT=1`, logged to `.git/<STOP_STATE_SUBDIR>/escapes.log`. Proof `P35` |
| **Amend guard** | **partly** | nothing | the `prepare-commit-msg` leg is pure git and works everywhere. The argv leg needs `/proc`, which is an OS question, not a harness one. See the platform table |
| **Secret refusal** | **yes** | nothing | works identically, and is the one check with no mode in which it is off. Proof `P02` |
| **Criteria checker** (`check.sh`) | **yes** — POSIX sh + awk, no python, no yq | nothing | works identically. Proofs `P09`, `P26`, `P32` |
| **Stop hook** (blocks a turn ending while criteria are unproven) | **no** | the harness must support a **Stop hook** and read it from a settings file in the shape `templates/settings.stop-hook.json.tmpl` produces. It is read at **startup**, so a hook installed mid-session is not armed for that session | **you get nothing at the turn boundary.** The gate degrades to: run `sh .criteria/check.sh check` yourself before you claim a lane is done. `stop-gate.sh` still works when invoked by hand (`printf '{}' \| sh .criteria/stop-gate.sh; echo $?` → 0 released, 2 blocked), so the *mechanism* is testable without the harness — proofs `P10`, `P11`, `P12`. What is untestable is whether it **fires**, which is `H02`, and `H02` does not run |
| **Evaluator subagent** | **no** | the harness must support **registering a subagent from a markdown definition** with a tools allow-list, and dispatching it with a fresh context | **you get nothing automatic.** Fallback, and it is a real one: `sh .criteria/check.sh brief <lane>` prints an evidence-blind brief you can paste into any second model, or hand to a colleague. The read-only property is enforced by the definition's `tools:` line, which only a harness that honours it can guarantee — `P08` proves the definition declares no write tool, not that your harness obeys it |
| **KG layer** (`scan.py`, `merge.py`, delta drop-box) | **yes**, given `python3 ≥ 3.9` | nothing | works identically, or is absent loudly. Proofs `P15`, `P33`. The drop-box is **per-worktree**: `merge.py` folds `$KG_DIR/pending/` in the checkout it runs from, and deltas dropped inside a linked worktree are not visible from the main one. Collect them yourself before merging |
| **Advisory method** (`START-HERE.md`, `METHOD.md`, `EFFICIENCY.md`, `templates/`) | **yes** — it is prose and a file layout | nothing at all: no install, no config, no hooks | works identically, and enforces nothing by construction. Proof `P20`. **ADVISORY mode ships no grader** — see below |

### ADVISORY mode supplies no grader

Copying this folder in gives you the method. It does **not** give you anything that checks the
work: no evaluator, no Stop hook, no installed checker. Grading in ADVISORY mode is **voluntary
and self-arranged** — you dispatch a second model yourself, or you do not grade at all.

This was measured once, and the number is not reassuring: across three fresh-agent runs of the
advisory method, **two of three went over their declared token budget without noticing**, one of
them while its own ledger read 63% (`EFFICIENCY.md` §3). A method nobody is checking is a method
that drifts, and the drift is invisible from inside the run. That is the argument for
`install.sh`, and it is why ADVISORY mode is documented as a starting point rather than a
destination.

### The `AGENT_SESSION_ID` trap

The registry check reads `AGENT_SESSION_ID` from the environment at commit time. Without it the
hook prints three warning lines and **lets the commit through**. This is the single most frequent
real failure of this system, and it was reproduced verbatim during the v4 concurrency run by an
agent that did everything right:

```
WARNING (pre-commit): staged paths overlap a LIVE lane in ACTIVE_AGENTS.md:
  c4-agent-b	render/	render/bson.go
WARNING (pre-commit): AGENT_SESSION_ID is unset, so I cannot tell whether that row is YOURS.
WARNING (pre-commit): Warning only — export AGENT_SESSION_ID to make this check blocking.
[lane-b 3df5134] render: fix stale BSONBuf reference in BSON.WriteContentType doc comment
```

The agent exported the variable as its first action. The harness ran each command in a fresh
shell, so by commit time it was gone. Nothing failed; the safety check just quietly became
advisory, and the delta it queued was filed under `unregistered-`.

**That transcript is now impossible.** The hook refuses instead, names the variable, shows the
per-command form, and names the human escape. What has not changed is the underlying hazard: the
variable is still ambient state a harness can drop, and the refusal is only reachable when the
staged paths actually overlap a live row — an unregistered commit that collides with nobody still
proceeds, because there is nothing to be wrong about. **If your harness does not persist shell
state between tool calls — many do not — put the assignment in the commit command itself:**

```sh
AGENT_SESSION_ID=my-lane git commit -m "..."
```

### The registry is a merge-conflict magnet

Two agents on separate branches appending rows to the same markdown table conflict in git,
every time, at the same insertion point. Observed in the v4 concurrency run. The mutex works —
once both rows are present in a checkout, a foreign-lane commit is refused verbatim:

```
BLOCKED (pre-commit): staged paths collide with a LIVE lane owned by another session (rule 1):
  c4-agent-b	render/	render/bson.go
  your AGENT_SESSION_ID=c4-agent-a
```

— but **getting both rows into one checkout is manual.** Prefer one shared checkout for the
registry, or accept that you will resolve a trivial conflict per lane. A lease/expiry mechanism
would fix this properly and was rejected on positioning; see `PRIOR_ART.md` §6.

### install.sh does not ship a `.gitattributes` into the target repo

The CRLF parser fixes (`P24`, `P26`) close the **fail-open**: a CRLF config renders cleanly and a
CRLF criteria file still defaults to FAIL rather than reporting "ALL PROVEN: 0 criteria". They do
not stop your repo from checking shell out as CRLF in the first place. **Line-ending protection in
the target repo is the operator's job** — this repo's own `.gitattributes` (D22) is a model, not
something the installer copies in. Nothing will tell you if you skip it; the failure arrives as
`sh: bad interpreter` on someone else's machine.
