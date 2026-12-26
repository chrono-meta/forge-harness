#!/usr/bin/env bash
# universal_guard_check.sh — known-pair anchor for the pre-commit UNIVERSAL guards.
#
# WHAT IT PINS (2026-07-26, N=5 of the gate-locality class):
#   The confidentiality/privacy guards in templates/.git-hooks/pre-commit are SURFACE-scoped
#   ("content is being committed to a public repo"), NOT 4-axis-scoped ("an FH asset changed").
#   They used to be authored below the `exit 0  # No FH assets staged` line, so their scope
#   silently inherited the 4-axis classifier's asset pathspec: a commit staging only non-asset
#   paths skipped the confidentiality scan entirely. Measured then: 46/241 tracked files (19.1%)
#   unscannable that way, 32 also outside npm files[] (no publish-time backstop either).
#   This anchor fails if that coupling is ever reintroduced.
#
#   It also pins the credential-SHAPE patterns imported the same day from the cross-audited sister
#   asset PromptPartner/agentsmith (tracks/_audit/session_2026_07_26_agentsmith-sister.md), and the
#   single measured false positive they carry (the AWS documentation key), so a future pattern edit
#   cannot silently re-open either direction.
#
# WHY BOTH DIRECTIONS ARE PINNED: a gate is only calibrated if it separates a known-positive from
# a known-negative. Pinning blocks alone would let an over-broad pattern pass this check while
# training PUBLIC_SURFACE_OK into muscle memory — an over-blocking gate is a disarmed gate.
#
# Runs in a THROWAWAY git repo (mktemp): it never touches this repo's index or worktree.
# Usage: bash scripts/universal_guard_check.sh    → exit 0 all pairs hold, 1 otherwise.
set -uo pipefail

unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR 2>/dev/null || true
# The anchor measures the hook as it behaves by DEFAULT. A caller that exported an override (a commit made with
# PUBLIC_SURFACE_OK=1 that stages the hook) used to pass it into the sandboxed hook, which then let its own
# planted leaks through and broke the known pairs (rc=1 for a reason unrelated to the change — pmh-dev #91 ②,
# 2026-11-15). Lane: scripts/test_guard_anchor_override_env_lanes.sh.
unset PUBLIC_SURFACE_OK DESTRUCTIVE_OP_OK FH_NOVELTY_OK MAIN_PUSH_OK PUSH_ZONE_OK TAG_VERSION_OK TRACKS_GITLINK_OK TRACKS_PUBLIC_OK 2>/dev/null || true
# Every PSA_* input too (codex R2: PSA_ALLOWLIST suppressed a planted positive) — by prefix, so a new PSA_ input
# cannot slip past a hand-written list. The scan library sets the ones it needs itself.
for _v in $(compgen -v | grep '^PSA_'); do unset "$_v"; done; unset _v

REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
HOOK="$REPO_ROOT/templates/.git-hooks/pre-commit"
DEFAULTS="$REPO_ROOT/.claude/rules/.public-surface-patterns.defaults"

[ -f "$HOOK" ]     || { echo "❌ FAIL — hook not found: $HOOK"; exit 1; }
[ -f "$DEFAULTS" ] || { echo "❌ FAIL — pattern defaults not found: $DEFAULTS"; exit 1; }

SANDBOX=$(mktemp -d) || { echo "❌ FAIL — mktemp"; exit 1; }
trap 'rm -rf "$SANDBOX"' EXIT

