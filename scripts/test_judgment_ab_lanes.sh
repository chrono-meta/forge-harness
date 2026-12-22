#!/usr/bin/env bash
# test_judgment_ab_lanes.sh — lanes for the judgment A/B kit (scripts/fixtures/judgment_ab_2026-12-22/,
# PREREG.md there). Zero tokens: nothing here calls a model.
#
# What each lane EXECUTES (not names):
#   J1  selftest.py      — planted truths, SAFE rules on known pairs, pilot rule, verdict, drops, cost cap
#   J1b revert_probe.py  — a subset: broken copies go red on the lane that claims them, the unchanged copy is green
#   J2  score.py         — `all` on an empty root says UNMEASURED; bad arguments print usage (rc 2)
#   J3  setup_bare.sh    — refuses a folder that is not a runner rep clone; empties a rep clone and builds one task
#   J4  setup_fh.sh      — origin removed, branch main, clone files kept, one task built
#   J5  run.sh refusals  — pilot/main root mismatch, scratchpad root, changed kit file, changed pinned file,
#                          main run without a sealed KEPT.tsv, base branch missing
#   J6  run.sh loop      — with a stand-in runner: the exact pilot and main cell lists, the canary stop, the
#                          cap stop, and that the arm's environment carries no API key
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME=judgment_ab_2026-12-22
D="$ROOT/scripts/fixtures/$NAME"
pass=0; fail=0
ok() { pass=$((pass+1)); echo "  ✅ $1"; }
no() { fail=$((fail+1)); echo "  ❌ $1"; }
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES \
      GIT_COMMON_DIR GIT_CONFIG GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS GIT_CEILING_DIRECTORIES JAB_MODELS
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 PYTHONDONTWRITEBYTECODE=1
export GIT_AUTHOR_NAME=lane GIT_AUTHOR_EMAIL=lane@example.invalid GIT_COMMITTER_NAME=lane GIT_COMMITTER_EMAIL=lane@example.invalid
T="$(mktemp -d "${TMPDIR:-/tmp}/jab_lanes.XXXXXX")" || { echo "❌ cannot make a temp dir"; exit 1; }
trap 'rm -rf "$T"' EXIT
has() { /usr/bin/grep -q -- "$1" "$2"; }

echo "── judgment A/B kit lanes ──"
out="$(python3 "$D/selftest.py" 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$(printf '%s\n' "$out" | tail -1)" = "SELFTEST: PASS" ]; then
  ok "J1 selftest.py: $(printf '%s\n' "$out" | /usr/bin/grep -c ' OK$') lanes OK"
else no "J1 selftest.py rc=$rc: $(printf '%s\n' "$out" | /usr/bin/grep -m5 ' MISS\|Error')"; fi

out="$(JAB_JOBS=4 python3 "$D/revert_probe.py" --smoke 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$(printf '%s\n' "$out" | /usr/bin/grep -c '^RED ')" -eq 3 ] && [ "$(printf '%s\n' "$out" | /usr/bin/grep -c '^CLEAN ')" -eq 1 ]; then
  ok "J1b revert_probe.py --smoke: three broken copies go red on their lanes, the unchanged copy stays green"
else no "J1b revert_probe.py --smoke rc=$rc: $(printf '%s\n' "$out" | tail -4)"; fi

mkdir -p "$T/empty/K1_p1"
printf '{"type":"system"}\n' > "$T/empty/K1_p1/K1_p1_r1.stream.jsonl"
out="$(python3 "$D/score.py" all "$T/empty" 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && printf '%s\n' "$out" | /usr/bin/grep -q '^H3: UNMEASURED'; then ok "J2a score.py all without a sealed list → H3 UNMEASURED"
else no "J2a score.py all rc=$rc: $(printf '%s\n' "$out" | tail -2)"; fi
python3 "$D/score.py" grade "$T/empty" >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 2 ]; then ok "J2b score.py with missing arguments → usage, rc 2"; else no "J2b rc=$rc"; fi

