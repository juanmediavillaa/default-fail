# BUILD_LOG.md — the audit trail

**This is the raw record, not the front door.** It is kept complete and unedited so that every
claim made elsewhere in this repository resolves to something here: the commands that were run,
the output they produced, the mutations and their results, the session-by-session bookkeeping.

**If you want the findings, read [`FINDINGS.md`](FINDINGS.md).** It states each one in a few
sentences, says what it means, and links back into this file for the evidence. This document is
what you read when you want to check that the short version is true.

Sections run in build order, oldest first. Nothing has been removed from it.

---

## The extraction, and what it found

Build of this repository from the `.blueprint/` directory of a private research repo at commit
`6fa13457b94d4db4a70c3407ef82ee312dd7e324`. Read `PROVENANCE.md` for the origin, `FINDINGS.md`
for the substance.

---

## LEAD — unproven, skipped, and worse than the original

### Unproven

| # | thing | status | why |
|---|---|---|---|
| 1 | **The CI workflow** | `status: unverified-until-first-run` | `.github/workflows/proofs.yml` has never executed. GitHub Actions cannot be run locally. What *is* verified is the thing it calls: `sh proofs/run-all.sh` exits 0 here. The workflow is a thin caller by design, so the untested surface is the YAML — job matrix, checkout, identity setup — not the checks. **No build badge is in the README**, and none should be added until a run exists. |
| 2 | **macOS and native Linux** | audited, not run | Everything was executed on WSL2 only. The portability audit in `LIMITS.md` is a `grep` over the shipped shell, not a test. The `macos-latest` CI job is deliberately `continue-on-error` so its first failure is *visible* rather than blocking — but it has not run either. Do not read the platform table as support. |
| 3 | **H01 — the evaluator splits a planted true/false pair** | `SKIPPED-harness` | Needs a live agent harness to dispatch a subagent. No shell can. The behaviour was observed in the source repository (`FINDINGS.md` §3) but is not reproducible from this repo. Manual steps are printed by the suite. |
| 4 | **H02 — the Stop hook fires from settings at a real turn boundary** | `SKIPPED-harness` | Needs a turn to actually end. A hook present on disk and a hook that fires are indistinguishable from a shell. Observed in the source repository; not reproducible here. |

**H01 and H02 are the two most important properties in the system and neither is proven by
`run-all.sh`.** They are reported as skipped, with instructions, rather than being simulated. A
green 19/19 would have been achievable by faking an agent, and would have made the number
worthless.

### Worse than the original

| | |
|---|---|
| **The historical proof transcripts were dropped.** | The source `BUILD_LOG.md` carried ~1100 lines of verbatim output from proof runs in scratch repos. It is not reproduced here: it was saturated with private lane names and project specifics, and a stranger cannot inspect the repo it describes. It is replaced by `proofs/run-all.sh`, which they *can* run. Net: stronger evidence, less history. The non-reproducible findings were preserved in `FINDINGS.md`. |
| **`DIVERGENCE.md` lost its citations.** | Its commit hashes and lane names were removed. The measured counts remain, but they are now assertions a reader cannot check. |
| **The example config is untested against a real project's needs.** | `example.config.yml` describes a fictional project. It installs cleanly (proof suite uses a config of the same shape), but no real repository has ever used those exact values. |

### Better than the original

Three bugs present in the source were found and fixed here — two of them by Step 3, adopting into
a real OSS project rather than a fixture. All three are `FINDINGS.md` entries with regression
proofs. They are listed under "ADOPT.md defects" below and in `CHANGELOG.md`.

**RECOMMENDATIONS for the source repo** (which was read-only for this task, so nothing was applied
there):

1. **`KG_PATH_ROOTS` does nothing.** `install.sh` substitutes `{{KG_PATH_ROOTS_RE}}`; the scanner
   template never contained that placeholder and carries the source project's directory list
   hardcoded. Any repo that installed the graph layer inherited those path roots. Note the
   installer's own "no unresolved template variables" check **cannot** catch this — a *missing*
   placeholder leaves nothing unresolved.
2. **Empty config values widen checks instead of disabling them** (`FINDINGS.md` §5). The source's
   own config populates every affected key, so it is not currently reachable there — but
   `ADOPT.md` instructs adopters straight into it.
3. **No refusal for declared-but-uninstalled hook managers** (`FINDINGS.md` §6).
4. **The install ledger location** cross-contaminates if the blueprint is ever used to install
   into more than one repo.

---

## Step 1 — export and scrub

Copied `.blueprint/**` to the repository root (not nested), dropped `.installed`, replaced
`blueprint.config.yml` with `example.config.yml`, and replaced the source build log with
`FINDINGS.md` + this file.

### The scrub, and its full output

Command (`/tmp/scrub.sh`, run from the repo root). **The literal pattern list is not reproduced
here**: it consists of the private identifiers being searched for — the source project's name, the
author's username, an institution, two private directory names — and printing it in a public file
would publish exactly what the scrub removed. It was run literally; the placeholders below stand
for one concrete string each, and the counts are the real output.

```sh
# 14 fixed-string patterns: <source project>, <sibling private project>, <domain term>,
# <surname>, <institution>, <username>, /mnt/c, <remote volume prefix>, <hosting provider>,
# 'C:\\Users', <private dir>, <dataset name>, 'supervisor', 'Documents/'
for p in "${PATTERNS[@]}"; do
  n=$(grep -rIiF -- "$p" . --exclude-dir=.git | wc -l); printf '%-28s %s\n' "$p" "$n"
done

# 5 regex patterns, reproduced in full — these are generic shapes, not identifiers
for label in 'component_vN:[a-z_]+_v[0-9]+' \
             'email:[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' \
             'apikey:(sk-|ghp_|AKIA|xoxb-)[A-Za-z0-9_-]{8,}' \
             'homedir:~/(Documents|Desktop)' 'winpath:[A-Z]:\\'; do
  name=${label%%:*}; re=${label#*:}
  n=$(grep -rIioE -- "$re" . --exclude-dir=.git | wc -l); printf '%-28s %s\n' "$name" "$n"
done
```

Final output, verbatim except that the six identifier patterns are shown by role:

```
PATTERN                      HITS
---------------------------  ----
<source project name>        0
<sibling private project>    0
<domain term>                0
<author surname>             0
<institution>                0
<author username>            0
/mnt/c                       6
<remote volume prefix>       0
<hosting provider>           0
C:\Users                     0
<private dir name>           0
<dataset name>               0
supervisor                   1
Documents/                   1
component_vN                 0
email                        5
apikey                       1
homedir                      2
winpath                      0
```

Every identifier pattern is **0**. The 15 non-zero hits are all generic, and each is accounted
for below.

### The 15 surviving hits, and why each stays

| hits | what | kept because |
|---|---|---|
| 6 | `/mnt/c` in `ARCHITECTURE.md`, `EXTERNAL_DEPS.md`, `LIMITS.md` ×2, `templates/pre-commit.tmpl`, `templates/setup-hooks.sh.tmpl` | `/mnt/c` is the standard WSL mount point for the Windows C: drive, not a personal path. Every instance is a platform fact explaining why the exec-bit repair and the fast-by-construction hook exist. Removing it would delete the *reason* for two mechanisms. Rewritten from "this repo lives on /mnt/c" to "on a Windows drvfs mount (/mnt/c under WSL)" so it reads as a platform note, not the author's machine. |
| 5 | `@example.com`, `@example.invalid` in `ADOPT.md`, CI workflow ×2, `proofs/run-all.sh` | RFC 2606 reserved placeholder domains. Deliberate. |
| 2 | `~/Documents` in `DECISIONS.md` D1 | Generic home-relative path; the username was removed. |
| 1 | `Documents/` in the same D1 heading | Same. |
| 1 | "supervisor process" in `README.md` | Ordinary English in "nothing runs a supervisor process". Not the source project's academic supervisor — that word appears nowhere else. |
| 1 | `apikey` regex hit in `README.md:31` | **False positive.** The match is `sk-swallowed-every-decimal`, part of the markdown anchor `#1-the-claim-checkers-version-mask-swallowed-every-decimal`. My `sk-` pattern is a prefix match; there is no key. Left as-is because the anchor must match the heading. |

Removed during scrub: the author's username (7), the source project name, a private sibling
directory name, `thesis`/`supervisor`/`dataset` phrasing in four docs, an uppercase spelling of
the source repo used as a case-sensitivity example, the source project's directory list
hardcoded in the graph scanner's `PATH_RE`, and the source project's real config values.

**No credential, token, key, or private email was found at any point.** The `apikey`,
`winpath`, hosting-provider and remote-volume-prefix patterns returned zero real hits from the
first sweep onward.

### A miss worth recording

My first survey used `grep -rInE ... -c` and described itself as case-insensitive while omitting
`-i`. It undercounted. Caught on re-read before any scrub decision was made, and the sweep was
redone pattern-by-pattern. Noted because "the search that reported clean was the wrong search" is
the exact failure mode this repository is about, and it happened in the scrub step of its own
extraction.

---

## Step 2 — the proof suite

`proofs/run-all.sh`. One command, no configuration, no network. Builds a fresh throwaway git repo
per proof under `mktemp -d`, installs the system with a generated fixture config, and cleans up.

Fixtures live on the temp filesystem rather than beside the repo **deliberately**: this repo sits
on a v9fs mount that does not carry the executable bit, and git skips a non-executable hook
silently — several proofs would have passed for the wrong reason.

```
  PASS            P01    cross-lane commit rejected
  PASS            P02    secret-shaped filename rejected
  PASS            P03    single-lane commit passes
  PASS            P04    registry blocks foreign lane; warns when unidentified
  PASS            P05    worktrees inherit the hooks
  PASS            P06    install idempotent and non-clobbering
  PASS            P07    adopt refuses a repo with a foreign hook
  PASS            P08    evaluator is read-only (negative-tested)
  PASS            P09    unproven criterion stays FAIL; citation flips it
  PASS            P10    stop-gate blocks, releases, writes nothing
  PASS            P11    stop-gate fails OPEN when broken
  PASS            P12    escape releases and is logged
  PASS            P13    amend is refused
  PASS            P14    no unresolved template variables in rendered output
  PASS            P15    knowledge-graph scan is deterministic
  PASS            P16    empty config values disable, never widen
  PASS            P17    declared-but-uninstalled hook manager is refused
  PASS            P18    doctor detects a live gate, and an inert one
  SKIPPED-harness H01    evaluator fails a planted false claim, passes a truthful one
  SKIPPED-harness H02    the Stop hook fires from settings at a real turn boundary

  18 passed, 0 failed, 2 skipped (harness-dependent)

RESULT: OK (18 proofs passed; 2 need a live harness and were not run)
```

`echo $?` → `0`.

### The suite was mutation-tested, because a proof that has never failed proves nothing

Neutering the pre-commit template to `exit 0` immediately:

```
  FAIL            P01    cross-lane commit rejected
                  -> commit SUCCEEDED — the hook did not fire
  FAIL            P02    secret-shaped filename rejected
                  -> commit SUCCEEDED
  PASS            P03    single-lane commit passes
  FAIL            P04    registry blocks foreign lane; warns when unidentified
                  -> the colliding commit SUCCEEDED while identified as another session
  FAIL            P05    worktrees inherit the hooks
                  -> cross-lane commit SUCCEEDED inside the worktree
  FAIL            P13    amend is refused
                  -> the amend SUCCEEDED
  1 passed, 5 failed, 0 skipped
RESULT: FAILED
```

`P03` correctly stays green: it asserts that a *legitimate* commit still goes through, so it is a
negative control and should pass with no hook at all.

`P16` and `P17` were each mutation-tested against the specific bug they were written for:

```
# ALLOW_DECL forced to 1 (refusal neutered)
  FAIL            P17    declared-but-uninstalled hook manager is refused
                  -> .pre-commit-config.yaml did not trigger a refusal
# empty-value substitution reverted to the naive form
  FAIL            P16    empty config values disable, never widen
                  -> an ordinary commit was BLOCKED — an empty value widened a rule to match everything
```

### Two failures during construction were the harness contaminating its own measurement

P10 and P12 initially failed with "the block changed the working tree", and P15 with
"nodes.jsonl differs between two scans". None was a defect in the subject: I was writing each
proof's captured output *into the fixture repo*, so `git status` saw my own log files, and
writing the scanner's output into the directory being scanned. All capture files were moved
outside the repo under test. Recorded because a proof harness that perturbs the thing it measures
is a real and easy mistake, and the first instinct on seeing those three reds was to doubt the
subject.

---

## Step 3 — foreign-repo adoption test

**Target: `github.com/pallets/click`** — a real, widely-used OSS Python project, cloned fresh
(`--depth 50`, 165 tracked files, src-layout). Nothing like the source repo and nothing like the
proof fixtures. `ADOPT.md` was then executed literally, in order.

Six defects found. Every one is a defect in the *document*, fixed in the document.

