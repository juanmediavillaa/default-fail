# PROVENANCE.md — where this came from, and how to keep it in sync

## Origin

This repository was extracted from the `.blueprint/` directory of a **private research
repository** in which the system had been running for roughly four months of unattended,
parallel, multi-agent work.

| | |
|---|---|
| extracted on | 2026-08-13 |
| source commit | `6fa13457b94d4db4a70c3407ef82ee312dd7e324` |
| source path | `.blueprint/` (the toolkit lived inside the repo it managed) |
| source state | that commit, plus two uncommitted files in the working tree — see below |

The source repository is private and is not going to be published. That is a real limit on what
you can verify here: **you can read every mechanism and run every proof, but you cannot audit the
history that motivated them.** The measurements quoted in `FINDINGS.md` and `DIVERGENCE.md` are
reported, not reproducible from this repo. Everything in `proofs/` is reproducible, which is the
part that matters for deciding whether the code works.

At extraction time the source working tree carried two uncommitted files (`BUILD_LOG.md`,
`LIMITS.md` — the tail of the session that proved the Stop hook fires live). Their content is
folded into `FINDINGS.md` §3 and `LIMITS.md` here, so this export is derived from
`6fa1345` **plus** that working-tree state, not from the commit alone.

## What changed in the export

This is not a copy. The differences are deliberate and each is logged in `DECISIONS.md`:

| | source | here |
|---|---|---|
| the method | `ORCHESTRATOR_PLAYBOOK.md` (950 lines), entangled with one project's domain, people and lane names | `START-HERE.md` + `METHOD.md` + `EFFICIENCY.md`, generalised; project policy left behind |
| position in the tree | `.blueprint/` inside the managed repo | the repository root |
| config | `blueprint.config.yml`, carrying the source project's real values | `example.config.yml`, describing a fictional project |
| install ledger | beside `install.sh` | in the **target** repo's `.git/` — the old location cross-contaminated between target repos |
| build report | the source project's build log | replaced with this extraction's report; the durable findings moved to `FINDINGS.md` |
| proofs | verbatim transcripts in a document | `proofs/run-all.sh`, runnable by a stranger in one command |
| `KG_PATH_ROOTS` | documented, substituted by the installer, **not present in the template** | wired up; the key now does what it says, and proof `P22` fails if it — or any other documented substitution — loses its placeholder again |

The orchestrator layer (v3) was extracted from the same commit, from
`ORCHESTRATOR_PLAYBOOK.md`, `CONCURRENCY_PROTOCOL.md` and the knowledge-graph
run's `DECISIONS.md` / `RUN_REPORT.md`. Roughly a third of the source playbook was one project's
domain policy — a specific thesis, its data, its people, its lane names — and **that third was
deliberately not carried across**. If a rule could not be stated without them it was project
policy, not method.

Three bugs were fixed during extraction that were present in the source: the unwired
`KG_PATH_ROOTS`, the empty-value-widens-the-regex bug, and the missing refusal for declared hook
managers. The last two were found by adopting into a real OSS project. All three are recorded in
`FINDINGS.md` and covered by proofs.

## Re-exporting when the source changes

There is no automated sync, and **these two copies will drift.** They are already not identical —
see the table above — so a mechanical diff will always be noisy. The realistic procedure:

```sh
# 1. what changed upstream since the last export
git -C <source-repo> log --oneline 6fa1345..HEAD -- .blueprint/

# 2. what changed here since then
git log --oneline -- templates/ install.sh

# 3. diff a specific file, ignoring the known structural differences
diff <source-repo>/.blueprint/templates/pre-commit.tmpl templates/pre-commit.tmpl
```

Then update the source commit in the table above and add a `DECISIONS.md` entry naming what was
carried across and what was deliberately not.

**Direction matters.** This repository is now *ahead* of the source in a growing number of
places. Re-exporting naively would revert them. Port fixes **upstream first**, then re-export —
or diff before overwriting anything under `templates/`.

**Ahead-of-source divergences as of v4.** Anything under `templates/` that a sync would overwrite:

| file | what is ahead here | reverting it costs you |
|---|---|---|
| `templates/kg/scan.py.tmpl` | `REGISTRY_PATH` and `KG_DIR` are **templatized**; the source hardcodes its own values | the scanner writes to, and reads from, the extraction repo's paths in your repo |
| `templates/kg/merge.py.tmpl` | nested `KG_DIR` resolves correctly (one `.parent` per component); missing `nodes.jsonl`/`edges.jsonl` are treated as empty | `KG_DIR: tools/kg` resolves to `tools/tools/kg`; and `merge.py` raises `FileNotFoundError` on a fresh install (`P33`) |
| `templates/criteria/check.sh.tmpl` | CRLF-tolerant parsing (`P26`), BusyBox-awk-safe string concatenation, `IFS`-safe file-list splitting (`P27`), and the `brief` subcommand (`P28`) | four separate fail-opens return, each of which makes the checker report success having parsed nothing |
| `templates/pre-commit.tmpl` | the `LANE_RULE` guard (`--no-lanes`, `P30`) | `--no-lanes` renders a hook that ignores the flag |
| `templates/doctor.sh.tmpl` | drive-letter absoluteness (`P23`); probe selects its refusal by lane mode (`P30`) | Git Bash installs report FAIL when healthy; `--no-lanes` installs report the gate dead |
| `templates/rules.md.tmpl` | **new here, no source counterpart** | every refusal message points at a file that does not exist (`P34`) |
| `install.sh` | `escre()`/`esc()` composition (`P32`), `package.json` hook-manager detection (`P31`), the dry-run banner (`P29`), quoted stop-gate probe (`D23`) | two hook rules go dead again, silently |

Before syncing **anything** from the source, run the proof suite on both platforms, sync, then run
it again. A revert of any row above shows up as a specific proof going red, which is the whole
reason those proofs exist.

If nobody does this, the honest outcome is that this repository becomes a snapshot of
2026-08-13 that happens to still work, rather than a mirror. That is a normal fate for an
extraction and is better than a sync process nobody runs. What is not acceptable is claiming they
are in sync when no one has checked.
