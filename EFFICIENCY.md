# EFFICIENCY.md — token mechanisms, and exactly how much of this is measured

Read this when a phase will touch many files or cost real tokens. Skip it otherwise.

---

## 0. The honest position, first

**No mechanism below has a measured saving.** Nobody ran the same job twice — once with the
mechanism and once without — so there is no A/B baseline, and any "cuts cost by N%" claim here
would be the first unverified claim in a repository whose entire argument is that claims must be
evidence-bound.

What *is* measured is one run's **accounting**: a bulk pass over a repository, with a ceiling
declared before it started and the consumption reported against it.

| measured | value | what it does and does not show |
|---|---|---|
| tokens consumed vs. budget declaration | **3.81 M against 4.5 M** | Shows a run can report against a declared number. Does **not** show any mechanism saved anything, and does **not** show the number was enforced — see §1 and §3. |
| files that entered the semantic pass | **1 524** | Scope, not efficiency. |
| nodes never opened at all (`stub`) | **383** of 3 298 | The stub-don't-read rule applied at scale. The token cost of *not* applying it was never measured. |
| nodes with no summary (out of scope for the pass) | **847** of 3 298 | A scope boundary, explicitly distinguished from a budget failure in that run's report. |
| wall clock vs. declared limit | **35 min**, limit not approached | A limit you never hit still has to exist, or you cannot tell a fast run from a lucky one. |

Everything in §2 is therefore a **practice with a rationale**, not a benchmarked optimisation.
Treat them as defaults that are cheap to follow and hard to regret — not as numbers.

## 1. The one mechanism an agent can actually enforce: staged tranches

Everything else in this file is a practice you honour or a number you write down. **This one is
different in kind, and it leads because of that difference.**

**Do not spend a large budget on a mechanical pass you have not sampled.** Spend a slice, audit a
sample of its output against a standard written *before* the audit, then decide whether to buy the
rest.

An agent can enforce this. It is a **decision point, not a measurement** — it needs no token meter,
no hook and no external observer. The agent knows whether it has run the audit, and it knows what
the audit said. Contrast §3, where the agent must know a number it has no way to read.

The worked example, in full, because its ending is the point:

> A bulk summarisation pass ran in two tranches. Tranche 1 was audited at 18/20 against a
> pre-written quality standard; two failures were fed back into the tranche-2 prompt as named
> negative examples. Tranche 2 also scored 18/20 — **and its failure mode was worse.** Feeding
> back "don't hedge" pushed the summariser from vague-but-harmless into confident invention: one
> summary described capabilities the source did not have. The gate passed both times and the
> second output was more dangerous than the first.

Three transferable rules from that:

1. **Audit the tranche before buying the next one.** The sample is cheap; the pass is not.
2. **A fix aimed at one failure mode can manufacture another.** Re-audit after changing a prompt;
   do not assume the fix was free.
3. **The score did not move and the quality did.** A stable metric across a change is not evidence
   the change was neutral.

Full version, with the halt rules around it: `METHOD.md` §6.

**No saving is claimed for this either.** §0 holds: what tranching buys is a *place to stop*, and
the measured fact about it is that the stop happened twice and the second audit was the one that
mattered. That is not a token measurement.

## 2. The other mechanisms (used in real runs; unmeasured)

**Static extraction first; the model only where static cannot reach.** Parse what a parser can
parse — imports, path literals, links, config keys — and spend model tokens only on the residue
that genuinely needs judgment. In the source run the deterministic extractors produced
10 418 `verified` edges against 4 321 `inferred` ones, so roughly 70% of the relationship graph
came from parsing rather than inference. *(That ratio is a fact about the output, not a
measurement of tokens saved.)*

**Stub, don't read.** Large, binary and generated files get a node built from `stat` alone —
size, path, type — and are never opened. Enforced in one function, so there is a single place
that decides what may be read. 383 nodes in the measured run were built this way.

**Content-hash what you process.** Hash the bytes you handled, store the hash, and skip unchanged
inputs on a re-run. *Caveat from the source, worth inheriting: line-ending normalisation interacts
with content hashing — a file that is CRLF on disk and LF in git hashes differently through the
two paths, and you will chase a phantom change. Decide which bytes you hash and write it down.*

**Byte-budget batching, not file-count batching.** Batch by total bytes, because file sizes vary
by orders of magnitude and "20 files per batch" is a batch size that is sometimes 4 KB and
sometimes 4 MB. Byte budgets give predictable per-call cost; file counts do not.

**Cheap-tier delegation.** Mechanical passes go to the cheapest model that can do them; the
strongest tier is reserved for verdict-bearing work. Never let a subagent silently inherit the
orchestrator's tier — set it explicitly on every dispatch.

**Explorer subagents, so exploration never lands in your context.** A broad search returns a
conclusion to you, not the files it read. This is a token mechanism *and* an independence
mechanism — see `METHOD.md` §9: a head that has read the files can no longer referee its own
subagents' findings.

