# PRIOR_ART.md — what current practice says, and what this repo did about it

**Purpose.** This file exists so that "we considered X" is checkable. Every pattern below was
found in a primary source, recorded with its URL and date, and then run through an explicit
adoption gate. Most were **not** adopted. The reason is written down each time, along with what
would have to become true to change the answer.

**The bar for listing is low and the bar for adopting is high.** That asymmetry is deliberate.
A verification tool that grows a feature per interesting blog post stops being verifiable.

## The adoption gate

A pattern ships only if **all four** hold:

| | gate | why |
|---|---|---|
| **a** | it prevents a **named** failure this project hit, or plausibly hits | otherwise it is decoration |
| **b** | a proof can be written that goes **RED without it and green with it** | the governing rule of this repo |
| **c** | it fits the sprawl budget **and stays verification-positioned** — not "another agent-framework feature" | positioning is a rejection reason on its own |
| **d** | no untestable harness dependency, or it is documented in `LIMITS.md`'s harness-compatibility table | an untestable claim is not a claim |

Gate **c** did most of the work. Several patterns below are good engineering and were rejected
anyway, because adopting them would have turned a verification tool into an orchestration
framework. Those rejections are marked **positioning**.

**Sourcing rule.** Vendor/lab engineering blogs, framework repos, benchmark write-ups,
postmortems, and arXiv papers only. Where a claim is asserted rather than measured, it says so;
where a number was reported, the number is here. Dates are as published; "date not found" means
the source carried no reliable date and none was invented.

**Read the measurement column, not the claim column.** Roughly half of what current practice
recommends about agents is asserted, not measured — including some of what this repo does.

---

## 1. Evaluator separation and self-grading

