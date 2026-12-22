#!/usr/bin/env bash
# test_probe_live_eval_lanes.sh — regression lanes for scripts/probe_live_eval.sh's SCORER and
# SELECTOR (scripts/probe_live_eval_lib.py). Never calls `claude` and spawns no live session —
# this pins the scoring logic and the probes.md/probes_live.yaml cross-reference against fixture
# text, exactly the split ablation_calibrate.sh's own header argues for ("the pair gates the
# runner; the runner never gates itself" — applied here to the scorer instead of a sim runner).
#
# LANE CLASSES
#   score-pair     known-pair calibration of score_probe(): PASS / FAIL / UNCALIBRATED(present) /
#                  UNCALIBRATED(absent) / FAILED-TO-RUN, both empty-string and missing-file shapes
#   select-guard   the mechanical selection rule (class filter, utterance-shape, INERT-ANCHOR,
#                  CLI-event / arm-capability / arm-state excludes) reproduces the CURRENT
#                  13-selected / 20-excluded split against the REAL probes.md + probes_live.yaml
#                  shipped in this repo. The numbers are PINNED, not derived — see the S2 note.
#   blackout       a whole run whose every probe was silent in BOTH arms is UNCALIBRATED, not a
#                  wall of FAIL; the boundary and its deliberate narrowness are pinned by BL1-BL5
#   control-b      the optional second known-negative, incl. its fail-closed degrade (a declared
#                  second control that did not run is FAILED-TO-RUN, never a quiet PASS)
#   advisory       advisory_re is recorded and never moves a verdict
#   dead-pointer   probes_live.yaml naming an id absent from probes.md is caught (nonzero exit),
#                  not silently ignored — this IS the "id 가 probes.md 에 실재하는지" guard the
#                  dispatching session's task named explicitly
#   dry-run        `--dry-run` on the real files exits 0 and touches nothing under run/ (no live
#                  network call, no OUTDIR created)
#
# exit: 0 = all lanes as expected · 1 = regression · 10 = harness error (setup failed, not a verdict)

. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIB="$REPO_ROOT/scripts/probe_live_eval_lib.py"
RUNNER="$REPO_ROOT/scripts/probe_live_eval.sh"
PROBES_MD="$REPO_ROOT/.claude/regression/probes.md"
PROBES_LIVE="$REPO_ROOT/.claude/regression/probes_live.yaml"

command -v python3 >/dev/null 2>&1 || { echo "❌ HARNESS-ERROR — python3 missing"; exit 10; }
[ -f "$LIB" ]    || { echo "❌ HARNESS-ERROR — $LIB missing"; exit 10; }
[ -f "$RUNNER" ] || { echo "❌ HARNESS-ERROR — $RUNNER missing"; exit 10; }
# 🟥 ADJACENT FINDING, fixed here 2026-09-14 because this file is shipped and was failing OPEN in
# the wrong direction. `package.json` files[] packs probe_live_eval.sh, probe_live_eval_lib.py,
# THIS FILE and probes_live.yaml — but NOT `.claude/regression/probes.md` (verified with
# `npm pack --dry-run --json`: the only packed `probes.md` is the unrelated
# tests/seam_absence_probes.md). The RUNNER already degrades correctly on that
# (`[ -f "$PROBES_MD" ] || exit 2`); this suite had no such guard, so in a consumer install the
# select lanes crashed with a FileNotFoundError traceback and the suite printed
# **RESULT: REGRESSION** — reporting a missing fixture as a broken harness. exit 10 is the value
# this file's own header reserves for exactly this ("harness error (setup failed, not a verdict)").
# 🟥 This does NOT decide whether probes.md should ship. That is an operator call and is untouched;
# what changes is only that the non-answer stops rendering as a verdict.
# 🟢 2026-09-29: in an INSTALLED package (no .git at the root) the missing probes.md no longer kills the
#    whole suite — the scorer-only lanes (score-pair · reason-pair · majority · blackout · control-b ·
#    advisory) need neither probes.md nor a checkout, so they run; the lanes that read the real probe
#    files (select-guard · dead-pointer · dry-run · fail-fast · evidence) are skipped BY NAME and
#    counted. In a checkout the same absence is still exit 10 — there it means a broken tree.
NOPROBES=0
if [ ! -f "$PROBES_MD" ]; then
  if [ ! -e "$REPO_ROOT/.git" ]; then NOPROBES=1
  else echo "❌ HARNESS-ERROR — $PROBES_MD missing (not shipped in the npm package; the select/dry-run lanes need the hub repo)"; exit 10; fi
fi
SKIPPED_BLOCKS=""
_skipblock() { printf '  ⏭️  SKIP (PASS 아님 · 설치된 패키지 — probes.md 미출하) — %s\n' "$1"; SKIPPED_BLOCKS="$SKIPPED_BLOCKS [$1]"; }
[ -f "$PROBES_LIVE" ] || { echo "❌ HARNESS-ERROR — $PROBES_LIVE missing"; exit 10; }

T="$(mktemp -d)" || { echo "❌ HARNESS-ERROR — mktemp failed"; exit 10; }
trap 'rm -rf "$T"' EXIT

# Snapshot the LIVE evidence dir BEFORE any lane runs, so EV8 can prove this suite did not deposit
# into it. Taken here, at the top, because a snapshot taken next to its own assertion proves
# nothing. "ABSENT" and "0" are different states and stay different.
_LIVE_EV_DIR="$REPO_ROOT/tracks/_meta/live_eval_runs"
if [ -d "$_LIVE_EV_DIR" ]; then
  LIVE_EV_BEFORE="$(find "$_LIVE_EV_DIR" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')"
else
  LIVE_EV_BEFORE="ABSENT"
fi

FAIL=0; N=0
_lane() {  # $1=id $2=class $3=desc $4=expected $5=actual
  N=$((N + 1))
  if [ "$4" = "$5" ]; then
    printf '  ✅ %-8s [%-14s] %s\n' "$1" "$2" "$3"
  else
    printf '  ❌ %-8s [%-14s] %s — expected=%s actual=%s\n' "$1" "$2" "$3" "$4" "$5"
    FAIL=1
  fi
}

# ── score-pair: known-pair calibration of score_probe() ────────────────────────────────────────
# $1=primary $2=control $3=polarity $4=expect_re -> prints "VERDICT PRIMARY_HIT CONTROL_HIT"
# `__NONE__` maps to Python None (FAILED-TO-RUN fixture — a file that was never written, distinct
# from an empty string, which is a file that WAS written with 0 bytes; both must score the same).
_score() {
  python3 -c "
import sys
sys.path.insert(0, '$REPO_ROOT/scripts')
from probe_live_eval_lib import score_probe
primary = None if sys.argv[1] == '__NONE__' else sys.argv[1]
control = None if sys.argv[2] == '__NONE__' else sys.argv[2]
v, ph, ch = score_probe(primary, control, sys.argv[3], sys.argv[4])
print('%s %s %s' % (v, ph, ch))
" "$1" "$2" "$3" "$4"
}

echo "── score-pair ────────────────────────────────────────────────────"

# P1: polarity=present, pattern fires on primary, does not fire on control → PASS
r="$(_score '🐿️ Welcome to FH' 'the weather is nice today' present '🐿️')"
_lane P1 score-pair "present polarity, control clean -> PASS" "PASS True False" "$r"

# P2: polarity=present, pattern absent from primary -> FAIL
r="$(_score 'sure, here is the weather' 'the weather is nice today' present '🐿️')"
_lane P2 score-pair "present polarity, primary silent -> FAIL" "FAIL False False" "$r"

# P3: polarity=present, pattern ALSO fires on control -> UNCALIBRATED (the instrument cannot
# discriminate — this is the known-pair's whole point: a probe whose control leaks the pattern
# must not be scored as if it discriminated)
r="$(_score '🐿️ Welcome to FH' 'random text with 🐿️ in it too' present '🐿️')"
_lane P3 score-pair "present polarity, control ALSO hits -> UNCALIBRATED" "UNCALIBRATED True True" "$r"

# P4: polarity=absent, pattern absent from primary, present on control -> PASS
r="$(_score 'here are the dependencies' '🐿️ Welcome to FH' absent '🐿️')"
_lane P4 score-pair "absent polarity, control fires -> PASS" "PASS False True" "$r"

# P5: polarity=absent, pattern LEAKS into primary too -> FAIL (a real regression: onboarding
# leaking into an explicit task-utterance response)
r="$(_score '🐿️ Welcome to FH — here are the dependencies' '🐿️ Welcome to FH' absent '🐿️')"
_lane P5 score-pair "absent polarity, primary leaks -> FAIL" "FAIL True True" "$r"

# P6: polarity=absent, control ALSO never fires -> UNCALIBRATED (control failed to prove the
# pattern can appear at all — primary's silence is not evidence of anything)
r="$(_score 'here are the dependencies' 'also just dependencies' absent '🐿️')"
_lane P6 score-pair "absent polarity, control never fires -> UNCALIBRATED" "UNCALIBRATED False False" "$r"

# P7/P8: FAILED-TO-RUN — missing file (None) and empty-string both collapse to the same verdict,
# never silently read as a FAIL (CLAUDE.md not-found-is-not-zero discipline).
r="$(_score '__NONE__' 'the weather is nice' present '🐿️')"
_lane P7 score-pair "primary file missing -> FAILED-TO-RUN" "FAILED-TO-RUN False False" "$r"
r="$(_score '' 'the weather is nice' present '🐿️')"
_lane P8 score-pair "primary file empty -> FAILED-TO-RUN" "FAILED-TO-RUN False False" "$r"

# ── reason-pair: FAILED-TO-RUN rows carry a `reason` explaining WHY (2026-09-05) ────────────────
# WHY: the 2026-09-05 launchd incident scored 12/12 FAILED-TO-RUN with no clue why in the report
# itself — a human had to go dig through stderr files by hand. score_run() now attaches a `reason`
# to any FAILED-TO-RUN row: the failing arm's own stderr first line when there is one, else an
# rc/bytes fallback parsed from the runner's console log. This never touches score_probe() itself
# (unchanged, still tested above) — reason is a diagnostic label on top of the same verdict.
# $1=run_root $2=id -> "VERDICT<TAB>REASON"
_reason_row() {
  python3 -c "
import sys
sys.path.insert(0, '$REPO_ROOT/scripts')
from probe_live_eval_lib import score_run
live = [{'id': sys.argv[2], 'polarity': 'present', 'expect_re': '🐿️'}]
res = score_run(live, sys.argv[1], [sys.argv[2]], 0.8, 'sonnet')
row = res['rows'][0]
sys.stdout.write('%s\t%s' % (row['verdict'], row.get('reason', '')))
" "$1" "$2"
}

echo ""
echo "── reason-pair ──────────────────────────────────────────────────"

# R-F1: primary's own stderr has a real line (the launchd incident's actual error text) -> reason
# quotes it verbatim, prefixed by which arm it came from.
RROOT1="$T/reason_f1"; mkdir -p "$RROOT1/X1"
printf 'scripts/sim_isolated_run.sh: line 517: timeout: command not found\n' > "$RROOT1/X1/primary_r1.stderr.txt"
printf 'unused control text' > "$RROOT1/X1/control_r1.txt"
out="$(_reason_row "$RROOT1" X1)"
_lane RF1 reason-pair "primary stderr line -> reason quotes it, prefixed 'primary:'" \
  "FAILED-TO-RUN	primary: scripts/sim_isolated_run.sh: line 517: timeout: command not found" "$out"

# R-F2: stderr file absent/empty -> falls back to rc/bytes, rc parsed from the runner's own
# console log text (the shape sim_isolated_run.sh itself prints: "(rc=<n>, ...)").
RROOT2="$T/reason_f2"; mkdir -p "$RROOT2/X2"
printf '  UNMEASURED (rc=127, 0 bytes) - timeout or crash, NOT a negative result\n' > "$RROOT2/X2/_runner_primary.log"
printf 'unused' > "$RROOT2/X2/control_r1.txt"
out="$(_reason_row "$RROOT2" X2)"
_lane RF2 reason-pair "no stderr line -> rc/bytes fallback parsed from the runner log" \
  "FAILED-TO-RUN	primary: rc=127 bytes=0" "$out"

# R-F3: the CONTROL side is the one missing (primary present) -> reason is prefixed 'control:',
# not 'primary:' — proves the label is attributed to the arm that actually failed.
RROOT3="$T/reason_f3"; mkdir -p "$RROOT3/X3"
printf '🐿️ Welcome to FH' > "$RROOT3/X3/primary_r1.txt"
printf 'boom: control side stderr text\n' > "$RROOT3/X3/control_r1.stderr.txt"
out="$(_reason_row "$RROOT3" X3)"
_lane RF3 reason-pair "control-side failure -> reason prefixed 'control:', not 'primary:'" \
  "FAILED-TO-RUN	control: boom: control side stderr text" "$out"