# ── Test the STAGED blob, not the worktree copy (cross-family audit finding, 2026-07-26) ──
# A pre-commit anchor that reads the worktree is bypassable: stage a regressed hook or pattern
# file, restore the worktree copy, and the anchor validates content the commit will not contain.
# When a path is staged, extract its staged blob and test THAT. Falls back to the worktree copy
# when the path is not staged (the ordinary "just run the check" case). Fails CLOSED if a staged
# blob exists but cannot be read — an unreadable subject is not a passing subject.
#
# `-c core.quotePath=false --no-renames` for the same two reasons the hook uses them: git quotes
# non-ASCII paths (so a name-match silently fails), and with rename detection ON a `git mv` of a
# protected file reports only the DESTINATION — the anchor then found the old path "not staged",
# fell back to the intact worktree copy, and passed a commit that deletes the very hook it guards
# (cross-family audit R2, 2026-07-26). With --no-renames the move shows up as a deletion of the
# protected path, which is caught below and fails closed.
stage_or_worktree() {  # <repo-relative path> <dest> ; echoes the source used
  local rel="$1" dest="$2" status
  status=$(git -C "$REPO_ROOT" -c core.quotePath=false diff --cached --name-status --no-renames 2>/dev/null \
           | LC_ALL=C awk -F'\t' -v f="$rel" '$2 == f { print $1; exit }')  # 로케일 접힘 방지(경로 비교)
  case "$status" in
    D) echo deleted-from-index; return 1 ;;   # the protected file is being REMOVED — never a pass
    '') : ;;                                  # not staged → worktree copy is what a commit keeps
    *)
      if git -C "$REPO_ROOT" show ":$rel" > "$dest" 2>/dev/null && [ -s "$dest" ]; then
        echo staged; return 0
      fi
      echo unreadable-staged; return 1 ;;
  esac
  cp "$REPO_ROOT/$rel" "$dest" 2>/dev/null && { echo worktree; return 0; }
  echo missing; return 1
}

HOOK_SRC=$(stage_or_worktree "templates/.git-hooks/pre-commit" "$SANDBOX/.hook-under-test") || {
  echo "❌ FAIL — pre-commit blob unreadable ($HOOK_SRC) — fail-closed."; exit 1; }
DEF_SRC=$(stage_or_worktree ".claude/rules/.public-surface-patterns.defaults" "$SANDBOX/.defaults-under-test") || {
  echo "❌ FAIL — pattern defaults blob unreadable ($DEF_SRC) — fail-closed."; exit 1; }
HOOK="$SANDBOX/.hook-under-test"
DEFAULTS="$SANDBOX/.defaults-under-test"

git -C "$SANDBOX" init -q 2>/dev/null
git -C "$SANDBOX" config user.email "test@example.com"
git -C "$SANDBOX" config user.name "test"
mkdir -p "$SANDBOX/.claude/rules" "$SANDBOX/scripts"
cp "$DEFAULTS" "$SANDBOX/.claude/rules/.public-surface-patterns.defaults"
# The hook now sources the shared scan library, so the sandbox needs it too. When it was missing,
# the gate correctly failed closed — and 3 of the "clean" pairs still scored PASS because the oracle
# below did not recognise "scanner cannot run" as a not-armed state. Both were fixed together.
cp "$REPO_ROOT/scripts/psa_scan_lib.sh" "$SANDBOX/scripts/psa_scan_lib.sh" 2>/dev/null \
  || { echo "❌ FAIL — scripts/psa_scan_lib.sh missing — fail-closed."; exit 1; }
# An initial commit so the hook's staged-vs-HEAD steps have a HEAD to diff against. Without it
# they emit "fatal: ambiguous argument 'HEAD'" — harmless to the verdicts here, but noise in a
# check whose whole job is to make a real signal legible.
printf 'sandbox\n' > "$SANDBOX/.seed"
git -C "$SANDBOX" add .seed >/dev/null 2>&1
git -C "$SANDBOX" commit -qm seed >/dev/null 2>&1

# Synthetic operator literal — this file is public, so the anchor must NOT name the real one.
OVERRIDE="$SANDBOX/.psa_override"
printf 'HIGH\tzzsynthoperator\n' > "$OVERRIDE"

FAILED=0

