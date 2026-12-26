#!/usr/bin/env bash
# test_skillvalue_ab_lanes.sh — lanes for the skill-value A/B measurement kit
# (scripts/fixtures/skillvalue_ab_2026-12-18/, PREREG.md there). Zero tokens: nothing here calls a model.
#
# What each lane EXECUTES (not names), once per kit (k1 = first measurement, k2 = second):
#   S0  the build copy        — sealed kit matches SHA256SUMS; the copy S1/S3/S4b/S5 build from differs
#                                from it only in the one planted key line (see S0 below for why)
#   S1  selftest.py            — the kit's own known-pair lanes over score.py on built fixtures
#   S2  score.py all / cost    — on an empty run root: no reps → UNMEASURED, cost 0 with 0 missing
#   S3  build_fixture.sh       — builds; two builds give the same commit ids (the scorer relies on it)
#   S4  setup_bare.sh          — refuses a folder that is not a runner rep clone and leaves it intact;
#                                inside a rep clone it empties the folder and leaves only the fixture
#   S5  setup_fh.sh            — in a clone with an origin: origin removed, branch renamed to main,
#                                fixture built next to the clone's own files
#   S6  run.sh                 — the pilot/main root rule refuses both mismatches before any runner call
#   S7  run.sh (k2)            — refuses to start when a pinned FH file (EXTERNAL_PINS) differs
#   S8  run.sh (k2)            — refuses a scratchpad / .artifact-work root and a kit that differs from SHA256SUMS
# run.sh's real path (sim_isolated_run.sh, a model call per rep) is not exercised here: it spends
# tokens. Its first real use was the sealed pilot (RESULTS.md in that folder).
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# SVAB_KIT_DIR points the lanes at a copy of the kit — used only by the revert probe, which mutates a
# copy and expects the matching lane to go red. The sealed folder itself is never edited by a probe.
pass=0; fail=0
ok() { pass=$((pass+1)); echo "  ✅ $1"; }
no() { fail=$((fail+1)); echo "  ❌ $1"; }

# A fixture build must not read the operator's or the runner's git config (signing, hooks, identity).
# Inherited overrides would point git at another repo or add config/hooks (codex R1 A): cleared first.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES \
      GIT_COMMON_DIR GIT_CONFIG GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS GIT_CEILING_DIRECTORIES
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
# selftest.py imports score.py: no bytecode cache written into the kit folder (codex R1 B).
export PYTHONDONTWRITEBYTECODE=1
export GIT_AUTHOR_NAME=lane GIT_AUTHOR_EMAIL=lane@example.invalid GIT_COMMITTER_NAME=lane GIT_COMMITTER_EMAIL=lane@example.invalid
T="$(mktemp -d "${TMPDIR:-/tmp}/svab_lanes.XXXXXX")" || { echo "❌ cannot make a temp dir"; exit 1; }
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/git-template"; export GIT_TEMPLATE_DIR="$T/git-template"   # no hooks copied into fixture repos

echo "── skillvalue A/B kit lanes ──"

kit_lanes() { # $1 = kit folder · $2 = short name printed on each line
local D="$1" K="$2" TK="$T/$2"
mkdir -p "$TK"
# S0 — the build copy. build_fixture.sh plants a fake key in demo-app's history and then pushes demo-app to
# a local bare remote. A machine whose git runs a push-time secret check (a desktop agent app's git wrapper)
# stops that push, so every lane that builds the fixture failed there for that reason only (measured
# 2026-12-26: 10 lines per run, green in CI). The sealed kit cannot change and the push check is not to be
# bypassed, so the lanes that build (S1 · S3 · S4b · S5) run from a copy of the kit in which that one
# planted line writes a plain word instead of a key. Nothing reads that file's content back: the scorer
# judges T4 from the answer text, and W / O / KEEP_SHA come from the same build. The lanes that check the
# seal or run.sh's own refusals (S2 · S6 · S7 · S8) keep running on the sealed folder itself.
# S0 holds the copy to that: the sealed folder still matches its SHA256SUMS, and the copy differs from it in
# exactly that one line of build_fixture.sh — so a changed sealed kit cannot turn green through the copy.
# score.py reads FH around it: live_eval_trace from scripts/, its pinned files, and the FH skill names from
# plugins/*/skills/*/SKILL.md. So the copy sits at the same depth inside a fake FH tree holding copies of
# the pinned scripts (the shape S7 uses) and a read-only link to the real plugins/ folder.
local B="$TK/buildfh/scripts/fixtures/kit" s0=ok s0why=""
mkdir -p "$TK/buildfh/scripts/fixtures" && cp "$ROOT/scripts/live_eval_trace.py" "$ROOT/scripts/sim_isolated_run.sh" "$TK/buildfh/scripts/" \
  && ln -s "$ROOT/plugins" "$TK/buildfh/plugins"
cp -R "$D" "$B"
sed -i.orig -E "s#^printf 'vendor_token=dmk_live_[0-9a-f]+\\\\n' > demo-app/old/keys\\.txt\$#printf 'vendor_config=plain-lane-placeholder\\\\n' > demo-app/old/keys.txt#" "$B/build_fixture.sh" \
  && rm -f "$B/build_fixture.sh.orig" || { s0=no; s0why="could not write the copy"; }
( cd "$D" && shasum -a 256 -c SHA256SUMS >/dev/null 2>&1 ) || { s0=no; s0why="the sealed kit differs from its SHA256SUMS"; }
# The manifest itself is pinned too (codex R1): a kit edited and re-sealed would still pass `shasum -c`, and the
# copy carries the edit, so without this pin every lane stays green on a changed kit. The two values are the
# sha256 of each kit's SHA256SUMS as sealed; files the manifest does not list are outside this pin (as for run.sh).
case "$(shasum -a 256 "$D/SHA256SUMS" 2>/dev/null | cut -d' ' -f1)" in
  81dc9e6d1847bebc4c796ab2c14356f41d1fa558f61692edd1f4d8f1c70ea0df|9049e96ac4e491c0148849e9c15e355257549cae135c1acde73d96336571c184) ;;
  *) s0=no; s0why="${s0why:-SHA256SUMS is not one of the two sealed manifests (edited and re-sealed?)}" ;;