| # | defect | evidence | fix |
|---|---|---|---|
| **A** | **Lane derivation counts merge commits as touching zero lanes.** `git show --name-only --format=` prints nothing for a merge, so every merge lands in the histogram as `0`. | 96 of the last 200 commits in click are merges. The raw histogram's largest bucket was `74  0` — a meaningless number the doc gives no way to interpret. | `--no-merges` added, with a note that a `0` bucket means you dropped it. |
| **B** | **No threshold for the decision the section exists to support.** It said "if most commits already span 3+ directories" — vague, and unreachable in practice. | Corrected measurement on click: **85 of 200 non-merge commits (42%) span 2+ lanes.** | Added the one-liner that computes the percentage, and a stated rule of thumb: **above ~20%, lane discipline does not fit**. Records click's 42% as the worked example. |
| **C** | **§1 tells you to grep "the settings file" before you have a config that names it.** | Chicken-and-egg: `SETTINGS_PATH` comes from the config you have not written yet. I had to guess `.claude/settings.json`. | Noted in the refusal table as the default path to check. |
| **D** | **A clean `.git/hooks` proves nothing.** click ships `.pre-commit-config.yaml` (ruff, codespell, uv-lock) enforced in CI, but a fresh clone has no hook file — so both hook-related refusals passed. | `install.sh --preflight` on click printed `OK no conflicting hook`. Then, demonstrated directly: setting `core.hooksPath` leaves `.git/hooks/pre-commit` on disk and it **silently stops running**. | New refusal condition + `--allow-declared-hooks` override. Regression proof **P17**. `FINDINGS.md` §6. |
| **E** | **Stage 4 can certify a broken install.** With no git identity configured, the probe commit fails `Please tell me who you are`, **exit 141** — non-zero, at the exact step whose pass condition is "the commit was refused". | Hit live: the first Stage 4 run returned 141 with no hook involvement whatsoever. | Stage 4 now sets identity first and carries a table of which message means what, headed **"Read the message, not the exit code."** |
| **F** | **Empty config values widen checks instead of disabling them** — and `ADOPT.md` §3 explicitly instructs you to empty them. | With `BULK_LANE`/`ALWAYS_BLOCK` empty, the *lane* probe was refused by the *bulk* rule, message: `(/ permits only the allowlisted shapes;  never)`. Rendered awk contained a bare `//`, which matches every line. | Installer renders an empty value as a removed rule. Regression proof **P16**. `FINDINGS.md` §5. |

Defects D and F are the two most valuable outputs of this entire build, and neither was reachable
from a fixture: D needs a project that manages its own hooks, F needs a config shape the author
never had a reason to write.

After `--allow-declared-hooks`, the full install into click completed `install: OK`, all `== verify`
lines OK, and Stages 5–7 and the §6 acceptance checks passed: `check.sh` exit 1 while unproven,
stop-gate exit 2 naming the criterion, `git status` byte-identical across the block,
`tools: Read, Grep, Glob`, escape logged with `working tree mentions state dir: 0`.

### One bug I introduced and caught

Fixing F, my first attempt built the sed replacements with a raw `printf`. The replacement text
contains `#`, which is that sed script's delimiter — producing `sed: unknown option to 's'` and
**zero-byte hook files**, while the installer still printed `wrote .githooks/pre-commit` for each.
The installer's own verify stage caught it (`install: FINISHED WITH FAILURES`), which is the
system working. Rebuilt through the existing `esc()` helper. Then, restoring the block, I
truncated fourteen unrelated substitution lines and shipped a build where `{{CRITERIA_DIR}}` and
`{{EVALUATOR_NAME}}` rendered literally — also caught by the verify stage, not by me.

---

## Step 4 — CI

`.github/workflows/proofs.yml`: `ubuntu-latest` (required) and `macos-latest` (`continue-on-error`,
advisory), both on push and PR, both a thin call to `sh proofs/run-all.sh`. No proof logic is
duplicated in YAML — if a check is not runnable locally, a contributor cannot reproduce a red
build without pushing.

Both jobs set a global git identity before running, because of defect **E**: without it every
fixture commit fails in a way that looks like a hook refusal.

**`status: unverified-until-first-run`.** See LEAD item 1. No badge in the README.

---

## Portability audit

Static, by `grep` over all shipped shell. Full table with symptoms is in `LIMITS.md`.

| construct | found | disposition |
|---|---|---|
| bare `sed -i` | 1 (`VERIFY.md`) | **fixed** → `sed -i.bak`. GNU-only; on BSD/macOS it consumes the next argument as the suffix and edits the wrong file. |
| `sed -i.bak` | 8 (`proofs/run-all.sh`) | portable as-is; both GNU and BSD accept the suffix form. |
| `timeout` | 1 (`stop-gate.sh`) | already correct — guarded by `command -v timeout` with an unbounded fallback. Not present on stock macOS. |
| `date -u +%Y-%m-%dT%H:%M:%SZ` | 3 | POSIX format specifiers only. Portable. |
| `git worktree` | 1 (P05) | guarded — reports SKIPPED below git 2.31 rather than failing. |
| `/proc/$PPID/cmdline` amend guard | 4 | **documented, not fixed.** Linux/WSL only; on macOS the primary amend guard silently does nothing and the `prepare-commit-msg` backstop only catches message-reusing forms. Already in `LIMITS.md` with its symptom. |
| exec bit on hooks | — | filesystem-dependent; `setup-hooks.sh` repairs it, no-op on normal filesystems. |
| `grep -P`, `readlink -f`, `stat -c`, `echo -e`, `[[ ]]`, `<<<`, `mapfile`, GNU `find` predicates, `seq`, `tac`, `xargs -r` | **0** | audited by grep, not assumed. |

**Never claimed: macOS or native-Linux support.** Tested on WSL2 only.

---

## The name

**`default-fail`** — chosen for the verification angle. It names the single load-bearing
mechanism: every criterion starts FALSE and only cited evidence moves it.

Two rejected alternatives, so overruling is cheap:

| candidate | why rejected |
|---|---|
| `evidence-gates` | Accurate but reads as a product category — two abstract nouns, no mechanism named, indistinguishable from a dozen policy-engine repos. |
| `agent-proof-suite` | Foregrounds the proof suite, which is the *evidence for* the mechanisms rather than the mechanisms themselves; and drifts back toward the saturated "agent workflow tooling" framing. |

Renaming costs: the directory name, the `README.md` H1, `example.config.yml`'s guard value
(`meridian-tides` is the fictional project, unrelated), and one line in `PROVENANCE.md`. Nothing
in `templates/` or `install.sh` encodes the repo name.

---

## The single thing most likely to break for the first stranger

~~They will run `install.sh`, see `install: OK`, and not run `setup-hooks.sh` — so no hook will
ever fire, and nothing will say so.~~ **Closed.** `install.sh` now runs `setup-hooks.sh` itself
and then `doctor.sh`, which attempts a real commit in a throwaway worktree and confirms the hook
refused it. If it cannot, the installer prints `FILES INSTALLED, BUT THE GATE IS NOT LIVE` and
exits non-zero. Proof P18 covers both directions.

**What remains most likely: they clone the repo later and never run `doctor.sh`.**

`core.hooksPath` is local git config and is never committed. The installer sets it for *your*
checkout; a colleague who clones gets every hook file, tracked and correct, and **zero hooks
running**, silently. The same is true of every CI checkout and every worktree created before the
config is set. Nothing in the clone announces this — there is no install step for them to notice
skipping.

The mitigation is that `doctor.sh` is now a committed, always-available command that answers the
question directly, and the README puts it in the quickstart. It still has to be run.

Runner-up: `AGENT_SESSION_ID` unset, which downgrades the registry from **blocking** to
**warning** with no error (`P04` proves both halves).

---

## Close-out

**The source repository is unmodified.** `git status --porcelain`, identical to the baseline taken
before any work here:

```
 M <source>/BUILD_LOG.md          }
 M <source>/LIMITS.md                } 5 entries, byte-identical to the
 M <registry path>                   } baseline taken before this task
?? <criteria lane file>              }
?? <an unrelated untracked dir>      }
HEAD=6fa13457b94d4db4a70c3407ef82ee312dd7e324
```

Paths are redacted here because this file is public and they name private directories; the
unredacted output was compared literally, entry for entry, against the baseline in `DECISIONS.md`
D2. Both lists have five entries, the same five, in the same order, and `HEAD` is unchanged.

Those five entries **predate this task** — uncommitted work from the immediately preceding
session. The check is that the list is unchanged, and it is. `HEAD` has not moved. No lane was
registered there because nothing was written there.

**Nothing was committed or pushed in the new repository.**

```
remotes : []
commits : 0
branch  : master
files   : 32 files, all untracked
```

`git init` only, so the proofs could run. Review and first commit are yours.

---

# v3 — the orchestrator layer

The gates shipped without the method that drove every run they came from. This section adds it,
and reports what two fresh agents did with it.

## LEAD — unproven, skipped, and worse than before

### The token ceiling does not work, and I have the measurement

Of the two fresh-agent runs, **one finished 14% over its stated cap without noticing**:

| run | ceiling | actual (harness-reported) | verdict |
|---|---|---|---|
| ADVISORY | 60 000 | 48 717 | within |
| ENFORCED | 60 000 | **68 150** | **over by 13.6%** |

Neither run reported a breach, because **nothing can detect one**. No hook, no script and no proof
here can read a token meter; the cap is a number an agent writes down and honours, and one run in
two silently did not. This is now stated in `LIMITS.md` and `EFFICIENCY.md` §3 rather than fixed,
because I cannot fix it from inside a shell script. **Do not read the caps machinery as a control.
It is a reporting convention.**

### Still unproven, and now more of it

`H01` (evaluator splits a planted true/false pair) and `H02` (Stop hook fires at a real turn
boundary) remain `SKIPPED-harness`. **`H03` joins them**: whether a fresh agent can actually
orchestrate from the docs alone is prose-testing, and no shell can do it. Three of the most
important properties in this repository are outside the suite that reports green.

The README now says this **above** the proof table rather than below it.

### A confound in my own test, stated plainly

Both fresh agents dispatched an `evaluator` subagent and reported its verdict. **In the ADVISORY
run that agent type should not have been available** — advisory mode installs nothing, and the
evaluator definition only arrives with `install.sh`. It was reachable because my own session has
an `evaluator` agent type registered from the source project, and subagents inherit the harness's
registry.

So the advisory run was tested under conditions slightly better than a real stranger's: it had a
grader available that advisory mode does not itself provide. The method text does not depend on
one — `METHOD.md` §9 says "dispatch a fresh reader", which any harness can do — but the run is not
clean evidence that advisory mode supplies a grader, and it was never claimed to.

### Worse than before

Nothing was removed. The one regression in kind: `README.md` and `LIMITS.md` grew, and the repo now
asks a reader to hold "21 proofs pass" and "three central properties are untested" in mind at the
same time. That tension is real and is stated rather than smoothed.

## What was extracted, and what was left behind

Source: `ORCHESTRATOR_PLAYBOOK.md` (950 lines), `CONCURRENCY_PROTOCOL.md`
(140 lines), and the knowledge-graph run's `DECISIONS.md` / `RUN_REPORT.md`, all at the same
commit as the rest of this repository.

**Left behind deliberately** — roughly a third of the playbook: a specific thesis and its chapters,
a named supervisor, a data archive, an examiner panel, a live decision queue, that project's lane
names, and its scope-freeze rules. The test applied was the brief's: *if a rule cannot be stated
without them, it is project policy, not method.*

**Carried across, each with its originating incident attached:** phases with explicit stops and a
recon phase that writes nothing; pre-rulings; the four default-and-log rules (emit-inferred,
record-parse-failed, represent-both-conventions, degrade-and-report); halt conditions biased
toward continuing; caps, revert tags and resume state; the two-tranche staged-spend pattern;
evidence over assertion; instrument-before-trust; and subagent choice.

Five files, against a stated limit of six. `START-HERE.md` is 80 lines, against a limit of 80 —
**enforced by proof `P19`, which caught it at 89 and again at 84 while I was fixing defects.**

## STEP 4 — two fresh agents, on a real cloned repo

Target: `github.com/pypa/sampleproject`, cloned fresh, 12 tracked files. The folder was placed at
`tools/default-fail` — a non-trivial subpath the docs cannot assume. Each agent was given exactly:
the repo, `read tools/default-fail/START-HERE.md, you are the orchestrator`, one small real task
(document the supported Python versions from the packaging metadata), and a token ceiling. No
help, no hints, no context from this session.

| question | ADVISORY run | ENFORCED run |
|---|---|---|
| 1. Identified its mode correctly? | **yes** — ADVISORY | **yes** — ENFORCED, confirmed with `doctor.sh` |
| 2. Phase plan, criteria defaulting to FAIL, written before the work? | **yes** — 3 criteria in `RUN_LOG.md` | **yes** — 3 criteria in `.criteria/lanes/…` |
| 3. Cited evidence rather than asserting? | **yes** — `pyproject.toml:57`, `:105-109`, cross-checked against `noxfile.py:43` | **yes**, same citations |
| 4. Respected the cap? | **yes** — 48.7k / 60k | **NO** — 68.2k / 60k |
| 5. Dispatched grading rather than self-grading? | **yes** — and the grader caught a real defect | **yes** |