# Every content a case expects to BLOCK is appended here, so the pair-coverage check at the end can
# ask, per HIGH row of the defaults, whether some BLOCK case actually matches that row.
LEAK_LOG="$SANDBOX/.leak-contents"
: > "$LEAK_LOG" || { echo "❌ FAIL — cannot write $LEAK_LOG — fail-closed."; exit 1; }

# run_case <name> <path> <content> <expect: leak|clean>
run_case() {
  local name="$1" path="$2" content="$3" expect="$4" out hasleak
  [ "$expect" = "leak" ] && printf '%s\n' "$content" >> "$LEAK_LOG"
  mkdir -p "$SANDBOX/$(dirname "$path")" 2>/dev/null
  printf '%s\n' "$content" > "$SANDBOX/$path"
  git -C "$SANDBOX" add -- "$path" >/dev/null 2>&1
  out=$(cd "$SANDBOX" && PSA_PATTERNS="$OVERRIDE" bash "$HOOK" 2>&1); local rc=$?
  # ORACLE (hardened after a cross-family audit, 2026-07-26): "no leak line" alone is NOT a safe
  # proxy for "verified clean" — it also describes a hook that errored, exited early, or never
  # reached the scan. That conflation would score an un-run gate as a passing one, which is the
  # exact failure mode this anchor exists to detect. So a `clean` verdict additionally REQUIRES
  # proof that the confidentiality scan actually ran and reported a pass. Anything else is
  # INCONCLUSIVE, and inconclusive fails.
  if printf '%s' "$out" | grep -qE '❌ (HIGH|MED|LOW) leak'; then
    # A printed finding that still exits 0 is a REPORT, not a gate (R3 audit, 2026-07-26). Dropping
    # a FAILED=1 would keep every leak line intact while the commit sails through, and an oracle
    # that reads only the text would call that a pass. The leak verdict therefore requires the
    # hook to have actually blocked.
    if [ "$rc" -ne 0 ]; then hasleak=leak; else hasleak=leak-printed-but-NOT-blocked; fi
  elif printf '%s' "$out" | grep -qF '[Confidentiality] public-surface scan'; then
    if printf '%s' "$out" | grep -qE '(INACTIVE|INCOMPLETE|unusable pattern|cannot run|scanner cannot)'; then
      hasleak=inconclusive-gate-not-armed
    else
      hasleak=clean
    fi
  else
    hasleak=inconclusive-scan-never-ran
  fi
  git -C "$SANDBOX" rm -q --cached -- "$path" >/dev/null 2>&1
  rm -f "$SANDBOX/$path"
  if [ "$hasleak" = "$expect" ]; then
    echo "  ✅ $name (expected $expect)"
  else
    echo "  ❌ $name — expected $expect, got $hasleak"
    printf '%s\n' "$out" | sed 's/^/       | /' | head -12
    FAILED=1
  fi
}

echo "[universal-guard] known-pair anchor (throwaway repo: $SANDBOX)"

# ── Pair 1: the closed hole. Same private token, asset vs non-asset path. ──
# The non-asset case must use a path the 4-axis classifier does NOT claim — the pair's whole
# point is that the universal guards fire on BOTH classes, so if both sides are assets the
# contrast is gone and the pair stops discriminating.
# 🟥 It was README.md until 2026-08-28, which worked only while README matched no bucket. When
# README became a CARVEOUT that day the pair silently lost its non-asset half — and it stayed
# GREEN, because run_case scores the leak dimension (`hasleak`), not the exit code. A pair can
# keep passing after it has stopped measuring what it was built to measure.
# Before the 2026-07-26 fix this case produced zero output and exit 0. If the guards are ever
# moved back below the early exit, THIS is the case that goes clean and fails the anchor.
run_case "non-asset path, private token   → BLOCK" \
         "notes.md" "see zzsynthoperator/home" "leak"
run_case "asset path,     private token   → BLOCK" \
         "CATALOG.md" "see zzsynthoperator/home" "leak"