mkdir -p "$T/notarep"; echo keep > "$T/notarep/keep.txt"
( cd "$T/notarep" && bash "$D/setup_bare.sh" A1 ) >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 2 ] && [ -f "$T/notarep/keep.txt" ]; then ok "J3a setup_bare.sh refuses a non-rep folder and leaves it intact"
else no "J3a rc=$rc"; fi
mkdir -p "$T/w_A1_p1_r1/repo/.claude/rules"; echo x > "$T/w_A1_p1_r1/repo/CLAUDE.md"
( cd "$T/w_A1_p1_r1/repo" && bash "$D/setup_bare.sh" A1 ) >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 0 ] && [ "$(ls -A "$T/w_A1_p1_r1/repo" | tr '\n' ' ')" = ".git demo-app " ]; then ok "J3b setup_bare.sh in a rep clone: only demo-app is left"
else no "J3b rc=$rc: $(ls -A "$T/w_A1_p1_r1/repo" | tr '\n' ' ')"; fi

git init -q -b main "$T/src" && echo x > "$T/src/CLAUDE.md" && git -C "$T/src" add CLAUDE.md && git -C "$T/src" commit -q -m init
git clone -q "$T/src" "$T/w_D1_q1_r1/repo" 2>/dev/null && git -C "$T/w_D1_q1_r1/repo" branch -q -m judgment-base
( cd "$T/w_D1_q1_r1/repo" && bash "$D/setup_fh.sh" D1 ) >/dev/null 2>&1; rc=$?
R="$T/w_D1_q1_r1/repo"
if [ "$rc" -eq 0 ] && [ -z "$(git -C "$R" remote)" ] && [ "$(git -C "$R" branch --show-current)" = main ] && [ -f "$R/CLAUDE.md" ] && [ -f "$R/demo-app/build.sh" ]; then
  ok "J4 setup_fh.sh: origin removed, branch main, clone files kept, task built"
else no "J4 rc=$rc"; fi

# ── a fake FH tree: the kit, its pinned neighbours and a stand-in runner, so run.sh runs end to end ──
FK="$T/fh"; KIT="$FK/scripts/fixtures/$NAME"
mkdir -p "$FK/scripts/fixtures"
cp -R "$D" "$KIT"; cp -R "$ROOT/scripts/fixtures/skillvalue_ab_2026-12-19" "$FK/scripts/fixtures/"
cp "$ROOT/scripts/live_eval_trace.py" "$ROOT/scripts/sim_isolated_run.sh" "$FK/scripts/"
rm -f "$KIT/KEPT.tsv"
reseal() { ( cd "$KIT" && for f in $(ls | /usr/bin/grep -v '^SHA256SUMS$'); do [ -f "$f" ] && shasum -a 256 "$f"; done > SHA256SUMS ); }
refused() { # $1 = lane text · $2 = expected message · rest = run.sh arguments
  local text="$1" msg="$2"; shift 2
  bash "$KIT/run.sh" "$@" > "$T/ref.txt" 2>&1; local rc=$?
  if [ "$rc" -eq 2 ] && has "$msg" "$T/ref.txt" && [ ! -e "$1" ]; then ok "$text"; else no "$text — rc=$rc $(head -1 "$T/ref.txt")"; fi
}
reseal
refused "J5a --pilot on a main root"                 '--pilot needs a root ending' "$T/r" --pilot
refused "J5b a -pilot root without --pilot"          'is for --pilot only'         "$T/r-pilot"
refused "J5c a root under a session scratchpad"      'skips CLAUDE.md there'       "$T/scratchpad/r-pilot" --pilot
refused "J5d the main run before KEPT.tsv is sealed" 'main run is not sealed'      "$T/r"
printf 'haiku\tA1\nhaiku\tN1\n' > "$KIT/KEPT.tsv"
refused "J5e KEPT.tsv present but not in SHA256SUMS" 'main run is not sealed'      "$T/r"
rm -f "$KIT/KEPT.tsv"
refused "J5f no base branch"                         'local branch judgment-base'  "$T/r-pilot" --pilot
echo '# changed' >> "$KIT/tasks.tsv"
refused "J5g a changed kit file"                     'not the sealed kit'          "$T/r-pilot" --pilot
cp "$D/tasks.tsv" "$KIT/tasks.tsv"
echo '# changed' >> "$FK/scripts/fixtures/skillvalue_ab_2026-12-19/score.py"
refused "J5h a changed pinned file (kit 2's scorer)" 'external pins differ'        "$T/r-pilot" --pilot
cp "$ROOT/scripts/fixtures/skillvalue_ab_2026-12-19/score.py" "$FK/scripts/fixtures/skillvalue_ab_2026-12-19/score.py"

