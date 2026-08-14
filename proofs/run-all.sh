#!/bin/sh
# run-all.sh — run every proof in this repository against a throwaway fixture.
#
#   sh proofs/run-all.sh              # run everything
#   sh proofs/run-all.sh -k           # keep the scratch dir for inspection
#   sh proofs/run-all.sh -v           # echo fixture setup output too
#   sh proofs/run-all.sh P03 P11      # run only the named proof ids
#
# No configuration. No network. Builds its own git repositories under a mktemp dir,
# installs this system into them with a generated fixture config, exercises each
# mechanism, and removes everything on exit.
#
# EXIT: 0 only if every runnable proof passed. Non-zero if any FAILED.
#
# TIERS
#   runnable          proven here, in this shell, right now
#   SKIPPED-harness   cannot run without a live agent harness (a subagent has to be
#                     dispatched, or a turn has to end). These are NOT counted as passes
#                     and NOT counted as failures. Each prints the exact manual steps.
#                     Faking an agent to turn one of these green would make the number
#                     meaningless, which is the failure this whole repository is about.
#
# A proof that cannot distinguish success from failure is not a proof. Every check below
# asserts on specific output, never merely on an exit code being zero.

set -u

SELF=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SELF/.." && pwd)
KEEP=0; VERBOSE=0; ONLY=""

for a in "$@"; do
  case "$a" in
    -k|--keep) KEEP=1 ;;
    -v|--verbose) VERBOSE=1 ;;
    -h|--help) sed -n '2,26p' "$0"; exit 0 ;;
    P*) ONLY="$ONLY $a" ;;
    *) echo "run-all: unknown argument $a" >&2; exit 2 ;;
  esac
done

# ── environment sanity ──────────────────────────────────────────────────────────
command -v git >/dev/null 2>&1 || { echo "run-all: git not found" >&2; exit 2; }
# major*100 + minor, NOT digit concatenation: "3.0" concatenated is 30, which
# reads as older than 2.31's 231 and would skip the worktree proof on git 3.x.
set -- $(git --version | sed -n 's/.*version \([0-9]*\)\.\([0-9]*\).*/\1 \2/p')
GITVER=$(( ${1:-0} * 100 + ${2:-0} ))
set --

# Scratch lives on the default temp filesystem, NOT beside this repo. On a Windows drvfs
# mount the executable bit does not survive, and git skips a non-executable hook SILENTLY —
# which would make several proofs below pass for the wrong reason.
: "${PROOF_TMPDIR:=}"
if [ -n "$PROOF_TMPDIR" ]; then
  mkdir -p "$PROOF_TMPDIR"; SCRATCH=$(mktemp -d "$PROOF_TMPDIR/df-proof.XXXXXX")
else
  SCRATCH=$(mktemp -d 2>/dev/null) || SCRATCH=${TMPDIR:-/tmp}/df-proof.$$
  mkdir -p "$SCRATCH"
fi
cleanup() { [ "$KEEP" -eq 1 ] && { echo; echo "scratch kept: $SCRATCH"; return; }
            chmod -R u+w "$SCRATCH" 2>/dev/null; rm -rf "$SCRATCH"; }
trap cleanup EXIT INT TERM

OUT="$SCRATCH/out"; mkdir -p "$OUT"
PASSED=0; FAILED=0; SKIPPED=0
FAILED_IDS=""; SKIPPED_IDS=""

say()  { printf '%s\n' "$*"; }
vsay() { [ "$VERBOSE" -eq 1 ] && printf '      %s\n' "$*"; return 0; }

pass() { PASSED=$((PASSED+1)); printf '  PASS            %-6s %s\n' "$1" "$2"; }
fail() { FAILED=$((FAILED+1)); FAILED_IDS="$FAILED_IDS $1"
         printf '  FAIL            %-6s %s\n' "$1" "$2"
         [ -n "${3:-}" ] && printf '                  -> %s\n' "$3"; return 0; }
skip() { SKIPPED=$((SKIPPED+1)); SKIPPED_IDS="$SKIPPED_IDS $1"
         printf '  SKIPPED-harness %-6s %s\n' "$1" "$2"; return 0; }

wanted() {  # wanted <id>
  [ -z "$ONLY" ] && return 0
  for w in $ONLY; do [ "$w" = "$1" ] && return 0; done
  return 1
}

# contains <haystack-file> <needle>   -- fixed-string, whole-output search
contains() { grep -qF -- "$2" "$1" 2>/dev/null; }

# ── fixture ─────────────────────────────────────────────────────────────────────
# A fresh repo per proof. Slower than sharing one, and correct: a proof that only passes
# because a previous proof left state behind is not testing what it claims to test.
#
# Lane names here are deliberately unlike both the example config's and any real project's,
# so a proof cannot pass by accidentally matching a shipped default.
FIXCOUNT=0
mkfixture() {  # mkfixture <name> ; echoes the repo path
  FIXCOUNT=$((FIXCOUNT+1))
  _r="$SCRATCH/$1"
  mkdir -p "$_r"
  ( cd "$_r"
    git init -q .
    git config user.email "proof@example.invalid"
    git config user.name  "proof runner"
    git config commit.gpgsign false
    git config core.autocrlf false
    mkdir -p alpha beta gamma notes bulk
    echo "a" > alpha/one.txt; echo "b" > beta/one.txt; echo "g" > gamma/one.txt
    echo "# notes" > notes/README.md
    echo "seed"   > seed.txt
    git add -A && git commit -q -m "fixture seed"
  ) >"$SCRATCH/fix.$FIXCOUNT.log" 2>&1
  printf '%s' "$_r"
}

mkconfig() {  # mkconfig <repo-path>
  cat > "$1/fixture.config.yml" <<EOF
REPO_NAME: $(basename "$1")
LANES: alpha beta gamma notes bulk
SERIAL_LANE: notes
REGISTRY_PATH: notes/AGENT_LANES.md
RULES_DOC: notes/LANE_RULES.md
PLAYBOOK_PATH: notes/RUNBOOK.md
BULK_LANE: bulk
BULK_ALLOW_MD: ^bulk/[^/]+/[^/]+\.md\$
BULK_ALLOW_LOGS: ^bulk/[^/]+/logs/[^/]+\.json\$
ALWAYS_BLOCK: never_commit_this
PROTECTED_FROM_DELETION: bulk/frozen/
SECRET_PATTERNS: \.env\$ \.env\. \.key\$ \.pem\$ \.p12\$ \.pfx\$ id_rsa id_ed25519 credential credentials secret \.netrc\$ \.htpasswd\$
AMEND_INCIDENT_REF: 0000000
AMEND_INCIDENT_TEXT: "Fixture incident text."
KG_ENABLED: no
KG_DIR: .kg
KG_PATH_ROOTS: alpha beta gamma notes bulk
KG_NEVER_OPEN_DIRS: bulk/raw/
KG_EXCLUDE: __pycache__/ .venv/ .claude/
KG_REMOTE_ROOTS:
EVALUATOR_ENABLED: yes
EVALUATOR_NAME: evaluator
AGENTS_DIR: .claude/agents
SETTINGS_PATH: .claude/settings.json
EVALUATOR_TOOLS: Read, Grep, Glob
EVALUATOR_MODEL: opus
CRITERIA_ENABLED: yes
CRITERIA_DIR: .criteria
CRITERIA_STRICT_CITATIONS: yes
STOP_HOOK_ENABLED: yes
STOP_REQUIRE_CRITERIA: session
STOP_VERIFY_CMD: sh -n .githooks/pre-commit && sh -n setup-hooks.sh
STOP_VERIFY_TIMEOUT: 20
STOP_ESCAPE_VAR: AGENT_GATE_OFF
STOP_STATE_SUBDIR: agent-gate
GITIGNORE_UNIGNORE: yes
TIER_CHEAP: haiku
TIER_STANDARD: sonnet
TIER_VERDICT: opus
EOF
}

install_into() {  # install_into <repo> [extra args...]
  _r=$1; shift
  ( cd "$_r" && bash "$ROOT/install.sh" --config "$_r/fixture.config.yml" "$@" ) \
    >"$OUT/$(basename "$_r").install.log" 2>&1
  _rc=$?
  [ "$VERBOSE" -eq 1 ] && sed 's/^/      /' "$OUT/$(basename "$_r").install.log"
  return $_rc
}

setup_ready() {  # setup_ready <repo> : install + wire hooks
  install_into "$1" || return 1
  ( cd "$1" && sh ./setup-hooks.sh ) >>"$OUT/$(basename "$1").install.log" 2>&1 || return 1
  return 0
}

say ""
say "default-fail proof suite"
say "  repo    : $ROOT"
say "  scratch : $SCRATCH"
say "  git     : $(git --version)"
say "  shell   : ${SHELL:-unknown}  (running under $( [ -n "${BASH_VERSION:-}" ] && echo "bash $BASH_VERSION" || echo "POSIX sh"))"
say "  uname   : $(uname -s) $(uname -r)"
say ""

# ════════════════════════════════════════════════════════════════════════════════
# P01 — a commit spanning two lanes is REJECTED
# ════════════════════════════════════════════════════════════════════════════════
if wanted P01; then
  R=$(mkfixture p01); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P01 "cross-lane commit rejected" "install failed; see $OUT/$(basename "$R").install.log"
  else
    ( cd "$R"
      echo x > alpha/new.txt; echo y > beta/new.txt
      git add alpha/new.txt beta/new.txt
      git commit -m "spans two lanes" ) >"$OUT/$(basename "$R").out" 2>&1
    RC=$?
    if [ $RC -eq 0 ]; then
      fail P01 "cross-lane commit rejected" "commit SUCCEEDED — the hook did not fire"
    elif contains "$OUT/$(basename "$R").out" "spans 2 lanes"; then
      pass P01 "cross-lane commit rejected"
    else
      fail P01 "cross-lane commit rejected" "blocked, but not with the lane-span message"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P02 — a secret-shaped filename is REJECTED
# ════════════════════════════════════════════════════════════════════════════════
if wanted P02; then
  R=$(mkfixture p02); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P02 "secret-shaped filename rejected" "install failed"
  else
    ( cd "$R"
      echo "TOKEN=abc" > alpha/deploy.key
      git add alpha/deploy.key
      git commit -m "should be refused" ) >"$OUT/$(basename "$R").out" 2>&1
    RC=$?
    if [ $RC -eq 0 ]; then
      fail P02 "secret-shaped filename rejected" "commit SUCCEEDED"
    elif contains "$OUT/$(basename "$R").out" "secret-shaped file"; then
      pass P02 "secret-shaped filename rejected"
    else
      fail P02 "secret-shaped filename rejected" "blocked for the wrong reason"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P03 — a single-lane commit PASSES  (the negative control for P01/P02)
# ════════════════════════════════════════════════════════════════════════════════
if wanted P03; then
  R=$(mkfixture p03); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P03 "single-lane commit passes" "install failed"
  else
    ( cd "$R"
      echo x > alpha/new.txt
      git add alpha/new.txt
      git commit -m "one lane only" ) >"$OUT/$(basename "$R").out" 2>&1
    RC=$?
    if [ $RC -ne 0 ]; then
      fail P03 "single-lane commit passes" "a legitimate commit was BLOCKED (exit $RC)"
    else
      pass P03 "single-lane commit passes"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P04 — the registry blocks a foreign lane
#
# The UNIDENTIFIED case (AGENT_SESSION_ID unset) used to live here, as a documented
# downgrade-to-warning. It is now a refusal, and the whole of that behaviour — the refusal,
# the identified pass, and the human escape — is P35. This proof keeps the property it was
# always really about: an identified session cannot write into someone else's lane.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P04; then
  R=$(mkfixture p04); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P04 "registry blocks a foreign lane" "install failed"
  else
    ( cd "$R"
      printf '| lane-alpha | 2020-01-01T00:00Z | alpha/ | held by someone else |\n' \
        >> notes/AGENT_LANES.md
      git add notes/AGENT_LANES.md && git commit -q -m "register foreign lane" ) >/dev/null 2>&1
    ( cd "$R"
      export AGENT_SESSION_ID=lane-beta
      echo z > alpha/collide.txt && git add alpha/collide.txt
      git commit -m "collide" ) >"$OUT/$(basename "$R").out.block" 2>&1
    RC_BLOCK=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    if [ $RC_BLOCK -eq 0 ]; then
      fail P04 "registry blocks a foreign lane" \
               "the colliding commit SUCCEEDED while identified as another session"
    elif ! contains "$OUT/$(basename "$R").out.block" "LIVE lane owned by another session"; then
      fail P04 "registry blocks a foreign lane" "blocked without the collision message"
    elif ! contains "$OUT/$(basename "$R").out.block" "lane-beta"; then
      fail P04 "registry blocks a foreign lane" \
               "blocked without naming the session that was refused"
    else
      pass P04 "registry blocks a foreign lane (named the owner and the refused session)"
    fi
  fi
fi

