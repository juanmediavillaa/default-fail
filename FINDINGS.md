# FINDINGS.md — what happened when the instruments were tested

Every mechanism here is a measuring instrument: it decides whether some claim is true. This file
records what happened when the instruments were themselves measured.

They are here because they are the argument for the design, not in spite of being unflattering.
An instrument that has never been tested against a known-wrong input has not been shown to work —
it has only been shown to run.

**How to read this file.** Findings **1–6** were found in the private project this was extracted
from. Findings **7–13** were found in *this* repository, by testing it — several of them while
the proof suite was passing. Each is stated in a few sentences with what it means, and links into
[`BUILD_LOG.md`](BUILD_LOG.md), the unedited audit trail, where the commands and their output live.

**Every claim below resolves to something in `BUILD_LOG.md`.** If one does not, that is a defect
in this file and worth an issue.

---

## 1. The claim-checker's version mask swallowed every decimal

**The instrument.** A mechanical claim-checker that extracts numerals, paths, filenames and
identifiers from a generated summary and matches them literally against the source file. A
numeric mismatch quarantines the summary. It was built specifically to catch fabricated numbers.

**The bug.** Structured tokens have to be masked before extraction, or a date like
`2026-06-18_purge_hardening` is scored as the three independent claims `2026`, `06`, `18`. The
mask for version-like tokens was:

```
\d+\.\d+
```

That matches `1.2`. It also matches `0.66`, `0.001`, `0.893` — every p-value, every ratio, every
proportion. Masked tokens are removed before matching, so **the checker deleted the entire class
of number it existed to check**, then reported `ok` because nothing was left to disagree with.

**How it presented.** It returned `ok` on a summary already known to be fabricated — one
asserting `p=0.66` about a file that states `p=0.001` at two separate lines. Not a near miss: the
known-bad input, passed clean.

**The fix, and what makes it a fix.** The mask was narrowed to genuinely version-shaped tokens
only — `v1.2`, `1.2.3` — never a bare `x.y`. What matters more than the narrowing is that the
unit test now **pins both directions**: the fabricated summary must return QUARANTINE, naming the
failed tokens, and the truthful one must return `ok`. A test that only asserts the good case
would have passed against the broken mask.

**The generalisable part.** A checker's preprocessing is where its scope silently shrinks. Nothing
in the output distinguished *"I checked this and it agreed"* from *"I had nothing to check"* — the
verdict was `ok` in both cases. When the same run was inspected properly it reported
`tokens it checked: []`. **A verdict without a count of what was examined is not a verdict**, and
that is why the checker now reports coverage alongside its result.

---

## 2. The summary-quality gate passed all four fabricated summaries and failed the clean one

**The instrument.** A quality gate asking whether a generated summary *states the role* of a file
rather than paraphrasing its docstring. It was the standing measure of summary quality, and it
scored 18/20 across two independent tranches.

**The measurement.** Fabrication — whether a summary asserts something the file does not support —
was then measured separately on the same sample:

| metric | before grounding | after grounding |
|---|---|---|
| role-vs-paraphrase pass rate | 18/20 | — |
| **fabrication rate, fresh sample** | **4/15 (26.7%)** | **1/11 (9.1%)** |

**The finding.** Of the four summaries found to be fabricated, **all four had passed the quality
gate.** The one file the gate failed — for copying its docstring verbatim — was scored **clean**
for fabrication.

The gate was not weakly correlated with correctness. On this sample it was slightly
*anti*-correlated. A fluent invention and a dull correct paraphrase look the same to a
role-vs-paraphrase test, and if anything the invention looks better, because inventing is what
"stating the role in your own words" rewards.

**What did not fix it.** A hard grounding constraint — every claim traceable to a line, never
state a number not present verbatim, prefer omission to inference — cut fabrication from 26.7% to
9.1% and repaired three of the four known cases. It did not eliminate it. One summary survived
re-generation still asserting `p=0.66` against a file that says `p=0.001` twice. That node was
quarantined rather than shipped.

