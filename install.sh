#!/bin/sh
# install.sh — bootstrap the agentic-development pipeline into a git repository.
#
#   bash /path/to/default-fail/install.sh --config myrepo.config.yml [OPTIONS]
#
#   Run it from inside the TARGET repository. The installer locates its own templates
#   relative to itself, and the target repo from `git rev-parse --show-toplevel`, so it
#   works whether this toolkit is vendored into the repo or cloned somewhere else.
#
#   --dry-run        show what would be written, write nothing
#   --preflight      run only the refusal checks and stop (safe on any repo)
#   --force          overwrite files this installer did not write. DANGEROUS AND BROAD:
#                    it rewrites EVERY destination from the shipped template, including
#                    ones your repo has since customised. In the repo this was extracted
#                    from, a bare --force reverted the live registry to an empty table and
#                    replaced a 1086-line scanner with the 300-line generic one. Pair it
#                    with --only, always.
#   --only PATH      restrict rendering to this destination (repeatable). This is the
#                    surgical form of --force: `--force --only setup-hooks.sh`.
#   --allow-dirty    proceed with a dirty working tree (refused by default)
#   --allow-declared-hooks
#                    proceed even though the repo declares a hook manager it has not
#                    installed (.pre-commit-config.yaml, .husky/, lefthook.yml). Only
#                    after you have reconciled the two hook systems by hand.
#   --no-kg          skip the knowledge-graph layer
#   --no-evaluator   skip the fresh-context evaluator subagent
#   --no-criteria    skip the criteria contracts AND the Stop hook (the hook runs the checker)
#   --no-stop-hook   install criteria contracts but not the Stop hook
#   --no-lanes       install everything EXCEPT the one-lane-per-commit span check. For a
#                    repo whose measured cross-lane rate is above ~20% (ADOPT.md §4.1) the
#                    lane rule does not fit and would just teach agents to use --no-verify.
#                    Secret refusal, the amend ban, bulk exclusion and the registry mutex
#                    all stay armed. Config equivalent: LANE_RULE_ENABLED: no
#
# Idempotent: re-running changes nothing unless a template changed. Refuses to overwrite an
# existing file without --force, and NEVER touches a file it did not create (it records what it
# wrote in the install ledger).
#
# Zero dependencies beyond POSIX sh + git + awk/sed/grep. Deliberately no PyYAML/yq: the config
# reader is a flat `key: value` grep. See LIMITS.md. (python3 is used for ONE optional step —
# merging into an existing .claude/settings.json — and its absence degrades to a printed
# fragment plus a loud FAIL, never a silent skip.)

set -eu

CFG=""; FORCE=0; DRY=0; WANT_KG=""; PREFLIGHT_ONLY=0; ALLOW_DIRTY=0; ONLY=""
ALLOW_DECL=0
WANT_EVAL=""; WANT_CRIT=""; WANT_STOP=""; WANT_LANES=""
while [ $# -gt 0 ]; do
  case "$1" in
    --config) CFG="${2:?--config needs a path}"; shift 2 ;;
    --only)   ONLY="$ONLY ${2:?--only needs a destination path}"; shift 2 ;;
    --force)  FORCE=1; shift ;;
    --dry-run) DRY=1; shift ;;
    --preflight) PREFLIGHT_ONLY=1; shift ;;
    --allow-dirty) ALLOW_DIRTY=1; shift ;;
    --allow-declared-hooks) ALLOW_DECL=1; shift ;;
    --no-kg)  WANT_KG=no; shift ;;
    --no-evaluator) WANT_EVAL=no; shift ;;
    --no-criteria)  WANT_CRIT=no; WANT_STOP=no; shift ;;
    --no-stop-hook) WANT_STOP=no; shift ;;
    --no-lanes) WANT_LANES=no; shift ;;
    -h|--help) sed -n '2,33p' "$0"; exit 0 ;;
    *) echo "install: unknown argument $1" >&2; exit 2 ;;
  esac
done

# CDPATH= and -- : an exported CDPATH makes a bare `cd relative/dir` search CDPATH
# and PRINT the destination, so BP would capture two lines and every "$BP/..." path
# below would carry an embedded newline. Every sibling script already does this.
BP=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
[ -n "$CFG" ] || CFG="$BP/example.config.yml"
[ -f "$CFG" ] || { echo "install: config not found: $CFG" >&2; exit 2; }

TOP=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "install: not inside a git repository. Run 'git init' first." >&2; exit 2; }

say()  { printf '  %s\n' "$*"; }
head_() { printf '\n== %s\n' "$*"; }

# ── config reader ───────────────────────────────────────────────────────────────
# Flat `key: value`. Strips surrounding double quotes and trailing comments only when the
# value is quoted (an unquoted '#' may be part of a regex).
cfg() {
  _v=$(grep -E "^[[:space:]]*$1[[:space:]]*:" "$CFG" 2>/dev/null | head -1 \
       | sed -e "s/^[[:space:]]*$1[[:space:]]*:[[:space:]]*//" -e 's/[[:space:]]*$//')
  case "$_v" in
    \"*\") _v=$(printf '%s' "$_v" | sed -e 's/^"//' -e 's/"$//') ;;
  esac
  printf '%s' "$_v"
}

REPO_NAME=$(cfg REPO_NAME);           [ -n "$REPO_NAME" ] || REPO_NAME=$(basename "$TOP")
REGISTRY_PATH=$(cfg REGISTRY_PATH)
RULES_DOC=$(cfg RULES_DOC)
PLAYBOOK_PATH=$(cfg PLAYBOOK_PATH)
BULK_LANE=$(cfg BULK_LANE)
BULK_ALLOW_MD=$(cfg BULK_ALLOW_MD)
BULK_ALLOW_LOGS=$(cfg BULK_ALLOW_LOGS)
ALWAYS_BLOCK=$(cfg ALWAYS_BLOCK)
PROTECTED_FROM_DELETION=$(cfg PROTECTED_FROM_DELETION)
SECRET_PATTERNS=$(cfg SECRET_PATTERNS)
AMEND_INCIDENT_REF=$(cfg AMEND_INCIDENT_REF)
SERIAL_LANE=$(cfg SERIAL_LANE)
KG_DIR=$(cfg KG_DIR);                 [ -n "$KG_DIR" ] || KG_DIR=.kg
KG_ENABLED=$(cfg KG_ENABLED)
KG_PATH_ROOTS=$(cfg KG_PATH_ROOTS)
KG_NEVER_OPEN_DIRS=$(cfg KG_NEVER_OPEN_DIRS)
KG_REMOTE_ROOTS=$(cfg KG_REMOTE_ROOTS)
KG_EXCLUDE=$(cfg KG_EXCLUDE)
[ -n "$WANT_KG" ] && KG_ENABLED=$WANT_KG