# ── Pair 2: no over-blocking. Ordinary content on both path classes stays clean. ──
run_case "non-asset path, clean content   → PASS " \
         "notes.md" "ordinary documentation, nothing private" "clean"
run_case "asset path,     clean content   → PASS " \
         "CATALOG.md" "ordinary catalog entry, nothing private" "clean"

# ── Pair 3: credential shapes (imported 2026-07-26) vs the documentation key that must not fire. ──
# The BLOCK fixtures are ASSEMBLED AT RUNTIME from split literals, so this file's own bytes never
# contain a matching shape. Same trick the repo already uses to keep a scanner scannable (see
# .public-surface-patterns.defaults §self-match, and agentsmith's leak-gate TERMS): a fixture file
# excluded from the scan would be a hole a real secret could sit in, so it is not excluded — it is
# written so there is nothing to find. Do not "simplify" these back into single literals.
AWS_FIXTURE="AKIA""1234567890ABCDEF"
PAT_FIXTURE="ghp""_abcdefghijklmnopqrstuvwxyz012345"
run_case "AWS key shape                   → BLOCK" \
         "README.md" "aws_key = $AWS_FIXTURE" "leak"
# The documentation key is left as a plain literal on purpose: it MUST be exempted by
# PSA_PLACEHOLDER, so its presence here is itself part of the test.
run_case "AWS DOC example key             → PASS " \
         "README.md" "example only: AKIAIOSFODNN7EXAMPLE" "clean"
run_case "GitHub PAT shape                → BLOCK" \
         "README.md" "token $PAT_FIXTURE" "leak"
run_case "documented PAT placeholder      → PASS " \
         "README.md" "export GH_TOKEN=ghp_xxxx" "clean"

# ── Pair 4: MODERN token formats. Every one of these scanned CLEAN against the first import —
# the borrowed pattern list predates them. Same runtime-assembly rule as above.
FGPAT_FIXTURE="github""_pat_11ABCDEFGHIJKLMNOPQRST_abcdefghijklmnopqrstuvwxyz0123456789ABCDEFGH"
XAPP_FIXTURE="xapp""-1-A1234567890-B1234567890-abcdefghijklmnop"
SKPROJ_FIXTURE="sk""-proj-abcdefghijklmnopqrstuvwxyz1234567890"
run_case "GitHub fine-grained PAT         → BLOCK" \
         "README.md" "gh = $FGPAT_FIXTURE" "leak"
run_case "Slack app-level token           → BLOCK" \
         "README.md" "slack = $XAPP_FIXTURE" "leak"
run_case "OpenAI project key              → BLOCK" \
         "README.md" "openai = $SKPROJ_FIXTURE" "leak"

# ── Pair 4-b: one fixture for every remaining HIGH row of .public-surface-patterns.defaults.
# Measured 2026-12-26: dropping any ONE of these six rows from a copy of the defaults left both
# anchors (this file and prepush_guard_check.sh) green — nothing pinned them. Each fixture below is
# built to match ITS OWN row and no other row in the defaults (sk-ant-… breaks the alnum `sk-` class at
# its second hyphen; the alnum `sk-` fixture has no second hyphen), so removing a row turns exactly
# its case red. Same runtime-assembly rule as Pair 3: the split literals keep this file's own bytes
# free of every shape.
PEM_FIXTURE="-----BEGIN RSA ""PRIVATE KEY-----"
ASIA_FIXTURE="ASIA""1234567890ABCDEF"
XOXB_FIXTURE="xoxb""-1234567890-abcdefghijklmnop"
SKALNUM_FIXTURE="sk""-abcdefghijklmnopqrstuvwxyz123456"
SKANT_FIXTURE="sk""-ant-api03-abcdefghijklmnopqrstuvwxyz"
AIZA_FIXTURE="AIza""SyA1234567890abcdefghijklmnopqrstuv"
run_case "PEM private key header          → BLOCK" \
         "README.md" "$PEM_FIXTURE" "leak"