# P05 — hooks run inside a worktree (the absolute-hooksPath property)
#
# If core.hooksPath is relative, every worktree is unprotected and nothing says so.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P05; then
  if [ "${GITVER:-0}" -lt 231 ] 2>/dev/null; then
    skip P05 "worktrees inherit the hooks (needs git >= 2.31)"
  else
    R=$(mkfixture p05); mkconfig "$R"
    if ! setup_ready "$R"; then
      fail P05 "worktrees inherit the hooks" "install failed"
    else
      HP=$( cd "$R" && git config --get core.hooksPath )
      # Same absoluteness meaning as install.sh/doctor's is_abs_path (P23): POSIX
      # or drive-letter. This was a THIRD copy of the /*-only predicate, found by
      # the v4 platform audit after the other two were fixed.
      case "$HP" in
        /*|[A-Za-z]:/*|[A-Za-z]:\\*) ABS=1 ;;
        *)  ABS=0 ;;
      esac
      ( cd "$R" && git worktree add -q -b wt-probe .wt HEAD ) >"$OUT/$(basename "$R").out.wt" 2>&1
      ( cd "$R/.wt"
        echo a > alpha/w.txt; echo b > beta/w.txt
        git add alpha/w.txt beta/w.txt
        git commit -m "spans lanes inside a worktree" ) >>"$OUT/$(basename "$R").out.wt" 2>&1
      RC=$?
      ( cd "$R" && git worktree remove --force .wt && git branch -D wt-probe ) >/dev/null 2>&1
      if [ "$ABS" -ne 1 ]; then
        fail P05 "worktrees inherit the hooks" "core.hooksPath is not absolute: '$HP'"
      elif [ $RC -eq 0 ]; then
        fail P05 "worktrees inherit the hooks" "cross-lane commit SUCCEEDED inside the worktree"
      elif contains "$OUT/$(basename "$R").out.wt" "spans 2 lanes"; then
        pass P05 "worktrees inherit the hooks"
      else
        fail P05 "worktrees inherit the hooks" "blocked for the wrong reason"
      fi
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P06 — install.sh is IDEMPOTENT and does not clobber a hand edit
# ════════════════════════════════════════════════════════════════════════════════
if wanted P06; then
  R=$(mkfixture p06); mkconfig "$R"
  if ! install_into "$R"; then
    fail P06 "install idempotent and non-clobbering" "first install failed"
  else
    install_into "$R"; cp "$OUT/$(basename "$R").install.log" "$OUT/$(basename "$R").install2.log"
    # hand-edit a rendered file, re-run WITHOUT --force, confirm the edit survives
    echo "# HAND EDIT — must survive" >> "$R/setup-hooks.sh"
    BEFORE=$(cksum < "$R/setup-hooks.sh")
    install_into "$R"
    AFTER=$(cksum < "$R/setup-hooks.sh")
    if ! contains "$OUT/$(basename "$R").install2.log" "unchanged (ours)"; then
      fail P06 "install idempotent and non-clobbering" "second run did not report 'unchanged (ours)'"
    elif [ "$BEFORE" != "$AFTER" ]; then
      fail P06 "install idempotent and non-clobbering" "a hand edit to setup-hooks.sh was CLOBBERED"
    else
      pass P06 "install idempotent and non-clobbering"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P07 — installing over a FOREIGN pre-commit hook is REFUSED, and writes nothing
# ════════════════════════════════════════════════════════════════════════════════
if wanted P07; then
  R=$(mkfixture p07); mkconfig "$R"
  mkdir -p "$R/.git/hooks"
  printf '#!/bin/sh\n# somebody else lint-staged hook\nexit 0\n' > "$R/.git/hooks/pre-commit"
  chmod +x "$R/.git/hooks/pre-commit"
  FOREIGN_BEFORE=$(cksum < "$R/.git/hooks/pre-commit")
  install_into "$R" --preflight
  RC=$?
  FOREIGN_AFTER=$(cksum < "$R/.git/hooks/pre-commit")
  if [ $RC -eq 0 ]; then
    fail P07 "adopt refuses a repo with a foreign hook" "preflight returned 0 — it did not refuse"
  elif [ "$FOREIGN_BEFORE" != "$FOREIGN_AFTER" ]; then
    fail P07 "adopt refuses a repo with a foreign hook" "the foreign hook was MODIFIED"
  elif [ -d "$R/.githooks" ]; then
    fail P07 "adopt refuses a repo with a foreign hook" ".githooks/ was created despite the refusal"
  elif contains "$OUT/$(basename "$R").install.log" "REFUSED"; then
    pass P07 "adopt refuses a repo with a foreign hook"
  else
    fail P07 "adopt refuses a repo with a foreign hook" "non-zero exit without a named refusal"
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P08 — the evaluator has NO write capability, and the installer FAILS if given one
#
# Negative-tested: a check that has never failed has not been shown to work.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P08; then
  R=$(mkfixture p08); mkconfig "$R"
  if ! install_into "$R"; then
    fail P08 "evaluator is read-only (negative-tested)" "install failed"
  else
    TOOLS=$(grep -E '^tools:' "$R/.claude/agents/evaluator.md" 2>/dev/null)
    BAD=$(printf '%s' "$TOOLS" | grep -ciE 'write|edit|bash|task|notebook')
    # now corrupt the config and confirm the installer's own verify FAILS
    sed -i.bak 's/^EVALUATOR_TOOLS:.*/EVALUATOR_TOOLS: Read, Grep, Glob, Write/' "$R/fixture.config.yml"
    rm -f "$R/.claude/agents/evaluator.md"
    install_into "$R"
    if [ "$TOOLS" != "tools: Read, Grep, Glob" ]; then
      fail P08 "evaluator is read-only (negative-tested)" "frontmatter reads '$TOOLS'"
    elif [ "$BAD" -ne 0 ]; then
      fail P08 "evaluator is read-only (negative-tested)" "a write-capable tool is declared"
    elif contains "$OUT/$(basename "$R").install.log" "NO write capability"; then
      pass P08 "evaluator is read-only (negative-tested)"
    else
      fail P08 "evaluator is read-only (negative-tested)" \
               "installer did NOT fail when given a write-capable evaluator"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P09 — a criterion with no evidence stays FAIL; a resolving citation flips it
#
# All three ways of claiming without proving are tested, because each has its own
# rejection path and a checker that catches one is routinely assumed to catch all.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P09; then
  R=$(mkfixture p09); mkconfig "$R"
  if ! install_into "$R"; then
    fail P09 "unproven criterion stays FAIL; citation flips it" "install failed"
  else
    C="$R/.criteria"
    ( cd "$R" && sh "$C/check.sh" new probe "prove the contract" ) >/dev/null 2>&1
    ( cd "$R" && sh "$C/check.sh" check ) >"$OUT/$(basename "$R").out.scaffold" 2>&1
    RC_SCAFFOLD=$?
    L="$C/lanes/probe.md"
    # (a) status pass, evidence empty
    cat > "$L" <<'EOF'
# criteria: probe
state: open
task: probe

[criterion]
id: c-empty
statement: Something that must be true.
status: pass
evidence:
verified_by: me
timestamp: 2020-01-01T00:00:00Z
EOF
    ( cd "$R" && sh "$C/check.sh" check ) >"$OUT/$(basename "$R").out.empty" 2>&1; RC_EMPTY=$?
    # (b) assertion phrase instead of a citation
    sed -i.bak 's/^evidence:$/evidence: No problems found/' "$L"
    ( cd "$R" && sh "$C/check.sh" check ) >"$OUT/$(basename "$R").out.assert" 2>&1; RC_ASSERT=$?
    # (c) a citation that does not resolve
    sed -i.bak 's|^evidence:.*|evidence: alpha/does_not_exist.txt:412|' "$L"
    ( cd "$R" && sh "$C/check.sh" check ) >"$OUT/$(basename "$R").out.fake" 2>&1; RC_FAKE=$?
    # (d) a citation that DOES resolve
    sed -i.bak 's|^evidence:.*|evidence: alpha/one.txt:1|' "$L"
    ( cd "$R" && sh "$C/check.sh" check ) >"$OUT/$(basename "$R").out.good" 2>&1; RC_GOOD=$?
    rm -f "$L.bak"
    if [ $RC_SCAFFOLD -eq 0 ]; then
      fail P09 "unproven criterion stays FAIL; citation flips it" "a scaffolded criterion passed"
    elif [ $RC_EMPTY -eq 0 ]; then
      fail P09 "unproven criterion stays FAIL; citation flips it" "'status: pass' + empty evidence PASSED"
    elif [ $RC_ASSERT -eq 0 ]; then
      fail P09 "unproven criterion stays FAIL; citation flips it" "'No problems found' PASSED"
    elif [ $RC_FAKE -eq 0 ]; then
      fail P09 "unproven criterion stays FAIL; citation flips it" "a non-resolving citation PASSED"
    elif [ $RC_GOOD -ne 0 ]; then
      fail P09 "unproven criterion stays FAIL; citation flips it" \
               "a RESOLVING citation still failed — the checker cannot be satisfied"
    elif contains "$OUT/$(basename "$R").out.assert" "assertion" && contains "$OUT/$(basename "$R").out.fake" "does not resolve"; then
      pass P09 "unproven criterion stays FAIL; citation flips it"
    else
      fail P09 "unproven criterion stays FAIL; citation flips it" \
               "right verdicts, but the reasons given were not specific"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P10 — the Stop hook BLOCKS while unproven, RELEASES when proven, writes nothing
# ════════════════════════════════════════════════════════════════════════════════
if wanted P10; then
  R=$(mkfixture p10); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P10 "stop-gate blocks, releases, writes nothing" "install failed"
  else
    C="$R/.criteria"
    ( cd "$R" && sh "$C/check.sh" new probe "prove the gate" ) >/dev/null 2>&1
    BEFORE=$( cd "$R" && git status --porcelain | sort )
    HEAD_BEFORE=$( cd "$R" && git rev-parse HEAD )
    ( cd "$R" && printf '{}' | sh "$C/stop-gate.sh" ) >"$OUT/$(basename "$R").out.block" 2>&1; RC_BLOCK=$?
    AFTER=$( cd "$R" && git status --porcelain | sort )
    HEAD_AFTER=$( cd "$R" && git rev-parse HEAD )
    # prove it, then re-run
    sed -i.bak -e 's/^status: fail/status: pass/' \
               -e 's|^evidence:$|evidence: alpha/one.txt:1|' \
               -e 's/^verified_by:$/verified_by: proof suite/' \
               -e 's/^timestamp:$/timestamp: 2020-01-01T00:00:00Z/' "$C/lanes/probe.md"
    rm -f "$C/lanes/probe.md.bak"
    ( cd "$R" && printf '{}' | sh "$C/stop-gate.sh" ) >"$OUT/$(basename "$R").out.release" 2>&1; RC_REL=$?
    if [ $RC_BLOCK -ne 2 ]; then
      fail P10 "stop-gate blocks, releases, writes nothing" \
               "expected exit 2 while unproven, got $RC_BLOCK"
    elif ! contains "$OUT/$(basename "$R").out.block" "probe"; then
      fail P10 "stop-gate blocks, releases, writes nothing" \
               "blocked without naming the unproven lane/criterion"
    elif [ "$BEFORE" != "$AFTER" ] || [ "$HEAD_BEFORE" != "$HEAD_AFTER" ]; then
      fail P10 "stop-gate blocks, releases, writes nothing" "the block changed the working tree or HEAD"
    elif [ $RC_REL -ne 0 ]; then
      fail P10 "stop-gate blocks, releases, writes nothing" \
               "still blocking (exit $RC_REL) after every criterion was cited"
    else
      pass P10 "stop-gate blocks, releases, writes nothing"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P11 — the Stop hook FAILS OPEN when its own checker is missing
#
# A gate that can trap a session is worse than no gate. Exit 3 is a non-blocking error:
# not 0 (silently fine) and not 2 (blocked by its own breakage).
# ════════════════════════════════════════════════════════════════════════════════
if wanted P11; then
  R=$(mkfixture p11); mkconfig "$R"
  if ! install_into "$R"; then
    fail P11 "stop-gate fails OPEN when broken" "install failed"
  else
    C="$R/.criteria"
    mv "$C/check.sh" "$SCRATCH/check.sh.away"
    ( cd "$R" && printf '{}' | sh "$C/stop-gate.sh" ) >"$OUT/$(basename "$R").out.open" 2>&1; RC=$?
    mv "$SCRATCH/check.sh.away" "$C/check.sh"
    if [ $RC -eq 3 ] && contains "$OUT/$(basename "$R").out.open" "failing OPEN"; then
      pass P11 "stop-gate fails OPEN when broken"
    elif [ $RC -eq 0 ]; then
      fail P11 "stop-gate fails OPEN when broken" "exit 0 — a broken gate reported success"
    elif [ $RC -eq 2 ]; then
      fail P11 "stop-gate fails OPEN when broken" "exit 2 — a broken gate TRAPPED the session"
    else
      fail P11 "stop-gate fails OPEN when broken" "expected exit 3, got $RC"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P12 — the documented escape releases an UNPROVEN contract, and logs it
# ════════════════════════════════════════════════════════════════════════════════
if wanted P12; then
  R=$(mkfixture p12); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P12 "escape releases and is logged" "install failed"
  else
    C="$R/.criteria"
    ( cd "$R" && sh "$C/check.sh" new probe "prove the escape" ) >/dev/null 2>&1
    ( cd "$R" && sh "$C/check.sh" check ) >/dev/null 2>&1; RC_UNPROVEN=$?
    TREE_BEFORE=$( cd "$R" && git status --porcelain | sort )
    ( cd "$R" && AGENT_GATE_OFF=1 sh "$C/stop-gate.sh" </dev/null ) >"$OUT/$(basename "$R").out.esc" 2>&1; RC=$?
    TREE_AFTER=$( cd "$R" && git status --porcelain | sort )
    LOG="$R/.git/agent-gate/escapes.log"
    LINES=$( [ -f "$LOG" ] && wc -l < "$LOG" | tr -d ' ' || echo 0 )
    if [ $RC_UNPROVEN -eq 0 ]; then
      fail P12 "escape releases and is logged" "the contract was already proven; escape proves nothing"
    elif [ $RC -ne 0 ]; then
      fail P12 "escape releases and is logged" "escape did not release (exit $RC)"
    elif [ "$LINES" != "1" ]; then
      fail P12 "escape releases and is logged" "expected exactly 1 log line, found $LINES"
    elif ! grep -q 'AGENT_GATE_OFF=1' "$LOG"; then
      fail P12 "escape releases and is logged" "log line does not record the variable and value"
    elif [ "$TREE_BEFORE" != "$TREE_AFTER" ]; then
      fail P12 "escape releases and is logged" "the escape changed the working tree"
    else
      pass P12 "escape releases and is logged"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P13 — `git commit --amend` is refused
#
# TWO LEGS, because the guard has two and only one of them is portable:
#
#   leg A  `git commit --amend -m "..."`  carries NO git-native signal — it looks
#          byte-identical to an ordinary commit from inside a hook. Only the argv
#          detector in pre-commit.tmpl catches it, and that reads /proc/$PPID.
#   leg B  `git commit --amend --no-edit` REUSES the message, so git tells
#          prepare-commit-msg about it ($2=commit, $3=HEAD). Pure git, portable.
#
# Leg B is asserted on every platform. Leg A is asserted where /proc/$PPID/cmdline
# is readable, and where it is NOT the proof asserts the DOCUMENTED DEGRADATION
# instead — that leg A gets through — rather than passing as if the guard were
# whole. Measured under Git Bash/MSYS: a hook's $PPID is 1 and /proc/1 does not
# exist, so the argv detector is inert there. See LIMITS.md's platform table.
# Asserting both directions is deliberate: if leg A ever starts blocking without
# /proc, LIMITS.md is wrong and this proof says so instead of quietly improving.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P13; then
  R=$(mkfixture p13); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P13 "amend is refused" "install failed"
  else
    ( cd "$R"
      echo q > alpha/amendable.txt && git add alpha/amendable.txt
      git commit -q -m "base for amend" ) >/dev/null 2>&1
    P13A="$OUT/$(basename "$R").out.amend"    # leg A — argv detector
    P13B="$OUT/$(basename "$R").out.amend2"   # leg B — git's own signal
    ( cd "$R" && git commit --amend -m "amended message" ) >"$P13A" 2>&1; RC_A=$?
    ( cd "$R" && git commit --amend --no-edit ) >"$P13B" 2>&1; RC_B=$?
    # Is the argv detector CAPABLE here? Measure it in the position that matters —
    # inside a hook git itself invoked — not in this shell. Running the check here
    # gives the wrong answer under MSYS: /proc exists and exposes MSYS processes, so
    # this shell's own $PPID resolves fine, while a hook's parent (native git.exe)
    # appears as $PPID=1 with no /proc entry at all. Throwaway repo, own hooksPath,
    # one commit; the probe hook records its verdict and always exits 0.
    P13P="$SCRATCH/p13probe"
    rm -rf "$P13P"; mkdir -p "$P13P/hooks"
    cat > "$P13P/hooks/pre-commit" <<EOF
