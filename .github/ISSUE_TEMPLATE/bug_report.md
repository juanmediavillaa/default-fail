---
name: Bug report
about: Something in this repository does not do what it says
title: ''
labels: ''
assignees: ''
---

**Before anything else: which proof covers this?**

If a proof id (`P01`–`P38`) covers the behaviour, name it. If none does, say so — "no proof
covers this" is the most useful sentence in the report, because it means the suite has a hole and
that is a finding in its own right.

- Proof id, or "none":

**Platform.** These behave differently and the difference is usually the bug.

- OS / shell (e.g. WSL2 Ubuntu 22.04 / Git Bash MSYS / macOS 14 zsh):
- `git --version`:
- `awk` implementation (`awk --version | head -1` — gawk, mawk and busybox differ):

**Harness.** Claude Code is the only harness this has been run in. If you are on another one, say
which — several properties depend on subagent dispatch, Stop-hook support, or a settings format,
and `LIMITS.md` has the compatibility table.

- Harness and version, or "no harness / plain shell":

**What you ran, exactly.** Paste the command, not a description of it.

```
```

**What it printed.** Verbatim, including the lines that look irrelevant.

```
```

**What you expected instead, and why.** If the repository documents the expectation somewhere,
link it — a mismatch between the docs and the behaviour is a defect regardless of which one is
wrong.

**Suite state.** Does `sh proofs/run-all.sh` pass on your machine?

```
```

`SKIPPED-harness` results for `H01`, `H02` and `H03` are expected and are not failures.