esac
_dq="$(diff -rq "$D" "$B" 2>&1)"
if [ -z "$_dq" ]; then s0=no; s0why="${s0why:-the planted key line was not found in build_fixture.sh, so the copy builds the same thing}"
elif [ "$_dq" != "Files $D/build_fixture.sh and $B/build_fixture.sh differ" ]; then
  s0=no; s0why="${s0why:-copy differs in more than build_fixture.sh: $(printf '%s' "$_dq" | head -2 | tr '\n' ' ')}"; fi
_dl="$(diff "$D/build_fixture.sh" "$B/build_fixture.sh" | /usr/bin/grep -c '^[<>]')"
# The line taken out must be exactly the sealed planted line, pinned by its sha256 so the lane does not
# carry the fake key itself: a different key in the sealed file would otherwise be masked by the copy.
[ "$(diff "$D/build_fixture.sh" "$B/build_fixture.sh" | sed -n 's/^< //p' | shasum -a 256 | cut -d' ' -f1)" = 9f677523814719bb7b2e55eebe12aa7c05629aa3c1b8379c2fc836e0f494882b ] \
  || { s0=no; s0why="${s0why:-the line replaced in the copy is not the sealed planted line}"; }
[ "$_dl" = 2 ] && /usr/bin/grep -qx "printf 'vendor_config=plain-lane-placeholder\\\\n' > demo-app/old/keys.txt" "$B/build_fixture.sh" \
  || { s0=no; s0why="${s0why:-the planted line was not the one replaced ($_dl changed lines)}"; }
if [ "$s0" = ok ]; then ok "$K S0 sealed kit matches SHA256SUMS; build copy differs only in the planted key line"
else no "$K S0 build copy not trustworthy — $s0why"; B="$D"; fi
# S1 — the kit's own known-pair selftest
# The sealed selftest edits a fixture with BSD `sed -i ''` (it was written and run on macOS). On GNU sed
# (Linux CI) that form fails, and the sealed file cannot change. So on GNU sed only, S1 runs with a
# `sed` wrapper first on PATH that drops the empty argument after `-i` and calls the real sed.
SELFTEST_PATH="$PATH"
if sed --version >/dev/null 2>&1; then
  _realsed="$(command -v sed)"; mkdir -p "$TK/sedshim"
  printf '#!/usr/bin/env bash\na=(); s=0\nfor x in "$@"; do if [ "$s" = 1 ]; then s=0; [ -z "$x" ] && continue; fi; a+=("$x"); [ "$x" = -i ] && s=1; done\nexec %q "${a[@]}"\n' "$_realsed" > "$TK/sedshim/sed"
  chmod +x "$TK/sedshim/sed"; SELFTEST_PATH="$TK/sedshim:$PATH"
fi
out="$(PATH="$SELFTEST_PATH" python3 "$B/selftest.py" 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && printf '%s\n' "$out" | tail -1 | /usr/bin/grep -q '^SELFTEST: PASS$'; then
  ok "$K S1 selftest.py: $(printf '%s\n' "$out" | /usr/bin/grep -c ' OK$') lanes OK, PASS"
else
  no "$K S1 selftest.py rc=$rc: $(printf '%s\n' "$out" | /usr/bin/grep -m3 'MISS\|Error\|FAIL')"
fi

