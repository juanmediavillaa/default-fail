> ## Superseded
>
> This repository is no longer the current version of this work. It covers the
> gate mechanism alone — evidence-bound criteria enforced through git hooks.
>
> **→ [agent-research-protocol](https://github.com/juanmediavillaa/agent-research-protocol)**
> covers the whole pattern: ten practices, agent roles, the criteria checker, and
> a measured record of which parts caught anything across seven projects.
>
> That measurement is the reason for the move. The gates in this repository were
> run on real work and refused almost nothing; what caught things was independent
> review. The successor says so in its own first section rather than in a
> footnote. Nothing here is wrong — it is incomplete, and it overstates the value
> of the part it documents.
>
> This repository stays up because the successor cites it, and because removing
> it would break the record. It is not maintained.

---

# default-fail

**Gates that refuse an AI agent's unproven claims, and proofs that the gates themselves work.**

## The problem

An agent that grades its own work grades it leniently — it has just spent its context
establishing why the work is right, so by the time it reviews, the justification is the most
available thing in the room. Add a checker to catch that, and the question moves: not *is the
work correct* but *does the instrument that says so work at all* — which is rarely asked, because
a gate that exits zero looks identical to a gate that works.

This repository is the second question, taken seriously. Every mechanism ships with a proof, every
proof has been broken on purpose to confirm it fails, and the times the gates were found broken
are published rather than fixed quietly.

---

## Quickstart — first run, nothing installed

**What this costs:** under a minute to see the system do its thing, plus however long your task
takes. The contract-before-work loop really is that fast; proving a criterion is only as fast as
whatever proves it — if your evidence is "the test suite passes", you pay for the test suite.
Timed on a real run: ~3 minutes end to end on a one-line docstring change, most of it spent
building a virtualenv to run `pytest` once.

This is **ADVISORY mode**: no install, no config file, no hooks. It is the only path with zero
prerequisites, and it is a real working mode rather than a demo — proof `P20` asserts nothing in
it depends on anything `install.sh` creates. **Nothing here is enforced**: an agent honours this
because it was asked to. That is the honest description, and it is why `install.sh` exists.

**1. Put this folder inside the repository you want to work in.**

```sh
git clone <this repository's URL> /tmp/default-fail
cd /path/to/YOUR/repo                       # a real git repo you own
cp -r /tmp/default-fail ./default-fail      # a subdirectory of it; nothing is installed
```

Nothing about your repo has changed. `default-fail/` is documents and templates.

**2. Paste this to your agent. Change only the TASK line.**

```
Read default-fail/START-HERE.md, then act as the orchestrator it describes — but for
THIS first run, do the narrowed version below rather than the full method.

1. Run START-HERE.md's four mode checks ONE AT A TIME, not chained with && (git config
   exits non-zero when a key is unset, which truncates a chain). Tell me the mode.
2. Copy default-fail/templates/RUN_LOG.md to ./RUN_LOG.md. Fill in ONLY the Criteria
   section for the task below — every criterion status: fail — BEFORE you write or
   change anything. Leave the other sections; put "n/a — advisory first run" where a
   field wants a value you do not have. STOP and show me the file at this point.
3. Then do the task.
4. Then, for each criterion, either paste evidence that resolves — a file:line I can
   open, or a command with its real output — and set it to pass, or leave it fail and
   say why. "No problems found" is not evidence. It is a normal, good outcome for a
   criterion to stay fail.

TASK: <one sentence>
```

**Choosing the TASK line.** Something you can verify in one command and that a reviewer would
call obviously done or obviously not: add a missing docstring, fix a typo in a message, tighten
one function's error handling. Not "refactor the parser". The point of the first run is to watch
the contract mechanism, not to test the agent.

**3. What you should see.**

| checkpoint | you should see | why it matters |
|---|---|---|
| after step 1 | **ADVISORY** — because `git config core.hooksPath` printed nothing | it read the repo instead of assuming |
| **at the stop in step 2** | `RUN_LOG.md` exists, criteria written, **every one `status: fail`** | the contract exists before there is anything to be defensive about |
| after step 4 | criteria carry **`file:line` or real command output** — or are still `fail`, with a reason | an assertion and a fact look identical in a summary; a citation does not |

Check it yourself, with no tooling. **Run these one at a time — do not chain them with `&&`,**
because `grep -c` exits non-zero when the count is 0 and would swallow the next command:

```sh
# AT THE STOP IN STEP 2 — before the work. Expect 1 or more:
grep -c '^status: fail' RUN_LOG.md

# AFTER STEP 4. Expect every criterion to have a non-empty evidence: line,
# or to still say fail. A count of 0 here is a SUCCESS, not a failure —
# it means everything got proven:
grep -n 'status:\|evidence:' RUN_LOG.md
```

**What you have NOT seen.** This run exercised the *method*, not the gates. Nothing refused
anything; there was no grader; the agent marked its own criteria. Two things close that gap, in
order:

- **A second reader.** The method's own rule is *never verify your own work in your own context*
  — dispatch a fresh agent that did not do the work and give it the criteria, not your reasoning.
  Deliberately left out of the paste block above to keep the first run short; it is the first
  thing to add, and `check.sh brief` generates an evidence-blind version for exactly this.
- **The gates.** A pre-commit hook that refuses cross-lane commits, a checker that refuses uncited
  evidence, a Stop hook that blocks a turn while criteria are unproven. One command starts it, and
  it writes nothing:

  ```sh
  bash default-fail/install.sh --config myrepo.config.yml --preflight
  ```

  That runs the refusal checks only. If it exits 0, [`Enforced mode`](#enforced-mode--install-the-gates)
  below has the rest. **Read [`ADOPT.md`](ADOPT.md) §1 first** — never install into a repository
  you do not own without it.

**Vocabulary you will meet immediately.** A **lane** is one top-level directory; the enforced
rule is that one commit touches one lane. `AGENT_SESSION_ID` identifies a lane's owner and only
matters once installed — in advisory mode, write `n/a`. Full method: `START-HERE.md`, then
`METHOD.md`, which is the real thing and is longer than this.

---

## What this has and hasn't been tested on

One table, stated once. Everything in it is measured, and `LIMITS.md` has the detail.

| | status |
|---|---|
| **WSL2** (git 2.34, gawk) | **38 passed, 0 failed, 3 skipped-harness** — the reference platform |
| **Git Bash / MSYS** (git 2.46) | **38 passed, 0 failed, 3 skipped-harness**. Two proofs (`P13`, `P26`) pass by asserting a *documented degradation* rather than the full property, and say so in their pass line |
| **macOS** | statically audited only — **never run** |
| **native Linux, OpenBSD** | **never run**. `P25` is expected to fail loudly on OpenBSD |
| **Repositories adopted into** | **five**, all code-shaped: click (42% cross-lane), vuejs/core (28%), requests (24%), gin (12%), sampleproject (~0%). No research repo, no monorepo build system, nothing at enterprise scale |
| **Harnesses** | **one** — Claude Code. `LIMITS.md` has the compatibility table for what needs a harness feature and what you get without it |
| **Reviewers** | **one author**, working with agents. No independent review, no second maintainer, no user other than the author |
| **CI** | configured for `ubuntu-latest` and `macos-latest`, **never run** — which is why there is no badge |

**Three things the suite does not verify, and they are the three that matter most.** `H01`
(the evaluator catches a planted false claim), `H02` (the Stop hook fires at a real turn
boundary), and `H03` (a fresh agent follows the method from the docs alone) report
`SKIPPED-harness`. They are counted as neither passes nor failures, and each prints the steps to
run it by hand. No shell can test them; faking one green would make the other 38 meaningless.

**Advisory mode ships no grader.** The quickstart above exercises the method, not the gates —
nothing refuses anything and nobody checks the work. Measured: across three fresh-agent runs of
the advisory method, **two of three went over their declared token budget without noticing**, one
while its own ledger read 63% ([`EFFICIENCY.md` §3](EFFICIENCY.md)). No agent can read its own
token meter, so a declared budget is a reporting convention, not a control. That gap is what
`install.sh` closes.

Read [`LIMITS.md`](LIMITS.md) before adopting. It is the most useful file here.

---

## What happened when the gates were tested

Not hypotheticals. Each links to where the evidence lives.

- **A claim-checker returned `ok` on the exact fabrication it was built to catch.** Its mask for
  version-like tokens was `\d+\.\d+`, which also matches `0.66` and `0.001` — every p-value in
  the corpus. Masked tokens are stripped before comparison, so it deleted the entire class of
  number it existed to check, then reported success having examined nothing. It printed
  `tokens it checked: []`, which nobody read.
  ([`FINDINGS.md` §1](FINDINGS.md#1-the-claim-checkers-version-mask-swallowed-every-decimal))
- **A summary-quality gate passed all four fabricated summaries and failed the one clean one.** It
  scored 18/20. Fabrication measured separately at 4/15; all four had passed the gate, and the one
  file it failed — for copying a docstring verbatim — was clean. A fluent invention and a dull
  correct paraphrase are indistinguishable to a role-vs-paraphrase test.
  ([`FINDINGS.md` §2](FINDINGS.md#2-the-summary-quality-gate-passed-all-four-fabricated-summaries-and-failed-the-clean-one))
- **Two of seven hook rules were dead for three releases while the suite ran green.** An escaping
  bug rendered `/` as `\\/`, which gawk rejects as a syntax error; the awk program never parsed,
  the result came back empty, and empty read as "nothing to exclude". No proof had ever staged a
  file those rules were meant to refuse. ([`DECISIONS.md` D28](DECISIONS.md), proof `P32`)
- **One proof had quietly become a proof pinning a bug in place.** `P04` asserted that an unset
  `AGENT_SESSION_ID` produced a warning and let the commit through — written against observed
  behaviour rather than intended behaviour, so it defended the downgrade when the fix arrived.
  ([`DECISIONS.md` D29](DECISIONS.md), proof `P35`)
- **Hook-manager detection missed husky's own documented install form.** It matched a top-level
  `package.json` config key; husky's documented method is `"scripts": {"prepare": "husky"}` — a
  *value*, not a key. Preflight returned a clean `OK` on a repo that declared husky. Found by
  running the check against real husky 9, not by reading it.
  ([`DECISIONS.md` D31](DECISIONS.md), proof `P31`)

Five more are in [`FINDINGS.md`](FINDINGS.md), including the two found by installing this into a
real open-source project instead of a fixture.

---

## What this gives you

| mechanism | what it does | proof |
|---|---|---|
| **A method, not just gates** | `START-HERE.md` (80 lines) routes an agent into ADVISORY or ENFORCED mode; `METHOD.md` carries phases, pre-rulings, default-and-log rules, halt conditions and subagent choice, **each with the incident that produced it** | `P19`, `P20`, `H03` |
| **Works with no install** | ADVISORY mode runs the instant the folder is copied in — criteria live in `RUN_LOG.md` and nothing depends on anything `install.sh` creates. The same criteria format is what the mechanical checker enforces after install | `P20`, `P21` |
| **Default-FAIL criteria contracts** | every criterion starts FALSE; only a citation that *resolves* moves it. `status: pass` with empty evidence, with `No problems found`, and with a non-existent `file:line` are each rejected, with different reasons | `P09` |
| **A read-only fresh-context evaluator** | a subagent that grades work it did not produce, from a context that never saw the reasoning. The installer **fails** if a write-capable tool is declared for it | `P08` |
| **A Stop hook** | blocks a turn from *ending* while criteria are unproven, naming the specific criterion. Fails **open** (exit 3) if its own checker is missing, so it can never trap a session | `P10`, `P11` |
| **A documented escape** | `AGENT_GATE_OFF=1` releases the gate and appends one auditable line to a log under `.git/`. An undocumented escape gets invented; a documented one leaves a trace | `P12` |
| **Lane discipline** | one commit touches one top-level directory; a cross-lane `git add -A` is refused | `P01`, `P03` |
| **A registry as a mutex** | a markdown table the pre-commit hook parses, so two agents cannot claim the same paths. With `AGENT_SESSION_ID` unset it **refuses** rather than guessing whose row it is looking at; a human bypasses with `HUMAN_COMMIT=1`, which is logged | `P04`, `P35` |
| **Secret refusal, amend ban** | filename patterns refused in every lane; `git commit --amend` refused | `P02`, `P13` |
| **Worktree-safe wiring** | absolute `core.hooksPath`, so parallel worktrees inherit the hooks instead of silently running none | `P05` |
| **Non-clobbering installs** | re-running changes nothing; a hand edit survives; installing over foreign hook tooling is refused | `P06`, `P07`, `P17` |

Optional: a deterministic knowledge-graph layer so an agent orients before exploring (`P15`).

## What this is not

- **Not a framework.** It is git hooks, subagent definition files, criteria files and POSIX shell
  scripts. Nothing imports it; nothing runs a supervisor process.
- **Not multi-machine orchestration.** Coordination is one git repository on one filesystem.
- **Not parallel multi-agent orchestration.** The coordination primitives are proven individually
  (`P01`–`P07`), but several agents running concurrently on real work was **never done** in the
  source project. Shipping a concurrency story on primitives that were never exercised in
  combination would be exactly the unverified claim this repo exists to catch, so it is out of
  scope rather than undertested.
- **Not a scheduler.** Nothing here decides what an agent should work on.
- **Not a sandbox or a security boundary.** `--no-verify` bypasses all of it. This assumes
  cooperating agents and catches mistakes, not adversaries — see `LIMITS.md`.
- **Not proof your agents are correct.** `check.sh` guarantees that whatever you claimed, you
  cited. It cannot tell you that you claimed enough.

**Compatibility note.** Because this is hooks, markdown and shell running natively inside the
agent harness rather than a third-party agent framework, it is not in the category affected by
the April 2026 subscription-terms change for third-party agent products. Stated once, as a fact
about what the code is.

---

## Enforced mode — install the gates

Requires git ≥ 2.31, POSIX `sh`, and `awk`/`sed`/`grep`. Python 3.9+ only for the optional graph
layer.

```sh
git clone <this-repo> ~/tools/default-fail
DF=~/tools/default-fail

cd /path/to/your-repo
cp "$DF/example.config.yml" myrepo.config.yml
$EDITOR myrepo.config.yml         # every value is a FICTIONAL example — replace all

bash "$DF/install.sh" --config myrepo.config.yml --preflight   # refusals only
bash "$DF/install.sh" --config myrepo.config.yml --dry-run
bash "$DF/install.sh" --config myrepo.config.yml    # wires the hooks and runs doctor.sh

export AGENT_SESSION_ID=my-first-lane
sh .criteria/check.sh new "$AGENT_SESSION_ID" "what this lane must achieve"
```

**`sh ./doctor.sh` — run this any time you are about to trust the gate.** After a clone, after
`git worktree add`, after anything touches git config. It checks that `core.hooksPath` is set,
absolute and pointing at a real hooks directory; that the hook is executable (git skips a
non-executable hook **silently**); that a git identity exists; and then it makes **a real commit
attempt in a throwaway worktree and confirms the hook refused it**. Human-readable, non-zero on
failure, and it never touches your index, working tree or branch.

```
$ sh doctor.sh
  OK        core.hooksPath is absolute
  OK        git identity configured (…)
  OK        a real commit triggers the hook (refused, spanning 2 lanes)
doctor: HEALTHY — hooks are wired and a real commit was refused by the hook.
```

`install.sh` runs it at the end and **exits non-zero if the gate is not live**, naming the
specific check that failed and the command that fixes it. A completed install either leaves a
working gate or says plainly that it did not (`P18`).

The installer **refuses** rather than installing over a conflict: a dirty tree, an existing
`core.hooksPath`, a foreign `pre-commit`, an existing Stop hook, an existing coordination system,
or a declared-but-uninstalled hook manager. A refusal is a finding to report, not an obstacle to
route around.

Then run the checks in [`VERIFY.md`](VERIFY.md) for what `doctor.sh` does not cover. The
highest-probability failure in the whole design used to be a hook that is present, wired, and
silently not firing — that is what `doctor.sh` exists to make loud. `AGENT_SESSION_ID` being
unset used to be the runner-up, downgrading the registry from blocking to warning without saying
so; it is now a **refusal** that names the variable and the per-command form, with a logged escape
for humans (`P35`).

If you are installing into a repository you did not write, follow [`ADOPT.md`](ADOPT.md) instead —
it is an agent-executable runbook with a verification and a rollback at every stage.

---

## Running the proofs

```sh
sh proofs/run-all.sh
```

No configuration, no network. It builds its own throwaway git repositories under a temp
directory, installs the system into them, exercises each mechanism, and removes everything.
Exit 0 only if every runnable proof passed.

`SKIPPED-harness` results do not affect the exit code — they are neither passes nor failures, and
they print the manual steps rather than being faked green. On a machine without `python3`, `P15`
also reports as skipped.

The suite is mutation-tested: with the pre-commit hook neutered to `exit 0`, five proofs go red
and the one negative control (`P03`, "a legitimate commit still passes") correctly stays green.
`P16` and `P17` were each confirmed to fail against the bug they were written for before being
trusted. `P22` was mutation-tested in four directions, including the one that caught a weakness in
its own first draft. Every proof added in v4 (`P28`–`P38`) was mutation-tested individually, and
one mutation is recorded as **not killed** — `P26-M2`, covered by another line rather than by an
assertion. The commands and output are in [`BUILD_LOG.md`](BUILD_LOG.md).

**A proof suite is evidence about the checks that exist, and nothing else.** Two of the seven hook
rules were dead from v1 to v3 while this number was green, because nothing had ever staged a file
they were meant to refuse (`P32`, [`DECISIONS.md` D28](DECISIONS.md)).

**Git Bash was unsupported until v3, and the reason is instructive.** The absoluteness test for
`core.hooksPath` was `case $p in /*)`, which a valid `C:/Users/...` path fails — so `install.sh`
exited non-zero and 17 proofs reported "install failed" with nothing actually misconfigured. One
predicate, in two files that had drifted apart. `P23` now pins it in both, with seven path
vectors.

---

## Prior art, credited honestly

Very little here is novel, and the parts that look novel are mostly convergent.

- **git-as-mutex.** Using a tracked file plus a pre-commit hook to serialise parallel agents is
  the same shape as the coordination in Anthropic's published parallel-Claude harness work. This
  was arrived at independently, under the same constraints, which is the ordinary reason two
  people build the same thing — not evidence that either is clever.
- **Evaluator separation** — a grader that never saw the work being produced — and **Stop hooks**
  as a turn-boundary gate both come from Anthropic's published harness design. The Stop hook here
  is an ordinary consumer of a documented harness feature, including its documented limit that
  the harness stops honouring a Stop hook after a run of consecutive blocks.
- **Default-deny gates and citation-resolving evidence** are old ideas from testing and auditing
  practice. The only thing this repository adds is applying them to LLM-generated claims and
  writing down what happened when they were tested.

Claiming novelty where there is convergence is exactly the kind of unverified claim this project
exists to catch.

---

## Read in this order

1. [`START-HERE.md`](START-HERE.md) — **if you are an agent, start here.** Then `METHOD.md`.
2. [`ADOPT.md`](ADOPT.md) — the runbook. Start here if you are installing the gates.
3. [`LIMITS.md`](LIMITS.md) — what does not transfer, and what fails silently.
4. [`FINDINGS.md`](FINDINGS.md) — the instruments, tested and found wrong. The argument.
5. [`METHOD.md`](METHOD.md) / [`EFFICIENCY.md`](EFFICIENCY.md) — the method, and the token
   mechanisms with an explicit statement of which are measured (§0: none of the savings are).
6. [`PRINCIPLES.md`](PRINCIPLES.md) — why the system is shaped this way.
7. [`ARCHITECTURE.md`](ARCHITECTURE.md) — how the pieces fit, and the specific failure each one
   prevents. Read before deleting a rule you find inconvenient.
8. [`VERIFY.md`](VERIFY.md) — prove the mechanisms work in *your* repo.
9. [`EXTERNAL_DEPS.md`](EXTERNAL_DEPS.md) — everything outside the repo. A clone gives you none of it.
10. [`PROVENANCE.md`](PROVENANCE.md) — where this came from and how it will drift.

MIT licensed. Contributions welcome — [`CONTRIBUTING.md`](CONTRIBUTING.md) has one rule: a change
to a mechanism comes with a proof, or with a written reason there is none.