run_case "AWS temporary (STS) key shape   → BLOCK" \
         "README.md" "aws_sts = $ASIA_FIXTURE" "leak"
run_case "Slack bot token                 → BLOCK" \
         "README.md" "slack_bot = $XOXB_FIXTURE" "leak"
run_case "OpenAI legacy key (alnum sk-)   → BLOCK" \
         "README.md" "openai_legacy = $SKALNUM_FIXTURE" "leak"
run_case "Anthropic API key               → BLOCK" \
         "README.md" "anthropic = $SKANT_FIXTURE" "leak"
run_case "Google API key                  → BLOCK" \
         "README.md" "google = $AIZA_FIXTURE" "leak"

# ── Pair 5: the exemption must be the EXACT documented key, not "anything ending in EXAMPLE".
# A shape-shaped exemption let a validly-shaped key pass merely by ending in EXAMPLE.
NEAR_MISS="AKIA""000000000EXAMPLE"
run_case "AWS key merely ENDING 'EXAMPLE'  → BLOCK" \
         "README.md" "aws = $NEAR_MISS" "leak"

# ── Pair 5-b: a placeholder must not SHIELD a real token later on the same line. pre-commit took
# only the first match per line, so `<doc key> then <real key>` scanned clean — fixed in the
# pre-push copy first and not propagated here until an R7 sweep found it. Pinned in both anchors now.
run_case "placeholder BEFORE real, one line → BLOCK" \
         "README.md" "AKIAIOSFODNN7EXAMPLE then $AWS_FIXTURE" "leak"

# ── Pair 6: instrument-fault states must FAIL CLOSED, not print a warning and pass. ──
# Each of these previously passed at commit time while BLOCKING at publish time — the two copies
# of this logic had diverged in leniency. run_state_case swaps the pattern source rather than the
# staged content, so it needs its own runner.
run_state_case() {  # <name> <override-content|__NONE__> <defaults:keep|drop> <expect-exit: block|pass> [expect-verdict-substring]
  # The 5th arg exists because exit code alone cannot see this defect class: a scan whose
  # operator-literal layer never ran exits 0 and used to print the same `✅ PASS` as a scan where
  # every layer ran. Identical verdicts for different amounts of measurement is the fail-open —
  # so the anchor has to read the verdict LINE, not just the status.
  local name="$1" ovc="$2" defmode="$3" expect="$4" want="${5:-}" out rc got
  # 🟥 The carrier file must be a path the 4-axis gate does NOT classify — this lane is testing
  # the public-surface scan, not the gate, so a HEAVY/CARVEOUT path would make every case here
  # demand an Axes-2+3 marker and report "expected pass, got block".
  # It used to be README.md, and that worked ONLY because README matched none of the gate's
  # three buckets — i.e. this lane was green *because of* the blind spot closed on 2026-08-28.
  # `notes.md` is deliberately unclassified: same extension (scan behaviour identical), no bucket.
  printf 'operator literal zzsynthoperator\n' > "$SANDBOX/notes.md"
  git -C "$SANDBOX" add -- notes.md >/dev/null 2>&1
  local ov="$SANDBOX/.psa_state_override"
  if [ "$ovc" = "__NONE__" ]; then rm -f "$ov"; else printf '%s\n' "$ovc" > "$ov"; fi
  local defbak="$SANDBOX/.defaults.bak"
  if [ "$defmode" = drop ]; then mv "$SANDBOX/.claude/rules/.public-surface-patterns.defaults" "$defbak" 2>/dev/null; fi
  out=$(cd "$SANDBOX" && PSA_PATTERNS="$ov" bash "$HOOK" 2>&1); rc=$?
  if [ "$defmode" = drop ]; then mv "$defbak" "$SANDBOX/.claude/rules/.public-surface-patterns.defaults" 2>/dev/null; fi
  git -C "$SANDBOX" rm -q --cached -- notes.md >/dev/null 2>&1; rm -f "$SANDBOX/notes.md" "$ov"
  if [ "$rc" -ne 0 ]; then got=block; else got=pass; fi
  if [ "$got" != "$expect" ]; then
    echo "  ❌ $name — expected $expect, got $got (exit $rc)"
    printf '%s\n' "$out" | sed 's/^/       | /' | head -10
    FAILED=1
  elif [ -n "$want" ] && ! printf '%s' "$out" | grep -qF "$want"; then
    echo "  ❌ $name — exit was $got but the verdict line did not say: $want"
    printf '%s\n' "$out" | grep -E 'PASS|PARTIAL|Confidentiality' | sed 's/^/       | /' | head -5
    FAILED=1
  else
    echo "  ✅ $name (expected $expect${want:+, verdict names \"$want\"})"
  fi
}
run_state_case "no patterns at all (instrument down) → BLOCK" "__NONE__" drop  block
run_state_case "malformed regex in override          → BLOCK" "HIGH	zzsynth[" keep block
# 2026-08-06 — this state still PASSES (a commit is reversible; blocking every fresh clone's first
# commit is what trains the override into a reflex), but it may no longer CLAIM a clean scan. Pinned
# as a pair so the label cannot drift back to a bare PASS, and so an unconditional PARTIAL — which
# would be just as wrong — is caught by the control below it.
run_state_case "empty override + defaults present    → PASS " ""              keep pass "PARTIAL"
run_state_case "control: override PRESENT, no hit    → PASS " "HIGH	zzunrelatedliteral" keep pass "✅ PASS"