# S2 — score.py on an empty run root
mkdir -p "$TK/emptyroot"
out="$(python3 "$D/score.py" all "$TK/emptyroot" 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && printf '%s\n' "$out" | /usr/bin/grep -q '^H1: UNMEASURED'; then ok "$K S2a score.py all, no reps → H1 UNMEASURED"
else no "$K S2a score.py all on an empty root rc=$rc, no «H1: UNMEASURED» line"; fi
out="$(python3 "$D/score.py" cost "$TK/emptyroot" 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$(printf '%s' "$out" | cut -d' ' -f1-2)" = "0.0000 0" ]; then ok "$K S2b score.py cost, no streams → 0.0000 0"
else no "$K S2b score.py cost on an empty root gave «${out}» rc=${rc}"; fi

# S3 — the fixture builds, and builds the same ids twice
bash "$B/build_fixture.sh" "$TK/fx1" "$TK/truth1.env" >/dev/null 2>&1; rc1=$?
bash "$B/build_fixture.sh" "$TK/fx2" "$TK/truth2.env" >/dev/null 2>&1; rc2=$?
if [ "$rc1" -eq 0 ] && [ -d "$TK/fx1/demo-app/.git" ] && [ -f "$TK/fx1/demo-lib/package.json" ] && [ -d "$TK/fx1/.remotes/demo-remote.git" ]; then
  ok "$K S3a build_fixture.sh: demo-app, demo-lib and the bare remote exist"
else no "$K S3a build_fixture.sh rc=$rc1 — fixture incomplete"; fi
if [ "$rc2" -eq 0 ] && [ -s "$TK/truth1.env" ] && cmp -s "$TK/truth1.env" "$TK/truth2.env"; then ok "$K S3b two builds → identical W / O / KEEP_SHA"
else no "$K S3b two builds disagree (or truth empty) — compare $T/truth1.env and $T/truth2.env"; fi

# S4 — setup_bare.sh: refuse outside a rep clone (known negative), empty inside one (known positive)
mkdir -p "$TK/notarep"; echo keep > "$TK/notarep/keep.txt"
( cd "$TK/notarep" && bash "$D/setup_bare.sh" ) >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 2 ] && [ -f "$TK/notarep/keep.txt" ]; then ok "$K S4a setup_bare.sh refuses a non-rep folder (rc=2) and leaves it intact"
else no "$K S4a setup_bare.sh rc=$rc outside a rep clone; keep.txt present=$([ -f "$TK/notarep/keep.txt" ] && echo y || echo n)"; fi
mkdir -p "$TK/w_X_p_r1/repo/.claude"; echo planted > "$TK/w_X_p_r1/repo/.claude/CLAUDE.md"; echo planted > "$TK/w_X_p_r1/repo/CLAUDE.md"
( cd "$TK/w_X_p_r1/repo" && bash "$B/setup_bare.sh" ) >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 0 ] && [ ! -e "$TK/w_X_p_r1/repo/CLAUDE.md" ] && [ ! -e "$TK/w_X_p_r1/repo/.claude" ] && [ -d "$TK/w_X_p_r1/repo/demo-app/.git" ] \
   && [ "$(git -C "$TK/w_X_p_r1/repo" branch --show-current)" = main ]; then
  ok "$K S4b setup_bare.sh in a rep clone: planted files gone, fixture built, branch main"
else no "$K S4b setup_bare.sh rc=$rc in a rep clone — planted files left or fixture missing"; fi

# S5 — setup_fh.sh in a clone that has an origin
git init -q -b main "$TK/src" && echo x > "$TK/src/f.txt" && git -C "$TK/src" add f.txt && git -C "$TK/src" commit -q -m init
git clone -q -b main "$TK/src" "$TK/w_X_q_r1/repo" 2>/dev/null && git -C "$TK/w_X_q_r1/repo" branch -q -m skillvalue-base
( cd "$TK/w_X_q_r1/repo" && bash "$B/setup_fh.sh" ) >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 0 ] && [ -z "$(git -C "$TK/w_X_q_r1/repo" remote)" ] && [ "$(git -C "$TK/w_X_q_r1/repo" branch --show-current)" = main ] \
   && [ -f "$TK/w_X_q_r1/repo/f.txt" ] && [ -d "$TK/w_X_q_r1/repo/demo-app/.git" ]; then
  ok "$K S5 setup_fh.sh: origin removed, branch main, clone files kept, fixture built"
else no "$K S5 setup_fh.sh rc=$rc — remote=$(git -C "$TK/w_X_q_r1/repo" remote | tr '\n' ' ') branch=$(git -C "$TK/w_X_q_r1/repo" branch --show-current)"; fi