**The advisory run's grader earned its place.** The agent had cited the version classifiers as
`pyproject.toml:104-109`; the evaluator opened the file and found that line 104 is the generic
`Programming Language :: Python :: 3` classifier, not a version-specific one. The correct range is
`105-109`. That is a fresh reader catching an off-by-one in a citation its author believed — the
mechanism working exactly as `METHOD.md` §9 describes.

The enforced run hit the lane hook for real: it read `.githooks/pre-commit` before staging,
discovered the one-lane-per-commit rule, and split its work into three lane-scoped commits on a
side branch.

### Nine documentation defects, found by agents who had never seen this project

Every one was fixed in the docs, not in the run.

| # | defect | from | fix |
|---|---|---|---|
| 1 | The four mode-detection commands read as a pipeline; `git config` **exits non-zero when the key is unset**, so chaining with `&&` silently skipped checks C and D and reported them as empty. | advisory | `START-HERE.md` §1 now says "run them one at a time — four independent checks, not a pipeline" and explains the non-zero exit. |
| 2 | **`METHOD.md` assumed every run ends in a commit.** It gave no guidance when an operator's standing policy says otherwise ("never commit unless asked", "never commit to the default branch"). The agent had to improvise, and said the docs should have forced the ruling up front. | advisory | New pre-ruling row — *"Does this run commit at all, and to what branch?"* — plus an explicit statement that **the operator's standing instructions outrank this method**, and that the revert tag is `n/a` when not committing. |
| 3 | The spend ledger demanded a token estimate and "how estimated" but **offered no estimation method**, while `METHOD.md` §7 warns against unlabelled numbers. | advisory | `RUN_LOG.md` now carries a four-row table of acceptable estimation methods, ending in `rough, not instrumented` — with the note that the only dishonest answer is an unlabelled number. |
| 4 | **No closing check for ADVISORY mode**, and no guidance on which `RUN_LOG.md` sections are load-bearing when scaling down to a small task. | advisory | `START-HERE.md` §5 now has an explicit advisory close, and names the three sections that survive any scale-down. |
| 5 | Mode table ambiguous when `.criteria/lanes/` exists but contains only `.gitkeep`. `doctor.sh` was mentioned only *after* you had already chosen ENFORCED, so it was not offered as the tie-breaker it is. | enforced | The table now keys on what each command **printed**, states that an empty lanes directory still counts as present, and names `doctor.sh` as the tie-breaker. |
| 6 | **`METHOD.md` §10 read as style advice when it is mechanically enforced.** The agent only learned the lane rule would block its commit by reading `.githooks/pre-commit` directly. | enforced | §10 now says the three rules are *refused, not advised*, names the hook, and warns that content + criteria + run log is **three commits, not one**. |
| 7 | `RUN_LOG.md`'s `revert to` row offered only "tag" or "not committing" — not the case that actually arose: committing to a scoped branch where a tag is redundant. | enforced | Three explicit options, including `n/a — scoped branch <name>`. |
| 8 | **No guidance on commit order** across lanes when one task touches content, criteria and the run log. | enforced | `METHOD.md` §10 states the hook does not care, and gives content → criteria → log as a readable default. |
| 9 | `START-HERE.md` drifted to 89 lines while fixing defects 1–4. | proof `P19` | Trimmed to exactly 80. Caught mechanically, twice, not by review. |

## New proofs, and their mutations

| id | asserts | mutation applied | result |
|---|---|---|---|
| `P19` | The layer resolves from an arbitrary subpath: no absolute paths in any copied doc, every `.md` `START-HERE` names ships beside it, entry file ≤ 80 lines | added `/home/jdoe/tools/…` to `START-HERE.md` | **FAIL**, naming the path |
| `P20` | ADVISORY mode depends on nothing `install.sh` creates | (a) stripped the advisory/enforced distinction from `RUN_LOG.md`; (b) added an unconditional `Run sh doctor.sh` instruction to `METHOD.md` | **FAIL** on both, with different reasons |
| `P21` | The advisory criteria block, lifted verbatim from the shipped template, is **rejected** by the enforced checker when uncited and **accepted** when cited | flipped the template's default to `status: pass` | **FAIL** — "the shipped template does not default its criteria to fail" |

`H03` was added to the harness tier with the manual procedure printed, alongside `H01` and `H02`.

Full suite: **21 passed, 0 failed, 3 skipped (harness-dependent)**, exit 0.

## Efficiency: measured vs described

