# METHOD.md — how to run unattended work that can be trusted afterwards

Extracted from roughly four months of unattended multi-agent runs in a private research
repository. **Every rule below carries the incident that produced it in one line.** That is
deliberate: a rule with its failure attached survives its first inconvenience, and a rule without
one gets deleted the moment it is annoying.

Read once, work from it. Do not re-read per phase.

---

## 1. Phases, with explicit stops

Work in phases. Each phase ends with a **stop**: a written statement of what is now true, what it
cost, and what the next phase will do. Write it into `RUN_LOG.md` before starting the next phase.
A run that ends mid-phase and has been logging at boundaries is resumable; one that has not is a
restart.

> *Incident: an authoring agent ran out of context mid-pass. The running-state file was written
> incrementally as batches landed, so the successor resumed instead of restarting — it cost
> nothing.*

**Phase 0 is always recon, and it writes nothing.** Before any modification:

- read the governing documents (this file, the repo's own contributing/agent docs, `RUN_LOG.md`);
- establish the shape of the work — how many files, what conventions, what already exists;
- identify what you would need to be wrong about for the plan to fail.

Phase 0 exists because the expensive mistake is discovering the repository's actual conventions
in phase 3, after two phases of work assumed otherwise. **Do not write in phase 0.** If you find
yourself editing during recon, you have started the work without a plan.

A normal shape: `0 recon → 1 plan + criteria → 2 smallest real change → 3 verify → 4 the rest,
in tranches → 5 independent grading → 6 report`. Collapse it for small tasks; keep the stops.

## 2. Pre-rulings — settle it before you start

**Before phase 1 ends, write down the decision you would otherwise stall on.** An unattended run
that stops to ask has failed at the thing it was for. So: enumerate the foreseeable decisions and
rule on each, in `RUN_LOG.md`, in advance.

Rule on at least these:

| pre-ruling | typical answer |
|---|---|
| What is out of scope? | Name it. Scope discovered mid-run is scope creep. |
| What may you change without asking? | Anything version control can undo. |
| What may you never change? | Anything it cannot: pushes, external/published artifacts, deletions of frozen data, anything outward-facing. |
| **Does this run commit at all, and to what branch?** | **Ask this first.** See the note below. |
| What is the revert path? | A tag written down **before the first commit** — or "n/a, not committing". |
| Which conventions win if two conflict? | Pick one, write it down; do not decide per-file. |
| What is the token/time budget? | A number, in `RUN_LOG.md` (§5). A declaration, not a control. |
| **What if a lane ends without committing?** | **Leave it in the working tree, record what is uncommitted and how to undo it by hand, and say in the report that it is not durable. Do not invent a removal commit for something never committed.** |

**The operator should rule on git before the run starts, not the agent during it.**
`templates/task-prompt.md` now carries a **PRE-RULINGS — GIT** block covering commit policy, push
policy, branch policy, the revert tag, and the ends-without-committing case. Fill it in when you
write the prompt. A fresh agent had to improvise all five from a task that mentioned none of them,
and reported afterwards that the docs should have forced the ruling up front — which is this
section's own principle, turned on this document. The worked example for the last row: a registry
row added in a turn that never committed leaves nothing to remove, so there is no removal commit to
make, and an agent without a ruling produces something that reads like a skipped step.

> *Incident: the standing rule became "act, don't ask — everything git can undo", paired with a
> hard floor of things git cannot undo. Removing the approval gate without that floor is
> recklessness; keeping the gate made every unattended run stall.*

**When this method and your operator's standing instructions conflict, the operator wins.** This
document assumes work lands in commits, because that is where it came from. Plenty of operators
have standing rules that override that — *never commit unless asked*, *never commit to the default
branch*, *branch first*. Those are not exceptions to be worked around; they outrank everything
here, including §5's revert tag and §10's commit rules. Rule on it in phase 1 and write the ruling
down. If you are not committing: say so in `RUN_LOG.md`, skip the revert tag, and note that the
work is uncommitted in your report so nobody assumes it is safe.

> *Found by a fresh agent running this method for the first time: it hit exactly this conflict
> mid-run, resolved it correctly and conservatively, and reported that the docs should have forced
> the ruling up front instead of letting it surface implicitly. It was right.*

## 3. Default-and-log: the ambiguity you did not foresee

You will hit cases no pre-ruling covers. **Do not stop, and do not silently pick.** Take the most
conservative option that still ships, and log it in `RUN_LOG.md` under DECISIONS with what you
chose, why, and how to reverse it.

Four defaults, each learned from a specific loss:

- **Emit inferred, do not drop.** When a heuristic resolved something rather than the parser
  seeing it directly, record it and mark it `inferred`. Dropping it loses information silently;
  marking it loses nothing.
- **Record parse-failed, do not skip.** A file you could not parse becomes a node with
  `status: parse-failed`, not an absence. *Incident: an unresolvable reference that is dropped is
  indistinguishable from one that never existed; recorded, it is a work item.*
- **Represent both conventions; do not normalise.** When a repo uses two spellings of the same
  idea, carry both with their scopes. *Incident: six differently-scoped phrasings were nearly
  collapsed into one string — each was scoped to a tested set, and collapsing them would have
  silently widened the claim.*
- **Degrade and report, never fail closed on a judgment call.** If a quality gate fails, stamp the
  output `degraded` and say so; do not discard the work and do not quietly pass it.

> *Incident: a graph was stamped `accuracy: degraded` because precision measured 0.893 against a
> 0.90 gate. Every shortfall item was hand-traced to a real evidence line and was probably a true
> edge — **and the stamp stayed**, because "the gate failed as written and a passing story is not
> a passing number."*

## 4. Halt conditions — narrow, specific, biased toward continuing

**Almost nothing should stop an unattended run.** Anything that can degrade and be reported must
degrade and be reported. Halt only for:

1. **The hard floor** — an action version control cannot undo (push, publish, send, delete frozen
   data, change external state). Do not do it. Write down the exact command for a human and
   continue with everything else.
2. **A refusal from a gate you did not install** — the target repo already has a coordination
   system or hook manager. Report it; do not route around it (`ADOPT.md` §1).
3. **A cap breach** — see §5. Finish what is running, write the resume state, stop cleanly.
4. **Destroying someone else's uncommitted work** — if proceeding would overwrite changes you did
   not make and cannot restore.

Everything else: decide, log, continue. **Not halt conditions:** an ambiguous requirement (pick
the defensible option and log it), a failing check (report it), a tool you lack (state the command
and move on), work that turns out larger than expected (tranche it, §6).

## 5. Caps, and the state that survives them

Set these in `RUN_LOG.md` before phase 2, as numbers:

- **A token budget declaration.** *Worked example: a graph build ran 3.81 M tokens against a 4.5 M
  declaration — the number was set first and the run reported against it.* **It is a declaration,
  not a control: you cannot read your own token meter, and two of three fresh-agent runs went over
  without noticing** (`EFFICIENCY.md` §3). Declare it, report against it, do not rely on it. The
  spend mechanism you *can* enforce is staged tranches — `EFFICIENCY.md` §1 and §6 below.
- **A wall-clock limit.** *Same run: 35 minutes against a limit that was not approached. A limit
  you never hit still has to exist, or you cannot tell a fast run from a lucky one.*
- **A revert tag, created before the first commit**, so the whole run undoes in one command.
  *If the run is not committing, say so and record that no tag is needed* — settle it in the
  pre-rulings (§2), not mid-run.
- **At ~80% of the declared budget: stop launching new work.** Finish what is running, write the
  resume state into `RUN_LOG.md` (current state + the next three actions), stop. This inherits the
  same weakness: 80% of a number you cannot measure is a prompt to stop early, not a trigger.

**Never abandon completed work because a later phase failed.** Commit what is done, in its own
scoped commit, then stop. Work that exists and is not committed is work that does not exist.

## 6. Staged spend — the two-tranche pattern

**Do not spend a large budget on a mechanical pass you have not sampled.** Run a first tranche,
audit a sample of its output against a written standard, then decide whether to spend the rest.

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
   the change was neutral (see §8).

## 7. Evidence over assertion

**Show the command and its output.** Never claim a check you did not run, and never describe a
result you did not read.

- A claim in a report cites a `file:line`, or a `$` command with its output pasted beneath it, or
  a hash, or a `name=number` measurement.
- **"No problems found" is not evidence.** It is rejected by name by `check.sh`, and it should be
  rejected by you in ADVISORY mode too, where nothing mechanical will catch it.
- **A changed verdict or a failed check goes at the TOP of the report.** Never buried in a table.
  *Incident: a post-freeze probe reversed a pre-registered headline result. It was elevated to the
  first line of the report, the original claim was left standing verbatim beside it, and both were
  reported with their scopes attached. A protocol that can only confirm its own headline is not a
  protocol.*
- **Verify the artifact that ships, not the exit code.** *Incident: a build script carried a
  duplicate copy of its emitters, so a fix to the source left the actual deliverable unchanged —
  while both builds printed `Verification: OK`.* Grep the emitted file for your change.

## 8. Instrument before you trust — this project's core claim

**Validate a checker against a known-positive AND a known-negative before believing its output.**
A checker that has only ever been run on real input has not been shown to work; it has been shown
to run.

Three incidents in this project's history, all the same shape:

- A claim-checker's mask for version-like tokens was `\d+\.\d+`, which also matched every p-value
  and ratio. It stripped the entire class of number it existed to check, then reported `ok` having
  examined nothing. **It printed the count of tokens it checked — `[]` — and nobody read it.**
- A summary-quality gate scored 18/20 while passing all four fabricated summaries in the sample and
  failing the one clean one. Fluent invention and dull correctness are indistinguishable to a
  role-vs-paraphrase test.
- A config value documented as "disables this check" was substituted into a regex literal, where
  empty means *match everything*. One such check failed closed and loud; another failed **open and
  silent**.

So: **before trusting any gate, feed it one input it must reject and one it must accept.** If it
cannot fail, it is not a gate. And **a verdict with no count of what was examined is not a
verdict** — `ok` and "there was nothing to check" must not print the same word.

## 9. Subagents: when to spawn, and why exploration is the expensive mistake

**Exploration in the orchestrator's context is the expensive mistake.** Not only for tokens —
though a broad search can cost more than the work — but because *a head that has read the files
has opinions about them and can no longer referee its own subagents' findings*.

| do it yourself | dispatch it |
|---|---|
| Read the governing docs and `RUN_LOG.md` | Any search across many files whose answer is a conclusion, not the files |
| Author the plan, the criteria, the decisions, the report | Bulk mechanical passes (renames, extractions, per-file edits) |
| Confirm **one** load-bearing fact where writing the brief costs more than the check | Anything you would otherwise verify about your own work |

> *Rule of thumb from the source: one command is not a lane; two commands means you are executing
> — dispatch it.*

**Grading is always dispatched, never self-performed.** Give the grader the artifact and the
criteria and **nothing else** — not the plan, not your rationale, not your self-assessment.

**"Nothing else" is harder than it sounds, so it is now mechanical.** Handing over the criteria
file hands over your `status:`, your `evidence:` and your `verified_by:` — the conclusion, the
argument for it, and the fact that someone has already signed off. Use the brief instead:

```sh
sh <CRITERIA_DIR>/check.sh brief <lane-id>
```

It emits the statements and their ids and nothing else, by allow-list. In ADVISORY mode, where
there is no installed checker, do the same by hand: paste the criterion **statements**, never the
block. Proof `P28`; the measured argument for it is in `PRIOR_ART.md` §1 — a monitor's ability to
catch a bad claim collapses when the subject holds context the monitor cannot see, and here the
asymmetry runs the wrong way by default.

> *Incident: a summary asserting `p=0.66` survived two self-reviewed passes against a file stating
> `p=0.001` twice. Incident: an author's headline criterion was failed by a fresh grader that
> quoted his own proof document back at him — twenty lines below the claim, the same document
> contained the counter-example. He was not careless; he simply already believed it.*

Escalate a contested verdict to a **second grader with a different lens**, not to an argument.

Tier the model to the job: cheapest tier for mechanical checks, mid tier for prescriptive
execution, the strongest tier only for verdict-bearing verification. Never let a subagent silently
inherit the orchestrator's tier — set it explicitly on every dispatch.

## 10. Committing

One commit touches one top-level directory. Scoped `git add <paths>` only — never `git add -A`,
which will sweep up whatever another process is writing. Never `--amend`, never force-push.

> *Incident: an agent amended a commit that had already been pushed. The local branch and the
> remote diverged; the only ways forward were a force-push or an unpick. Recovered without data
> loss, and it should never have been possible.*

**In ENFORCED mode all three are mechanically refused, not advised.** `.githooks/pre-commit`
rejects any staged set spanning more than one first path component (root files count as one lane
called `<root>`), rejects secret-shaped filenames, and blocks `--amend`. **Plan your commits
before you stage**, or the hook will stop you mid-flow: a task that touches content, its criteria
contract and the run log is **three commits**, not one. In ADVISORY mode nothing refuses anything
and it is on you.

**Order across lanes does not matter to the hook**, and no rule here imposes one. A readable
default is content → its criteria contract → the run log, so the history reads as "the work, then
its proof, then the record". Any order passes.
