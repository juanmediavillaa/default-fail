> **v2 addendum — two harness capabilities became load-bearing.**
>
> - **Subagent definitions.** The evaluator is a file at `<AGENTS_DIR>/<EVALUATOR_NAME>.md` that
>   only the harness can dispatch. Two consequences that bite: the harness reads its agent
>   registry **at startup**, so a definition installed mid-session cannot be used until restart
>   (verified — it returns `Agent type '<name>' not found`); and the harness must honour the
>   `tools:` allowlist, or "read-only" is a comment rather than a constraint.
> - **A `Stop` hook.** Configured in the harness settings file, not in git. Like `core.hooksPath`,
>   **this is outside the repository's own guarantees**: a clone gets the hook script and the
>   settings file, but a harness that does not read that settings path runs no Stop hook and says
>   nothing. Same silent-failure shape as the hooks wiring, one layer up.
>
> Neither is git. Neither survives a `git clone` into a different harness.

# EXTERNAL_DEPS.md — everything that lives outside the repo

**These are the components most likely to be missing on a new machine, precisely because nothing
in the repo references them.** A clone gives you the files and none of this. Each entry has a
detection command and the symptom you would actually google.

Versions are what was measured on the source machine (WSL2 Ubuntu on Windows, 2026-08-12). They
are observations, not requirements, unless a minimum is stated.

---

## 1. Blockers — the system does not work without these

### `core.hooksPath` (git local config, never committed)

```sh
git config core.hooksPath        # want an ABSOLUTE path ending in /.githooks
```

The hooks are tracked; the *wiring* is not. **A fresh clone runs zero hooks and tells you
nothing.** Fix: `sh ./setup-hooks.sh`.
*Symptom:* "my git hook is not running" / commits that should be blocked sail through.

### `AGENT_SESSION_ID` (environment variable, per session)

```sh
echo "${AGENT_SESSION_ID:-UNSET}"
```

Unset → the registry collision check **degrades from blocking to warning**. Nothing else changes,
so the degradation is easy to miss.
*Symptom:* "WARNING (pre-commit): … AGENT_SESSION_ID is unset".

### Git identity

```sh
git config user.name; git config user.email
```

On the source machine these are **repo-local**, so a clone inherits neither, and the global config
sets no identity at all.
*Symptom:* `*** Please tell me who you are.` on first commit.

### Agent-harness permission configuration

```sh
ls -l ~/.claude/settings.json && grep -o '"defaultMode":[^,]*' ~/.claude/settings.json
```

The source machine runs `"defaultMode": "bypassPermissions"` with
`"skipDangerousModePermissionPrompt": true` and `"askUserQuestionTimeout": "never"`. **That trio
is what makes unattended multi-agent runs possible** — without it every agent stalls on a prompt
and an overnight run does nothing.

It also carries a `deny` list (`git push:*`, `git reset --hard`, `git clean`, reads of `~/.ssh/**`,
`~/.aws/**`, `**/.env`, `**/*.pem`). **Note the gap this system was built around: the deny-list
does not match `--amend`.** That is why the amend guard is a git hook and not a permission rule.
*Symptom if missing:* "claude code keeps asking for permission" / agent appears hung.

> ⚠ **Do not copy the source machine's `settings.json` verbatim.** Its `allow` list contains
> `Bash(sudo:*)`, `Bash(rm:*)` and `Write(./**)`. Those are choices someone made for one machine
> with a specific risk appetite; adopt them deliberately or not at all.

## 2. Degradations — the system works, but weaker

### `/proc` (Linux/WSL only)

```sh
[ -r /proc/$$/cmdline ] && echo present || echo ABSENT
```

Absent (macOS, some containers) → the primary amend guard silently stops working and only the
weaker `prepare-commit-msg` backstop remains, which **cannot catch `git commit --amend -m "…"`**.
*Symptom:* none. It fails silently. This is documented, not fixed.

### Auto-retry wrapper (optional, and more transferable than it looks)

