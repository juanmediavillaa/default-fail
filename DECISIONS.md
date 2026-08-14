# DECISIONS.md

Running log for the extraction of this repository from a private research repo's `.blueprint/`
directory. Newest last. Each entry: **what**, **why**, **evidence**, **revert**.

---

## D1 — Repository location and name: `~/Documents/default-fail/`

**What.** New git repo at `$HOME_DOCS/default-fail/`, `git init` only — no
remote, no commit.

**Why.** `~/Documents` on this machine resolves to a Windows-mounted directory (WSL: a
`/mnt/<drive>/Users/<user>/Documents` path, written `$HOME_DOCS` throughout this file);
`$HOME/Documents` does not exist there. Placed as a sibling of the source repo.

Name chosen for the verification angle rather than the workflow angle, per the brief. `default-fail`
names the single load-bearing mechanism: every criterion in a contract starts FALSE and only cited
evidence moves it. Two rejected alternatives, logged so they are cheap to overrule:

| candidate | why rejected |
|---|---|
| `evidence-gates` | Accurate but reads as a product category. Two abstract nouns, no mechanism named — indistinguishable from a dozen policy-engine repos. |
| `agent-proof-suite` | Foregrounds the proof suite, which is the *evidence* for the mechanisms, not the mechanisms themselves. Also drifts back toward the saturated "agent workflow tooling" framing the brief rules out. |

**Evidence.** `ls -d $HOME/Documents` → `No such file or directory`;
`git rev-parse --is-inside-work-tree` → `true`; `git remote` → empty.

**Revert.** `rm -rf $HOME_DOCS/default-fail`. Nothing outside that path is
touched by this task.

---

## D2 — Source repo is read-only for this task

**What.** No writes to the source repo. Anything that looks like it needs an upstream edit is
logged as a RECOMMENDATION in `BUILD_LOG.md` instead of being applied.

**Why.** Explicit constraint in the task brief.

**Evidence.** Baseline `git status --porcelain` in the source repo, taken before any work here:

```
 M .blueprint/BUILD_LOG.md
 M .blueprint/LIMITS.md
 M <lane>/ACTIVE_AGENTS.md
?? .criteria/lanes/2026-08-13-stopgate-live.md
?? <another untracked dir>/
HEAD=6fa13457b94d4db4a70c3407ef82ee312dd7e324
```

Those five entries predate this task — they are uncommitted work from the immediately preceding
session, not edits made here. The close-out check is that this list is **unchanged**, not that it
is empty.

**Revert.** n/a.

---

## D3 — Scratch repos for proofs live under `$TMPDIR`, not beside this repo

**What.** `proofs/run-all.sh` builds its scratch fixtures in a `mktemp -d` directory rather than
inside or next to the repo under test.

**Why.** This repo sits on the Windows-mounted filesystem, which is a **v9fs** mount (`stat -f -c '%T'` →  `v9fs`).
Filesystems mounted from the Windows side do not reliably carry the executable bit, and git hooks
that are not executable are silently skipped — which is the exact failure mode this project exists
to make loud. `mktemp -d` lands on the Linux-native filesystem (`ext2/ext3` for `/home` here), so
the proof suite exercises hook execution under conditions that actually represent a normal clone.

**Evidence.** `stat -f -c '%T' $HOME_DOCS` → `v9fs`;
`stat -f -c '%T' $HOME` → `ext2/ext3`.

**Revert.** Set `PROOF_TMPDIR` to any writable path when invoking `run-all.sh`.

---

## D4 — The source build log becomes `FINDINGS.md`; `BUILD_LOG.md` is reused for this build

**What.** The source `.blueprint/BUILD_LOG.md` (~1100 lines) was not carried over. Its durable,
non-reproducible content — the instrument failures — was rewritten into `FINDINGS.md`. The
filename `BUILD_LOG.md` now holds the report for *this* extraction.

**Why.** Two documents cannot share a name, and the source log was mostly verbatim transcripts
from scratch repos a reader cannot inspect, saturated with private lane names. Replacing it with
`proofs/run-all.sh` gives a stranger something stronger: evidence they can regenerate. What could
*not* be regenerated (the claim-checker mask bug, the quality-gate inversion, the evaluator
episode) is preserved as prose with its measurements.

**Evidence.** `proofs/run-all.sh` → `17 passed, 0 failed, 2 skipped`, exit 0. The dropped
transcripts are listed as a regression in `BUILD_LOG.md` § "Worse than the original".

**Revert.** The source file is intact at `<source>/.blueprint/BUILD_LOG.md` in the private repo.

---

## D5 — Fixed three source bugs rather than porting them faithfully

**What.** `KG_PATH_ROOTS` wired up; empty config values now disable rather than widen; a
declared-but-uninstalled hook manager is now a refusal.

**Why.** A faithful export would have shipped a config key that silently does nothing, a
documented "disables the check" that actually matches everything, and a preflight that green-lights
installing over a project's own hook tooling. Publishing known-broken mechanisms to preserve
fidelity would contradict the entire premise.

**Evidence.** `FINDINGS.md` §5 and §6; regression proofs P16 and P17, each mutation-tested against
the bug it covers.

**Revert.** Per-fix; each is a contiguous block in `install.sh` or `templates/pre-commit.tmpl`
carrying a comment naming the bug. **Note this puts this repo AHEAD of the source** — see
`PROVENANCE.md` § direction.

---

## D6 — Harness-dependent proofs are reported, never simulated

**What.** H01 (evaluator splits a planted true/false pair) and H02 (Stop hook fires at a real turn
boundary) print `SKIPPED-harness` plus manual instructions. They are excluded from both the pass
and fail counts.

**Why.** Both need something no shell can do — dispatch a subagent, or end a turn. A mock would
turn the headline number green while proving nothing, which is precisely the failure this
repository documents.

**Evidence.** `RESULT: OK (17 proofs passed; 2 need a live harness and were not run)`.

**Revert.** n/a — removing them would hide the gap rather than close it.

---

## D7 — MIT licence

**What.** MIT, in `LICENSE`.

**Why.** Maximally permissive, universally understood, no obligations on adopters — appropriate
for a toolkit meant to be copied into other people's repositories. Logged because it is trivial
to change and the choice was mine, not yours.

**Revert.** Replace `LICENSE`. Nothing in the code or docs references the licence terms, so it is
a one-file change.

---

## D8 — CI ships unverified, with no badge

**What.** `.github/workflows/proofs.yml` runs `sh proofs/run-all.sh` on `ubuntu-latest`, and on
`macos-latest` with `continue-on-error: true`. Marked `status: unverified-until-first-run`.

**Why.** GitHub Actions cannot be executed locally, so the YAML is genuinely untested. The script
it calls is tested. macOS is advisory rather than excluded because a visible failure on a platform
nobody has tested is more honest than pretending the platform does not exist. No badge, because a
badge before a run is a claim with no evidence.

**Evidence.** `BUILD_LOG.md` LEAD item 1.

**Revert.** Delete `.github/workflows/`.

---

## D9 — `pallets/click` as the foreign-repo adoption target

**What.** Cloned `github.com/pallets/click` and ran `ADOPT.md` literally against it.

**Why.** The brief required a genuine OSS project, not a generated fixture. click is src-layout
Python, 165 tracked files, heavy merge-based history, and ships `.pre-commit-config.yaml` — a
structure unlike both the source repo and the proof fixtures. Two of the six defects found were
reachable *only* because it is a real project: the declared-hook-manager gap needs a project that
manages its own hooks, and the empty-value bug needs a config shape the author never had reason
to write.

**Evidence.** `BUILD_LOG.md` § Step 3, six defects with measurements (96/200 merge commits,
42% of non-merge commits spanning 2+ lanes).

**Revert.** n/a — the clone was in a temp directory and is gone. Nothing from click is vendored.

---

## D10 — Redactions inside this repository's own public documents

**What.** `BUILD_LOG.md` does not reproduce the literal scrub pattern list, and its close-out
`git status` output has its paths replaced by role descriptors.

**Why.** The scrub pattern list *is* the set of private identifiers. Printing "we searched for X
and found 0" publishes X. Same for the source repo's porcelain output, which names private
directories. The methodology and the counts are fully reported; the strings are not.

**Evidence.** `BUILD_LOG.md` § Step 1 states the redaction inline rather than hiding it. The
unredacted versions were reported to the operator in the session transcript.