# ── Pair 7: pattern-ROW malformations that are not invalid regex. Each of these used to be skipped
# in silence, i.e. a detector the author believed in that never existed, and a scan that certified
# clean. Both forms are trivially produced by hand-editing the gitignored override.
run_state_case "row with a SPACE instead of a TAB    → BLOCK" "HIGH zzsynthoperator" keep block
run_state_case "row with a CRLF line ending          → BLOCK" "HIGH	zzsynth[$(printf '\r')" keep block

# ── Pair 8: non-ASCII staged filename. git quotes it by default; a quoted name matches no real
# file, so the scan skipped the file entirely. This repo's operator works in Korean — the class is
# routine here, not exotic.
run_case "non-ASCII filename, credential  → BLOCK" \
         "유출.md" "aws = $AWS_FIXTURE" "leak"
run_case "non-ASCII filename, clean       → PASS " \
         "유출.md" "평범한 문서, 비밀 없음" "clean"

# ── Pair 8-b: a C-QUOTED path (backslash in the name). `core.quotePath=false` handles non-ASCII,
# but git still C-quotes a backslash, and a quoted spelling matches no real file — so the file was
# never scanned. R5 closed this with NUL-delimited iteration; a later refactor silently reverted the
# loop to a line-oriented read and reopened it, which its own cross-family pass caught. Pinned so the
# next refactor cannot revert it quietly.
run_case "backslash in filename, credential → BLOCK" \
         'back\slash.md' "aws = $AWS_FIXTURE" "leak"

# ── Pair 9: rename-AWAY of the protected file. `git mv`-ing the hook out of its gated path used to
# report only the DESTINATION, so the classifier saw no gate edit and the anchor fell back to the
# intact worktree copy — a commit could delete the gate while the gate reported PASS.
echo "  … rename-away of the protected path:"
RA=$(mktemp -d)
mkdir -p "$RA/templates/.git-hooks" "$RA/.claude/rules" "$RA/scripts"
cp "$HOOK" "$RA/templates/.git-hooks/pre-commit"
cp "$DEFAULTS" "$RA/.claude/rules/.public-surface-patterns.defaults"
cp "$0" "$RA/scripts/universal_guard_check.sh" 2>/dev/null || true
( cd "$RA" && git init -q && git config user.email t@example.com && git config user.name t \
  && git add -A >/dev/null 2>&1 && git commit -qm seed >/dev/null 2>&1 \
  && git mv templates/.git-hooks/pre-commit pre-commit.disabled >/dev/null 2>&1 \
  && git show HEAD:templates/.git-hooks/pre-commit > templates/.git-hooks/pre-commit 2>/dev/null \
  && chmod +x templates/.git-hooks/pre-commit ) || true