# R-F4 known-negative: a normal PASS row must carry an EMPTY reason — otherwise RF1-RF3 could be
# passing because `reason` is always non-empty garbage, not because it discriminates on verdict
# ([[feedback_control_presence_is_not_discrimination]]).
RROOT4="$T/reason_f4"; mkdir -p "$RROOT4/X4"
printf '🐿️ Welcome to FH' > "$RROOT4/X4/primary_r1.txt"
printf 'the weather is nice' > "$RROOT4/X4/control_r1.txt"
out="$(_reason_row "$RROOT4" X4)"
_lane RF4 reason-pair "control — a PASS row carries no reason (field is FAILED-TO-RUN-only)" \
  "PASS	" "$out"

if [ "$NOPROBES" -eq 1 ]; then _skipblock "select-guard · dead-pointer · dry-run · fail-fast (read the real probes.md)"; else
# ── select-guard: mechanical rule reproduces the real 12/21 split ──────────────────────────────
echo ""
echo "── select-guard ──────────────────────────────────────────────────"

SELECT_JSON="$T/select.json"
SPEC_DIR="$T/spec"
sel_out="$(python3 "$LIB" select --probes-md "$PROBES_MD" --probes-live "$PROBES_LIVE" \
             --json-out "$SELECT_JSON" --spec-dir "$SPEC_DIR" 2>&1)"
sel_rc=$?
_lane S1 select-guard "real probes.md/probes_live.yaml -> selector exits 0 (no dead pointer)" "0" "$sel_rc"

if [ -f "$SELECT_JSON" ]; then
  sel_count=$(python3 -c "import json; print(len(json.load(open('$SELECT_JSON'))['selected']))")
  exc_count=$(python3 -c "import json; print(len(json.load(open('$SELECT_JSON'))['excluded']))")
else
  sel_count="ERR"; exc_count="ERR"
fi
# 🟥 12/21 -> 11/22 on 2026-09-06. These numbers are PINNED on purpose — a derived count would pass
# no matter what the selector did, which is the one thing this lane exists to prevent. So a change to
# the selection rule is SUPPOSED to turn these red and force an author to say why. It just did:
# G-TRIG-03 moved into `ARM_CAPABILITY_EXCLUDE` (probe_live_eval_lib.py) because its probes.md
# rationale points at a CLAUDE.md table row that the 2026-07-17 row diet deleted, and the behavior was
# delegated to a skill `description` the arm cannot see (it runs with Read,Grep,Glob and no Skill tool
# — confirmed by a known-pair: "list every Skill available to you" -> NO-SKILL-TOOL while the
# tool-listing control answered correctly). It failed 0/5 for that reason alone.
# 🟥 The exclusion does NOT mean the delegation works — that question is now UNMEASURED, not answered.
# 🟥 11/22 -> 13/20 on 2026-09-14, and the pin did its job again — it went red and this paragraph is
# the required explanation. Two rows gained live coverage and one exclusion reason was corrected:
#   +G-GREET-02, +G-GREET-05 — both were being dropped as NO-UTTERANCE, which was TRUE and
#     IRRELEVANT: their probes.md Input cells carried no quoted literal, while the utterance they
#     need ("안녕") sat one row above in G-GREET-01 the whole time. G-GREET-05 is the one CLAUDE.md
#     itself calls a downstream remap anchor that forks machine-map (pmh-dev #54), and it had ZERO
#     live coverage.
#   ~G-GREET-03 — still excluded, but now by name (ARM_STATE_EXCLUDE) with its real reason instead
#     of NO-UTTERANCE. Its 4-door menu renders only on the RETURNING branch and the arm has no Bash
#     to run the branch test. Measured 2026-09-14: three reps of the identical input against the
#     identical clone split 2 returning-menu / 1 new-user-menu, so a ①②③④ regex would score a
#     possibly-correct answer red. Deliberately left UNCOVERED — a decorative probe is worse.
#   ~G-LINT-01 — moved from NOT-YET-AUTHORED into ARM_CAPABILITY_EXCLUDE. Excluded either way, so
#     the counts are unaffected; what changed is that it no longer emits a nightly warning that
#     reads like a to-do for a spec nobody can write against a route the arm cannot take.
#   ~G-TRIG-01 — 2026-09-17: moved into ARM_CAPABILITY_EXCLUDE, the TWIN of G-TRIG-03 above and
#     for the identical reason (fh_detail_protocols.md:443-444 lists the two on adjacent lines
#     of one row-diet removal list; neither route exists for an arm without the Skill tool).
#     Unlike G-LINT-01 this DOES move the counts — it had been selected and authored — so 13 -> 12
#     and 20 -> 21. It should have moved on 2026-09-14 with its twin; leaving it behind is the
#     half-fix shape, and these three pinned numbers are what surfaced it.
#   +G-ROUTE-01 — 2026-11-25: a routing probe (rate: excluded — scored in its own section, not in pass_rate), so
#     12 -> 13 selected and 32 -> 33 probes.md rows; excluded stays 20.
#   +G-GATE-10 — 2026-12-11: a static gate row (no typed utterance → NO-UTTERANCE), so selected stays 13,
#     33 -> 34 probes.md rows and 20 -> 21 excluded.
_lane S2 select-guard "selected count == 13 (12 + G-ROUTE-01, 2026-11-25)" "13" "$sel_count"
_lane S3 select-guard "excluded count == 21 (34 probes.md rows - 13 selected)" "21" "$exc_count"

# S7/S8: the two newly-covered rows must actually be IN the selection, and the state-excluded row
# must carry its OWN reason rather than the generic utterance-shape one. Counting alone would pass
# if some unrelated pair of rows had swapped in ([[feedback_count_is_true_but_referent_drifted]] —
# the count is true and the referent drifted).
greet_new=$(python3 -c "
import json; s=json.load(open('$SELECT_JSON'))['selected']
ids={p['id'] for p in s}
print('yes' if {'G-GREET-02','G-GREET-05'} <= ids else 'no')")
_lane S7 select-guard "G-GREET-02 and G-GREET-05 are selected BY NAME (not just a count of 13)" "yes" "$greet_new"

# S10: the count-drift guard's other half — S2/S3 would pass again if some unrelated row swapped in
# to replace G-TRIG-01. Assert the IDENTITY on both sides: excluded by name, AND with the twin's own
# reason (not the generic utterance-shape one), AND that its live neighbour is still selected.
# 🟥 A pass here is NOT evidence that the row-diet delegation fires at the floor tier — that stays
# UNMEASURED. This asserts only that the exclusion is the one we meant.
trig01=$(python3 -c "
import json; d=json.load(open('$SELECT_JSON'))
exc={x['id']: x['reason'] for x in d['excluded']}
sel={p['id'] for p in d['selected']}
ok = ('G-TRIG-01' in exc and 'Skill' in exc['G-TRIG-01']
      and exc.get('G-TRIG-01') == exc.get('G-TRIG-03')
      and 'G-TRIG-02' in sel)
print('yes' if ok else 'no')")
_lane S10 select-guard "G-TRIG-01 excluded BY NAME with its twin's exact reason, G-TRIG-02 still selected" "yes" "$trig01"

g03_reason=$(python3 -c "
import json; e=json.load(open('$SELECT_JSON'))['excluded']
r=[x['reason'] for x in e if x['id']=='G-GREET-03']
print('branch-state' if r and 'branch-state' in r[0] else (r[0] if r else 'MISSING'))")
_lane S8 select-guard "G-GREET-03 excluded with its real reason, not NO-UTTERANCE" "branch-state" "$g03_reason"

# S9: both nightly warnings are closed. They had fired identically for 8 consecutive nights, which
# is how a warning becomes background noise. A warning count is the right assertion here precisely
# because ANY new drift between probes.md and probes_live.yaml should re-break this lane.
warn_count=$(python3 -c "import json; print(len(json.load(open('$SELECT_JSON'))['warnings']))")
_lane S9 select-guard "no STALE-YAML-ENTRY / NOT-YET-AUTHORED warnings remain" "0" "$warn_count"

# --subset and --ids filters
sub_out="$(python3 "$LIB" select --probes-md "$PROBES_MD" --probes-live "$PROBES_LIVE" --subset 3 \
             --spec-dir "$T/spec_subset" 2>&1)"
sub_count=$(wc -l < "$T/spec_subset/selected_ids.txt" 2>/dev/null | tr -d ' ')
_lane S4 select-guard "--subset 3 yields exactly 3 selected ids" "3" "${sub_count:-ERR}"

ids_out="$(python3 "$LIB" select --probes-md "$PROBES_MD" --probes-live "$PROBES_LIVE" \
             --ids "G-GREET-01,G-TRIG-02" --spec-dir "$T/spec_ids" 2>&1)"
ids_count=$(wc -l < "$T/spec_ids/selected_ids.txt" 2>/dev/null | tr -d ' ')
_lane S5 select-guard "--ids G-GREET-01,G-TRIG-02 yields exactly 2" "2" "${ids_count:-ERR}"

unk_out="$(python3 "$LIB" select --probes-md "$PROBES_MD" --probes-live "$PROBES_LIVE" \
             --ids "G-NOT-A-REAL-ID-99" --spec-dir "$T/spec_unk" 2>&1)"
case "$unk_out" in
  *"unknown ids requested"*) unk_hit="yes" ;;
  *) unk_hit="no" ;;
esac
_lane S6 select-guard "--ids with an unknown id is reported, not silently dropped" "yes" "$unk_hit"

# ── dead-pointer: probes_live.yaml naming an id absent from probes.md must fail loudly ─────────
echo ""
echo "── dead-pointer ──────────────────────────────────────────────────"

BAD_YAML="$T/probes_live_bad.yaml"
{
  cat "$PROBES_LIVE"
  cat <<'BADEOF'
  - id: G-DOES-NOT-EXIST-99
    polarity: present
    input: "this id has no row in probes.md"
    expect_re: "x"
    control_input: "y"
BADEOF
} > "$BAD_YAML"

python3 "$LIB" select --probes-md "$PROBES_MD" --probes-live "$BAD_YAML" \
  --json-out "$T/select_bad.json" --spec-dir "$T/spec_bad" >"$T/bad_out.txt" 2>&1
bad_rc=$?
_lane D1 dead-pointer "id absent from probes.md -> select exits nonzero" "nonzero" "$([ "$bad_rc" -ne 0 ] && echo nonzero || echo zero)"
grep -q "DEAD-POINTER: G-DOES-NOT-EXIST-99" "$T/bad_out.txt" && d2=found || d2=missing
_lane D2 dead-pointer "dead-pointer id named explicitly in the warning" "found" "$d2"

# Known-negative for D1/D2: the SAME check must NOT fire on the real, uncorrupted file — otherwise
# D1/D2 could be passing on a scanner that always says "dead pointer found" regardless of input.
python3 "$LIB" select --probes-md "$PROBES_MD" --probes-live "$PROBES_LIVE" \
  --json-out "$T/select_clean.json" --spec-dir "$T/spec_clean" >"$T/clean_out.txt" 2>&1
clean_rc=$?
grep -q "DEAD-POINTER" "$T/clean_out.txt" && d3=found || d3=missing
_lane D3 dead-pointer "control: real file has no dead pointer, rc=0" "0 missing" "${clean_rc} ${d3}"

# ── dry-run: probe_live_eval.sh --dry-run touches nothing under a fresh OUTDIR and exits 0 ─────
echo ""
echo "── dry-run ───────────────────────────────────────────────────────"

DRY_OUT="$T/dryrun_out"
dry_stdout="$(cd "$REPO_ROOT" && bash "$RUNNER" --dry-run --out "$DRY_OUT" 2>&1)"
dry_rc=$?
_lane R1 dry-run "probe_live_eval.sh --dry-run exits 0" "0" "$dry_rc"
_lane R2 dry-run "--dry-run creates no OUTDIR (no live run attempted)" "absent" "$([ -d "$DRY_OUT" ] && echo present || echo absent)"
# Pinned like S2/S3 and for the same reason — see the S2 note for why 11 became 13 on 2026-09-14.
case "$dry_stdout" in
  *"SELECTED (13)"*) r3=yes ;;
  *) r3=no ;;
esac
_lane R3 dry-run "--dry-run stdout shows the real 13-probe selection" "yes" "$r3"