# ── v2: evaluator, criteria contracts, Stop hook ────────────────────────────────
EVALUATOR_ENABLED=$(cfg EVALUATOR_ENABLED);   [ -n "$EVALUATOR_ENABLED" ] || EVALUATOR_ENABLED=yes
EVALUATOR_NAME=$(cfg EVALUATOR_NAME);         [ -n "$EVALUATOR_NAME" ] || EVALUATOR_NAME=evaluator
EVALUATOR_TOOLS=$(cfg EVALUATOR_TOOLS);       [ -n "$EVALUATOR_TOOLS" ] || EVALUATOR_TOOLS="Read, Grep, Glob"
EVALUATOR_MODEL=$(cfg EVALUATOR_MODEL);       [ -n "$EVALUATOR_MODEL" ] || EVALUATOR_MODEL=opus
AGENTS_DIR=$(cfg AGENTS_DIR);                 [ -n "$AGENTS_DIR" ] || AGENTS_DIR=.claude/agents
SETTINGS_PATH=$(cfg SETTINGS_PATH);           [ -n "$SETTINGS_PATH" ] || SETTINGS_PATH=.claude/settings.json
CRITERIA_ENABLED=$(cfg CRITERIA_ENABLED);     [ -n "$CRITERIA_ENABLED" ] || CRITERIA_ENABLED=yes
CRITERIA_DIR=$(cfg CRITERIA_DIR);             [ -n "$CRITERIA_DIR" ] || CRITERIA_DIR=.criteria
CRITERIA_STRICT_CITATIONS=$(cfg CRITERIA_STRICT_CITATIONS); [ -n "$CRITERIA_STRICT_CITATIONS" ] || CRITERIA_STRICT_CITATIONS=yes
STOP_HOOK_ENABLED=$(cfg STOP_HOOK_ENABLED);   [ -n "$STOP_HOOK_ENABLED" ] || STOP_HOOK_ENABLED=yes
STOP_REQUIRE_CRITERIA=$(cfg STOP_REQUIRE_CRITERIA); [ -n "$STOP_REQUIRE_CRITERIA" ] || STOP_REQUIRE_CRITERIA=session
STOP_VERIFY_CMD=$(cfg STOP_VERIFY_CMD)
STOP_VERIFY_TIMEOUT=$(cfg STOP_VERIFY_TIMEOUT); [ -n "$STOP_VERIFY_TIMEOUT" ] || STOP_VERIFY_TIMEOUT=20
STOP_ESCAPE_VAR=$(cfg STOP_ESCAPE_VAR);       [ -n "$STOP_ESCAPE_VAR" ] || STOP_ESCAPE_VAR=AGENT_GATE_OFF
# The registry mutex used to WARN and let the commit through when AGENT_SESSION_ID was unset —
# i.e. it downgraded itself to advisory in exactly the situation it exists for. It now refuses,
# and this names the env var a HUMAN sets to commit by hand anyway. Deliberately not the same
# variable as STOP_ESCAPE_VAR: releasing a turn boundary and bypassing a lane mutex are
# different decisions and conflating them would let one grant the other. Proof P35, D29.
REGISTRY_ESCAPE_VAR=$(cfg REGISTRY_ESCAPE_VAR); [ -n "$REGISTRY_ESCAPE_VAR" ] || REGISTRY_ESCAPE_VAR=HUMAN_COMMIT
case "$REGISTRY_ESCAPE_VAR" in
  AGENT_SESSION_ID) echo "install: REGISTRY_ESCAPE_VAR must not be AGENT_SESSION_ID — the escape would be the thing it escapes" >&2; exit 2 ;;
  [A-Za-z_]*) ;;
  *) echo "install: REGISTRY_ESCAPE_VAR must be a shell variable name (got '$REGISTRY_ESCAPE_VAR')" >&2; exit 2 ;;
esac
STOP_STATE_SUBDIR=$(cfg STOP_STATE_SUBDIR);   [ -n "$STOP_STATE_SUBDIR" ] || STOP_STATE_SUBDIR=agent-gate
GITIGNORE_UNIGNORE=$(cfg GITIGNORE_UNIGNORE); [ -n "$GITIGNORE_UNIGNORE" ] || GITIGNORE_UNIGNORE=yes
# ADOPT.md §2 and §4.1 have always told an adopter that above ~20% cross-lane commits the
# right move is to "install the criteria contracts and the Stop hook — which are
# lane-independent" and drop the lane rule. Until v4 there was no way to do that: the
# lane-span check was welded into pre-commit alongside secret refusal, bulk exclusion and
# the registry mutex, and the only documented escape was hand-editing the shipped template.
# Three of five measured repos landed at or above the threshold, so this was the doc
# promising a mode the installer did not have. Off switches ONLY the one-lane-per-commit
# span check; secret refusal, the amend ban, bulk exclusion and the registry mutex all
# stay armed. Proof P30.
LANE_RULE_ENABLED=$(cfg LANE_RULE_ENABLED);   [ -n "$LANE_RULE_ENABLED" ] || LANE_RULE_ENABLED=yes
[ -n "$WANT_LANES" ] && LANE_RULE_ENABLED=$WANT_LANES
case "$LANE_RULE_ENABLED" in
  yes|no) ;;
  *) echo "install: LANE_RULE_ENABLED must be yes or no (got '$LANE_RULE_ENABLED')" >&2; exit 2 ;;
esac
[ -n "$WANT_EVAL" ] && EVALUATOR_ENABLED=$WANT_EVAL
[ -n "$WANT_CRIT" ] && CRITERIA_ENABLED=$WANT_CRIT
[ -n "$WANT_STOP" ] && STOP_HOOK_ENABLED=$WANT_STOP
# The Stop hook's whole job is running the criteria checker. Without criteria it would
# be a hook that always passes -- worse than absent, because it looks like a gate.
[ "$CRITERIA_ENABLED" = yes ] || STOP_HOOK_ENABLED=no

case "$STOP_REQUIRE_CRITERIA" in
  never|session|dirty|always) ;;
  *) echo "install: STOP_REQUIRE_CRITERIA must be never|session|dirty|always (got '$STOP_REQUIRE_CRITERIA')" >&2; exit 2 ;;
esac

for req in REGISTRY_PATH RULES_DOC; do
  eval "v=\$$req"
  [ -n "$v" ] || { echo "install: config is missing required key $req" >&2; exit 2; }
done

# Guard against the most damaging misconfiguration: installing the shipped EXAMPLE values
# into a real repository. example.config.yml describes a fictional project; a config still
# carrying its name has not been edited, and installing it produces a system that enforces
# someone else's boundaries while looking fully installed.
if [ "$REPO_NAME" = "meridian-tides" ] && [ "$(basename "$TOP")" != "meridian-tides" ]; then
  echo "install: REPO_NAME is still 'meridian-tides', the name of the FICTIONAL example" >&2
  echo "         project, but this repo is '$(basename "$TOP")'." >&2
  echo "         Edit your config first — every shipped value is an EXAMPLE, not a default." >&2
  exit 2
fi

head_ "target"
say "repo root : $TOP"
say "repo name : $REPO_NAME"
say "registry  : $REGISTRY_PATH"
say "bulk lane : ${BULK_LANE:-<disabled>}"
say "graph     : $KG_ENABLED ($KG_DIR)"
say "evaluator : $EVALUATOR_ENABLED ($AGENTS_DIR/$EVALUATOR_NAME.md)"
say "criteria  : $CRITERIA_ENABLED ($CRITERIA_DIR)"
say "stop hook : $STOP_HOOK_ENABLED (require=$STOP_REQUIRE_CRITERIA, escape=$STOP_ESCAPE_VAR)"
[ "$DRY" -eq 1 ] && say "MODE      : dry run, nothing will be written"