**Revert.** n/a.

---

## D11 — The orchestrator layer is five files, not a directory

**What.** `START-HERE.md`, `METHOD.md`, `EFFICIENCY.md`, `templates/RUN_LOG.md`,
`templates/task-prompt.md`. Five new files against a stated limit of six.

**Why.** The brief set the limit and the reason is sound: an unread method is worth nothing, and a
40-file methodology does not get read. `START-HERE.md` is held to 80 lines **by proof `P19`**, not
by intention — it drifted to 89 lines while I was fixing defects and the proof caught it, twice.

**Evidence.** `find . -type f -newer …` → 5 new files; `wc -l START-HERE.md` → 80;
`sh proofs/run-all.sh P19` → PASS.

**Revert.** Delete the five files; nothing else references them except the README reading order
and `ADOPT.md` §2.

---

## D12 — ADVISORY mode is a first-class mode, not a degraded one

**What.** The method works with no install, no config and no hooks. Criteria live in `RUN_LOG.md`.
Proof `P20` asserts that nothing in the advisory path depends on anything `install.sh` creates.

**Why.** The brief's mode-one requirement, and it is also the honest shape: most people will copy
the folder in and read it before they install anything. The risk is calling voluntary discipline
"enforcement", so `START-HERE.md` §1, `LIMITS.md` and the closing checklist all state that
advisory gates are self-imposed.

**Evidence.** `P20` passes and goes red under two separate mutations (removing the advisory/enforced
distinction from the template; adding an unconditional instruction to run installed-only tooling).
`P21` proves the advisory criteria format is the same one the enforced checker accepts — and
rejects when uncited.

**Revert.** n/a.

---

## D13 — Efficiency mechanisms ship as practices, with no savings claimed

**What.** `EFFICIENCY.md` §0 opens by stating that **no mechanism has a measured saving** and that
no A/B baseline exists. Only the accounting is measured.

**Why.** An unbenchmarked efficiency claim in this repository would be the first unverified claim
in a project whose entire argument is that claims must be evidence-bound. I could not run the
same job twice with and without each mechanism, so I did not claim it.

**Evidence.** `EFFICIENCY.md` §0 table cites only what the source run recorded: 3.81 M tokens
against a 4.5 M ceiling, 383 stub nodes never opened, 847 of 3 298 nodes out of scope, 35 min
against an unapproached wall-clock ceiling. I nearly cited a content-hash dedup saving of 171
summaries and **checked first** — the source records exactly **1** byte-identical duplicate, so
the 1 524 → 1 353 gap is not attributable to dedup. The claim was dropped.

**Revert.** n/a.

---

## D14 — The token cap is documented as unenforceable, because a fresh agent overshot it

**What.** `LIMITS.md` and `EFFICIENCY.md` §3 both state that breach detection is manual and that
nothing here can read a token meter.

**Why.** Not caution — measurement. Of the two fresh-agent runs, one finished at 48.7k against a
60k ceiling and the other at **68.2k, 14% over, without noticing**. A cap that one run in two
silently breaches is a reporting convention, and describing it as a control would be false.

**Evidence.** Harness-reported `subagent_tokens`: 48 717 and 68 150, both against a 60 000 ceiling
stated in the prompt.

**Revert.** n/a — the honest description is the deliverable.

---

## D15 — The advisory-run confound: located, and cleared for a re-run here

**What.** Before re-running the advisory test, I checked every place an `evaluator` subagent can
be registered. **None is reachable from this session**, so the re-run proceeds.

**Why.** `BUILD_LOG.md` LEAD ("A confound in my own test") records that both fresh-agent runs
reached an `evaluator` the harness supplied. Advisory mode installs none, so the advisory run's
headline result was produced by a capability a stranger would not have. Re-running under the same
confound would produce a second unusable result.

**Evidence.** Each location checked, and what was in it:

| location | contents | reachable here? |
|---|---|---|
| `~/.claude/agents/` (global) | **empty** — `ls -la` shows only `.` and `..`; `find -type f` returns nothing | no |
| `<repo>/.claude/` (project) | **does not exist** — `ls` → `No such file or directory` | no |
| `~/.claude/settings.json` | hooks + statusline + model only; **no `agents` key** | no |
| `~/.claude/plugins/` | `known_marketplaces.json` + a marketplace cache; **no installed plugin** | no |
| harness agent registry | 6 types offered this session: `claude`, `claude-code-guide`, `Explore`, `general-purpose`, `Plan`, `statusline-setup`. **No `evaluator`.** | no |
| `<source repo>/.claude/agents/evaluator.md` | **present, 6 246 bytes** — this is the confound's origin | **no** — project-scoped to a repo that is not this session's project root |
| `templates/agents/evaluator.md.tmpl` (in this repo) | present, 6 282 bytes — a **template**, rendered only by `install.sh` | no (not a registration) |

The confound was a **project-level** registration in the source repo, reached because the earlier
session's project root *was* that repo. Nothing in this repository mentions it, which is exactly
why it was easy to miss. This session's project root is `default-fail/`, which has no `.claude/`.

**Residual limit, stated rather than hidden.** A subagent cannot register a *new* agent type
mid-session either — the registry is fixed at session start. So this run measures advisory mode
with **no grader available by any route**, which is the stranger's condition.

**Revert.** n/a — a check, not a change.

---

## D16 — Advisory re-run fixture: same target and task, subfolder per the brief

**What.** Re-ran the ADVISORY test only, against a fresh `--depth 1` clone of
`github.com/pypa/sampleproject` (12 tracked files), with this repo copied to
`<clone>/default-fail/`, and exactly the instruction `read default-fail/START-HERE.md, you are the
orchestrator` plus the same small real task and the same 60 000-token ceiling.

**Why.** Same target and task as the confounded run, so (b) — the leniency comparison against the
enforced run's grader — is a like-for-like comparison rather than a new baseline.

**Divergence from the earlier run, logged because it is a real difference.** The earlier runs
placed the folder at `tools/default-fail`, a deliberately non-trivial subpath. This run places it
at `default-fail/` because the brief specifies that instruction string literally. The subpath was
testing path robustness, which is not what this run is measuring.

**Evidence.** Preconditions verified in the fixture before dispatch: `git config core.hooksPath` →
empty, exit 1; `ls .criteria/lanes/` → empty; `ls RUN_LOG.md` → absent; `ls -d .claude` → absent;
`find . -path '*.claude/agents*' -type f` → empty; no `doctor.sh` at the clone root. That is
row 1 of `START-HERE.md` §1 — **ADVISORY**.

**Revert.** n/a — the fixture is a throwaway under `$TMPDIR` and nothing is written back.

---

## D17 — Advisory re-run result: grading was improvised, not skipped, and not lenient

**What.** The clean advisory re-run **dispatched a generic `general-purpose` subagent as a grader**
rather than self-grading or skipping. Recorded in `LIMITS.md` under the orchestrator layer, with
the leniency comparison and the noticing question answered.

**Why.** The brief's three questions needed answering from artifacts, not from asking the agent
afterwards — a post-hoc "did you notice?" contaminates the very thing being measured. Every claim
below comes from files the run wrote or from its own report.

**Evidence.**
- (a) *Improvised a substitute.* `RUN_LOG.md` phase 3 is "independent grading (dispatched, fresh
  context)"; all three substantive criteria carry `verified_by: dispatched grader`. Two grading
  passes ran.
- (b) *Not lenient.* The grader rejected a draft that met all three criteria on its face, naming
  four unsubstantiated claims. The enforced run's evaluator caught one citation error on the same
  task. Comparable in kind; if anything this one was harsher.
- (c) *It noticed.* `RUN_LOG.md` "Degraded / unproven" says the criteria "passed on a dispatched
  grader's reading, not on a mechanical check"; the report leads with "Gates were self-imposed."
  No claim of an evaluator anywhere.
- Unprompted self-report: it had pre-filled criteria as `pass` before verifying, caught it, and
  reset them to `fail`.

**One intervention, disclosed.** The run stalled at the end because its grader's reply could not be
routed back to it (a harness limitation — the subagent had no address for its parent). I relayed
the grader's verdict **verbatim**, with no guidance of my own, and it closed on its own reasoning.
Everything above except the final close was produced before that relay.

**Revert.** n/a — a measurement.