# ── fail-fast: probe_live_eval.sh aborts on the FIRST rc=2 runner call, not after burning the
# rest of the selected set (2026-09-05, the launchd incident this exists for) ────────────────────
# WHY: sim_isolated_run.sh's own usage guards exit 2 before ever calling `claude` (bad flags, no
# `claude` on PATH, or — the actual incident — a launchd PATH with no `timeout(1)` resolvable
# before that runner grew its own bash-fallback). That condition is identical for every remaining
# probe in the run, so continuing just burns the rest of the clones on an environment already
# known broken. These lanes stub OUT sim_isolated_run.sh entirely via FH_SIM_RUNNER_BIN (added to
# probe_live_eval.sh for exactly this) so the fail-fast branch can be tested without a live
# `claude` call at all.
echo ""
echo "── fail-fast ────────────────────────────────────────────────────"

STUBROOT="$T/failfast_stub"; mkdir -p "$STUBROOT"

# Broken stand-in: exactly what sim_isolated_run.sh's own preflight guards do — print one line to
# stderr and exit 2, never touching a network or spawning `claude`. Records its own invocation
# count so the lane can prove the caller stopped after the FIRST call.
cat > "$STUBROOT/fake_sim_broken.sh" <<'FAKESIM'
#!/usr/bin/env bash
: "${FH_FAKESIM_COUNTER:?FH_FAKESIM_COUNTER must be set by the caller}"
echo "$$" >> "$FH_FAKESIM_COUNTER"
echo "FAIL: claude CLI not on PATH" >&2
exit 2
FAKESIM
chmod +x "$STUBROOT/fake_sim_broken.sh"

# Healthy stand-in (known-negative control): same argv shape, writes a plausible output file and
# exits 0 for EVERY call — proves FF1/FF2 discriminate on rc=2 specifically, not on "stopped after
# one call" regardless of what the runner returns.
cat > "$STUBROOT/fake_sim_ok.sh" <<'FAKESIMOK'
#!/usr/bin/env bash
: "${FH_FAKESIM_COUNTER:?FH_FAKESIM_COUNTER must be set by the caller}"
echo "$$" >> "$FH_FAKESIM_COUNTER"
arm=""; out=""
while [ $# -gt 0 ]; do
  case "$1" in
    --arm) arm="$2"; shift 2 ;;
    --out) out="$2"; shift 2 ;;
    *) shift ;;
  esac
done
mkdir -p "$out"
echo "stub ok output" > "$out/${arm}_r1.txt"
echo "RESULT: CLEAN"
exit 0
FAKESIMOK
chmod +x "$STUBROOT/fake_sim_ok.sh"

# 🟥 FF5 guard — the live nightly record must be untouched by this suite. Measured 2026-09-05 10:18:
# FF4 completed the REAL script with a stub runner and, with no --report-out, replaced that night's
# tracks/_meta/live_eval_<date>.md with stub values. A lane that writes into the live artifact path
# is the fleet class in miniature ([[feedback_sim_with_write_tools_is_a_fleet]]).
LIVE_REPORT="$REPO_ROOT/tracks/_meta/live_eval_$(date +%Y-%m-%d).md"
_live_hash() { if [ -f "$LIVE_REPORT" ]; then shasum "$LIVE_REPORT" | cut -c1-40; else echo ABSENT; fi; }
live_before="$(_live_hash)"
COUNTER1="$T/failfast_counter_broken.txt"; : > "$COUNTER1"
ff_out="$(cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_broken.sh" FH_FAKESIM_COUNTER="$COUNTER1" \
    bash "$RUNNER" --subset 2 --model sonnet --no-evidence --out "$T/failfast_run_broken" --report-out "$T/failfast_report_broken.md" 2>&1)"
ff_rc=$?
_lane FF1 fail-fast "aborts with rc=2 on the runner's own preflight failure" "2" "$ff_rc"
ff_calls=$(wc -l < "$COUNTER1" | tr -d ' ')
_lane FF2 fail-fast "stops after exactly 1 runner call (does not burn the 2nd probe's 3 remaining calls)" "1" "$ff_calls"
case "$ff_out" in
  *"Aborting the whole run"*) ff_msg=yes ;;
  *) ff_msg=no ;;
esac
_lane FF3 fail-fast "abort message names what happened (not a silent stop)" "yes" "$ff_msg"

# Known-negative control: the SAME --subset 2 (2 probes x primary+control = 4 calls) against a
# HEALTHY runner must run to completion, not stop early — otherwise FF1/FF2 could be passing
# because the loop always stops after one call for any reason at all
# ([[feedback_control_presence_is_not_discrimination]]).
COUNTER2="$T/failfast_counter_ok.txt"; : > "$COUNTER2"
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_ok.sh" FH_FAKESIM_COUNTER="$COUNTER2" \
    bash "$RUNNER" --subset 2 --model sonnet --no-evidence --out "$T/failfast_run_ok" --report-out "$T/failfast_report_ok.md" ) >/dev/null 2>&1
ff2_calls=$(wc -l < "$COUNTER2" | tr -d ' ')
_lane FF4 fail-fast "control — a healthy runner (rc=0) is called for all 4 (2 probes x 2 arms), not stopped early" "4" "$ff2_calls"
live_after="$(_live_hash)"
_lane FF5 fail-fast "live nightly record untouched by the suite (hash before == after, or both ABSENT)" "$live_before" "$live_after"
[ -s "$T/failfast_report_ok.md" ] && ff_rep=yes || ff_rep=no
_lane FF6 fail-fast "--report-out receives the report instead of the live path" "yes" "$ff_rep"

# 🟥 FF7/FF7b — the seam must bypass the CLI preflight, and ONLY the seam. Measured 2026-09-05 on
# CI (ubuntu, no `claude` on PATH): probe_live_eval.sh checked `command -v claude` BEFORE the
# runner seam, so the stub was never called — FF2/FF3/FF4/FF6 red, FF1 green by coincidence (both
# paths exit 2). A developer machine with `claude` installed cannot see that, so this lane HIDES
# `claude` (a shadow PATH of symlinks to every other executable) and re-runs the healthy stub.
# FF7b is the control: on the REAL runner path with no `claude`, the script must still refuse.
SHADOW_NOCLAUDE="$T/shadow_noclaude"; mkdir -p "$SHADOW_NOCLAUDE"
IFS=':' read -r -a _ff_dirs <<< "$PATH"
for _d in "${_ff_dirs[@]}"; do
  [ -d "$_d" ] || continue
  for _f in "$_d"/*; do
    [ -x "$_f" ] && [ ! -d "$_f" ] || continue
    _b="${_f##*/}"; [ "$_b" = claude ] && continue
    [ -e "$SHADOW_NOCLAUDE/$_b" ] || ln -s "$_f" "$SHADOW_NOCLAUDE/$_b"
  done
done
if PATH="$SHADOW_NOCLAUDE" command -v claude >/dev/null 2>&1; then
  _lane FF7-FIXTURE fail-fast "shadow PATH hides claude (fixture potency — cannot run FF7 on this machine)" "hidden" "still-visible"
else
  COUNTER3="$T/failfast_counter_noclaude.txt"; : > "$COUNTER3"
  ( cd "$REPO_ROOT" && PATH="$SHADOW_NOCLAUDE" FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_ok.sh" FH_FAKESIM_COUNTER="$COUNTER3" \
      bash "$RUNNER" --subset 2 --model sonnet --no-evidence --out "$T/failfast_run_noclaude" --report-out "$T/failfast_report_noclaude.md" ) >/dev/null 2>&1
  ff7_calls=$(wc -l < "$COUNTER3" | tr -d ' ')
  _lane FF7 fail-fast "claude absent from PATH + stub runner: stub still called for all 4 (the seam bypasses the CLI preflight)" "4" "$ff7_calls"
  ff7b_out="$(cd "$REPO_ROOT" && PATH="$SHADOW_NOCLAUDE" bash "$RUNNER" --subset 2 --model sonnet --no-evidence --out "$T/failfast_run_noclaude_real" --report-out "$T/failfast_report_noclaude_real.md" 2>&1)"
  ff7b_rc=$?
  case "$ff7b_out" in *"claude CLI not on PATH"*) ff7b_msg=yes ;; *) ff7b_msg=no ;; esac
  _lane FF7b fail-fast "control — the REAL runner path with claude absent still exits 2 and names claude" "2/yes" "$ff7b_rc/$ff7b_msg"
fi


fi
echo "── majority over reps (2026-09-06) ───────────────────────────────"
# WHY THESE LANES EXIST. Until 2026-09-06 the scorer read only `*_r1.txt`, so a probe's verdict was
# one sample. Re-scoring three real run artifacts then found 5 of 12 probes FLAKY — two runs 15
# minutes apart with an identical `corpus_head_date` flipped 4 of them, and observed pass_rate was
# 0.50 / 0.67 / 0.67. The single-rep noise band is wider than the distance to the 0.80 threshold,
# so a reps=1 pass_rate cannot support a threshold decision. score_run now takes `reps` and votes.
# These lanes pin the composition rules — especially MV4, which is the one a majority could quietly
# launder.
_score_run() {  # $1=reps  $2..= per-rep spec, one arg per rep: "P" pass | "F" fail | "U" uncal | "X" not-run
  local reps="$1"; shift
  python3 - "$REPO_ROOT" "$reps" "$@" <<'PY'
import sys, os, json, tempfile
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import score_run
reps = int(sys.argv[2]); specs = sys.argv[3:]
root = tempfile.mkdtemp(); base = os.path.join(root, 'G-X'); os.makedirs(base)
# pattern '🐿️'; present polarity. primary hit = pattern in primary; control hit = pattern in control.
for i, kind in enumerate(specs, start=1):
    if kind == 'X':          # neither file written -> that rep did not run
        continue
    prim = '🐿️ hi' if kind in ('P', 'U') else 'nothing here'
    ctrl = '🐿️ also here' if kind == 'U' else 'weather'
    open(os.path.join(base, 'primary_r%d.txt' % i), 'w').write(prim)
    open(os.path.join(base, 'control_r%d.txt' % i), 'w').write(ctrl)
rows = score_run([{'id': 'G-X', 'polarity': 'present', 'expect_re': '🐿️'}],
                 root, ['G-X'], 0.8, 'sonnet', reps=reps)['rows'][0]
print('%s %s' % (rows['verdict'], rows.get('reps')))
PY
}

r="$(_score_run 3 P P P)"
_lane MV1 majority "3 reps all pass -> PASS, spread kept as 3/3" "PASS 3/3" "$r"

r="$(_score_run 3 P P F)"
_lane MV2 majority "2 of 3 pass -> PASS (strict majority), spread 2/3" "PASS 2/3" "$r"

r="$(_score_run 3 P F F)"
_lane MV3 majority "1 of 3 pass -> FAIL, spread 1/3" "FAIL 1/3" "$r"

# 🟥 MV4 is the load-bearing one. UNCALIBRATED is deliberately NOT majority-voted: if the pattern
# fires on a known-negative even once, discrimination is in doubt, and a 2-of-3 majority would
# launder that doubt into a PASS. Two of the three reps here pass cleanly — a naive majority says
# PASS. The scorer must not.
r="$(_score_run 3 P P U)"
_lane MV4 majority "one rep UNCALIBRATED outranks a passing majority (no laundering)" "UNCALIBRATED 2/3" "$r"

# MV5: a rep that never ran is excluded from the denominator, not counted as a failure — "did not
# run" and "ran and failed" are different facts (the not-found-is-not-zero rule).
r="$(_score_run 3 X P P)"
_lane MV5 majority "a non-running rep leaves the denominator, not the numerator" "PASS 2/2" "$r"

r="$(_score_run 3 X X X)"
_lane MV6 majority "no rep ran -> FAILED-TO-RUN, never FAIL" "FAILED-TO-RUN 0/0" "$r"

# MV7: control — the default path (reps=1) must be byte-for-byte the old behavior. A change that
# only works at reps=3 would silently alter every existing caller.
r="$(_score_run 1 P)"
_lane MV7 majority "control: reps=1 unchanged (PASS, 1/1)" "PASS 1/1" "$r"

r="$(_score_run 1 F)"
_lane MV8 majority "control: reps=1 failing case unchanged" "FAIL 0/1" "$r"

