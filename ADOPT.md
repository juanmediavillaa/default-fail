# ADOPT.md — install this system into a repository you have never seen

**You are an agent. This is a runbook, not an essay. Execute it in order.** Every stage has a
verification step and a stated rollback. If a stage's verification fails, roll that stage back and
report — do not proceed to the next stage with a broken one behind you.

## 0. Orientation (read once, ten lines)

1. This is a coordination and verification system for repositories where AI agents write code
   unattended, in parallel, with permission prompts disabled.
2. It gives you: **lanes** (one commit touches one top-level directory), a **registry** (a
   markdown table the pre-commit hook parses as a mutex), an **amend ban**, **secret refusal**,
   a **fresh-context evaluator** (a read-only subagent that grades work it did not produce),
   **default-FAIL criteria contracts**, and a **Stop hook** that blocks a turn from ending while
   criteria are unproven. A **knowledge graph** layer is optional.
3. It costs: one pre-commit hook (~50 ms), one Stop hook (~50 ms plus whatever you configure as
   the repo's own verification), one top-level directory for contracts, one registry file, and
   the discipline of writing down what must be true before you claim it is.
4. It assumes: **git ≥ 2.31**, a **POSIX shell** with `awk`/`sed`/`grep`, and an **agent harness
   that supports subagent definitions and a Stop hook**. Linux or WSL for the strongest amend
   guard (it reads `/proc`); macOS degrades silently — see `LIMITS.md`. Python ≥ 3.9 only for the
   optional graph layer. `python3` is used for exactly one optional step (merging into an existing
   harness settings file) and its absence produces a loud failure, never a silent skip.
5. It does not assume network access, a package manager, or any file outside this folder.

Everything you need is in this directory. If a step below needs knowledge that is not written
down here, that is a **defect in this document** — say so in your report.

---

## 0.1 Make a throwaway config FIRST — you cannot run §1 without one

Three independent adoption runs against real repositories all stopped here, and all three
invented the same missing step. §1 tells you to run `install.sh --preflight --config
<your.config.yml>`; the only instruction for where a config comes from is in §3, which you
reach *after* the §2 mode decision, which you reach *after* §1. The dependency graph and the
reading order disagree. Do this:

```sh
export DF=/path/to/this/folder          # every command below uses it
cp "$DF/example.config.yml" ./adopt.config.yml
```

Now edit **exactly two lines** and nothing else:

```
REPO_NAME:     <this repo's directory name>
REGISTRY_PATH: docs/AGENT_LANES.md      # any path; you will replace it in §4
```

`REPO_NAME` matters immediately: the installer refuses to run while it still says
`meridian-tides`, and that guard is the whole reason this step cannot be skipped. Everything
else stays fictional for now — **preflight does not read any of it.** You will derive the real
values in §4 and rewrite the file before you install anything.

> This is the one moment where the shipped example values are safe to leave in place, because
> nothing is being written. Carrying them past §4 is the single most damaging thing you can do
> here (§3). Two of the three trial runs noted the tension; it is real, and this paragraph is
> the resolution.

**Exit codes, in full.** §1 used to say only "0 = clear, 3 = refused". The third one is the one
you will actually hit first:

| exit | meaning | what to do |
|---|---|---|
| 0 | no refusal condition fired | continue |
| 2 | **usage or config error** — bad flag, missing `REGISTRY_PATH`/`RULES_DOC`, `REPO_NAME` still the example, not inside a git repository | fix your config or your command. This is not a finding about the repo |
| 3 | **refusal** — the repo has something that would be damaged | stop and report. §1's table names each one |

---

## 1. Refusal conditions — check these FIRST

**In each of these cases you report and stop. You do not install over it, and you do not work
around it.** Installing a coordination system on top of an existing one leaves two half-wired sets
of rules and no way to tell which fired — strictly worse than having neither.

The **enforced** column is the one to read. It says what `install.sh` actually does, which is not
the same for every row — an earlier version of this table claimed it was, and an adoption run
caught the lie by planting an `AGENT_LOCKS.md` and watching preflight return exit 0.

| condition | how to check | enforced | why it matters |
|---|---|---|---|
| not a git repository | `git rev-parse --show-toplevel` | **exit 2**, not 3 | there is nothing to hook. It is a usage error, not a property of the repo |
| dirty working tree | `git diff --quiet HEAD` | **refusal (3)** | an install landing on uncommitted work cannot be told apart from it, or reverted separately |
| an existing `core.hooksPath` that is not this system's | `git config core.hooksPath` | **refusal (3)** | installing silently repoints **every** hook in the repo |
| an existing `pre-commit` that is not this system's | `.git/hooks/pre-commit`, or the configured hooksPath | **refusal (3)** | it gets shadowed or overwritten |
| an existing Stop hook in the harness settings | grep the settings file for `"Stop"` | **refusal (3)** | two Stop hooks both block and you cannot tell which |
| an existing subagent under `EVALUATOR_NAME`, or a foreign `CRITERIA_DIR` | `ls <AGENTS_DIR>/<EVALUATOR_NAME>.md`, `ls <CRITERIA_DIR>/check.sh` | **refusal (3)** | it would be overwritten by something with the same name and different behaviour |
| a **declared but not yet installed** hook manager | `.pre-commit-config.yaml`, `.husky/`, `lefthook.yml`, `.simple-git-hooks.json`, **or a `simple-git-hooks` / `husky` / `pre-commit` key inside `package.json`** | **refusal (3)** | these write `.git/hooks/` only when their own install command is run, so a clean `.git/hooks` in a fresh clone proves nothing. Setting `core.hooksPath` then **silently shadows** them for every contributor who has run it. Reconcile by hand (below), then `--allow-declared-hooks`. Proof `P17`, `P31` |
| an existing agent-coordination system | a registry-shaped table, an agent lock file, another `AGENTS.md` protocol | **NOTE only — you decide** | whether a `AGENT_LOCKS.md` in the tree is a live protocol or a dead file is a judgement about the project, not a property the installer can read. It prints what it found and withholds the "no coordination system" clause; **the refusal is yours to make** |

Six of the eight are hard refusals in `install.sh`. The other two are called out above for exactly
what they are: one is a usage error, and one is a judgement the tool refuses to fake.

### If a hook manager is declared: what "reconcile by hand" actually means

**This route is now proven end to end against husky 9 on a real repository** (`BUILD_LOG.md`,
`D31`). Earlier versions of this section described a route that ended in a dead gate — its step 4
told you to `git config --unset core.hooksPath`, after which `doctor.sh` correctly reports the
gate as not live. That was wrong, and it was wrong because nobody had run it. Below is what
actually works, and the two preconditions the run discovered.

The shape of the fix is the same for husky, lefthook and the `pre-commit` framework: **let the
other manager keep `core.hooksPath`, and have its hook call ours.**

```sh
# 0. Install the other manager the way its own docs say (this sets core.hooksPath itself):
npx husky init            # or: lefthook install / pre-commit install

# 1. Install this system's FILES, without letting it claim the hook path:
bash "$DF/install.sh" --config adopt.config.yml --allow-declared-hooks

# 2. Point core.hooksPath back at the OTHER manager, and make it ABSOLUTE (precondition 1):
git config core.hooksPath "$(git rev-parse --show-toplevel)/.husky/_"

# 3. Chain: have the other manager's hook invoke ours.
#    .husky/pre-commit  (for pre-commit-framework, add a `repo: local` hook with
#                        entry: .githooks/pre-commit, pass_filenames: false)
cat >> .husky/pre-commit <<'EOF'
. "$(git rev-parse --show-toplevel)/.githooks/pre-commit"
EOF

# 4. COMMIT .githooks/ (precondition 2) — see below for why this is not optional:
git add .githooks && git commit -m "chore: commit hooks so worktrees and the chain resolve"

# 5. Verify. This must now print HEALTHY:
sh doctor.sh
```

**Precondition 1 — `core.hooksPath` must be ABSOLUTE.** husky's default is the relative
`.husky/_`. A relative value resolves against *each worktree's own checkout*, so a worktree on a
branch without that directory silently runs nothing. `doctor.sh` reports
`FAIL core.hooksPath is absolute` until you fix it, and it is right to.

**Precondition 2 — `.githooks/` must be COMMITTED.** Until it is, `doctor.sh`'s probe worktree has
no chain target and the chained hook dies with `cannot open .../.githooks/pre-commit`. Measured:
that single missing step was the entire difference between `doctor: NOT HEALTHY` and
`doctor: HEALTHY` on an otherwise correct chain. It is the same requirement as `setup-hooks.sh`'s
exec-bit repair (`LIMITS.md`), for the same reason: git can only act on files it tracks.

**Verify BOTH tools still fire — not just ours:**

```sh
git commit ...      # expect the other tool's own output AND `BLOCKED (pre-commit): ...`
```

Proof `P37` pins the mechanism offline, with a simulated foreign manager: a cross-lane commit is
still blocked through the chain, a single-lane commit still passes, and **the other manager's own
rule still fires** — chaining must not shadow the thing it chains to. What `P37` cannot test is
any specific manager's own behaviour; the husky run is recorded evidence, not an automated test.

> **If you do not do this, say so.** Running `--allow-declared-hooks` and nothing else installs
> this system's hooks and leaves the other tool's checks silently disabled for every contributor
> who later runs their package manager's install. That is not hypothetical: it was reproduced
> during this build. After `npx husky init`, `core.hooksPath` flipped from this system's
> `.githooks` to `.husky/_`, and a cross-lane commit that should have been refused **went
> straight through**. `doctor.sh` caught it — `FAIL a real commit triggers the hook` — which is
> the whole reason to run `doctor.sh` after anything touches hooks.

Run the refusal checks before anything else:

```sh
bash "$DF/install.sh" --config <your.config.yml> --preflight
```

Exit 0 = clear. Exit 3 = refused, with the reason named. **A refusal is a finding to report, not
an obstacle to route around.** The only legitimate overrides are `--allow-dirty` (when the human
has told you the tree is theirs and expected) and resolving the conflict by hand first.

---

## 2. Choose your mode

**Decision rule — use ADOPT unless all four are true:**

- the repository has fewer than ~20 tracked files, **or** was initialised in this session;
- it has no `.githooks/`, no `.git/hooks/*` beyond git's `.sample` files;
- it has no document describing how agents or contributors coordinate;
- no `git worktree list` output beyond the main checkout.

### When NOT to install the lane gate

Before choosing a mode, measure whether the lane rule fits this repository. §4.1 gives the exact
commands; this is what to do with the number.

**The rule, and it is now anchored to five measured repositories rather than one:**

| repository | shape | cross-lane % | verdict |
|---|---|---|---|
| `pypa/sampleproject` | tiny, flat | ~0% (trivial) | lane gate fits |
| `gin-gonic/gin` | flat Go, 53 of 130 files at `<root>` | **12%** | **number says fit, structure says no** — see below |
| `psf/requests` | `src/` + `tests/` + `docs/` | **24%** | do not install the lane gate |
| `vuejs/core` | TS monorepo, 569 of 705 files under `packages/` | **28%** | do not install the lane gate |
| `pallets/click` | OSS Python | **42%** | do not install the lane gate |

**Decide with both numbers, in this order:**

1. **Cross-lane rate ≥ 20% → do not install the lane gate.** Use `--no-lanes`. Three of the five
   repositories above land here. At 24% a contributor hits the hook on roughly one commit in
   four; `--no-verify` becomes routine within a day, and `--no-verify` disables the **secret
   refusal** too. A gate people route around is worse than no gate, because it is still trusted.
2. **Then check the biggest lane, even if the rate passed.** Run the first command in §4.1. If
   one lane holds more than about half the tracked files, the lane rule is not protecting that
   half — every file inside a lane is the same lane, so two agents editing two unrelated files
   in it collide invisibly. `gin` passes the percentage test at 12% and fails this one: 53 of
   130 tracked files are at `<root>`, 66% of its commits are root-only, and two brand-new
   unrelated root files commit through the gate cleanly (verified, not inferred). `vuejs/core`
   fails it the other way: 569 of 705 files are under one `packages/` lane.
3. **A repo that fails (2) but passes (1) has a depth problem, not a fit problem.** Its lanes are
   at the wrong level. See §4.1's "the boundary is at a different depth".

**Between 15% and 20% is a judgement, and the doc will not make it for you.** Look at *which*
commits span lanes: `src/` + `tests/` pairs are one unit of work and will recur forever, so treat
them as over the line. A one-off `docs/` + `<root>` release commit is noise. Say in your report
which reading you took and why — an adoption that records "24%, treated as over" is auditable; one
that records "installed" is not.

**How to install without the lane gate** — this is a real flag, not advice:

```sh
bash "$DF/install.sh" --config adopt.config.yml --no-lanes
# or in the config:  LANE_RULE_ENABLED: no
```

It drops the one-lane-per-commit **span** check and nothing else. Secret refusal, the amend ban,
bulk-output exclusion and the registry mutex stay armed, and lane *ownership* is still enforced —
you still cannot commit into another session's claimed prefix. Proof `P30` pins both edges.

> Until v4 this flag did not exist, and this section told you to do something the installer could
> not do. The only escape was hand-editing `templates/pre-commit.tmpl` — which lives in the
> **toolkit**, so it would have changed every future adoption from that same checkout, and is
> impossible if `$DF` is read-only or shared. Found by running this document against three real
> repositories, two of which needed the mode it promised.

**The orchestrator layer needs no adoption decision at all.** `START-HERE.md`, `METHOD.md`,
`EFFICIENCY.md` and `templates/` work the moment the folder is copied in, with no install, no
config and no hooks (ADVISORY mode, proof `P20`). Adoption is only about making the criteria
mechanical rather than voluntary. A repo where the lane rule does not fit can still use the whole
method.

If all four hold → **GREENFIELD (§3)**. Otherwise → **ADOPT (§4)**. When in doubt, ADOPT: its
extra cost is one discovery pass, and its failure mode is a proposal you throw away. GREENFIELD's
failure mode is a system enforcing boundaries that do not match the repository.

---

## 3. GREENFIELD

```sh
cp "$DF/example.config.yml" ./adopt.config.yml
```

Edit it. **Every shipped value is an example from the repository this was extracted from.** The
installer refuses to run if `REPO_NAME` is still the example name in a repo of a different name —
that guard exists because copying the config unchanged is the most damaging thing you can do here.

Minimum you must set: `REPO_NAME`, `LANES`, `REGISTRY_PATH`, `RULES_DOC`. Set `BULK_LANE`,
`BULK_ALLOW_MD`, `BULK_ALLOW_LOGS`, `ALWAYS_BLOCK`, `PROTECTED_FROM_DELETION` and `SERIAL_LANE`
to the empty string if the repo has no such thing — an empty string disables that check, and a
disabled check is honest where a mis-aimed one is not.

> Empty really does mean disabled now. It did not always: an empty value was substituted
> straight into an awk regex literal, giving `//`, which matches **every** line. Empty
> `ALWAYS_BLOCK` blocked every commit in the repo; empty `BULK_ALLOW_*` let every bulk file
> through, silently. If you are running an older copy, check the rendered
> `.githooks/pre-commit` for a bare `//` before trusting it. See `FINDINGS.md`.

Then go to §5.

---

## 4. ADOPT — discovery first, install last

**Do not write anything in this section.** Its entire output is a written proposal you show
before installing.

### 4.1 Derive the lane structure FROM THE REPOSITORY

> **Lane structure is repo-specific and MUST be derived from the target repo. Never copy it from
> the example config.** This is where a careless adoption produces a system that enforces the
> wrong boundaries — which is worse than no system, because it is trusted.

A *lane* is the first path component of a staged file. The hook derives it mechanically; the
config's `LANES` list is used only for generated documentation and a sanity check that the
directories exist. So what you are really deciding is whether **first path component** is a
meaningful boundary in this repository.

**Run this whole block, top to bottom, in the target repo. It is one paste and it prints
everything §2's decision needs.** Do not retype it or improve it; if it does not run as printed,
that is a defect in this document and belongs in your report.

```sh
# ── default-fail: does the lane rule fit this repository? ────────────────────────
# Prints three things: the candidate lanes, the spread, and the number that decides.

echo "── lane sizes (tracked files per top-level dir) ──"
git ls-files | awk -F/ 'NF>1{print $1; next} {print "<root>"}' | sort | uniq -c | sort -rn

echo
echo "── how many lanes a commit touches (last 200 NON-MERGE commits) ──"
git log --no-merges --format='%H' -n 200 | while read -r c; do
  git show --name-only --format= "$c" | awk -F/ 'NF>1{print $1; next} NF{print "<root>"}' | sort -u | wc -l
done | sort | uniq -c

echo
echo "── the number that decides ──"
git log --no-merges --format='%H' -n 200 | while read -r c; do
  git show --name-only --format= "$c" | awk -F/ 'NF>1{print $1; next} NF{print "<root>"}' | sort -u | wc -l
done | awk '{n++; if($1>=2) m++} END{
  if (n == 0) { print "no commits sampled — is this an empty repo?"; exit }
  printf "%d of %d = %.0f%% span 2+ lanes\n", m, n, 100*m/n }'

echo
echo "── biggest lane as a share of tracked files (step 2 of the decision) ──"
git ls-files | awk -F/ 'NF>1{print $1; next} {print "<root>"}' | sort | uniq -c | sort -rn \
  | awk 'NR==1{top=$1; name=$2} {tot+=$1} END{printf "%s holds %d of %d files = %.0f%%\n", name, top, tot, 100*top/tot}'
```

**Two things that will otherwise mislead you, both found the hard way:**

- **`--no-merges` is load-bearing.** `git show --name-only` prints NOTHING for a merge commit, so
  every merge lands in the histogram as "touched 0 lanes". On a repo that merges pull requests
  this is not a rounding error: in one real OSS project 96 of the last 200 commits were merges and
  the raw histogram's largest bucket was a meaningless 0.
- **The `NF{...}` guard is load-bearing.** `git show --name-only --format=` emits a blank line per
  commit; without the guard awk counts it as a lane, inflating every commit by one and making a
  clean single-lane history look like it routinely spans two.

**A `0` bucket has two causes, not one.** The usual one is a dropped `--no-merges`. The other is a
genuinely empty non-merge commit — a squash-merge whose tree is identical to its parent's, which
`git show --name-only` correctly reports as touching nothing. `gin-gonic/gin` has one
(`ac95fa6b`, a dependabot version bump). Before concluding anything, check which you have:

```sh
git show --stat <the-hash>     # empty diff = a real empty commit; ignore that one bucket
```

**And `-n 200` does not mean "the last 200 commits".** It means the last 200 *non-merge* commits,
which on a merge-heavy repo reaches considerably further back — in `psf/requests`, five months
further. That is the right sample for this question, but do not describe it in your report as a
window over recent history.

**What the numbers mean** is in §2's "When NOT to install the lane gate", which now carries five
measured repositories and a two-step rule. Read it before deciding. In short: **≥20% → use
`--no-lanes`**, and **then** check whether one lane holds more than half the files, because a repo
can pass the percentage and still get no protection.

If the percentage says the rule does not fit, there are two honest responses, both better than
installing anyway:

- **the boundary is at a different depth** — a monorepo where everything lives under `src/` or
  `packages/` has *one* lane and therefore no protection. Change the derivation in
  `templates/pre-commit.tmpl` (the `awk -F/` line) to use two components, and say in your report
  that you changed a mechanism, not a config value;
- **the boundary does not exist** — report that lane discipline does not fit this repository and
  install the rest without pretending otherwise.

### 4.2 Find what must not be clobbered

```sh
git config core.hooksPath
ls -la .git/hooks/ | grep -v '\.sample$'
ls -la .githooks/ 2>/dev/null
git ls-files | grep -iE '(CONTRIBUTING|AGENTS?|CLAUDE|CONVENTIONS|WORKFLOW|ONBOARD)'
git ls-files | grep -iE '(AI_?POLICY|USAGE_?POLICY|CODE_?OF_?CONDUCT|GOVERNANCE)'
git ls-files | grep -iE '(ACTIVE_AGENTS|AGENTS?_REGISTRY|AGENT_LOCKS?)\.md$'
git worktree list
cat .gitignore 2>/dev/null | grep -nE '^\.?[a-z]*claude|^\.[a-z]+/$'
```

What you are looking for, and what each finding means:

**This grep both over-matches and under-matches, and you have to read the hits.** Measured on
`psf/requests`: 8 of 10 hits were `.github/workflows/*.yml` — CI config, matched because
`WORKFLOW` is unanchored and appears inside "workflows". Meanwhile it missed
`.github/AI_POLICY.md`, the one document in that repository that directly governs whether an
autonomous agent may touch it at all (*"Absolutely no unsupervised agentic tools"*). That is why
the second line above now exists, and it is still not a substitute for reading what you find.

**A hit is a coordination document if it tells a human or an agent what they may commit, when, or
under whose ownership.** A CI workflow file, a PR template and a code-style guide are not. If you
cannot tell, say so in your proposal rather than deciding silently.

- **a policy forbidding autonomous agents** → **stop and ask a human.** This is not a technical
  refusal and `install.sh` cannot detect it, but installing an unattended-agent coordination system
  into a project that has published a rule against unattended agents is not a decision an agent
  gets to make.
- **an existing hook** → refusal (§1), unless it is this system's own.
- **existing coordination docs** → not a refusal, but the new `RULES_DOC` and registry must not
  contradict them. Name the conflicting documents in your proposal. Two documents giving
  different commit rules is how a rule gets ignored wholesale.
- **worktrees in use** → good, the system is designed for them, but every worktree needs
  `core.hooksPath` set to an **absolute** path. Note it; §5 handles it.
- **a gitignored harness directory** (`.claude/` and friends) → the evaluator definition and the
  Stop hook config live there because the harness dictates it. If it is ignored, they are
  installed on your machine and **do not exist for anyone who clones**. `install.sh` detects this
  and appends a narrow un-ignore chain; confirm it did.

### 4.3 Choose the contract directory and the verification command

- `CRITERIA_DIR` becomes a new top-level directory, i.e. its own lane. Pick a name that does not
  collide with an existing one. Check, do not assume:
  ```sh
  ls -d .criteria .kg .githooks .claude 2>/dev/null   # already taken by this system's defaults?
  git ls-files | awk -F/ 'NF>1{print $1}' | sort -u   # already taken by the repo?
  ```
  `.criteria` (a dotdir) is the shipped default and collided with nothing in any of the five
  repositories measured. Prefer it unless something already claims it.

- **`REGISTRY_PATH` and `RULES_DOC` need a home, and the example config's `handbook/` does not
  exist in your repo.** All three trial adoptions invented a location here. The rule:
  - if the repo has a documentation lane already (`docs/`, `doc/`, `documentation/`), put both
    there — `docs/AGENT_LANES.md` and `docs/LANE_RULES.md`;
  - if it does not, create **one** new top-level directory for them (`agentops/` is a reasonable
    name) rather than scattering them at `<root>`;
  - **do not put them at `<root>`.** Root files share the synthetic `<root>` lane with everything
    else at the top level, so every edit to the registry would collide with every unrelated root
    edit.
  Whichever you pick, note that **the registry lives in a lane**, so updating your registry row
  and doing your actual work are necessarily two separate commits. That is the lane rule working,
  not a bug — both concurrent agents in this project's own parallel run hit it and both were fine.

- **`AMEND_INCIDENT_TEXT`** — the config says to use "the generic text if you have not had one
  yet", and no generic text was ever supplied. Here it is; copy it verbatim:
  > `AMEND_INCIDENT_TEXT: "No incident in this repository yet. The ban stands anyway: amending a commit another session or a remote has already seen rewrites shared history, and the cost is paid by whoever pulls next."`


- `STOP_VERIFY_CMD` is the repo's own verification, run at **every turn boundary**. It must be
  **cheap**. Time your candidate:
  ```sh
  time <candidate command>
  ```
  **You cannot time the default candidate yet.** The shipped `STOP_VERIFY_CMD` is
  `sh -n .githooks/pre-commit && sh -n setup-hooks.sh`, and neither file exists until §5 Stage 3
  renders it — running it here times a failed `open`, not the command. Two of the three trial
  adoptions hit this. Either pick a candidate made of things the repo already has (a linter, a
  fast unit-test subset), or **defer the timing to just after Stage 3** and say in your proposal
  that you did. Over ~2 s and it does not belong in the hook — a slow Stop hook is a Stop hook people disable.
  Put the expensive check in a criterion instead, run once, with its output cited as evidence.
  That is what the evidence field is for. Prefer something whose failure would silently disable
  the rest of the system, e.g. "do the hooks still parse".

### 4.4 Write the proposal, then install

Produce this and show it **before** running the installer without `--preflight`:

```
TARGET        <repo root>, <n> tracked files, <n> commits
LANES         <derived list>            <- derived from git ls-files, NOT copied
              typical commit touches <n> top-level dirs   <- evidence the rule fits
REGISTRY      <path>                    <- why here
CRITERIA_DIR  <path>
STOP_VERIFY   <command>                 <- measured at <n> ms
BULK_LANE     <path or "" (disabled)>   <- why
CONFLICTS     <existing hooks/docs/worktrees found, and how each is handled>
NOT INSTALLED <anything skipped, and why>
```

Every line must be traceable to a command you ran in §4.1–§4.3. A proposal you cannot source is
a guess wearing a table's clothes.

---

## 5. Install, verifying after each stage

Each stage states its rollback. **Run the rollback before reporting a failure**, so the repo is
left in the state you found it.

### Stage 1 — preflight

```sh
bash "$DF/install.sh" --config adopt.config.yml --preflight
```
**Verify:** exit 0. **On failure:** nothing was written; report the named refusal and stop.

### Stage 2 — dry run

```sh
bash "$DF/install.sh" --config adopt.config.yml --dry-run
```
**Verify:** every `would write` path is one you intended, and none is an existing file you care
about. The run ends with `install: DRY RUN — NOTHING WAS WRITTEN and NO gate was tested.`

> Until v4 a dry run ended with the **live-install success banner** — `install: OK — files
> installed and the gate is live (a probe commit was refused)` — having written nothing, run no
> doctor and attempted no commit. Found by a trial adoption comparing the two transcripts side by
> side. If you are running an older copy, **do not trust that line after `--dry-run`**. Proof `P29`.

**Rollback:** none needed — nothing was written.

### Stage 3 — install

```sh
bash "$DF/install.sh" --config adopt.config.yml
```
**Verify:** the `== verify` block ends with `install: OK — files installed and the gate is live`
and every line reads `OK`. A `FAIL` line is a stop, not a warning.

`install.sh` wires the hooks itself and then runs `doctor.sh`. If it prints
`install: FILES INSTALLED, BUT THE GATE IS NOT LIVE` and exits non-zero, the files are correct and
**no hook is running** — read the doctor output above it, which names the failing check and its
fix. Do not proceed past this.
**Rollback:** `git checkout -- .gitignore && rm -rf <CRITERIA_DIR> .githooks setup-hooks.sh
doctor.sh <RULES_DOC> <REGISTRY_PATH> <AGENTS_DIR>/<EVALUATOR_NAME>.md <SETTINGS_PATH> &&
git config --unset core.hooksPath` — then `git status` must match what you recorded before Stage 1.

**Then commit what was installed — and expect the gate to refuse it.** The install writes into
five or six top-level directories at once (`.githooks`, `<CRITERIA_DIR>`, `.claude`, `<KG_DIR>`,
your docs lane, and `<root>`), so committing it in one go is a textbook lane-rule violation:

```
BLOCKED (pre-commit): staged set spans 6 lanes — commit one lane at a time (rule 1):
```

That is the gate working on its own installation. Commit **one lane per commit**, in any order.
Do not reach for `--no-verify`: if you bypass the hook here you will not find out until later
whether it was ever going to fire.

### Stage 4 — prove the hooks actually fire

Installation success is not the same as the system working. The highest-probability silent
failure in this entire system is a hook that is present, wired, and not running.

**Stage 3 already ran a probe — this is not the same test.** `install.sh` runs `doctor.sh`, which
makes its own probe commit and prints `a real commit triggers the hook`. That probe runs in a
**detached throwaway worktree with synthetic lane names** (`dfprobe1`, `dfprobe2`), so it proves
git invokes the hook; it does not prove **your repo's own lanes** are the ones the hook derives.
Stage 4 does. A trial adoption asked what Stage 4 adds and had to read `doctor.sh` to find out.

**First make sure a commit is possible at all.** Git identity is not inherited by a fresh
clone if the machine has no global config, and the failure arrives *at this step*, looking like
a blocked commit:

```sh
git config user.email >/dev/null || git config user.email "you@example.com"
git config user.name  >/dev/null || git config user.name  "your name"
```

```sh
export AGENT_SESSION_ID=adopt-probe
mkdir -p <laneA> <laneB> && echo x > <laneA>/probe.txt && echo y > <laneB>/probe.txt
git add <laneA>/probe.txt <laneB>/probe.txt && git commit -m "should be blocked"
```
**Verify:** `BLOCKED (pre-commit): staged set spans 2 lanes`.

**If your repo's dominant lane is `<root>`, this probe cannot express the collision you care
about.** `<root>` is a synthetic label, not a directory — you cannot `mkdir <root>`. Use two new
root-level files instead, and read the result carefully:

```sh
echo x > probe_a.txt && echo y > probe_b.txt
git add probe_a.txt probe_b.txt && git commit -m "two root files"
```

This one **succeeds**, and that is the correct behaviour: both files are in the same `<root>`
lane. It is also the point. On `gin-gonic/gin`, 53 of 130 tracked files and 66% of commits are
root-only, so two agents editing two unrelated root files collide with no protection at all —
verified, not inferred. If that describes your repo, say so in your proposal: the lane gate is
protecting the minority of your activity. See §2 step 2.

**If you installed with `--no-lanes`, skip the span probe entirely** — it is supposed to succeed.
Prove the gate is live with the amend ban instead, which is not configurable:
```sh
git commit --amend --no-edit     # expect: BLOCKED (prepare-commit-msg): this is a `git commit --amend`
```

**Read the message, not the exit code.** Both of these are non-zero, and only one of them
means the hook works:

| what you see | what it means |
|---|---|
| `BLOCKED (pre-commit): staged set spans 2 lanes` | the hook fired. This is the pass. |
| `Please tell me who you are` (exit 141) | **no identity configured — the hook never ran.** Set it above and repeat. |
| `BLOCKED (pre-commit): EXCLUDED path(s) staged` | the hook fired, but on the *bulk-output* rule, not the lane rule. Your `BULK_LANE` config is wrong for this repo. |

Recording a non-zero exit as "blocked ✓" without reading which message came back is the single
easiest way to certify an installation that does not work.
**If the commit SUCCEEDS, stop.** The hook is not running: check `git config core.hooksPath` is
absolute, and that the hook file has its exec bit (`ls -l`). Git ignores a non-executable hook
**silently**.
**Rollback:** `git reset && rm -f <laneA>/probe.txt <laneB>/probe.txt` (and `git reset --hard
HEAD~1` if the commit went through).

### Stage 5 — prove the criteria contract blocks

```sh
sh <CRITERIA_DIR>/check.sh new adopt-probe "probe the gate"
sh <CRITERIA_DIR>/check.sh check ; echo "exit=$?"
```
**Verify:** exit 1, and the scaffolded criterion is listed as FAIL.
**Rollback:** `rm <CRITERIA_DIR>/lanes/adopt-probe.md`.

### Stage 6 — prove the Stop hook blocks and releases

```sh
printf '{}' | sh <CRITERIA_DIR>/stop-gate.sh ; echo "exit=$?"
```
**Verify:** exit 2 while `adopt-probe.md` is unproven, and the message names that criterion.
Then remove the probe file and re-run: exit 0.
**Also verify it wrote nothing:** `git status --porcelain` must be byte-identical before and
after. The hook's only writes go under `.git/`, never the working tree.

### Stage 7 — register the Stop hook with the harness

`install.sh` writes the settings file if absent and merges if `python3` is available. If it
printed a merge instruction instead, do it now, then confirm:
```sh
grep -c stop-gate.sh <SETTINGS_PATH>
```
**Verify:** ≥ 1. **Until this is done the Stop hook is installed and not wired, and nothing
will say so at runtime.**

---

## 6. Acceptance checklist — run it and show the output

**Do not assert success. Run these and paste what they printed.** An adoption reported as
"installed successfully" with no output is indistinguishable from one that installed nothing.

Run every check in **`VERIFY.md`** (§1–§8) and reproduce its output. Then these three, which
cover the v2 mechanisms specifically:

```sh
# 1. the evaluator cannot write — the property, not the promise
grep -E '^tools:' <AGENTS_DIR>/<EVALUATOR_NAME>.md
#    expect: no Write, Edit, MultiEdit, NotebookEdit, Bash, Task

# 2. a criterion with no evidence stays FAIL; cited evidence flips it to PASS
sh <CRITERIA_DIR>/check.sh list

# 3. the documented escape works and is logged
<STOP_ESCAPE_VAR>=1 sh <CRITERIA_DIR>/stop-gate.sh ; echo "exit=$?"
cat "$(git rev-parse --git-dir)/<STOP_STATE_SUBDIR>/escapes.log"
```

Report, in this order: **anything that failed or is worse than before**, then the verbatim
output, then what you did not install and why, then the single thing most likely to break in
this repository specifically.

---

## 7. After adoption — what the humans and agents need to know

The mechanisms are installed; the practice is not. Three things must reach whoever works here
next, or the system decays into files nobody runs:

1. **`export AGENT_SESSION_ID=<lane-id>` before the first write.** Without it, a commit whose
   paths overlap a live registry row is **REFUSED** — the hook will not guess whether the row is
   yours. It used to warn and let the commit through, which is how the mutex quietly became
   advisory (`LIMITS.md`, `P35`).
   **Set it in the commit command, not once per session:** `AGENT_SESSION_ID=<lane> git commit ...`
   Many harnesses run every command in a fresh shell, so a one-off `export` is already gone by the
   time the hook runs. A human committing by hand uses `HUMAN_COMMIT=1`, and every use is logged.
2. **`core.hooksPath` is local config and is never committed.** A fresh clone runs **zero hooks
   and says nothing**. Whoever clones must run `setup-hooks.sh`. Put that in the repo's own
   onboarding document, not only here.
   **And run it a second time after you commit the hooks.** `setup-hooks.sh`'s exec-bit repair
   works through git's index, so it can only fix a file git already **tracks**. On a fresh install
   the hooks are written but not yet committed, the repair is a silent no-op, and the exec bit
   exists only in your working tree — so the next clone gets non-executable hooks and git skips
   them without a word. Sequence: install → commit the hooks → `sh setup-hooks.sh` again →
   `sh doctor.sh`. See `LIMITS.md`.
3. **The contract, not the hook, is the enforcement.** Hooks fire on a commit; a lane that ends
   without committing passes through every one of them. The Stop hook narrows that gap and the
   harness overrides it after a run of consecutive blocks. Neither is a guarantee.

4. **Commit `adopt.config.yml`.** It records what this repository's gate was configured to
   enforce, and every future `install.sh` run needs it to be idempotent rather than clobbering.
   Nothing in this runbook used to say what to do with it and one trial adoption left it
   untracked, which means the next person re-derives the lane structure from scratch.
5. **Line endings in the target repo are yours to protect.** `install.sh` ships no
   `.gitattributes`. The CRLF fixes (`P24`, `P26`) stop a Windows checkout from *silently
   disarming the checker*; they do not stop your repo from checking shell out as CRLF. If any
   contributor is on Windows, add `*.sh text eol=lf` yourself. See `LIMITS.md`.

Read `PRINCIPLES.md` before you change any of this. It is short, and it says *why* — which is
what tells you whether a change is an improvement or a hole.