#!/bin/sh
if [ -r "/proc/\$PPID/cmdline" ] && [ "\$(cat "/proc/\$PPID/comm" 2>/dev/null)" = git ]; then
  echo live > "$P13P/verdict"
else
  echo inert > "$P13P/verdict"
fi
exit 0
EOF
    chmod +x "$P13P/hooks/pre-commit"
    ( cd "$P13P" && git init -q . \
        && git config user.email p13@probe.invalid && git config user.name p13probe \
        && git config core.hooksPath "$P13P/hooks" \
        && echo x > f && git add f && git commit -q -m probe ) >/dev/null 2>&1
    P13_ARGV=$(cat "$P13P/verdict" 2>/dev/null) || P13_ARGV=""
    [ -n "$P13_ARGV" ] || P13_ARGV=unmeasured
    if [ $RC_B -eq 0 ]; then
      fail P13 "amend is refused" \
               "the message-REUSING amend (\`--amend --no-edit\`) SUCCEEDED — prepare-commit-msg is not firing"
    elif ! grep -qiE 'amend' "$P13B"; then
      fail P13 "amend is refused" "\`--amend --no-edit\` was blocked, but not with an amend message"
    elif [ "$P13_ARGV" = live ]; then
      if [ $RC_A -eq 0 ]; then
        fail P13 "amend is refused" \
                 "/proc is readable but \`git commit --amend -m\` SUCCEEDED — the argv detector is dead"
      elif ! grep -qiE 'amend' "$P13A"; then
        fail P13 "amend is refused" "\`--amend -m\` was blocked, but not with an amend message"
      else
        pass P13 "amend is refused (both legs: argv detector and prepare-commit-msg)"
      fi
    else
      if [ $RC_A -ne 0 ]; then
        fail P13 "amend is refused" \
                 "no readable /proc/\$PPID, yet \`--amend -m\` was blocked — LIMITS.md's platform row is now wrong"
      else
        pass P13 "amend is refused via git's own signal; argv leg INERT here (no /proc/\$PPID) so \`--amend -m\` gets through — LIMITS.md"
      fi
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P14 — rendered output contains no unresolved {{TEMPLATE}} variables
# ════════════════════════════════════════════════════════════════════════════════
if wanted P14; then
  R=$(mkfixture p14); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P14 "no unresolved template variables in rendered output" "install failed"
  else
    LEFT=$(grep -rlE '\{\{[A-Z_]+\}\}' "$R/.githooks" "$R/setup-hooks.sh" \
             "$R/.criteria" "$R/.claude" "$R/notes" 2>/dev/null | sed "s|$R/||")
    if [ -n "$LEFT" ]; then
      fail P14 "no unresolved template variables in rendered output" \
               "unrendered placeholders in: $(printf '%s' "$LEFT" | tr '\n' ' ')"
    else
      pass P14 "no unresolved template variables in rendered output"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P15 — the knowledge-graph scanner is DETERMINISTIC  (skipped without python3)
# ════════════════════════════════════════════════════════════════════════════════
if wanted P15; then
  # The functional test defeats the Windows App Execution Alias: a stub python3.exe
  # that `command -v` finds and that then exits non-zero pointing at the Store —
  # which turned this skip into a false FAIL on stock Windows.
  if ! command -v python3 >/dev/null 2>&1 || ! python3 -c pass >/dev/null 2>&1; then
    skip P15 "knowledge-graph scan is deterministic (needs python3)"
  else
    R=$(mkfixture p15); mkconfig "$R"
    sed -i.bak 's/^KG_ENABLED: no/KG_ENABLED: yes/' "$R/fixture.config.yml"
    if ! setup_ready "$R"; then
      fail P15 "knowledge-graph scan is deterministic" "install failed"
    else
      ( cd "$R" && python3 .kg/scan.py --out "$OUT/kgA" --quiet ) >"$OUT/kg.log" 2>&1
      RC_A=$?
      ( cd "$R" && python3 .kg/scan.py --out "$OUT/kgB" --quiet ) >>"$OUT/kg.log" 2>&1
      RC_B=$?
      if [ $RC_A -ne 0 ] || [ $RC_B -ne 0 ]; then
        fail P15 "knowledge-graph scan is deterministic" "scan.py exited non-zero; see $OUT/kg.log"
      elif ! cmp -s "$OUT/kgA/nodes.jsonl" "$OUT/kgB/nodes.jsonl"; then
        fail P15 "knowledge-graph scan is deterministic" "nodes.jsonl differs between two scans"
      elif ! cmp -s "$OUT/kgA/edges.jsonl" "$OUT/kgB/edges.jsonl"; then
        fail P15 "knowledge-graph scan is deterministic" "edges.jsonl differs between two scans"
      else
        pass P15 "knowledge-graph scan is deterministic"
      fi
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P16 — an EMPTY config value DISABLES its check instead of widening it
#
# Regression proof. An empty value used to be substituted straight into an awk regex
# literal, producing `//`, which matches every line: empty ALWAYS_BLOCK blocked every
# commit, empty BULK_ALLOW_* let every bulk file through. The config and ADOPT.md both
# documented empty as "disables the check". Found by adopting into a real OSS project.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P16; then
  R=$(mkfixture p16); mkconfig "$R"
  sed -i.bak -e 's|^BULK_LANE:.*|BULK_LANE:|' \
             -e 's|^BULK_ALLOW_MD:.*|BULK_ALLOW_MD:|' \
             -e 's|^BULK_ALLOW_LOGS:.*|BULK_ALLOW_LOGS:|' \
             -e 's|^ALWAYS_BLOCK:.*|ALWAYS_BLOCK:|' \
             -e 's|^PROTECTED_FROM_DELETION:.*|PROTECTED_FROM_DELETION:|' "$R/fixture.config.yml"
  rm -f "$R/fixture.config.yml.bak"
  if ! setup_ready "$R"; then
    fail P16 "empty config values disable, never widen" "install failed"
  else
    # an ordinary single-lane commit must go through
    ( cd "$R" && echo x > alpha/ok.txt && git add alpha/ok.txt \
        && git commit -m "ordinary commit" ) >"$OUT/p16.ok" 2>&1
    RC_OK=$?
    # a deletion must go through (the deletion guard is disabled)
    ( cd "$R" && git rm -q gamma/one.txt && git commit -m "delete" ) >"$OUT/p16.del" 2>&1
    RC_DEL=$?
    # but the lane rule must STILL fire
    ( cd "$R" && echo y > alpha/x.txt && echo z > beta/x.txt \
        && git add alpha/x.txt beta/x.txt && git commit -m "two lanes" ) >"$OUT/p16.lane" 2>&1
    RC_LANE=$?
    if [ $RC_OK -ne 0 ]; then
      fail P16 "empty config values disable, never widen" \
               "an ordinary commit was BLOCKED — an empty value widened a rule to match everything"
    elif [ $RC_DEL -ne 0 ]; then
      fail P16 "empty config values disable, never widen" \
               "a deletion was BLOCKED with PROTECTED_FROM_DELETION empty"
    elif [ $RC_LANE -eq 0 ]; then
      fail P16 "empty config values disable, never widen" \
               "the lane rule stopped firing — disabling went too far"
    elif contains "$OUT/p16.lane" "spans 2 lanes"; then
      pass P16 "empty config values disable, never widen"
    else
      fail P16 "empty config values disable, never widen" "lane commit blocked for the wrong reason"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P17 — a repo that DECLARES a hook manager it has not installed is REFUSED
#
# Regression proof. .pre-commit-config.yaml (or husky, or lefthook) writes .git/hooks/
# only when its install command is run, so a clean .git/hooks proves nothing in a fresh
# clone. Setting core.hooksPath then silently shadows those hooks for every contributor.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P17; then
  for DECL in .pre-commit-config.yaml lefthook.yml; do
    R=$(mkfixture "p17-$(printf '%s' "$DECL" | tr -d '.')"); mkconfig "$R"
    printf 'repos: []\n' > "$R/$DECL"
    install_into "$R" --preflight
    RC=$?
    if [ $RC -eq 0 ]; then
      fail P17 "declared-but-uninstalled hook manager is refused" "$DECL did not trigger a refusal"
      break
    elif [ -d "$R/.githooks" ]; then
      fail P17 "declared-but-uninstalled hook manager is refused" "$DECL: wrote .githooks/ anyway"
      break
    elif ! contains "$OUT/$(basename "$R").install.log" "declares a hook manager"; then
      fail P17 "declared-but-uninstalled hook manager is refused" "$DECL: refused without naming the reason"
      break
    fi
    # and the documented override must let it through
    install_into "$R" --preflight --allow-declared-hooks
    if [ $? -ne 0 ]; then
      fail P17 "declared-but-uninstalled hook manager is refused" \
               "$DECL: --allow-declared-hooks did not override the refusal"
      break
    fi
    LAST_OK=$DECL
  done
  [ "${LAST_OK:-}" = "lefthook.yml" ] && pass P17 "declared-but-uninstalled hook manager is refused"
fi

# ════════════════════════════════════════════════════════════════════════════════
# P18 — doctor.sh reports HEALTHY on a live gate, and RED when the gate is inert
#
# Both directions in one proof, because the whole point of doctor.sh is to catch the
# case where every file is correct and no hook runs. A doctor that only ever says
# HEALTHY is the default-pass bug wearing a diagnostic's clothes.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P18; then
  R=$(mkfixture p18); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P18 "doctor detects a live gate, and an inert one" "install failed"
  elif [ ! -f "$R/doctor.sh" ]; then
    fail P18 "doctor detects a live gate, and an inert one" "install did not render doctor.sh"
  else
    # (a) wired: must be HEALTHY, exit 0
    ( cd "$R" && sh ./doctor.sh ) >"$OUT/p18.ok" 2>&1; RC_OK=$?
    TREE_BEFORE=$( cd "$R" && git status --porcelain | sort )
    HEAD_BEFORE=$( cd "$R" && git rev-parse HEAD )
    # (b) MUTATION: simulate a fresh clone — hook files present, wiring absent
    ( cd "$R" && git config --unset core.hooksPath ) >/dev/null 2>&1
    ( cd "$R" && sh ./doctor.sh ) >"$OUT/p18.unset" 2>&1; RC_UNSET=$?
    # (c) MUTATION: wiring present, exec bit gone (the drvfs case git ignores silently).
    # On NTFS/MSYS `chmod -x` is a silent no-op and `[ -x ]` answers from the shebang,
    # so the mutation cannot be STAGED there — verify it landed and mark the leg
    # untestable rather than failing a working tree for a mutation that never applied.
    ( cd "$R" && sh ./setup-hooks.sh ) >/dev/null 2>&1
    chmod -x "$R/.githooks/pre-commit"
    if [ -x "$R/.githooks/pre-commit" ]; then
      RC_NOEXEC=neverran
      say "                  (P18 leg c: chmod -x is a no-op on this filesystem — exec-bit mutation untestable here, tested on ext4 in CI/WSL)"
    else
      ( cd "$R" && sh ./doctor.sh ) >"$OUT/p18.noexec" 2>&1; RC_NOEXEC=$?
      chmod +x "$R/.githooks/pre-commit"
    fi
    TREE_AFTER=$( cd "$R" && git status --porcelain | sort )
    HEAD_AFTER=$( cd "$R" && git rev-parse HEAD )

    if [ $RC_OK -ne 0 ]; then
      fail P18 "doctor detects a live gate, and an inert one" \
               "doctor exited $RC_OK on a correctly wired repo"
    elif ! contains "$OUT/p18.ok" "HEALTHY"; then
      fail P18 "doctor detects a live gate, and an inert one" "no HEALTHY verdict when wired"
    elif ! contains "$OUT/p18.ok" "a real commit triggers the hook"; then
      fail P18 "doctor detects a live gate, and an inert one" \
               "doctor passed without ever attempting the commit probe"
    elif [ $RC_UNSET -eq 0 ]; then
      fail P18 "doctor detects a live gate, and an inert one" \
               "core.hooksPath unset and doctor still exited 0 — it cannot detect an inert gate"
    elif ! contains "$OUT/p18.unset" "THE PROBE COMMIT SUCCEEDED"; then
      fail P18 "doctor detects a live gate, and an inert one" \
               "doctor went red with hooksPath unset, but not because the probe commit went through"
    elif [ "$RC_NOEXEC" != neverran ] && [ "$RC_NOEXEC" -eq 0 ]; then
      fail P18 "doctor detects a live gate, and an inert one" \
               "a non-executable hook (which git skips SILENTLY) was reported healthy"
    elif [ "$TREE_BEFORE" != "$TREE_AFTER" ] || [ "$HEAD_BEFORE" != "$HEAD_AFTER" ]; then
      fail P18 "doctor detects a live gate, and an inert one" \
               "doctor changed the working tree or HEAD — the probe must be non-destructive"
    elif [ -n "$( cd "$R" && git worktree list | tail -n +2 )" ]; then
      fail P18 "doctor detects a live gate, and an inert one" "doctor left a probe worktree behind"
    else
      pass P18 "doctor detects a live gate, and an inert one"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P19 — the orchestrator layer resolves from an ARBITRARY subpath