**The generalisable part.** **A quality gate and a correctness gate are different instruments,
and a good score on the first is not weak evidence for the second — on this sample it was
evidence in the wrong direction.** If you are measuring whether generated text is *well-formed*,
you have not started measuring whether it is *true*.

---

## 3. The evaluator failed its author's own headline criterion, quoting his proof document back at him

**The instrument.** A read-only subagent that grades work it did not produce, from a context that
never saw the reasoning behind it. See `ARCHITECTURE.md` §8.

**The setup.** The author had just finished proving that the Stop hook genuinely fires from the
harness settings — not merely exists on disk — and wrote a criteria contract asserting it. The
headline criterion read, in part:

> …evidenced by state carrying the harness session id, **a value no shell invocation of
> `stop-gate.sh` can produce.**

The reasoning behind it was sound: the hook takes its session id from JSON on stdin, and a
command run from a transcript supplies no stdin, so it stamps a lane slug instead. Two
independent negative controls confirmed exactly that.

**The verdict.** The evaluator returned **5 pass, 1 fail**, and the failure was that criterion.
Its refutation quoted the author's own proof document against itself: twenty lines below the
claim, the same document contained a shell invocation that *did* pipe the session id in, on
purpose, to demonstrate the release path.

> CONTRACT SAYS: "a value no shell invocation can produce"
> SAME DOCUMENT, 20 LINES LATER: `printf '{"session_id":"…"}' | sh stop-gate.sh`
> — the forgery path is fully constructible from the recorded artifact.
> What the negative control establishes is weaker: a hand-run with EMPTY or ABSENT stdin
> stamps the lane slug. It does not establish the impossibility the statement asserts.

**What was changed.** The claim, not the check. It was narrowed from a claim of impossibility to
a chronological one that the evidence actually carries. The hook, the checker and the criterion's
subject were untouched.

**The generalisable part.** The author was not careless and the mechanism was not broken. The
overstatement survived because *the person checking it was the person who knew why it was true* —
and to that person the strong and weak forms of the claim feel identical. **The fresh context is
not there to be smarter. It is there to not already believe you.**

A second observation, from the same episode: asked afterwards to re-grade, a fresh evaluator went
further than it was asked and opened the session transcript — an artifact the contract never
named — to check the chronology directly. Given a falsifiable claim and no account of why it
should be true, a grader looks for the file that would settle it.

---

## 4. `--force` reverted live files to shipped defaults

**The instrument.** `install.sh --force`, intended to re-render a file after a template change.

**What happened.** Re-rendering *one* file, the author ran `--force` without narrowing it.
`--force` applied to **every** destination. In the source repository that overwrote the live
agent registry with the empty template, destroying live lane rows, and replaced a heavily
customised 1086-line scanner with the ~300-line generic one, along with four other files.

Everything was committed, so `git checkout --` restored it. **Had the tree been dirty, the
customisations would have been unrecoverable.**

**The fix.** `--only PATH` narrows a run to named destinations; `--force` now prints
`FORCE-OVERWRITE (was NOT ours, local changes lost)` by name for every file it rewrites; and the
skip message suggests `--force --only <path>` rather than bare `--force`.

**The generalisable part.** The dangerous default was not the overwrite — it was that the blast
radius was invisible at the call site. `--force` reads like it applies to the thing you are
thinking about.

---

## 5. Found by publishing: an empty config value did not disable a check, it widened it to match everything

This one was found while preparing this repository, by adopting it into a real open-source project
rather than into a fixture built for the purpose. See `BUILD_LOG.md` for the full run.

**What the documentation said.** Both the example config and `ADOPT.md` §3 instructed:

> Set `BULK_LANE`, `ALWAYS_BLOCK`, `PROTECTED_FROM_DELETION` … to the empty string if the repo
> has no such thing — an empty string disables the check.

**What actually happened.** Those values were substituted straight into awk regex literals. An
empty value produces `//` — which matches **every** line. So:

- empty `ALWAYS_BLOCK` → the "always blocked" rule matched every staged path → **every commit in
  the repository was refused**, with an unreadable message;