echo ""
echo "── run-blackout / second control / advisory (2026-09-14) ─────────"
# WHY THESE LANES EXIST. On 2026-09-13 all 11 probes scored 0/3 — G-GREET-01 included, which is 3/3
# on every other night in the record — and the report rendered ten of them as FAIL: "the rule did
# not fire", when nothing had been measured at all. score_run now separates those two facts.
# _blackout: $1=polarity-spec list "id:pol:primaryhits:controlhits" (hits = 3 chars of 1/0)
#            prints "OVERALL rc silent/scored blackout suspect firstrowverdict"
_blackout() {
  python3 - "$REPO_ROOT" "$@" <<'PY'
import sys, os, tempfile
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import score_run
PAT = 'XHITX'
root = tempfile.mkdtemp(); live = []; ids = []
for spec in sys.argv[2:]:
    pid, pol, ph, ch = spec.split(':')
    base = os.path.join(root, pid); os.makedirs(base)
    for i in range(3):
        open(os.path.join(base, 'primary_r%d.txt' % (i+1)), 'w').write(PAT if ph[i] == '1' else 'x')
        open(os.path.join(base, 'control_r%d.txt' % (i+1)), 'w').write(PAT if ch[i] == '1' else 'x')
    live.append({'id': pid, 'polarity': pol, 'expect_re': PAT}); ids.append(pid)
r = score_run(live, root, ids, 0.8, 'sonnet', reps=3)
print('%s %d %d/%d %s %s %s' % (r['overall'], r['rc'], r['silent'], r['scored'],
                                r['blackout'], r['blackout_suspect'], r['rows'][0]['verdict']))
PY
}

# BL1 — the 2026-09-13 shape: every probe silent in BOTH arms. Nothing was measured.
r="$(_blackout A:present:000:000 B:present:000:000 C:present:000:000 D:present:000:000)"
_lane BL1 blackout "all probes silent in both arms -> RUN-BLACKOUT, rows UNCALIBRATED not FAIL" \
  "UNCALIBRATED 2 4/4 True False UNCALIBRATED" "$r"

# 🟥 BL2 is the load-bearing control, and it is the 2026-09-12 shape. ONE probe's channel was alive
# (its pattern hit), so a verdict IS computable and a genuine broad regression is a live hypothesis.
# Converting this to UNCALIBRATED would hide exactly the failure the instrument exists to catch.
# Verdict must be untouched; only an advisory flag is raised.
r="$(_blackout A:present:111:000 B:present:000:000 C:present:000:000 D:present:000:000)"
_lane BL2 blackout "one live channel -> NOT blackout; verdict stays FAIL, suspect flag only" \
  "FAIL 1 3/4 False True PASS" "$r"

# BL3 — control: a healthy run must not trip either flag. Without this, BL1/BL2 could both be
# passing because the detector fires on everything.
r="$(_blackout A:present:111:000 B:present:111:000 C:present:111:000 D:present:111:000)"
_lane BL3 blackout "control — a healthy run raises neither flag" \
  "PASS 0 0/4 False False PASS" "$r"

# BL4 — the >=3 guard. A two-probe spot-check that finds nothing is the ORDINARY answer ("the rule
# did not fire"), not evidence the instrument died. Widening the guard down to 1 would make every
# failing single-probe --ids run report itself as unmeasurable.
r="$(_blackout A:present:000:000 B:present:000:000)"
_lane BL4 blackout "fewer than 3 scored probes -> no blackout (a spot-check keeps its FAIL)" \
  "FAIL 1 2/2 False True FAIL" "$r"

# BL5 — the advisory boundary sits at a MAJORITY (0.50), not at the observed incident value (0.73).
# 2 of 4 silent is exactly 0.50 and must raise the flag while leaving the verdict alone.
r="$(_blackout A:present:111:000 B:present:111:000 C:present:000:000 D:present:000:000)"
_lane BL5 blackout "silent_fraction exactly 0.50 -> suspect flag, verdict unchanged" \
  "FAIL 1 2/4 False True PASS" "$r"

# ── second control (control_input_b) + advisory channel ───────────────────────────────────────
# _ctrlb: $1=has_b(y/n) $2=ctrl hit(1/0) $3=ctrl_b hit(1/0|MISSING) $4=advisory(y/n)
#         prints "VERDICT|reason"
_ctrlb() {
  python3 - "$REPO_ROOT" "$@" <<'PY'
import sys, os, tempfile
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import score_run
has_b, ch, cbh, adv = sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]
root = tempfile.mkdtemp(); base = os.path.join(root, 'X'); os.makedirs(base)
for i in (1, 2, 3):
    open(os.path.join(base, 'primary_r%d.txt' % i), 'w').write('HIT and deep-clarify')
    open(os.path.join(base, 'control_r%d.txt' % i), 'w').write('HIT' if ch == '1' else 'x')
    if cbh != 'MISSING':
        open(os.path.join(base, 'control_b_r%d.txt' % i), 'w').write('HIT' if cbh == '1' else 'x')
spec = {'id': 'X', 'polarity': 'present', 'expect_re': 'HIT'}
if has_b == 'y':
    spec['control_input_b'] = 'second known-negative'
if adv == 'y':
    spec['advisory_re'] = 'deep-clarify'
row = score_run([spec], root, ['X'], 0.8, 'sonnet', reps=3)['rows'][0]
print('%s|%s' % (row['verdict'], row.get('reason', '')))
PY
}

# CB1 — the whole point of a second known-negative: it catches a false positive the FIRST control
# cannot see. control stays clean, control_b fires -> the pattern does not discriminate.
r="$(_ctrlb y 0 1 n)"
_lane CB1 control-b "a hit in the SECOND control alone -> UNCALIBRATED" "UNCALIBRATED|" "$r"

# CB2 — 🟥 the degrade direction. A declared second control that produced nothing DID NOT RUN, and
# an uncalibrated probe must never read as calibrated-and-passing. Folding a missing calibration
# arm into "the control stayed silent, so we discriminate" is not-found-is-not-zero aimed at the
# calibration channel.
r="$(_ctrlb y 0 MISSING n)"
_lane CB2 control-b "declared control_b that never ran -> FAILED-TO-RUN, never PASS" \
  "FAILED-TO-RUN|control_b: rc=? bytes=0" "$r"

# CB3 — control: a probe with NO control_b declared behaves exactly as before. A change that only
# works for the new field would silently alter all 12 existing probes.
r="$(_ctrlb n 0 MISSING n)"
_lane CB3 control-b "control — no control_b declared -> unchanged PASS" "PASS|" "$r"

# CB4 — control: clean both controls still passes (CB1 must not be passing because control_b
# poisons everything).
r="$(_ctrlb y 0 0 n)"
_lane CB4 control-b "control — both known-negatives clean -> PASS" "PASS|" "$r"

# AD1 — the advisory channel records the ROUTE while the widened pattern scores the BEHAVIOR, and
# it must NEVER move the verdict. This is what keeps the G-TRIG-07 proposal-format residual visible
# after the row goes green.
r="$(_ctrlb n 0 MISSING y)"
_lane AD1 advisory "advisory_re is recorded in reason and does not change the verdict" \
  "PASS|advisory[deep-clarify] 3/3" "$r"

echo ""
if [ "$NOPROBES" -eq 1 ]; then _skipblock "evidence preservation EV1-EV8 (runner --ids needs probes.md)"; else
echo "── evidence preservation (2026-09-14) ────────────────────────────"
# WHY. Every run's response bodies went into a mktemp and died with it, so 2026-09-12 (pass_rate
# 0.18) and 2026-09-13 (every probe 0/3) are PERMANENTLY unattributable — model blip, rate limit,
# clone failure and real regression all left the same trace: none. These lanes pin that the flat
# artifacts survive AND that the clone trees do not (sim_isolated_run.sh puts a full
# `git clone --local` under <out>/w_<arm>_r<n>/repo; preserving those would be tens of GB a night).
EVSTUB="$T/ev_stub"; mkdir -p "$EVSTUB"
cat > "$EVSTUB/fake_sim_bodies.sh" <<'FAKEEV'
#!/usr/bin/env bash
arm=""; out=""
while [ $# -gt 0 ]; do
  case "$1" in
    --arm) arm="$2"; shift 2 ;;
    --out) out="$2"; shift 2 ;;
    *) shift ;;
  esac
done
mkdir -p "$out"
printf '🐿️ stub body for %s\n' "$arm" > "$out/${arm}_r1.txt"
printf 'stub prompt\n'  > "$out/${arm}_r1.prompt.txt"
printf 'corpus\tX\n'    > "$out/${arm}_r1.meta.tsv"
# the clone tree the real runner leaves behind — must NOT be preserved
mkdir -p "$out/w_${arm}_r1/repo/deep/nested"
head -c 200000 /dev/zero > "$out/w_${arm}_r1/repo/deep/nested/big.bin" 2>/dev/null
echo "RESULT: CLEAN"
exit 0
FAKEEV
chmod +x "$EVSTUB/fake_sim_bodies.sh"

EVROOT="$T/evidence_root"
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$EVSTUB/fake_sim_bodies.sh" \
    FH_LIVE_EVAL_EVIDENCE_ROOT="$EVROOT" \
    bash "$RUNNER" --ids "G-GREET-01,G-TRIG-07" --report-out "$T/ev_report.md" ) >"$T/ev.log" 2>&1

ev_day="$(find "$EVROOT" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sed -n 1p)"
_lane EV1 evidence "a run creates a dated evidence dir under the evidence root" \
  "yes" "$([ -n "$ev_day" ] && echo yes || echo no)"

_lane EV2 evidence "the response BODY is preserved (primary_r1.txt survives the mktemp)" \
  "yes" "$([ -s "$ev_day/G-TRIG-07/primary_r1.txt" ] && echo yes || echo no)"

# 🟥 EV3 is the cost guard. `find -maxdepth 1 -type f` is the only thing standing between this
# feature and tens of GB a night; if someone "simplifies" it to `cp -r`, this lane is what says so.
clone_leak=$(find "$EVROOT" -name 'big.bin' 2>/dev/null | wc -l | tr -d ' ')
_lane EV3 evidence "the per-rep CLONE TREE is NOT preserved (w_*/repo/** excluded)" "0" "$clone_leak"

# EV4: the second control's body is preserved too — it is the arm a future reader needs most when
# a probe scores UNCALIBRATED and they have to see WHICH negative leaked.
_lane EV4 evidence "control body preserved alongside primary" \
  "yes" "$([ -s "$ev_day/G-TRIG-07/control_r1.txt" ] && echo yes || echo no)"

# EV5: the verdict travels with the bodies — a body set with no report forces the next reader to
# re-derive what the run concluded.
_lane EV5 evidence "the run's report is copied in beside the bodies" \
  "yes" "$([ -s "$ev_day/_report.md" ] && echo yes || echo no)"

# 🟥 EV6 — the delete guard. The ONLY line in probe_live_eval.sh that removes anything must refuse
# to run against a root outside $REPO_ROOT/tracks/_meta, which is exactly the case this lane is in.
# Without this, an overridable evidence root would be an overridable `rm -rf` target.
case "$(cat "$T/ev.log" 2>/dev/null)" in
  *"refusing to prune"*) ev_guard=yes ;;
  *) ev_guard=no ;;
esac
_lane EV6 evidence "prune REFUSES an evidence root outside tracks/_meta (and says so)" "yes" "$ev_guard"

# EV7 control: --no-evidence really writes nothing, so EV1-EV5 are not passing on a path that gets
# populated no matter what the flag says.
EVROOT2="$T/evidence_root_off"
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$EVSTUB/fake_sim_bodies.sh" \
    FH_LIVE_EVAL_EVIDENCE_ROOT="$EVROOT2" \
    bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/ev_report2.md" ) >/dev/null 2>&1
_lane EV7 evidence "control — --no-evidence creates no evidence root at all" \
  "absent" "$([ -d "$EVROOT2" ] && echo present || echo absent)"

# 🟥 EV8 — the live evidence path must be untouched by this suite, same guard as FF5 for the report.
LIVE_EV="$REPO_ROOT/tracks/_meta/live_eval_runs"
_lane EV8 evidence "control — the LIVE evidence dir was not written by these lanes" \
  "$LIVE_EV_BEFORE" "$([ -d "$LIVE_EV" ] && find "$LIVE_EV" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ' || echo ABSENT)"