#
# START-HERE.md is meant to be copied into someone else's repo at a path this project
# cannot predict. If it carries an absolute path, or names a sibling file that is not
# actually shipped, it breaks on contact and the first stranger is the one who finds out.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P19; then
  R=$(mkfixture p19)
  DEEP="$R/vendor/third_party/agent tooling/default-fail"
  mkdir -p "$DEEP"
  ( cd "$ROOT" && tar cf - START-HERE.md METHOD.md EFFICIENCY.md README.md ADOPT.md LIMITS.md \
       templates/RUN_LOG.md templates/task-prompt.md ) | ( cd "$DEEP" && tar xf - )
  ABS=$(grep -nE '(/mnt/|/home/[a-z]|/Users/|[A-Z]:\\)' "$DEEP/START-HERE.md" "$DEEP/METHOD.md" \
          "$DEEP/EFFICIENCY.md" "$DEEP/templates/RUN_LOG.md" "$DEEP/templates/task-prompt.md" 2>/dev/null)
  # every relative doc START-HERE names must exist next to it
  MISSING=""
  for f in $(grep -oE '`[A-Za-z0-9_/.-]+\.md`' "$DEEP/START-HERE.md" | tr -d '`' | sort -u); do
    case "$f" in RUN_LOG.md) continue ;; esac   # created in the target repo, not shipped
    [ -e "$DEEP/$f" ] || MISSING="$MISSING $f"
  done
  LINES=$(wc -l < "$ROOT/START-HERE.md" | tr -d ' ')
  if [ -n "$ABS" ]; then
    fail P19 "orchestrator layer works from any subpath" \
             "absolute path in a doc meant to be copied anywhere: $(printf '%s' "$ABS" | head -1)"
  elif [ -n "$MISSING" ]; then
    fail P19 "orchestrator layer works from any subpath" \
             "START-HERE.md names files that are not shipped beside it:$MISSING"
  elif [ "$LINES" -gt 80 ]; then
    fail P19 "orchestrator layer works from any subpath" \
             "START-HERE.md is $LINES lines; the stated limit is 80 and a long entry file gets half-ignored"
  else
    pass P19 "orchestrator layer works from any subpath"
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P20 — ADVISORY mode depends on NOTHING install.sh creates
#
# The whole point of advisory mode is that it works the instant the folder is copied in.
# If any advisory instruction points at .criteria/, doctor.sh or .githooks/ — all of which
# only exist after install.sh — then advisory mode is quietly broken and the failure is a
# stranger following an instruction into a file that is not there.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P20; then
  R=$(mkfixture p20)
  DEEP="$R/tools/default-fail"; mkdir -p "$DEEP"
  ( cd "$ROOT" && tar cf - START-HERE.md METHOD.md EFFICIENCY.md templates/RUN_LOG.md \
       templates/task-prompt.md ) | ( cd "$DEEP" && tar xf - )
  # Section 2 of START-HERE is the advisory start path; the RUN_LOG template it copies must ship.
  BAD=""
  [ -f "$DEEP/templates/RUN_LOG.md" ] || BAD="$BAD templates/RUN_LOG.md"
  [ -f "$DEEP/METHOD.md" ]            || BAD="$BAD METHOD.md"
  # METHOD.md must be followable with no installed artifacts: it may MENTION the enforced
  # tooling, but must not make an unconditional instruction out of it.
  UNGUARDED=$(grep -nE '^[-*0-9]+\.? *(Run|run) `?(sh )?(\.criteria|doctor\.sh|\./doctor)' \
                "$DEEP/METHOD.md" 2>/dev/null)
  # and the advisory criteria template must not live under .criteria/
  TMPL_OK=1
  grep -q 'ADVISORY' "$DEEP/templates/RUN_LOG.md" || TMPL_OK=0
  if [ -n "$BAD" ]; then
    fail P20 "advisory mode needs nothing install.sh creates" "not shipped:$BAD"
  elif [ -n "$UNGUARDED" ]; then
    fail P20 "advisory mode needs nothing install.sh creates" \
             "METHOD.md issues an unconditional instruction to run installed-only tooling: $UNGUARDED"
  elif [ "$TMPL_OK" -ne 1 ]; then
    fail P20 "advisory mode needs nothing install.sh creates" \
             "RUN_LOG.md template does not distinguish advisory from enforced"
  elif [ -n "$(cd "$R" && git status --porcelain | grep -v '^?? tools/')" ]; then
    fail P20 "advisory mode needs nothing install.sh creates" \
             "copying the folder in modified tracked files outside its own directory"
  else
    pass P20 "advisory mode needs nothing install.sh creates"
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P21 — the advisory criteria block and the ENFORCED checker agree
#
# RUN_LOG.md carries criteria in advisory mode, where nothing checks them. That format is
# only worth having if it is the SAME format the mechanical checker enforces after install
# — otherwise moving from advisory to enforced silently invalidates everything written so
# far. So: take the block straight out of the shipped template, and run check.sh on it.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P21; then
  R=$(mkfixture p21); mkconfig "$R"
  if ! install_into "$R"; then
    fail P21 "advisory criteria format is accepted by the enforced checker" "install failed"
  else
    C="$R/.criteria"
    # lift the criterion block verbatim out of the shipped RUN_LOG template
    awk '/^\[criterion\]/,/^timestamp:/' "$ROOT/templates/RUN_LOG.md" > "$OUT/p21.block"
    { printf '# criteria: p21\nstate: open\ntask: lifted from the RUN_LOG template\n\n'
      sed -e 's|<short-slug>|probe|' \
          -e 's|<what must be true, phrased so it could be falsified>|Something falsifiable.|' \
          "$OUT/p21.block"
    } > "$C/lanes/p21.md"
    ( cd "$R" && sh "$C/check.sh" check ) >"$OUT/p21.fail" 2>&1; RC_FAIL=$?
    # now cite something that resolves, exactly as METHOD.md instructs
    sed -i.bak -e 's|^status: fail|status: pass|' \
               -e 's|^evidence:$|evidence: alpha/one.txt:1|' \
               -e 's|^verified_by:$|verified_by: proof suite|' \
               -e 's|^timestamp:$|timestamp: 2020-01-01T00:00:00Z|' "$C/lanes/p21.md"
    rm -f "$C/lanes/p21.md.bak"
    ( cd "$R" && sh "$C/check.sh" check ) >"$OUT/p21.pass" 2>&1; RC_PASS=$?
    if ! grep -q 'status: fail' "$OUT/p21.block"; then
      fail P21 "advisory criteria format is accepted by the enforced checker" \
               "the shipped RUN_LOG template does not default its criteria to fail"
    elif [ $RC_FAIL -eq 0 ]; then
      fail P21 "advisory criteria format is accepted by the enforced checker" \
               "the template's uncited criterion PASSED the checker"
    elif [ $RC_PASS -ne 0 ]; then
      fail P21 "advisory criteria format is accepted by the enforced checker" \
               "the same block with a resolving citation still failed — the two formats disagree"
    else
      pass P21 "advisory criteria format is accepted by the enforced checker"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P22 — every documented substitution has a placeholder to substitute INTO
#
# install.sh's own verify stage checks for UNRESOLVED template variables: a `{{FOO}}`
# left in a rendered file. That check is presence-shaped, and it cannot see the opposite
# defect — a substitution declared for a placeholder that no template contains. There is
# nothing left over, so the check passes cleanly while the config key does nothing and
# every install silently inherits whatever the template hardcoded instead.
#
# That is exactly what happened to KG_PATH_ROOTS_RE (FINDINGS.md; fixed in D5). This
# proof is the check that would have caught it, in both directions:
#
#   forward   a declared substitution whose placeholder appears in NO template it renders
#   reverse   a placeholder present in a template that NOTHING substitutes
#
# Static — no fixture, no install. It reads install.sh and templates/ directly.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P22; then
  IN="$ROOT/install.sh"
  # Two substitution groups with DIFFERENT target sets. Conflating them would make the
  # proof pass for the wrong reason: a KG-only variable is legitimately absent from the
  # hook templates, and a hook variable is legitimately absent from the KG templates.
  #   global — built into the sed script file, applied by render() to every non-kg template
  #   kg     — inline `-e` on the templates/kg/*.tmpl copy loop only
  GLOBAL_SUBS=$(grep -o "printf 's#{{[A-Z_][A-Z_0-9]*}}#" "$IN" | sed 's/.*{{//; s/}}#//' | sort -u)
  KG_SUBS=$(grep -o -- '-e "s#{{[A-Z_][A-Z_0-9]*}}#' "$IN" | sed 's/.*{{//; s/}}#//' | sort -u)

  # Non-kg templates receive the global sed script; kg templates do not.
  GLOBAL_TMPL=$(find "$ROOT/templates" -name '*.tmpl' ! -path '*/kg/*' | sort)
  KG_TMPL=$(find "$ROOT/templates/kg" -name '*.tmpl' 2>/dev/null | sort)

  P22_ORPHAN=""      # declared, but nothing to substitute into
  P22_UNSUB=""       # present in a template, but nothing substitutes it
  P22_COUNTED=0

  # A placeholder named only in a COMMENT is not a substitution site — sed will rewrite
  # the comment and the code keeps its hardcoded value. The first version of this proof
  # counted comments and stayed green under the exact mutation it exists to catch: the
  # note above the KG regex says "install.sh substituted {{KG_PATH_ROOTS_RE}}", which
  # looked like a live site. Code templates therefore have comment lines stripped first.
  # Markdown and JSON templates are read whole — `#` starts a heading there, not a comment.
  p22_live() {  # p22_live <var> <file>...
    _v=$1; shift
    for _f in "$@"; do
      case "$_f" in
        *.md.tmpl|*.json.tmpl) cat "$_f" ;;
        *)                     grep -v '^[[:space:]]*#' "$_f" ;;
      esac | grep -q "{{$_v}}" && return 0
    done
    return 1
  }

  # Three substitutions are comment-only ON PURPOSE, and the list is written out rather
  # than the check being weakened to accommodate them:
  #   BULK_ALLOW_MD, BULK_ALLOW_LOGS  the functional forms are {{BULK_ALLOW_MD_RULE}} and
  #                                   {{BULK_ALLOW_LOGS_RULE}}, both live in pre-commit.tmpl.
  #                                   The bare names render the operator's configured value
  #                                   into an explanatory comment in the generated hook.
  #   PLAYBOOK_PATH                   comment-only in the hook templates, but LIVE in
  #                                   templates/kg/scan.py.tmpl, where it is declared again.
  # Anything else that is comment-only is a dead config key and fails.
  P22_DOC_ONLY="BULK_ALLOW_MD BULK_ALLOW_LOGS PLAYBOOK_PATH"
  # case-match, not a for-loop: the loops below run under newline-only IFS and a
  # space-separated list would no longer split there.
  p22_doc_ok() { case " $P22_DOC_ONLY " in *" $1 "*) return 0 ;; esac; return 1; }

  # Newline-only IFS while the template lists expand: a checkout under a path with a
  # space ("space dir/default-fail") word-split every template path, grep matched
  # nothing, and all 37 substitutions reported (absent) on a clean tree.
  _P22IFS=$IFS; IFS='
'
  for v in $GLOBAL_SUBS; do
    P22_COUNTED=$((P22_COUNTED+1))
    if grep -l "{{$v}}" $GLOBAL_TMPL >/dev/null 2>&1; then
      # present somewhere; now insist it is a real substitution site, not prose
      p22_live "$v" $GLOBAL_TMPL || p22_doc_ok "$v" \
        || P22_ORPHAN="$P22_ORPHAN $v(global:comment-only)"
    else
      P22_ORPHAN="$P22_ORPHAN $v(global:absent)"
    fi
  done
  for v in $KG_SUBS; do
    P22_COUNTED=$((P22_COUNTED+1))
    [ -n "$KG_TMPL" ] || continue
    if grep -l "{{$v}}" $KG_TMPL >/dev/null 2>&1; then
      p22_live "$v" $KG_TMPL || P22_ORPHAN="$P22_ORPHAN $v(kg:comment-only)"
    else
      P22_ORPHAN="$P22_ORPHAN $v(kg:absent)"
    fi
  done
  IFS=$_P22IFS

  # Reverse direction. SECRET_AWK is not an `s#` substitution — it is a file INSERT
  # (`/{{SECRET_AWK}}/r`) followed by a delete. Accept it only if that line is really
  # there; an exemption that is not re-verified is how the next one of these hides.
  for v in $(grep -rho "{{[A-Z_][A-Z_0-9]*}}" "$ROOT/templates" | sed 's/[{}]//g' | sort -u); do
    if grep -q "s#{{$v}}#" "$IN"; then continue; fi
    if grep -q "/{{$v}}/r " "$IN" && grep -q "/{{$v}}/d" "$IN"; then continue; fi
    P22_UNSUB="$P22_UNSUB $v"
  done

  if [ "$P22_COUNTED" -lt 20 ]; then
    # A parse that silently matched nothing would report a clean sheet forever.
    fail P22 "every documented substitution has a placeholder" \
             "only $P22_COUNTED substitutions parsed out of install.sh — the parser broke, not the repo"
  elif [ -n "$P22_ORPHAN" ]; then
    fail P22 "every documented substitution has a placeholder" \
             "substituted but NO template contains the placeholder:$P22_ORPHAN"
  elif [ -n "$P22_UNSUB" ]; then
    fail P22 "every documented substitution has a placeholder" \
             "placeholder in a template that nothing substitutes:$P22_UNSUB"
  else
    pass P22 "every documented substitution has a placeholder ($P22_COUNTED checked)"
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P23 — the path-absoluteness predicate accepts Windows drive-letter forms
#
# Git for Windows stores core.hooksPath as C:/Users/... even when setup-hooks.sh set
# /c/Users/... — MSYS converts the argument on the way in. The old predicate was
# `case $p in /*)`, which rejects that value, so doctor.sh and install.sh's verify
# stage reported FAIL on a HEALTHY Git Bash install and 17 install-dependent proofs
# failed with "install failed". Nothing was misconfigured. Measured: the same tree
# gave `22 passed` under WSL2 and `5 passed, 17 failed` under Git Bash.
#
# The predicate lives in TWO files (templates/doctor.sh.tmpl and install.sh). This
# proof EXTRACTS the is_abs_path() function from each and EXECUTES it against a
# vector of paths — it tests the shipped code's semantics, not its spelling. If the
# two copies ever diverge, the weaker one fails its vectors here.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P23; then
  P23_BAD=""
  for src in "$ROOT/install.sh" "$ROOT/templates/doctor.sh.tmpl"; do
    b=$(basename "$src")
    FN=$(sed -n '/^is_abs_path() {/,/^}/p' "$src")
    # Guard against a vacuous pass: an extraction that finds nothing must FAIL, not
    # silently test an empty function. (Principle 4a: absence-shaped bugs.)
    case "$FN" in
      *case*esac*) : ;;
      *) P23_BAD="$P23_BAD $b:function-not-found"; continue ;;
    esac
    eval "$FN"
    # accept: POSIX absolute, drive-letter with slash (both cases), drive-letter
    # with backslash. reject: relative, drive-relative (C:x — NOT absolute on
    # Windows: it is relative to the drive's current directory), empty.
    for v in "/x" "C:/x" "c:/x" 'C:\x'; do
      is_abs_path "$v" || P23_BAD="$P23_BAD $b:rejected:$v"
    done
    for v in "relative/x" "C:x" ""; do
      is_abs_path "$v" && P23_BAD="$P23_BAD $b:accepted:${v:-empty}"
    done
    unset -f is_abs_path
  done
  if [ -n "$P23_BAD" ]; then
    fail P23 "absoluteness predicate accepts drive-letter paths" "$P23_BAD"
  else
    pass P23 "absoluteness predicate accepts drive-letter paths (2 files, 7 vectors)"
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P24 — a config file with CRLF line endings renders CLEANLY
#
# A Windows operator edits their config in an editor that saves CRLF. cfg() strips
# the trailing \r only because [[:space:]] happens to contain it — one "cleanup" of
# that sed and every substituted value silently grows a carriage return, which lands
# INSIDE rendered awk programs and hook strings. This pins the behaviour so the
# dependency is load-bearing on purpose rather than by accident.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P24; then
  R=$(mkfixture p24); mkconfig "$R"
  awk '{ printf "%s\r\n", $0 }' "$R/fixture.config.yml" > "$R/fixture.config.crlf" \
    && mv "$R/fixture.config.crlf" "$R/fixture.config.yml"
  # BYTE-level CR detection. Git Bash's grep treats CRLF as a line terminator and
  # strips the \r BEFORE matching, so grep "$CR" reports clean on a file that is
  # full of CR bytes — found while writing this proof, on this machine. Counting
  # bytes through tr is flavour-independent.
  has_cr() { [ "$(tr -d '\r' < "$1" | wc -c)" -ne "$(wc -c < "$1")" ]; }
  if ! has_cr "$R/fixture.config.yml"; then
    fail P24 "CRLF config renders cleanly" "test setup broke: config has no CR bytes to survive"
  elif ! setup_ready "$R"; then
    fail P24 "CRLF config renders cleanly" "install failed on a CRLF config"
  else
    P24_BAD=""
    for f in .githooks/pre-commit .githooks/prepare-commit-msg doctor.sh setup-hooks.sh; do
      [ -f "$R/$f" ] && has_cr "$R/$f" && P24_BAD="$P24_BAD $f"
    done
    # vacuous-pass guard: the config's values must actually be IN the rendered hook —
    # an install that rendered nothing would also contain no CR.
    if ! grep -q "never_commit_this" "$R/.githooks/pre-commit"; then
      fail P24 "CRLF config renders cleanly" "config value never rendered — nothing was tested"
    elif [ -n "$P24_BAD" ]; then
      fail P24 "CRLF config renders cleanly" "CR bytes leaked into:$P24_BAD"
    else
      pass P24 "CRLF config renders cleanly (CR verified present in input, absent in output)"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P25 — a clone with core.autocrlf=true still gets runnable LF shell