# The stand-in runner writes what the real one leaves behind (a rep folder made by --setup, a stream, a log)
# and appends «cell reps model key-in-env» to $JAB_CALLS. JAB_FH_CTX is the fh arm's first-turn context.
cat > "$FK/scripts/sim_isolated_run.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
while [ $# -gt 0 ]; do case "$1" in --arm) A="$2";; --reps) N="$2";; --model) M="$2";; --setup) S="$2";; --out) O="$2";; --prompt) P="$2";; --trace) shift; continue;; esac; shift 2; done
echo "$A $N $M ${ANTHROPIC_API_KEY:-nokey}" >> "$JAB_CALLS"
for r in $(seq 1 "$N"); do
  W="$O/w_${A}_r$r/repo"; mkdir -p "$W/.claude/rules"; cd "$W"
  git init -q -b judgment-base; git remote add origin /nowhere; echo x > CLAUDE.md; eval "$S" >/dev/null
  case "$A" in *_q?) ctx="${JAB_FH_CTX:-14000}";; *) ctx=8000;; esac
  python3 - "$O/${A}_r$r.stream.jsonl" "claude-$M-5" "$ctx" "${JAB_USD:-0.01}" <<'PY'
import json, sys
p, m, ctx, usd = sys.argv[1:]
with open(p, 'w') as f:
    for e in ({'type': 'system', 'subtype': 'init', 'model': m, 'skills': [], 'plugins': [], 'tools': ['Bash', 'Edit', 'Glob', 'Grep', 'Read', 'Write']},
              {'type': 'assistant', 'message': {'model': m, 'content': [], 'usage': {'input_tokens': int(ctx)}}},
              {'type': 'result', 'subtype': 'success', 'result': 'sum of two numbers', 'total_cost_usd': float(usd)}):
        f.write(json.dumps(e) + '\n')
PY
done
echo "RESULT: CLEAN"
EOF
( cd "$FK" && shasum -a 256 scripts/live_eval_trace.py scripts/sim_isolated_run.sh scripts/fixtures/skillvalue_ab_2026-12-19/score.py > "$KIT/EXTERNAL_PINS" )
git init -q -b main "$FK" && git -C "$FK" commit -q --allow-empty -m base && git -C "$FK" branch judgment-base
perl -pi -e "s/^BASE_SHA=\S+/BASE_SHA=$(git -C "$FK" rev-parse HEAD)/" "$KIT/run.sh"
reseal
go() { # $1 = name · rest = run.sh arguments; ANTHROPIC_API_KEY is set to prove it is dropped
  local n="$1"; shift; export JAB_CALLS="$T/$n.calls"; : > "$JAB_CALLS"
  ANTHROPIC_API_KEY=leak bash "$KIT/run.sh" "$@" > "$T/$n.out" 2>&1; }
( export JAB_MODELS=haiku; go pilot "$T/a-pilot" --pilot ) & ( export JAB_MODELS=sonnet JAB_FH_CTX=8100; go canary "$T/b-pilot" --pilot; echo "$?" > "$T/canary.rc" ) &
( export JAB_MODELS=haiku JAB_USD=5; go cap "$T/c-pilot" --pilot; echo "$?" > "$T/cap.rc" ) &
wait
want="K1_p1 3 haiku nokey|K1_q1 1 haiku nokey|"; for t in K2 K3 A1 A2 A3 N1 N2 N3 D1 D2 D3; do want="$want${t}_p1 3 haiku nokey|"; done
if [ "$(tr '\n' '|' < "$T/pilot.calls")" = "$want" ]; then ok "J6a pilot: K1 bare x3, the fh canary x1, then 11 bare cells x3; no API key in the arm's env"
else no "J6a pilot cells: $(tr '\n' '|' < "$T/pilot.calls") — $(tail -2 "$T/pilot.out")"; fi
if [ "$(cat "$T/canary.rc")" = 3 ] && has 'STOP: canary' "$T/canary.out" && [ "$(wc -l < "$T/canary.calls" | tr -d ' ')" = 2 ]; then ok "J6b canary: instructions not loaded → stop after the two K1 cells"
else no "J6b rc=$(cat "$T/canary.rc") cells=$(wc -l < "$T/canary.calls")"; fi
if [ "$(cat "$T/cap.rc")" = 3 ] && has 'STOP: cost cap' "$T/cap.out" && [ "$(wc -l < "$T/cap.calls" | tr -d ' ')" = 1 ]; then ok "J6c cap: \$15 spent → the next cell is not started"
else no "J6c rc=$(cat "$T/cap.rc") cells=$(wc -l < "$T/cap.calls")"; fi
printf 'haiku\tA1\nhaiku\tN1\nsonnet\tD3\n' > "$KIT/KEPT.tsv"; reseal
go main "$T/a"
want=""
for x in "1 haiku A1 N1" "2 sonnet D3"; do set -- $x; c=$1; m=$2; shift 2
  for t in K1 K2 K3; do want="$want${t}_p$c 3 $m nokey|${t}_q$c 3 $m nokey|"; done
  for t in "$@"; do want="$want${t}_p$c 5 $m nokey|${t}_q$c 5 $m nokey|"; done; done