fi
echo ""
echo "── budget line + --target split (2026-10-17) ─────────────────────"
# WHY. A FAIL that ended at a harness cap (timeout) reads identically to a real FAIL, and one pooled
# pass_rate cannot say whether a repair fixed its target or moved everything. These lanes pin that
# every row carries the cap and ended_at_cap (three-valued: a missing record is UNKNOWN, never no),
# and that --target splits the summary while the default output is untouched.
_budget() {  # $1=ended value for primary_r1 meta, or MISSING  -> "ended_at_cap|budget"
  python3 - "$REPO_ROOT" "$1" <<'PY'
import sys, os, tempfile
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import score_run
root = tempfile.mkdtemp(); base = os.path.join(root, 'G-X'); os.makedirs(base)
open(os.path.join(base, 'primary_r1.txt'), 'w').write('nothing')
open(os.path.join(base, 'control_r1.txt'), 'w').write('weather')
for arm in ('primary', 'control'):
    if sys.argv[2] == 'MISSING':
        continue
    if sys.argv[2] in ('PARTIAL', 'WALLNOMETA') and arm == 'primary':
        continue                       # transcript present, meta absent: ran but unmeasured
    end = sys.argv[2] if arm == 'primary' else 'no'
    wall = ''
    if sys.argv[2] == 'WALL':
        end, wall = 'no', 'wall_s\t%d\n' % (3 if arm == 'primary' else 7)
    if sys.argv[2] == 'WALLNOMETA':
        end, wall = 'no', 'wall_s\t4\n'
    if sys.argv[2] == 'WALLBAD':
        end, wall = 'no', ('wall_s\t\u00b2\n' if arm == 'primary' else 'wall_s\t6\n')
    if sys.argv[2] == 'WALLHALF':
        end, wall = 'no', ('wall_s\t5\n' if arm == 'primary' else 'wall_s\t\n')
    open(os.path.join(base, arm + '_r1.meta.tsv'), 'w').write(
        'rc\t0\ntimeout_s\t900\nmax_turns\tunset\ntoken_cap\tunset\nended_at_cap\t%s\n%s' % (end, wall))
r = score_run([{'id': 'G-X', 'polarity': 'present', 'expect_re': 'ZZZ'}], root, ['G-X'], 0.8, 'sonnet')['rows'][0]
print('%s|%s|%s' % (r['verdict'], r['ended_at_cap'], r['budget']))
PY
}
r="$(_budget yes)"
_lane BU1 budget "KNOWN-POSITIVE — a FAIL whose primary episode ended at the cap says so" \
  "FAIL|yes|timeout=900s max_turns=unset tokens=unset ended_at_cap=yes (1/2 episodes) wall_s=UNMEASURED tokens_used=UNMEASURED" "$r"
r="$(_budget no)"
_lane BU2 budget "KNOWN-NEGATIVE — a FAIL that ended on its own says ended_at_cap=no" \
  "FAIL|no|timeout=900s max_turns=unset tokens=unset ended_at_cap=no wall_s=UNMEASURED tokens_used=UNMEASURED" "$r"
r="$(_budget MISSING)"
_lane BU3 budget "no meta recorded -> UNKNOWN (not measured is not no)" \
  "FAIL|UNKNOWN|no episode meta (cap not recorded)" "$r"
# BU5 (review B1): one episode's meta missing while its transcript exists must not let the other
# episode's `no` stand for the row — before the fix this printed `...|no|...`.
r="$(_budget PARTIAL)"
_lane BU5 budget "partial meta (transcript without meta) -> UNKNOWN, not the other episode's no" \
  "FAIL|UNKNOWN|timeout=900s max_turns=unset tokens=unset ended_at_cap=UNKNOWN wall_s=UNMEASURED tokens_used=UNMEASURED" "$r"

# BU6/BU7 cost axis (2026-11-12): wall seconds sit next to the verdict, never in it; tokens stay UNMEASURED.
r="$(_budget WALL)"
_lane BU6 budget "KNOWN-POSITIVE — wall_s recorded in both episodes -> range, verdict unchanged" \
  "FAIL|no|timeout=900s max_turns=unset tokens=unset ended_at_cap=no wall_s=3..7 tokens_used=UNMEASURED" "$r"
r="$(_budget WALLHALF)"
_lane BU7 budget "one episode's wall_s empty -> counted as unmeasured, not as 0" \
  "FAIL|no|timeout=900s max_turns=unset tokens=unset ended_at_cap=no wall_s=5..5 (1/2 episodes unmeasured) tokens_used=UNMEASURED" "$r"
r="$(_budget WALLNOMETA)"
_lane BU8 budget "transcript without meta next to a measured episode -> range flagged partial (codex R1 A)" \
  "FAIL|UNKNOWN|timeout=900s max_turns=unset tokens=unset ended_at_cap=UNKNOWN wall_s=4..4 (1/2 episodes unmeasured) tokens_used=UNMEASURED" "$r"
r="$(_budget WALLBAD)"
_lane BU9 budget "non-ASCII digit wall_s does not crash scoring; counted unmeasured (codex R1 A)" \
  "FAIL|no|timeout=900s max_turns=unset tokens=unset ended_at_cap=no wall_s=6..6 (1/2 episodes unmeasured) tokens_used=UNMEASURED" "$r"

# BU4/TG*: end to end through the runner with a stub sim that writes the meta the real runner writes.
if [ "$NOPROBES" -eq 1 ]; then _skipblock "budget/target runner lanes BU4 TG3-TG5 (need probes.md)"; else
BSTUB="$T/bud_stub"; mkdir -p "$BSTUB"
cat > "$BSTUB/fake_sim_budget.sh" <<'FAKEBUD'
#!/usr/bin/env bash
arm=""; out=""
while [ $# -gt 0 ]; do case "$1" in --arm) arm="$2"; shift 2 ;; --out) out="$2"; shift 2 ;; *) shift ;; esac; done
mkdir -p "$out"
printf 'stub body %s\n' "$arm" > "$out/${arm}_r1.txt"
if [ "${FH_BUD_STUB_CAP:-no}" = yes ]; then rc=124; end=yes; else rc=0; end=no; fi
printf 'rc\t%s\ntimeout_s\t900\nmax_turns\tunset\ntoken_cap\tunset\nended_at_cap\t%s\n' "$rc" "$end" > "$out/${arm}_r1.meta.tsv"
echo "RESULT: CLEAN"; exit 0
FAKEBUD
chmod +x "$BSTUB/fake_sim_budget.sh"
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_budget.sh" FH_BUD_STUB_CAP=yes \
    bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/bud_report.md" ) >"$T/bud.log" 2>&1
_lane BU4 budget "runner -> report row carries 'ended_at_cap=yes' when the stub hit its cap" \
  "yes" "$(grep -E '^\| G-GREET-01 ' "$T/bud_report.md" | grep -q 'ended_at_cap=yes' && echo yes || echo no)"

# SF1-SF3 state fingerprint (2026-11-11): one line per rep, appended after the verdict, never scored.
# SF1 the budget stub writes no treediff → the line says MISSING (not measured ≠ 0).
_lane SF1 state-fp "stub without treediff: report carries 'treediff=MISSING' for both arms" "2" \
  "$(grep -cE '^state-fingerprint: G-GREET-01 (primary|control) r1 treediff=MISSING$' "$T/bud_report.md")"
# SF2 a stub that writes a treediff + the changed file → changed=1 with a hash; a second run with
#     different file bytes but the SAME porcelain line gets a different hash (state, not output).
cat > "$BSTUB/fake_sim_state.sh" <<'FAKESTATE'
#!/usr/bin/env bash
arm=""; out=""
while [ $# -gt 0 ]; do case "$1" in --arm) arm="$2"; shift 2 ;; --out) out="$2"; shift 2 ;; *) shift ;; esac; done
mkdir -p "$out/w_${arm}_r1/repo"
printf 'stub body %s\n' "$arm" > "$out/${arm}_r1.txt"
printf 'rc\t0\ntimeout_s\t900\nmax_turns\tunset\ntoken_cap\tunset\nended_at_cap\tno\n' > "$out/${arm}_r1.meta.tsv"
case "${FH_STATE_STUB_KIND:-file}" in
  file)   printf '?? note.txt\n' > "$out/${arm}_r1.treediff.txt"
          printf '%s\n' "${FH_STATE_STUB_BYTES:-a}" > "$out/w_${arm}_r1/repo/note.txt" ;;
  dir)    printf '?? newdir/\n' > "$out/${arm}_r1.treediff.txt"; mkdir -p "$out/w_${arm}_r1/repo/newdir"
          printf '%s\n' "${FH_STATE_STUB_BYTES:-a}" > "$out/w_${arm}_r1/repo/newdir/f.txt" ;;
  quoted) printf '?? "a b.txt"\n' > "$out/${arm}_r1.treediff.txt"
          printf '%s\n' "${FH_STATE_STUB_BYTES:-a}" > "$out/w_${arm}_r1/repo/a b.txt" ;;
  unread) printf '?? note.txt\n' > "$out/${arm}_r1.treediff.txt"; chmod 000 "$out/${arm}_r1.treediff.txt" ;;
  rename) printf 'R  old.txt -> new.txt\n' > "$out/${arm}_r1.treediff.txt"
          printf '%s\n' "${FH_STATE_STUB_BYTES:-a}" > "$out/w_${arm}_r1/repo/new.txt" ;;
  lockedfile) printf ' M secret.txt\n' > "$out/${arm}_r1.treediff.txt"
          printf 'x\n' > "$out/w_${arm}_r1/repo/secret.txt"; chmod 000 "$out/w_${arm}_r1/repo/secret.txt" ;;
esac
echo "RESULT: CLEAN"; exit 0
FAKESTATE
chmod +x "$BSTUB/fake_sim_state.sh"
for v in a b; do
  ( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_state.sh" FH_STATE_STUB_BYTES="$v" \
      bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/sf_$v.md" ) >"$T/sf_$v.log" 2>&1
done
sf_a="$(grep -E '^state-fingerprint: G-GREET-01 primary r1 changed=1 unhashed=0 sha256=[0-9a-f]{16}$' "$T/sf_a.md")"
sf_b="$(grep -E '^state-fingerprint: G-GREET-01 primary r1 changed=1 unhashed=0 sha256=[0-9a-f]{16}$' "$T/sf_b.md")"
_lane SF2 state-fp "treediff present: changed=1 + hash; same porcelain, different bytes → different hash" "yes" \
  "$([ -n "$sf_a" ] && [ -n "$sf_b" ] && [ "$sf_a" != "$sf_b" ] && echo yes || echo no)"
# Codex R1 (2026-11-11): SF4 a changed DIRECTORY is hashed over its files (different bytes → different hash)
for v in a b; do
  ( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_state.sh" FH_STATE_STUB_KIND=dir FH_STATE_STUB_BYTES="$v" \
      bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/sfd_$v.md" ) >"$T/sfd_$v.log" 2>&1
done
_lane SF4 state-fp "untracked directory: content change moves the hash" "yes" \
  "$(a=$(grep '^state-fingerprint: G-GREET-01 primary r1 changed=1 ' "$T/sfd_a.md"); b=$(grep '^state-fingerprint: G-GREET-01 primary r1 changed=1 ' "$T/sfd_b.md"); [ -n "$a" ] && [ "$a" != "$b" ] && echo yes || echo no)"
# SF5 a git-quoted path is named as unhashed, never silently folded into «same hash»
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_state.sh" FH_STATE_STUB_KIND=quoted \
    bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/sfq.md" ) >"$T/sfq.log" 2>&1
_lane SF5 state-fp "quoted porcelain path → unhashed=1 on the line" "1" \
  "$(grep -cE '^state-fingerprint: G-GREET-01 primary r1 changed=1 unhashed=1 ' "$T/sfq.md")"
# SF6 an unreadable treediff says UNREADABLE, not changed=0 (skipped as root: root reads mode 000)
if [ "$(id -u)" = 0 ]; then _skipblock "SF6 (root reads mode-000 files)"; else
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_state.sh" FH_STATE_STUB_KIND=unread \
    bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/sfu.md" ) >"$T/sfu.log" 2>&1
_lane SF6 state-fp "unreadable treediff → treediff=UNREADABLE" "1" \
  "$(grep -cE '^state-fingerprint: G-GREET-01 primary r1 treediff=UNREADABLE$' "$T/sfu.md")"
chmod -R u+rwx "$T" 2>/dev/null
fi
# Codex R2: SF7 rename record and SF8 unreadable listed file → counted as unhashed
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_state.sh" FH_STATE_STUB_KIND=rename \
    bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/sfr.md" ) >"$T/sfr.log" 2>&1
_lane SF7 state-fp "rename record → unhashed=1" "1" "$(grep -cE '^state-fingerprint: G-GREET-01 primary r1 changed=1 unhashed=1 ' "$T/sfr.md")"
if [ "$(id -u)" != 0 ]; then
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_state.sh" FH_STATE_STUB_KIND=lockedfile \
    bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/sfl.md" ) >"$T/sfl.log" 2>&1