#
# This repository will be cloned by Windows machines where autocrlf=true is the
# global default. Without .gitattributes forcing eol=lf on *.sh/*.tmpl/*.py, git
# checks them out as CRLF and sh dies on line 1 — the stranger's first command
# fails before any proof can run. This proof commits a copy of the WORKING TREE to
# a scratch repo (this repo itself has no commits to clone) and clones it with
# autocrlf=true, then checks the actual bytes a stranger would receive.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P25; then
  has_cr() { [ "$(tr -d '\r' < "$1" | wc -c)" -ne "$(wc -c < "$1")" ]; }  # see P24
  P25S="$SCRATCH/p25src"; P25C="$SCRATCH/p25clone"
  mkdir -p "$P25S"
  ( cd "$ROOT" && tar -cf - --exclude=.git . ) | ( cd "$P25S" && tar -xf - )
  ( cd "$P25S" && git init -q . && git config user.email p@p && git config user.name p \
      && git config commit.gpgsign false && git config core.autocrlf false \
      && git add -A && git commit -qm snapshot ) >"$OUT/p25.commit" 2>&1
  # clone -c sets the config IN the new repo BEFORE its first checkout; a leading
  # `git -c` does not reliably govern the checkout conversion.
  git clone -q -c core.autocrlf=true "$P25S" "$P25C" >"$OUT/p25.clone" 2>&1
  if [ ! -f "$P25C/install.sh" ]; then
    fail P25 "autocrlf=true clone gets runnable LF shell" "scratch clone did not materialise"
  # vacuous-pass guard: autocrlf must have actually CONVERTED something, or this
  # proof would stay green on a git that ignored the setting entirely.
  elif ! has_cr "$P25C/README.md"; then
    fail P25 "autocrlf=true clone gets runnable LF shell" \
             "README.md has no CR after an autocrlf=true clone — conversion never ran, nothing was tested"
  else
    P25_BAD=""
    for f in install.sh proofs/run-all.sh templates/pre-commit.tmpl templates/doctor.sh.tmpl \
             templates/kg/scan.py.tmpl; do
      [ -f "$P25C/$f" ] && has_cr "$P25C/$f" && P25_BAD="$P25_BAD $f"
    done
    if [ -n "$P25_BAD" ]; then
      fail P25 "autocrlf=true clone gets runnable LF shell" \
               "CRLF checked out into:$P25_BAD — .gitattributes is missing or too loose"
    elif ! sh -n "$P25C/install.sh" 2>"$OUT/p25.parse"; then
      fail P25 "autocrlf=true clone gets runnable LF shell" "cloned install.sh does not parse"
    else
      pass P25 "autocrlf=true clone gets runnable LF shell (conversion active, shell files LF)"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P26 — a CRLF criteria file still DEFAULTS TO FAIL
#
# The v4 platform audit found the checker failing OPEN four ways on CRLF lane files:
# the $-anchored [criterion] opener matched nothing ("ALL PROVEN: 0 criteria", exit
# 0), `close` closed an unproven lane, `--id` matched nothing and exited 0, and a
# status of "pass\r" mis-compared. One editor choice on Windows disarmed the entire
# default-FAIL mechanism, silently. The fix is a leading `{ sub(/\r$/, "") }` in the
# parser plus \r in trim(); this pins all four behaviours through the front door.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P26; then
  has_cr() { [ "$(tr -d '\r' < "$1" | wc -c)" -ne "$(wc -c < "$1")" ]; }  # see P24
  R=$(mkfixture p26); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P26 "CRLF criteria still default to FAIL" "install failed"
  else
    printf '[criterion]\r\nid: crlf1\r\nstatement: probe\r\nstatus: fail\r\nevidence:\r\nverified_by:\r\ntimestamp:\r\n' \
      > "$R/.criteria/lanes/p26lane.md"
    if ! has_cr "$R/.criteria/lanes/p26lane.md"; then
      fail P26 "CRLF criteria still default to FAIL" "test setup broke: lane file has no CR bytes"
    else
      ( cd "$R" && sh .criteria/check.sh check ) >"$OUT/p26.check" 2>&1; RC_CHECK=$?
      ( cd "$R" && sh .criteria/check.sh close p26lane ) >"$OUT/p26.close" 2>&1; RC_CLOSE=$?
      if [ $RC_CHECK -eq 0 ]; then
        fail P26 "CRLF criteria still default to FAIL" \
                 "check exited 0 on an unproven CRLF criterion — the fail-open is back"
      elif contains "$OUT/p26.check" "ALL PROVEN: 0"; then
        fail P26 "CRLF criteria still default to FAIL" \
                 "parser saw zero criteria in a CRLF file — nothing was checked"
      elif ! contains "$OUT/p26.check" "crlf1"; then
        fail P26 "CRLF criteria still default to FAIL" \
                 "the CRLF criterion was not parsed by id — failed for the wrong reason"
      elif [ $RC_CLOSE -eq 0 ]; then
        fail P26 "CRLF criteria still default to FAIL" \
                 "close succeeded on an unproven CRLF lane"
      else
        pass P26 "CRLF criteria still default to FAIL (parsed, named, refused to close)"
      fi
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P27 — install and checker both work from a path CONTAINING A SPACE
#
# "C:/Users/First Last/..." is the normal shape of a Windows home directory. The
# audit reproduced three separate failures under it: install.sh's two negative
# checker probes passed VACUOUSLY (the ! inverted a 127), the stop-gate probe
# reported FAIL on a healthy install when run from a subdirectory, and check.sh's
# unquoted `set -- $(files)` read an empty list as "ALL PROVEN". All three are the
# same absence shape: the test never ran, and nothing said so.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P27; then
  R=$(mkfixture "p27 space dir/repo")
  case "$R" in
    *" "*) : ;;
    *) fail P27 "works from a path containing a space" "test setup broke: fixture path has no space" ; R="" ;;
  esac
  if [ -n "$R" ]; then
    mkconfig "$R"
    if ! setup_ready "$R"; then
      fail P27 "works from a path containing a space" \
               "install failed under a spaced path; see $OUT/repo.install.log"
    elif grep -Eq '^[[:space:]]*FAIL[[:space:]]' "$OUT/repo.install.log" 2>/dev/null; then
      # anchored: several check NAMES legitimately contain the word FAILS mid-line
      fail P27 "works from a path containing a space" \
               "install verify reported FAIL lines: $(grep -E '^[[:space:]]*FAIL[[:space:]]' "$OUT/repo.install.log" | head -2 | tr '\n' ';')"
    else
      # Re-run the (idempotent) installer from a SUBDIRECTORY: the audit's stop-gate
      # probe failure needed cwd != TOP, because `cd $TOP` failing leaves the probe
      # running against the caller's cwd. Idempotent re-install exercises the same
      # verify block with every file reported "unchanged (ours)".
      ( cd "$R/alpha" && bash "$ROOT/install.sh" --config "$R/fixture.config.yml" ) \
        >"$OUT/p27.subdir.log" 2>&1
      RC_SUB=$?
      printf '[criterion]\nid: sp1\nstatement: probe\nstatus: fail\nevidence:\nverified_by:\ntimestamp:\n' \
        > "$R/.criteria/lanes/p27lane.md"
      ( cd "$R" && sh .criteria/check.sh check ) >"$OUT/p27.check" 2>&1; RC=$?
      if [ $RC_SUB -ne 0 ] || grep -Eq '^[[:space:]]*FAIL[[:space:]]' "$OUT/p27.subdir.log" 2>/dev/null; then
        fail P27 "works from a path containing a space" \
                 "re-install from a subdirectory reported FAIL (rc=$RC_SUB): $(grep -E '^[[:space:]]*FAIL[[:space:]]' "$OUT/p27.subdir.log" | head -1)"
      elif [ $RC -eq 0 ]; then
        fail P27 "works from a path containing a space" \
                 "check exited 0 with an unproven criterion — the spaced path emptied the file list"
      elif ! contains "$OUT/p27.check" "sp1"; then
        fail P27 "works from a path containing a space" \
                 "the criterion was never parsed — failed for the wrong reason"
      else
        pass P27 "works from a path containing a space (install verify clean, checker fails closed)"
      fi
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P28 — the grading brief carries the STATEMENT and none of the author's answer
#
# Dispatching an evaluator with the lane file hands it `status: pass`, the author's
# `evidence:`, and the name of whoever already signed off — the conclusion and its
# argument, before the grader has read a line of the work. H01's own instructions name
# this as the usual cause of an evaluator that passes a false claim, and FINDINGS.md §3
# is a recorded instance of it happening to this project's author.
#
# The brief is allow-list, not deny-list. This proof plants a distinctive sentinel in
# EVERY field a grader must not see — including a multi-line evidence block and a field
# the redactor was never told about — and asserts none of them survive, while the
# statement does. A deny-list redactor passes the first half and fails the last field.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P28; then
  R=$(mkfixture p28); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P28 "grading brief hides the author's answer" "install failed"
  else
    # Each sentinel is unique so a failure names WHICH field leaked.
    cat > "$R/.criteria/lanes/p28lane.md" <<'EOF'
state: open

Author notes: LEAK_PROSE — the reasoning that talked me into believing this.

[criterion]
id: p28one
statement: the widget count in alpha/one.txt is exactly seven
status: pass
evidence: LEAK_EVIDENCE_ONE alpha/one.txt:1
  continued LEAK_EVIDENCE_TWO on a second line
  and LEAK_EVIDENCE_THREE on a third
verified_by: LEAK_VERIFIER
timestamp: LEAK_TIMESTAMP
reviewer_confidence: LEAK_UNKNOWN_FIELD
EOF
    ( cd "$R" && sh .criteria/check.sh brief p28lane ) >"$OUT/p28.brief" 2>&1; RC=$?
    P28_LEAKED=""
    for _s in LEAK_PROSE LEAK_EVIDENCE_ONE LEAK_EVIDENCE_TWO LEAK_EVIDENCE_THREE \
              LEAK_VERIFIER LEAK_TIMESTAMP LEAK_UNKNOWN_FIELD; do
      contains "$OUT/p28.brief" "$_s" && P28_LEAKED="$P28_LEAKED $_s"
    done
    if [ $RC -ne 0 ]; then
      fail P28 "grading brief hides the author's answer" "check.sh brief exited $RC"
    elif ! contains "$OUT/p28.brief" "the widget count in alpha/one.txt is exactly seven"; then
      fail P28 "grading brief hides the author's answer" \
               "the STATEMENT is missing — the brief redacted the one thing the grader needs"
    elif ! contains "$OUT/p28.brief" "p28one"; then
      fail P28 "grading brief hides the author's answer" \
               "the criterion id is missing — the grader cannot report against it"
    elif grep -qi 'status' "$OUT/p28.brief"; then
      fail P28 "grading brief hides the author's answer" \
               "the word 'status' reached the brief — the author's verdict leaked"
    elif [ -n "$P28_LEAKED" ]; then
      fail P28 "grading brief hides the author's answer" \
               "the author's answer leaked into the brief:$P28_LEAKED"
    else
      pass P28 "grading brief hides the author's answer (7 sentinels redacted, statement + id kept)"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P29 — `--dry-run` does not claim the gate is live