```sh
npm ls -g 2>/dev/null | grep -i auto-retry ; ls ~/.claude-auto-retry.json
```

Source machine: `claude-auto-retry@0.6.0`, installed as a **bash function override in
`~/.bashrc`** (not on `PATH`, therefore invisible to any non-interactive shell), driving **tmux**.
It resumes a session after a usage-limit stop.

The genuinely portable idea is its config, not its code: the retry message instructs the resumed
agent to **re-read its coordination files and re-run `git status` before touching anything**,
because a resumed agent's context is stale. That pattern transfers to any harness.
*Symptom if tmux is missing:* "claude code stops after usage limit does not resume".

### `git` ≥ 2.31

```sh
git --version        # source machine: 2.34.1
```

`setup-hooks.sh` uses `git rev-parse --path-format=absolute --git-common-dir` for its worktree
fallback; that flag landed in 2.31.

## 3. Present on the source machine, referenced, and not required by the pipeline

| tool | source version | used by | absent ⇒ |
|---|---|---|---|
| `python3` | 3.10.12 (system); 3.12.13 in a venv outside the repo | graph layer | graph unavailable; hooks unaffected |
| `node` | v20.20.2 | auto-retry only | no auto-retry |
| `gh` | 2.97.0 | ad-hoc | nothing in this pipeline |
| `tmux` | 3.2a | auto-retry | no unattended resume |
| `jq` | **not installed** | a statusline script's optional branch | that branch has never been exercised |
| `rclone` | **not installed** | project data-offload scripts | offload cannot run — unrelated to the pipeline |
| TeX | TinyTeX, outside the repo, PATH-injected from `~/.bashrc` | project builds | "pdflatex: command not found" |

The last two rows matter for a different reason: **the source machine cannot run parts of its own
project**, and nothing in the repo says so. If you are reconstructing a working system, verify the
tools your *project* needs separately from the tools this *pipeline* needs.

## 4. The environment quirks the design rests on

These are stated as constraints, not solved. See `LIMITS.md`.

- **drvfs / `/mnt/c`** — `mount` shows `9p … aname=drvfs … msize=65536`. No `metadata` mount
  option, so **exec bits do not persist** and `core.filemode=false` hides that from git. Git
  silently ignores a non-executable hook. `setup-hooks.sh` repairs the bit on every run for
  exactly this reason.
- **Case-insensitive filesystem** — verified: an all-caps spelling of the repo directory name resolves. Two files differing only
  in case cannot coexist; a Linux-authored tree clobbers on checkout.
- **`core.symlinks=false`** — the source repo reaches its data through a **Windows reparse point**
  verified via `cmd.exe` from WSL. Wholly non-portable: a plain symlink on Linux, a hard error on
  macOS.
- **Agent state keyed by path-mangled cwd** — the harness stores per-project memory under a
  directory name derived from the absolute repo path. **Moving the repo one directory up silently
  orphans it.** Nothing warns you.

## 5. The one that surprised me

**The worktree root is inside a gitignored directory.** Parallel lanes live in
`.claude/worktrees/<name>/`, and `.claude/` is ignored wholesale. Consequences:

- `git status` stays clean no matter how many lanes are live — which is convenient and is also why
  it is easy to forget they exist;
- **a clone reconstructs zero lanes**, and nothing in the tree hints that lanes existed;
- `git worktree list` is the only way to find them.

If you adopt worktree-per-session, decide deliberately where worktrees live. Inside an ignored
directory is a real choice with real trade-offs, not an accident to copy blindly.

---

## Detection script

```sh
echo "hooksPath : $(git config core.hooksPath || echo UNSET)"
echo "session   : ${AGENT_SESSION_ID:-UNSET}"
echo "identity  : $(git config user.email || echo UNSET)"
echo "proc      : $([ -r /proc/$$/cmdline ] && echo present || echo ABSENT)"
echo "git       : $(git --version)"
echo "python3   : $(python3 -V 2>&1)"
echo "worktrees :"; git worktree list
```