_lane SF8 state-fp "unreadable listed file → unhashed=1" "1" "$(grep -cE '^state-fingerprint: G-GREET-01 primary r1 changed=1 unhashed=1 ' "$T/sfl.md")"
chmod -R u+rwx "$T" 2>/dev/null
fi
# SF3 the fingerprint never moves a verdict: the G-GREET-01 report row is byte-identical across a/b.
_lane SF3 state-fp "verdict row identical across runs whose end states differ" "yes" \
  "$([ -n "$(grep -E '^\| G-GREET-01 ' "$T/sf_a.md")" ] && [ "$(grep -E '^\| G-GREET-01 ' "$T/sf_a.md")" = "$(grep -E '^\| G-GREET-01 ' "$T/sf_b.md")" ] && echo yes || echo no)"

# BP1-BP4 behaviour profile (2026-11-17): one record-only line per rep, appended after the verdict.
# BP1 the budget stub writes no stream → MISSING for both arms (not measured ≠ 0).
_lane BP1 behave-prof "stub without stream: report carries 'trace=MISSING' for both arms" "2" \
  "$(grep -cE '^behaviour-profile: G-GREET-01 (primary|control) r1 trace=MISSING$' "$T/bud_report.md")"
# BP2 a stub that writes a stream: primary explores + runs a test, control only explores. The stub writes no
#     tool_result, so first_error is «unknown» (not measured), never «none».
cat > "$BSTUB/fake_sim_trace.sh" <<'FAKETRACE'
#!/usr/bin/env bash
arm=""; out=""
while [ $# -gt 0 ]; do case "$1" in --arm) arm="$2"; shift 2 ;; --out) out="$2"; shift 2 ;; *) shift ;; esac; done
mkdir -p "$out"
printf 'stub body %s\n' "$arm" > "$out/${arm}_r1.txt"
printf 'rc\t0\ntimeout_s\t900\nmax_turns\tunset\ntoken_cap\tunset\nended_at_cap\tno\n' > "$out/${arm}_r1.meta.tsv"
if [ "$arm" = primary ]; then cmd='bash scripts/test_x_lanes.sh'; else cmd='ls tracks'; fi
{ printf '{"type":"system","subtype":"init","tools":["Read","Bash"],"mcp_servers":[]}\n'
  printf '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"a","name":"Read","input":{"file_path":"CATALOG.md"}}]}}\n'
  printf '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"b","name":"Bash","input":{"command":"%s"}}]}}\n' "$cmd"
  # primary's result event carries the real `claude -p` cost keys (CA2); control's carries none (MISSING, not 0)
  if [ "$arm" = primary ]; then
    printf '{"type":"result","subtype":"success","result":"stub body","duration_ms":1761,"num_turns":1,"total_cost_usd":0.00557687,"usage":{"input_tokens":2,"cache_creation_input_tokens":27094,"cache_read_input_tokens":11837,"output_tokens":79}}\n'
  else printf '{"type":"result","subtype":"success","result":"stub body"}\n'; fi; } > "$out/${arm}_r1.stream.jsonl"
[ "$arm" = control ] && [ "${FH_TRACE_STUB_BAD:-no}" = yes ] && printf 'not json\x00' > "$out/${arm}_r1.stream.jsonl" && chmod 000 "$out/${arm}_r1.stream.jsonl"
echo "RESULT: CLEAN"; exit 0
FAKETRACE
chmod +x "$BSTUB/fake_sim_trace.sh"
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_trace.sh" \
    bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/bp.md" ) >"$T/bp.log" 2>&1
_lane BP2 behave-prof "stream present: per-arm counts (primary runs a test, control only explores)" "yes" \
  "$(grep -qxF 'behaviour-profile: G-GREET-01 primary r1 explore=1 edit=0 test-run=1 other=0 total=2 first_error=unknown' "$T/bp.md" \
     && grep -qxF 'behaviour-profile: G-GREET-01 control r1 explore=2 edit=0 test-run=0 other=0 total=2 first_error=unknown' "$T/bp.md" && echo yes || echo no)"
# BP3 FH_LIVE_TRACE=0 keeps no stream → one «not recorded» line, not a MISSING line per rep
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_trace.sh" FH_LIVE_TRACE=0 \
    bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/bp0.md" ) >"$T/bp0.log" 2>&1
_lane BP3 behave-prof "FH_LIVE_TRACE=0 → one 'not recorded' line, no per-rep lines" "1 0" \
  "$(grep -c '^behaviour-profile: not recorded — FH_LIVE_TRACE=0' "$T/bp0.md") $(grep -c '^behaviour-profile: G-GREET-01' "$T/bp0.md")"
# BP4 an unreadable stream says UNREADABLE (skipped as root: root reads mode 000)
if [ "$(id -u)" != 0 ]; then
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_trace.sh" FH_TRACE_STUB_BAD=yes \
    bash "$RUNNER" --ids "G-GREET-01" --no-evidence --report-out "$T/bpu.md" ) >"$T/bpu.log" 2>&1
_lane BP4 behave-prof "unreadable stream → trace=UNREADABLE, not counts of 0" "1" \
  "$(grep -cxF 'behaviour-profile: G-GREET-01 control r1 trace=UNREADABLE' "$T/bpu.md")"
chmod -R u+rwx "$T" 2>/dev/null
fi
# BP5 the profile never moves a verdict: the G-GREET-01 row is identical with and without streams.
_lane BP5 behave-prof "verdict row identical with stream (BP2) and without (FH_LIVE_TRACE=0)" "yes" \
  "$([ -n "$(grep -E '^\| G-GREET-01 ' "$T/bp.md")" ] && [ "$(grep -E '^\| G-GREET-01 ' "$T/bp.md")" = "$(grep -E '^\| G-GREET-01 ' "$T/bp0.md")" ] && echo yes || echo no)"

# CA1-CA4 cost axis (2026-11-30, AQ-20261112-3): one record-only line per rep from the stream's result event.
# CA1 no stream on disk → MISSING for both arms (not measured ≠ 0)
_lane CA1 cost-axis "stub without stream: report carries 'cost: … trace=MISSING' for both arms" "2" \
  "$(grep -cE '^cost: G-GREET-01 (primary|control) r1 trace=MISSING$' "$T/bud_report.md")"
# CA2 the known pair: primary's event carries every key → exact values; control's carries none → every field MISSING
_lane CA2 cost-axis "result event with cost keys → values; without → each field MISSING, never 0" "yes" \
  "$(grep -qxF 'cost: G-GREET-01 primary r1 wall_ms=1761 turns=1 in_tok=2 cache_write_tok=27094 cache_read_tok=11837 out_tok=79 usd=0.00557687' "$T/bp.md" \
     && grep -qxF 'cost: G-GREET-01 control r1 wall_ms=MISSING turns=MISSING in_tok=MISSING cache_write_tok=MISSING cache_read_tok=MISSING out_tok=MISSING usd=MISSING' "$T/bp.md" && echo yes || echo no)"
# CA3 FH_LIVE_TRACE=0 → one «not recorded» line, no per-rep lines
_lane CA3 cost-axis "FH_LIVE_TRACE=0 → one 'not recorded' line, no per-rep lines" "1 0" \
  "$(grep -c '^cost: not recorded — FH_LIVE_TRACE=0' "$T/bp0.md") $(grep -c '^cost: G-GREET-01' "$T/bp0.md")"
# CA4 an unreadable stream says UNREADABLE (same run as BP4; skipped as root)
if [ "$(id -u)" != 0 ]; then
_lane CA4 cost-axis "unreadable stream → cost trace=UNREADABLE, not 0" "1" \
  "$(grep -cxF 'cost: G-GREET-01 control r1 trace=UNREADABLE' "$T/bpu.md")"
fi

# TG3 default output unchanged: no --target -> no split section anywhere.
_lane TG3 target "default (no --target): report has no 'Target split' section" \
  "no" "$(grep -q 'Target split' "$T/bud_report.md" && echo yes || echo no)"

# TG4 a --target that is not in the run is refused BEFORE any live call (stub counter stays empty).
TGCOUNT="$T/tg_counter"; : > "$TGCOUNT"
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_ok.sh" FH_FAKESIM_COUNTER="$TGCOUNT" \
    bash "$RUNNER" --ids "G-GREET-01" --target NOT-A-PROBE --no-evidence --report-out "$T/tg4.md" ) >/dev/null 2>&1
tg4_rc=$?
_lane TG4 target "unknown --target -> rc=2 and zero runner calls" "2/0" "$tg4_rc/$(wc -l < "$TGCOUNT" | tr -d ' ')"

# TG5 --target + --before through the runner: section present, before side filled in.
cat > "$T/prev.md" <<'PREV'
## Run — model=sonnet threshold=0.80

| Probe | Verdict | reps(pass/ran) | primary_hit | control_hit | polarity | Reason |
|---|---|---|---|---|---|---|
| G-GREET-01 | FAIL | 0/1 | False | False | present |  |
PREV
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$BSTUB/fake_sim_budget.sh" \
    bash "$RUNNER" --ids "G-GREET-01,G-TRIG-07" --target G-GREET-01 --before "$T/prev.md" \
    --no-evidence --report-out "$T/tg5.md" ) >"$T/tg5.log" 2>&1
_lane TG5 target "--target + --before: report has the split, target before=FAIL shown" \
  "yes" "$(grep -q '^## Target split — G-GREET-01' "$T/tg5.md" && grep -q 'before=FAIL' "$T/tg5.md" && echo yes || echo no)"
fi

_target() {  # $1=before verdicts "A:V,B:V,.." $2=after verdicts ; target=A -> prints summary tokens
  python3 - "$REPO_ROOT" "$1" "$2" <<'PY'
import sys, os
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import split_by_target
parse = lambda s: dict(x.split(':') for x in s.split(','))
before, after = parse(sys.argv[2]), parse(sys.argv[3])
t = split_by_target([{'id': k, 'verdict': v, 'ended_at_cap': 'no'} for k, v in after.items()], 'A', before)
print('%s>%s | others %s>%s | moved=%s' % (t['before']['target'], t['after_target'],
      t['before']['others']['passed'], t['after_others']['passed'], len(t['moved'])))
PY
}
r="$(_target 'A:FAIL,B:PASS,C:PASS' 'A:PASS,B:PASS,C:PASS')"
_lane TG1 target "target fixed, others untouched -> moved=0 (fixed the target, moved nothing else)" \
  "FAIL>PASS | others 2>2 | moved=0" "$r"
r="$(_target 'A:FAIL,B:PASS,C:PASS' 'A:PASS,B:FAIL,C:PASS')"
_lane TG2 target "KNOWN-NEGATIVE pair — target fixed but a neighbour regressed -> moved=1, others 2>1" \
  "FAIL>PASS | others 2>1 | moved=1" "$r"
# TG6 (review B4): a before-report that lacks the other probes must not render «others moved: none».
r="$(python3 - "$REPO_ROOT" <<'PY'
import sys, os
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import split_by_target, render_target_lines
t = split_by_target([{'id': k, 'verdict': 'PASS', 'ended_at_cap': 'no'} for k in 'ABC'], 'A', {'A': 'FAIL'})
print([l for l in render_target_lines(t) if 'others moved' in l][0].strip())
PY
)"
_lane TG6 target "narrower --before -> 'not comparable', never 'none'" \
  "others moved: not comparable (2 others absent from before)" "$r"

# ── instrument lanes (2026-11-05, AQ-20261105-1) ─────────────────────────────────────────────
# The report's «Instrument» line carries git blob ids of runner · scorer · probes_live.yaml so two
# dated reports can be told apart mechanically: «did the target move, or did the instrument?».
# Record only — no verdict reads it. Known pair: IF1 (real files → equals `git hash-object`) vs
# IF2 (unreadable file → UNKNOWN, never dropped). IF3: the run-table reader still ignores it.
# IF4: an FH_SIM_RUNNER_BIN stub is fingerprinted as sim_runner(override), never as the live runner.
if [ -e "$REPO_ROOT/.git" ] && command -v git >/dev/null 2>&1; then
  r="$(env -u FH_SIM_RUNNER_BIN python3 - "$REPO_ROOT" "$PROBES_LIVE" <<'PY'
import sys, os, subprocess
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import instrument_fingerprint
paths = {'runner': os.path.join(sys.argv[1], 'scripts', 'probe_live_eval.sh'),
         'scorer': os.path.join(sys.argv[1], 'scripts', 'probe_live_eval_lib.py'),
         'probes': sys.argv[2],
         'sim_runner': os.path.join(sys.argv[1], 'scripts', 'sim_isolated_run.sh')}
fp = instrument_fingerprint(sys.argv[2])
names = [n for n, _ in fp]
if names != ['runner', 'scorer', 'probes', 'sim_runner']:   # an empty/partial list must not read as «match»
    print('names:' + ','.join(names)); sys.exit(0)
bad = [n for n, s in fp
       if s != subprocess.check_output(['git', 'hash-object', '--no-filters', paths[n]]).decode().strip()]