- empty `BULK_ALLOW_MD` / `BULK_ALLOW_LOGS` → the *allow* rules matched everything → **every bulk
  file was permitted through**, silently;
- empty `PROTECTED_FROM_DELETION` → `/^/` → every deletion blocked.

One of those fails closed and loud. One fails **open and silent**, which is the direction that
matters. And the documentation actively instructed users into it.

**The fix.** An empty value now removes its rule from the rendered hook instead of substituting an
empty pattern into it, and the rendered file says so in a comment. `proofs/run-all.sh` P16 is the
regression test; it was confirmed to fail against the old behaviour before being trusted.

**The generalisable part.** "Empty means disabled" is an assumption about the *rendering*, not
about the config. It held in the source repository for the simple reason that nobody there had
ever left those keys empty — every value was populated. The bug was reachable only from a
configuration the author never had a reason to write, which is what adopting into someone else's
repository is for.

---

## 6. Found by publishing: a clean `.git/hooks` proves nothing

**What the refusal checks looked for.** An existing `pre-commit` hook on disk, or an existing
`core.hooksPath`. Both are refusals, because installing over them shadows the repo's own tooling.

**What they missed.** A repository that uses the pre-commit framework (or husky, or lefthook)
keeps its hooks in a **config file** and writes `.git/hooks/pre-commit` only when a developer runs
the tool's install command. In a fresh clone there is no hook file at all. Both checks pass.

The target project ships `.pre-commit-config.yaml` with ruff, codespell and uv-lock, and enforces
it in CI. Preflight said `OK no conflicting hook`.

**Why that is bad.** Setting `core.hooksPath` makes git ignore `.git/hooks/` **entirely**, while
leaving the files sitting there. Demonstrated directly:

```
BEFORE core.hooksPath is set:  PROJECT-OWN pre-commit ran
AFTER  core.hooksPath is set:  OUR pre-commit ran
  -> .git/hooks/pre-commit still on disk: yes
  -> and it did NOT run. Silent.
```

So the install would silently disable the host project's linting for every contributor who has
run, or later runs, `pre-commit install` — and nothing anywhere would say so.

**The fix.** A declared-but-uninstalled hook manager is now a refusal in its own right, with
`--allow-declared-hooks` as the documented override for someone who has reconciled the two by
hand. `proofs/run-all.sh` P17 is the regression test.

**The generalisable part.** The check tested for the *artifact* (a hook file) rather than the
*intent* (this project manages hooks). In a fresh clone the artifact is absent and the intent is
fully documented in a tracked file.

---
---

# Found in this repository, by testing it

The six above are the reason this project exists. The seven below are what happened when the same
discipline was turned on the project itself — and most of them were found while the suite was
green.

## 7. Two of seven hook rules were dead for three releases

The installer escaped a config value for an awk regex **and** for a sed replacement, then the code
that assembled the rules escaped it a second time. Every `/` rendered as `\\/`, which gawk rejects
with *"backslash not last character on line"* — a **syntax error**, not a warning. The awk program
never parsed, so it exited non-zero, the result came back empty, and an empty result read as
"nothing to exclude, allow the commit". Any pattern containing a slash — which is every realistic
one, including the shipped example — silently disarmed both the bulk-output exclusion and the
protected-deletion guard.

**What it means.** The suite was green throughout, because `P16` only ever exercised these keys
when they were *empty*, and every other proof staged files the rules were **not** supposed to
block. Nothing had ever staged a file the rule existed to refuse. It was found by chasing an
`awk:` line in unrelated output that had been read as a warning for three releases.