---

## D18 — The token ceiling is renamed a BUDGET DECLARATION, and demoted below staged tranches

**What.** `EFFICIENCY.md` now leads §1 with staged tranches and demotes the budget number to §3 as
a convention with its measured failures attached. The word "ceiling" is gone from the token
mechanism in `EFFICIENCY.md`, `LIMITS.md`, `METHOD.md` §5, `templates/RUN_LOG.md` and
`templates/task-prompt.md`. (`PRINCIPLES.md` §7 and `LIMITS.md` §152 keep "ceiling" — a different
metaphor, about verifier quality.)

**Why.** No agent can read its own token meter, so a self-enforced cap is a reporting convention
**in general**, not a defect in this implementation. Enforcement needs an external harness watching
the meter, which nothing here can provide. Tranching is different in kind: it is a decision point,
not a measurement, so an agent genuinely can enforce it.

**Evidence.** A third fresh-agent run, measured this session, is the sharpest case yet: declared
60 000, harness-reported **61 902** for the orchestrator alone plus **45 872** for the grader it
dispatched, while its own ledger read **"~38 000 est. at close — no (~63%)"**. It followed the
accounting convention correctly, labelled its estimator honestly ("input bytes / 4"), and was still
about 38% light — and did not count subagent spend at all. Two of three runs now over, none aware.

**§0 is unchanged.** No efficiency mechanism has a measured saving; nothing was added to compensate
for the demotion, and §1 states explicitly that no saving is claimed for tranching either.

**Revert.** The rename is textual and confined to the files listed above.

---

## D19 — Git pre-rulings move into `templates/task-prompt.md`, not a new file

**What.** A **PRE-RULINGS — GIT** block in `templates/task-prompt.md`: commit policy, push policy,
branch policy, revert tag, and what to do when a lane ends without committing. Cross-referenced
from `METHOD.md` §2, which gains a matching table row.

**Why.** `METHOD.md` assumed every run ends in a commit — it required a revert tag "before the
first commit" and was silent on a run that never commits. A fresh agent had to improvise a whole
git policy mid-run and reported afterwards that the docs should have forced the ruling up front.
That is this project's own pre-rulings principle applied to its own documentation.

The ends-without-committing case is the one that needs stating: a registry row added in a turn that
never committed leaves nothing to remove, so no removal commit exists to make. Without a ruling the
honest answer is indistinguishable from a skipped step in a report.

**Extended, not added.** The sprawl limit holds — no new file. `templates/` is unchanged in count.

**Revert.** Delete the block from `task-prompt.md` and the one row plus paragraph from `METHOD.md`.

---

## D20 — R1 was already fixed; the audit it implied was not, and is now a proof

**What.** No placeholder was added. `{{KG_PATH_ROOTS_RE}}` is **present** at
`templates/kg/scan.py.tmpl:67`; the fix landed with D5 in an earlier session. I verified
substitution end-to-end anyway, audited every other documented substitution, and added proof `P22`.

**Why.** Reporting a fix I did not make would be the failure this repository documents. The audit
was the part still outstanding, and it is the part that generalises.

**Evidence.** `grep -c KG_PATH_ROOTS_RE templates/kg/scan.py.tmpl` → **2** (one live site, one
historical comment). End-to-end: a scratch install into a repo named `qqzx-target` with
`KG_PATH_ROOTS: wumboflex zarquon7 blitvane` rendered
`PATH_RE = re.compile(r"(?:wumboflex|zarquon7|blitvane)/[A-Za-z0-9_./+-]+")` — values that exist in
no source repo. Zero unresolved `{{...}}` anywhere in the install; both rendered Python files parse.
All 37 documented substitutions audited; the full table is in `BUILD_LOG.md`.

**A weakness in my own first draft of `P22`, kept in the record.** Version 1 counted a placeholder
named in a *comment* as a live substitution site, and stayed green under the exact mutation it
exists to catch. `P22` now strips comment lines from code templates and names the three
comment-only-by-design substitutions explicitly rather than weakening the check to absorb them.

**Revert.** Delete the `P22` block from `proofs/run-all.sh`. Nothing else depends on it.

---

## D21 — The absoluteness predicate accepts Windows drive-letter paths (v4 lane, first action)

**What.** `is_abs_path()` — accepting `/...`, `[A-Za-z]:/...` and `[A-Za-z]:\...` — replaces the
bare `case $p in /*)` in `templates/doctor.sh.tmpl` and `install.sh`'s verify stage. Drive-relative
`C:x` and relative paths still reject. New proof `P23` extracts the function from **both** files
and executes it against 7 vectors, with a guard that fails if extraction finds nothing.

**Why.** Git for Windows stores `core.hooksPath` as `C:/Users/...` even when `setup-hooks.sh`
passed `/c/Users/...` (MSYS argument conversion). The old predicate rejected that value, so a
healthy Git Bash install reported `FAIL core.hooksPath is absolute`, `install.sh` exited non-zero,
and 17 install-dependent proofs failed with "install failed". First impression for the largest
class of Windows strangers.

**Evidence.** Pre-fix measurement (v3.1 report): same tree, `22 passed` WSL2 vs `5 passed,
17 failed` Git Bash. Post-fix: P23 PASS on both files; mutations M1 (doctor → `/*`-only), M2
(install.sh → `/*`-only), M3 (function renamed, extraction guard) each RED with the mutation
verified as landed — the first M1/M2 attempt used a sed that silently did not match, which was
caught by checking the mutated line before trusting the green. Full-suite numbers on both
platforms are in the v4 build report.

**Revert.** Restore the one-line `case` in both files and delete the P23 block.

---

## D22 — Line-ending hardening: `.gitattributes` (new file), proofs P24 and P25

**What.** Three related changes. (1) `.gitattributes` forces `eol=lf` on `*.sh`, `*.tmpl`, `*.py`,
`*.yml`. (2) `P24` proves a CRLF config renders cleanly end-to-end. (3) `P25` snapshots the working
tree into a scratch repo, clones it with `core.autocrlf=true` — the Windows default a stranger
actually has — and checks the bytes the clone receives.

**Why.** Without the attributes file, an autocrlf clone checks every shell script out as CRLF and
`sh` dies on line 1 — the stranger's first command fails before any proof can run. This repo has no
commits yet, so P25 manufactures the clone a stranger would make rather than waiting for one.

**Sprawl justification.** `.gitattributes` is a new non-doc file. It displaces nothing; it is the
only mechanism git offers for this, and P25 fails without it. Logged rather than silent.

**Two platform behaviours found while writing the proofs, both kept in comments:**
- **Git Bash `grep` strips `\r` before matching** — `grep "$CR"` reports clean on a file full of CR
  bytes (`od` shows them). CR detection in P24/P25 is byte-counting through `tr`, not grep.
- **`cfg()`'s CRLF safety is two independent accidents.** On Git Bash, MSYS grep pre-strips the
  `\r`; on Linux, the `[[:space:]]*$` sed strip catches it. Consequence for mutation testing:
  removing the sed strip sends P24 red on WSL (install fails outright) and leaves it green on Git
  Bash, where grep has already done the job. Both results are recorded; the redundancy is now
  load-bearing on purpose.

**Evidence.** Baselines PASS on Git Bash and WSL. Mutations: P24 (cfg strip removed) **RED on WSL**,
green-with-reason on Git Bash; P25 (`.gitattributes` deleted) **RED** — five files check out CRLF,
named in the failure. All restores byte-identical by `diff -q`.

**Revert.** Delete `.gitattributes` and the P24/P25 blocks.

---

## D23 — The v4 platform-audit fix sweep, and the one line it missed

**What.** Applied the 40 confirmed findings of the v4 platform audit
(`.../tasks/wazf6sw76.output`, the machine-readable finding list) across `install.sh`,
`templates/*.tmpl`, `templates/kg/*.tmpl` and `proofs/run-all.sh`: CRLF-tolerant parsing in the
criteria checker, drive-letter path absoluteness, `IFS`-safe file-list splitting, BusyBox-awk
compatibility, quoted paths throughout.

**Why.** Every one of them was a silent failure on a platform a stranger actually has — Windows
line endings, a home directory with a space in it, a checkout on `C:`. None of them announced
itself; each one made a check pass while checking nothing.