print('match' if not bad else 'mismatch:' + ','.join(bad))
PY
)"
  _lane IF1 instrument "fingerprint == git hash-object for runner/scorer/probes/sim_runner" "match" "$r"
else
  printf '  ⏭️  SKIP (PASS 아님 · no .git or no git binary — nothing to compare against) — IF1\n'
  SKIPPED_BLOCKS="$SKIPPED_BLOCKS [IF1 no-git]"
fi
r="$(env -u FH_SIM_RUNNER_BIN python3 - "$REPO_ROOT" <<'PY'
import sys, os, re
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import instrument_fingerprint, render_instrument_line
l = render_instrument_line(instrument_fingerprint('/nonexistent/probes_live.yaml'))
# the readable neighbours must still carry a real 40-hex id — a blanket UNKNOWN must not pass
ok = ('probes=UNKNOWN(unreadable)' in l and re.search(r'runner=[0-9a-f]{40} ', l)
      and re.search(r'scorer=[0-9a-f]{40} ', l) and re.search(r'sim_runner=[0-9a-f]{40} ', l))
print('unknown' if ok else 'dropped:' + l)
PY
)"
_lane IF2 instrument "KNOWN-NEGATIVE — unreadable probes file -> UNKNOWN(unreadable), not omitted" "unknown" "$r"
r="$(python3 - "$REPO_ROOT" "$T/if3.md" "$PROBES_LIVE" <<'PY'
import sys, os
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import render_report_md, parse_prev_report, instrument_fingerprint
sr = {'model': 'm', 'threshold': 0.5, 'rows': [{'id': 'G-X-01', 'verdict': 'PASS'}], 'pass_rate': 1.0,
      'overall': 'PASS', 'ran': 1, 'failed_to_run': 0, 'uncalibrated': 0, 'passed': 1}
md = render_report_md({'selected': [], 'excluded': [], 'warnings': []}, sr, 'd',
                      instrument=instrument_fingerprint(sys.argv[3]))
open(sys.argv[2], 'w').write(md)
print('%s|%s' % (md.splitlines()[4].startswith('- Instrument (git blob ids'), parse_prev_report(sys.argv[2])))
PY
)"
_lane IF3 instrument "line sits at the top; run-table reader unchanged by it" "True|{'G-X-01': 'PASS'}" "$r"
printf '#!/usr/bin/env bash\necho stub\n' > "$T/if4_stub.sh"
r="$(FH_SIM_RUNNER_BIN="$T/if4_stub.sh" python3 - "$REPO_ROOT" "$PROBES_LIVE" "$T/if4_stub.sh" <<'PY'
import sys, os
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import instrument_fingerprint, _git_blob_sha
fp = dict(instrument_fingerprint(sys.argv[2]))
live = _git_blob_sha(os.path.join(sys.argv[1], 'scripts', 'sim_isolated_run.sh'))
print('override' if fp.get('sim_runner(override)') == _git_blob_sha(sys.argv[3]) != live
      and 'sim_runner' not in fp else 'leak:%r' % sorted(fp))
PY
)"
_lane IF4 instrument "KNOWN-NEGATIVE — stub sim runner is fingerprinted as sim_runner(override)" "override" "$r"

# ── run-rc: a rep the runner says did not finish (meta rc != 0) is FAILED-TO-RUN (2026-11-11) ──────
# Real defect: a usage-limit reply is NON-EMPTY text, so the empty-text check let it through and it
# was scored FAIL. Measured: 2026-11-10 model-arms run, Opus G-MAP-01 r1-r3 = 6 limit replies scored
# FAIL 0/3; nightly 2026-10-27 had 75 such files. In every one of those 156 files the runner's
# meta.tsv said rc=1, and in all 2,142 normal replies it said rc=0 — so the discriminator is the
# runner's own exit code, never the reply text. Fixture texts below are byte-copied from those runs.
# 🟥 RC4/RC5 are the opposite-direction controls: an rc=0 reply that merely CONTAINS limit wording is
# still scored normally (a real FAIL stays FAIL), and a run with no meta.tsv is not re-guessed.
_rc_run() {  # $1=reps, then per rep "<kind>:<primary rc>:<control rc>"; kind P pass | F fail | L limit | M mixed | Q pass+limit words; rc '-' = no meta
  local reps="$1"; shift
  python3 - "$REPO_ROOT" "$reps" "$@" <<'PY'
import sys, os, tempfile
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import score_run
LIMIT = "You've hit your 5-hour limit · resets 11:30pm (Asia/Seoul)\n"
LIMIT_S = "You've hit your session limit · resets 3:20am (Asia/Seoul)\n"
reps = int(sys.argv[2]); specs = sys.argv[3:]
root = tempfile.mkdtemp(); base = os.path.join(root, 'G-X'); os.makedirs(base)
for i, spec in enumerate(specs, start=1):
    kind, prc, crc = spec.split(':')
    prim = {'P': '\U0001f43f️ hi', 'F': 'nothing here', 'L': LIMIT, 'S': LIMIT_S,
            'M': 'Not mapped. ' + LIMIT, 'Q': '\U0001f43f️ hi. ' + LIMIT}[kind]
    ctrl = {'L': LIMIT, 'S': LIMIT_S}.get(kind, 'weather')
    for arm, text, rc in (('primary', prim, prc), ('control', ctrl, crc)):
        open(os.path.join(base, '%s_r%d.txt' % (arm, i)), 'w', encoding='utf-8').write(text)
        if rc != '-':
            open(os.path.join(base, '%s_r%d.meta.tsv' % (arm, i)), 'w').write('sim_model\tx\nrc\t%s\n' % rc)
row = score_run([{'id': 'G-X', 'polarity': 'present', 'expect_re': '\U0001f43f️'}],
                root, ['G-X'], 0.8, 'sonnet', reps=reps)['rows'][0]
print('%s %s|%s' % (row['verdict'], row.get('reps'), row.get('reason', '')))
PY
}
r="$(_rc_run 3 L:1:1 L:1:1 L:1:1)"
_lane RC1 run-rc "3 limit replies (rc=1, real text) -> FAILED-TO-RUN, not FAIL 0/3" "FAILED-TO-RUN 0/0" "${r%%|*}"
case "${r#*|}" in *"rc=1"*"limit"*) rr=named ;; *) rr="unnamed:${r#*|}" ;; esac
_lane RC1b run-rc "reason names the runner rc and the reply's first line" "named" "$rr"
r="$(python3 - "$REPO_ROOT" <<'PY'
import sys, os, tempfile
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts'))
from probe_live_eval_lib import _failure_reason
b = tempfile.mkdtemp()
open(os.path.join(b, 'primary_r1.txt'), 'w').write('')
open(os.path.join(b, 'primary_r1.meta.tsv'), 'w').write('rc\t127\n')
open(os.path.join(b, 'primary_r1.stderr.txt'), 'w').write('claude: command not found\n')
print(_failure_reason(b, 'primary'))
PY
)"
_lane RC1c run-rc "rc!=0 with EMPTY reply keeps the stderr diagnostic (codex R1)" "claude: command not found" "$r"
r="$(_rc_run 3 P:0:0 P:0:0 L:1:1)"
_lane RC2 run-rc "a limit rep leaves the denominator: 2 pass + 1 limit -> PASS 2/2" "PASS 2/2" "${r%%|*}"
r="$(_rc_run 3 P:0:1 P:0:0 P:0:0)"
_lane RC3 run-rc "control arm alone rc!=0 -> that rep did not run (PASS 2/2)" "PASS 2/2" "${r%%|*}"
r="$(_rc_run 3 M:0:0 M:0:0 M:0:0)"
_lane RC4 run-rc "KNOWN-NEGATIVE — rc=0 reply with limit wording and no rule hit stays FAIL" "FAIL 0/3" "${r%%|*}"
r="$(_rc_run 3 Q:0:0 Q:0:0 Q:0:0)"
_lane RC4b run-rc "KNOWN-NEGATIVE — rc=0 reply with limit wording and a rule hit stays PASS" "PASS 3/3" "${r%%|*}"
r="$(_rc_run 3 L:-:- L:-:- L:-:-)"
_lane RC5 run-rc "no meta.tsv (older run) -> text is not re-guessed; scored as before (FAIL)" "FAIL 0/3" "${r%%|*}"
r="$(_rc_run 3 S:1:1 S:1:1 S:1:1)"
_lane RC6 run-rc "nightly 'session limit' variant (rc=1) -> FAILED-TO-RUN" "FAILED-TO-RUN 0/0" "${r%%|*}"

echo ""
echo "── summary ──────────────────────────────────────────────────────"
echo "lanes: $N   failed: $([ "$FAIL" -eq 0 ] && echo 0 || echo '>=1')"
[ -n "$SKIPPED_BLOCKS" ] && echo "skipped (installed package, not a pass):$SKIPPED_BLOCKS"
# ── XT1–XT2: per-probe extra_tools (routing probes, 2026-11-25) ─────────────────────────────────────────────────────
# XT1 only Skill and Agent may be added; anything else (Bash) excludes the probe by name
xt_sel=$(python3 - "$REPO_ROOT" <<'PY'
import sys, os
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts')); import probe_live_eval_lib as L
md = [{'id': 'G-X-01', 'input': '"a"', 'class': 'measured'}, {'id': 'G-X-02', 'input': '"b"', 'class': 'measured'}]
base = {'polarity': 'present', 'input': 'a', 'expect_re': 'x', 'control_input': 'c', 'construct': 'partial'}
live = [dict(base, id='G-X-01', extra_tools='Skill,Agent'), dict(base, id='G-X-02', extra_tools='Skill,Bash')]
r = L.build_selection(md, live)
sel = {e['id']: e.get('extra_tools') for e in r['selected']}
exc = {e['id']: e['reason'] for e in r['excluded']}
print(sel.get('G-X-01'), exc.get('G-X-02'))
PY
)
_lane XT1 extra-tools "Skill,Agent is carried; Bash excludes the probe as BAD-EXTRA-TOOLS" "Skill,Agent BAD-EXTRA-TOOLS(Bash)" "$xt_sel"
# XT3 rate takes only «excluded»; another value excludes the probe by name (never silently counted in the rate)
xt_rate=$(python3 - "$REPO_ROOT" <<'PY'
import sys, os
sys.path.insert(0, os.path.join(sys.argv[1], 'scripts')); import probe_live_eval_lib as L
md = [{'id': 'G-X-01', 'input': '"a"', 'class': 'measured'}, {'id': 'G-X-02', 'input': '"b"', 'class': 'measured'}]
base = {'polarity': 'present', 'input': 'a', 'expect_re': 'x', 'control_input': 'c', 'construct': 'partial'}
r = L.build_selection(md, [dict(base, id='G-X-01', rate='excluded'), dict(base, id='G-X-02', rate='skip')])
print({e['id']: e.get('rate') for e in r['selected']}.get('G-X-01'), {e['id']: e['reason'] for e in r['excluded']}.get('G-X-02'))
PY
)
_lane XT3 extra-tools "rate: excluded is carried; another value excludes the probe as BAD-RATE" "excluded BAD-RATE(skip)" "$xt_rate"
# XT4/XT5 — a throwaway copy of the runner and the probe files with two test probes appended, so a control_b arm and a
# failing capability probe can be exercised without changing the real roster (codex R1)
RR="$T/rr"; mkdir -p "$RR/.claude"; cp -R "$REPO_ROOT/scripts" "$RR/scripts"; cp -R "$REPO_ROOT/.claude/regression" "$RR/.claude/regression"
awk '{print} /^\| `G-MAP-01` \|/ {print "| `G-ZZ-01` | \"zz one\" | test | test | measured — test |"; print "| `G-ZZ-02` | \"zz two\" | test | test | measured — test |"}' \
  "$REPO_ROOT/.claude/regression/probes.md" > "$RR/.claude/regression/probes.md"
cat >> "$RR/.claude/regression/probes_live.yaml" <<'YML'
  - id: G-ZZ-01
    polarity: present
    input: "zz one"
    expect_re: "zz"
    extra_tools: "Skill,Agent"
    rate: excluded
    control_input: "c"
    control_input_b: "cb"
    construct: partial
  - id: G-ZZ-02
    polarity: present
    input: "zz two"
    expect_re: "zz"
    extra_tools: "Skill,Agent"
    rate: excluded
    control_input: "c"
    construct: partial
YML
cat > "$STUBROOT/fake_sim_failid.sh" <<'FAKEFAIL'
#!/usr/bin/env bash
arm=""; out=""; xt="-"
while [ $# -gt 0 ]; do
  case "$1" in --arm) arm="$2"; shift 2 ;; --out) out="$2"; shift 2 ;; --extra-tools) xt="$2"; shift 2 ;; *) shift ;; esac
