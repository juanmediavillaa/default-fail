# MANIFEST.md — every component

**U** = universal (works in any repo) · **P** = project-specific (encodes source-repo facts) ·
**M** = mixed (universal mechanism, project values baked in → becomes template variables)

## Shipped in this blueprint

| component | class | depends on | breaks without it |
|---|---|---|---|
| `templates/pre-commit.tmpl` | **M** | git, POSIX sh, awk, `/proc` (partial) | every mechanical guarantee. This is the enforcement layer. |
| `templates/prepare-commit-msg.tmpl` | **U** | git | the portable half of the amend guard |
| `templates/setup-hooks.sh.tmpl` | **U** | git ≥2.31 | hooks exist but never run — the highest-probability silent failure |
| `templates/registry.md.tmpl` | **U** | parsed by pre-commit | lane collision detection; the hook finds no rows and stays quiet |
| `templates/kg/scan.py.tmpl` | **M** | python ≥3.9, stdlib only | orientation layer only; no enforcement impact |
| `templates/kg/merge.py.tmpl` | **M** | python ≥3.9 | concurrent graph deltas collide |
| `templates/agents/evaluator.md.tmpl` | **U** | a harness that loads subagent definitions | every judgement is self-graded again — the failure the whole v2 upgrade exists to remove |
| `templates/criteria/check.sh.tmpl` | **U** | POSIX sh, awk | criteria are prose; nothing exits non-zero on an unproven claim |
| `templates/criteria/stop-gate.sh.tmpl` | **U** | POSIX sh, git, a harness `Stop` hook | a lane that ends without committing passes every check untouched |
| `templates/criteria/README.md.tmpl` | **U** | — | the evidence rules stop being discoverable from inside the repo |
| `templates/settings.stop-hook.json.tmpl` | **M** | harness settings schema | the Stop hook is installed and never wired — and nothing says so at runtime |
| `templates/doctor.sh.tmpl` | **M** | git ≥2.31, POSIX sh | nothing distinguishes "the hook files are present" from "a commit actually triggers them" — the highest-probability silent failure loses its only detector |
| `templates/rules.md.tmpl` | **M** | — | every refusal message points at a document that does not exist. Added v4 after two agents in a real repo followed the pointer and found nothing (`P34`) |
| `templates/RUN_LOG.md` | **U** | — | ADVISORY mode has no artifact; criteria have nowhere to live before install |
| `templates/task-prompt.md` | **U** | — | the operator writes the run brief from scratch each time, and the budget/halt conventions go with it |
| `example.config.yml` | **P** by definition | — | install has no values to substitute. Every value in it describes a fictional project; `install.sh` refuses to run while `REPO_NAME` is still the example name |
| `install.sh` | **U** | POSIX sh, git, awk/sed/grep (+ python3 for ONE optional merge) | manual installation |
| `ADOPT.md` | **U** | — | an adopting agent invents a procedure, usually by copying the example lane names |
| `PRINCIPLES.md` | **U** | — | the rules survive but their reasons do not, and reasonless rules get deleted |

### Which pre-commit lines are which

| lines | check | class |
|---|---|---|
| 28–69 | amend guard (`/proc` argv parse) | **U** (Linux-only) |
| 71–86 | staged-set computation, initial-commit case | **U** |
| 92–105 | secret filename patterns | **U** — patterns are a config variable |
| 107–136 | **bulk-output exclusion + protected deletions** | **P** — every literal path is a variable |
| 138–151 | lane span | **U** |
| 153–201 | registry collision | **M** — mechanism universal, registry path is a variable |
| 203–222 | graph queue append | **M** — optional; requires the target dir be gitignored |

### Which install.sh stages are which

| stage | class | note |
|---|---|---|
| config read + `REPO_NAME` guard | **U** | refuses the example config in a repo of another name |
| **preflight refusals** | **U** | dirty tree, foreign `hooksPath`, foreign `pre-commit`, foreign `Stop` hook, name collisions |
| template render (sed, never `awk -v`) | **U** | `awk -v` processes escape sequences, silently stripping backslashes from every regex-valued config key; `sed` passes replacements through literally |
| hook wiring (absolute `hooksPath`) | **U** | |
| **gitignore un-ignore chain** | **U** | needed wherever the harness directory is ignored, which is most repos |
| **harness settings merge** | **M** | the only step that touches `python3`; degrades to a printed fragment **and a FAIL**, never a silent skip |
| verify block | **U** | 26 checks, including two negative tests of the checker itself |

## In the source repo, NOT shipped (and why)

| component | class | why not shipped |
|---|---|---|
| `ORCHESTRATOR_PLAYBOOK.md` (876 L) | **M** | ~⅔ universal orchestration doctrine, ~⅓ specific to one project, its domain and its people. Too entangled to template safely — see the section map below and port by hand. |
| `CONCURRENCY_PROTOCOL.md` (140 L) | **M** | mostly universal; opens with the amend incident. Worth porting by hand; `ARCHITECTURE.md` here carries its substance. |
| `AGENT_CONTEXT.md` (64 KB) | **P** | project vocabulary, banned phrases, frozen numbers. Nothing transfers. |
| `.kg/build_viewer.py`, `audit.py`, `semantic.py` | **M** | viewer is universal but large; audit scores against a project-specific ground truth; semantic pass needs a subagent harness. Left in the source repo. |
| a status-dashboard lane and its generator script | **P** | project health/status dashboards. |
| a lane-local dispatch script | **P** | project dispatch tooling. |
| auto-retry config | **M** | the *idea* (a resumed agent must re-read coordination files) is in `EXTERNAL_DEPS.md`; the config names project files. |

### Playbook section map, for hand-porting

Keep whole (**U**): role/stance (*"the head does not execute"*; *"one command is not a lane; two
commands means you are executing — dispatch it"*); the **standing-authorization** block —
reversibility rule (*"act, don't ask: everything git can undo"*), a hard floor of irreversible
actions (push, external communication, deleting frozen output, remote-state changes, budget), and
**no agent-initiated pauses** (*"waiting for approval is never the correct state for an agent to
be in"*); one-scoped-commit-per-batch; report-back structure (verdict first); explicit model-tier
selection per dispatch; verify-the-source-before-applying-a-correction.

Substitute variables (**M**): dispatch boilerplate (registry path, session-id export); the
pre-registration discipline (SPEC committed before outcomes — universal shape, project artifact
names); budget percentages.

Cut entirely (**P**): the project-in-one-page section; all frozen numbers; banned-phrase lists;
LaTeX/Overleaf build constraints; named-person tone guidance.

One meta-rule worth stealing verbatim: **volatile numbers are deliberately kept out of doctrine —
pointers don't drift, numbers do.**

## Outside the repo entirely

See `EXTERNAL_DEPS.md`. Ranked by blast radius: `core.hooksPath` (uncommitted, absolute) ·
`AGENT_SESSION_ID` · harness permission mode · git identity · `/proc` · auto-retry + tmux ·
the gitignored worktree root.
