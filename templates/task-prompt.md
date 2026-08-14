# task-prompt.md — paste this with your task

Fill the blanks, paste the whole thing to the agent. It carries the phase structure, the caps, the
halt conditions and the criteria contract, so you do not have to explain the method.

Everything in `<angle brackets>` is yours to replace. Lines without brackets are the method and
should be pasted as-is.

---

```
You are the orchestrator for this repository. Read default-fail/START-HERE.md first and
follow it. <-- adjust the path if you put the folder somewhere else.

TASK
<what you want done, in one or two sentences. Concrete beats complete.>

DONE MEANS
<how you will know it worked. If you cannot state this, the run cannot either — it becomes
your criteria, and criteria that default to FAIL are the whole mechanism.>

OUT OF SCOPE
<name it explicitly. Scope discovered mid-run is scope creep.>

CAPS
- Token budget declaration: <number>. At 80%, stop launching new work, finish what is
  running, complete the RESUME section of RUN_LOG.md, and stop cleanly. Count subagent
  spend against it. This is a declaration you report against, not a limit anything
  enforces — you cannot read your own meter.
- Wall-clock limit: <duration>.

PRE-RULINGS — GIT  (fill these in BEFORE the run; do not leave them to be improvised)
- Commit policy: <one of: commit each phase / commit once at the end / do NOT commit,
  leave changes in the working tree>.
- Push policy: <default: never push. Say so explicitly even when it is obvious.>
- Branch policy: <one of: work on the current branch / create <name> first / never commit
  to the default branch>.
- Revert tag: <create one before the first commit and record it in RUN_LOG.md — OR, if this
  run does not commit, state "not needed, this run does not commit">.
- If a lane ends WITHOUT committing: <default: leave the work in the working tree, record
  in RUN_LOG.md exactly what is uncommitted and how to undo it by hand, and say plainly in
  the report that the work is not durable. Do NOT invent a removal commit for something
  that was never committed — there is nothing to remove.>

AUTHORITY
- Act, do not ask, for anything version control can undo. Log every judgment call in
  RUN_LOG.md with its reverse path.
- NEVER, without exception: git push, publish or send anything outward-facing, delete
  <name any frozen/protected paths>, or change state outside this repository.
- If you hit something outside both lists: pick the most defensible option, log it as an
  UNCATEGORIZED DECISION, and keep going. Do not stall waiting for me.

METHOD (non-negotiable)
- Phase 0 is recon and writes nothing. Then plan + criteria, then the smallest real change,
  then verify, then the rest in tranches.
- Write the criteria BEFORE the work, in RUN_LOG.md, every one starting `fail`.
- Every claim you report cites a file:line or a command with its output. "No problems found"
  is not evidence.
- Do not verify your own work in your own context — dispatch a fresh reader that has not seen
  your reasoning, give it the artifact and the criteria and nothing else.
- Before trusting any checker, feed it one input it must reject and one it must accept.
- For a bulk pass: do a first tranche, audit a sample against a written standard, then decide
  whether to spend the rest.

REPORT
Lead with anything unproven, skipped, degraded, or worse than when you started. Then what was
done, with evidence. Then what you decided that I might disagree with. If you were in ADVISORY
mode, say so plainly — the gates were self-imposed and nothing enforced them.
```

---

## Choosing the budget

A budget declaration is only useful if it is smaller than what you are willing to spend. Set it to
what the task is worth, not to what it might need — the run reports against it either way, and a
run that stops at 80% with a resume file costs less than one that runs to exhaustion and leaves
nothing. Do not treat the number as a control: no agent can read its own token meter, and two of
three fresh-agent runs went over without noticing (`EFFICIENCY.md` §3).

## Why the git pre-rulings are in the prompt and not left to the agent

**This is the pre-rulings principle applied to this repository's own documentation, and it was a
fresh agent that caught it.** `METHOD.md` assumed every run ends in a commit — it told the agent to
create a revert tag before its first commit and said nothing about a run that never commits. An
agent given a task with no commit instruction has to improvise a git policy mid-run, which is
exactly the mid-run stall the pre-rulings exist to prevent. The fresh agent improvised correctly
*and* reported that the docs should have forced the ruling up front. It was right.

**The case that needs the explicit ruling is the last one.** A worked example, from a real
close-out: a registry row was added during a turn that never committed. Nothing was committed, so
there is nothing to remove — no removal commit exists to make. An agent without a ruling looks at
"undo your work" and finds no action it can take, and the honest answer ("there is nothing to
revert") is indistinguishable in a report from a skipped step. Rule it in advance and the agent
records the uncommitted state instead of inventing a commit to satisfy the shape of the method.

## If the task is small

Keep TASK, DONE MEANS and the two evidence rules. Drop the phases and the caps. The method scales
down; the citation requirement does not — a one-line change reported without evidence is exactly
as unverifiable as a thousand-line one.