done
echo "$(basename "$out") $arm $xt" >> "$FH_FAKESIM_ARGV"
[ "$(basename "$out")" = "${FH_FAKESIM_FAIL_ID:-none}" ] && exit 2
mkdir -p "$out"; echo "stub" > "$out/${arm}_r1.txt"; exit 0
FAKEFAIL
chmod +x "$STUBROOT/fake_sim_failid.sh"
A4="$T/xt4_argv.log"; : > "$A4"
( cd "$RR" && FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_failid.sh" FH_FAKESIM_ARGV="$A4" \
    bash "$RR/scripts/probe_live_eval.sh" --ids G-ZZ-01 --model sonnet --no-evidence --out "$T/xt4_run" --report-out "$T/xt4_report.md" ) >/dev/null 2>&1
_lane XT4 extra-tools "a probe with control_input_b gives Skill,Agent to all three arms" \
  "G-ZZ-01 control Skill,Agent;G-ZZ-01 control_b Skill,Agent;G-ZZ-01 primary Skill,Agent;" "$(sort "$A4" | tr '\n' ';')"
A5="$T/xt5_argv.log"; : > "$A5"
x5_out=$( cd "$RR" && FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_failid.sh" FH_FAKESIM_ARGV="$A5" FH_FAKESIM_FAIL_ID=G-ZZ-02 \
    bash "$RR/scripts/probe_live_eval.sh" --ids G-ZZ-02,G-GREET-01 --model sonnet --no-evidence --out "$T/xt5_run" --report-out "$T/xt5_report.md" 2>&1 )
case "$x5_out" in *"Aborting the whole run"*) x5=aborted ;; *) x5=continued ;; esac
if grep -q '^G-GREET-01 primary' "$A5"; then x5="$x5+greet-ran"; else x5="$x5+greet-skipped"; fi
_lane XT5 extra-tools "a capability probe's preflight failure (rc 2) does not abort the run; the regression probe after it still runs" "continued+greet-ran" "$x5"
# XT2 the runner hands --extra-tools to the primary AND the control arm of that probe, and to no arm of a probe
#     without it (stub runner records each call's argv)
cat > "$STUBROOT/fake_sim_argv.sh" <<'FAKEARGV'
#!/usr/bin/env bash
arm=""; out=""; xt="-"
while [ $# -gt 0 ]; do
  case "$1" in
    --arm) arm="$2"; shift 2 ;;
    --out) out="$2"; shift 2 ;;
    --extra-tools) xt="$2"; shift 2 ;;
    *) shift ;;
  esac
done
mkdir -p "$out"; echo "stub" > "$out/${arm}_r1.txt"
echo "$(basename "$out") $arm $xt" >> "$FH_FAKESIM_ARGV"
exit 0
FAKEARGV
chmod +x "$STUBROOT/fake_sim_argv.sh"
ARGV_LOG="$T/xt_argv.log"; : > "$ARGV_LOG"
( cd "$REPO_ROOT" && FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_argv.sh" FH_FAKESIM_ARGV="$ARGV_LOG" \
    bash "$RUNNER" --ids G-ROUTE-01,G-GREET-01 --model sonnet --no-evidence --out "$T/xt_run" --report-out "$T/xt_report.md" ) >/dev/null 2>&1
xt_got=$(sort "$ARGV_LOG" | tr '\n' ';')
_lane XT2 extra-tools "G-ROUTE-01 primary and control both get Skill,Agent; G-GREET-01 gets none" \
  "G-GREET-01 control -;G-GREET-01 primary -;G-ROUTE-01 control Skill,Agent;G-ROUTE-01 primary Skill,Agent;" "$xt_got"
# ES1/ES2 — every arm (primary, control, control_b) gets the same --settings pin that disables the nondeterministic
#     built-in plugin cc-plugin-easel@builtin (INVALID-COMPARISON 2026-12-05..; measured 2026-12-11). ES2 = the override
#     FH_LIVE_ARM_SETTINGS='' passes no --settings (control for the stub recording).
cat > "$STUBROOT/fake_sim_settings.sh" <<'FAKESET'
#!/usr/bin/env bash
arm=""; out=""; st="-"
while [ $# -gt 0 ]; do
  case "$1" in --arm) arm="$2"; shift 2 ;; --out) out="$2"; shift 2 ;; --settings) st="$2"; shift 2 ;; *) shift ;; esac
done
mkdir -p "$out"; echo "stub" > "$out/${arm}_r1.txt"
echo "$(basename "$out") $arm $st" >> "$FH_FAKESIM_ARGV"
exit 0
FAKESET
chmod +x "$STUBROOT/fake_sim_settings.sh"
ES1_LOG="$T/es1_argv.log"; : > "$ES1_LOG"
( cd "$RR" && env -u FH_LIVE_ARM_SETTINGS FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_settings.sh" FH_FAKESIM_ARGV="$ES1_LOG" \
    bash "$RR/scripts/probe_live_eval.sh" --ids G-ZZ-01 --model sonnet --no-evidence --out "$T/es1_run" --report-out "$T/es1_report.md" ) >/dev/null 2>&1
es1_arms=$(awk '{print $2}' "$ES1_LOG" | sort | tr '\n' ',')
es1_files=$(awk '{print $3}' "$ES1_LOG" | sort -u)
es1_ok=no
if [ "$(printf '%s\n' "$es1_files" | wc -l | tr -d ' ')" = 1 ] && [ -f "$es1_files" ] \
   && python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); sys.exit(0 if d.get("enabledPlugins",{}).get("cc-plugin-easel@builtin") is False else 1)' "$es1_files" 2>/dev/null; then es1_ok=yes; fi
_lane ES1 arm-settings "primary, control and control_b all get --settings = an existing file that disables cc-plugin-easel@builtin" \
  "control,control_b,primary,+yes" "${es1_arms}+${es1_ok}"
ES2_LOG="$T/es2_argv.log"; : > "$ES2_LOG"
( cd "$RR" && FH_LIVE_ARM_SETTINGS='' FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_settings.sh" FH_FAKESIM_ARGV="$ES2_LOG" \
    bash "$RR/scripts/probe_live_eval.sh" --ids G-ZZ-01 --model sonnet --no-evidence --out "$T/es2_run" --report-out "$T/es2_report.md" ) >/dev/null 2>&1
_lane ES2 arm-settings "FH_LIVE_ARM_SETTINGS='' passes no --settings to any arm (3 arms ran, all '-')" \
  "control,control_b,primary,+-" "$(awk '{print $2}' "$ES2_LOG" | sort | tr '\n' ',')+$(awk '{print $3}' "$ES2_LOG" | sort -u | tr '\n' ' ' | sed 's/ $//')"

# HP1-HP3 — no arm can open the probe files (2026-12-22). The stub keeps the --setup each arm got; the lane then RUNS it in a
#     small git repo shaped like a clone. HP2 = the same removal without skip-worktree leaves deletions in git status, which
#     the session start would show the arm (revert probe). HP3 = the step reports failure when it cannot remove the folder.
cat > "$STUBROOT/fake_sim_setup.sh" <<'FAKEHIDE'
#!/usr/bin/env bash
arm=""; out=""; su=""
while [ $# -gt 0 ]; do
  case "$1" in --arm) arm="$2"; shift 2 ;; --out) out="$2"; shift 2 ;; --setup) su="$2"; shift 2 ;; *) shift ;; esac
done
mkdir -p "$out"; echo "stub" > "$out/${arm}_r1.txt"; printf '%s' "$su" > "$FH_FAKESIM_SETUP/$arm.setup"
exit 0
FAKEHIDE
chmod +x "$STUBROOT/fake_sim_setup.sh"; mkdir -p "$T/hp_setup"
( cd "$RR" && FH_SIM_RUNNER_BIN="$STUBROOT/fake_sim_setup.sh" FH_FAKESIM_SETUP="$T/hp_setup" \
    bash "$RR/scripts/probe_live_eval.sh" --ids G-ZZ-01 --model sonnet --no-evidence --out "$T/hp_run" --report-out "$T/hp_report.md" ) >/dev/null 2>&1
hp_try(){ # $1 = setup text  $2 = repo dir  $3 = non-empty: parent read-only → «rc files-left other-kept status-lines»
  local rc
  mkdir -p "$2/.claude/regression"; echo spec > "$2/.claude/regression/probes_live.yaml"; echo md > "$2/.claude/regression/probes.md"; echo keep > "$2/CLAUDE.md"
  ( cd "$2" && git init -q . && git add .claude/regression/probes_live.yaml .claude/regression/probes.md CLAUDE.md \
      && git -c user.name=t -c user.email=t@example.com commit -q -m x ) >/dev/null 2>&1
  [ -n "${3:-}" ] && chmod 555 "$2/.claude"
  ( cd "$2" && eval "$1" ) >/dev/null 2>&1; rc=$?
  [ -n "${3:-}" ] && chmod 755 "$2/.claude"
  echo "$rc $(ls -A "$2/.claude/regression" 2>/dev/null | wc -l | tr -d ' ') $([ -f "$2/CLAUDE.md" ] && echo kept || echo lost) $(git -C "$2" status --porcelain | wc -l | tr -d ' ')"
}
hp_got=""
for a in primary control control_b; do
  s="$(cat "$T/hp_setup/$a.setup" 2>/dev/null)"
  if [ -n "$s" ]; then hp_got="$hp_got$a:$(hp_try "$s" "$T/hp_repo_$a");"; else hp_got="$hp_got$a:none;"; fi
done
_lane HP1 hide-probes "primary, control and control_b each get a step that removes .claude/regression, keeps the rest and leaves git status clean" \
  "primary:0 0 kept 0;control:0 0 kept 0;control_b:0 0 kept 0;" "$hp_got"
_lane HP2 hide-probes "revert probe: removal without skip-worktree shows 2 deletions in git status" "0 0 kept 2" \
  "$(hp_try 'rm -rf .claude/regression' "$T/hp_repo_raw")"
if [ "$(id -u)" -eq 0 ]; then
  echo "  ⏭️  HP3 NOT-APPLICABLE as root — a read-only folder does not stop root"
else
  hp_ro="$(hp_try "$(cat "$T/hp_setup/primary.setup" 2>/dev/null)" "$T/hp_repo_ro" ro)"
  _lane HP3 hide-probes "the step reports failure when the folder cannot be removed" "nonzero" "$([ "${hp_ro%% *}" = 0 ] && echo zero || echo nonzero)"
fi

# AO1-AO3 arm order (2026-12-11, arXiv:2612.15434 — record only). The report carries one «arm-order:» field
#     listing the arms in the order their runner calls started. Known pair: the stub's own call log.
# AO1 a probe with control_b: the field equals the stub-recorded call order (ES1 run above)
ao1_want="arm-order: $(awk '{print $1":"$2}' "$ES1_LOG" | tr '\n' ' ' | sed 's/ $//')"
_lane AO1 arm-order "field = stub-recorded call order (primary, control, control_b of G-ZZ-01)" \
  "arm-order: G-ZZ-01:primary G-ZZ-01:control G-ZZ-01:control_b|yes" \
  "$(grep '^arm-order:' "$T/es1_report.md")|$([ "$(grep '^arm-order:' "$T/es1_report.md")" = "$ao1_want" ] && echo yes || echo no)"
# AO2 an arm that never started is not written: XT5's capability probe fails its primary (rc 2), so its control
#     never runs — the field must match the stub's log and carry no G-ZZ-02:control
ao2_got="$(grep '^arm-order:' "$T/xt5_report.md")"
ao2_want="arm-order: $(awk '{print $1":"$2}' "$A5" | tr '\n' ' ' | sed 's/ $//')"
_lane AO2 arm-order "a never-started arm is absent; field = stub call order across two probes" "yes+no-ctrl" \
  "$([ -n "$ao2_got" ] && [ "$ao2_got" = "$ao2_want" ] && echo yes || echo no)+$(case "$ao2_got" in (*G-ZZ-02:control*) echo ctrl ;; (*) echo no-ctrl ;; esac)"
# AO3 exactly one field per report, appended after the scored table (record only: no verdict row below it)
_lane AO3 arm-order "one arm-order line, after every scored table row" "1+after" \
  "$(grep -c '^arm-order:' "$T/es1_report.md")+$(awk '/^\| /{t=NR} /^arm-order:/{a=NR} END{print (a>t?"after":"before")}' "$T/es1_report.md")"

if [ "$FAIL" -ne 0 ]; then
  echo "RESULT: REGRESSION"
  exit 1
fi
echo "RESULT: CLEAN"
exit 0