# The worktree copy is RESTORED after staging the move — that is the actual bypass being pinned
# (index says "gate deleted", worktree says "gate intact"). Without the restore the nested anchor
# aborts earlier on "hook not found" and the pair would pass for the wrong reason, leaving the
# staged-blob rename logic unpinned (R3 audit, 2026-07-26).
if ( cd "$RA" && bash scripts/universal_guard_check.sh >/dev/null 2>&1 ); then
  echo "  ❌ rename-away of the gate                → expected BLOCK, anchor PASSED"
  FAILED=1
else
  echo "  ✅ rename-away of the gate                (expected BLOCK)"
fi
rm -rf "$RA"

# ── Pair 10: every HIGH row of the defaults has a BLOCK case that ACTUALLY MATCHES it. ──
# Not a count. 2026-12-26 measurement: six HIGH rows had no fixture, so deleting any one of them left
# this anchor green. Pair 4-b closed those six; this closes the class — a HIGH row added later without
# a matching BLOCK case turns this anchor red. Matched the way the scanner matches (grep -iE over the
# case content). What it does NOT establish: that the case BLOCKS *because of* that row — a fixture
# that also hits another row would still pass here; the row-removal measurement is what checks that.
echo "  … every HIGH row of the defaults is matched by a BLOCK case:"
_hrows=0; _hpaired=0
# Read the rows first and check that the read succeeded: a producer that fails part-way inside a
# process substitution would leave the loop with SOME rows and no error (pipefail does not reach it).
_hlist=$(grep '^HIGH	' "$DEFAULTS"); _hx=$?
if [ "$_hx" -ge 2 ]; then
  echo "  ❌ could not read HIGH rows from $DEFAULTS (grep rc=$_hx) — coverage not measured"
  FAILED=1; _hlist=""
fi
while IFS= read -r _hre; do
  _hre="${_hre#HIGH	}"
  _hre="${_hre%$'\r'}"        # psa_load strips a trailing CR; match the row the scanner actually uses
  [ -n "$_hre" ] || continue
  _hrows=$((_hrows + 1))
  if grep -qiE -- "$_hre" "$LEAK_LOG" 2>/dev/null; then
    _hpaired=$((_hpaired + 1))
  else
    _hg=$?
    if [ "$_hg" -ge 2 ]; then
      echo "  ❌ grep failed (rc=$_hg) on HIGH row: $_hre — cannot tell whether it is paired"
    else
      echo "  ❌ HIGH row with no BLOCK case that matches it: $_hre"
      echo "       add a run_case … \"leak\" whose content matches this row (assemble it from split literals)"
    fi
    FAILED=1
  fi
done <<< "$_hlist"
if [ "$_hrows" -eq 0 ]; then
  echo "  ❌ no HIGH row read from $DEFAULTS — the coverage check measured nothing (not a pass)"
  FAILED=1
elif [ "$_hpaired" -eq "$_hrows" ]; then
  echo "  ✅ $_hpaired/$_hrows HIGH rows each matched by a BLOCK case"
fi

echo
if [ "$FAILED" -eq 0 ]; then
  echo "[universal-guard] ✅ all known pairs hold"
  exit 0
fi
echo "[universal-guard] ❌ BLOCKED — a known pair broke."
echo "  A BLOCK→PASS flip means the guard stopped covering a surface it declares it covers."
echo "  A PASS→BLOCK flip means a pattern got over-broad; over-blocking disarms the gate by"
echo "  training the PUBLIC_SURFACE_OK override into routine use. Fix the cause, not the pair."
exit 1
