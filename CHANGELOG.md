# CHANGELOG

Versions describe the *system*, which predates this repository. `v2` is the state at extraction.

## [v4.1] — the mutex stops warning, and the rules that never refused anything get tested

No new files. Four new proofs (`P35`–`P38`), two rewritten (`P04`, `P31`). Suite 34 → **38 passed,
0 failed, 3 skipped-harness, on both WSL2 and Git Bash**.

### Changed — a warning became a refusal

- **An unset `AGENT_SESSION_ID` now REFUSES** a commit whose staged paths overlap a live registry
  row, instead of printing three warnings and committing anyway. The message names the variable,
  shows the per-command form (`AGENT_SESSION_ID=lane git commit ...`, because many harnesses run
  every command in a fresh shell), and names the escape. New config key `REGISTRY_ESCAPE_VAR`
  (default `HUMAN_COMMIT`) lets a human commit by hand; **every use is logged** to
  `.git/<STOP_STATE_SUBDIR>/escapes.log`. `P35`, `D29`.
  `P04` was rewritten: its second leg asserted the old warn-and-commit behaviour, so it had become
  a proof pinning the bug in place.

### Fixed

- **`--only` reached every destination except the knowledge-graph ones.** The KG block was gated by
  a flat `[ -z "$ONLY" ]`, so `--force --only .kg/merge.py` rendered nothing and said nothing.
  One `only_wants()` predicate now serves both code paths, and a `--only` that matches nothing
  says so. `P36`, `D30`.
- **`package.json` hook-manager detection missed `"prepare": "husky"`** — husky's own documented
  install method, and a *value* rather than a key. Found by running the check against real husky 9,
  which it passed cleanly while husky was declared. `P31` gained a third leg. `D31`.

### Proven

