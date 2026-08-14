# RUN_LOG.md — <one line: what this run is for>

Copy this to the repo root as `RUN_LOG.md` and fill it in **before your first write**. It is your
criteria contract, your budget ledger, your decision log and your resume state, in one file.

In **ADVISORY** mode this is the only record and nothing enforces it.
In **ENFORCED** mode `.criteria/lanes/<id>.md` is the mechanical copy that the Stop hook reads;
keep the criteria here in sync, or just point at it.

Delete the italic guidance lines as you fill each section in.

---

## Header

| | |
|---|---|
| task | |
| mode | ADVISORY / ENFORCED  *(from START-HERE.md §1 — say which, do not guess)* |
| started (UTC) | |
| revert to | *One of three: (a) `git tag pre-<run>-<date>` created BEFORE the first commit — put the tag here; (b) `n/a — not committing`; (c) `n/a — scoped branch <name>`, when the run is additive and lives on its own branch, so deleting the branch is the revert. Pick one and say which.* |
| lane / session id | *ENFORCED: the value of `AGENT_SESSION_ID`* |

## Caps  *(numbers, set before phase 2 — METHOD.md §5)*

| cap | declared | consumed (say how estimated) | at 80%? |
|---|---|---|---|
| tokens | | | |
| wall clock | | | |

*The token row is a **budget declaration**, not a control — you cannot read your own meter, and two
of three fresh-agent runs went over without noticing (`EFFICIENCY.md` §3). Give every dispatched
subagent its own ledger row, and treat any bytes-based estimate of one as a **floor**: the measured
run under-estimated its grader ~5× because a dispatcher only sees the envelope, never the
subagent's internal spend. At ~80%: stop launching new work, finish what is running, complete the
RESUME section below, stop cleanly.*

## Pre-rulings  *(METHOD.md §2 — settle these before starting, so the run never stalls)*

| question | ruling |
|---|---|
| out of scope | |
| may change freely | *anything version control can undo* |
| must never do | *push, publish, send, delete frozen data, change external state* |
| conflicting conventions | |

## Phases  *(METHOD.md §1 — phase 0 writes nothing)*

| # | phase | stop condition | done? |
|---|---|---|---|
| 0 | recon — read, do not write | shape of the work is known and written down | |
| 1 | plan + criteria below | every criterion written, all `fail` | |
| 2 | | | |
| 3 | | | |

## Criteria — **every one starts `fail`**

*A criterion is a statement that could be shown false. Write them in phase 1, before the work.
Nothing flips to `pass` without a citation that resolves: a `file:line`, a `$` command with its
output pasted under it, a hash, or a `name=number`. "No problems found" is not evidence.*

```
[criterion]
id: <short-slug>
statement: <what must be true, phrased so it could be falsified>
status: fail
evidence:
verified_by:
timestamp:
```

*(copy the block per criterion)*

## Spend ledger  *(update at every phase boundary — EFFICIENCY.md §3)*

| phase | tokens (est.) | how estimated | notes |
|---|---|---|---|
| | | | |
| **total** | | | |

*Say how you arrived at each number. **You probably cannot read your own token meter** — most
harnesses do not expose it mid-run — so an honest rough estimate beats a confident fake one.
Acceptable entries in the "how estimated" column, in descending order of quality:*

| how estimated | when |
|---|---|
| `harness-reported` | your runtime actually told you |
| `input bytes / 4` | you know how much text you fed in (≈4 bytes per token for English/code) |
| `N calls x ~M tokens` | rough call-count arithmetic — say what you assumed M was |
| `rough, not instrumented` | you genuinely do not know |

*The last row is a fine answer and the only dishonest one is an unlabelled number. If the total is
a guess, write "guess" next to it — see `EFFICIENCY.md` §3, which says plainly that nothing here
can measure your spend for you.*

## Decisions  *(METHOD.md §3 — default-and-log; append, never rewrite)*

| # | decision | why | how to reverse |
|---|---|---|---|
| D1 | | | |

## Degraded / unproven  *(anything that did not fully work — this goes at the TOP of your report)*

| what | why | is it a blocker? |
|---|---|---|

## RESUME  *(keep current from phase 2 onward; this is what a successor reads first)*

- **State right now:**
- **Next three actions:** 1. 2. 3.
- **Do not redo:** *(work already completed and committed)*