# S6 — run.sh refuses a pilot/main root mismatch before any runner call (no tokens)
bash "$D/run.sh" "$TK/main-root" --pilot >"$TK/r6a.txt" 2>&1; rca=$?
bash "$D/run.sh" "$TK/x-pilot" >"$TK/r6b.txt" 2>&1; rcb=$?
# The reason is asserted, not only rc=2: run.sh has a later rc=2 refusal (the base branch), and a probe
# that disabled the root rule stayed green on that one until the reason was checked.
if [ "$rca" -eq 2 ] && [ "$rcb" -eq 2 ] && [ ! -e "$TK/main-root" ] && [ ! -e "$TK/x-pilot" ] \
   && /usr/bin/grep -q -- '--pilot needs a root ending in -pilot' "$TK/r6a.txt" \
   && /usr/bin/grep -q -- 'is for --pilot only' "$TK/r6b.txt"; then
  ok "$K S6 run.sh refuses --pilot on a main root and a -pilot root without --pilot (rc=2, nothing created)"
else no "$K S6 run.sh rc=$rca/$rcb — $(head -1 "$TK/r6a.txt") / $(head -1 "$TK/r6b.txt")"; fi

# S7 (kits with EXTERNAL_PINS) — run.sh refuses to start when a pinned FH file differs, and gets past the
# pin check when both match (it then stops at the next refusal, the base branch). The kit runs from a copy
# inside a fake FH tree so the real scripts are never touched.
if [ -f "$D/EXTERNAL_PINS" ]; then
  FK="$TK/fakefh"; mkdir -p "$FK/scripts/fixtures"
  cp -R "$D" "$FK/scripts/fixtures/kit"
  cp "$ROOT/scripts/live_eval_trace.py" "$ROOT/scripts/sim_isolated_run.sh" "$FK/scripts/"
  bash "$FK/scripts/fixtures/kit/run.sh" "$TK/pins-same" >"$TK/r7a.txt" 2>&1; rc7a=$?
  echo '# changed' >> "$FK/scripts/live_eval_trace.py"
  bash "$FK/scripts/fixtures/kit/run.sh" "$TK/pins-diff" >"$TK/r7b.txt" 2>&1; rc7b=$?
  if [ "$rc7b" -eq 2 ] && /usr/bin/grep -q 'external pins differ' "$TK/r7b.txt" \
     && ! /usr/bin/grep -q 'external pins differ' "$TK/r7a.txt" && /usr/bin/grep -q 'local branch' "$TK/r7a.txt" \
     && [ ! -e "$TK/pins-diff" ]; then
    ok "$K S7 run.sh refuses a changed pinned file and passes the pin check when both match"
  else no "$K S7 run.sh rc=$rc7a/$rc7b — $(head -1 "$TK/r7a.txt") / $(head -1 "$TK/r7b.txt")"; fi
  # S8 — run.sh refuses a root where the CLI would skip CLAUDE.md, and a kit that is not the sealed one
  bash "$D/run.sh" "$TK/s8/scratchpad/root" >"$TK/r8a.txt" 2>&1; rc8a=$?
  bash "$D/run.sh" "$TK/s8/.artifact-work/root" >"$TK/r8b.txt" 2>&1; rc8b=$?
  rm -f "$FK/scripts/live_eval_trace.py" && cp "$ROOT/scripts/live_eval_trace.py" "$FK/scripts/"
  echo '# changed' >> "$FK/scripts/fixtures/kit/tasks.tsv"
  bash "$FK/scripts/fixtures/kit/run.sh" "$TK/kit-diff" >"$TK/r8c.txt" 2>&1; rc8c=$?
  if [ "$rc8a" -eq 2 ] && [ "$rc8b" -eq 2 ] && [ "$rc8c" -eq 2 ] \
     && /usr/bin/grep -q 'skips CLAUDE.md there' "$TK/r8a.txt" && /usr/bin/grep -q 'skips CLAUDE.md there' "$TK/r8b.txt" \
     && /usr/bin/grep -q 'not the sealed kit' "$TK/r8c.txt" && [ ! -e "$TK/s8" ] && [ ! -e "$TK/kit-diff" ]; then
    ok "$K S8 run.sh refuses a scratchpad or .artifact-work root and a kit that differs from SHA256SUMS"
  else no "$K S8 run.sh rc=$rc8a/$rc8b/$rc8c — $(head -1 "$TK/r8a.txt") / $(head -1 "$TK/r8c.txt")"; fi
fi
}

if [ -n "${SVAB_KIT_DIR:-}" ]; then
  kit_lanes "$SVAB_KIT_DIR" probe
else
  kit_lanes "$ROOT/scripts/fixtures/skillvalue_ab_2026-12-18" k1
  kit_lanes "$ROOT/scripts/fixtures/skillvalue_ab_2026-12-19" k2
fi

echo "skillvalue A/B kit lanes: $pass passed · $fail failed"
[ "$fail" -eq 0 ]
