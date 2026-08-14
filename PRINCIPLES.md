# PRINCIPLES.md — why this system is shaped the way it is

Mechanics get outdated. Hooks get rewritten, harnesses change their config format, a better
checker replaces `check.sh`. These do not. Read this before you change anything in
`ARCHITECTURE.md`, because it is what tells you whether a change is an improvement or a hole.

Each principle is stated, then argued from a failure that actually happened. A principle without
its incident gets deleted the first time it is inconvenient.

---

## 1. Evaluation is separated from generation

**An agent that grades its own work grades it leniently.** Not dishonestly — leniently. It has
just spent its whole context constructing the reasoning for why the work is right, and that
reasoning is the most available thing in the window when the question "is this right?" arrives.
Self-assessment measures the strength of the justification, not the work.

The separation has to be **contextual**, not just procedural. Asking the same agent to "now
review it critically" changes nothing: it still has the plan, the rationale, and its own earlier
confident assertions in front of it. The evaluator must be a **different context that never saw
the reasoning** — given the artifact and the criteria, and deliberately not given the account of
why the artifact is correct.

And the evaluator must be **read-only**. Not as a safety measure — as a structural one. An
evaluator that can fix what it finds will fix something, and from the second pass onward it is
grading its own work again. Give it write access and you have rebuilt the problem inside the
solution.

> The evidence: a generated summary asserted a p-value that the source file contradicted, twice,
> in plain text. It survived two self-reviewed passes. Both passes were competent. Neither was
> a fresh context.

## 2. Criteria default to FALSE

**The default is what you get when nobody looks**, and on a long unattended run nobody looks
most of the time. A gate that defaults to pass is not a gate; it is a formality that reports
success in exactly the cases you built it for — the ones where attention ran out.

So every criterion starts FALSE and stays FALSE until something flips it. This inverts who
carries the burden: the author must produce evidence, rather than the reviewer having to produce
a refutation. That asymmetry matters because refutation is much more expensive than assertion,
and an unattended system cannot afford the expensive side.

The corollary is uncomfortable and correct: **a criterion nobody got to is FAIL, not "not
applicable".** Unfinished and fine look identical from the outside, and only one of them is.

> The evidence: this repository's own audit tool printed `precision 0.893 (gate 0.90) FAIL` and
> exited **0**. The gate was real, the measurement was real, the failure was printed — and every
> automated consumer of that exit code read success. It defaulted to pass in the only place that
> was actually checked.

## 3. Evidence beats assertion, and a citation must resolve

**"No problems found" is not evidence.** It is a report about a search whose thoroughness cannot
be inspected. Evidence is something a second party can independently re-open: a `file:line`, a
command with its output, a number located in the source that claims to produce it.

Three consequences worth stating separately:

- **A fabricated citation is worse than no citation**, because it reads as proof and stops the
  reader from looking. So citations get resolved mechanically — the file must exist and be at
  least that long. Cheap to check, and it removes the most convincing failure mode.
- **Numbers are checked character by character, not for plausibility.** Present in the source or
  absent. A number that "could be a rounding of" something present is absent. Plausibility
  reasoning is exactly what lets a fabricated figure through, because fabricated figures are
  generated to be plausible.
- **Absence of a found problem is not evidence of absence.** It leaves the criterion where it
  started: FALSE.

## 4. Prefer a mechanism that fails loudly to a rule that asks nicely

A rule in a document is advisory even when it is phrased as an absolute. Under unattended
operation with permission prompts disabled, every human checkpoint that would normally catch a
mistake is gone, and prose does not replace them.

So: mechanise what can be mechanised, and where something **cannot** be mechanised, say so
explicitly rather than implying a protection that does not exist. A documented gap is a gap
someone can plan around. An undocumented one is a gap that gets discovered by the failure.

The two shapes of failure are not equal. **Loud-wrong is cheap; silent-wrong is expensive.**
A hook that refuses to run is fixed in a minute. A hook that runs and enforces something subtly
different from what its config says can be wrong for months. Given the choice, spend complexity
on making failures loud, not on making them rare.