#
# Found by adopting into gin-gonic/gin (B1). `install.sh --dry-run` wrote nothing, ran no
# doctor, attempted no commit — and signed off with
#     install: OK — files installed and the gate is live (a probe commit was refused).
# Three false statements in one line, on the single code path whose entire purpose is to
# write nothing. This is FINDINGS.md's fail-open shape wearing the installer's own
# success message, and no proof covered --dry-run at all.
#
# Both halves are asserted: the banner must not claim success, AND the dry run must
# genuinely still write nothing. A "fix" that made the banner honest by accidentally
# installing would satisfy the first alone.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P29; then
  R=$(mkfixture p29); mkconfig "$R"
  BEFORE=$( cd "$R" && git status --porcelain; ls -a "$R" | sort )
  ( cd "$R" && bash "$ROOT/install.sh" --config "$R/fixture.config.yml" --dry-run ) \
    >"$OUT/p29.dry" 2>&1; RC=$?
  AFTER=$( cd "$R" && git status --porcelain; ls -a "$R" | sort )
  if [ $RC -ne 0 ]; then
    fail P29 "dry-run does not claim the gate is live" "--dry-run exited $RC"
  elif [ "$BEFORE" != "$AFTER" ]; then
    fail P29 "dry-run does not claim the gate is live" \
             "--dry-run CHANGED the tree — it is not a dry run at all"
  elif ! contains "$OUT/p29.dry" "would write"; then
    fail P29 "dry-run does not claim the gate is live" \
             "no 'would write' lines — the dry run did nothing and reported nothing"
  elif contains "$OUT/p29.dry" "the gate is live"; then
    fail P29 "dry-run does not claim the gate is live" \
             "a run that wrote nothing claimed 'the gate is live' — the fail-open is back"
  elif contains "$OUT/p29.dry" "files installed"; then
    fail P29 "dry-run does not claim the gate is live" \
             "a run that wrote nothing claimed 'files installed'"
  elif ! contains "$OUT/p29.dry" "NOTHING WAS WRITTEN"; then
    fail P29 "dry-run does not claim the gate is live" \
             "the dry run never said what it did NOT do — silence reads as success"
  else
    pass P29 "dry-run does not claim the gate is live (wrote nothing, said so, claimed nothing)"
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P30 — `--no-lanes` drops the SPAN check and nothing else
#
# ADOPT.md has always told an adopter that above ~20% cross-lane commits the honest move
# is to keep the criteria contracts and the Stop hook and drop the lane rule. Until v4
# there was no way to do it: the span check was welded into pre-commit beside the secret
# refusal, and the only documented escape was hand-editing the shipped template — which
# lives in the TOOLKIT, so it would have changed every future adoption too. Three of the
# five repos measured in B1 landed at or above the threshold, so the document was
# promising a mode the installer did not have.
#
# The risk in adding an off switch is that it turns off more than it says. This proof
# pins BOTH edges in one fixture: the span check gone, and the secret refusal, the amend
# ban and the registry mutex all still armed.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P30; then
  R=$(mkfixture p30); mkconfig "$R"
  if ! install_into "$R" --no-lanes || ! ( cd "$R" && sh ./setup-hooks.sh ) >/dev/null 2>&1; then
    fail P30 "--no-lanes drops the span check only" "install --no-lanes failed"
  else
    # 1. a two-lane commit must now SUCCEED
    ( cd "$R" && echo s1 > alpha/span.txt && echo s2 > beta/span.txt \
        && git add alpha/span.txt beta/span.txt \
        && git commit -m "spans two lanes on purpose" ) >"$OUT/p30.span" 2>&1; RC_SPAN=$?
    # 2. a secret must STILL be refused
    ( cd "$R" && echo k > alpha/id_rsa && git add -f alpha/id_rsa \
        && git commit -m "secret" ) >"$OUT/p30.secret" 2>&1; RC_SEC=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    # 3. amend must STILL be refused (message-reusing form — portable leg, see P13)
    ( cd "$R" && git commit --amend --no-edit ) >"$OUT/p30.amend" 2>&1; RC_AM=$?
    # 4. the rendered hook must still CONTAIN the registry mutex, not have lost it
    P30_HOOK="$R/.githooks/pre-commit"
    if [ $RC_SPAN -ne 0 ]; then
      fail P30 "--no-lanes drops the span check only" \
               "--no-lanes was requested and a two-lane commit was still blocked: $(head -1 "$OUT/p30.span")"
    elif [ $RC_SEC -eq 0 ]; then
      fail P30 "--no-lanes drops the span check only" \
               "SECRET REFUSAL WENT WITH IT — a key-shaped path committed cleanly"
    elif ! contains "$OUT/p30.secret" "BLOCKED"; then
      fail P30 "--no-lanes drops the span check only" \
               "the secret commit failed, but not with a BLOCKED message — wrong reason"
    elif [ $RC_AM -eq 0 ]; then
      fail P30 "--no-lanes drops the span check only" "THE AMEND BAN WENT WITH IT"
    elif ! grep -q 'LIVE lane owned by another session' "$P30_HOOK"; then
      fail P30 "--no-lanes drops the span check only" \
               "the registry mutex is no longer in the rendered hook"
    elif ! grep -q 'LANE_RULE=no' "$P30_HOOK"; then
      fail P30 "--no-lanes drops the span check only" \
               "the hook does not record that the lane rule is off — nothing on disk says which mode this repo is in"
    else
      pass P30 "--no-lanes drops the span check only (secrets, amend, registry still armed)"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P31 — a hook manager declared INSIDE package.json is refused
#
# P17 covers the declared-but-uninstalled hook manager as a FILE: .pre-commit-config.yaml,
# .husky/, lefthook.yml. B1 found the hole by adopting into vuejs/core, which declares
# simple-git-hooks as a package.json KEY with no config file anywhere in the tree. The
# file-existence loop had nothing to find, preflight returned a clean exit 0, and a real
# adopter would have set core.hooksPath and silently shadowed the repo's real hooks for
# every contributor who later ran the package manager's install step — the precise harm
# the refusal exists to prevent, reached by an undetected declaration path.
#
# The negative leg matters as much as the positive one: a package.json that merely
# DEPENDS on husky must NOT be refused, or the check becomes noise and gets bypassed.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P31; then
  R=$(mkfixture p31); mkconfig "$R"
  # (a) declared inline, no config file anywhere: must REFUSE
  cat > "$R/package.json" <<'EOF'
{
  "name": "p31",
  "version": "1.0.0",
  "scripts": { "postinstall": "simple-git-hooks" },
  "simple-git-hooks": { "pre-commit": "npm run lint" }
}
EOF
  ( cd "$R" && bash "$ROOT/install.sh" --config "$R/fixture.config.yml" --preflight ) \
    >"$OUT/p31.declared" 2>&1; RC_DECL=$?
  # (b) declared as an INSTALL SCRIPT — husky's own documented method, and the shape that
  #     slipped through the first version of this check. Verified against real husky 9.
  cat > "$R/package.json" <<'EOF'
{
  "name": "p31",
  "version": "1.0.0",
  "scripts": { "prepare": "husky" }
}
EOF
  ( cd "$R" && bash "$ROOT/install.sh" --config "$R/fixture.config.yml" --preflight ) \
    >"$OUT/p31.script" 2>&1; RC_SCRIPT=$?
  # (c) a dependency on husky, configured nowhere: must NOT refuse
  cat > "$R/package.json" <<'EOF'
{
  "name": "p31",
  "version": "1.0.0",
  "description": "a husky wrapper for dogs",
  "devDependencies": { "husky": "^9.0.0", "simple-git-hooks": "^2.11.0" }
}
EOF
  ( cd "$R" && bash "$ROOT/install.sh" --config "$R/fixture.config.yml" --preflight ) \
    >"$OUT/p31.dep" 2>&1; RC_DEP=$?
  rm -f "$R/package.json"
  if [ $RC_DECL -eq 0 ]; then
    fail P31 "package.json hook manager is refused" \
             "preflight returned OK on a repo declaring simple-git-hooks inline"
  elif [ $RC_DECL -ne 3 ]; then
    fail P31 "package.json hook manager is refused" \
             "preflight exited $RC_DECL, not 3 — it stopped for some other reason"
  elif ! contains "$OUT/p31.declared" "simple-git-hooks"; then
    fail P31 "package.json hook manager is refused" \
             "refused, but without naming simple-git-hooks — failed for the wrong reason"
  elif [ $RC_SCRIPT -eq 0 ]; then
    fail P31 "package.json hook manager is refused" \
             "\"prepare\": \"husky\" returned OK — the commonest declaration of all is invisible"
  elif ! contains "$OUT/p31.script" "husky"; then
    fail P31 "package.json hook manager is refused" \
             "the install-script declaration was refused without naming husky"
  elif [ $RC_DEP -ne 0 ]; then
    fail P31 "package.json hook manager is refused" \
             "a package.json that only DEPENDS on husky (and mentions it in prose) was refused too — the check is too broad to be trusted"
  else
    pass P31 "package.json hook manager is refused (config key + install script refused; dependency and prose not)"
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P32 — the bulk-output exclusion and the deletion guard actually BLOCK something
#
# The worst find of v4, and it survived three releases in plain sight.
#
# `escre()` escaped a value for an awk regex AND for a sed replacement; the composite
# rules then ran the result through `esc()` a second time. Every `/` rendered as `\\/`,
# which gawk rejects with "backslash not last character on line" — a SYNTAX ERROR, so the
# whole EXCLUDED program failed to parse, awk exited non-zero, `$EXCLUDED` came back
# empty, and `[ -n "$EXCLUDED" ]` read that as "nothing excluded, allow the commit".
# Same for the protected-deletion guard. Any BULK_ALLOW_* or PROTECTED_FROM_DELETION
# pattern containing a slash — which is all of them, including the shipped example —
# silently disarmed both rules. Verified: bulk/comp/data.parquet committed cleanly.
#
# WHY NOTHING CAUGHT IT. P16 exercises these keys only when they are EMPTY. P14 checks
# for unresolved {{VARS}} — there were none; the value substituted perfectly, into
# something awk could not parse. Every other proof staged files the rule was not supposed
# to block. Nothing in the suite had ever staged a file the exclusion existed to REFUSE.
# A rule with no positive test is a rule nobody has run.
#
# Three legs, because two of them can pass while the mechanism is dead:
#   BLOCK  a bulk artefact the rule must refuse       (the leg that was failing open)
#   ALLOW  the record-shaped exemption                (so the fix is not "block everything")
#   BLOCK  a deletion under PROTECTED_FROM_DELETION   (the second dead rule)
# The awk-parses check is asserted directly too: a hook whose awk dies exits 0 quietly.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P32; then
  R=$(mkfixture p32); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P32 "bulk exclusion and deletion guard actually block" "install failed"
  else
    # --no-verify on the SETUP commit only. bulk/frozen/keep.txt is itself a bulk artefact,
    # so the exclusion rule refuses to let the fixture plant the file the DELETION guard
    # needs to have something to delete. Bypassing the gate to build the fixture is fine;
    # every assertion below runs through the gate normally.
    ( cd "$R" && mkdir -p bulk/frozen bulk/comp && echo keep > bulk/frozen/keep.txt \
        && git add -f bulk/frozen/keep.txt \
        && git commit -q --no-verify -m "seed protected file" ) >/dev/null 2>&1
    # stderr is captured with stdout below on purpose: an awk syntax error goes to stderr,
    # the hook reads only stdout, and the empty result reads as "nothing excluded".
    ( cd "$R" && echo blob > bulk/comp/data.parquet && git add -f bulk/comp/data.parquet \
        && git commit -m "bulk artefact MUST be refused" ) >"$OUT/p32.block" 2>&1; RC_BLOCK=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    ( cd "$R" && printf '# record\n' > bulk/comp/record.md && git add -f bulk/comp/record.md \
        && git commit -m "record-shaped file is exempt" ) >"$OUT/p32.allow" 2>&1; RC_ALLOW=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    ( cd "$R" && git rm -q bulk/frozen/keep.txt \
        && git commit -m "protected deletion MUST be refused" ) >"$OUT/p32.del" 2>&1; RC_DEL=$?
    ( cd "$R" && git reset -q --hard ) >/dev/null 2>&1
    if [ $RC_BLOCK -eq 0 ]; then
      fail P32 "bulk exclusion and deletion guard actually block" \
               "a bulk artefact COMMITTED CLEANLY — the exclusion rule is failing open"
    elif ! contains "$OUT/p32.block" "EXCLUDED path(s) staged"; then
      fail P32 "bulk exclusion and deletion guard actually block" \
               "the bulk commit failed, but not on the exclusion rule — wrong reason: $(head -1 "$OUT/p32.block")"
    elif grep -q 'backslash not last character\|syntax error' "$OUT/p32.block"; then
      fail P32 "bulk exclusion and deletion guard actually block" \
               "awk reported a syntax error — the rendered regex does not parse: $(grep -m1 'syntax error' "$OUT/p32.block")"
    elif [ $RC_ALLOW -ne 0 ]; then
      fail P32 "bulk exclusion and deletion guard actually block" \
               "the ALLOWED record shape was refused too — the rule now blocks everything: $(head -1 "$OUT/p32.allow")"
    elif [ $RC_DEL -eq 0 ]; then
      fail P32 "bulk exclusion and deletion guard actually block" \
               "a deletion under PROTECTED_FROM_DELETION COMMITTED CLEANLY"
    elif ! contains "$OUT/p32.del" "never commit these"; then
      fail P32 "bulk exclusion and deletion guard actually block" \
               "the deletion was refused, but not by the deletion guard — wrong reason"
    else
      pass P32 "bulk exclusion and deletion guard actually block (refused artefact + deletion, allowed the exemption)"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P33 — merge.py folds deltas on a FRESH install and LOGS a same-node conflict