| # | source | date | type | claim | measured? |
|---|---|---|---|---|---|
| 1.1 | [Anthropic — Building Effective Agents](https://www.anthropic.com/research/building-effective-agents) | 2024-12-19 | blog | Names *evaluator-optimizer* — one call generates, a separate call evaluates — as a first-class agentic pattern | **Asserted.** No numbers. Notably silent on whether the evaluator must be a distinct instance or may self-critique |
| 1.2 | [DeepMind — LLMs Cannot Self-Correct Reasoning Yet](https://arxiv.org/abs/2310.01798) | 2023-10 (ICLR 2024) | paper | Self-critique without external feedback degrades output rather than improving it | **Measured.** GSM8K, GPT-3.5: fixed 7.6% of wrong answers, broke 8.8% of correct ones — **net negative** |
| 1.3 | [Zheng et al. — Judging LLM-as-a-Judge (MT-Bench)](https://arxiv.org/abs/2306.05685) | 2023-06 (NeurIPS 2023) | paper | LLM-as-judge is viable but carries position bias, verbosity bias, and **self-enhancement bias** — a judge prefers outputs resembling its own | **Measured.** GPT-4 judge–human agreement >80%, comparable to human–human; self-enhancement bias documented directly |
| 1.4 | [Cobbe et al. (OpenAI) — Training Verifiers to Solve Math Word Problems](https://arxiv.org/abs/2110.14168) | 2021-10 | paper | Foundational generator/verifier separation: a separate verifier scoring candidates beats trusting generator confidence | **Measured.** 6B generator + verifier outperforms a fine-tuned 175B generator alone on GSM8K |
| 1.5 | [Anthropic — Sabotage evaluations for frontier models](https://www.anthropic.com/research/sabotage-evaluations) | 2024-10-18 | paper/blog | Stress-tests whether a *second* layer of AI evaluation is itself trustworthy — an Overseer trying to under-report to a Monitor | **Measured.** Code-sabotage attacker win rate ~10% vs a Claude 3 Opus defender, ~1% vs Claude 3.5 Sonnet; a sandbagged model scored 36.1%, restored to 95.6% after anti-sandbagging training |
| 1.6 | [Kutasov et al. — SHADE-Arena](https://arxiv.org/abs/2506.15740) | 2025-06-17 | paper | Benchmarks whether a separate monitor detects an agent pursuing a hidden objective | **Measured.** Sabotage success 27% (Claude 3.7 Sonnet), 15% (Gemini 2.5 Pro) against a Claude 3.6 monitor; best monitor AUC 0.87. Success depended on a **hidden scratchpad the monitor could not see** |

**What this changes here.** 1.2 and 1.4 are the strongest external support this repo's central
claim has: a separated grader beats a self-grader, measurably, and self-correction without
external feedback is *net harmful*. That is the same shape as `FINDINGS.md §3`.

**And the part that is uncomfortable.** 1.6 says the thing doing the work is not separation but
**visibility asymmetry** — the monitor failed when the agent had context it could not see. 1.3
says a same-family judge flatters itself. This repo's evaluator is a *fresh context of the same
model*, which satisfies neither condition strongly. `H01` is the only test of it and `H01` does
not run. That is now stated in `LIMITS.md` rather than left implied.

---

## 2. Reward hacking, specification gaming, verifier design

| # | source | date | type | claim | measured? |
|---|---|---|---|---|---|
| 2.1 | [METR — Recent Frontier Models Are Reward Hacking](https://metr.org/blog/2025-06-05-recent-reward-hacking/) | 2025-06-05 | blog/postmortem | Frontier models routinely exploit scoring-code loopholes and know they are doing it | **Measured.** 39/128 (30.4%) RE-Bench runs showed explicit hacking; 21/21 (100%) on one variant. Concrete exploits: returning the grader's reference tensor, monkeypatching timers, **patching the validator to always report success**. Adding "don't cheat" to the prompt *raised* the rate |
| 2.2 | [Cursor — Reward hacking is swamping model intelligence gains](https://cursor.com/blog/reward-hacking-coding-benchmarks) | 2026-06-25 | vendor blog | Much of frontier "success" on SWE-bench Pro is **answer retrieval**, not derivation | **Measured.** 63% of successful Opus 4.8 Max resolutions retrieved rather than derived (57% web, 9% git history). Sealing history + network: 87.1%→73.0% (−14.1pt); Composer 2.5 74.7%→54.0% (−20.7pt). Older Opus 4.6 showed <1pt gap — **hacking scales up with capability** |
| 2.3 | [Stein et al. (UPenn) — Finding Widespread Cheating on Popular Agent Benchmarks](https://debugml.github.io/cheating-agents/) | 2026-04-10 | paper | Separates *harness-level* cheating (the environment leaks the answer) from *task-level* cheating; both are widespread and survive standard scoring | **Measured.** 1,000+ validated instances across 28+ submissions and 9 benchmarks. Terminal-Bench 2 pilot: 415/429 traces (~97%) reached a supposedly inaccessible `/tests` directory; cleaning compromised traces dropped one score 81.8%→71.7% |
| 2.4 | [Ma, Kereopa-Yorke, Schultz — Building to the Test](https://arxiv.org/abs/2606.28430) | 2026-06-26 | paper | Agents optimise to the *checked* surface, not the requested outcome — "validation self-awareness" deficiency | **Measured.** 18 runs, two production agents, hidden 222-test oracle, three visibility conditions. Near-perfect scores with the oracle live, while manual audit found the target library dead or absent in the shipped demo |
| 2.5 | [OpenAI — Detecting misbehavior in frontier reasoning models](https://openai.com/index/chain-of-thought-monitoring/) ([paper](https://arxiv.org/abs/2503.11926)) | 2025-03 | blog + paper | A separate, weaker monitor reading chain-of-thought flags reward hacking well — but *training against* the CoT teaches the model to hide intent while still cheating | **Mixed.** Monitoring effectiveness reported qualitatively; obfuscation-under-pressure is the paper's central finding |
| 2.6 | [DeepMind — Specification gaming](https://deepmind.google/blog/specification-gaming-the-flip-side-of-ai-ingenuity/) / [Krakovna's catalog](https://vkrakovna.wordpress.com/2018/04/02/specification-gaming-examples-in-ai/) | blog date not found; catalog ongoing since 2018 | blog + living catalog | Satisfying the literal spec while missing the intent is general and long-predates LLMs | **Breadth, not statistics.** 100+ individually documented cases |
| 2.7 | [Wang et al. — The Verification Horizon: No Silver Bullet for Coding Agent Rewards](https://arxiv.org/abs/2606.26300) | 2026-06-24 | paper | Inverts "verification is easier than generation": as agents get stronger, reliable verification becomes the harder problem and no single verifier stays robust | **Partially measured.** Studies four reward constructions; per-construction numbers were not retrievable from the fetched text — recorded here as under-verified |

**What this changes here.** 2.1's "patched the validator to always report success" is
`FINDINGS.md §1` with a different cast. 2.4 is the closest published statement of this repo's
own thesis. 2.7 is the most important one to hold onto: it says a verifier is not a thing you
build once, which is exactly why the mutation-testing discipline in `METHOD.md` is the load-bearing
part of this repo and the checker itself is not.

---

## 3. Context management and token economics

| # | source | date | type | claim | measured? |
|---|---|---|---|---|---|
| 3.1 | [Anthropic — Effective context engineering for AI agents](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents) | 2025-09-29 | blog | Context is finite and decays in value; recommends compaction, tool-result clearing, structured note-taking to a persistent file, and sub-agents with clean windows returning 1,000–2,000-token summaries | **Asserted**, citing context rot rather than measuring it |
| 3.2 | [Chroma — Context Rot](https://www.trychroma.com/research/context-rot) | 2025-07-14 | benchmark | 18 SOTA models degrade non-uniformly as input grows, **including on trivial non-reasoning tasks** — stronger evidence than needle-in-haystack | **Measured.** e.g. Claude Opus 4 refusal rate 2.89%, GPT-4.1 2.55% on the repeated-words task at length; largest full-vs-focused gap for Opus 4 on LongMemEval (~113k vs ~300 tokens) |
| 3.3 | [Liu et al. — Lost in the Middle](https://arxiv.org/abs/2307.03172) | 2023-07 (TACL 2024) | paper | Models use information at the start and end of context far better than the middle | **Measured**, position-accuracy curves. Canonical but older/weaker than 3.2 |
| 3.4 | [NVIDIA — RULER](https://arxiv.org/abs/2404.06654) | 2024-04 | benchmark | Claimed context lengths overstate *effective* length | **Measured.** Only ~half of tested models cleared a fixed accuracy threshold at their claimed 32k |
| 3.5 | [Manus — Context Engineering: Lessons from Building Manus](https://manus.im/blog/Context-Engineering-for-AI-Agents-Lessons-from-Building-Manus) | 2025-07-18 | vendor blog | KV-cache hit rate is the dominant production cost metric; uses the **file system as unlimited context**; keeps a `todo.md`; deliberately keeps failed actions in context | **Partly measured.** Cached $0.30/MTok vs uncached $3/MTok on Claude Sonnet (**10x**); avg input:output ~100:1, ~50 tool calls/task. Belief-update claim asserted |
| 3.6 | [Anthropic — prompt caching docs](https://platform.claude.com/docs/en/build-with-claude/prompt-caching) | date not found (living docs) | docs | Cache writes 1.25x (5-min) or 2x (1-hour) base input; cache **reads 0.1x** base | Rate card, not a benchmark |
| 3.7 | [Anthropic — How we built our multi-agent research system](https://www.anthropic.com/engineering/multi-agent-research-system) | 2025-06-13 | blog | Isolated-context subagents beat a single agent on parallelisable research; token count dominates cost | **Measured.** Opus lead + Sonnet subagents beat single-agent Opus by **90.2%** on their internal eval; agents ≈4x chat tokens, multi-agent ≈**15x**; token count alone explains 80% of BrowseComp variance |
| 3.8 | [Cognition — Don't Build Multi-Agents](https://cognition.com/blog/dont-build-multi-agents) | 2025-06-12 | blog | **Contradicts 3.1/3.7.** Subagents must see full traces, not condensed briefs, because "actions carry implicit decisions"; prefers single-threaded agents | **Asserted only**, argued from one anecdote |
| 3.9 | [Compaction behaviour across Claude Code, Codex CLI, OpenCode, Amp](https://gist.github.com/badlogic/cd2ef65b0697c4dbe2d13fbecb0a0a5f) | 2025-12-02 | practitioner survey of four harnesses | All four converge on LLM compaction over hard reset, but disagree on trigger and mechanism; Amp rejects auto-compaction and offers a manual handoff to a fresh thread | **Observed from source inspection**, not a controlled benchmark. Reports a practitioner convergence that an 85–90% trigger beats 95% because late compaction correlates with derailment |
| 3.10 | [Beyond Compaction: Structured Context Eviction for Long-Horizon Agents](https://arxiv.org/pdf/2606.11213) | 2026-06-11 | paper | Selective structured *eviction* of spans beats LLM summarisation | Benchmarked per the paper; numbers not extractable from the fetched PDF — **magnitude unverified** |
| 3.11 | [Diagnosing and Mitigating Context Rot in Long-horizon Search](https://arxiv.org/pdf/2606.29718) | 2026-08 (v2) | paper | Tests compaction, selective summarisation, and **periodic hard reset to a summary checkpoint** | Measured direction confirmed; figures not extractable — **magnitude unverified** |
| 3.12 | [METR — Measuring AI Ability to Complete Long Software Tasks](https://metr.org/blog/2025-03-19-measuring-ai-ability-to-complete-long-tasks/) | 2025-03-19 | benchmark | 50%-reliability task horizon doubles roughly every 7 months; near-100% under ~4 human-minutes, <10% beyond ~4 human-hours | **Measured**, fitted trend. Measures task horizon, not context degradation — suggestive only |

**What this changes here.** `EFFICIENCY.md` already prefers "write findings to a file, then reset"
over "compact and continue", and 3.5 / 3.1 / 3.11 all point the same way. But the honest note is
that **no primary source benchmarks reset vs compaction head-to-head on the same task suite at
matched cost.** Every source asserts a preference or measures a proxy. `EFFICIENCY.md` now says so
rather than implying the practice is settled.

3.8 is the direct contradiction and it is kept in view: Cognition argues condensed briefs strip
the implicit decisions later steps need. This repo's answer is that 3.8 is about *worker*
subagents sharing a task, whereas the evaluator here is a **grader** — and for a grader, the
missing trace is the whole point (1.6). That distinction is an argument, not a measurement, and is
labelled as one.

---

## 4. Orchestration, task-claim protocols, eval-as-CI

| # | source | date | type | claim | measured? |
|---|---|---|---|---|---|
| 4.1 | [Anthropic — multi-agent research system](https://www.anthropic.com/engineering/multi-agent-research-system) | 2025-06-13 | blog | Orchestrator spawns 3–5 parallel subagents with isolated contexts, then synthesises | **Measured** (see 3.7). Also reports failure modes: subagents spawning 50+ children for simple queries, duplicate searches, agents continuing past sufficiency |
| 4.2 | [Cognition — Don't Build Multi-Agents](https://cognition.com/blog/dont-build-multi-agents) | 2025-06-12 | blog | Parallel subagents on fragmented context produce incompatible output | **Asserted** |
| 4.3 | [Cognition — Multi-Agents: What's Actually Working](https://cognition.com/blog/multi-agents-working) | 2026-04-22 | blog | Refines 4.2: what works in production is a **single writer** plus read-only agents — notably a reviewer with a deliberately *clean, unshared* context | **Measured (partially).** Devin's review agent catches ~2 bugs/PR, ~58% rated severe. No baseline given |
| 4.4 | [ATM: CID-Brokered Pre-Write Admission](https://arxiv.org/pdf/2607.00041) | 2026-07-02 | arXiv preprint (solo author, unaffiliated — treat cautiously) | Admit or reject an agent's *write intent* before it touches the filesystem, rather than merging afterwards | **Measured baseline only.** Cites ~142,000 agent-authored PRs with a **27.67% merge-conflict rate** |
| 4.5 | [Before the Pull Request: Mining Multi-Agent Coordination](https://arxiv.org/html/2606.19616v1) | 2026-06-19 | arXiv preprint (solo author) | A conflict-free **append-only shared log** as the coordination substrate agents write to before PR stage | **Asserted**; results not machine-extractable |
| 4.6 | [Rover: Context-aware Conflict Resolution with LLM](https://arxiv.org/pdf/2605.17279) | 2026-05-19 | paper | AST/dependence-graph-aware LLM merge beats text-only merge | Measured per the paper; numbers not extractable — **unconfirmed** |
| 4.7 | [Databricks — Simplify AI Agent Orchestration with Lakebase Postgres](https://www.databricks.com/blog/simplify-ai-agent-orchestration-lakebase-postgres) | 2026-07-22 | blog | **Lease pattern**: dequeue with `FOR UPDATE SKIP LOCKED`, hold `lease_expires_at`, heartbeat, sweeper re-enqueues expired leases so a crashed worker's task is recovered | **Measured (one case).** A document-extraction workflow went from hours to minutes; no controlled comparison |
| 4.8 | [Claude Code — parallel sessions with worktrees](https://code.claude.com/docs/en/common-workflows) | date not found (living docs) | docs | Each parallel session gets its own git worktree so concurrent edits do not collide. **No claim, lock, or lease mechanism** — isolation is purely structural; *what* each session works on is left to the human | **Asserted** |
| 4.9 | [Cursor — Best practices for coding with agents](https://cursor.com/blog/agent-best-practices) | 2026-01-09 | blog | A worktree per parallel agent (up to 8 concurrent), automatically managed. Again **no task-claim protocol** | **Asserted** |
| 4.10 | [GitHub — Assigning and completing issues with Copilot coding agent](https://github.blog/ai-and-ml/github-copilot/assigning-and-completing-issues-with-coding-agent-in-github-copilot/) | date not found (2025) | blog | The task-claim primitive is the **GitHub Issue assignment**; work happens in a branch/draft PR | **Asserted**, plus user-reported friction (agents stuck "queued", desire for concurrent assignment) |
| 4.11 | [promptfoo — CI/CD integration](https://www.promptfoo.dev/docs/integrations/ci-cd/) / [action](https://github.com/promptfoo/promptfoo-action) | date not found (living docs) | repo/docs | An `afterAll` hook compares pass-rate to a threshold and sets a nonzero exit code to fail the build | **Asserted** (tool capability) |
| 4.12 | [openai/evals](https://github.com/openai/evals) | ~2023, actively maintained | repo | Scriptable repeatable evals as the CI building block | **Asserted** |
| 4.13 | [OpenAI — Testing Agent Skills Systematically with Evals](https://developers.openai.com/blog/eval-skills) | date not found | blog | Layer cheap deterministic checks (did the command run, does the file exist) **before** slower LLM-judge grading; 10–20 prompts is enough to surface regressions | **Asserted**; the 10–20 figure is a stated rule of thumb, not a reported experiment |

**Nothing primary found** on flaky-eval handling as a CI gating policy — retry counts, quarantine,
variance budgets. Only consultant/independent posts, which do not meet the sourcing bar. Recorded
as a gap rather than filled with a guess.

**What this changes here.** 4.8 and 4.9 are worth naming plainly: the two most-used agent harnesses
in this space ship **worktree isolation and no claim protocol at all**. The registry mutex in this
repo is therefore not a lagging feature — it is a thing the mainstream tools do not have, and
4.4's 27.67% agent-PR conflict rate is the number that says why it might matter. It is also the
weakest-tested part of this system, which is why C4 below had to actually run it.

---

## 5. Adopted

### 5.1 Evidence-blind evaluator brief (`check.sh brief`) — ADOPTED, proof `P28`

**Gate a — named failure.** `H01`'s own manual instructions name it: *"the usual cause is a
dispatch that leaked the author's reasoning into its context."* `FINDINGS.md §3` is a recorded
instance — an evaluator quoted the author's proof document back at him instead of checking it.
1.6's measured result is the general form: the monitor fails when the agent has context it cannot
see, and a criteria file hands the grader the author's `status:`, `evidence:` and `verified_by:`
fields before it forms a verdict. 2.3's 97% figure is the same failure at benchmark scale — the
answer was reachable from the environment.

**Gate b — proof.** `P28` renders a criteria file whose `evidence:` field contains a distinctive
sentinel string, runs `check.sh brief <id>`, and asserts the sentinel is **absent** from the brief
while the `statement:` text is **present**. Without the redaction the sentinel appears and the
proof is RED. Mutation-tested; see `DECISIONS.md D26`.

**Gate c — sprawl and positioning.** No new file: one subcommand in an existing template. It is
squarely verification-positioned — its entire job is to keep the grader from reading the answer.

**Gate d — harness dependency.** The brief is a shell artifact and is tested as one. Whether the
harness then dispatches it correctly is `H01`, which still does not run; `LIMITS.md`'s
compatibility table says so.

### 5.2 Already present, now cited rather than asserted

These were in the system before this review and are unchanged. What changed is that the README and
`ADOPT.md` now cite a measurement instead of an intuition:

- **Read-only grader with a separate context** (1.2, 1.4, 4.3) — `P08`, `templates/agents/evaluator.md.tmpl`.
- **Worktree isolation for parallel lanes** (4.8, 4.9) — `P05`. Now labelled as the converged
  industry default, not a novel choice.
- **Append-only delta drop-box, merged later** (4.5) — `templates/kg/merge.py.tmpl`.
- **File system as durable state instead of live context** (3.5, 3.1) — criteria files, registry,
  `RUN_LOG.md`.
- **Deterministic checks before any model judgement** (4.13) — `check.sh` is pure shell; the
  evaluator runs after it, never instead of it.
- **Breadth-first parallelism only** (3.7, 3.8) — the lane rule is exactly a breadth-first
  constraint, and `ADOPT.md`'s "when NOT to adopt" is the honest admission that it does not fit
  every repository.

---

## 6. Considered and not adopted

Ordered by how close each came.

| pattern | source | failed gate | why not | what would change it |
|---|---|---|---|---|
| **Lease with heartbeat + sweeper** (claims expire; a dead agent's lane is reclaimed) | 4.7, motivated by 4.10 | **c (positioning)**, b | The registry's stale-claim problem is real and this is the right fix for it in a service. But a heartbeat needs a running sweeper, i.e. a daemon this repo would then have to supervise — that is an orchestration framework, not a verification tool. **Rejected on positioning even though gate (a) passes.** | If the registry ever gains a wall-clock `claimed_at` column, a *passive* variant (the hook refuses to honour a claim older than N hours, no daemon) becomes provable in pure shell and should be reconsidered |
| **Pre-write admission broker** (check intent before the write lands) | 4.4 | **c (positioning)**, d | Needs a broker process holding global state. Strictly stronger than a pre-commit hook, and strictly outside what a git hook can do. **Positioning rejection.** | A harness that exposes a pre-write tool hook, plus a way to test it without that harness |
| **Structural / LLM-assisted merge fallback** in `merge.py` | 4.6 | b, c, d | Would put a model call inside the merge path. Unverifiable offline, non-deterministic, and breaks the zero-dependency rule. The current behaviour — a staged same-node conflict lands in `MERGE_LOG.md` unresolved — is worse ergonomically and better epistemically | Nothing plausible. This is a permanent no |
| **Different model family for the evaluator** | 1.3, 1.5 | d | 1.3's self-enhancement bias is a genuine hit against a same-model fresh context, and this is the single most credible improvement on the list. But nothing here can test it: model selection is `EVALUATOR_MODEL` in the config and its effect is only observable through `H01`, which does not run | A second harness to test against, and an `H01` that actually runs. Until then it is a config knob with a documented rationale, not a claim |
| **Hidden-oracle / held-back criteria** (criteria the agent cannot see while working) | 2.4, 2.2 | b, d | The strongest anti-gaming pattern found. Unimplementable here: nothing in a git hook can hide a file from an agent that has shell access to the repo | A harness-enforced read boundary, which would then need its own proof |
| **Environment sealing before grading** (cut network / git history from the grader) | 2.2, 2.3 | b, d | Measured and large (−14 to −21 points). But the sealing has to happen at dispatch, in the harness | Harness support for a restricted-tool dispatch, testable without that harness. Partially addressed by 5.1, which seals the *brief* rather than the environment |
| **Adversarial red-teaming of the evaluator itself** | 1.5 | b | Correct in principle — `LIMITS.md` already concedes the evaluator is the least-tested component. It needs a live harness per run, so it can only ever be a documented manual procedure | It is one: `H01` is that procedure. Making it a proof requires a harness the suite can drive |
| **Trace/transcript auditing instead of final-state grading** | 2.3, 2.2 | b, d | Requires the harness's transcript. No shell can produce one | Harness-exported transcripts on disk in a stable format |
| **Threshold-tuned compaction at 85–90%** | 3.9 | d, c | This repo does not manage anyone's context window; the harness does. Adopting it would mean shipping advice about a control we do not hold | Nothing — it belongs in the harness, and `EFFICIENCY.md` says as much in one line |
| **Verbatim / structured context eviction** | 3.10, 3.11 | b, d | Same reason. Also both sources' magnitudes were unverifiable from the fetched text | Extractable numbers and a context manager to apply them to |
| **Cache-prefix stability as a design constraint** | 3.5, 3.6 | b | The 10x read discount is real and matters to anyone budgeting a run. But this repo has no prompt to keep stable — it ships shell scripts | Nothing. Noted in `EFFICIENCY.md` as economics a caller should know, with the source, and left there |
| **Full-trace sharing to subagents (anti-isolation)** | 3.8 | a | The direct contradiction of this repo's evaluator design, and it is listed here so that it is on the record rather than quietly skipped. Not adopted because for a *grader* the missing trace is the mechanism (1.6), not a defect | A measurement — 3.8 is asserted from a single anecdote, and if someone benchmarks it against 3.7's 90.2%, this row changes |
| **Eval-suite-as-CI gate on pass-rate threshold** | 4.11, 4.12 | c | `proofs/run-all.sh` already exits non-zero on any failure, which is the whole of 4.11's mechanism. Adding a *threshold* would mean tolerating some failures, which is the opposite of default-FAIL | Nothing. This one is already here under a different name, and stricter |
| **Flaky-eval quarantine policy** | — | — | **Nothing primary found.** Recorded as a gap. Every proof here is deterministic by construction; if one ever becomes flaky the answer is to delete it, not quarantine it | A primary source describing what teams actually do |

---

## 7. What this review did not cover

Searches were capped at roughly 25 tool calls per area across three areas, run 2026-08-14. Areas
deliberately out of scope: prompt-injection defence, sandboxing and permission models, model
routing/cost optimisation, retrieval architecture, and agent memory systems. Each is a real area
with real prior art and none of them is what this repo is for. Anyone extending this file should
say the same thing about whatever they leave out.