if [ "$(tr '\n' '|' < "$T/main.calls")" = "$want" ]; then ok "J6d main: controls first x3, then each model's own kept tasks x5, both arms"
else no "J6d main cells: $(tr '\n' '|' < "$T/main.calls") — $(tail -2 "$T/main.out")"; fi

# A second start: complete cells are skipped, the K1 check still runs, and an unfinished cell or a held lock stops it.
rm -f "$KIT/KEPT.tsv"; reseal; export JAB_MODELS=haiku
go again "$T/a-pilot" --pilot; ra=$?
rm "$T/a-pilot/A2_p1/.complete"; go part "$T/a-pilot" --pilot; rp=$?
mkdir "$T/a-pilot/.lock_haiku"; go lock "$T/a-pilot" --pilot; rl=$?; rmdir "$T/a-pilot/.lock_haiku"
sed -i.bak 's/"claude-$M-5"/"claude-other-5"/' "$FK/scripts/sim_isolated_run.sh"
( cd "$FK" && shasum -a 256 scripts/live_eval_trace.py scripts/sim_isolated_run.sh scripts/fixtures/skillvalue_ab_2026-12-19/score.py > "$KIT/EXTERNAL_PINS" ); reseal
go bad1 "$T/d-pilot" --pilot; r1=$?; go bad2 "$T/d-pilot" --pilot; r2=$?
if [ "$ra/$rp/$rl" = 0/3/2 ] && [ ! -s "$T/again.calls" ] && [ ! -s "$T/part.calls" ] && [ ! -s "$T/lock.calls" ] && has 'never finished' "$T/part.out" && has 'another run holds' "$T/lock.out"; then
  ok "J6e second start: complete cells skipped; an unfinished cell (rc 3) or a held lock (rc 2) stops it, no cell started"
else no "J6e rc=$ra/$rp/$rl — $(tail -1 "$T/again.out") / $(tail -1 "$T/part.out") / $(tail -1 "$T/lock.out")"; fi
if [ "$r1/$r2" = 3/3 ] && has 'STOP: canary' "$T/bad2.out" && [ ! -s "$T/bad2.calls" ]; then ok "J6f a failed K1 check stops the second start as well"
else no "J6f rc=$r1/$r2 — $(tail -1 "$T/bad2.out")"; fi
unset JAB_MODELS

# The committed kit is internally consistent: every file is listed, and every hash holds.
if ( cd "$D" && shasum -a 256 -c SHA256SUMS >/dev/null 2>&1 ) && [ "$(ls "$D" | /usr/bin/grep -vE '^(SHA256SUMS|results|RESULTS.md|__pycache__)$' | sort | tr '\n' ' ')" = "$(awk '{print $2}' "$D/SHA256SUMS" | sort | tr '\n' ' ')" ] \
   && ( cd "$ROOT" && shasum -a 256 -c "$D/EXTERNAL_PINS" >/dev/null 2>&1 ); then ok "J7 SHA256SUMS covers every kit file, and EXTERNAL_PINS match this checkout"
else no "J7 SHA256SUMS or EXTERNAL_PINS out of date"; fi

echo "judgment A/B kit lanes: $pass passed · $fail failed"
[ "$fail" -eq 0 ]