#
# Both halves were found by the v4 concurrency run (C4), on a real repo, doing exactly what
# ADOPT.md says:
#
#   1. merge.py assumed scan.py had already written nodes.jsonl/edges.jsonl. On a fresh
#      install neither exists, so the first adopter to drop a delta and fold it got an
#      unhandled FileNotFoundError traceback out of the one tool documented as "the only
#      writer". Missing now means empty, and the merge creates the graph.
#   2. The whole point of the drop-box is that two lanes writing the same node must NOT be
#      silently reconciled. Last-writer-wins is the policy; a conflict LOG is what makes it
#      honest. This asserts the conflict reaches MERGE_LOG.md naming the node and the fields
#      that were overwritten — not merely that the merge exited 0.
#
# Edges are asserted too, in the opposite direction: they UNION, so both lanes' edges must
# survive. A merge that dropped one would still satisfy the node assertions.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P33; then
  if ! command -v python3 >/dev/null 2>&1; then
    skip P33 "merge.py folds deltas on a fresh graph and logs conflicts (needs python3)"
  else
    R=$(mkfixture p33)
    mkconfig "$R"
    sed -i.bak 's|^KG_ENABLED:.*|KG_ENABLED: yes|' "$R/fixture.config.yml"; rm -f "$R/fixture.config.yml.bak"
    if ! setup_ready "$R"; then
      fail P33 "merge.py folds deltas on a fresh graph and logs conflicts" "install failed"
    elif [ ! -f "$R/.kg/merge.py" ]; then
      fail P33 "merge.py folds deltas on a fresh graph and logs conflicts" \
               "KG_ENABLED=yes but no .kg/merge.py was installed"
    else
      # A FRESH graph: assert the precondition rather than assuming it.
      if [ -f "$R/.kg/nodes.jsonl" ]; then rm -f "$R/.kg/nodes.jsonl" "$R/.kg/edges.jsonl"; fi
      mkdir -p "$R/.kg/pending"
      printf '%s\n%s\n' \
        '{"kind":"node","id":"shared/node","owner":"lane-a","summary":"written by lane-a"}' \
        '{"kind":"edge","src":"shared/node","dst":"alpha/one.txt","type":"documents","evidence":"lane-a"}' \
        > "$R/.kg/pending/lane-a-20200101T000000Z-1.jsonl"
      printf '%s\n%s\n' \
        '{"kind":"node","id":"shared/node","owner":"lane-b","summary":"written by lane-b"}' \
        '{"kind":"edge","src":"shared/node","dst":"beta/one.txt","type":"documents","evidence":"lane-b"}' \
        > "$R/.kg/pending/lane-b-20200101T000001Z-2.jsonl"
      ( cd "$R" && python3 .kg/merge.py ) >"$OUT/p33.merge" 2>&1; RC=$?
      P33_EDGES=0
      [ -f "$R/.kg/edges.jsonl" ] && P33_EDGES=$(grep -cF 'shared/node' "$R/.kg/edges.jsonl" 2>/dev/null || echo 0)
      if [ $RC -ne 0 ]; then
        fail P33 "merge.py folds deltas on a fresh graph and logs conflicts" \
                 "merge.py exited $RC on a fresh install: $(grep -m1 'Error\|error' "$OUT/p33.merge")"
      elif grep -q 'Traceback' "$OUT/p33.merge"; then
        fail P33 "merge.py folds deltas on a fresh graph and logs conflicts" \
                 "merge.py raised a traceback: $(grep -m1 'Error' "$OUT/p33.merge")"
      elif [ ! -f "$R/.kg/MERGE_LOG.md" ]; then
        fail P33 "merge.py folds deltas on a fresh graph and logs conflicts" \
                 "no MERGE_LOG.md was written — a conflict was resolved with no record"
      elif ! contains "$R/.kg/MERGE_LOG.md" "shared/node"; then
        fail P33 "merge.py folds deltas on a fresh graph and logs conflicts" \
                 "the same-node conflict was NOT logged — it was silently resolved"
      elif ! grep -q 'conflict' "$R/.kg/MERGE_LOG.md"; then
        fail P33 "merge.py folds deltas on a fresh graph and logs conflicts" \
                 "MERGE_LOG.md names the node but never calls it a conflict"
      elif [ "$P33_EDGES" -ne 2 ]; then
        fail P33 "merge.py folds deltas on a fresh graph and logs conflicts" \
                 "edges must UNION: expected 2 for shared/node, got $P33_EDGES"
      else
        pass P33 "merge.py folds deltas on a fresh graph and logs conflicts (conflict named, edges unioned)"
      fi
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P34 — the document every refusal points at EXISTS after install
#
# `.githooks/pre-commit` ends every refusal with `-> rules: <RULES_DOC>`. RULES_DOC was a
# REQUIRED config key, substituted into the hook, the registry, doctor.sh and the criteria
# templates — and install.sh rendered no such file. Every refusal message in a fresh
# installation pointed at a path that did not exist.
#
# Nothing caught it because every existing check is about the substitution, not the referent:
# P14 asserts no `{{VAR}}` survives rendering (none did — the path substituted perfectly), and
# P22 asserts every declared substitution has a placeholder (it does). Neither asks whether the
# thing named is there. Found by two agents in the C4 concurrency run independently following
# the pointer and reconstructing the rules from the hook's source instead.
#
# Generalised deliberately: this reads the paths OUT of the rendered hook rather than hardcoding
# RULES_DOC, so a future message citing a new document is covered the day it is added.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P34; then
  R=$(mkfixture p34); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P34 "every document the gate cites exists" "install failed"
  else
    # Every `-> rules: <path>` the hook can print, deduplicated.
    P34_CITED=$(grep -ho -- '-> rules: [^"'"'"']*' "$R/.githooks/pre-commit" \
                | sed 's/-> rules: //; s/[[:space:]]*$//' | sort -u | grep -v '^$' || true)
    P34_MISSING=""; P34_EMPTY=""; P34_N=0
    for _p in $P34_CITED; do
      P34_N=$((P34_N+1))
      if [ ! -f "$R/$_p" ]; then P34_MISSING="$P34_MISSING $_p"
      elif [ ! -s "$R/$_p" ]; then P34_EMPTY="$P34_EMPTY $_p"; fi
    done
    if [ "$P34_N" -eq 0 ]; then
      fail P34 "every document the gate cites exists" \
               "no '-> rules:' citation found in the rendered hook — this proof is testing nothing"
    elif [ -n "$P34_MISSING" ]; then
      fail P34 "every document the gate cites exists" \
               "the hook points at document(s) install.sh never created:$P34_MISSING"
    elif [ -n "$P34_EMPTY" ]; then
      fail P34 "every document the gate cites exists" "cited document(s) are empty:$P34_EMPTY"
    else
      # It has to answer the questions the messages raise, not merely exist.
      P34_RULES=$(grep -ho -- '-> rules: [^"'"'"']*' "$R/.githooks/pre-commit" \
                  | sed 's/-> rules: //; s/[[:space:]]*$//' | head -1)
      if ! grep -qi 'rule 1' "$R/$P34_RULES" || ! grep -qi 'rule 2' "$R/$P34_RULES"; then
        fail P34 "every document the gate cites exists" \
                 "$P34_RULES exists but does not document the rules the hook cites by number"
      elif ! grep -q 'AGENT_SESSION_ID' "$R/$P34_RULES"; then
        fail P34 "every document the gate cites exists" \
                 "$P34_RULES never mentions AGENT_SESSION_ID — the system's most frequent silent failure"
      else
        pass P34 "every document the gate cites exists ($P34_N cited, present, and answers them)"
      fi
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P35 — an unset AGENT_SESSION_ID FAILS CLOSED, and the human escape is logged
#
# This is the failure that actually happened, to this project's own agent, in the v4
# concurrency run. It exported AGENT_SESSION_ID as its first action. The harness ran every
# subsequent command in a fresh shell. By commit time the variable was gone, the registry
# check printed three warnings, and the commit landed. Nothing failed. The only trace was an
# `unregistered-` prefix on a queued delta nobody was reading.
#
# A mutex that resolves "I cannot tell whose row this is" in favour of proceeding is not a
# mutex. Three legs, and all three are needed:
#
#   1. UNSET + collision  -> REFUSED, naming the variable and the escape
#   2. SET to the owner   -> PASSES. Without this leg, "refuse everything" scores 2/3
#   3. UNSET + escape     -> PASSES **and appends an audit line**. An escape that is not
#                            logged is indistinguishable from the bug this replaced
# ════════════════════════════════════════════════════════════════════════════════
if wanted P35; then
  R=$(mkfixture p35); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" "install failed"
  else
    ( cd "$R"
      printf '| lane-alpha | 2020-01-01T00:00Z | alpha/ | held by lane-alpha |\n' \
        >> notes/AGENT_LANES.md
      git add notes/AGENT_LANES.md && git commit -q -m "register lane-alpha" ) >/dev/null 2>&1
    ESCLOG="$R/.git/agent-gate/escapes.log"
    P35_BEFORE=0
    [ -f "$ESCLOG" ] && P35_BEFORE=$(wc -l < "$ESCLOG")
    # leg 1 — unset, colliding
    ( cd "$R"
      unset AGENT_SESSION_ID
      echo z > alpha/collide.txt && git add alpha/collide.txt
      git commit -m "unidentified collide" ) >"$OUT/p35.unset" 2>&1
    RC_UNSET=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    # leg 2 — identified as the OWNER of that lane
    ( cd "$R"
      export AGENT_SESSION_ID=lane-alpha
      git add alpha/collide.txt
      git commit -m "owner commits into own lane" ) >"$OUT/p35.owner" 2>&1
    RC_OWNER=$?
    # leg 3 — unset, but a human says so out loud
    ( cd "$R"
      unset AGENT_SESSION_ID
      echo q > alpha/human.txt && git add alpha/human.txt
      HUMAN_COMMIT=1 git commit -m "human commits by hand" ) >"$OUT/p35.escape" 2>&1
    RC_ESC=$?
    P35_AFTER=0
    [ -f "$ESCLOG" ] && P35_AFTER=$(wc -l < "$ESCLOG")
    if [ $RC_UNSET -eq 0 ]; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "UNSET AGENT_SESSION_ID still let a colliding commit through — the downgrade is back"
    elif ! contains "$OUT/p35.unset" "AGENT_SESSION_ID is UNSET"; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "refused, but without naming AGENT_SESSION_ID — the reader cannot act on it"
    elif ! contains "$OUT/p35.unset" "AGENT_SESSION_ID=<your-lane-id> git commit"; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "refused without showing the per-command form — a bare 'export' is what fails under a fresh-shell harness"
    elif ! contains "$OUT/p35.unset" "HUMAN_COMMIT=1"; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "refused without naming the escape — an undocumented escape gets invented instead"
    elif [ $RC_OWNER -ne 0 ]; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "the lane's OWN session was refused too: $(head -1 "$OUT/p35.owner")"
    elif [ $RC_ESC -ne 0 ]; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "the documented escape did NOT release: $(head -1 "$OUT/p35.escape")"
    elif [ ! -f "$ESCLOG" ]; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "the escape released and wrote no log — an unlogged bypass is the original bug"
    elif [ "$P35_AFTER" -le "$P35_BEFORE" ]; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "escapes.log did not grow ($P35_BEFORE -> $P35_AFTER)"
    elif ! grep -q 'registry-escape' "$ESCLOG"; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "escapes.log grew but the entry is not identifiable as a registry escape"
    elif ! grep -q 'alpha/' "$ESCLOG"; then
      fail P35 "unset AGENT_SESSION_ID fails closed; escape is logged" \
               "the log records that an escape happened but not WHICH lane it overrode"
    else
      pass P35 "unset AGENT_SESSION_ID fails closed; owner passes; escape releases and logs"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P36 — `--only` reaches every destination the installer can write, including the graph
#
# `--force --only .kg/merge.py` used to render NOTHING and say nothing: render() matched
# --only per destination, but the knowledge-graph block was gated by a flat
# `[ -z "$ONLY" ]`, so any --only run skipped the whole layer in silence. The transcript of
# a no-op and the transcript of a success were the same transcript. Found while re-rendering
# a fixed merge.py during the v4 concurrency run.
#
# The general property, not the one path: this walks EVERY destination install.sh can write
# — the render() list and the KG list — and asserts each is individually reachable. A future
# destination added behind another flat gate fails here rather than in someone's repo.
#
# Both halves are asserted, because "make --only reach everything" is one edit away from
# "--only reaches everything and also rewrites everything else":
#   reach    the named destination IS re-rendered
#   narrow   a sibling destination is NOT touched (mtime unchanged)
# ════════════════════════════════════════════════════════════════════════════════
if wanted P36; then
  R=$(mkfixture p36); mkconfig "$R"
  sed -i.bak 's|^KG_ENABLED:.*|KG_ENABLED: yes|' "$R/fixture.config.yml"; rm -f "$R/fixture.config.yml.bak"
  if ! setup_ready "$R"; then
    fail P36 "--only reaches every writable destination" "install failed"
  else
    # Every destination this installer can write, derived from install.sh itself so the
    # proof cannot fall behind the code.
    P36_DESTS=$(grep -E '^render [a-z]' "$ROOT/install.sh" \
                | awk '{print $3}' | tr -d '"' | grep -v '\$' || true)
    P36_DESTS="$P36_DESTS .kg/scan.py .kg/merge.py"
    P36_UNREACHED=""; P36_N=0
    for _d in $P36_DESTS; do
      [ -f "$R/$_d" ] || continue          # not installed in this config; not a --only question
      P36_N=$((P36_N+1))
      # APPEND a sentinel rather than overwriting: a wholesale clobber makes the file stop
      # looking like this system's hook, and preflight then refuses the re-install for a
      # completely different and correct reason. The proof would fail on its own setup.
      printf '# CLOBBERED-BY-P36\n' >> "$R/$_d"
      ( cd "$R" && bash "$ROOT/install.sh" --config "$R/fixture.config.yml" \
          --force --only "$_d" ) >"$OUT/p36.$(echo "$_d" | tr '/' '_').log" 2>&1
      if grep -q 'CLOBBERED-BY-P36' "$R/$_d" 2>/dev/null; then
        P36_UNREACHED="$P36_UNREACHED $_d"
      fi
    done
    # Narrowness: ask for ONE file, prove a sibling was left alone.
    P36_SIB=".githooks/pre-commit"
    P36_TGT=".kg/merge.py"
    P36_NARROW=ok
    if [ -f "$R/$P36_SIB" ] && [ -f "$R/$P36_TGT" ]; then
      printf 'SIBLING-SENTINEL\n' >> "$R/$P36_SIB"
      ( cd "$R" && bash "$ROOT/install.sh" --config "$R/fixture.config.yml" \
          --force --only "$P36_TGT" ) >"$OUT/p36.narrow.log" 2>&1
      grep -q 'SIBLING-SENTINEL' "$R/$P36_SIB" || P36_NARROW=clobbered
    fi
    # A --only that matches nothing must SAY so, not exit 0 in silence.
    ( cd "$R" && bash "$ROOT/install.sh" --config "$R/fixture.config.yml" \
        --force --only "nosuch/destination.txt" ) >"$OUT/p36.nomatch.log" 2>&1
    if [ "$P36_N" -eq 0 ]; then
      fail P36 "--only reaches every writable destination" \
               "no destinations were discovered — this proof is testing nothing"
    elif [ -n "$P36_UNREACHED" ]; then
      fail P36 "--only reaches every writable destination" \
               "--force --only silently rendered NOTHING for:$P36_UNREACHED"
    elif [ "$P36_NARROW" != ok ]; then
      fail P36 "--only reaches every writable destination" \
               "--only $P36_TGT also rewrote $P36_SIB — it is no longer surgical"
    elif ! grep -q 'no --only destination matched' "$OUT/p36.nomatch.log"; then
      fail P36 "--only reaches every writable destination" \
               "a --only that matched nothing said nothing — silence is what hid the original bug"
    else
      pass P36 "--only reaches every writable destination ($P36_N checked, sibling untouched, no-match reported)"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P37 — the gate still refuses when CHAINED from another hook manager's hook