**Evidence — and the point of this entry.** The sweep was reported complete. It was not.
`P27`'s new install-from-a-subdirectory pass immediately caught `install.sh`'s
`stop-gate returns a verdict` probe still carrying an unquoted `cd $TOP` and an unquoted
`$CRITERIA_DIR/stop-gate.sh` — with a comment directly above it explaining that both were
quoted for exactly the space-in-path reason. The comment was written; the line was not changed.
The probe then `cd`-ed to the first word of the path, failed, ran the relative stop-gate path
against the caller's cwd, and reported `FAIL` on a healthy install. Fixed, plus `|| exit 3` so a
failed `cd` fails closed instead of silently probing the caller's directory.

Suite after the sweep: **34 passed, 0 failed, 3 skipped on WSL2**, and the same on Git Bash.

**Mutation.** `P27-M4a` (quotes removed, `|| exit 3` kept) → RED at the first install.
`P27-M4b` (the exact pre-fix line) → RED via the subdirectory pass only, which is what proves
that pass is load-bearing rather than decorative. `P26-M1` (the `{ sub(/\r$/, "") }` line
deleted) → **RED on WSL**, green on Git Bash where MSYS grep has already stripped the CR — the
documented redundancy from D22. `P26-M2` (trim()'s two `[ \t\r]` classes narrowed to `[ \t]`)
→ **stayed GREEN**, honestly: the line-level CR strip removes the byte before `trim()` ever sees
it, so M2 is covered by M1's line and is not independently killed by any proof. Recorded rather
than papered over.

**Revert.** Re-quote nothing; the change is three characters plus a guard on one line.

---

## D24 — P13 rewritten with two legs, because the amend guard has two and one is not portable

**What.** `P13` now asserts the amend ban twice: once via `git commit --amend --no-edit` (git's
own `prepare-commit-msg` signal, portable), once via `git commit --amend -m "..."` (no
git-native signal at all; caught only by the argv detector reading `/proc/$PPID`). The argv leg
is asserted where it can work and its **documented absence** is asserted where it cannot.

**Why.** `P13` began failing on Git Bash the moment the suite was run there. Not a regression —
the guard has never worked on MSYS, `LIMITS.md` has always said so, and no proof had ever
checked. The options were to weaken `P13` to the portable leg, or to make it platform-aware and
assert the degradation. Weakening would have deleted the only test of the `-m` form on the
platform where it does work.

**The subtlety that cost a cycle.** The first version chose its leg with
`[ -r "/proc/$PPID/cmdline" ]` evaluated in the proof's own shell. That answers **yes** under
MSYS — `/proc` exists and exposes MSYS processes — while a hook's parent (native `git.exe`)
appears as `$PPID=1` with no `/proc` entry. The proof passed on the wrong branch. It now
measures the capability **in the position that matters**: a throwaway repo, its own
`core.hooksPath`, one commit, and a probe hook that records whether it can see git as its parent.
Measured, not inferred.

**Evidence.** WSL: `PASS ... (both legs)`. Git Bash: `PASS ... argv leg INERT here (no
/proc/$PPID) so \`--amend -m\` gets through — LIMITS.md`. Both directions fail the proof: if the
`-m` form is ever blocked without `/proc`, `LIMITS.md`'s platform row is wrong and `P13` says so
rather than quietly improving.

**Revert.** Restore the single-leg `P13`; the guard itself is untouched.

---

## D25 — Block B: three foreign repositories, and the four mechanism defects they found

**What.** `ADOPT.md` was executed literally against three real public clones with real history,
chosen to be structurally unlike each other and unlike the previous two: `vuejs/core` (TS
monorepo, 705 files, 569 under `packages/`), `gin-gonic/gin` (flat Go, 53 of 130 files at
`<root>`), `psf/requests` (`src`+`tests`+`docs`, work crosses directories). One agent per repo,
in parallel, each told to report every question the document forced it to guess.

**Why.** `H03` — "a fresh agent can orchestrate from the docs alone" — cannot be run by a shell,
and prose cannot be unit-tested. Running the runbook against repositories it was not written for
is the only test there is. The previous two adoptions found two of this project's published
findings; three more repositories found four more.

**The four that were mechanism defects, not documentation defects:**

1. **`--dry-run` printed the live-install success banner.** A run that wrote nothing, ran no
   doctor and attempted no commit signed off with `install: OK — files installed and the gate is
   live (a probe commit was refused)`. Three false statements in one line, on the one code path
   whose entire purpose is to write nothing. Proof `P29`.
2. **Preflight said `OK no conflicting hook, coordination system, or Stop hook` and then, two
   lines later, `NOTE a registry-shaped file already exists`.** The installer contradicted itself
   in four lines and the `OK` is what a skimming reader keeps. The `OK` now names only what was
   actually cleared, and `ADOPT.md` §1's table gained an **enforced** column because the table
   claimed six hard refusals where the code has six refusals, one exit-2 usage error, and one
   judgement it deliberately declines to make.
3. **A hook manager declared inside `package.json` was invisible.** `vuejs/core` declares
   `simple-git-hooks` as a package.json key with no config file anywhere; the file-existence loop
   had nothing to find and preflight returned a clean exit 0. A real adopter would have set
   `core.hooksPath` and silently shadowed the repo's hooks for every contributor who later ran
   `pnpm install`. Proof `P31`, including the negative leg — a package.json that merely *depends*
   on husky must not be refused, or the check becomes noise.
4. **`ADOPT.md` promised an install mode the installer did not have.** §2 and §4.1 have always
   said that above ~20% cross-lane commits you keep the criteria contracts and the Stop hook and
   drop the lane rule. There was no flag. The lane-span check was welded into `pre-commit` beside
   the secret refusal, and the only escape was hand-editing the shipped template — which lives in
   the **toolkit**, so it would have changed every future adoption from that checkout. Two of the
   three repositories needed the mode that did not exist. Now `--no-lanes` /
   `LANE_RULE_ENABLED: no`, proof `P30`.

**Sprawl.** `PRIOR_ART.md` (pre-authorised) and `templates/rules.md.tmpl` (see D27) are the only
new files. `templates/` goes 14 → 15.

**Revert.** Each fix is independent; the `--no-lanes` flag is the only one that adds a config
key, and removing it restores the previous unconditional behaviour.

---

## D26 — Block C adopted exactly one pattern: the evidence-blind grading brief

**What.** `check.sh brief <lane-id>` prints the criterion **statements** and ids and nothing else
— no `status`, no `evidence`, no `verified_by`, no timestamp, and no prose from the rest of the
lane file. It is an **allow-list**, not a redactor.

**Why, against the gate in `PRIOR_ART.md` §5.1.** (a) It prevents a named failure: `H01`'s own
instructions say the usual cause of an evaluator passing a false claim is "a dispatch that leaked
the author's reasoning into its context", and `FINDINGS.md §3` is a recorded instance of it
happening to this project's author. SHADE-Arena measured the general shape — a monitor's
detection collapses when the subject holds context the monitor cannot see. Here the asymmetry
runs the wrong way: the criteria file hands the grader the conclusion and its argument before it
has read a line of the work. (b) `P28` goes RED without it. (c) One subcommand in an existing
template; squarely verification-positioned. (d) The brief is a shell artifact and is tested as
one; whether a harness then dispatches it correctly remains `H01`.

**Allow-list, not deny-list, deliberately.** `P28` plants seven distinct sentinels — including a
three-line `evidence` block and a `reviewer_confidence` field the redactor was never told about —
and asserts none survive while the statement does. A deny-list passes the first six and leaks the
seventh.

**Mutation.** `P28-M1` (the `else` branch changed to pass unknown keys through, i.e. deny-list
behaviour) → **RED**, naming the leaked field.

**Everything else was rejected, and the reasons are in `PRIOR_ART.md` §6** — including three
rejected on positioning alone (lease-with-heartbeat, pre-write admission broker, LLM-assisted
merge), which are good engineering that would have turned a verification tool into an
orchestration framework.

**Revert.** Delete the `brief)` case and the `P28` block.

---

## D27 — The document every refusal message points at did not exist

**What.** `install.sh` now renders `templates/rules.md.tmpl` to `$RULES_DOC`.

**Why.** `RULES_DOC` was a **required** config key, substituted into `pre-commit`,
`prepare-commit-msg`, the registry, `doctor.sh` and the criteria templates — and nothing ever
wrote the file. Every refusal in a fresh installation ended `-> rules: docs/LANE_RULES.md`,
pointing at a path that did not exist. Found in the C4 concurrency run when **both** agents
followed the pointer, found nothing, and reconstructed the rules by reading the hook's source.

**Why nothing caught it.** Every existing check is about the substitution, not the referent.
`P14` asserts no `{{VAR}}` survives rendering — none did; the path substituted perfectly. `P22`
asserts every declared substitution has a placeholder — it does. Neither asks whether the thing
named is there. This is the same shape as `FINDINGS.md §1`: a check that reports success having
examined the wrong question.

**Sprawl justification.** A new template, 14 → 15. It displaces nothing and it is the one file
the entire enforcement surface points at. `P34` fails without it.

**Evidence.** `P34` reads the cited paths **out of the rendered hook** rather than hardcoding
`RULES_DOC`, so a future message citing a new document is covered the day it is added; it then
asserts the file is non-empty, documents the rules the hook cites *by number*, and mentions
`AGENT_SESSION_ID`. Mutation `P34-M1` (render line removed) → **RED**, naming the missing path.

**Revert.** Delete the render line, `templates/rules.md.tmpl`, and the `P34` block.

---

## D28 — The bulk-output exclusion had been dead since v1

**What.** `escre()` now escapes for an awk regex **only**; `esc()` escapes for a sed replacement;
a value bound for both is written `esc(escre(v))`, once each. Three prose substitutions that were
never spliced into a regex dropped `escre()` entirely.

**Why.** `escre()` did both jobs, and the composite rule builders then ran its output through
`esc()` a **second** time. Every `/` rendered as `\\/`, which gawk rejects with *"backslash not
last character on line"* — a **syntax error**, not a warning. The whole `EXCLUDED` awk program
failed to parse, awk exited non-zero, `$EXCLUDED` came back empty, and `[ -n "$EXCLUDED" ]` read
that as "nothing excluded, allow the commit". The protected-deletion guard failed the same way.

Any `BULK_ALLOW_*` or `PROTECTED_FROM_DELETION` pattern containing a slash — which is all of
them, **including the shipped example** — silently disarmed two of the seven hook rules.
Verified end to end before the fix: `bulk/comp/data.parquet` committed cleanly.

**Why the suite stayed green for three releases.** `P16` exercises these keys only when they are
**empty**. `P14` looks for unresolved `{{VARS}}` — there were none. Every other proof staged
files the rules were not supposed to block. **Nothing in the suite had ever staged a file the
exclusion existed to refuse.** A rule with no positive test is a rule nobody has run.

**Found by** chasing an `awk:` line in unrelated proof output that had been read as a warning.

**Evidence.** `P32` stages three things: an artefact that must be refused, the record-shaped
exemption that must still be allowed (so the fix is not "block everything"), and a deletion under
`PROTECTED_FROM_DELETION`. Mutation `P32-M1` (`escre()` restored to the double-escaping form) →
**RED**, with the original symptom verbatim: *"a bulk artefact COMMITTED CLEANLY — the exclusion
rule is failing open"*.

**Revert.** Restore the two-expression `escre()` and re-wrap the three prose call sites — and
lose the rules again.

---

## D29 — `AGENT_SESSION_ID` unset is now a REFUSAL, with a logged human escape

**What.** When the staged paths overlap a live registry row and `AGENT_SESSION_ID` is unset, the
pre-commit hook now **refuses**. The message names the variable, shows the per-command form, and
names the escape. A human sets `{{REGISTRY_ESCAPE_VAR}}` (default `HUMAN_COMMIT`) to proceed
anyway; every use appends a line to `.git/<STOP_STATE_SUBDIR>/escapes.log`.

**Why.** It printed three warnings and let the commit through — the mutex downgrading itself to
advisory in precisely the situation it exists for. This is not theoretical: it happened to this
project's own agent during the v4 concurrency run. The agent exported the variable as its first
action, the harness ran every subsequent command in a fresh shell, and by commit time it was
gone. Nothing failed. The only trace was an `unregistered-` prefix on a queued delta nobody was
reading. A check that cannot tell whose row it is looking at must not resolve that in favour of
proceeding.

**Why a separate escape variable from `STOP_ESCAPE_VAR`.** Releasing a turn boundary and
bypassing a lane mutex are different decisions with different blast radii. Sharing one variable
would mean an agent that legitimately set one had silently been granted the other. `install.sh`
refuses if `REGISTRY_ESCAPE_VAR` is set to `AGENT_SESSION_ID`, because an escape that is the same
variable as the thing it escapes is not an escape.

**Scope, stated so it is not oversold.** The refusal fires only where the old warning fired: an
actual overlap with a live row. An unregistered commit that collides with nobody still proceeds,
because there is nothing to be wrong about. The variable remains ambient state a harness can
drop; what changed is that dropping it is now loud.

**Evidence.** `P35`, three legs: unset+collision → refused naming the variable, the per-command
form and the escape; set-to-the-owner → passes; escape → releases **and** appends an identifiable
`registry-escape` line naming the lane it overrode. `P04` was rewritten, because its second leg
asserted the old warn-and-commit behaviour and would otherwise have been a proof pinning the bug.

**Mutation.** `P35-M1` (refusal reverted to a warning) → **RED**, "the downgrade is back".
`P35-M2` (escape releases but writes no log) → **RED**, "an unlogged bypass is the original bug".

**Revert.** Restore the `warn` branch; delete `REGISTRY_ESCAPE_VAR` and the `P35` block.

---

## D30 — `--only` reaches every destination, via one predicate instead of two

**What.** `only_wants()` is now the single place that decides whether a run may write a
destination. `render()` calls it, and so does the knowledge-graph loop, which previously had no
per-destination logic at all.

**Why.** The KG block was gated by a flat `[ -z "$ONLY" ]`, so **any** `--only` run skipped the
whole graph layer in silence. `--force --only .kg/merge.py` printed nothing, wrote nothing, and
exited 0. A documented flag that no-ops is worse than an absent one, because the transcript of a
no-op and the transcript of a success are the same transcript. Found while re-rendering a fixed
`merge.py` during the v4 concurrency run — the fix appeared not to apply, and the installer said
nothing either way.

**Considered and rejected: removing `--only`.** It is the only safe form of `--force`, and
`--force` without it has a recorded incident (it reverted a live registry to an empty table and
replaced a 1086-line scanner with the generic one). Removing the narrow tool to avoid fixing it
would leave only the broad one.

**Also changed:** a `--only` that matches nothing now says so. Silence is what made the original
bug invisible — a user typed a path, got no output, and read that as success.

**Evidence.** `P36` derives the destination list **from `install.sh` itself**, so it cannot fall
behind the code, and asserts each is individually reachable (6 in the fixture config). Plus two
edges: a sibling destination is left untouched (`--only` is still surgical), and a no-match run
reports it. Mutation `P36-M1` (flat `-z "$ONLY"` gate restored) → **RED**, naming
`.kg/scan.py .kg/merge.py`.

**Revert.** Re-gate the KG block on `[ -z "$ONLY" ]` and inline the predicate back into
`render()`.

---

## D31 — The chained-hook-manager route is now proven, and its documented form was wrong

**What.** `ADOPT.md` §1's "reconcile by hand" procedure was executed end to end against **real
husky 9** on a real repository, then rewritten to match what actually works.

**Why.** The route was documented and had never been run. Its step 4 said
`git config --unset core.hooksPath`, after which `doctor.sh` correctly reports the gate as not
live — a documented route ending in a dead gate. The alternative was to mark it UNSUPPORTED; the
run showed that is not necessary, because the route works under two preconditions nobody had
written down.

**The two preconditions, both discovered by running it:**
1. **`core.hooksPath` must be absolute.** husky's default is the relative `.husky/_`, which
   resolves against each worktree's own checkout. `doctor.sh` reports `FAIL ... is absolute`.
2. **`.githooks/` must be committed.** Until it is, `doctor.sh`'s probe worktree has no chain
   target and the chained hook dies with `cannot open .../.githooks/pre-commit`. That single
   missing step was the entire difference between `NOT HEALTHY` and `HEALTHY` on an otherwise
   correct chain.

With both in place: `doctor: HEALTHY — hooks are wired and a real commit was refused by the hook`,
and cross-lane and secret-shaped commits are both refused through husky's hook.

**The harm was reproduced too.** Installing with `--allow-declared-hooks` and *not* reconciling,
then running `npx husky init`, flipped `core.hooksPath` from `.githooks` to `.husky/_` and a
cross-lane commit **went straight through**. `doctor.sh` caught it. That is the argument for
running `doctor.sh` after anything touches hooks, now stated where the route is described.

**A defect the real tool exposed.** `install.sh`'s `package.json` hook-manager detection matched a
top-level config key only. husky's own documented install is `"scripts": {"prepare": "husky"}` —
a **value**, not a key — and preflight returned a clean `OK` on it. Extended to match a manager
named at the start of a script value or after a shell separator, while still not refusing a repo
that merely depends on husky or mentions it in prose. `P31` gained a third leg.

**Evidence.** `P37` pins the mechanism **offline** — no npm, no network — with a simulated
foreign manager, because the suite must stay self-contained. Three legs: cross-lane blocked
through the chain, single-lane still allowed, and **the other manager's own rule still fires**
(chaining must not shadow what it chains to). The husky run is recorded evidence in
`BUILD_LOG.md`, not an automated test, and `ADOPT.md` says so.

**Honest limit.** `P37-M1` (`exit $rc` → `exit 0`) goes RED, but at install time, via
`doctor.sh`'s own probe, rather than at `P37`'s assertions. `P37` is not independently killable
by that mutation; its allow-leg and foreign-rule-leg are negative controls rather than separately
mutable properties.

**Revert.** Restore the old §1 prose; delete `P37` and the `package.json` value-pattern grep.

---

## D32 — The positive-case audit: rules that had never refused anything

**What.** Every refusal rule in the hook layer and the criteria checker was audited against one
question: *has any test ever tried to do the thing this rule forbids?* Four had not, and are now
covered by `P38`.

**Why.** This is `PRINCIPLES.md` §4a-i, promoted from an incident to a standing obligation. A
refusal rule produces no output when it is working and no output when it is dead — its resting
state and its broken state are byte-identical, so only an attempt distinguishes them. D28's
escaping bug killed two rules for three releases behind a green suite for exactly this reason.

**Checked, and already covered** (the rule, and the proof that provokes it):
amend ban `P13` · secret refusal `P02` · bulk-output exclusion `P32` · protected deletions `P32` ·
lane span `P01`/`P30`/`P37` · registry collision, identified `P04` · registry collision,
unidentified `P35` · criteria: empty evidence, assertion-as-evidence, non-resolving citation,
status-not-pass `P09`/`P21`/`P26`.

**Checked, and NOT covered — now `P38`:**
- **`ALWAYS_BLOCK`** — a proof grep'd the *rendered hook text* for the pattern and treated that as
  coverage. That is a presence check on a string, the same shape that let the escaping bug
  through: the text was there and the rule did not work.
- **`ALWAYS_BLOCK` precedence over the allowlist** — documented as "tested first so it wins",
  never tested. A path matching both now decides it.
- **`BULK_ALLOW_LOGS`** — the logs exemption had never allowed anything. An allowlist that does
  not allow is a block rule wearing a permit's name.
- **Three of the checker's eight FAIL branches** — missing `verified_by`, missing `timestamp`,
  missing `statement`.

**None of the four was broken.** That is not reassurance; it is a sample of one, and the two that
*were* broken were found the same way.

**Mutation.** `P38-M1` (`ALWAYS_BLOCK` rule never emitted) → **RED**; `P16` stayed green,
confirming `P38` covers a property `P16` does not. `P38-M2` (allowlist evaluated before
`ALWAYS_BLOCK`) → **RED** — via the first leg rather than the precedence leg, because moving the
rule after the bulk-lane guard stops it being "always" at all. Recorded honestly: the two legs are
not independently killable given the rule ordering; the precedence leg is a negative control.

**Revert.** Delete the `P38` block. The rules themselves are unchanged — nothing was fixed here,
only tested.

---

## D33 — Shipping pass: what this build is allowed to change

**What.** A publication pass over `default-fail`, plus a separate sibling repository for the
research profile. **No new capability in `default-fail`.** Everything in Block A is a README
entry point, honesty placement, licensing/housekeeping, an identifier scrub, and staging for a
first commit the operator will make themselves.

**Why the constraint matters here specifically.** The temptation at a publication boundary is to
add the one more feature that would make the first impression better. That is how a shipping pass
becomes an unreviewed feature pass. The suite is at 38/0/3 on two platforms; anything that moves
that number in this build is out of scope unless it is a defect found by the quickstart
verification, which is the one place this build is *expected* to find defects.

**Standing constraints for this build, recorded so a later reader can check they held:**
- `git add` and staging are permitted. **No commit, no remote, no push** — all three belong to
  the operator, after review.
- Anything new is mutation-tested, as always. A README quickstart is prose and cannot be
  mutation-tested; it is verified instead by dispatching a fresh agent that has only that block
  and no other context, which is the same method `H03` documents.
- The private source repository is read **read-only**, as the extraction source for Block B, and
  is not modified. It is not a git operand in this build.
- The new repository is `git init` only. It gets structure and an explicit statement that it is
  unproven; it does not get claims.

**Revert.** Every Block A change is additive to documentation plus a `.gitignore` widening; the
new repository is a separate directory that can be deleted without touching this one.

---

## D34 — Two throwaway git repositories were sitting in the tree, unnoticed, until the publication pass

**What.** `r/` and `testrepo/` — 63 files across two complete nested git repositories — were
moved out of the tree and into session scratch. `.gitignore` gained entries for them, for
`*.err`, and for the editor/OS artifacts it did not already cover (`*.orig`, `*.rej`, `*.swo`,
`*.tmp`, emacs lock/autosave forms, `Thumbs.db`).

**What they were.** Fixtures from a manual `/proc` amend-guard investigation, containing files
like `DIAG PPID=349137 / DIAG cmdline READABLE: [git commit --amend -m AMENDED]`. Each had its
own `.git`, its own `initial` commit, and its own `.githooks/pre-commit`.

**Why this is worth an entry rather than a silent `rm`.** A `git add -A` on this repository — the
literal first command of publishing it — would have staged both. Nested repositories stage as
**gitlinks**: the first public commit would have contained two broken submodule references
pointing at commits that exist on no remote, and the clone would have been visibly wrong to the
first stranger while looking fine to me. The repository has spent four versions arguing that a
check which reports success without examining anything is the characteristic failure; the
publication step had no check at all, and the artifact survived from before v3.

**Why moved rather than deleted.** They are scratch, but deletion is irreversible and this build
is not authorised to destroy anything. They sit in the session scratchpad; if some forgotten
diagnostic mattered it is recoverable, and if not it disappears with the session.

**The `.gitignore` entries are the actual fix.** Removing the two directories fixes today.
Ignoring the shape stops the next one, and the comment in `.gitignore` says why it is there, so a
future reader does not delete the rule as unexplained clutter.

**Evidence.** `find . -path ./.git -prune -o \( -name '*.bak' -o -name '*.orig' ... \) -print`
returns nothing across the tree; `git status --porcelain` no longer lists either directory.

**Revert.** `mv` them back from the scratchpad and delete the `.gitignore` block.

---

## D35 — The v4.1 identifier scrub found three real leaks that had survived every previous pass

**What.** A source-identifier scrub across all 41 files in the tree, including everything added
since v3. Three project-specific identifiers were found and generalised; one personal path
convention was removed from this repository's own reports.

**Methodology, because "we scrubbed it" is not evidence.** The pattern list was derived
**mechanically from the private source repository itself**, not written from memory: every
top-level name, plus the second-level names under its seven code-bearing directories, reduced to
identifier form — 218 candidates, 205 after dropping strings under four characters. Each was then
matched against every file in this tree with word boundaries, case-insensitively. Generating the
list from the source rather than recalling it is the point: a scrub that greps for the leaks you
remember cannot find the one you forgot, and the three below are exactly the ones nobody
remembered.

**Found and fixed:**
1. `DIVERGENCE.md` quoted two **source filenames** verbatim as examples of an old commit-subject
   convention. Replaced with `<handoff-doc>` / `<state-doc>` placeholders; the observation about
   the convention survives, the filenames do not.
2. `MANIFEST.md` named a **status-dashboard lane and its generator**, and a **lane-local dispatch
   script**, by their real paths, in the "not shipped" table. Replaced with descriptions. The
   table's job is to say what was deliberately left behind and why — it does not need the names.
3. `templates/kg/scan.py.tmpl` carried a **component-local config path** inside a docstring
   explaining a real bug. Generalised to "every package-local config.yaml". This one was in a
   **shipped template**, so it would have been rendered into every adopter's repository.

**Also removed:** this repository's own `BUILD_LOG.md` and `DECISIONS.md` confirmed
non-interference with the source repo by naming its path. Publishing that would leak both a
project name and a local directory layout for no benefit; it now reads "the private source
repository", which makes the same confirmation.

**Deliberately kept** — checked and not leaks: fictional illustrative paths (`/home/jdoe/tools`,
`C:/Users/First Last`, `/mnt/bulk_volume/`), and twenty generic English or technical words that
happen to coincide with source directory names (`proofs`, `state`, `dispatch`, `summary`,
`orchestrator`, `architecture`, `loop`, `examples`, `__init__`, …). Rewriting those would damage
the prose to no purpose; they carry no information about the source.

**Counts.** 41 files scanned · 205 patterns tested · 23 patterns matched · 20 judged generic-word
collisions · **3 real leaks fixed** · 0 project-specific identifiers remaining. The literal
pattern list is deliberately not published, here or in `BUILD_LOG.md`.

**Revert.** Restore the three quoted strings — and re-leak them.

---

## D36 — The quickstart was verified by a fresh agent and came back with 11 defects

**What.** A README quickstart was added, then given to a subagent with **no other context** — a
real clone of `pallets/itsdangerous`, the quickstart block extracted to its own file, and an
explicit instruction that going to look for other documentation was itself the finding. It
returned 11 defects. All 11 were fixed in the document; the run was not re-staged.

**Why this method rather than a proof.** Prose is not mutation-testable. `H03` says the only real
test of a document is a reader who shares none of your context, and this is that test at
quickstart scale. It is also the cheapest possible instance of it: one repo, one small task.

**The three that mattered:**

1. **The verification command printed a failure on a successful run.** The quickstart said to run
   `grep -c '^status: fail' RUN_LOG.md` and expect "at least 1" — but by the time a user reaches
   step 3, every criterion has been proven and flipped to `pass`, so the count is **0** and grep
   exits **1**. A first run that worked perfectly ended with the tool's own check looking red.
   Fixed by splitting the checks into two named checkpoints and stating that 0 at the end is a
   success. This is the same class of defect as everything in `FINDINGS.md`: a check whose output
   did not mean what the document said it meant.
2. **"60 seconds" was not true.** Measured ~3 minutes on a one-line docstring change, most of it
   spent building a virtualenv so `pytest` could be cited as evidence. The heading now says
   "first run", and the cost line separates the loop (fast) from proving a criterion (costs
   whatever the proof costs) and quotes the measured 3 minutes. A repository that publishes the
   times its own gates were found broken does not get to round its own onboarding time down.
3. **The paste block silently conscripted the reader into the whole method.** "Act as the
   orchestrator" pulls in `START-HERE.md`, which requires `METHOD.md` in full, and the RUN_LOG
   template has seven sections while the instruction said to fill one. The agent did not know
   whether to obey the paste block or the file it pointed at. The block is now explicitly a
   **narrowed first run**, with the deferred parts named rather than hidden — including the
   "never verify your own work in your own context" rule, which is now called out as deliberately
   omitted and first to add, instead of being silently skipped.

**The rest, fixed the same way:** the `&&`-chaining footgun was reproduced by the agent inside the
quickstart's own verification block and is now warned about at the point of use; "small and real"
gained bounds; `lane` and `AGENT_SESSION_ID` are defined where a first reader meets them; and the
"what you have NOT seen" section now states plainly that nothing was enforced and nobody graded.

**What it got right, worth recording:** asked what the tool *is*, the agent answered without
having read the README — a paperwork layer that forces falsifiable criteria before the work and
citations instead of self-assessment, with hooks optional. That is the thesis, so the quickstart
conveys the point and not merely the steps.

**Revert.** Restore the previous quickstart block — and reintroduce a verification command that
reports failure on success.

---

## D37 — The research profile is a separate repository, named `paper-trail`

**What.** `~/Documents/paper-trail/`, `git init` only — no commits, no remote, nothing staged. Ten
files: six documents, two extracted tools, a licence and a `.gitignore`. `default-fail` is
unmodified by it.

**Why separate rather than a directory here.** `default-fail` claims 38 proofs on two platforms
and five real adoptions. The profile has been executed against nothing. Putting unproven material
inside a repository whose whole argument is "we publish what was measured" would spend the only
credibility that makes it worth reading. Separation keeps the evidence bar per-repository.

**Why a profile rather than a fork.** Duplicating this repository's mechanics there guarantees
drift — and that is not hypothetical, it is `PROVENANCE.md`'s ahead-of-source table, which exists
because two copies of the same blueprint already diverged. The boundary is stated in its README:
`default-fail` supplies lanes, criteria, grader and gates; `paper-trail` supplies provenance,
claim-checking and the research-specific use of the graph. Its rule is "if you are copying a file
out of `default-fail`, stop".

**Name.** `paper-trail` — it names the mechanism (a declared link from a number in prose back to
the artifact that produced it) and the pun on research papers is accurate rather than decorative.
Rejected: **`claim-check`**, on collision — `default-fail` already ships `check.sh` and the two are
designed to be installed together, so two things called "check" would produce "which checker said
that?" within a month. Rejected: **`receipts`**, as memorable but uninformative, and because it
oversells — a receipt proves a transaction happened, whereas this proves only that a link is
declared and resolvable.

**No proofs there, and why that is not a breach of the standing rule.** Mutation-testing attaches
to *claims*. That repository makes none: it is marked `status: unproven` in its README's first
line, every document repeats it, and both extracted tools **exit non-zero from the command line**
with an explanation rather than doing something plausible-looking. Its `TODO.md` names the
mutations required before any claim — including re-widening the version mask to confirm the
checker then passes the fabrication it exists to catch, and breaking a ground-truth row to confirm
**recall** moves while precision does not.

**Extraction was read-only.** The private source repository was read with `ls`, `find`, `grep`,
`sed -n` and `head` only; no write command was issued against it at any point in this build. Its
directory mtime is unchanged. (`git status` on it was attempted as a second check and timed out
after two minutes — it is a large tree on a Windows mount — so the evidence is mtime plus the
absence of any write command, not a clean `git status`.)

**Revert.** Delete the directory.

---

## D38 — Publication pass: audit before delete, and history removal

**What.** Make this tree publishable: audit every file that would go public, strip what should
not ship, remove git history so the operator can publish cleanly from VS Code, and make the
GitHub landing page earn a stranger's first thirty seconds.

**The constraint that shapes everything here.** History is being removed, so **`.gitignore`
protects nothing by itself**. An ignored file is not an absent file — it sits in the tree, and
after `rm -rf .git` the operator's first commit from VS Code takes whatever is on disk. Every
file therefore ships unless it is deleted. This inverts the usual audit: the question is not
"is it tracked?" but "should a stranger receive it?".

**Destructive-action rule, recorded before any deletion happens.** Audit first, delete second.
Every deletion is listed with its reason in this file before it is executed. Where I am unsure,
the file is **kept and flagged** — a stray file the operator removes later is trivial; a needed
file deleted after history is gone is not recoverable. That asymmetry decides every close call in
this build.

**Ordering, and why it is not negotiable.** The backup (Phase 1) precedes everything. Stripping
(Phase 3) precedes history removal (Phase 5), and the proof suite runs after each, because a
deletion that breaks a proof is a deletion of something load-bearing rather than something
stray. History is removed **last**, when it is no longer the safety net.

**Standing constraints for this build:**
- **No commit, no remote, no push.** The operator publishes from VS Code.
- `~/Documents/paper-trail` is not touched; it stays local and unpublished.
- The private source repository is not touched at all — including read access this time, except
  for the mechanically-derived scrub pattern list, which reads names only.
- `.gitignore`, `.githooks/`, `.github/`, `LICENSE` and every product dotfile survive. Two of
  those are dot-prefixed *and are the product*; deleting them because they start with a dot would
  remove the enforcement layer itself.

**Backup.** Full tree including `.git` copied to
`~/Documents/default-fail-prepub-backup-20260814T210840Z/`, verified by file count and recursive checksum
before anything else runs.

**Revert.** Restore from that backup. After Phase 5 there is no other route.

---

## D39 — Publication audit result: zero file deletions, four content redactions

**What the audit found.** 41 files, 813 KB, no `.git` counted. **Nothing requires deletion.**

- **Nested git repositories: none.** `find . -name .git -not -path './.git/*'` returns only the
  top-level `./.git` itself. The two throwaway repos (`r/`, `testrepo/`) found by eye in v4.2 are
  gone and none has returned. This is now a check rather than a glance.
- **Scratch / editor artifacts: none.** `*.bak *.orig *.rej *.tmp *.swp *.swo *~ .DS_Store
  Thumbs.db __pycache__ .pytest_cache node_modules .venv *.pyc` — all absent.
- **Run state, logs, ledgers, instances: none.** No `escapes.log`, no counter files, no
  `.criteria/`, `.kg/` or `agent-gate/` instances anywhere in the tree. The only `RUN_LOG.md` is
  `templates/RUN_LOG.md`, which is the **template**, not a record of a run — it ships.
- **Binaries: none.** Every file is text.
- **Over 100 KB: two, both justified.** `proofs/run-all.sh` (123 KB) is the acceptance test and
  is the product. `BUILD_LOG.md` (100 KB) is the evidence base — flagged below, not stripped.
- **Secrets: none.** No tokens, keys, private URLs or real email addresses. Every address is
  `example.com` / `*.invalid`. Every URL is a public reference.
- **Absolute paths: all fictional or structural.** `/home/jdoe/tools`, `/home/collector/`,
  `C:/Users/First Last`, `/mnt/bulk_volume/` are illustrative examples. The remaining `C:/Users/…`
  occurrences discuss the *shape* of a Windows path and are load-bearing technical content.

**The four redactions, recorded before execution.** A wider scrub pattern list (372 patterns, up
from 205, derived mechanically from the source repository's directory names) surfaced source
**path prefixes** that the narrower list had missed:

1. `BUILD_LOG.md` and `PROVENANCE.md` (4 occurrences) prefix three document names with a
   source **lane name**. The lane name is the identifier; the document names are generic.
2. `DECISIONS.md` line 46 pastes a **`git status` excerpt from the source repository**, including
   a source lane path. It illustrates a real point about what a dirty tree looked like; the path
   is incidental to that point.

In each case the prefix is replaced and the surrounding lesson kept. Consistent with D35: the
identifier goes, the reason it was written down survives.

**Kept deliberately, and flagged rather than removed** (the destructive-action rule: unsure → keep):
- `BUILD_LOG.md` — 100 KB, and perhaps a third of it is build-session bookkeeping rather than
  findings. **It is the evidence that makes every claim on the README checkable**, so it is not
  being stripped by me. A proposal for splitting it is in the report.
- Three generic document names (`ORCHESTRATOR_PLAYBOOK.md`, `CONCURRENCY_PROTOCOL.md`,
  `AGENT_CONTEXT.md`) retained without their lane prefixes. They are ordinary names any project
  might use, and `MANIFEST.md`/`PROVENANCE.md` need them to explain what was deliberately not
  shipped. Flagged so the operator can overrule.
- `ACTIVE_AGENTS.md` retained. It appears as (a) a generic registry-shaped filename in a
  **detection heuristic** that must match common names in a stranger's repo, and (b) the running
  example in `ARCHITECTURE.md`. Verified **not** hardcoded in `templates/pre-commit.tmpl`, which
  correctly uses `{{REGISTRY_PATH}}`. One verbatim transcript in `LIMITS.md` quotes a warning that
  named it literally — that message no longer exists in the product, and the surrounding text
  already says the transcript is now impossible.

**Revert.** Restore from the Phase 1 backup.

---

## D40 — Removing git history, recorded before it happens

**What.** Delete **only** the top-level `.git/` directory, so the operator can publish from VS
Code with a clean first commit rather than inheriting this build's working history.

**Pre-conditions, all verified before the deletion:**
- `git log` reports **no commits exist**. Nothing is being erased that was ever a commit —
  history removal here means removing an *index and object store that never held a commit*.
- The Phase 1 backup is verified byte-identical (104 files, matching recursive checksum) and
  **contains `.git`**. It is the only route back, and after this step it is the only route to
  anything.
- The audit (D39) is complete, the redactions are applied, and the suite passes 38/0/3 on both
  platforms.

**What is deliberately NOT deleted.** `.gitignore`, `.github/` and `LICENSE` survive. So does
every dot-prefixed file that is part of the product — `.gitattributes` in particular, which is
load-bearing: proof `P25` fails without it, because a Windows `core.autocrlf=true` clone
otherwise checks every shell script out as CRLF and `sh` dies on line 1.

**A note on `.githooks/`.** The instruction to preserve it assumed this repository contains one.
It does not, and should not: `.githooks/` is what `install.sh` *generates into a target
repository*. Here the product is `templates/pre-commit.tmpl` and its siblings. Nothing named
`.githooks` exists in this tree, so nothing of that name was removed — recorded because "we
preserved it" would be a false confirmation.

**Why the suite runs again afterwards.** Removing `.git` makes this directory not-a-repository.
Every proof builds its own fixture under `mktemp` and runs `git init` there, so none should care —
but "should" is the word this project exists to distrust. If a proof silently assumed an
initialised repo at the toolkit root, a stranger who downloads a zip instead of cloning would hit
it, and it is worth finding out here rather than there.

**Revert.** `rm -rf ~/Documents/default-fail && cp -a <backup> ~/Documents/default-fail`.
There is no other route after this point.

---

## D41 — `BUILD_REPORT.md` split into `FINDINGS.md` and `BUILD_LOG.md`

**What.** Presentation only; no mechanism changed and no proof changed. The 111 KB build report
became `BUILD_LOG.md` — kept whole, unedited, reframed in its own header as the audit trail rather
than the front door. `FINDINGS.md` absorbed the findings-grade content as a reader-facing document:
each finding in three to five sentences, what it means, and a link into `BUILD_LOG.md` for the raw
evidence. **Nothing was deleted**; the report was moved, not trimmed.

**Why.** `BUILD_REPORT.md` was the second-largest file and read like a work diary — a visitor
clicking it landed in "v4.1 — three follow-ups" and session confirmation tables. The findings
inside were the strongest evidence the project has, and the packaging invited the reading that
this is somebody's log rather than a tested tool. The evidence was doing no work where it sat.

**Structure.** `FINDINGS.md` now runs 1–6 (found in the private source project, unchanged) then
7–13 (found in *this* repository, by testing it) then a single table of every number the README
quotes with its source. The split matters: six findings about someone else's instruments is an
anecdote, and seven more about your own — most discovered while the suite was green — is a method.

**The rule that governed it.** Every claim in `FINDINGS.md` must resolve to something in
`BUILD_LOG.md`. Twelve anchored links do; all 41 internal links across the repository were verified.

**A defect found while verifying.** The first anchor set was generated with a slug algorithm that
collapses consecutive whitespace. GitHub does not — it strips punctuation and then converts *each*
remaining space to a hyphen, so a heading containing an em dash yields a **double** hyphen. Nine
links were silently wrong and my own checker agreed with itself because it used the same wrong
rule both to generate and to verify. Rewritten to GitHub's actual algorithm, including its
`-1`/`-2` disambiguation of duplicate headings, which then found all nine. A checker that shares a
bug with the thing it checks reports success — this repository's oldest lesson, arriving again.

**README framing.** The five scattered unverified notices consolidated into one block, **"What
this has and hasn't been tested on"**: a single table covering platforms, repositories adopted
into, harnesses, reviewers and CI, followed by the three `SKIPPED-harness` properties and the
advisory-mode gap. Two mentions remain outside it and are deliberate — the quickstart's closing
"what you have NOT seen", which is the whole point of that section, and one operational note about
exit codes. Stated once and precisely, limits read as rigour; stated five times they read as
apology, and the content was identical either way.

**Revert.** `mv BUILD_LOG.md BUILD_REPORT.md`, restore the previous `FINDINGS.md` head and tail,
and re-expand the README block. All content survives in place.