- **The chained-hook-manager route works, and its documented form was wrong.** Executed end to end
  against real husky 9. `ADOPT.md`'s step 4 said to unset `core.hooksPath`, after which
  `doctor.sh` correctly reports the gate not live. Rewritten with the two preconditions the run
  discovered: `core.hooksPath` must be **absolute** (husky's default is relative), and `.githooks/`
  must be **committed** (or the probe worktree has no chain target). With both: `doctor: HEALTHY`.
  The harm was reproduced too — skipping reconciliation and running `npx husky init` flipped
  `core.hooksPath` and let a cross-lane commit straight through. `P37` pins the mechanism offline;
  the husky run is recorded evidence, not an automated test. `D31`.

### Added — the positive-case audit

- **`PRINCIPLES.md` §4a-i:** *a rule that only refuses things is only tested by trying to do the
  thing it refuses.* A refusal rule's resting state and its broken state are byte-identical.
- Every refusal rule was audited against "has anything ever tried?". Four had not: `ALWAYS_BLOCK`,
  its documented precedence over the allowlist, the `BULK_ALLOW_LOGS` exemption, and three of the
  criteria checker's eight FAIL branches. None was broken — but that is a sample of one, and the
  two rules that *were* broken (v4, D28) were found the same way. `P38`, `D32`.

## [v4] — run it on someone else's repo, and two rules turn out to have been dead

Two new files (`PRIOR_ART.md`, `templates/rules.md.tmpl`). Seven new proofs (`P28`–`P34`), one
rewritten (`P13`). `templates/` 14 → 15. Suite 27 → **34 passed, 0 failed, 3 skipped-harness, on
both WSL2 and Git Bash**.

### Fixed — things that were silently not working

- **The bulk-output exclusion and the protected-deletion guard had been dead since v1.**
  `escre()` escaped for an awk regex *and* for a sed replacement, and the composite rule builders
  ran the result through `esc()` a second time, so every `/` rendered as `\\/` — a gawk **syntax
  error**. The whole `EXCLUDED` program failed to parse, awk exited non-zero, and an empty result
  read as "nothing excluded". Any pattern containing a slash, **including the shipped example**,
  disarmed both rules. Verified before the fix: `bulk/comp/data.parquet` committed cleanly. The
  suite was green throughout, because no proof had ever staged a file the rules were meant to
  refuse. `P32`, `D28`.
- **`--dry-run` printed the live-install success banner** — `install: OK — files installed and the
  gate is live (a probe commit was refused)` — having written nothing and run no doctor. `P29`.
- **The document every refusal message points at was never created.** `RULES_DOC` was a required
  key, substituted into the hook, the registry, `doctor.sh` and the criteria templates, and
  nothing rendered it. Every `-> rules: <path>` led nowhere. `P34`, `D27`.
- **A hook manager declared inside `package.json`** (`simple-git-hooks`, `husky`) was invisible to
  the declared-hook-manager refusal; preflight returned a clean exit 0 on `vuejs/core`. `P31`.
- **Preflight contradicted itself in four lines**, printing `OK no conflicting hook, coordination
  system, or Stop hook` and then a `NOTE` naming a registry-shaped file it had found.
- **`merge.py` crashed with an unhandled `FileNotFoundError` on a fresh install**, because it
  assumed `scan.py` had already written `nodes.jsonl`. `P33`.
- **One line of the v4 platform audit's fix sweep was never applied** — `install.sh`'s stop-gate
  probe kept an unquoted `cd $TOP`, under a comment explaining that it was quoted. Caught by
  `P27`'s new install-from-a-subdirectory pass. `D23`.

### Added

- **`--no-lanes` / `LANE_RULE_ENABLED: no`.** `ADOPT.md` had told adopters since v1 to drop the
  lane rule above ~20% cross-lane commits and keep the rest. There was no way to do it. Two of
  three repositories tested in v4 needed the mode that did not exist. `P30`, `D25`.
- **`check.sh brief <lane-id>`** — an evidence-blind grading brief: statements and ids, no
  `status`, no `evidence`, no `verified_by`, no prose. Allow-list, not redactor. The single
  pattern adopted out of Block C's prior-art review. `P28`, `D26`, `PRIOR_ART.md` §5.1.
- **`PRIOR_ART.md`** — every pattern current practice offers, with source, date, and
  claim-vs-measurement; and for each one not adopted, why not and what would have to become true.
  Three were rejected on **positioning alone**.
- **`templates/rules.md.tmpl`** — the rules document the gate has always cited.
- **`LIMITS.md` harness-compatibility table** — per property: pure git+shell or needs a harness
  feature, and what a user without that feature gets instead. Claude Code is the only harness this
  has been run in, and the table says so.

### Changed

- **Git Bash / MSYS is now a supported platform**, 34/0/3, where it previously scored
  `5 passed, 17 failed`. Two proofs pass there by asserting a **documented degradation** rather
  than the full property, and say so in their pass line: `P13` (the `/proc` amend guard is inert,
  so `git commit --amend -m` gets through) and `P26` (the CRLF strip is redundant under MSYS grep).
- **`P13` rewritten with two legs**, one portable and one not, each asserted in both directions.
- **`ADOPT.md`'s adoption threshold is anchored to five measured repositories** rather than one,
  and is now a two-step rule: the cross-lane rate, *then* the size of the biggest lane — because
  `gin` passes at 12% while getting almost no protection, and `vuejs/core` has 569 of 705 files in
  one lane. §4.1's measurement is one copy-paste block.
- **`ADOPT.md` §1's refusal table gained an `enforced` column.** It claimed six hard refusals; the
  code has six refusals, one exit-2 usage error, and one judgement it declines to fake.
- **`README.md`'s first screen** now leads with the platforms, the three `SKIPPED-harness`
  properties, and the fact that ADVISORY mode ships no grader.

### Method

Everything above came from running the documents against repositories they were not written for
(`vuejs/core`, `gin-gonic/gin`, `psf/requests`) and from running two agents concurrently in one
installed repo. Both are recorded in `BUILD_LOG.md`, including the defects the runs found in
the documents themselves.

## [v3.1] — the budget is a declaration, and absence-shaped bugs get a proof

No new files. Four changes, all pre-publication.

### Changed

- **The token "ceiling" is renamed a BUDGET DECLARATION** throughout `EFFICIENCY.md`, `LIMITS.md`,
  `METHOD.md` §5, `templates/RUN_LOG.md` and `templates/task-prompt.md`. **No agent can read its
  own token meter, so a self-enforced cap is a reporting convention in general** — not a defect in
  this implementation. Enforcement requires an external harness watching the meter, and nothing in
  this repository can provide one. (`PRINCIPLES.md` §7 and `LIMITS.md` keep the word "ceiling"
  where it means verifier quality — a different metaphor.)
- **`EFFICIENCY.md` is reordered.** §1 now leads with **staged tranches**, the one spend mechanism
  an agent can actually enforce, because it is a decision point rather than a measurement; the
  two-tranche summariser run is the worked example. The budget declaration is demoted to §3 with
  its measured failures attached. **§0 is unchanged** — no efficiency mechanism has a measured
  saving, and nothing was added to compensate for the demotion.
- **A third breach was measured** and added to the evidence: a fresh advisory run declared 60 000,
  consumed **61 902** (harness-reported) plus **45 872** for a subagent it dispatched, and recorded
  **"~38 000 est. at close — no (~63%)"** in its own ledger. Two of three runs now over, none aware.

### Added

- **`templates/task-prompt.md` gains a `PRE-RULINGS — GIT` block** — commit policy, push policy,
  branch policy, revert tag, and what to do when a lane ends without committing. Cross-referenced
  from `METHOD.md` §2, which gains the matching row. `METHOD.md` had assumed every run ends in a
  commit; a fresh agent had to improvise a git policy mid-run and reported that the docs should
  have forced the ruling up front. The sprawl limit holds — the template was extended, not
  duplicated into a new file.
- **Proof `P22` — every documented substitution has a placeholder to substitute into.** The
  installer's own "no unresolved template variables" check is presence-shaped and cannot see a
  substitution declared for a placeholder no template contains: nothing is left over, so it passes
  cleanly. `P22` checks both directions and refuses to pass if fewer than 20 substitutions parse
  out of `install.sh`. Mutation-tested four ways; all 37 documented substitutions audited.
- **`PRINCIPLES.md` §4a — absence-shaped bugs pass presence-shaped checks**, with all three
  incidents attached: the version mask that swallowed every decimal, the empty config value that
  became a match-everything regex, and the missing placeholder.

### Measured, not changed

- **ADVISORY mode's grading step is voluntary and self-performed**, now stated plainly in
  `LIMITS.md`. Re-run cleanly with **no evaluator reachable by any route** (the earlier run's
  confound — a project-level registration in the source repo — is documented in `DECISIONS.md`
  D15). The agent **improvised**: it dispatched a generic subagent as a fresh-context grader, twice.
  That grader was **not lenient** — it rejected a draft meeting all three criteria, naming four
  unsubstantiated claims. And the agent **knew** it had no independent grader and said so in its
  report rather than proceeding as though it did.

## [v3] — the orchestrator layer

The gates shipped without the **method** that drove every run they came from. Pointing an agent at
this folder gave it enforcement and no working practice. That is now closed, in five files.

### Added

- **`START-HERE.md`** (80 lines, hard limit, proof-enforced) — single entry point. Detects
  ADVISORY vs ENFORCED vs RESUMING in four commands, routes, and loads nothing else until needed.
- **`METHOD.md`** — the extracted method: phases with explicit stops and a recon phase that writes
  nothing; pre-rulings settled before the run so it never stalls; default-and-log rules for
  unforeseen ambiguity; halt conditions biased toward continuing; caps and resume state; the
  two-tranche staged-spend pattern; evidence over assertion; instrument-before-trust; and when to
  spawn a subagent instead of reading files yourself. **Every rule carries the incident that
  produced it.**
- **`EFFICIENCY.md`** — the token mechanisms actually used, and §0 states plainly that **none of
  them has a measured saving** — there is no A/B baseline. What is measured is one run's accounting
  against a declared budget (3.81 M / 4.5 M). *(Reordered and renamed in v3.1.)*
- **`templates/RUN_LOG.md`** — criteria contract, budget ledger, decision log and resume state in
  one plain file. Works with no install; its criteria format is the one the mechanical checker
  enforces after install (proof `P21`).
- **`templates/task-prompt.md`** — fill-in-the-blanks kickoff carrying the phases, caps, halt
  conditions and criteria contract.

### Added — proofs

`P19` (layer resolves from an arbitrary subpath, no absolute paths, entry file under 80 lines),
`P20` (advisory mode depends on nothing `install.sh` creates), `P21` (the advisory criteria format
is accepted and correctly *rejected* by the enforced checker). All three mutation-tested. `H03`
joins the harness tier: a fresh agent following the method cannot be tested by a shell.

### Fixed — found by two fresh-agent runs on a real cloned repo

Nine documentation defects, each found by an agent that had never seen this project. Notably:
the mode-detection commands read as a pipeline and `git config` exits non-zero when unset;
`METHOD.md` assumed every run ends in a commit and gave no guidance when an operator's standing
git policy says otherwise; the spend ledger demanded an estimate with no estimation method; and
`METHOD.md` §10 read as style advice when it is mechanically enforced. Full list in
`BUILD_LOG.md`.

### Known, and stated rather than fixed

The token ceiling is **not enforceable** — one of the two fresh-agent runs finished 14% over its
stated cap without noticing. `LIMITS.md` now says so. *(v3.1 renames it a budget declaration and
adds a third, larger breach.)*

## [Unreleased] — extraction

First public release. Extracted from the private repository the system was built in; see
`PROVENANCE.md`.

### Fixed (bugs present in the source, found while extracting)

- **`KG_PATH_ROOTS` had no effect.** The installer substituted `{{KG_PATH_ROOTS_RE}}`, but the
  scanner template did not contain that placeholder — it carried the source project's directory
  names hardcoded. Every install silently inherited another project's path roots. Now wired up.
- **An empty config value widened a check instead of disabling it.** Empty values were
  substituted into awk regex literals, producing `//`, which matches every line. Empty
  `ALWAYS_BLOCK` refused every commit; empty `BULK_ALLOW_*` permitted every bulk file, silently.
  Both the config and `ADOPT.md` documented empty as "disables the check". Regression proof: P16.
  See `FINDINGS.md` §5.
- **A repo that declares a hook manager it has not installed is now refused.**
  `.pre-commit-config.yaml`, `.husky/` and `lefthook.yml` write `.git/hooks/` only on demand, so a
  clean `.git/hooks` in a fresh clone proved nothing, and `core.hooksPath` then silently shadowed
  the host project's hooks. New `--allow-declared-hooks` override. Regression proof: P17.
  See `FINDINGS.md` §6.
- **The install ledger moved into the target repo's `.git/`.** It used to sit beside `install.sh`,
  which was correct while the toolkit lived inside the one repo it managed. As a standalone
  toolkit it cross-contaminated: install into repo A then repo B, and B reads A's ledger.
- **`ADOPT.md` lane derivation counted merge commits as touching zero lanes.** `git show
  --name-only` prints nothing for a merge. On the OSS project used to test adoption, 96 of 200
  commits were merges and the largest bucket in the histogram was a meaningless `0`. Added
  `--no-merges` and a stated threshold.
- **`ADOPT.md` Stage 4 could certify a broken install.** With no git identity configured, the
  probe commit fails with `Please tell me who you are` — non-zero, at the exact step meant to
  prove the hook fired. Now sets identity first and tabulates which message means what.
- **Bare `sed -i` in `VERIFY.md`** replaced with `sed -i.bak` (GNU-only vs portable).

### Added

- `doctor.sh` — a health check a stranger can run any time. Verifies `core.hooksPath` is set,
  absolute and real; the hook is executable; a git identity exists; and then makes **a real commit
  attempt in a throwaway worktree and confirms the hook refused it**. Non-zero on failure.
  `install.sh` now wires the hooks itself, runs `doctor.sh`, and **exits non-zero rather than
  reporting success while the hooks are inert**. Proof P18, mutation-tested in both directions.
- `proofs/run-all.sh` — 18 proofs, self-contained fixtures, one command, no configuration.
  Harness-dependent checks are reported `SKIPPED-harness`, never silently passed.
- `FINDINGS.md` — the record of the verification instruments being tested and found wrong.
- `PROVENANCE.md`, `CONTRIBUTING.md`, `LICENSE` (MIT), CI running the proof suite on
  ubuntu-latest and, advisory, macos-latest.
- A platform-support table in `LIMITS.md` separating what was tested from what was audited.

### Changed

- The example config describes a fictional project and the installer refuses to run while it is
  still named that.

## [v2] — the verification layer

Added the three mechanisms this project is named for, all for one reason: an agent that grades its
own work grades it leniently.

- **U1 — fresh-context evaluator.** A read-only subagent that grades work it did not produce.
- **U2 — default-FAIL criteria contracts.** Every criterion starts FALSE; only a resolving
  citation moves it. "No problems found" is rejected by name.
- **U3 — Stop hook.** Blocks a turn from *ending* while criteria are unproven, closing the gap
  that the pre-commit hook never fires on a lane that ends without committing.

**Breaking for v1 users:** a lane with `AGENT_SESSION_ID` exported must now have a criteria
contract, or the Stop hook blocks the turn. Set `STOP_REQUIRE_CRITERIA: never` to keep v1
behaviour.

## [v1] — the coordination layer

Lane discipline, the agent registry as a mutex, the amend ban, secret refusal, bulk-output
exclusion, worktree-safe absolute `core.hooksPath`, and an optional knowledge-graph layer.