**Incremental re-runs.** Re-process only what changed since the last manifest. *Caveat, again
from the source: the incremental path there rebuilt derived relationships globally rather than
incrementally — correct and cheap at that size, but not O(changed). Check whether "incremental"
means incremental in the thing you are running, and say which you measured.*

## 3. The budget declaration — a convention, and it has been breached

What earlier versions of this file called a **token ceiling** is a **budget declaration**: a number
the operator states up front and the agent reports against. It is not a cap, a control or a limit,
and the rename is here so nobody reads it as one.

**Why it cannot be enforced from inside.** No agent can read its own token meter. This is a
property of agents in general, not a defect in this implementation — there is no hook, script or
proof in this repository that could fix it, and a future version will not have one either.
**Enforcement requires an external harness watching the meter, and nothing in this repository can
provide that.** Whoever runs the agent either watches the number or does not; the documents cannot.

**The measurement, kept because it is the evidence.** Three fresh-agent runs on a real cloned repo,
each given the same 60 000 declaration in its prompt:

| run | declared | agent's own ledger | actual (harness-reported) | verdict |
|---|---|---|---|---|
| ADVISORY (1st) | 60 000 | within | 48 717 | within |
| ENFORCED | 60 000 | no breach reported | **68 150** | **over by 13.6%, unnoticed** |
| ADVISORY (2nd) | 60 000 | **"~38 000 est. at close — no (~63%)"** | **61 902** *(plus 45 872 for the grader it dispatched)* | **over, unnoticed, and under-estimated by ~38%** |

**No run reported a breach, because nothing could detect one.** Two of three silently went over.

The third run is the sharpest evidence in this file, and it is worse than the first two: the agent
did not merely fail to notice, it **wrote a specific number in its ledger and that number was wrong
by about 38%** — and it labelled the row "how estimated: input bytes / 4", honestly, which is
exactly the estimator the accounting convention below permits. A careful agent following the
convention correctly still produced a figure that was 23 900 tokens light. It also did not count
the subagent it dispatched, whose 45 872 tokens are real spend against the same budget.

A number that agents breach without noticing, while sincerely reporting themselves within it, is a
reporting convention. Calling it a control would be false.

So: **declare it, report against it, and do not rely on it.** The mechanism you can actually rely
on is §1 — because it asks the agent to make a decision, not to read a meter it does not have.

### The accounting convention

`templates/RUN_LOG.md` carries a **spend ledger**. Update it at every phase boundary, not at the
end — a ledger written at the end is a reconstruction.

| phase | tokens (est.) | how estimated | notes |
|---|---|---|---|

Three rules that make it worth having:

1. **Declare the budget before phase 2**, as a number, in the Caps table. A number set after the
   spend is a description.
2. **Every row says how it was estimated.** "How estimated" is a required column because an
   unlabelled number in a spend table is exactly the kind of unsourced claim the rest of this
   repository exists to catch. Acceptable answers include *"harness-reported"*, *"sum of input
   bytes / 4"*, and *"rough, not instrumented"* — the last one is fine, and lying by omission is
   not.
3. **At ~80% of the declared budget, stop launching new work.** Finish what is running, complete
   the RESUME section, stop cleanly (`METHOD.md` §5). Note what this rule inherits: 80% of a number
   you cannot measure is also a number you cannot measure. It is a prompt to stop early, not a
   trigger.
4. **Every dispatched subagent gets its own ledger row**, estimated like any other and labelled.
   The run that breached worst had one grading row where the honest answer needed two.

### The known bias, stated as a direction and a factor

The harness does not expose a token meter to the running agent — not for itself, and not for the
subagents it dispatches (checked, this harness, 2026-08-13). So the ledger's subagent rows can
only estimate the **dispatch envelope** — prompt plus returned result — while the subagent's real
spend includes every file it read and every tool loop it ran, none of which the dispatcher ever
sees. The convention therefore **undercounts, in a knowable direction, proportionally to how much
subagent work the run does.** A run that dispatches nothing has only its own estimator error; a
run that leans on subagents is biased low by construction.

Measured, from the third fresh-agent run (the only one with both a ledger and harness telemetry):

| row | ledger estimate | harness-reported | factor |
|---|---|---|---|
| the run's own work | ~29 000 (38k total minus grading row) | 61 902 total incl. dispatch | ~1.6× light overall |
| the dispatched grader | ~9 000 ("1 call × ~9k") | **45 872** | **~5× light** |

One run, so the factors are anchors, not constants. The direction is not: **an
input-bytes-over-4 estimate of a subagent is a floor, never a ceiling.** Write subagent rows down
anyway — a floor with a stated bias is usable; the alternative measured here was three breaches
with no explanation.

## 4. What is deliberately not here

**Parallel multi-agent orchestration.** The coordination primitives are proven — lanes, the
registry mutex, worktree-safe hooks, all covered by proofs `P01`–`P07` — but running several
agents concurrently on real work was never done in the source project. Shipping a concurrency
story on untested primitives-in-combination would break the same rule this file opens with. See
`README.md` § "What this is not".
