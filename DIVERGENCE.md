# DIVERGENCE.md — where live practice drifted from documented practice

Measured in the private repository this system was extracted from, over roughly 400 commits of
real unattended agent work. Kept because the *drifts* are the generalisable part: they are the
places a written protocol and a running one come apart, and they will come apart the same way in
your repo. Counts and hashes are as measured.

**On the citations below.** The commit hashes are real and were verified to resolve in the source
repository at export time (`git cat-file -e <sha>^{commit}` for each). They are restored here
because a claim with a citation you cannot follow is still better than a claim with none — but be
clear about what they are worth: **the source repository is private, so no reader outside it can
check them.** Treat them as provenance, not as evidence you can audit. Commit *subjects* and lane
names are still withheld; the hashes are opaque and the subjects are not.

Everything here was measured from git history, not assumed. Both versions are recorded; neither is
silently encoded into the templates.

## 1. Closing a lane is its own commit — the docs never say so

**Docs:** `ACTIVE_AGENTS.md` protocol item 3 says only *"On finish — remove your row."*
**Practice:** it is consistently a separate, dedicated commit.
**Evidence:** 30 commits across history match `close lane|remove row`; e.g. `6b3a117`
(2026-08-08), whose entire content is one deletion of one line from the registry.
**Why it must be separate:** the registry lives in one lane; bundling its removal with content in
another lane trips the one-lane-per-commit check. Practice is right, docs are incomplete.
**Blueprint encodes:** practice, stated explicitly in the registry template and `VERIFY.md`.

## 2. Registration is often NOT its own commit

**Docs:** *"Append your row before your first write to disk."*
**Practice:** 30 close commits versus **7** registration commits.
**Reading:** most lanes either registered inside their first content commit or registered without
a dedicated commit at all. The docs' *timing* requirement (before first write) is not observable
from history — only the *existence* of a row is.
**Blueprint encodes:** the documented rule, with this asymmetry flagged. A 4:1 close-to-register
ratio is worth knowing before you assume the registry is a complete record of who ran.

## 3. `--no-verify` has been used exactly once, and it is documented

**Evidence:** `b35119c` (2026-08-11), whose body states it was committed with `--no-verify` on explicit
one-time human authorisation, names both rules it violated (multi-lane, bulk output), and calls it
*"a deliberate exception, not a new precedent"*.
**Assessment:** this is the discipline working, not failing. A bypass that is announced in the
commit body is auditable.
**Blueprint encodes:** nothing mechanical — `--no-verify` cannot be blocked client-side. `VERIFY.md`
tells you to grep for it periodically.

## 4. Commit-subject convention is real but only recently consistent

**Practice:** recent history is uniformly `<session-id>: <what>`. Older history is mixed —
`page-pass item 1: …`, `<handoff-doc>: …`, `<state-doc> <date>: …`.
**Not enforced anywhere.** No hook checks it.
**Blueprint encodes:** the convention as a recommendation only.

## 5. A printed FAIL was not a failing exit code — for as long as the gate existed

**Docs:** the source repo's schema and run report state Q2 precision and Q4 sanity as *gates*,
with thresholds, and record one of them as **FAILED**.
**Practice:** the tool that computes them returns **0** regardless. Measured:

```
$ python3 .kg/audit.py > /tmp/audit_out.txt 2>&1; echo "AUDIT EXIT=$?"
AUDIT EXIT=0
$ grep "precision 0" /tmp/audit_out.txt
precision 0.893 (gate 0.90) FAIL
```

**Reading:** the gate was enforced by a human reading the word `FAIL`, and by nothing else. That
is not a criticism of the measurement — it is correct, adjudicated, and the graph is honestly
stamped `degraded`. It is the observation that **the only machine-checkable channel reported
success**, which is precisely the failure mode that survives an unattended run.
**Blueprint encodes:** v2's criteria contracts, whose whole point is that the verdict has a
non-zero exit code. The source repo's `audit.py` was **not** changed in the v2 lane — the finding
is recorded as a criterion with its measured evidence rather than quietly patched, because the
decision to change a gate's exit code is the operator's.

## 6. The v1 blueprint claimed the graph tooling was "not shipped"; v2 ships more of it

**v1 docs:** `MANIFEST.md` listed `audit.py` and the semantic pass as source-repo-only, because
they score against a project-specific ground truth and need a subagent harness.
**v2 practice:** the *subagent harness* part is now shipped — as the evaluator. The
project-specific ground truth is still not, and cannot be.
**Blueprint encodes:** the split explicitly. The **judgement mechanism** transfers; the
**ground truth** does not, and pretending otherwise would ship a scorer that measures nothing.

## 7. The graph refresh ordering was wrong when first documented

Recorded because it is the clearest example of doctrine drifting from what works: the end-of-lane
contract initially said refresh *before* removing the registry row, which guarantees a permanently
failing `--verify`. Caught by running the contract on itself, corrected to refresh **last**, and
proven over two consecutive lifecycles. The blueprint ships the corrected order only.