> The evidence: the extraction of this system into a portable form produced five bugs. The two
> that mattered were both silent — a regex that still matched but wrongly, and an escaping bug
> that only fired on one code path. Both installed cleanly and verified green.

## 4a. Absence-shaped bugs pass presence-shaped checks

Almost every check in this repository asks *is the wrong thing present?* — an unresolved `{{VAR}}`,
a commit spanning two lanes, an uncited criterion. That shape is blind to a whole class of defect
in which **the wrong thing is the absence of something**, because there is nothing left over for
the check to find. The check does not merely miss it; the check **passes cleanly and reports
green**, which is worse than no check at all.

Three separate incidents in this project, all the same shape:

| # | the absence | the presence-shaped check that passed | consequence |
|---|---|---|---|
| 1 | The version mask `\d+\.\d+` matched every decimal, so masked tokens were **stripped before comparison** and nothing remained to compare. | The claim-checker ran and reported `tokens it checked: []` — an empty list is not an error. | Every p-value and ratio in the corpus went unchecked, silently. `FINDINGS.md` §1. |
| 2 | An **empty config value** rendered into an awk regex literal as `//`. | The hook installed, parsed and ran. Nothing was missing or malformed. | `//` matches every line: one check failed closed on everything, another failed **open** and silent — while both the config and `ADOPT.md` documented empty as "disables the check". `FINDINGS.md` §5–6. |
| 3 | A **missing placeholder**: `install.sh` substituted `{{KG_PATH_ROOTS_RE}}` into a template that did not contain it. | The installer's own "no unresolved template variables" check passed — a missing placeholder leaves nothing unresolved. | The config key did nothing; every install silently inherited the source project's directory names. Now covered by proof `P22`. |
| 4 | **`P22`'s own first draft** — the proof written to catch #3 — treated a placeholder named in a *comment* as a live substitution site. | The proof itself: under the exact mutation it exists to catch (placeholder removed from the code, mention left in a comment) it stayed **green**. | Caught only because the mutation was run before the proof was trusted. The fix strips comment lines from code templates; the episode is why "mutation-test every new proof" is a rule and not a habit. |

The first three were found by accident or by a reader, never by the suite; the fourth was found
only because the proof was mutation-tested before being trusted — which is the one repeatable
defence this class has.

### 4a-i. A rule that only refuses things is only tested by trying to do the thing it refuses

The fifth incident is the same family, and it is the worst of them, so it gets its own heading.

For three releases the **bulk-output exclusion** and the **protected-deletion guard** were
completely dead, while the suite was green. `escre()` escaped a config value for an awk regex
*and* for a sed replacement; the composite rule builders then escaped it again. Every `/` came
out as `\\/`, gawk rejected the whole program with *"backslash not last character on line"* — a
**syntax error, not a warning** — awk exited non-zero, `$EXCLUDED` came back empty, and
`[ -n "$EXCLUDED" ]` read that as *nothing excluded, allow the commit*. Any pattern containing a
slash, which is every realistic one including the shipped example, disarmed both rules.

Everything that could have caught it was pointed slightly to one side:

- `P14` asserts no `{{VAR}}` survives rendering. None did — the value substituted **perfectly**,
  into something awk could not parse.
- `P16` asserts an *empty* config value disables rather than widens. The value was not empty.
- A proof grepped the rendered hook for the `ALWAYS_BLOCK` pattern and treated finding the string
  as coverage. The string was there. The rule did not work.
- Every other proof staged files these rules were **not** supposed to block, and watched them not
  be blocked.

The common factor: **nothing had ever staged a file the rule existed to refuse.** A refusal rule
produces no output when it is working and no output when it is dead. Its resting state and its
broken state are byte-identical, so only an attempt distinguishes them.

So, as a standing obligation rather than an aspiration:

> **Every rule that refuses must have a test that provokes the refusal, and a test that the
> permitted case is still permitted.** One without the other is not coverage: a rule that blocks
> everything passes every refusal test, and a rule that blocks nothing passes every allow test.