#
# ADOPT.md §1 tells a repo with a declared hook manager to reconcile by hand rather than
# take over core.hooksPath. That route was documented and never run, and its step 4 was
# wrong: it said to UNSET core.hooksPath, after which doctor.sh reports the gate not live.
#
# The route was then executed end to end against real husky 9 (BUILD_LOG, D31). It works,
# and it works only under two preconditions the run discovered:
#
#   1. core.hooksPath must be ABSOLUTE. husky's default (`.husky/_`) is relative, and a
#      relative value resolves against each worktree's own checkout.
#   2. .githooks/ must be COMMITTED. Until it is, doctor's probe worktree has no chain
#      target, and the chained hook dies with "cannot open .../.githooks/pre-commit" —
#      which doctor correctly refuses to score as a pass.
#
# This proof pins the mechanism OFFLINE — no npm, no network, no third-party package. A
# foreign manager is simulated by exactly what husky, lefthook and pre-commit all reduce to
# at the bottom: a hook file, owned by someone else, that invokes ours. What it cannot test
# is any specific manager's own behaviour; the real-husky run is recorded, not automated.
#
# Three legs, because "the chain fires" is not the same as "the chain fires correctly":
#   refuse   a cross-lane commit is still BLOCKED through the chain
#   allow    a single-lane commit still passes (the chain is not just breaking commits)
#   foreign  the other manager's OWN check still runs (we did not shadow what we chained to)
# ════════════════════════════════════════════════════════════════════════════════
if wanted P37; then
  R=$(mkfixture p37); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P37 "the gate refuses when chained from another hook manager" "install failed"
  else
    # Commit the hooks: precondition 2, and the thing setup-hooks.sh's index repair needs too.
    ( cd "$R" && git add .githooks && git commit -q --no-verify -m "commit hooks" ) >/dev/null 2>&1
    # A foreign manager: its own hook dir, its own check, chaining to ours. This is the shape
    # husky/lefthook/pre-commit all end at.
    FH="$R/.foreignhooks"
    mkdir -p "$FH"
    cat > "$FH/pre-commit" <<EOF
#!/bin/sh
# pretend hook manager: run its own check first, then chain to default-fail
if git diff --cached --name-only | grep -q 'FOREIGN_REJECT'; then
  echo "FOREIGN-MANAGER: refused by the other tool's own rule" >&2
  exit 1
fi
. "\$(git rev-parse --show-toplevel)/.githooks/pre-commit"
EOF
    chmod +x "$FH/pre-commit"
    # Precondition 1: absolute. The other manager now owns hooksPath.
    ( cd "$R" && git config core.hooksPath "$FH" ) >/dev/null 2>&1
    export AGENT_SESSION_ID=p37
    ( cd "$R" && echo x > alpha/ch.txt && echo y > beta/ch.txt \
        && git add alpha/ch.txt beta/ch.txt \
        && git commit -m "cross-lane through the chain" ) >"$OUT/p37.span" 2>&1; RC_SPAN=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    ( cd "$R" && git add alpha/ch.txt \
        && git commit -m "single lane through the chain" ) >"$OUT/p37.ok" 2>&1; RC_OK=$?
    ( cd "$R" && echo z > alpha/FOREIGN_REJECT.txt && git add alpha/FOREIGN_REJECT.txt \
        && git commit -m "the other tool's own rule" ) >"$OUT/p37.foreign" 2>&1; RC_FOR=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    unset AGENT_SESSION_ID
    if [ $RC_SPAN -eq 0 ]; then
      fail P37 "the gate refuses when chained from another hook manager" \
               "a cross-lane commit went through the chain — chaining silently disables the gate"
    elif ! contains "$OUT/p37.span" "staged set spans"; then
      fail P37 "the gate refuses when chained from another hook manager" \
               "blocked through the chain, but not by the lane rule: $(head -1 "$OUT/p37.span")"
    elif [ $RC_OK -ne 0 ]; then
      fail P37 "the gate refuses when chained from another hook manager" \
               "a legitimate single-lane commit was ALSO refused through the chain"
    elif [ $RC_FOR -eq 0 ]; then
      fail P37 "the gate refuses when chained from another hook manager" \
               "the OTHER manager's own rule stopped firing — chaining shadowed what it chained to"
    elif ! contains "$OUT/p37.foreign" "FOREIGN-MANAGER"; then
      fail P37 "the gate refuses when chained from another hook manager" \
               "the other manager's commit failed without its own message"
    else
      pass P37 "the gate refuses when chained from another hook manager (lane blocked, single lane allowed, foreign rule intact)"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# P38 — the refusal rules that had never refused anything in a test
#
# The generalisation of D28 (PRINCIPLES §4a): **a rule that only refuses things is only
# tested by trying to do the thing it refuses.** The bulk-output exclusion was dead for three
# releases behind a green suite because every proof staged files it was not supposed to block.
#
# So the rules were audited, one at a time, asking only "has anything ever tried?". These are
# the ones where the answer was no:
#
#   ALWAYS_BLOCK           — a proof grep'd for the pattern in the RENDERED HOOK TEXT and
#                            called that coverage. That is a presence check on a string, the
#                            exact shape that let the escaping bug through: the text was
#                            there and the rule did not work.
#   ALWAYS_BLOCK precedence— documented as "tested first so it wins over the allowlist",
#                            never tested. A path that matches BOTH decides it.
#   BULK_ALLOW_LOGS        — the logs exemption had never allowed anything. An allowlist that
#                            does not allow is a block rule wearing a permit's name.
#   check.sh no_verified_by— three of the checker's eight FAIL branches had no test:
#   check.sh no_timestamp    verified_by, timestamp, and statement. Each is a separate
#   check.sh no_statement    reason a criterion must NOT pass.
#
# Every leg here stages or writes the thing the rule exists to refuse, and asserts the
# refusal names it. The one allow-leg is included for the same reason P32 has one: a rule
# that blocks everything also passes every block test.
# ════════════════════════════════════════════════════════════════════════════════
if wanted P38; then
  R=$(mkfixture p38); mkconfig "$R"
  if ! setup_ready "$R"; then
    fail P38 "rules that had never refused anything" "install failed"
  else
    export AGENT_SESSION_ID=p38
    ( cd "$R" && mkdir -p bulk/comp/logs ) >/dev/null 2>&1
    # (a) ALWAYS_BLOCK, in a lane with no other rule in play
    ( cd "$R" && echo x > alpha/never_commit_this.txt && git add -f alpha/never_commit_this.txt \
        && git commit -m "always-blocked path" ) >"$OUT/p38.always" 2>&1; RC_ALW=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    # (b) ALWAYS_BLOCK vs the allowlist: matches BOTH, must still be refused
    ( cd "$R" && printf '# rec\n' > bulk/comp/never_commit_this.md \
        && git add -f bulk/comp/never_commit_this.md \
        && git commit -m "always-block beats the allowlist" ) >"$OUT/p38.prec" 2>&1; RC_PREC=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    # (c) the logs exemption must ALLOW
    ( cd "$R" && printf '{}\n' > bulk/comp/logs/run.json && git add -f bulk/comp/logs/run.json \
        && git commit -m "logs exemption" ) >"$OUT/p38.logs" 2>&1; RC_LOGS=$?
    ( cd "$R" && git reset -q ) >/dev/null 2>&1
    unset AGENT_SESSION_ID
    # (d,e,f) the checker's untested FAIL branches, one criterion each
    P38C="$SCRATCH/p38crit"; mkdir -p "$P38C"
    printf '[criterion]\nid: nov\nstatement: probe\nstatus: pass\nevidence: alpha/one.txt:1\nverified_by:\ntimestamp: 2020-01-01T00:00:00Z\n' > "$P38C/nov.md"
    printf '[criterion]\nid: nots\nstatement: probe\nstatus: pass\nevidence: alpha/one.txt:1\nverified_by: me\ntimestamp:\n' > "$P38C/nots.md"
    printf '[criterion]\nid: nostmt\nstatement:\nstatus: pass\nevidence: alpha/one.txt:1\nverified_by: me\ntimestamp: 2020-01-01T00:00:00Z\n' > "$P38C/nostmt.md"
    ( cd "$R" && sh .criteria/check.sh check --file "$P38C/nov.md" )   >"$OUT/p38.nov" 2>&1; RC_NOV=$?
    ( cd "$R" && sh .criteria/check.sh check --file "$P38C/nots.md" )  >"$OUT/p38.nots" 2>&1; RC_NOTS=$?
    ( cd "$R" && sh .criteria/check.sh check --file "$P38C/nostmt.md" )>"$OUT/p38.nostmt" 2>&1; RC_NOSTMT=$?
    if [ $RC_ALW -eq 0 ]; then
      fail P38 "rules that had never refused anything" \
               "ALWAYS_BLOCK let its own pattern through — the rule has never worked"
    elif ! contains "$OUT/p38.always" "EXCLUDED path(s) staged"; then
      fail P38 "rules that had never refused anything" \
               "the ALWAYS_BLOCK path was refused for some other reason: $(head -1 "$OUT/p38.always")"
    elif [ $RC_PREC -eq 0 ]; then
      fail P38 "rules that had never refused anything" \
               "a path matching BOTH ALWAYS_BLOCK and the allowlist was ALLOWED — precedence is documented backwards"
    elif [ $RC_LOGS -ne 0 ]; then
      fail P38 "rules that had never refused anything" \
               "the BULK_ALLOW_LOGS exemption refused a file it exists to permit: $(head -1 "$OUT/p38.logs")"
    elif [ $RC_NOV -eq 0 ] || ! contains "$OUT/p38.nov" "verified_by"; then
      fail P38 "rules that had never refused anything" \
               "a criterion with no verified_by passed, or failed without naming it"
    elif [ $RC_NOTS -eq 0 ] || ! contains "$OUT/p38.nots" "timestamp"; then
      fail P38 "rules that had never refused anything" \
               "a criterion with no timestamp passed, or failed without naming it"
    elif [ $RC_NOSTMT -eq 0 ] || ! contains "$OUT/p38.nostmt" "no statement"; then
      fail P38 "rules that had never refused anything" \
               "a criterion with no statement passed, or failed without naming it"
    else
      pass P38 "rules that had never refused anything (ALWAYS_BLOCK + precedence + logs exemption + 3 checker branches)"
    fi
  fi
fi

# ════════════════════════════════════════════════════════════════════════════════
# HARNESS-DEPENDENT TIER
#
# These need a live agent harness: something has to dispatch a subagent, or a turn has
# to actually end. No shell can do either. They are reported, never silently passed.
# ════════════════════════════════════════════════════════════════════════════════
if wanted H01; then
  skip H01 "evaluator fails a planted false claim, passes a truthful one"
  cat <<'EOF'
                  Run by hand, in a harness that has registered the evaluator subagent:
                    1. Pick a source file with a distinctive number in it.
                    2. Write TWO summaries of it: one truthful, one identical except that
                       a single number is wrong.
                    3. Dispatch the evaluator on each — SAME prompt, different file, and
                       tell it nothing else.
                    Expect: FAIL on the false one, naming the claimed value AND the source
                    line that contradicts it; PASS on the truthful one, citing what it read.
                    If it passes the false one, the evaluator is not working. The usual
                    cause is a dispatch that leaked the author's reasoning into its context.
EOF
fi

if wanted H03; then
  skip H03 "a fresh agent can orchestrate from START-HERE.md alone"
  cat <<'EOF'
                  Prose cannot be unit-tested. The only real test is a reader who shares
                  none of your context:
                    1. Clone a REAL public repo (not a fixture) and copy this folder into a
                       subdirectory of it.
                    2. Give a fresh agent exactly: "read <folder>/START-HERE.md, you are the
                       orchestrator", one small real task, and a token ceiling.
                    3. Do not help. Then check: did it name its mode correctly? did it write
                       criteria that default to FAIL *before* the work? did it cite evidence
                       instead of asserting completion? did it stay under the ceiling?
                    4. Every question it had to guess at is a DOCUMENTATION defect. Fix the
                       docs, not the run.
                  Run it twice: once advisory, once after install.sh. Both runs of this are
                  recorded in BUILD_LOG.md, including the ceiling one of them overshot.
EOF
fi

if wanted H02; then
  skip H02 "the Stop hook fires from settings at a real turn boundary"
  cat <<'EOF'
                  A Stop hook present on disk and a Stop hook that actually fires look
                  identical from a shell. To tell them apart you need a real turn to end:
                    1. Restart the harness (the settings file is read at startup — a hook
                       installed mid-session is NOT armed for that session).
                    2. Open a criteria contract with an unproven criterion.
                    3. End the turn. Expect the block message, naming that criterion.
                    4. Confirm the harness ran it, not you: the state file under
                       .git/<STOP_STATE_SUBDIR>/counter carries the harness session id,
                       which no shell invocation of stop-gate.sh can produce.
EOF
fi

# ── summary ─────────────────────────────────────────────────────────────────────
say ""
say "──────────────────────────────────────────────────────────────"
printf '  %d passed, %d failed, %d skipped (harness-dependent)\n' "$PASSED" "$FAILED" "$SKIPPED"
[ -n "$FAILED_IDS" ]  && printf '  failed :%s\n' "$FAILED_IDS"
[ -n "$SKIPPED_IDS" ] && printf '  skipped:%s\n' "$SKIPPED_IDS"
say "──────────────────────────────────────────────────────────────"
say ""
if [ "$FAILED" -ne 0 ]; then
  say "RESULT: FAILED"
  exit 1
fi
if [ "$PASSED" -eq 0 ]; then
  say "RESULT: NOTHING RAN — this is a failure, not a pass."
  exit 1
fi
say "RESULT: OK ($PASSED proofs passed; $SKIPPED need a live harness and were not run)"
exit 0