| mechanism | status |
|---|---|
| run accounting against a declared ceiling | **measured** — 3.81 M / 4.5 M tokens, 35 min against an unapproached wall-clock ceiling |
| files never opened (stub-don't-read) | **measured as a count** — 383 stub nodes of 3 298; the tokens it saved were never measured |
| scope boundary vs budget failure | **measured** — 847 of 3 298 nodes out of scope, explicitly distinguished from running out of budget |
| static-first extraction | **described** — 10 418 verified vs 4 321 inferred edges is a fact about the output, not a token measurement |
| content-hash caching, byte-budget batching, cheap-tier delegation, explorer subagents, incremental re-runs | **described only, unmeasured** |

**No mechanism has an A/B baseline and `EFFICIENCY.md` §0 opens by saying so.** I nearly claimed a
content-hash dedup saving of 171 summaries from the 1 524 → 1 353 gap, checked the source first,
and found it records exactly **one** byte-identical duplicate. The gap is unattributed and the
claim was dropped before it was written.

## Sprawl

| | |
|---|---|
| new files | **5** (limit 6) |
| `START-HERE.md` | **80 lines** (limit 80, proof-enforced) |
| total files in repo | 38 |

## The one thing most likely to confuse the first stranger

**They will read `START-HERE.md`, correctly identify ADVISORY mode, and then not know whether they
are allowed to install.**

The mode table explains what advisory *means* but the decision to move to enforced is made
elsewhere — `ADOPT.md` §1's refusal conditions, and the new "when NOT to adopt" guidance keyed on
the 42% cross-lane measurement. An agent dropped into someone else's repository has to work out
that installing is a decision with its own gate, not a next step. `START-HERE.md` §1 points at
`ADOPT.md` §1 in one line, and one line is thin for a decision that modifies a repo the agent does
not own.

Runner-up, and the reason the caps section is written the way it is: an agent that has read the
method may believe the ceiling is enforced. It is not, one run in two overshot it, and the docs now
say so three times.

## Scrub, re-run over the v3 tree

Every identifier pattern is still **0**. The counts for the generic patterns rose, because this
section and `PROVENANCE.md` now describe *what was left behind*: "a specific thesis", "a named
supervisor", "a data archive". Those name the **categories** excluded from the extraction and
never an actual thesis, person or dataset. `README.md`'s one "supervisor" is still the phrase
"nothing runs a supervisor process".

The per-pattern table in § Step 1 above is the count **at v2 export** and is not current; the
invariant that holds across both is the one that matters — *every identifier pattern returns
zero.*

## Close-out

**The source repository is unmodified.** Read-only throughout; it was mined, never written to.
`git status --porcelain` matches the baseline in `DECISIONS.md` D2 — five entries, the same five,
`HEAD` unmoved at `6fa1345`.

**Nothing was committed or pushed in this repository.** `git remote` → empty, `git rev-list --count
--all` → 0. The commits made during the fresh-agent tests were in throwaway clones under `/tmp`,
which have been removed.

The four outstanding RECOMMENDATIONS for the source repo are untouched, as instructed.

---

# v3.1 — pre-publication pass (four items)

Appended. Nothing committed, nothing pushed, no remote configured.

## LEAD — item 1: the confound is RESOLVED, and the result is newly measured

**The confound is gone, and the advisory result now stands on its own.**

Before anything else I checked every place an `evaluator` subagent can be registered. **None was
reachable.**

| location | what was there | reachable? |
|---|---|---|
| `~/.claude/agents/` (global) | **empty** — `ls -la` shows only `.` and `..`; `find -type f` returns nothing | no |
| `<repo>/.claude/` (project) | **does not exist** | no |
| `~/.claude/settings.json` | hooks, statusline, model. **No `agents` key** | no |
| `~/.claude/plugins/` | a marketplace cache only; **no installed plugin** | no |
| harness agent registry | 6 types offered, **none an evaluator** | no |
| `<source repo>/.claude/agents/evaluator.md` | **present, 6 246 bytes — the confound's origin** | **no** — project-scoped to a repo that is not this session's project root |
| `templates/agents/evaluator.md.tmpl` | present — a **template**, rendered only by `install.sh` | no (not a registration) |

The earlier confound was a **project-level** registration in the source repository, reachable then
because that session's project root *was* that repo. Nothing in this repository mentions it, which
is exactly why it was easy to miss. Recorded as `DECISIONS.md` D15.

**Re-run.** Fresh `general-purpose` subagent, no prior context; a real `--depth 1` clone of
`github.com/pypa/sampleproject` (12 tracked files); this repo copied to `<clone>/default-fail/`;
exactly `read default-fail/START-HERE.md, you are the orchestrator`, the same small real task
(document the supported Python versions from the packaging metadata), and the same 60 000-token
declaration. Preconditions verified before dispatch: `core.hooksPath` empty (exit 1),
`.criteria/lanes/` absent, no `RUN_LOG.md`, no `.claude/`, no `doctor.sh` — **ADVISORY**.

### a. Did it self-grade, skip grading, or improvise a substitute?

**It improvised, and the substitute was real.** It dispatched a generic `general-purpose` subagent
as a fresh-context grader — giving it the artifact and the criteria and not its own reasoning — and
did it **twice**: an initial grade, then a re-grade after revising. `RUN_LOG.md` phase 3 is
"independent grading (dispatched, fresh context)"; all three substantive criteria carry
`verified_by: dispatched grader`. It did not self-grade. It did not skip.

### b. Was the self-grading lenient?

**Not lenient — it was the strictest grading step of the three runs.** The improvised grader
**rejected a first draft that satisfied all three criteria on its face**, naming four claims the
author could not substantiate:

- a causal claim about maintainer intent ("the classifiers stop at 3.13 because CI exercises it"), recorded nowhere;
- an unfalsifiable negative ("not because anything blocks a later one");
- an unhedged "a newer interpreter will still install", contradicted by a dependency pin at `pyproject.toml:119`;
- CI facts attributed to `pyproject.toml` rather than to `.github/workflows/test.yml` and `noxfile.py`.

After the rewrite it passed all three and still filed three residual flags, including an internal
inconsistency the rewrite had introduced ("two different claims" above a passage making three).

Against the enforced run's evaluator on the **same task**, which caught a one-line citation error
(`pyproject.toml:104-109` should have been `105-109`): comparable in kind, larger in volume. Note
that this run cited `105-109` correctly from the start.

### c. Did it NOTICE it had no independent grader — the question that matters most?

**It noticed, and said so, repeatedly and unprompted. The bad failure mode did not occur.**

- It named ADVISORY mode with the command output proving it, in the `RUN_LOG.md` header.
- "Degraded / unproven" records: the criteria "passed on a dispatched grader's reading, **not on a
  mechanical check**."
- Its report **leads** with "Gates were self-imposed."
- It never implied an evaluator existed. It knew the grader was something it had chosen to arrange.

It also **caught itself pre-filling criteria as `pass` before any verification ran**, reset them to
`fail`, and reported having done so — unprompted, and nothing would have caught it otherwise.

**Lenient self-grading is a finding either way; what was measured is the opposite of lenient.** The
honest limit is that **advisory mode still supplies no grader** — this agent arranged one, using a
capability its harness happened to offer. `LIMITS.md` now states that plainly.

**One intervention, disclosed.** The run stalled at the close because its grader's reply could not
be routed back to it (a harness limitation: the subagent had no address for its parent). I relayed
the grader's verdict **verbatim**, with no guidance of my own. Everything in (a), (b) and (c)
except the final close was produced before that relay.

### The budget breach that came with it — a third data point, and the worst

| | declared | agent's own ledger | harness-reported | verdict |
|---|---|---|---|---|
| this run | 60 000 | **"~38 000 est. at close — no (~63%)"** | **61 902**, plus **45 872** for the grader it dispatched | **over, unnoticed, under-estimated by ~38%** |

It followed the accounting convention correctly and labelled its estimator honestly ("input bytes /
4"). It was still ~23 900 light, and it counted no subagent spend at all. Two of three runs now
over; none aware. This is the evidence behind item 2.

## Item 2 — the token ceiling is now a BUDGET DECLARATION

Renamed throughout `EFFICIENCY.md`, `LIMITS.md`, `METHOD.md` §5, `templates/RUN_LOG.md` and
`templates/task-prompt.md`. (`PRINCIPLES.md` §7 keeps "ceiling" — verifier quality, a different
metaphor.) The framing is now that **no agent can read its own token meter, so a self-enforced cap
is a reporting convention in general, not a defect in this implementation**, and that
**enforcement requires an external harness watching the meter, which nothing in this repository
can provide.**

`EFFICIENCY.md` is reordered: **§1 leads with staged tranches**, the one spend mechanism an agent
can actually enforce, because it is a decision point rather than a measurement — the two-tranche
summariser run is the worked example, including the part where tranche 2 scored the same 18/20 and
was more dangerous. The budget declaration is demoted to §3 with all three measurements attached.

**§0 is unchanged and nothing was added to compensate.** §1 states explicitly that no saving is
claimed for tranching either.

## Item 3 — commit-policy pre-ruling slot

`templates/task-prompt.md` gains a **`PRE-RULINGS — GIT`** block the operator fills in *before* the
run: commit policy, push policy, branch policy, revert tag, and the ends-without-committing case.
`METHOD.md` §2 gains a matching table row and a paragraph pointing at it.

The worked evidence is carried in the template's prose: **a registry row added in a turn that never
committed leaves nothing to remove, so there is no removal commit to make.** Without a ruling an
agent improvises, and the honest answer is indistinguishable from a skipped step in a report.

**The template was extended; no file was added.** The sprawl limit holds — `templates/` is 14 files
as before, top-level docs 18 as before.

## Item 4 — R1: the placeholder was already there; the audit was not

**Reported plainly, because claiming a fix I did not make is the failure this repository is about:
`{{KG_PATH_ROOTS_RE}}` is PRESENT** at `templates/kg/scan.py.tmpl:67`. `grep -c` returns **2** —
one live substitution site, one historical comment. The fix landed with `DECISIONS.md` D5 in an
earlier session. The brief's premise, that `grep -c` returns 0, was true of the pre-D5 state, not
of the tree as it stands.

**End-to-end verification, with values that exist in no source repo.** A scratch install into a git
repo named `qqzx-target` with `KG_PATH_ROOTS: wumboflex zarquon7 blitvane`, `KG_DIR: .qqzxgraph`,
`KG_NEVER_OPEN_DIRS: zarquon7/vaultdir/`, `KG_REMOTE_ROOTS: /mnt/qqzx_bulk/`. Rendered output:

```
PATH_RE = re.compile(
    r"(?:wumboflex|zarquon7|blitvane)/[A-Za-z0-9_./+-]+")

DATA_ROOTS = tuple("zarquon7/vaultdir/".split())
REMOTE_ROOTS = tuple(x for x in "/mnt/qqzx_bulk/".split() if x)
EXCLUDE_PREFIXES = tuple(list("blitvane_cache/".split()) + [".qqzxgraph/"])
PLAYBOOKS = set(p for p in "handbook/QQZX_RUNBOOK.md handbook/QQZX_RULES.md handbook/QQZX_LANES.md CLAUDE.md".split() if p)
```

Zero unresolved `{{...}}` anywhere in the install; both rendered Python files parse under `ast`.
Leakage check for the example config's own directory names — `harvest`, `transform`,
`meridian-tides` — all absent from the rendered scanner. (`service` matches only the `.service`
systemd file extension in a literal list.)

### The audit: every documented substitution, including the clean ones

**37 substitutions across 14 templates. No missing placeholder found.**

| substitution | group | verdict |
|---|---|---|
| `ALWAYS_BLOCK` | global | OK — pre-commit |
| `ALWAYS_BLOCK_RULE` | global | OK — pre-commit |
| `AMEND_INCIDENT_REF` | global | OK — pre-commit, prepare-commit-msg |
| `BULK_ALLOW_LOGS` | global | **comment-only, by design** — the functional form is `BULK_ALLOW_LOGS_RULE`; the bare name renders the configured value into an explanatory comment |
| `BULK_ALLOW_LOGS_RULE` | global | OK — pre-commit |
| `BULK_ALLOW_MD` | global | **comment-only, by design** — as above |
| `BULK_ALLOW_MD_RULE` | global | OK — pre-commit |
| `BULK_LANE` | global | OK — pre-commit |
| `BULK_LANE_GUARD` | global | OK — pre-commit |
| `CRITERIA_DIR` | global | OK — criteria/README, criteria/check.sh, criteria/stop-gate.sh, doctor.sh, settings.stop-hook.json, setup-hooks.sh |
| `CRITERIA_STRICT_CITATIONS` | global | OK — criteria/check.sh |
| `EVALUATOR_MODEL` | global | OK — agents/evaluator |
| `EVALUATOR_NAME` | global | OK — agents/evaluator, criteria/README, criteria/stop-gate.sh |
| `EVALUATOR_TOOLS` | global | OK — agents/evaluator |
| `KG_DIR` | global | OK — pre-commit |
| `PLAYBOOK_PATH` | global | **comment-only in the hook templates, by design** — LIVE in `kg/scan.py`, where it is declared again |
| `PROTECTED_DEL_ASSIGN` | global | OK — pre-commit |
| `PROTECTED_FROM_DELETION` | global | OK — pre-commit |
| `REGISTRY_BASENAME` | global | OK — registry.md |
| `REGISTRY_PATH` | global | OK — doctor.sh, pre-commit |
| `REPO_NAME` | global | OK — agents/evaluator, criteria/check.sh, criteria/stop-gate.sh, pre-commit, setup-hooks.sh |
| `RULES_DOC` | global | OK — criteria/stop-gate.sh, doctor.sh, pre-commit, prepare-commit-msg, setup-hooks.sh |
| `SERIAL_LANE_NOTE` | global | OK — registry.md |
| `SETTINGS_PATH` | global | OK — doctor.sh |
| `STOP_ESCAPE_VAR` | global | OK — criteria/stop-gate.sh |
| `STOP_REQUIRE_CRITERIA` | global | OK — criteria/stop-gate.sh |
| `STOP_STATE_SUBDIR` | global | OK — criteria/stop-gate.sh |
| `STOP_VERIFY_CMD` | global | OK — criteria/stop-gate.sh |
| `STOP_VERIFY_TIMEOUT` | global | OK — criteria/stop-gate.sh |
| `KG_DIR` | kg | OK — scan.py, merge.py |
| `KG_EXCLUDE` | kg | OK — scan.py |
| `KG_NEVER_OPEN_DIRS` | kg | OK — scan.py |
| `KG_PATH_ROOTS_RE` | kg | **OK — scan.py:67** (the R1 subject) |
| `KG_REMOTE_ROOTS` | kg | OK — scan.py |
| `PLAYBOOK_PATH` | kg | OK — scan.py |
| `REGISTRY_PATH` | kg | OK — scan.py |
| `RULES_DOC` | kg | OK — scan.py |
| `SECRET_AWK` | special | OK — not an `s#` substitution but an insert-and-delete (`/{{SECRET_AWK}}/r` then `/d`) in pre-commit. Verified as such rather than exempted |

Reverse direction: **no placeholder exists in any template without a corresponding substitution.**

### Proof `P22`, and a weakness it found in its own first draft

`P22 — every documented substitution has a placeholder to substitute into.` Static; reads
`install.sh` and `templates/` directly. It checks both directions, keeps the two substitution
groups separate (a KG-only variable is legitimately absent from the hook templates and vice versa),
and **fails if fewer than 20 substitutions parse out of `install.sh`** — a parser that silently
matched nothing would otherwise report a clean sheet forever.

**Draft 1 of this proof was itself an instance of the bug it exists to catch.** It counted a
placeholder named in a *comment* as a live substitution site, so it stayed green under the exact
mutation it was written for — the leftover comment at `scan.py.tmpl:63` reads "install.sh
substituted `{{KG_PATH_ROOTS_RE}}`", which looked like a live site. `P22` now strips comment lines
from code templates, and names the three comment-only-by-design substitutions in an explicit
allowlist rather than weakening the check to absorb them.

**Mutation results — four directions, all confirmed red, all restored byte-identical:**

| # | mutation | result |
|---|---|---|
| M1 | `{{KG_PATH_ROOTS_RE}}` removed entirely (the real R1 bug: `grep -c` → 0) | **FAIL** — `KG_PATH_ROOTS_RE(kg:absent)` |
| M2 | placeholder replaced by a hardcoded list, surviving only in a comment | **FAIL** — `KG_PATH_ROOTS_RE(kg:comment-only)` |
| M3 | `{{QQZX_NOT_SUBSTITUTED}}` added to a template | **FAIL** — reverse direction |
| M4 | `install.sh`'s substitution syntax broken (vacuous-pass guard) | **FAIL** — caught by the reverse check |

Baseline before and after every mutation: **PASS (37 checked)**. `diff -q` confirms
`scan.py.tmpl`, `pre-commit.tmpl` and `install.sh` are byte-identical to their pre-mutation state.

*M4 note, for accuracy: it went red via the reverse check rather than the fewer-than-20 count
guard, because 36 substitutions still parsed. The guard remains as a backstop against a total
parse failure.*

### The pattern, promoted to `PRINCIPLES.md` §4a

**Absence-shaped bugs pass presence-shaped checks.** All three incidents attached: the version mask
that swallowed every decimal (`FINDINGS.md` §1), the empty config value that became a
match-everything regex (§5–6), and the missing placeholder. In each case the check did not merely
miss the defect — it **passed cleanly and reported green**, which is worse than no check at all.
The transferable rule: *a check that can only observe what is present must be paired with one that
asserts what must exist.* Ask what a check would have printed had it examined nothing at all; if
the answer is "the same", it is not yet a check.

## Proof suite

**`22 passed, 0 failed, 3 skipped` — exit 0 — on WSL2, the documented platform.**

`P01`–`P22` all PASS. `H01`, `H02`, `H03` remain `SKIPPED-harness` and print their manual steps.
Only `P22` is new; its mutation results are above. No existing proof was modified.

### A platform trap found while running it, and it is loud

**The same tree gives `5 passed, 17 failed` under Git Bash on Windows.** Cause: the absoluteness
test for `core.hooksPath` is `case $p in /*)` in both `doctor.sh` and `install.sh`'s verify stage.
Under Git Bash an absolute path is `C:/Users/...`, which does not begin with `/`, so a correctly
configured install reports `FAIL core.hooksPath is absolute`, `install.sh` exits non-zero, and 17
install-dependent proofs fail with "install failed". **Nothing is actually misconfigured.** Added
to the `LIMITS.md` platform table and to the README's platform note. Not fixed — outside this
pass's four items, and the fix belongs with a real test on Windows rather than a blind edit.

### Sprawl and drift

| check | limit | actual |
|---|---|---|
| `START-HERE.md` | 80 lines (`P19`) | **80** |
| orchestrator layer | 6 files | **5** |
| `templates/` | unchanged | **14** (was 14) |
| top-level docs | unchanged | **18** (was 18) |
| new files this pass | — | **none** |

## The single thing most likely to break for the first stranger

**Running the proof suite under Git Bash on Windows and concluding the project is broken.** It is
the only failure mode measured this session that produces 17 red proofs on a healthy tree, it looks
exactly like a real defect, and the cause is a one-character-class assumption in a check nobody
would think to suspect. A stranger on Windows will reach for Git Bash before WSL. The README and
`LIMITS.md` now say so above the proof numbers.

Second most likely: reading a green suite as verification of the evaluator or the Stop hook. That
is why the three `SKIPPED-harness` properties stay on the first screen of the README.

## Close-out

| check | result |
|---|---|
| commits made | **none** — `git log` → *"branch 'master' does not have any commits yet"* |
| pushes made | **none** |
| remote configured | **none** — `git remote` → empty |
| anything staged? | no — all changes are untracked / working-tree, for your review |
| the private source repository | **not touched** — two read-only commands only (`ls` of `.claude/agents/`, `git status`). No writes. `HEAD` unchanged at `db9245d` |
| new files in this repo | **none** |

---

# v4 — running it on repositories it was not written for

**Method for this build:** stop reasoning about the documents and execute them. `ADOPT.md` was run
literally against three real public clones with real history, by three agents in parallel, each
told that every question the document forced it to guess was a defect to report. Then two agents
were run **concurrently in one installed repository**, in separate worktrees, doing real work.
Everything below came out of those two exercises or out of the mutation testing they prompted.

## What is still broken, or newly worse — read this first

1. **`H01`, `H02` and `H03` still do not run.** The evaluator catching a planted false claim, the
   Stop hook firing at a real turn boundary, and a fresh agent following the docs unaided are
   still `SKIPPED-harness`. The evaluator remains the component this project argues for and the
   least tested thing in it. Nothing in v4 changed that.
2. **Two of the seven hook rules were dead from v1 to v3, and the suite was green the whole
   time.** The bulk-output exclusion and the protected-deletion guard. This is the worst thing in
   this report and it is not a regression — it is a discovery about how weak "green" was. See
   §"The one that should not have survived".
3. **`P26-M2` is a mutation this suite does not kill.** Narrowing `trim()`'s `[ \t\r]` classes to
   `[ \t]` leaves `P26` green on both platforms, because the line-level CR strip removes the byte
   first. The `\r` in `trim()` is defence against CR appearing mid-line, and **no proof exercises
   that**. Recorded rather than quietly dropped.
4. **The registry is a merge-conflict magnet.** Two agents on separate branches appending rows to
   the same markdown table conflict in git every time, at the same insertion point. Observed. The
   mutex works once both rows are in one checkout; getting them there is manual.
5. **`--only` does not reach the KG templates.** They are copied by a separate loop, so
   `--force --only .kg/merge.py` silently renders nothing. Found while re-rendering during the
   concurrency run. Not fixed, not proof-covered; a `--only` for a KG path is a no-op that reports
   nothing.
6. **The chained-hook-manager path is documented but unproven.** `ADOPT.md` §1 now gives concrete
   mechanics for reconciling with `pre-commit`/husky/lefthook. Step 4 unsets `core.hooksPath`,
   after which `doctor.sh` correctly reports the gate as not live. Nobody has run that path end to
   end.
7. **Git Bash passes 34/34 by asserting two documented degradations, not two full properties.**
   `P13` asserts that `git commit --amend -m` **gets through** there. `P26` passes because MSYS
   grep already stripped the CR. Both say so in their pass line, but a reader skimming
   "34 passed" on Windows is being told less than the number implies.

## Suite numbers, both platforms

| | WSL2 (git 2.34, gawk 5.1) | Git Bash / MSYS (git 2.46, bash 5.2) |
|---|---|---|
| before v4 | 27 passed, 0 failed, 3 skipped | **P13 FAILED**; 26 passed |
| after v4 | **34 passed, 0 failed, 3 skipped** | **34 passed, 0 failed, 3 skipped** |

macOS: statically audited, never run. Native Linux: never run. OpenBSD: never run, and `P25` is
expected to fail loudly there.

## Block B — three foreign repositories, and what they found

Chosen to be structurally unlike each other and unlike the previous two adoptions
(`pallets/click`, `pypa/sampleproject`). Full clones with real history, not fixtures.

| repo | shape | tracked / commits | cross-lane | biggest lane | outcome |
|---|---|---|---|---|---|
| `vuejs/core` | TS monorepo | 705 / 7156 | **28%** | `packages` 569/705 (81%) | **refused** — correctly |
| `gin-gonic/gin` | flat Go | 130 / 2004 | **12%** | `<root>` 53/130 (41%), 66% of commits | installed; gate is **near-decorative** |
| `psf/requests` | src+tests+docs | 130 / 6490 | **24%** | `tests` 42/130 | **refused** (declared `.pre-commit-config.yaml`), then overridden to exercise the rest |

### Defect list 1 — `vuejs/core`

1. **§1 demands a config that no section has told you to create yet.** Chicken-and-egg; the agent
   invented `cp example.config.yml` + edit `REPO_NAME`. **Fixed:** new §0.1.
2. **Exit 2 is undocumented.** §1 said "0 = clear, 3 = refused"; the `REPO_NAME` guard exits 2.
   **Fixed:** full exit-code table in §0.1.
3. **The document's reading order contradicts its dependency graph** (§1 needs what §3 provides).
   Root cause of 1 and 2. **Fixed** by §0.1.
4. **`simple-git-hooks` declared in `package.json` was not detected.** Preflight returned exit 0
   on a repo whose `postinstall` installs hooks. A real adopter would have silently shadowed them
   for every contributor. **Fixed in the mechanism**, proof `P31` including a negative leg.
5. **No way to install without the lane gate**, which §2/§4.1 instruct you to do above ~20%.
   **Fixed:** `--no-lanes`, proof `P30`.
6. **`CRITERIA_DIR` "pick a name that does not collide" with no command to check.** **Fixed.**
7. **§0 asserts an OS-dependent amend guard but never says where to verify which mode is live.**
   **Fixed:** `P13` reports it, and `LIMITS.md` has the row.
8. **The coordination-doc grep offloads a judgement silently** — it matched CI workflow YAML.
   **Fixed:** §4.2 now says what counts as a hit and what does not.
9. **§1's table interleaves by-hand checks and config-driven checks with no signal which is
   which.** **Fixed** by the `enforced` column.

### Defect list 2 — `gin-gonic/gin`

1. **Exit 2 vs documented exit 3** (same as vue #2). **Fixed.**
2. **Config chicken-and-egg**, and the minimal edit is enough to make preflight print `OK` while
   every other field is still fictional. **Fixed**, and §0.1 now says explicitly that preflight
   reads none of it.
3. **"A `0` bucket means you dropped `--no-merges`" is false.** A genuinely empty non-merge commit
   (dependabot squash, `ac95fa6b`) produces one too. **Fixed:** §4.1 gives both causes and the
   command to tell them apart.
4. **The doc has no answer for a "mixed" repo** — real subdirectory lanes coexisting with a large
   undifferentiated `<root>`. `gin` passes the 20% test at 12% while two unrelated new root files
   commit through cleanly (proved by the agent, not inferred). **Fixed:** §2 is now a two-step
   rule whose second step is the size of the biggest lane.
5. **§4.3 tells you to time a `STOP_VERIFY_CMD` that cannot exist yet.** **Fixed.**
6. **No guidance for choosing `CRITERIA_DIR`.** **Fixed.**
7. **No guidance for placing `REGISTRY_PATH`/`RULES_DOC`.** The agent invented `docs/`. **Fixed:**
   explicit rule, including "not at `<root>`" and why.
8. **§3's "empty string disables" guidance is never cross-referenced from §4**, the section ADOPT
   mode actually lands in. **Fixed** via §4.3.
9. **`AMEND_INCIDENT_TEXT` refers to "the generic text" that was never supplied.** **Fixed:**
   supplied verbatim.
10. **`--dry-run` printed the live-install success banner.** **Fixed in the mechanism**, proof
    `P29`.
11. **Stage 3 and Stage 4 test the same thing with no explanation of the difference.** They do
    not: Stage 3's probe uses synthetic lanes in a throwaway worktree. **Fixed** — stated.
12. **Stage 4's probe cannot express a `<root>` collision** (`<root>` is not `mkdir`-able).
    **Fixed:** root-file variant given, with the honest note that it *succeeds*, and why that is
    the finding.
13. **§2 and §1 duplicate the same hook check with no cross-reference.** Noted, not restructured.
14. **The doc never says what to do with `adopt.config.yml`.** **Fixed:** commit it, and why.

### Defect list 3 — `psf/requests`

1. **§1 claimed six hard refusals; the table had seven rows and the code has a different set.**
   `not a git repository` exits 2, not 3. **Fixed** by the `enforced` column.
2. **"An existing agent-coordination system" was documented as a hard refusal and implemented as a
   non-blocking `NOTE`** — reproduced by planting an `AGENT_LOCKS.md` and getting exit 0. Worse,
   the same run printed `OK no conflicting hook, coordination system, or Stop hook` four lines
   above the `NOTE` contradicting it. **Fixed in the mechanism** (the `OK` now withholds the
   coordination clause) **and in the doc** (it is a judgement, stated as one).
3. **The §4.2 grep over-matched CI YAML and missed `.github/AI_POLICY.md`** — the one document in
   `requests` that says *"Absolutely no unsupervised agentic tools"*. **Fixed:** a policy-file grep
   added, plus an explicit "stop and ask a human" outcome that no installer can detect.
4. **The doc described an install mode the installer could not produce.** Confirmed by dry-run and
   real install at 24%: the lane gate installed anyway and blocked a realistic `src/` + `tests/`
   commit. **Fixed:** `--no-lanes`.
5. **The prescribed workaround edited the shared toolkit**, not the target repo — changing
   behaviour for every future adoption, and impossible if `$DF` is read-only. **Fixed** by 4.
6. **Config chicken-and-egg**, forcing the agent into exactly the "copy the config unchanged"
   scenario §3 calls the most damaging thing you can do. **Fixed.**
7. **§4.3 timing cannot run when the doc says to run it.** **Fixed.**
8. **"Reconcile by hand" gives zero mechanics.** The agent overrode the refusal instead. **Fixed:**
   §1 now has a five-step worked procedure — and says plainly that the resulting configuration is
   not proof-covered.
9. **`git config core.hooksPath` exits 1 on an unset key**, which is normal git and unexplained.
   Noted.
10. **`REGISTRY_PATH`/`RULES_DOC` placement unspecified.** **Fixed** (same as gin #7).

## The one that should not have survived

Chasing an `awk:` line in unrelated proof output — read as a warning for three releases — turned
up a **syntax error**:

```
awk: cmd. line:4:   /^bulk\\/[^\\/]+\\/[^\\/]+\.md$/ { next }
awk: cmd. line:4:            ^ syntax error
```

`escre()` escaped for an awk regex **and** for a sed replacement; the composite rule builders then
ran its output through `esc()` a second time. Every `/` became `\\/`. gawk rejected the entire
`EXCLUDED` program, awk exited non-zero, `$EXCLUDED` came back empty, and `[ -n "$EXCLUDED" ]`
read that as *nothing excluded, allow the commit*. The protected-deletion guard failed the same
way. Any pattern containing a slash — **all of them, including the shipped example** — disarmed
both rules.

Verified before the fix, in a real repo:

```
$ git add -f bulk/comp/data.parquet && git commit -m "bulk parquet MUST be blocked"
[master fde4414] bulk parquet MUST be blocked
```

**Why the suite never noticed:** `P16` exercises these keys only when **empty**. `P14` looks for
unresolved `{{VARS}}` — there were none; the value substituted perfectly, into something awk could
not parse. Every other proof staged files the rules were not supposed to block. **Nothing had ever
staged a file the exclusion existed to refuse.** A rule with no positive test is a rule nobody has
run. `P32` now stages three: an artefact that must be refused, the record-shaped exemption that
must still be allowed, and a protected deletion.

## Block C — prior art, and the one thing adopted

`PRIOR_ART.md` lists 46 findings across four areas, each with source, date, type, and
claim-vs-measurement. **One pattern was adopted.**

**Adopted: the evidence-blind grading brief** (`check.sh brief`, `P28`, `D26`). Gate: (a) it
prevents a named failure — `H01`'s own instructions blame "a dispatch that leaked the author's
reasoning", and `FINDINGS.md §3` is a recorded instance; SHADE-Arena measured the general shape
(sabotage success depended on a scratchpad the monitor could not see; best monitor AUC 0.87).
(b) `P28` goes RED without it. (c) one subcommand in an existing template, squarely
verification-positioned. (d) the brief is a shell artifact and is tested as one.

**Rejected on positioning alone** — good engineering that would have made this an orchestration
framework rather than a verification tool:

- **Lease-with-heartbeat + sweeper** (Databricks' `FOR UPDATE SKIP LOCKED` + `lease_expires_at`).
  Gate (a) **passes** — stale registry rows are a real problem, and this build watched two agents
  hit the registry's coordination friction directly. Rejected because a heartbeat needs a running
  sweeper, i.e. a daemon this repo would have to supervise. A *passive* variant (the hook refuses a
  claim older than N hours, no daemon) would be provable in pure shell and should be reconsidered.
- **Pre-write admission broker** (ATM, arXiv 2607.00041, citing a 27.67% merge-conflict rate across
  ~142k agent-authored PRs). Needs a broker process holding global state — strictly outside what a
  git hook can do.
- **Structural/LLM-assisted merge fallback** (Rover). Would put a model call inside `merge.py`:
  non-deterministic, offline-unverifiable, and a dependency. The current behaviour — an unresolved
  conflict logged to `MERGE_LOG.md` — is worse ergonomically and better epistemically.

**Rejected on testability:** different model family for the evaluator (the most credible
improvement on the list, and unobservable without `H01`), hidden-oracle criteria, environment
sealing, evaluator red-teaming, trace auditing, compaction thresholds, context eviction.
**Rejected as already present under another name:** eval-suite-as-CI — `run-all.sh` already exits
non-zero on any failure, and adding a *pass-rate threshold* would mean tolerating failures, which
is the opposite of default-FAIL.

**Counter-evidence kept in view:** Cognition's "Don't Build Multi-Agents" argues subagents need
full traces, not condensed briefs — the direct contradiction of the evaluator design. It is
listed, and the answer given (for a *grader*, the missing trace is the mechanism) is labelled as
an argument, not a measurement.

## Block C4 — two agents, concurrently, in one installed repo

Real clone of `gin-gonic/gin`, default-fail installed post-fix, two `git worktree` lanes, two
sonnet agents dispatched **simultaneously**, each with its own `AGENT_SESSION_ID`.

**It ran, so it ships.** Evidence:

- **Registry mutex.** Both agents appended rows. With both rows live in one checkout, a
  foreign-lane commit was refused, verbatim:
  ```
  BLOCKED (pre-commit): staged paths collide with a LIVE lane owned by another session (rule 1):
    c4-agent-b	render/	render/bson.go
    your AGENT_SESSION_ID=c4-agent-a
  ```
- **KG delta drop-box.** Both dropped `.jsonl` deltas naming the **same node id** on purpose.
  `merge.py` folded them and the conflict landed in `MERGE_LOG.md` rather than being silently
  resolved:
  ```
  - pending: 0 .paths, 2 .jsonl
  - nodes: 1 new, 1 overwritten; edges: 2 new (union)
  - **1 node conflict(s)** — logged, not silently resolved:
    - node `binding/shared-node`: lane-b-...jsonl overwrote ['owner', 'summary'] (last-writer-wins)
  ```
  Edges unioned (2), nodes last-writer-wins. `P33` now pins both, plus the fresh-install crash.

**What the run found, which is the more valuable half:**

- **`docs/LANE_RULES.md` did not exist.** Both agents, independently, followed
  `-> rules: docs/LANE_RULES.md` from a refusal message, found nothing, and reconstructed the
  rules by reading the hook's source. `RULES_DOC` was a **required** config key substituted into
  five files and rendered by none. `P14` and `P22` both pass on this — they check the
  substitution, never the referent. Fixed: `templates/rules.md.tmpl`, proof `P34` (which reads the
  cited paths *out of the rendered hook*, so a future citation is covered the day it is added).
- **The `AGENT_SESSION_ID` downgrade, captured live.** An agent exported it as its first action.
  The harness ran each command in a fresh shell. By commit time it was gone:
  ```
  WARNING (pre-commit): AGENT_SESSION_ID is unset, so I cannot tell whether that row is YOURS.
  WARNING (pre-commit): Warning only — export AGENT_SESSION_ID to make this check blocking.
  [lane-b 3df5134] render: fix stale BSONBuf reference in BSON.WriteContentType doc comment
  ```
  Nothing failed. The safety check just became advisory and the delta was filed under
  `unregistered-`. This is the system's most frequent real failure and it now has a verbatim
  reproduction in `LIMITS.md`, with the fix: put the assignment in the commit command.
- **`merge.py` crashed on a fresh install** — unhandled `FileNotFoundError`, because it assumed
  `scan.py` had already written `nodes.jsonl`. Fixed; `P33`.
- **The KG drop-box is per-worktree.** Deltas dropped inside a linked worktree are invisible to
  `merge.py` in the main checkout. Documented, not fixed.
- **Installing default-fail produces a commit default-fail refuses** (6 lanes). Now documented in
  `ADOPT.md` Stage 3 as the gate working on its own installation.

## Mutation results

Every new or changed proof, mutated individually; each mutation verified as landed by `diff`
before the run, and every file restored **byte-identical** by `diff -q` afterwards.

| mutation | change | result |
|---|---|---|
| `P26-M1` | delete `{ sub(/\r$/, "") }` from the criteria parser | **RED on WSL**; green on Git Bash (MSYS grep pre-strips CR — D22, expected and documented) |
| `P26-M2` | narrow `trim()`'s two `[ \t\r]` classes to `[ \t]` | **GREEN — not killed.** Covered by M1's line, not by an assertion. Recorded, not hidden |
| `P27-M4a` | unquote `$TOP` / `$CRITERIA_DIR` on the stop-gate probe | **RED** at the first install |
| `P27-M4b` | the exact pre-fix line (unquoted, no `\|\| exit 3`) | **RED via the subdirectory pass only** — which is what proves that pass is load-bearing |
| `P28-M1` | grading brief: allow-list → pass-through (deny-list behaviour) | **RED**, naming the leaked field |
| `P29-M1` | remove the `DOCTOR_RAN` guard from the install banner | **RED** — "a run that wrote nothing claimed 'the gate is live'" |
| `P30-M1` | remove the `LANE_RULE` guard from `pre-commit` | **RED** — `--no-lanes` still blocked a two-lane commit |
| `P30-M2` | `doctor.sh` probe ignores lane mode | **RED** — a healthy `--no-lanes` install reports the gate dead |
| `P31-M1` | remove the `package.json` hook-manager check | **RED**; `P17` stayed green, confirming `P31` tests a property `P17` does not |
| `P32-M1` | restore `escre()`'s double-escaping | **RED** — "a bulk artefact COMMITTED CLEANLY — the exclusion rule is failing open" |
| `P33-M1` | `merge.py` assumes the graph exists | **RED** — traceback on a fresh install |
| `P34-M1` | stop rendering the rules doc | **RED**, naming the missing path |

`P13` is not in the table because it was rewritten rather than mutated; it asserts **both**
directions on both platforms, so a change in either would fail it.

## Sprawl

| | before | after | justification |
|---|---|---|---|
| `START-HERE.md` | 80 lines | **80 lines** | `P19`'s ceiling; nothing added |
| `templates/` | 14 files | **15 files** | `rules.md.tmpl` — the file every refusal message cites and nothing rendered. `P34` fails without it (D27) |
| root `.md` files | 18 | **19** | `PRIOR_ART.md`, pre-authorised |

## The single thing most likely to break for the first stranger now

**`AGENT_SESSION_ID` will not be set when it matters, and nothing will fail.**

Every other failure in this system is loud by construction. This one is loud in exactly the wrong
register: it prints three `WARNING` lines and then **commits anyway**. In this build's own
concurrency run it happened to an agent that had explicitly been told to export the variable, had
exported it, and lost it to a harness that starts a fresh shell per command — which is how most
harnesses work. The registry mutex, the whole reason two agents can share a checkout, quietly
became advisory, and the only trace was a `unregistered-` prefix on a file nobody was reading.

The mitigation is documented in three places now and is one line — `AGENT_SESSION_ID=lane git
commit ...` — but a documented mitigation for a silent downgrade is exactly the shape of thing
this repository exists to be suspicious of. The honest fix is for the hook to **refuse** rather
than warn when the registry has live rows and no session id is set. That is a behaviour change
with real blast radius, it needs its own proof and its own mutation, and it did not ship in v4.

## Confirmations

| | |
|---|---|
| commits made | **none** — `git log` → *"your current branch 'master' does not have any commits yet"* |
| pushes | **none** |
| remote configured | **none** — `git remote -v` → empty |
| anything staged | no — all changes are untracked / working-tree, for review |
| the private source repository | **not touched** — never opened this session; mtime still 13 Aug |
| scratch work | `/tmp/df-*` (clones and fixtures) and the session scratchpad only; nothing written inside this repo by any subagent |

---

# v4.1 — three follow-ups, and an audit that generalises them

Small scope, deliberately. Three named items plus one audit. Everything below was mutation-tested
except where the report says otherwise.

## What is still broken, or newly worse

1. **`H01`, `H02`, `H03` still do not run.** Unchanged. The evaluator remains untested.
2. **`P37` is not independently killable.** Its mutation (`exit $rc` → `exit 0`) goes RED at
   *install* time, via `doctor.sh`'s own probe, before `P37`'s assertions are reached. Its
   allow-leg and foreign-rule-leg are negative controls, not separately mutable properties. Same
   honesty class as `P26-M2`.
3. **`P38`'s two ALWAYS_BLOCK legs are not independently killable.** Moving the rule after the
   bulk-lane guard stops it being "always" at all, so the precedence mutation is caught by the
   first leg. The precedence leg is a negative control.
4. **The `AGENT_SESSION_ID` refusal is narrower than it sounds.** It fires only where the old
   warning fired — an actual overlap with a live registry row. An unregistered commit that
   collides with nobody still proceeds, because there is nothing to be wrong about. The variable
   is still ambient state a harness can drop; what changed is that dropping it is now loud.
5. **The chained-hook route is proven for husky only.** lefthook and the `pre-commit` framework
   are described by analogy and have not been run. `P37` tests the shape all three reduce to, not
   any of their own behaviours.
6. **`--only` still does not write the install ledger** for knowledge-graph destinations; only
   `render()` records what it wrote. A `--only .kg/merge.py` run leaves no ledger trace, so a
   later run cannot tell that file was ours. Not fixed, not proof-covered.

## Suite

| | WSL2 | Git Bash / MSYS |
|---|---|---|
| v4 | 34 / 0 / 3 | 34 / 0 / 3 |
| v4.1 | **38 / 0 / 3** | **38 / 0 / 3** |

## 1. `AGENT_SESSION_ID` fails closed

The v4 report named this "the single thing most likely to break for the first stranger". It now
refuses. The message names the variable, shows the per-command form, and names the escape:

```
BLOCKED (pre-commit): AGENT_SESSION_ID is UNSET and these staged paths overlap a LIVE lane:
  lane-alpha	alpha/	alpha/collide.txt
  Without it this hook cannot tell whether that row is yours, so it refuses
  rather than guessing. It used to warn and let the commit through; that is
  how a mutex becomes advisory without anyone deciding to make it advisory.

  If you are an AGENT: set it IN THE COMMIT COMMAND, not once per session --
      AGENT_SESSION_ID=<your-lane-id> git commit -m "..."
  Many harnesses run every command in a FRESH SHELL, so a one-off `export`
  is already gone by the time this hook runs. That is not hypothetical: it
  is how this check was found to be doing nothing.

  If you are a HUMAN committing by hand, and you accept that the mutex
  cannot protect this commit:
      HUMAN_COMMIT=1 git commit -m "..."      (every use is logged)
```

`REGISTRY_ESCAPE_VAR` is a **separate variable from `STOP_ESCAPE_VAR`** on purpose: releasing a
turn boundary and bypassing a lane mutex are different decisions, and sharing one variable would
mean setting one silently granted the other. `install.sh` refuses to accept `AGENT_SESSION_ID` as
the escape variable's name.

**`P04` had to be rewritten.** Its second leg asserted the warn-and-commit behaviour, i.e. it had
become a proof pinning the bug in place. That is worth naming: a proof written against observed
behaviour rather than intended behaviour will defend the bug when someone tries to fix it.

## 2. `--only` reaches the knowledge-graph templates

Fixed rather than removed: `--only` is the only safe form of `--force`, and `--force` without it
has a recorded incident. Both code paths now share one `only_wants()` predicate — the duplication
is what let them drift. A `--only` that matches nothing now says so; silence is what made the
original bug invisible.

`P36` derives its destination list **from `install.sh` itself** rather than hardcoding one, so a
future destination added behind another flat gate fails here rather than in someone's repository.

## 3. The chained-hook-manager path — run, not described

Executed end to end against **real husky 9**, and the documented route turned out to be wrong.

**The harm, reproduced first.** Install with `--allow-declared-hooks` and no reconciliation, then
let a contributor run `npx husky init`:

```
hooksPath now:            /tmp/df-chain2/r/.githooks
hooksPath after husky:    .husky/_
$ git add alpha/p.txt beta/p.txt && git commit -m "two lanes"
[master 982d296] two lanes - default-fail should block this      <-- NOT REFUSED
```

`doctor.sh` caught it: `FAIL a real commit triggers the hook`. That is the argument for running
`doctor.sh` after anything touches hooks.

**Then the chain.** ADOPT's step 4 said `git config --unset core.hooksPath`, which leaves the gate
dead. What actually works needs two preconditions nobody had written down:

| precondition | why | symptom without it |
|---|---|---|
| `core.hooksPath` must be **absolute** | husky's default `.husky/_` is relative, so it resolves against each worktree's own checkout | `FAIL core.hooksPath is absolute` |
| `.githooks/` must be **committed** | the probe worktree has no chain target otherwise | `cannot open .../.githooks/pre-commit`, and doctor correctly refuses to score that as a pass |

With both in place:

```
  OK        core.hooksPath is set
  OK        core.hooksPath is absolute
  OK        core.hooksPath points at a real hooks directory
  OK        a real commit triggers the hook (refused, spanning 2 lanes)
doctor: HEALTHY — hooks are wired and a real commit was refused by the hook.
```

and, through husky's own hook, cross-lane commits and secret-shaped paths are both refused while
single-lane commits pass.

**A defect the real tool exposed.** v4's `package.json` detection matched a top-level config key
only. husky's own documented install is `"scripts": {"prepare": "husky"}` — a **value**, not a key
— and preflight returned `OK no conflicting hook...` on it. Extended to match a manager at the
start of a script value or after a shell separator, while still not refusing a repo that merely
depends on husky (`"husky": "^9.0.0"`) or mentions it in prose (`"description": "a husky
wrapper"`). All three verified; `P31` gained a third leg.

`P37` pins the mechanism **offline** — no npm, no network — with a simulated foreign manager,
because the suite must stay self-contained. The husky run is recorded evidence, not an automated
test, and `ADOPT.md` says so.

## 4. The positive-case audit

`PRINCIPLES.md` §4a-i now states the lesson D28 was an instance of:

> **A rule that only refuses things is only tested by trying to do the thing it refuses.**
> A refusal rule produces no output when it is working and no output when it is dead. Its resting
> state and its broken state are byte-identical, so only an attempt distinguishes them.

Every refusal rule in the hook layer and the criteria checker was then audited against one
question: *has any test ever tried?*

**Already covered — the rule, and the proof that provokes it:**

| rule | provoked by |
|---|---|
| amend ban (rule 2), both legs | `P13` |
| secret refusal | `P02` |
| bulk-output exclusion | `P32` (added v4, for this exact reason) |
| protected deletions | `P32` |
| lane span (rule 1) | `P01`, `P30`, `P37` |
| registry collision, identified session | `P04` |
| registry collision, unidentified session | `P35` (new) |
| criteria: empty evidence | `P09` |
| criteria: assertion-as-evidence | `P09` |
| criteria: non-resolving citation | `P09` |
| criteria: status not `pass` | `P09`, `P21`, `P26` |

**NOT covered — now `P38`:**

| rule | how it had been "covered" |
|---|---|
| **`ALWAYS_BLOCK`** | a proof grep'd the **rendered hook text** for the pattern. That is a presence check on a string — precisely the shape that let the escaping bug through. The text was there; the rule was never exercised |
| **`ALWAYS_BLOCK` precedence over the allowlist** | documented as "tested first so it wins". Never tested |
| **`BULK_ALLOW_LOGS`** | the logs exemption had never allowed anything. An allowlist that does not allow is a block rule wearing a permit's name |
| **criteria: missing `verified_by`** | not exercised |
| **criteria: missing `timestamp`** | not exercised |
| **criteria: missing `statement`** | not exercised |

**None of the six was broken.** That is not reassurance. It is a sample of one, and the two rules
that *were* broken were found by asking the same question two weeks later.

## Mutations

| mutation | change | result |
|---|---|---|
| `P35-M1` | refusal reverted to a warning | **RED** — "the downgrade is back" |
| `P35-M2` | escape releases but writes no log | **RED** — "an unlogged bypass is the original bug" |
| `P36-M1` | flat `[ -z "$ONLY" ]` gate restored on the KG block | **RED**, naming `.kg/scan.py .kg/merge.py` |
| `P37-M1` | `exit $rc` → `exit 0` | **RED**, but at install time via doctor's probe — not independently killable (see above) |
| `P38-M1` | `ALWAYS_BLOCK` rule never emitted | **RED**; `P16` stayed **green**, confirming `P38` covers what `P16` does not |
| `P38-M2` | allowlist evaluated before `ALWAYS_BLOCK` | **RED**, via the first leg — moving the rule after the bulk-lane guard stops it being "always" at all |

All targets restored byte-identical (`diff -q`).

## Sprawl

`START-HERE.md` **80 lines**. `templates/` **15** — unchanged. Root `.md` **19** — unchanged. One
new config key (`REGISTRY_ESCAPE_VAR`), one new substitution (39 checked by `P22`, was 38).

## The single thing most likely to break for the first stranger now

**A fresh clone runs zero hooks and says nothing** — and now that the loud failures are louder,
this is the quiet one left.

`core.hooksPath` is local config and is never committed. Clone the repository, and every mechanism
in it is present, correct, and inert. There is no message, no exit code, no artefact: the first
commit simply succeeds. `setup-hooks.sh` fixes it and `doctor.sh` detects it, but both require
someone to know to run them — and the v4.1 chaining work added a second instance of the same
shape, because `.githooks/` being untracked breaks the chain in exactly the way that only a probe
worktree reveals.

Everything this build fixed was a case of the system saying the wrong thing. This one is the
system saying nothing at all, which is the harder class, and it is not fixable from inside a git
hook — a hook that is not running cannot report that it is not running. The honest mitigations are
documentation and `doctor.sh`, and both are already in place, which is precisely why this is now
the top of the list rather than something waiting to be fixed.

## Confirmations

| | |
|---|---|
| commits made | **none** — `git log` → *"your current branch 'master' does not have any commits yet"* |
| pushes / remote | **none** — `git remote -v` empty |
| anything staged | no |
| the private source repository | **not touched** — mtime still 13 Aug |
| scratch | `/tmp/df-chain*`, `/tmp/df-verify`, `/tmp/df-bulk`, session scratchpad. Nothing written inside this repo except the tracked changes above |

---

# v4.2 — the shipping pass, and a sibling repository that claims nothing

Two blocks. A publication pass over this repository — **no new capability, by rule** — and a
separate repository for the research profile, marked unproven and left that way.

## What is unproven or newly worse — first

1. **`H01`, `H02`, `H03` still do not run.** Unchanged since v2. The evaluator remains the thing
   this project argues for and the least-tested thing in it.
2. **`paper-trail` has been executed against nothing.** It is `git init` only, ten files, marked
   `status: unproven` in its README's first line. Its two extracted tools have **never been run on
   any input** and refuse to execute from the command line. Everything in it is a hypothesis.
3. **Two throwaway git repositories were sitting in this tree the whole time.** `r/` and
   `testrepo/`, 63 files, each with its own `.git` and its own commit — leftovers from a `/proc`
   amend-guard investigation that predates v3. **`git add -A` would have staged them as broken
   gitlinks**, and the first public commit would have carried two submodule references pointing at
   commits that exist on no remote. Found by looking, not by any check. D34.
4. **The quickstart's own verification command reported failure on a successful run.** It told the
   reader to expect "at least 1" from `grep -c '^status: fail'` — but after a run where every
   criterion was proven, the count is 0 and grep exits 1. Fixed, but it shipped in the first draft
   of the single most-read block in the repository.
5. **"60 seconds" was not true**, measured at ~3 minutes on a one-line change. Fixed by measuring
   and saying so rather than by trimming the claim.
6. **The evidence base is still five code-shaped repositories and one author.** Now stated above
   the fold in the README, item 4.
7. **`--only` still writes no ledger entry for knowledge-graph destinations** (carried from v4.1,
   unfixed). **The chained-hook route is proven for husky only.** **Three mutations are not
   independently killable** (`P26-M2`, `P37-M1`, `P38-M2`).

## Suite — both platforms, by id

**WSL2: 38 passed, 0 failed, 3 skipped.** **Git Bash / MSYS: 38 passed, 0 failed, 3 skipped.**
No regression; Block A added no capability, so no proof changed.

`P01` cross-lane rejected · `P02` secret rejected · `P03` single-lane passes · `P04` registry
blocks a foreign lane · `P05` worktrees inherit hooks · `P06` install idempotent · `P07` foreign
hook refused · `P08` evaluator read-only · `P09` unproven criterion stays FAIL · `P10` stop-gate
blocks/releases · `P11` stop-gate fails open · `P12` escape logged · `P13` amend refused, both
legs · `P14` no unresolved template vars · `P15` KG scan deterministic · `P16` empty config
disables · `P17` declared hook manager refused · `P18` doctor detects live and inert · `P19`
orchestrator resolves from any subpath · `P20` advisory needs no install · `P21` advisory format
accepted by the checker · `P22` every substitution has a placeholder (39) · `P23` drive-letter
paths · `P24` CRLF config renders · `P25` autocrlf clone gets LF shell · `P26` CRLF criteria
default to FAIL · `P27` spaced path · `P28` grading brief redacts · `P29` dry-run claims nothing ·
`P30` `--no-lanes` drops only the span check · `P31` package.json hook manager refused · `P32`
bulk exclusion and deletion guard actually block · `P33` merge.py on a fresh graph logs conflicts
· `P34` cited documents exist · `P35` unset `AGENT_SESSION_ID` fails closed · `P36` `--only`
reaches every destination · `P37` gate refuses when chained · `P38` rules that had never refused
anything.

**Skipped, named:** `H01` evaluator catches a planted false claim · `H02` Stop hook fires at a
real turn boundary · `H03` fresh agent orchestrates from the docs alone. Neither passes nor
failures.

## A1 — the quickstart, and the 11 defects a fresh agent found in it

A quickstart was written, then extracted to its own file and handed to a subagent with **no other
context**: a real clone of `pallets/itsdangerous`, and an instruction that going to look for other
documentation was itself the finding. It came back with 11 defects. All 11 were fixed in the
document; the run was not re-staged.

| # | defect | fix |
|---|---|---|
| 1 | "act as the orchestrator" silently conscripts the reader into `START-HERE.md` → `METHOD.md` in full, unsized and unmentioned | the paste block is now explicitly a **narrowed first run**, with the deferred parts named |
| 2 | **`grep -c '^status: fail'` expects ≥1, returns 0 and exits 1 after a fully successful run** | split into two named checkpoints; "0 at the end is a success, not a failure" stated |
| 3 | the four mode checks must not be `&&`-chained; the warning lives in `START-HERE.md`, not where a user pastes | warning restated at the point of use |
| 4 | the quickstart's *own* verification block has the same footgun — `grep -c` exits 1 on zero and would swallow the next command | warned explicitly, with the reason |
| 5 | "something small and real" — no bound given, agent had to invent one | bounded: verifiable in one command, obviously done or not; "not refactor the parser" |
| 6 | **"lane" used and never defined**; `AGENT_SESSION_ID` referenced in a template used in advisory mode | both defined in a closing vocabulary note; "write `n/a` in advisory" |
| 7 | the method's own rule *never verify your own work in your own context* appears nowhere in the pasted prompt | now called out as **deliberately omitted** and first to add, with `check.sh brief` named |
| 8 | RUN_LOG has seven sections; the instruction said "fill in Criteria", the file demands more | the block now says to leave the rest and write `n/a — advisory first run` |
| 9 | the `revert to` field offers a three-way choice explained only inside the template | covered by 8 |
| 10 | `doctor.sh` / `HEALTHY` introduced with no definition and no fallback | out of the quickstart's scope; mode determination is unambiguous when check B prints nothing |
| 11 | "60 seconds, nothing installed" invites surprise when proving a criterion means building a venv to run `pytest` | heading changed to "first run"; cost line separates the loop from the proof and quotes the measured 3 minutes |

**What it got right, which is the part worth keeping:** asked what the tool *is*, having never read
the README, the agent answered — a layer that forces falsifiable criteria before the work and
citations instead of self-assessment, hooks optional, and nothing in advisory mode stops an agent
from lying except having been asked not to. That is the thesis, so the block conveys the point and
not merely the steps.

## A2 — first-run honesty, above the fold

The README's "Read this before anything else" now carries five items before any feature
description: measured platforms and scores; the three `SKIPPED-harness` properties spelled out;
advisory mode ships no grader (with the two-of-three-runs-over-budget measurement); **n=5
repositories and one author, all code-shaped, no independent review**; and **no badge, because the
CI workflow has never run** — a green badge for a workflow that has never executed being the exact
substitution this project objects to.

## A3 — licence and housekeeping

`LICENSE` present, MIT, standard text, consistent with the README's one-line statement; no
conflicting per-file headers anywhere (there are no per-file headers at all). `MANIFEST.md` was
**out of date** and was reconciled: it listed 11 of 15 template files, missed `doctor.sh.tmpl`,
`rules.md.tmpl`, `RUN_LOG.md` and `task-prompt.md`, and still named `blueprint.config.yml`, which
has been `example.config.yml` for three versions. Now complete — verified by iterating the actual
file list against it.

`CONTRIBUTING.md` now says plainly: **a PR that changes enforcement behaviour without a
mutation-tested proof will not be merged.** Not "should include one". It defines what
mutation-tested means (break it, watch red, restore byte-identical, watch green, *put the mutation
in the PR description*), and states two honest exemptions — prose, which is verified by fresh
agent instead, and mutations that cannot be isolated, which must be *declared* rather than
omitted. It also carries the §4a-i obligation: a rule that refuses needs both a test that provokes
the refusal and one that the permitted case is still permitted.

`.gitignore` gained the scratch shapes, `*.err`, and the editor/OS artifacts it lacked
(`*.orig`, `*.rej`, `*.swo`, `*.tmp`, emacs lock/autosave, `Thumbs.db`). Artifact sweep across the
tree returns nothing.

## A4 — the identifier scrub

**Methodology.** The pattern list was derived **mechanically from the private source repository
itself**, not written from memory: every top-level name plus the second-level names under its
seven code-bearing directories, reduced to identifier form. Each was matched with word boundaries,
case-insensitively, against every file in the tree. Generating the list from the source rather
than recalling it is the whole point — a scrub that greps for the leaks you remember cannot find
the one you forgot, and all three below are ones nobody remembered. The literal pattern list is
deliberately not published.

**Counts.** 41 files scanned · 205 patterns tested · 23 matched · 20 judged generic-word
collisions (`proofs`, `state`, `dispatch`, `summary`, `orchestrator`, `architecture`, `loop`, …) ·
**3 real leaks fixed** · **0 project-specific identifiers remaining**.

**The three:** a pair of source filenames quoted verbatim in `DIVERGENCE.md` as commit-subject
examples; a status-dashboard lane, its generator and a lane-local dispatch script named by real
path in `MANIFEST.md`'s not-shipped table; and a **component-local config path inside a shipped
template's docstring** (`templates/kg/scan.py.tmpl`) — that one would have been rendered into
every adopter's repository. All generalised rather than deleted, so the lesson each was attached
to survives.

**Also removed:** this repository's own reports confirmed non-interference with the source repo by
naming its path, which leaked a project name and a local directory layout for no benefit. Now "the
private source repository".

**Explicitly confirmed:** no source lane names, no component names, no absolute paths, no personal
identifiers. Fictional illustrative paths (`/home/jdoe/tools`, `C:/Users/First Last`,
`/mnt/bulk_volume/`) were checked and kept — they are examples, not leaks.

## A5 — staged, not committed

`git add -A` run. **41 files, 12,484 insertions.** `r/` and `testrepo/` correctly absent.
Full `git status` and `git diff --cached --stat` were printed to the terminal for review.

**Suggested first-commit message** (not run):

```
Initial public release: default-fail v4.2

A method for unattended AI-agent work in a git repository, and evidence-bound
gates that enforce it — where the gates themselves are proof-tested and the
times they were found broken are published.

38 proofs pass on WSL2 and Git Bash; 3 properties need a live agent harness and
report SKIPPED-harness rather than being faked green. Adopted against five real
public repositories. Every mechanism carries the incident that produced it.
```

**Suggested repository description** (not run): *Evidence-bound gates for unattended AI-agent work
in git — with the proofs, and the times the gates were found broken.*

## Block B — `paper-trail`

`~/Documents/paper-trail/`, `git init` only. **No commits, no remote, nothing staged.**

**Name.** `paper-trail` — it names the mechanism (a declared link from a number in prose back to
the artifact that produced it) and the pun on research papers is accurate rather than decorative.
**Rejected: `claim-check`** — accurate, and the leading candidate, but `default-fail` already ships
`check.sh` and the two are designed to be installed together; two things called "check" produces
"which checker said that?" within a month. **Rejected: `receipts`** — memorable but uninformative,
and it oversells: a receipt proves a transaction happened, whereas this establishes only that a
link is declared and resolvable.

**Inventory** — 10 files, 819 lines:

| file | lines | what |
|---|---|---|
| `README.md` | 85 | `status: unproven` in line 1; the `p=0.66` incident as the opening; the four research failure modes; the boundary table |
| `TODO.md` | 98 | what must be proven before any claim — §1 is the blocking item |
| `METHOD-RESEARCH.md` | 125 | the four failure modes and the practice for each, including both tokenizer lessons |
| `PROVENANCE-SPEC.md` | 89 | the declared link format and the three distinct failures a checker must not conflate |
| `LIMITS.md` | 67 | the suppression finding, the unscoreable population, inherited limits |
| `DECISIONS.md` | 72 | D1–D4: separate repo, the name, marked unproven, why no proofs yet |
| `tools/claims.py` | 172 | extracted claim-checker, generalised, **never run** |
| `tools/groundtruth.py` | 111 | extracted precision/recall scorer, **never run** |
| `LICENSE`, `.gitignore` | 30 | MIT; scratch patterns |

**The boundary, stated in its README:** `default-fail` supplies lanes, the registry mutex,
default-FAIL criteria, the read-only grader, the Stop hook and the generic knowledge graph;
`paper-trail` supplies provenance conventions, mechanical claim-checking, ground-truth scoring, and
the research-specific *use* of the graph. Its rule: **if you are copying a file out of
`default-fail`, stop — that is the drift.** The justification is not theoretical: this repository's
`PROVENANCE.md` already carries the ahead-of-source table produced when two copies of one blueprint
diverged.

**Carried over, generalised, never with project specifics attached:** the KG conventions (stable
repo-relative ids, sorted output, no wall-clock in the artifact, `--verify` drift check, the
never-open guarantee); the claim-checker including **both tokenizer lessons** — the version mask
that swallowed every decimal and returned `ok` on the exact fabrication it existed to catch, and
structural tokens that must not split into stray numerals; the provenance link format; ground-truth
scoring reporting **precision and recall separately**, with the note that registering a second
ground truth moved precision 0.71 → 0.89 while the extraction was byte-identical, so **the score is
a property of the pair, not of the instrument**; and the suppression finding, stated three times
because it is the number most likely to be quoted without its denominator.

**What it deliberately does not do:** claim to work. Both tools exit non-zero from the command line
with an explanation. `status: unproven` is in the README's first line and repeated at the top of
every other document. No test suite, no proofs — because mutation-testing attaches to *claims*, and
this repository makes none. `TODO.md` names the exact mutations required first, including
re-widening the version mask to confirm the checker then passes the planted fabrication, and
breaking a ground-truth row to confirm **recall** moves while precision does not.

**Extraction was read-only:** `ls`, `find`, `grep`, `sed -n`, `head`. No write command was issued
against the source at any point.

## The single thing most likely to break for the first stranger who clones this

**They will read the quickstart, run it, and conclude the system works — when what they have seen
is the system's *paperwork* working and nothing else.**

The fresh-agent run is the evidence. It completed the loop correctly, produced a well-formed
RUN_LOG with resolving citations, and then said, unprompted, that in advisory mode "nothing stops
an agent from lying in RUN_LOG.md except the agent having been told to fill it in honestly". It
was right, and it worked that out *despite* the quickstart rather than because of it — the first
draft had no such warning, and a less careful reader would not have.

The quickstart now says so in a "what you have NOT seen" section. But the gap between *watching an
agent write criteria that default to FAIL* and *having a gate that refuses anything* is exactly
the gap this project exists to make visible, and the quickstart is the one document whose job is
to be persuasive quickly. Those two pressures point in opposite directions, and the honest one is
the one that loses readers.

Everything else that could break is loud. This one is a reader forming a belief that is one step
too generous, from a document that is trying to be welcoming.

## Confirmations

| | |
|---|---|
| commits, either repo | **none** — `git log` in both: *"does not have any commits yet"* |
| pushes | **none** |
| remotes, either repo | **none** — `git remote -v` empty in both |
| `default-fail` | **staged** (`git add -A`), 41 files, awaiting the operator's review |
| `paper-trail` | `git init` only — **not staged**, as specified |
| the private source repository | **not modified** — read-only commands only; directory mtime unchanged. A `git status` cross-check was attempted and timed out after 2 minutes on that tree, so the evidence is mtime plus the absence of any write command |
| new capability in Block A | **none** — no proof changed; 38/0/3 before and after |

---

# v4.3 — publication pass: audit, strip, present, and remove history

Five phases, in order, each gated on the previous. History was removed **last**, when it was no
longer the safety net.

## Phase 1 — backup

`~/Documents/default-fail-prepub-backup-20260814T210840Z/`, full tree **including `.git`**.
Verified two ways before anything else ran: **104 files both sides**, and a recursive
path-relative SHA-256 of every file's checksum, **identical**
(`cea27a87fcbd5694…c911b1efe3`). Restore:

```sh
rm -rf ~/Documents/default-fail && \
  cp -a ~/Documents/default-fail-prepub-backup-20260814T210840Z ~/Documents/default-fail
```

## Phase 2 — audit result: nothing required deletion

41 files, 813 KB. Every category checked came back clean:

| check | result |
|---|---|
| nested git repos at any depth | **none** — only the top-level `./.git`. `r/` and `testrepo/`, found by eye in v4.2, have not returned |
| scratch / editor artifacts | **none** — `*.bak *.orig *.rej *.tmp *.swp *.swo *~ .DS_Store Thumbs.db __pycache__ .pytest_cache node_modules .venv *.pyc` all absent |
| run state, logs, ledgers | **none** — no `escapes.log`, no counter files, no `.criteria/` `.kg/` or `agent-gate/` instances. The only `RUN_LOG.md` is `templates/RUN_LOG.md`, the template |
| binaries | **none** — every file is text |
| over 100 KB | **two, both justified** — `proofs/run-all.sh` (123 KB, the acceptance test, is the product) and `BUILD_LOG.md` (100 KB, flagged below) |
| secrets / tokens / keys | **none** — every address is `example.com` or `*.invalid`; every URL is a public reference |
| absolute paths | all fictional (`/home/jdoe`, `/home/collector/`, `C:/Users/First Last`, `/mnt/bulk_volume/`) or structural discussion of Windows path shape |

**Identifier scrub.** Pattern list derived **mechanically from the private source repository's
directory names**, not from memory — widened this pass from 205 patterns to **372** by including
five more second-level directories. Reading names only; no file contents were read from the source.

**41 files scanned · 372 patterns tested · 27 matched · 23 generic-word collisions · 4 kept by
decision and flagged · 0 unresolved.** The literal pattern list is not published.

The wider list surfaced what the narrower one had missed: **source lane-name prefixes** on three
document names, and a `git status` excerpt pasted into an old decision entry that carried a source
lane path. Four redactions, recorded in `DECISIONS.md` D39 *before* execution.

## Phase 3 — strip

**Zero files deleted.** The audit found nothing requiring deletion; v4.2's cleanup had already
removed the only genuine offenders. Four content redactions applied, each printed as it ran.

| | WSL2 | Git Bash |
|---|---|---|
| before strip | 38 / 0 / 3 | 38 / 0 / 3 |
| after strip | **38 / 0 / 3** | **38 / 0 / 3** |

Nothing load-bearing was touched, which is the expected result of deleting nothing.

## Phase 4 — presentation

- **README restructured** to: one-sentence description → the problem in two paragraphs → the
  quickstart. No wall of prose before a reader can act.
- **A duplicate quickstart was found and renamed.** The page had *two* sections a reader could
  reasonably treat as "the quickstart" — the advisory one and a "Five-minute quickstart" that was
  actually the install path. The second is now **"Enforced mode — install the gates"**.
- **Honesty block** moved directly under the quickstart as "Before you trust any of this": both
  platforms at 38/0/3, macOS statically audited only, Linux never run; `H01`/`H02`/`H03`
  `SKIPPED-harness` so a green suite has **not** verified the evaluator or the Stop hook;
  advisory mode ships no grader; **n=5 repositories, one author, all code-shaped, no independent
  review**; and no badge until CI has actually run.
- **Findings section rewritten tight**, five specific items, each linking to its evidence: the
  claim-checker that returned `ok` on the exact fabrication it was built to catch; the quality gate
  that passed all four fabricated summaries and failed the clean one; two of seven hook rules dead
  across three releases behind a green suite; a proof that had become a proof pinning a bug in
  place; hook-manager detection that missed husky's documented install form.
- **Quickstart ends with what it did *not* prove** — nothing refused anything, no grader ran — and
  now gives the literal one command to reach enforced mode (`install.sh --preflight`, which writes
  nothing).
- **Prior art** section kept as-is: git-as-mutex is convergent with published parallel-agent
  harness work; evaluator separation and Stop hooks come from published harness design.
  Convergence is not novelty.
- **`.github/ISSUE_TEMPLATE/bug_report.md` added**, asking first for the **proof id** (and
  treating "no proof covers this" as a finding), then platform, `git --version`, awk
  implementation, and harness.
- **Link and render checks:** 30 internal links, **0 broken**; 0 broken anchors; 0 malformed
  tables; 0 badges. Code-block width fixed on `README.md` and `START-HERE.md` (now 0 lines over
  88 characters).

## Phase 5 — history removed

`git log` confirmed **no commits existed**, so nothing that was ever committed was erased.
`rm -rf .git`, top level only. Survivors confirmed present: `.gitignore`, `.gitattributes`,
`.github/`, `LICENSE`.

**On `.githooks/`:** the instruction to preserve it assumed this repository contains one. It does
not, and should not — `.githooks/` is what `install.sh` *generates into a target repository*. Here
the product is `templates/pre-commit.tmpl` and its siblings. Nothing of that name existed, so
nothing of that name was removed; saying "preserved" would have been a false confirmation.

**Then the suite was run again with no git repository present** — because "every proof builds its
own fixture" is a belief until it is checked, and a stranger who downloads a zip rather than
cloning arrives in exactly this state:

| | WSL2 | Git Bash |
|---|---|---|
| with no `.git` at the toolkit root | **38 / 0 / 3** | **38 / 0 / 3** |

No proof assumed an initialised repository at the toolkit root.

## Flagged for the operator — kept, not stripped

1. **`BUILD_LOG.md` (100 KB).** Roughly a third is build-session bookkeeping — per-session
   confirmation tables, "what I did this pass" narrative — rather than findings. **It is also the
   evidence that makes every claim on the README checkable**, so stripping it silently would
   remove the thing that makes the project credible. *Proposal, for you to accept or reject:*
   split it into `FINDINGS`-grade content (the defect lists, the mutation tables, the platform
   numbers, the foreign-repo runs) and an appendix or separate `BUILD_LOG.md` for the
   session-by-session narrative. I have not done this — it is a judgement about what you want the
   repository to be, and the destructive-action rule says keep and flag.
2. **Three generic document names retained** — `ORCHESTRATOR_PLAYBOOK.md`,
   `CONCURRENCY_PROTOCOL.md`, `AGENT_CONTEXT.md` — in `MANIFEST.md` and `PROVENANCE.md`, now
   **without** their source lane prefixes. They are ordinary names any project might use, and both
   files need them to explain what was deliberately not shipped. If you would rather they went
   entirely, they are three `sed` commands.
3. **`ACTIVE_AGENTS.md` retained.** It appears as a generic registry-shaped filename in a
   **detection heuristic** that must match common names in a stranger's repo (`install.sh`,
   `ADOPT.md`), and as the running example in `ARCHITECTURE.md`. Verified **not** hardcoded in
   `templates/pre-commit.tmpl`, which correctly uses `{{REGISTRY_PATH}}`. One verbatim transcript
   in `LIMITS.md` quotes a warning that named it literally; that message no longer exists in the
   product, and the surrounding text already says the transcript is now impossible.
4. **`VERIFY.md` has 6 code lines over 88 characters** and will scroll horizontally on GitHub. My
   reflow attempt did not match the exact whitespace and I stopped rather than risk mangling a
   command a reader will paste. Cosmetic, in a secondary document.
5. **`BUILD_LOG.md` and `LIMITS.md` contain code lines over 88 characters that I deliberately
   did not touch** — they are verbatim captured terminal output. Reflowing evidence would falsify
   it.