Acting on it exposed four more rules that had never refused anything in a test — `ALWAYS_BLOCK`,
its documented precedence over the allowlist, the `BULK_ALLOW_LOGS` exemption, and three of the
criteria checker's eight FAIL branches. None was broken. That is not reassurance; it is a sample
of one. They are covered now by `P32` and `P38`, and the audit that found them is in
`BUILD_LOG.md`.

The general lesson is not "write more checks" but a specific one about how
to write them:

**A check that can only observe what is present must be paired with one that asserts what must
exist.** Count the things you expected to find and fail on zero — `P22` fails if fewer than 20
substitutions parse out of `install.sh`, because a parser that silently matches nothing would
otherwise report a clean sheet forever. `P16` asserts an empty config value produces a *disabled*
rule rather than a matching one. When a check reports success, ask what it would have looked like
had it examined nothing at all; if the answer is "the same", it is not yet a check.

## 5. Escape hatches are documented, or they get invented

A gate with no way out gets routed around: `--no-verify`, a rewritten criteria file, a hook
quietly unwired. The route around is undocumented by construction, so it leaves no trace, and
the next person cannot tell a bypassed run from a clean one.

So every gate ships with **one documented escape that logs its use**. This trades a small amount
of enforcement for a large amount of auditability, which is the right trade for a system that
assumes cooperating agents and exists to catch mistakes rather than defeat adversaries.

The same logic makes the Stop hook a **strong default rather than an inescapable gate**. A
harness that overrides a blocking hook after a run of consecutive blocks is not a flaw to
engineer around — design for it: make every block message name the specific unproven thing and
the exact command that proves it, so the run makes progress instead of thrashing to the cap and
giving up silently.

## 6. The harness is written for the agent, not the operator

The reader of these files is usually a language model with no memory of how any of it came to
be, arriving mid-project with a narrow task. Documentation written for a human who will "get up
to speed" is the wrong artifact for that reader.

Practically, this means:

- **Orientation before exploration.** A generated map of the repository beats grepping a large
  tree, and it surfaces couplings a grep cannot.
- **Machine-read files declare that they are machine-read**, and name their column order as a
  contract. A human tidying a table into a nicer layout silently disabled a mutex once; the
  header now says not to.
- **Error messages are instructions.** `BLOCKED: staged set spans 2 lanes` is a diagnosis;
  *"this is what `git add -A` produces — stage explicit paths"* is a fix. An agent given a
  diagnosis invents a workaround; an agent given a fix applies it.
- **Every rule carries its incident.** Not for sentiment — because a rule whose reason is
  documented survives its first inconvenience, and one without a reason gets deleted by the
  first agent it blocks.

## 7. Verifier quality is the ceiling on autonomous work

However good the generator gets, the system can only reliably produce work as good as its
verifier can *check*. Everything above the verifier's resolution is unverified output that
happens to be correct — and you cannot tell which parts those are.

This has one uncomfortable implication and one liberating one.

**Uncomfortable:** the mechanisms here cannot tell whether the criteria are the *right* criteria.
A contract full of easy statements passes cleanly and proves nothing. Choosing what must be true
is a judgement call and stays one; the machinery only guarantees that whatever you claimed, you
cited. Anyone who reads a green check as "this is correct" rather than "this is what was
claimed, and it was cited" has misread it.

**Liberating:** improving the verifier raises the ceiling on everything at once, with no change
to the generator. Given a choice between making the work better and making the checking sharper,
the checking usually pays more — and it compounds, because a sharper verifier makes the next
lane's evidence better too.

## 8. Fast enough to survive contact with daily use

A pre-commit hook that takes three seconds is a hook people bypass. A Stop hook that takes a
minute is a Stop hook someone disables. Speed here is not an optimisation; it is what keeps the
mechanism installed.

Which is why expensive verification does **not** belong in a hook. It belongs in a criterion:
run once, deliberately, with its output cited as evidence. That is the difference between a
check that runs at every turn boundary and a check that ran when it mattered and left a record
that it did.
