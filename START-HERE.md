# START-HERE.md — you are the orchestrator

This folder gives you a **method** for running unattended work here, and optionally the **gates**
that enforce it. Read this, run the four commands, load one more file.

## 1. Find your mode (run these; they answer everything)

Run them **one at a time** — four independent checks, not a pipeline. `git config` exits non-zero
when unset, so chaining with `&&` stops after B and you will read C and D as empty when you never
ran them.

```sh
git rev-parse --show-toplevel                    # A. repo root, or an error
git config core.hooksPath                        # B. no output = gates NOT enforced
ls .criteria/lanes/ 2>/dev/null                  # C. missing = no criteria contracts
ls RUN_LOG.md 2>/dev/null                        # D. present = run already in progress
```

| what you saw | mode | what it means |
|---|---|---|
| **B printed nothing**, or C errored | **ADVISORY** | Nothing is enforced. The method is yours to honour; criteria live in a plain file you maintain. A real working mode, not a degraded one — but discipline here is **voluntary** and you must say so in your report. |
| **B printed a path** and C listed a directory | **ENFORCED** | Hooks refuse cross-lane commits; a Stop hook blocks your turn while criteria are unproven. |
| **D present** | **RESUMING** | Do not start over. Open `RUN_LOG.md`, find the last completed phase, continue from the next one. |

*C counts as present when the **directory** exists, even if empty or holding only `.gitkeep`.*
**Unsure? Run `sh doctor.sh` — it is the tie-breaker.** `HEALTHY` = enforced and live; a failure or
a missing script = treat as advisory until fixed.

ADVISORY → ENFORCED: `bash <this-folder>/install.sh --config <your.config.yml>`; read `ADOPT.md`
§1 first — never install into a repo you do not own without it.

## 2. Start the run

**Copy the run log to the repo root and fill in its header — your first action, before any other
write:**

```sh
cp <this-folder>/templates/RUN_LOG.md ./RUN_LOG.md
```

It carries your phases, caps, criteria (all starting FAIL) and spend ledger. In ENFORCED mode it
sits alongside `.criteria/lanes/<id>.md`, the mechanical copy. No structure given? Fill in
`<this-folder>/templates/task-prompt.md` and work from that.

**Settle this before anything else: does this run commit, and to what?** The task may not say, and
your operator may have standing rules ("never commit unless asked", "never commit to the default
branch"). **Those outrank this method — always.** Record the ruling in `RUN_LOG.md` before phase 2,
including whether a revert tag is needed at all (not committing → not needed). Do not let this
surface mid-run as an implicit conflict.

## 3. Load one more file

- **`METHOD.md`** — **read now, in full.** Phases, pre-rulings, what to do with unforeseen
  ambiguity, when to halt (rarely), when to spawn a subagent. Read once; do not re-read per phase.
- **`EFFICIENCY.md`** — only when a phase will touch many files or cost real tokens.
- **`ADOPT.md`** — only if installing the gates. **`LIMITS.md`** — before trusting a gate.

Everything else is reference, indexed from `README.md`. Do not read it speculatively.

## 4. The four rules that survive everything else

1. **Every claim gets a citation** — a `file:line`, or a command with its output. "No problems
   found" is not evidence and is rejected by name.
2. **Write the criteria before the work.** One authored afterwards is written to be the result.
3. **Never verify your own work in your own context.** Dispatch a fresh reader: once you finish
   something you believe it, and a checker with a prior belief is not a checker.
4. **Decide and log; do not stall** (`METHOD.md` §4). Waiting for approval is never the correct
   state for an unattended agent.

## 5. Before you report done

- Every criterion in `RUN_LOG.md` is `pass` **with a citation**, or is honestly still `fail`.
- Anything unproven, skipped or worse than when you started goes at the **top** of your report.
- **ADVISORY close** (by hand, no command): every criterion cited or still `fail`; ledger totalled;
  DEGRADED filled or explicitly empty; one sentence saying the gates were **self-imposed**.
- **ENFORCED close:** `sh .criteria/check.sh check` exits 0 and `sh doctor.sh` says HEALTHY.

**Scaling down.** For a small task keep **Criteria**, **Decisions** and **Degraded/unproven**;
collapse Caps, Phases, Pre-rulings and Resume to a line each. Never drop the criteria — a one-line
change reported without evidence is as unverifiable as a thousand-line one.