# ── preflight: the refusal conditions ───────────────────────────────────────────
# Installing a coordination system OVER an existing one is worse than not installing it:
# you end up with two half-wired sets of rules and no way to tell which fired. So these
# are REFUSALS, not warnings. Each names the exact override, because an agent that hits an
# unexplained refusal invents a way around it.
head_ "preflight"
REFUSE=""
refuse() { REFUSE="$REFUSE
  - $1"; }

# 1. dirty working tree — an install that lands on top of uncommitted work cannot be
#    reverted with `git checkout .`, and you cannot tell its diff from yours.
if [ "$ALLOW_DIRTY" -eq 0 ] && git -C "$TOP" rev-parse --verify -q HEAD >/dev/null 2>&1; then
  if ! git -C "$TOP" diff --quiet HEAD 2>/dev/null; then
    refuse "working tree has uncommitted changes to tracked files. Commit or stash first, or pass --allow-dirty."
  fi
fi

# 2. an existing hooksPath pointing somewhere that is not ours
EXIST_HP=$(git -C "$TOP" config core.hooksPath 2>/dev/null || true)
if [ -n "$EXIST_HP" ] && [ "$EXIST_HP" != "$TOP/.githooks" ] && [ "$EXIST_HP" != ".githooks" ]; then
  refuse "core.hooksPath is already set to '$EXIST_HP', which is not this system's .githooks. Installing would silently repoint every hook in the repo. Resolve by hand, then re-run."
fi

# 3. an existing pre-commit hook that is not this system's
for _hd in "$TOP/.githooks" "$EXIST_HP" "$TOP/.git/hooks"; do
  [ -n "$_hd" ] && [ -f "$_hd/pre-commit" ] || continue
  if ! grep -q 'staged set spans' "$_hd/pre-commit" 2>/dev/null; then
    refuse "$_hd/pre-commit exists and is NOT this system's hook. It would be shadowed or overwritten. Merge it by hand first."
  fi
done

# 4. an existing Stop hook that is not ours
if [ "$STOP_HOOK_ENABLED" = yes ] && [ -f "$TOP/$SETTINGS_PATH" ]; then
  if grep -q '"Stop"' "$TOP/$SETTINGS_PATH" 2>/dev/null && ! grep -q 'stop-gate.sh' "$TOP/$SETTINGS_PATH" 2>/dev/null; then
    refuse "$SETTINGS_PATH already configures a Stop hook that is not this one. Two Stop hooks both block; you will not be able to tell which. Merge by hand."
  fi
fi

# 5. an existing subagent under the evaluator's name, or a foreign criteria dir
if [ "$EVALUATOR_ENABLED" = yes ] && [ -f "$TOP/$AGENTS_DIR/$EVALUATOR_NAME.md" ]; then
  grep -q 'You grade work you did not produce' "$TOP/$AGENTS_DIR/$EVALUATOR_NAME.md" 2>/dev/null || \
    refuse "$AGENTS_DIR/$EVALUATOR_NAME.md exists and is a different agent. Choose another EVALUATOR_NAME."
fi
if [ "$CRITERIA_ENABLED" = yes ] && [ -f "$TOP/$CRITERIA_DIR/check.sh" ]; then
  grep -q 'default-FAIL criteria checker' "$TOP/$CRITERIA_DIR/check.sh" 2>/dev/null || \
    refuse "$CRITERIA_DIR/check.sh exists and is not this checker. Choose another CRITERIA_DIR."
fi

# 6. hook tooling the repo DECLARES but has not INSTALLED yet.
#
#    Check 3 above looks for a hook file on disk. That is not enough. A repo using the
#    pre-commit framework (or husky, or lefthook) keeps its hooks in a CONFIG file and
#    writes .git/hooks/pre-commit only when a developer runs the tool's install command.
#    In a fresh clone there is no hook file, so checks 2 and 3 both pass — and then setting
#    core.hooksPath silently shadows .git/hooks/ for every contributor who has run, or
#    later runs, `pre-commit install`. Their linting stops running and nothing says so.
#    Found by adopting into a real OSS project that ships .pre-commit-config.yaml; see
#    FINDINGS.md. Refusal, not a warning: the damage is to someone else's tooling and it
#    is silent.
if [ "$ALLOW_DECL" -eq 0 ]; then
for _decl in .pre-commit-config.yaml .husky lefthook.yml lefthook.yaml .lefthook.yml .simple-git-hooks.json simple-git-hooks.json; do
  [ -e "$TOP/$_decl" ] || continue
  refuse "$_decl declares a hook manager. It writes .git/hooks/ on demand, so a clean .git/hooks today proves nothing. Setting core.hooksPath would SILENTLY shadow those hooks for anyone who has run its install command. Reconcile the two by hand — e.g. call this system's hook from theirs — then re-run with --allow-declared-hooks."
done
# A fourth declaration mechanism, and the one that is invisible to a file-existence check:
# package.json can carry the whole hook config INLINE, as a "simple-git-hooks" or "husky"
# key, with no dedicated file anywhere in the tree. vuejs/core does exactly this, and a
# preflight against it returned a clean exit 0 — the file-list loop above has nothing to
# find. The grep is deliberately narrow (a top-level key, quoted, followed by a colon) so
# that a package.json merely DEPENDING on husky does not trip it; only one that configures
# it does. Found by adopting into vuejs/core (B1).
if [ -f "$TOP/package.json" ]; then
  for _pkey in simple-git-hooks husky lefthook pre-commit; do
    # TWO shapes, because a hook manager can be declared in package.json as either.
    #   (a) a top-level CONFIG KEY   "simple-git-hooks": { "pre-commit": "..." }
    #   (b) a SCRIPT that invokes it "prepare": "husky"   /   "postinstall": "simple-git-hooks"
    # Only (a) was checked. (b) is husky's own documented install method and is the far more
    # common declaration — found by running this check against real husky 9, which it passed
    # cleanly while husky was declared. P31.
    #
    # The value pattern requires the manager at the START of the value or after a shell
    # separator, so `"description": "a husky wrapper"` does NOT refuse. A manager buried
    # mid-command in some other form will still be missed; this is a heuristic on a file we
    # deliberately do not parse, and ADOPT.md §1 says to look yourself as well.
    _pk_hit=0
    grep -qE "^[[:space:]]*\"$_pkey\"[[:space:]]*:[[:space:]]*[{\"]" "$TOP/package.json" 2>/dev/null && _pk_hit=1
    grep -qE ":[[:space:]]*\"([^\"]*(&&|;|\|)[[:space:]]*)?$_pkey([[:space:]][^\"]*)?\"" "$TOP/package.json" 2>/dev/null && _pk_hit=1
    [ "$_pk_hit" -eq 1 ] || continue
    refuse "package.json declares the '$_pkey' hook manager (as a config key or an install script) (no separate config file exists, so a file check finds nothing). Its hooks are written to .git/hooks/ by a postinstall step, so a clean .git/hooks today proves nothing. Setting core.hooksPath would SILENTLY shadow them for every contributor who later runs the package manager's install. Reconcile by hand, then re-run with --allow-declared-hooks."
  done
fi
fi

# advisory, not a refusal: another coordination table somewhere in the tree
FOREIGN_REG=$(git -C "$TOP" ls-files 2>/dev/null \
  | grep -iE '(ACTIVE_AGENTS|AGENTS?_REGISTRY|AGENT_LOCKS?)\.md$' \
  | grep -vxF "$REGISTRY_PATH" | head -3 || true)

if [ -n "$REFUSE" ]; then
  printf '  REFUSED — this repo already has something that would be damaged:%s\n' "$REFUSE" >&2
  printf '  Nothing was written. Report this and stop; do not work around it.\n' >&2
  exit 3
fi
# The OK line used to claim "no conflicting hook, coordination system, or Stop hook" and
# was printed unconditionally — including on runs that went on to NOTE a registry-shaped
# file two lines later. Reading its own output, the installer contradicted itself in four
# lines, and the OK is what a skimming reader keeps. Found by adopting into psf/requests
# (B1). The OK now names only what was actually cleared, and the coordination-system
# clause is withheld whenever a foreign registry was found.
if [ -n "$FOREIGN_REG" ]; then
  say "OK    no conflicting hook or Stop hook"
  say "NOTE  NOT cleared: a registry-shaped file already exists elsewhere. This is the one"
  say "      §1 condition this installer CANNOT decide for you — whether it is a live"
  say "      coordination system or a dead file is a judgement about the project, not a"
  say "      property of the tree. Read it before you install:"
  printf '        %s\n' $FOREIGN_REG
else
  say "OK    no conflicting hook, coordination system, or Stop hook"
fi
[ "$ALLOW_DIRTY" -eq 1 ] && say "NOTE  --allow-dirty: install diff will be mixed with your uncommitted work"
if [ "$PREFLIGHT_ONLY" -eq 1 ]; then say "preflight only — stopping here."; exit 0; fi

# ── secrets awk block, generated from SECRET_PATTERNS ───────────────────────────
# NOTE: awk's -v ASSIGNMENT PROCESSES ESCAPE SEQUENCES, so passing a regex block
# through -v silently turns `\.env$` into `.env$` -- a regex that still matches but
# wrongly (it would match "aenv" too). The block therefore goes through a FILE and is
# spliced in with sed's `r`, never through -v. Found by the scratch-repo proof.
SECRET_FILE=$(mktemp)
trap 'rm -f "$SECRET_FILE"' EXIT INT TERM
printf '%s\n' $SECRET_PATTERNS | awk '{printf "  /%s/ { print; next }\n", $0}' > "$SECRET_FILE"


# ── render ──────────────────────────────────────────────────────────────────────
# Substitution is done with sed, NOT awk. awk's -v assignment PROCESSES ESCAPE
# SEQUENCES, so every regex-valued config key (`\.md$`, `\.env$`) silently lost its
# backslashes -- producing regexes that still match, just wrongly. sed passes the
# replacement through literally. Both bugs were found by the scratch-repo proof in
# a scratch-repo proof run, not by reading the code; see FINDINGS.md.
# The ledger records which destinations THIS installer wrote, so a re-run can tell
# "unchanged (ours)" from "someone else's file, do not touch". It therefore has to be
# keyed to the TARGET repo, not to the installer.
#
# It used to live beside install.sh, which was correct while this toolkit lived inside the
# single repository it installed into. As a standalone toolkit that is a bug: install into
# repo A, then repo B, and B's run reads A's ledger — every path A wrote reads back as
# "ours" in B, and `--force` would overwrite a stranger's file believing it wrote it.
# Under .git/ it is per-repo, never staged, and never committed. Losing it (a fresh clone)
# degrades to "SKIP (exists, not ours)", which is the safe direction.
_GITDIR=$(cd "$TOP" && git rev-parse --git-dir 2>/dev/null || printf '%s' "$TOP/.git")
# Drive-letter forms count as absolute (same meaning as is_abs_path / P23): Git for
# Windows prints C:/... for linked worktrees, and prepending $TOP/ to that built a
# junk "C:"-named directory INSIDE the working tree and put the ledger there.
case "$_GITDIR" in /*|[A-Za-z]:/*|[A-Za-z]:\\*) ;; *) _GITDIR="$TOP/$_GITDIR" ;; esac
mkdir -p "$_GITDIR" 2>/dev/null || true
LEDGER="$_GITDIR/install-ledger"

# Escape for a sed REPLACEMENT: backslash, ampersand, and our delimiter.
esc() { printf '%s' "$1" | sed -e 's/[\\&#]/\\&/g'; }
# Escape for a value spliced into an awk REGEX LITERAL /.../ — the awk delimiter, and
# ONLY that. This used to also do esc()'s job, and the composite rules below then ran the
# result through esc() a SECOND time. Every `/` came out as `\\/`, which is not an escaped
# slash in an awk regex — it is a literal backslash followed by an unterminated one, and
# gawk rejects the whole program with "backslash not last character on line". awk exited
# non-zero, $EXCLUDED came back EMPTY, and rule (a) read that as "nothing excluded".
#
# So: any BULK_ALLOW_* / PROTECTED_FROM_DELETION pattern containing a slash — i.e. every
# realistic one, including the shipped example — silently disarmed the bulk-output
# exclusion AND the protected-deletion guard. Verified end to end: a `bulk/comp/*.parquet`
# committed cleanly through a hook that reported nothing. The suite stayed green for the
# whole of v1–v3 because P16 only ever exercised the EMPTY case; nothing ever staged a
# file the rule was supposed to block. Proof P32 stages one. Found in v4 Block B while
# chasing an awk warning that turned out to be a syntax error.
#
# The contract now: escre() escapes for awk, esc() escapes for sed, and a value bound for
# both is written esc(escre(v)) — in that order, once each.
escre() { printf '%s' "$1" | sed -e 's#/#\\/#g'; }

SEDF=$(mktemp)
trap 'rm -f "$SEDF" "$SECRET_FILE"' EXIT INT TERM
{
  printf 's#{{REPO_NAME}}#%s#g\n'               "$(esc "$REPO_NAME")"
  printf 's#{{REGISTRY_PATH}}#%s#g\n'           "$(esc "$REGISTRY_PATH")"
  printf 's#{{REGISTRY_BASENAME}}#%s#g\n'       "$(esc "$(basename "$REGISTRY_PATH")")"
  printf 's#{{RULES_DOC}}#%s#g\n'               "$(esc "$RULES_DOC")"
  printf 's#{{PLAYBOOK_PATH}}#%s#g\n'           "$(esc "$PLAYBOOK_PATH")"
  printf 's#{{BULK_LANE}}#%s#g\n'               "$(esc "$BULK_LANE")"
  printf 's#{{BULK_ALLOW_MD}}#%s#g\n'           "$(esc "$BULK_ALLOW_MD")"
  printf 's#{{BULK_ALLOW_LOGS}}#%s#g\n'         "$(esc "$BULK_ALLOW_LOGS")"
  printf 's#{{ALWAYS_BLOCK}}#%s#g\n'            "$(esc "$ALWAYS_BLOCK")"
  printf 's#{{PROTECTED_FROM_DELETION}}#%s#g\n' "$(esc "$PROTECTED_FROM_DELETION")"
  printf 's#{{AMEND_INCIDENT_REF}}#%s#g\n'      "$(esc "$AMEND_INCIDENT_REF")"
  printf 's#{{KG_DIR}}#%s#g\n'                  "$(esc "$KG_DIR")"
  printf 's#{{EVALUATOR_NAME}}#%s#g\n'          "$(esc "$EVALUATOR_NAME")"
  printf 's#{{EVALUATOR_TOOLS}}#%s#g\n'         "$(esc "$EVALUATOR_TOOLS")"
  printf 's#{{EVALUATOR_MODEL}}#%s#g\n'         "$(esc "$EVALUATOR_MODEL")"
  printf 's#{{CRITERIA_DIR}}#%s#g\n'            "$(esc "$CRITERIA_DIR")"
  printf 's#{{SETTINGS_PATH}}#%s#g\n'           "$(esc "$SETTINGS_PATH")"
  printf 's#{{CRITERIA_STRICT_CITATIONS}}#%s#g\n' "$(esc "$CRITERIA_STRICT_CITATIONS")"
  printf 's#{{STOP_ESCAPE_VAR}}#%s#g\n'         "$(esc "$STOP_ESCAPE_VAR")"
  printf 's#{{STOP_REQUIRE_CRITERIA}}#%s#g\n'   "$(esc "$STOP_REQUIRE_CRITERIA")"
  printf 's#{{STOP_VERIFY_CMD}}#%s#g\n'         "$(esc "$STOP_VERIFY_CMD")"
  printf 's#{{STOP_VERIFY_TIMEOUT}}#%s#g\n'     "$(esc "$STOP_VERIFY_TIMEOUT")"
  printf 's#{{STOP_STATE_SUBDIR}}#%s#g\n'       "$(esc "$STOP_STATE_SUBDIR")"
  printf 's#{{LANE_RULE_ENABLED}}#%s#g\n'       "$(esc "$LANE_RULE_ENABLED")"
  printf 's#{{REGISTRY_ESCAPE_VAR}}#%s#g\n'     "$(esc "$REGISTRY_ESCAPE_VAR")"

  # ── empty means DISABLED, and it has to be rendered that way ──────────────────
  # An empty value used to be substituted straight into an awk regex literal, giving
  # `//` -- which matches EVERY line. So an empty ALWAYS_BLOCK blocked every commit, and
  # an empty BULK_ALLOW_* allowed every bulk file through. Both the config and ADOPT.md
  # documented empty as "disables the check": exactly backwards, one failing closed and
  # one failing OPEN and silent. Found by adopting into a real OSS repo; see FINDINGS.md.
  # Now an empty value removes the rule instead of widening it.
  #
  # NOTE these replacements contain '#', which is this sed script's delimiter, so every
  # one of them goes through esc() like all the others. Building them with a raw printf
  # produced `sed: unknown option to s` and ZERO-BYTE hooks.
  if [ -n "$ALWAYS_BLOCK" ]; then
    _R_ALWAYS="  /$(escre "$ALWAYS_BLOCK")/ { print; next }   # ALWAYS excluded, wins over the allowlist"
  else
    _R_ALWAYS="  # (ALWAYS_BLOCK is empty -- no unconditionally blocked pattern)"
  fi
  if [ -n "$BULK_LANE" ]; then
    _R_GUARD="  !/^$(escre "$BULK_LANE")\\// { next }   # not in the bulk lane -- this rule does not apply"
  else
    _R_GUARD="  { next }   # (BULK_LANE is empty -- bulk-output exclusion is DISABLED)"
  fi
  if [ -n "$BULK_ALLOW_MD" ]; then
    _R_MD="  /$(escre "$BULK_ALLOW_MD")/ { next }   # ALLOW the component-level written record"
  else
    _R_MD="  # (BULK_ALLOW_MD is empty -- no markdown exemption)"
  fi
  if [ -n "$BULK_ALLOW_LOGS" ]; then
    _R_LOGS="  /$(escre "$BULK_ALLOW_LOGS")/ { next }   # ALLOW logs/*.json"
  else
    _R_LOGS="  # (BULK_ALLOW_LOGS is empty -- no logs exemption)"
  fi
  if [ -n "$PROTECTED_FROM_DELETION" ]; then
    _R_DEL="AHEAD_DEL=\$(printf '%s\\n' \"\$DELETED\" | awk '/^$(escre "$PROTECTED_FROM_DELETION")/ { print }')"
  else
    _R_DEL="AHEAD_DEL=''   # (PROTECTED_FROM_DELETION is empty -- deletion guard DISABLED)"
  fi
  printf 's#{{ALWAYS_BLOCK_RULE}}#%s#g\n'      "$(esc "$_R_ALWAYS")"
  printf 's#{{BULK_LANE_GUARD}}#%s#g\n'        "$(esc "$_R_GUARD")"
  printf 's#{{BULK_ALLOW_MD_RULE}}#%s#g\n'     "$(esc "$_R_MD")"
  printf 's#{{BULK_ALLOW_LOGS_RULE}}#%s#g\n'   "$(esc "$_R_LOGS")"
  printf 's#{{PROTECTED_DEL_ASSIGN}}#%s#g\n'   "$(esc "$_R_DEL")"
  if [ -n "$SERIAL_LANE" ]; then
    printf 's#{{SERIAL_LANE_NOTE}}# Prose passes in `%s/` are **serial**: one at a time.#g\n' \
           "$(esc "$SERIAL_LANE")"
  else
    printf 's#{{SERIAL_LANE_NOTE}}##g\n'
  fi
} > "$SEDF"

# --only narrows the whole run to named destinations. Everything else is left alone,
# including by --force. This is the difference between "re-render one file" and "revert every
# customised file in the repo to its shipped default".
#
# ONE predicate, used by render() AND by the knowledge-graph loop. They used to have separate
# logic — render() matched per destination, and the KG block was gated by a flat
# `[ -z "$ONLY" ]`, so `--force --only .kg/merge.py` silently rendered NOTHING and said
# nothing. A documented flag that no-ops is worse than an absent one, because the transcript
# looks like it worked. Found in the v4 concurrency run; proof P36, D30.
only_wants() {  # only_wants <dest> ; true if this run may write it
  [ -n "$ONLY" ] || return 0
  for _o in $ONLY; do [ "$_o" = "$1" ] && return 0; done
  return 1
}

render() {  # render <template> <dest> <mode>
  _t="$BP/templates/$1"; _d="$TOP/$2"; _m=$3
  [ -f "$_t" ] || { echo "install: missing template $1" >&2; exit 1; }
  only_wants "$2" || return 0
  if [ -e "$_d" ] && [ "$FORCE" -eq 0 ]; then
    if grep -qxF "$2" "$LEDGER" 2>/dev/null; then say "unchanged (ours)  $2"
    else say "SKIP (exists, not ours; --force --only $2 to overwrite)  $2"; fi
    return 0
  fi
  # Overwriting something we did not write is the one irreversible-looking thing this
  # script does. Say so by name, every time, so it appears in the transcript.
  if [ -e "$_d" ] && [ "$FORCE" -eq 1 ] && ! grep -qxF "$2" "$LEDGER" 2>/dev/null; then
    say "FORCE-OVERWRITE (was NOT ours, local changes lost)  $2"
  fi
  [ "$DRY" -eq 1 ] && { say "would write  $2"; return 0; }
  mkdir -p "$(dirname "$_d")"
  sed -f "$SEDF" "$_t" \
    | sed -e "/{{SECRET_AWK}}/r $SECRET_FILE" -e "/{{SECRET_AWK}}/d" > "$_d"
  chmod "$_m" "$_d"
  grep -qxF "$2" "$LEDGER" 2>/dev/null || echo "$2" >> "$LEDGER"
  say "wrote  $2"
}

head_ "installing"
render pre-commit.tmpl          .githooks/pre-commit        755
render prepare-commit-msg.tmpl  .githooks/prepare-commit-msg 755
render setup-hooks.sh.tmpl      setup-hooks.sh              755
render doctor.sh.tmpl           doctor.sh                   755
render registry.md.tmpl         "$REGISTRY_PATH"            644
# The file every refusal message points at. It was a required config key, substituted into the
# hook, the registry, doctor.sh and the criteria templates -- and nothing ever wrote it, so every
# `-> rules: <path>` led nowhere. Found in the v4 concurrency run when both agents followed the
# pointer and had to reconstruct the rules from the hook's source instead. Proof P34.
render rules.md.tmpl            "$RULES_DOC"                644

# ── v1 -> v2: criteria contracts (U2) ───────────────────────────────────────────
if [ "$CRITERIA_ENABLED" = yes ]; then
  render criteria/check.sh.tmpl     "$CRITERIA_DIR/check.sh"     755
  render criteria/README.md.tmpl    "$CRITERIA_DIR/README.md"    644
  [ "$DRY" -eq 1 ] || mkdir -p "$TOP/$CRITERIA_DIR/lanes"
  # A directory with no file in it does not survive git. The keepfile carries the one
  # rule that must not be lost if every lane file is deleted.
  if [ "$DRY" -eq 0 ] && [ ! -e "$TOP/$CRITERIA_DIR/lanes/.gitkeep" ]; then
    printf 'Every criterion starts FALSE. Nothing flips to PASS without cited evidence.\n' \
      > "$TOP/$CRITERIA_DIR/lanes/.gitkeep"
    grep -qxF "$CRITERIA_DIR/lanes/.gitkeep" "$LEDGER" 2>/dev/null || echo "$CRITERIA_DIR/lanes/.gitkeep" >> "$LEDGER"
    say "wrote  $CRITERIA_DIR/lanes/.gitkeep"
  fi
fi

# ── v1 -> v2: the Stop hook (U3) ────────────────────────────────────────────────
if [ "$STOP_HOOK_ENABLED" = yes ]; then
  render criteria/stop-gate.sh.tmpl "$CRITERIA_DIR/stop-gate.sh" 755
  render settings.stop-hook.json.tmpl "$(dirname "$SETTINGS_PATH")/settings.blueprint.json" 644
fi

# ── v1 -> v2: the fresh-context evaluator (U1) ──────────────────────────────────
if [ "$EVALUATOR_ENABLED" = yes ]; then
  render agents/evaluator.md.tmpl "$AGENTS_DIR/$EVALUATOR_NAME.md" 644
fi

# ── hook wiring: absolute path, on purpose ──────────────────────────────────────
head_ "wiring hooks"
if [ "$DRY" -eq 1 ]; then
  say "would set core.hooksPath = $TOP/.githooks"
else
  # Run the repo's own wiring script rather than duplicating half of it here. It sets
  # core.hooksPath to the ABSOLUTE path, restores the exec bit, and fixes the recorded
  # index mode. Leaving this to the reader was the single most likely way to end up with
  # a fully "installed" system in which no hook ever fires.
  if [ -f "$TOP/setup-hooks.sh" ]; then
    ( cd "$TOP" && sh ./setup-hooks.sh ) 2>&1 | sed 's/^/    /' || true
  else
    git -C "$TOP" config core.hooksPath "$TOP/.githooks"
    chmod +x "$TOP/.githooks/pre-commit" "$TOP/.githooks/prepare-commit-msg" 2>/dev/null || true
  fi
  say "core.hooksPath = $(git -C "$TOP" config core.hooksPath)"
  say "ABSOLUTE by design: a relative value resolves against each worktree's own"
  say "checkout, so a worktree on a branch without .githooks/ runs NO hooks, silently."
fi

# ── keep the installed files TRACKED ────────────────────────────────────────────
# The harness dictates where a subagent definition and the hook config live (.claude/),
# and repos routinely gitignore that whole directory. An installed gate that is not
# committed is a gate exactly one machine has: it works for you and does not exist for
# anyone who clones. Same failure class as core.hooksPath, one level up.
#
# A negation cannot re-include a file whose PARENT DIRECTORY is excluded, so un-ignoring
# `.claude/agents/x.md` needs `!.claude/`, `.claude/*`, `!.claude/agents/`, ... — the
# whole chain, narrowest last. That is what this generates.
IGNORED=""
for p in "$AGENTS_DIR/$EVALUATOR_NAME.md" "$SETTINGS_PATH" \
         "$(dirname "$SETTINGS_PATH")/settings.blueprint.json" \
         "$CRITERIA_DIR/check.sh" "$CRITERIA_DIR/stop-gate.sh"; do
  case "$p" in */"$EVALUATOR_NAME".md) [ "$EVALUATOR_ENABLED" = yes ] || continue ;; esac
  case "$p" in "$CRITERIA_DIR"/*) [ "$CRITERIA_ENABLED" = yes ] || continue ;; esac
  git -C "$TOP" check-ignore -q "$p" 2>/dev/null && IGNORED="$IGNORED$p
"
done
if [ -n "$IGNORED" ]; then
  head_ "gitignore"
  say "these installed paths are currently IGNORED and would never be committed:"
  printf '        %s\n' $IGNORED
  if [ "$GITIGNORE_UNIGNORE" != yes ]; then
    say "GITIGNORE_UNIGNORE is not 'yes' — leaving .gitignore alone. THEY WILL NOT BE TRACKED."
  elif [ "$DRY" -eq 1 ]; then
    say "would append an un-ignore block to .gitignore"
  elif grep -q '^# >>> blueprint: keep the agent gate tracked' "$TOP/.gitignore" 2>/dev/null; then
    say "un-ignore block already present in .gitignore (unchanged)"
  else
    {
      printf '\n# >>> blueprint: keep the agent gate tracked (install.sh). Narrowest rule wins;\n'
      printf '# a negation cannot re-include a file under an excluded directory, hence the chain.\n'
      printf '%s' "$IGNORED" | awk 'NF {
        n = split($0, c, "/"); acc = ""
        for (i = 1; i < n; i++) {
          acc = acc c[i] "/"
          if (!(("!" acc) in seen)) { print "!" acc; seen["!" acc] = 1 }
          if (!((acc "*") in seen)) { print acc "*"; seen[acc "*"] = 1 }
        }
        full = acc c[n]
        if (!(("!" full) in seen)) { print "!" full; seen["!" full] = 1 }
      }'
      printf '# <<< blueprint\n'
    } >> "$TOP/.gitignore"
    say "appended un-ignore block to .gitignore"
  fi
fi

# ── wire the Stop hook into the harness settings ────────────────────────────────
if [ "$STOP_HOOK_ENABLED" = yes ] && [ -z "$ONLY" ]; then
  head_ "stop hook"
  SFRAG="$TOP/$(dirname "$SETTINGS_PATH")/settings.blueprint.json"
  STARGET="$TOP/$SETTINGS_PATH"
  if [ "$DRY" -eq 1 ]; then
    say "would wire $SETTINGS_PATH -> $CRITERIA_DIR/stop-gate.sh"
  elif [ ! -e "$STARGET" ]; then
    mkdir -p "$(dirname "$STARGET")"
    cp "$SFRAG" "$STARGET"
    grep -qxF "$SETTINGS_PATH" "$LEDGER" 2>/dev/null || echo "$SETTINGS_PATH" >> "$LEDGER"
    say "wrote  $SETTINGS_PATH"
  elif grep -q 'stop-gate.sh' "$STARGET" 2>/dev/null; then
    say "unchanged (ours)  $SETTINGS_PATH"
  elif command -v python3 >/dev/null 2>&1 && python3 -c pass >/dev/null 2>&1; then
    # The second test defeats the Windows App Execution Alias: a stub python3.exe that
    # `command -v` finds and that then exits non-zero after pointing at the Store.
    # Without it the merge "fails" with a real-looking error on machines with no Python.
    cp "$STARGET" "$STARGET.pre-blueprint.bak"
    if python3 - "$STARGET" "$SFRAG" <<'PYEOF'
import json, sys
tgt, frag = sys.argv[1], sys.argv[2]
with open(tgt) as f: cur = json.load(f)
with open(frag) as f: add = json.load(f)
hooks = cur.setdefault("hooks", {})
stop = hooks.setdefault("Stop", [])
if not isinstance(stop, list): raise SystemExit("hooks.Stop is not a list; merge by hand")
stop.extend(add["hooks"]["Stop"])
with open(tgt, "w") as f: json.dump(cur, f, indent=2); f.write("\n")
PYEOF
    then
      say "merged into $SETTINGS_PATH (backup: $SETTINGS_PATH.pre-blueprint.bak)"
    else
      say "FAILED to merge $SETTINGS_PATH — merge settings.blueprint.json by hand."
      rc_settings=1
    fi
  else
    say "python3 not available and $SETTINGS_PATH already exists."
    say "MERGE BY HAND: copy the hooks.Stop block from $(dirname "$SETTINGS_PATH")/settings.blueprint.json"
    say "UNTIL YOU DO, THE STOP HOOK IS NOT WIRED AND NOTHING WILL SAY SO AT RUNTIME."
    rc_settings=1
  fi
fi

# ── optional graph layer ────────────────────────────────────────────────────────
if [ "$KG_ENABLED" = "yes" ]; then
  head_ "knowledge graph"
  if [ -d "$BP/templates/kg" ]; then
    # PER-DESTINATION, exactly like render(). This block used to be gated by a flat
    # `[ -z "$ONLY" ]`, so any --only run skipped the whole graph layer in silence:
    # `--force --only .kg/merge.py` printed nothing, wrote nothing, and exited 0.
    #
    # NOTE the FORCE case rewrites scan.py and merge.py from the GENERIC templates. A repo
    # that has added its own extractors — which the templates explicitly invite — loses them.
    # That is exactly what --only is for: `--force --only .kg/merge.py` now re-renders one
    # file and leaves a customised scan.py alone.
    KG_ROOTS_RE=$(printf '%s' "$KG_PATH_ROOTS" | tr ' ' '|')
    _kg_wrote=0
    for f in "$BP"/templates/kg/*.tmpl; do
      b=$(basename "$f" .tmpl)
      _kgd="$KG_DIR/$b"
      only_wants "$_kgd" || continue
      if [ -e "$TOP/$_kgd" ] && [ "$FORCE" -eq 0 ]; then
        say "SKIP (exists)  $_kgd"; continue
      fi
      if [ "$DRY" -eq 1 ]; then
        say "would write    $_kgd"; _kg_wrote=1; continue
      fi
      mkdir -p "$TOP/$KG_DIR/pending" "$TOP/$KG_DIR/cache"
      # KG templates need substitution too -- copying them raw leaves {{VARS}} in the
      # scanner, which then treats "{{KG_PATH_ROOTS_RE}}" as a literal directory name.
      sed -e "s#{{KG_PATH_ROOTS_RE}}#$KG_ROOTS_RE#g" \
          -e "s#{{KG_NEVER_OPEN_DIRS}}#$KG_NEVER_OPEN_DIRS#g" \
          -e "s#{{KG_REMOTE_ROOTS}}#$KG_REMOTE_ROOTS#g" \
          -e "s#{{KG_EXCLUDE}}#$KG_EXCLUDE#g" \
          -e "s#{{KG_DIR}}#$KG_DIR#g" \
          -e "s#{{PLAYBOOK_PATH}}#$PLAYBOOK_PATH#g" \
          -e "s#{{RULES_DOC}}#$RULES_DOC#g" \
          -e "s#{{REGISTRY_PATH}}#$REGISTRY_PATH#g" "$f" > "$TOP/$_kgd"
      say "installed  $_kgd"
      _kg_wrote=1
    done
    if only_wants "$KG_DIR/.gitignore"; then
      if [ "$DRY" -eq 1 ]; then
        say "would write    $KG_DIR/.gitignore"
      elif [ -e "$TOP/$KG_DIR/.gitignore" ] && [ "$FORCE" -eq 0 ]; then
        say "SKIP (exists)  $KG_DIR/.gitignore"
      else
        mkdir -p "$TOP/$KG_DIR"
        printf 'pending/\ncache/\n_determinism/\n' > "$TOP/$KG_DIR/.gitignore"
        say "installed  $KG_DIR/.gitignore"
        _kg_wrote=1
      fi
    fi
    if [ "$_kg_wrote" -eq 1 ] && [ -z "$ONLY" ]; then
      say "NOTE: the scanner ships with generic extractors only. Project-specific"
      say "      extractors (provenance spines, naming conventions) are yours to add."
    fi
    # A --only run that matched nothing here must SAY so. Silence is what made the old
    # bug invisible: the user typed a path, got no output, and read that as success.
    if [ -n "$ONLY" ] && [ "$_kg_wrote" -eq 0 ]; then
      say "no --only destination matched a knowledge-graph file"
    fi
  else
    say "SKIP — templates/kg/ not present in this blueprint"
  fi
fi

# ── verify ──────────────────────────────────────────────────────────────────────
head_ "verify"
rc=${rc_settings:-0}
check() { if eval "$2" >/dev/null 2>&1; then say "OK    $1"; else say "FAIL  $1"; rc=1; fi; }
# Absolute means POSIX (/...) OR a Windows drive-letter form (C:/... or C:\...).
# Git for Windows stores C:/Users/... even when the input was /c/Users/..., and the
# old /*-only test failed a HEALTHY Git Bash install, taking 17 proofs down with it.
# Keep this function textually identical to the one in doctor.sh.tmpl — P23 extracts
# and executes BOTH and fails if either rejects the drive-letter form.
is_abs_path() {
  case "$1" in
    /*|[A-Za-z]:/*|[A-Za-z]:\\*) return 0 ;;
    *) return 1 ;;
  esac
}
if [ "$DRY" -eq 0 ]; then
  check "pre-commit exists and is executable"   "[ -x '$TOP/.githooks/pre-commit' ]"
  check "prepare-commit-msg executable"         "[ -x '$TOP/.githooks/prepare-commit-msg' ]"
  check "core.hooksPath is absolute"            "is_abs_path \"\$(git -C '$TOP' config core.hooksPath)\""
  check "registry exists"                       "[ -f '$TOP/$REGISTRY_PATH' ]"
  check "registry table header present"         "grep -q 'session_id' '$TOP/$REGISTRY_PATH'"
  check "no unresolved template variables"      "! grep -rqE '\{\{[A-Z_]+\}\}' '$TOP/.githooks' '$TOP/$REGISTRY_PATH'"
  check "hook parses under sh -n"               "sh -n '$TOP/.githooks/pre-commit'"
  [ "$KG_ENABLED" = "yes" ] && [ -f "$TOP/$KG_DIR/scan.py" ] && \
    check "graph scanner has no unresolved vars" "! grep -qE '\{\{[A-Z_]+\}\}' '$TOP/$KG_DIR/scan.py'"

  if [ "$CRITERIA_ENABLED" = yes ]; then
    check "criteria checker executable"         "[ -x '$TOP/$CRITERIA_DIR/check.sh' ]"
    check "criteria checker parses under sh -n" "sh -n '$TOP/$CRITERIA_DIR/check.sh'"
    check "criteria contract doc present"       "[ -f '$TOP/$CRITERIA_DIR/README.md' ]"
    check "criteria lanes/ exists"              "[ -d '$TOP/$CRITERIA_DIR/lanes' ]"
    check "criteria files have no unresolved vars" "! grep -rqE '\{\{[A-Z_]+\}\}' '$TOP/$CRITERIA_DIR'"
    # The one that matters: an empty contract set must PASS, and a criterion with no
    # evidence must FAIL. A checker that always passes is the default-pass bug wearing
    # a checker's clothes, and it would verify green here without this.
    # NOTE the \"'\"'\" dance: $TOP must reach the inner sh as ONE word even when the
    # repo path contains a space (C:/Users/First Last/...). Unquoted, the inner sh ran
    # `sh C:/Users/First`, exited 127, and the leading `!` inverted that into OK — the
    # exact default-pass property these two probes exist to catch, passing vacuously.
    check "checker FAILS a criterion with no evidence" \
      "! sh -c 'd=\$(mktemp -d); printf \"[criterion]\nid: probe\nstatement: x\nstatus: pass\nevidence:\nverified_by: me\ntimestamp: t\n\" > \"\$d/p.md\"; sh \"$TOP/$CRITERIA_DIR/check.sh\" check --file \"\$d/p.md\" --quiet; r=\$?; rm -rf \"\$d\"; exit \$r'"
    check "checker REJECTS \"no problems found\" as evidence" \
      "! sh -c 'd=\$(mktemp -d); printf \"[criterion]\nid: probe\nstatement: x\nstatus: pass\nevidence: No problems found\nverified_by: me\ntimestamp: t\n\" > \"\$d/p.md\"; sh \"$TOP/$CRITERIA_DIR/check.sh\" check --file \"\$d/p.md\" --quiet; r=\$?; rm -rf \"\$d\"; exit \$r'"
  fi

  if [ "$STOP_HOOK_ENABLED" = yes ]; then
    check "stop-gate executable"                "[ -x '$TOP/$CRITERIA_DIR/stop-gate.sh' ]"
    check "stop-gate parses under sh -n"        "sh -n '$TOP/$CRITERIA_DIR/stop-gate.sh'"
    check "stop hook wired in $SETTINGS_PATH"   "grep -q 'stop-gate.sh' '$TOP/$SETTINGS_PATH'"
    # 0 = released, 2 = blocked. BOTH are the gate working. Asserting 0 here was wrong and
    # said so out loud the first time a real repo had an open contract: it reported FAIL for
    # a gate that was doing exactly its job. Anything else (3 = failed open, 127 = not found)
    # means the gate is not running.
    # $TOP quoted for the same space-in-path reason as the checker probes above: the
    # unquoted `cd $TOP` failed on "First Last" paths, the relative stop-gate path then
    # resolved against the CALLER's cwd, and a healthy install reported FAIL when run
    # from a subdirectory. P27's subdir pass is what caught this line still unquoted
    # after the rest of the audit sweep had been applied (D23). `|| exit 3` so a cd
    # that fails reports FAIL instead of silently probing the caller's directory.
    check "stop-gate returns a verdict (0 or 2)" \
      "sh -c 'cd \"$TOP\" || exit 3; </dev/null sh \"$CRITERIA_DIR/stop-gate.sh\" >/dev/null 2>&1; r=\$?; [ \$r -eq 0 ] || [ \$r -eq 2 ]'"
    check "stop-gate writes nothing to the tree" \
      "sh -c 'cd \"$TOP\" || exit 3; b=\$(git status --porcelain --untracked-files=no); </dev/null sh \"$CRITERIA_DIR/stop-gate.sh\" >/dev/null 2>&1; [ \"\$b\" = \"\$(git status --porcelain --untracked-files=no)\" ]'"
  fi

  if [ "$EVALUATOR_ENABLED" = yes ]; then
    EVF="$TOP/$AGENTS_DIR/$EVALUATOR_NAME.md"
    check "evaluator agent installed"           "[ -f '$EVF' ]"
    check "evaluator declares a tools: line"    "grep -qE '^tools:' '$EVF'"
    # U1's load-bearing property. An evaluator that can edit starts fixing, and from the
    # second fix on it is grading its own work again. Asserting this in prose is not the
    # same as testing the shipped file.
    check "evaluator has NO write capability"   "! grep -E '^tools:' '$EVF' | grep -qwE 'Write|Edit|MultiEdit|NotebookEdit|Bash|Task|Agent'"
    check "evaluator file has no unresolved vars" "! grep -qE '\{\{[A-Z_]+\}\}' '$EVF'"
  fi

  for p in "$AGENTS_DIR/$EVALUATOR_NAME.md" "$SETTINGS_PATH" "$CRITERIA_DIR/check.sh"; do
    [ -e "$TOP/$p" ] || continue
    check "tracked (not gitignored): $p"        "! git -C '$TOP' check-ignore -q '$p'"
  done
fi

# ── the gate must be LIVE, not merely installed ─────────────────────────────────
# Everything above tests that files are present and correct. None of it tests that git
# actually runs the hook in this checkout. Those are different questions and the gap is
# silent, so the install does not get to report success until a real commit has been
# refused by the hook. See doctor.sh.
DOCTOR_RC=0
DOCTOR_RAN=0
if [ "$DRY" -eq 0 ] && [ -z "$ONLY" ] && [ -f "$TOP/doctor.sh" ]; then
  DOCTOR_RAN=1
  head_ "doctor (is the gate actually live?)"
  ( cd "$TOP" && sh ./doctor.sh ) 2>&1 | sed 's/^/  /'
  DOCTOR_RC=$( cd "$TOP" && sh ./doctor.sh >/dev/null 2>&1; echo $? )
fi

head_ "next"
say "1. export AGENT_SESSION_ID=<your-lane-id>   (without it the registry check only warns)"
say "2. add your lane row to $REGISTRY_PATH BEFORE your first write"
[ "$CRITERIA_ENABLED" = yes ] && \
say "3. sh $CRITERIA_DIR/check.sh new \$AGENT_SESSION_ID \"<what this lane must achieve>\""
say "4. one lane per commit; never 'git add -A'; never --amend"
[ "$EVALUATOR_ENABLED" = yes ] && \
say "5. grade with the $EVALUATOR_NAME subagent — give it the diff and the contract, NOT your reasoning"
say "6. re-run \`sh doctor.sh\` any time — after a clone, after \`git worktree add\`, or"
say "   whenever you are about to trust the gate. core.hooksPath is local config and is"
say "   never committed, so every fresh clone starts with NO hooks running."
say "7. read $BP/VERIFY.md for the checks doctor.sh does not cover"

if [ "$rc" -ne 0 ]; then
  say "install: FINISHED WITH FAILURES"
  exit 1
fi
# The gate-is-live claim is EARNED by doctor.sh refusing a real probe commit. It used to be
# printed on any run that reached here, so `--dry-run` — which writes nothing and runs no
# doctor — signed off with "files installed and the gate is live (a probe commit was
# refused)". Three false statements in one line, on the one code path whose entire purpose
# is to write nothing. Found by adopting into gin-gonic/gin (B1); this is the fail-open
# shape from FINDINGS.md wearing the installer's own success message. Proof P29.
if [ "$DOCTOR_RAN" -eq 0 ]; then
  if [ "$DRY" -eq 1 ]; then
    say "install: DRY RUN — NOTHING WAS WRITTEN and NO gate was tested."
    say "  Every line above is what WOULD be written. No hook is installed, no probe commit"
    say "  was attempted, and this repo's gate is in whatever state it was already in."
    say "  Re-run without --dry-run to install."
  else
    say "install: FILES WRITTEN, GATE NOT TESTED."
    say "  This run rendered a restricted set (--only) or found no doctor.sh, so no probe"
    say "  commit was attempted. Files being correct is NOT the gate being live — that gap"
    say "  is the failure this system exists to make loud."
    say "  Run: sh ./doctor.sh"
  fi
  exit 0
fi
if [ "$DOCTOR_RC" -ne 0 ]; then
  say "install: FILES INSTALLED, BUT THE GATE IS NOT LIVE"
  say ""
  say "  Every file was written correctly and doctor.sh could not confirm that a commit"
  say "  actually triggers the hook. Read its output above: it names the specific check"
  say "  that failed and the command that fixes it. Until then this repo has the hook"
  say "  FILES and no enforcement, which is the failure mode this system exists to make"
  say "  loud rather than silent."
  say ""
  say "  Most common cause: core.hooksPath unset or not absolute  ->  sh ./setup-hooks.sh"
  say "  Next most common : git identity unset                     ->  git config user.email ..."
  say ""
  say "  Then: sh ./doctor.sh"
  exit 1
fi
say "install: OK — files installed and the gate is live (a probe commit was refused)."