→ [`BUILD_LOG.md` — The one that should not have survived](BUILD_LOG.md#the-one-that-should-not-have-survived) ·
proof `P32` · `DECISIONS.md` D28

## 8. A rule that only refuses is only tested by trying to do the thing it refuses

Finding 7 generalised into a standing obligation, and then the obligation was applied. Every
refusal rule in the hook layer and the criteria checker was audited against one question: *has any
test ever tried?* Four had not — `ALWAYS_BLOCK`, its documented precedence over the allowlist, the
`BULK_ALLOW_LOGS` exemption, and three of the criteria checker's eight FAIL branches.

**What it means.** A refusal rule produces no output when it is working and no output when it is
dead; its resting state and its broken state are byte-identical, so only an attempt distinguishes
them. One of the four had been "covered" by a proof that grepped the *rendered hook text* for the
pattern — a presence check on a string, which is the exact shape that let finding 7 through. None
of the four turned out to be broken, but that is a sample of one, and the two that *were* broken
were found by asking the same question a fortnight earlier.

→ [`BUILD_LOG.md` — The positive-case audit](BUILD_LOG.md#4-the-positive-case-audit) ·
proof `P38` · `PRINCIPLES.md` §4a-i

## 9. A proof had become a proof pinning a bug in place

`P04` asserted that an unset `AGENT_SESSION_ID` produced a warning and let the commit through. It
passed reliably, because that is exactly what the code did. When the behaviour was fixed to refuse
instead, `P04` failed — the proof was defending the downgrade.

**What it means.** It had been written against *observed* behaviour rather than *intended*
behaviour, which is an easy thing to do when you write the test after the code and the code is
already passing. The distinction is invisible while the two agree. `P04` was rewritten and the
unset-variable semantics moved to a new proof that asserts refusal, the owner passing, and a logged
human escape.

→ [`BUILD_LOG.md` — `AGENT_SESSION_ID` fails closed](BUILD_LOG.md#1-agent_session_id-fails-closed) ·
proofs `P04`, `P35` · `DECISIONS.md` D29

## 10. The gate downgraded itself to advisory, and it happened to our own agent

With `AGENT_SESSION_ID` unset, the registry mutex printed three warnings and committed anyway. It
was not hypothetical: during a two-agent concurrency run, an agent exported the variable as its
first action, the harness ran every subsequent command in a fresh shell, and by commit time it was
gone. Nothing failed. The only trace was an `unregistered-` prefix on a queued file nobody was
reading.

**What it means.** A check that cannot tell whose claim it is looking at must not resolve that in
favour of proceeding. The mutex now refuses, names the variable, shows the per-command form, and
offers a logged escape for a human who genuinely means it. Ambient environment state is a poor
place to keep a safety property, and the failure is silent by construction.

→ [`BUILD_LOG.md` — two agents, concurrently](BUILD_LOG.md#v4--running-it-on-repositories-it-was-not-written-for) (Block C4) ·
proof `P35`

## 11. `--dry-run` reported that it had installed and armed the gate

`install.sh --dry-run` wrote nothing, ran no doctor, and attempted no commit — then signed off with
`install: OK — files installed and the gate is live (a probe commit was refused)`. Three false
statements in one line, on the single code path whose entire purpose is to write nothing.

**What it means.** It was found by an agent comparing a dry-run transcript against a real-install
transcript side by side, not by reading the code — the two were identical where it mattered. No
proof had covered `--dry-run` at all. The same audit found `--only` silently rendering **nothing**
for knowledge-graph destinations: a documented flag that no-ops, where the transcript of a no-op
and the transcript of a success were the same transcript.

→ [`BUILD_LOG.md` — three foreign repositories](BUILD_LOG.md#block-b--three-foreign-repositories-and-what-they-found) ·
proofs `P29`, `P36`

## 12. Every refusal message pointed at a document that did not exist

`RULES_DOC` was a **required** config key, substituted into the pre-commit hook, the registry,
`doctor.sh` and the criteria templates. Nothing ever wrote the file. Every refusal in a fresh
installation ended `-> rules: docs/LANE_RULES.md`, pointing at a path that was never created.

**What it means.** Two agents working in a real installed repository independently followed the
pointer, found nothing, and reconstructed the rules by reading the hook's source. Nothing caught it
because every existing check was about the *substitution* rather than the *referent*: the path
substituted perfectly, and the "no unresolved template variables" proof passed because there were
none. If a gate tells you to read a document, the document has to exist.

→ [`BUILD_LOG.md` — two agents, concurrently](BUILD_LOG.md#v4--running-it-on-repositories-it-was-not-written-for) (Block C4) ·
proof `P34` · `DECISIONS.md` D27

## 13. The documentation was wrong in ways only a stranger could find

`ADOPT.md` was executed literally against three real public repositories by agents with no prior
context, and the README quickstart against a fourth. They returned **33 documentation defects**
between them — and four were not documentation defects at all but mechanisms that did not exist or
did not work, including a hook-manager check that missed husky's own documented install form
(`"scripts": {"prepare": "husky"}` — a *value*, not a key) and an install mode the docs had
promised since v1 that the installer could not produce.

**What it means.** The quickstart's own verification command told the reader to expect "at least
1" from a `grep` that returns **0** after a fully successful run — a first run that worked
perfectly ended with the tool's own check looking red. Prose cannot be mutation-tested; the only
instrument for it is a reader who shares none of your context, and it finds things that re-reading
never will.

→ [`BUILD_LOG.md` — three foreign repositories](BUILD_LOG.md#block-b--three-foreign-repositories-and-what-they-found) ·
[the quickstart run and its 11 defects](BUILD_LOG.md#a1--the-quickstart-and-the-11-defects-a-fresh-agent-found-in-it) ·
proofs `P30`, `P31`

---

## The measured numbers, in one place

Every figure the README quotes, with where it comes from.

| number | what it is | evidence |
|---|---|---|
| **38 / 0 / 3** | proofs passing, failing, and `SKIPPED-harness` — identical on WSL2 and Git Bash | [v4.3](BUILD_LOG.md#v43--publication-pass-audit-strip-present-and-remove-history) |
| **3** | properties no shell can test (`H01` evaluator, `H02` Stop hook, `H03` fresh agent). Counted as neither passes nor failures | `LIMITS.md` |
| **5** | public repositories `ADOPT.md` has been run against, all code-shaped | [v4](BUILD_LOG.md#block-b--three-foreign-repositories-and-what-they-found) |
| **42% / 28% / 24% / 12% / ~0%** | cross-lane commit rates for click, vuejs/core, requests, gin, sampleproject — the measurement that decides whether the lane rule fits a repo at all | [v4](BUILD_LOG.md#block-b--three-foreign-repositories-and-what-they-found) |
| **2 of 3** | fresh-agent runs of the advisory method that went over their declared token budget without noticing, one while its own ledger read 63% | `EFFICIENCY.md` §3 |
| **26.7%** | fabrication rate measured on generated summaries before grounding (4/15) | finding 2 above |
| **24.9% → 0.2%** | claim-check failures before and after re-summarising — **and** checkable nodes fell 837 → 650, because a summariser told its numbers will be checked writes fewer numbers | finding 1 above |
| **33** | documentation defects returned by four fresh agents given only the docs | finding 13 above |
| **~20 mutations** | proofs broken on purpose to confirm they fail, each restored byte-identical. **Three are recorded as not independently killable** rather than quietly counted as passes | [v4 mutations](BUILD_LOG.md#mutation-results), [v4.1](BUILD_LOG.md#v41--three-follow-ups-and-an-audit-that-generalises-them) |

---

## What these have in common

**Nine of the thirteen were instruments returning the wrong answer while looking healthy.** In
every case the thing ran, exited zero, and printed something reassuring. Not one was found by
reading the code — they were found by feeding an instrument input it should have rejected, by
handing a document to someone with no context, or by chasing an error message that had been read
as a warning.

The design conclusions drawn from them are in `PRINCIPLES.md`. The short version:

- **A gate that has never failed has not been shown to work.** Negative-test every check, and keep
  the negative test.
- **A verdict with no count of what was examined is not a verdict.** `ok` and "nothing to check"
  must not print the same word.
- **Well-formed is not true.** They need separate instruments, and passing the first is not weak
  evidence for the second.
- **The reviewer who knows why it is true is the wrong reviewer.** Not because they are careless,
  but because the strong and weak forms of a claim feel identical once you believe it.
- **A default of `pass` is not a gate.** It is the incident, formalised.
