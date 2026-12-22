#!/usr/bin/env bash
# probe_live_eval.sh — the LIVE twin of /prompt-regression's static probe check.
#
# WHY THIS EXISTS. `plugins/fh-meta/skills/prompt-regression/SKILL.md` says this about itself,
# verbatim, in its own §Step 4: "What it therefore cannot catch — a rule that is still present but
# has stopped FIRING (salience loss, ordering, competition from another rule) — a trigger phrase
# present in the file but shadowed by a higher-priority route — any behavior change that leaves the
# source text identical." That gap is exactly what an eval-style harness closes (CLAUDE.md
# §Autonomous Initiative Layer cites the shape: settings-changed PR + a scored run against real
# tasks, not a source grep). This script IS that harness for FH's own golden probe set
# (.claude/regression/probes.md): it sends each selected probe's literal utterance to a floor-tier
# `claude -p` inside an ISOLATED, disposable clone (via scripts/sim_isolated_run.sh — never the live
# repo, per that script's own header) and greps the ACTUAL RESPONSE, not the source.
#
# WHAT IT IS NOT. It does not replace /prompt-regression (source-correctness stays cheap and
# instant) and it does not replace a blind sim-conductor persona run (which reads a whole artifact
# for open-ended judgment). This is narrow, mechanical, known-answer, and cheap enough to run
# nightly — the same trade CLAUDE.md's Measured-Loop memory entry describes for any recurring
# measurement: sealed pre-registration (probes_live.yaml is authored BEFORE a run, not fit to one),
# one variable per probe (ARM=primary utterance, CTRL=known-negative), a scorer that runs before
# results are read, and the falsification condition (a probe whose control does not discriminate
# is not scored PASS/FAIL — see §Scoring) executed exactly as it is written.
#
# SELECTION. Not every probes.md row is live-runnable — see .claude/regression/probes_live.yaml's
# header for the 4-step mechanical rule (class filter, utterance-shape filter, INERT-ANCHOR filter,
# hand-curated CLI-event filter) and scripts/probe_live_eval_lib.py for the implementation. Run
# `--dry-run` to see the full 32-row breakdown: which probes are selected, which are excluded and
# why, and which pass the mechanical rule but have no authored expect/control yet
# (NOT-YET-AUTHORED — an honest gap, not a silent drop). As of 2026-09-14 that bucket is EMPTY:
# G-LINT-01, its long-standing occupant, moved to ARM_CAPABILITY_EXCLUDE because the real blocker
# is that its route needs the Skill layer the arm does not have — an unauthored spec was never the
# reason. See probe_live_eval_lib.py for the three named exclude sets and what each one does and
# does not claim.
#
# COST. Each selected probe costs TWO live `claude -p` calls (primary + control) — THREE if it
# declares `control_input_b`, a second known-negative (only G-TRIG-07 does, as of 2026-09-14).
# At the current 13-probe selection that is 27 arm-calls per rep; the nightly plist passes
# `--reps 3`, so a full night is 81 live calls. Do not run the
# full selected set casually — use --subset N or --ids P1,P2 for a spot-check, and read
# sim_isolated_run.sh's own header before running unattended (isolation guarantees, what "observe"
# mode does and does not prevent, the three-valued rc/bytes verdict for a timeout vs an empty
# answer).
#
# 🟥 «미실행 ≠ 0» — a probe whose primary or control call produced 0 bytes (timeout, rate limit,
# crash) is scored FAILED-TO-RUN, excluded from the pass-rate denominator, and its count is
# reported separately. A FAILED-TO-RUN probe is not evidence the behavior is absent — it is
# evidence nothing was measured (CLAUDE.md §Instrument-Calibration: "not found ≠ 0").
#
# SCORING (see scripts/probe_live_eval_lib.py:score_probe for the exact rule). Each probe declares
# a `polarity` in probes_live.yaml:
#   present — expect_re must appear in PRIMARY and must NOT appear in CONTROL
#   absent  — expect_re must NOT appear in PRIMARY and MUST appear in CONTROL
# Either direction of "the control disagrees with what polarity predicts" scores that probe
# UNCALIBRATED, never PASS or FAIL — an instrument that cannot discriminate has not measured
# anything, per this repo's own instrument-calibration discipline. If ANY probe in a run is
# UNCALIBRATED, the WHOLE RUN's overall verdict is UNCALIBRATED (rc=2) — a pass rate computed
# alongside a proven-blind probe is not trustworthy just because the other rows look fine.
#
# EXIT CODES: 0 = PASS (pass_rate >= threshold, no UNCALIBRATED). 1 = FAIL (pass_rate < threshold).
# 2 = UNCALIBRATED, NO-PROBES-RAN, or a RUNNER PREFLIGHT FAILURE (sim_isolated_run.sh's own usage
# guards exit 2 before ever calling `claude` — e.g. no `claude` on PATH, or — measured 2026-09-05 —
# a launchd PATH with no `timeout(1)` on it). This script fails fast on the FIRST such rc=2 rather
# than burning the remaining clones against an environment already known broken: no verdict
# rendered either way — fix the instrument before trusting it. See sim_isolated_run.sh's own
# §timeout(1) RESOLUTION header for why that preflight can fail even when `claude` itself is fine.
#
# USAGE
#   bash scripts/probe_live_eval.sh --dry-run
#   bash scripts/probe_live_eval.sh --ids G-GREET-01,G-TRIG-02 --model sonnet
#   bash scripts/probe_live_eval.sh --subset 3
#   bash scripts/probe_live_eval.sh --subset 3 --report-out /tmp/spot.md   # spot-check: keep the nightly record untouched
#   bash scripts/probe_live_eval.sh --target G-TRIG-02 --before tracks/_meta/live_eval_2026-10-16.md
#                                  # after a repair aimed at one probe: target reported apart from the other probes, before/after
#   bash scripts/probe_live_eval.sh                      # full selected set — nightly cron shape
#
# PORTABILITY: bash 3.2 (macOS) + bash 5.x (Linux CI). No associative arrays, no `${var,,}`,
# heredocs only inside functions with quoted delimiters (see [[feedback_unquoted_heredoc_backtick_executes]]
# — this script has none; the one heredoc-shaped block lives in probe_live_eval_lib.py, a real
# file, not a bash heredoc).

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROBES_MD="$REPO_ROOT/.claude/regression/probes.md"
PROBES_LIVE="$REPO_ROOT/.claude/regression/probes_live.yaml"
LIB="$REPO_ROOT/scripts/probe_live_eval_lib.py"
# FH_SIM_RUNNER_BIN — same override name test_sim_isolated_run_lanes.sh already uses for the same
# purpose (point at an alternate runner build). Here it also lets test_probe_live_eval_lanes.sh
# swap in a stub runner (rc=2, no `claude` call, no network) to test the fail-fast behavior below
# without spawning a live session. No-op when unset — default behavior is unchanged.
SIM_RUNNER="${FH_SIM_RUNNER_BIN:-$REPO_ROOT/scripts/sim_isolated_run.sh}"

# Pin the plugin list every arm sees (2026-12-11). The built-in plugin cc-plugin-easel@builtin shows up in
# some arms' init plugin list and not others (nondeterministic since 2026-12-05), which made the nightly
# report INVALID-COMPARISON. Measured 2026-12-11: with this settings file the init line had easel 0/2,
# the control without it 2/2. FH_LIVE_ARM_SETTINGS overrides the path; set to the empty string = no --settings.
if [ "${FH_LIVE_ARM_SETTINGS+set}" = set ]; then ARM_SETTINGS="$FH_LIVE_ARM_SETTINGS"; else ARM_SETTINGS="$REPO_ROOT/scripts/live_eval_arm_settings.json"; fi

# Hide the probe files from every arm (2026-12-22). `.claude/regression` holds the prompts, patterns, expected results and
# pre-registrations, and an arm can open them. Done through the runner's --setup, not its ARM_BLIND_PATHS: a closed kit pins
# sim_isolated_run.sh by hash (scripts/fixtures/skillvalue_ab_2026-12-19/EXTERNAL_PINS). skip-worktree first, so the
# clone's git status does not list the removal to the arm. A failed step makes the runner void the rep (SETUP FAILED).
# Not hidden: other tracked files that name probes (this script, its lanes, the CHANGELOG).
ARM_HIDE='git ls-files -z -- .claude/regression | xargs -0 git update-index --skip-worktree -- && rm -rf .claude/regression && [ ! -e .claude/regression ] && [ -z "$(git status --porcelain -- .claude/regression)" ]'

# ── file-header constant — the "문턱" the design brief calls for. Change here, not per-invocation. ──
# 🟢 MEASURED BASIS (2026-09-29) — the value is unchanged; what changed is that it now has one.
#    Nightly pass_rate since the roster was fixed at 12 probes (09-19 … 09-29, 11 nights):
#    0.83 · 0.92 · 1.00 · 0.92 · 1.00 · 1.00 · 0.92 · 0.92 · 1.00 · 1.00 · 1.00  → min 10/12.
#    With 12 probes one probe = 0.083, so 0.8 sits exactly one step below the observed normal
#    minimum: 9/12 (0.75) fails, 10/12 passes. Raising it to 0.85 would have flagged 09-19 (10/12)
#    — 1 false alarm in 11 normal nights. The two known-bad nights before the roster change
#    (09-12 = 0.18, 09-13 = UNCALIBRATED) sit far below either value, so 0.8 loses none of them.
#    Per-stratum thresholds (STABLE/FLAKY/HARD) stay deferred until n≥30 per probe — the 2026-09-21
#    stratification found the gain collapses to 0.003 MAE once those two nights are excluded.
#    Source: tracks/_meta/live_eval_*.md (gitignored) · live_eval_stratify_RESULT_2026-09-21.md.
#    🟥 Re-derive when the roster size changes: the step width (1/N) is what this number rests on.
THRESHOLD="0.8"

# ── EVIDENCE PRESERVATION (2026-09-14) ────────────────────────────────────────────────────────
# 🟥 WHY. Until today every run's response bodies were written into a `mktemp -d` and destroyed
# with it, and the launchd log carries only the runner's console tail — no answer text. So when
# 09-12 came back at pass_rate 0.18 and 09-13 came back 0/3 on EVERY probe, there was no way to
# tell a model-availability blip from a rate limit from a clone failure from a real regression.
# Both nights are now PERMANENTLY UNATTRIBUTABLE. That is the cost this block exists to stop
# paying: a nightly instrument that throws away its own evidence can report a number but can
# never explain one.
#
# WHAT IS KEPT, AND WHAT IS NOT. Only the FLAT artifacts each arm dir holds — the response `.txt`,
# its `.stderr.txt`, the `.prompt.txt`, the `.meta.tsv` (corpus_head_date / model / cutoff) and the
# runner console log. 🟥 NOT the clones: sim_isolated_run.sh puts each rep's full
# `git clone --local --no-hardlinks` under `<out>/w_<arm>_r<n>/repo`, and this repo's tracked tree
# is ~260MB, so preserving `--out` wholesale would deposit tens of GB per night. `find -maxdepth 1
# -type f` is what draws that line: the clone trees live at depth 2+ and are never copied.
#
# WHERE. tracks/_meta/live_eval_runs/<date>/ — gitignored via `.gitignore:45 tracks/**` (verified
# with `git check-ignore -v`), same zone as the report the run already writes.
EVIDENCE_ROOT_DEFAULT="tracks/_meta/live_eval_runs"
# Retention: a nightly full set is ~66 small text files (a few hundred KB). 14 days is chosen to
# span the weekly cadence with a margin, so a Monday session can still read the previous week's
# incident. Override with FH_LIVE_EVAL_KEEP_DAYS; 0 disables pruning entirely (never auto-deletes).
KEEP_DAYS="${FH_LIVE_EVAL_KEEP_DAYS:-14}"

MODEL="sonnet"
# ── reps — 프로브당 반복 횟수. 기본 1(종전 행동 그대로), 무인 런은 plist 에서 3 을 준다. ──
# 🟥 왜 1 이 기본이면서 야간은 3 인가 (2026-09-06 실측): 유효 런 3 개를 재채점하니 12 프로브 중
#   5 개가 flaky 였고, **같은 코퍼스·15분 간격**의 두 런에서 4 개가 뒤집혔다. 관측 pass_rate 는
#   0.50 / 0.67 / 0.67 — 단일 rep 의 노이즈 폭이 문턱 0.80 까지의 거리보다 넓다. 즉 reps=1 짜리
#   pass_rate 로는 문턱을 정할 수 없다. 채점은 과반이고, 분산은 리포트의 `reps(pass/ran)` 칸에
#   그대로 남긴다(3/3 과 2/3 은 다른 사실이다).
#   ⚠️ 비용: reps=3 이면 프로브당 `claude -p` 호출이 2 → 6 이다(12 프로브 = 24 → 72).
REPS=1
# §TRACE (2026-11-14, FH-3): arms keep their event stream so the scorer can read tool calls and the
# init tool/MCP/plugin lists (behave: probes · INVALID-COMPARISON). FH_LIVE_TRACE=0 restores text-only runs.
if [ "${FH_LIVE_TRACE:-1}" = 0 ]; then FH_LIVE_TRACE_ARG=""; else FH_LIVE_TRACE_ARG="--trace"; fi
DRYRUN=0
SUBSET=""
IDS=""
OUTDIR=""
REPORT_OUT=""   # --report-out: where the markdown report lands (default: tracks/_meta/live_eval_<date>.md)
TARGET=""       # --target <probe-id>: report that probe apart from the rest (record only; default output unchanged)
BEFORE=""       # --before <prior live_eval .md>: the "before" side of the --target split
NO_EVIDENCE=0   # --no-evidence: skip the preserved-artifact copy (lanes / throwaway spot-checks)
while [ $# -gt 0 ]; do
  case "$1" in
    --subset)   SUBSET="${2:-}"; shift 2 ;;
    --ids)      IDS="${2:-}"; shift 2 ;;
    --model)    MODEL="${2:-sonnet}"; shift 2 ;;
    --reps)     REPS="${2:-1}"; shift 2 ;;
    --dry-run)  DRYRUN=1; shift ;;
    --out)      OUTDIR="${2:-}"; shift 2 ;;
    --report-out) REPORT_OUT="${2:-}"; shift 2 ;;   # lanes/spot-checks MUST pass this — never the live path
    --no-evidence) NO_EVIDENCE=1; shift ;;
    --target)   TARGET="${2:-}"; shift 2 ;;
    --before)   BEFORE="${2:-}"; shift 2 ;;
    *) echo "unknown flag: $1" >&2; exit 2 ;;
  esac
done

case "$REPS" in ''|*[!0-9]*) echo "FAIL: --reps must be a positive integer (got '$REPS')" >&2; exit 2 ;; esac
[ "$REPS" -ge 1 ] || { echo "FAIL: --reps must be >= 1 (got '$REPS')" >&2; exit 2; }

command -v python3 >/dev/null 2>&1 || { echo "FAIL: python3 required" >&2; exit 2; }
[ -f "$PROBES_MD" ]   || { echo "FAIL: $PROBES_MD not found" >&2; exit 2; }
[ -f "$PROBES_LIVE" ] || { echo "FAIL: $PROBES_LIVE not found" >&2; exit 2; }
[ -f "$LIB" ]         || { echo "FAIL: $LIB not found" >&2; exit 2; }

WORKDIR="$(mktemp -d "${TMPDIR:-/tmp}/fh-live-eval-XXXXXX")"
SPEC_DIR="$WORKDIR/spec"
SELECT_JSON="$WORKDIR/select.json"

SELECT_ARGS=(select --probes-md "$PROBES_MD" --probes-live "$PROBES_LIVE"
             --json-out "$SELECT_JSON" --spec-dir "$SPEC_DIR")
[ -n "$SUBSET" ] && SELECT_ARGS+=(--subset "$SUBSET")
[ -n "$IDS" ]     && SELECT_ARGS+=(--ids "$IDS")

python3 "$LIB" "${SELECT_ARGS[@]}"
select_rc=$?
# select_rc nonzero = a DEAD-POINTER (probes_live.yaml names an id absent from probes.md). That is
# an authoring bug in this repo's own asset, not a runtime condition — fail loudly rather than
# silently running a smaller set than intended.
if [ "$select_rc" -ne 0 ]; then
  echo "" >&2
  echo "❌ selection reported a dead pointer — fix .claude/regression/probes_live.yaml before running." >&2
  rm -rf "$WORKDIR"
  exit "$select_rc"
fi

if [ "$DRYRUN" -eq 1 ]; then
  rm -rf "$WORKDIR"
  exit 0
fi

[ -f "$SPEC_DIR/selected_ids.txt" ] || { echo "FAIL: selection produced no spec dir" >&2; rm -rf "$WORKDIR"; exit 2; }
SELECTED_COUNT=$(wc -l < "$SPEC_DIR/selected_ids.txt" | tr -d ' ')
if [ "$SELECTED_COUNT" -eq 0 ]; then
  echo "❌ 0 probes selected after filtering — nothing to run (check --ids / --subset against the" >&2
  echo "   SELECTED list printed above)." >&2
  rm -rf "$WORKDIR"
  exit 2
fi

# --target must name a probe that is actually in this run: a typo would otherwise burn the whole
# live run and only fail at report time.
if [ -n "$TARGET" ] && ! grep -qxF -- "$TARGET" "$SPEC_DIR/selected_ids.txt"; then
  echo "❌ --target '$TARGET' is not among the selected probes (see SELECTED above) — refusing before any live call." >&2
  rm -rf "$WORKDIR"
  exit 2
fi
[ -z "$BEFORE" ] || [ -n "$TARGET" ] || { echo "❌ --before only makes sense with --target" >&2; rm -rf "$WORKDIR"; exit 2; }

# `claude` presence is the REAL runner's preflight, so it is checked only on that path. Under
# FH_SIM_RUNNER_BIN the stub owns its own preflight — measured 2026-09-05 on CI (ubuntu, no
# `claude` installed): this line fired BEFORE the stub was ever called, so FF2/FF3/FF4/FF6 went
# red while FF1 passed by coincidence (both paths exit 2). Lane FF7 pins the seam; FF7b pins
# that the real path still refuses to run without `claude`.
if [ -z "${FH_SIM_RUNNER_BIN:-}" ]; then
  command -v claude >/dev/null 2>&1 || { echo "FAIL: claude CLI not on PATH — cannot run live" >&2; rm -rf "$WORKDIR"; exit 2; }
fi

RUN_DATE="$(date +%Y-%m-%d)"
OUTDIR="${OUTDIR:-$WORKDIR/run}"
mkdir -p "$OUTDIR"

# ── evidence dir + retention prune ────────────────────────────────────────────────────────────
EVIDENCE_DIR=""
if [ "$NO_EVIDENCE" -eq 0 ]; then
  # Overridable for the lanes ONLY — a lane that wrote into the live evidence path would be the
  # same class of defect as the 2026-09-05 incident where a lane overwrote that night's report
  # ([[feedback_sim_with_write_tools_is_a_fleet]]). Note the prune guard below deliberately
  # REFUSES to prune an overridden root, so this flag can never be used to point the delete at
  # something else.
  EVIDENCE_ROOT="${FH_LIVE_EVAL_EVIDENCE_ROOT:-$REPO_ROOT/$EVIDENCE_ROOT_DEFAULT}"
  mkdir -p "$EVIDENCE_ROOT"
  EVIDENCE_DIR="$EVIDENCE_ROOT/$RUN_DATE"
  # A second run on the same day gets its own dir rather than overwriting the first. The report
  # path already learned this lesson the hard way (2026-09-05 10:18, a lane overwrote the 02:30
  # record); evidence is the artifact you go back to *because* the record looked wrong, so losing
  # the earlier one is worse here, not better.
  [ -d "$EVIDENCE_DIR" ] && EVIDENCE_DIR="$EVIDENCE_ROOT/${RUN_DATE}_$(date +%H%M%S)"
  mkdir -p "$EVIDENCE_DIR"

  # Prune. Guarded three ways, because this is the one line in this script that deletes anything:
  #   (a) the root must be the literal path built above, under $REPO_ROOT/tracks/_meta
  #   (b) only DIRECTORIES exactly one level down whose name is date-shaped
  #   (c) only older than KEEP_DAYS; KEEP_DAYS=0 disables pruning outright
  # `-mtime +N` is portable across BSD (macOS) and GNU find; `-mindepth/-maxdepth 1` pins depth so
  # a nested path can never be reached.
  case "$EVIDENCE_ROOT" in
    "$REPO_ROOT/tracks/_meta/"*)
      if [ "$KEEP_DAYS" -gt 0 ] 2>/dev/null; then
        while IFS= read -r _old; do
          [ -n "$_old" ] || continue
          echo "  🧹 pruning evidence older than ${KEEP_DAYS}d: $_old"
          rm -rf "$_old"
        done < <(find "$EVIDENCE_ROOT" -mindepth 1 -maxdepth 1 -type d \
                      -name '20[0-9][0-9]-[0-9][0-9]-[0-9][0-9]*' -mtime "+$KEEP_DAYS" 2>/dev/null)
      fi
      ;;
    *) echo "  ⚠️  evidence root outside tracks/_meta — refusing to prune: $EVIDENCE_ROOT" >&2 ;;
  esac
fi

# Copy ONLY the flat per-arm artifacts out of a probe dir. The full clone trees live at
# <probe_out>/w_<arm>_r<n>/repo/** — `-maxdepth 1 -type f` is what keeps them out (see the header
# block: preserving them wholesale would be tens of GB a night).
preserve_probe_evidence() {   # $1 = probe_out dir, $2 = probe id
  [ -n "$EVIDENCE_DIR" ] || return 0
  mkdir -p "$EVIDENCE_DIR/$2" || return 0
  find "$1" -maxdepth 1 -type f -exec cp {} "$EVIDENCE_DIR/$2/" \; 2>/dev/null || true
}

# Arm order (2026-12-11, arXiv:2612.15434 — record only, never read by the scorer). Cost and latency can
# move with nothing but the order in which arms run (warm caches, rate limits), so each run records the
# order its runner calls were ISSUED: one «<probe>:<arm>» entry appended just before that call. An arm whose
# call was never issued (a skipped control after a capability probe's rc 2) is never written. Inside one entry
# the runner runs r1..rN in sequence. Nothing is reordered here; see §Arm order below. A failed append marks
# the field UNRECORDED rather than leaving a shorter list that reads as complete. Not covered: a fail-fast
# abort (exit 2) writes no report at all, so its partial order stays only in $OUTDIR/_arm_order.txt.
ARM_ORDER_FILE="$OUTDIR/_arm_order.txt"
ARM_ORDER_BROKEN=""
: > "$ARM_ORDER_FILE" 2>/dev/null || ARM_ORDER_FILE=""
arm_started() {
  [ -n "$ARM_ORDER_FILE" ] || return 0
  printf '%s:%s\n' "$1" "$2" >> "$ARM_ORDER_FILE" 2>/dev/null || ARM_ORDER_BROKEN="append failed at $1:$2"
  return 0
}

echo ""
echo "── live run: $SELECTED_COUNT probe(s), model=$MODEL, out=$OUTDIR ──────────────────────"

while IFS= read -r id; do
  [ -z "$id" ] && continue
  input_text="$(cat "$SPEC_DIR/$id.input.txt")"
  control_text="$(cat "$SPEC_DIR/$id.control.txt")"
  # extra tools (probes_live.yaml `extra_tools:`, Skill/Agent only) go to EVERY arm of this probe, so primary and
  # control are offered the same tools; absent file = the observe set only
  XT=(); [ -f "$SPEC_DIR/$id.extra_tools.txt" ] && XT=(--extra-tools "$(cat "$SPEC_DIR/$id.extra_tools.txt")")
  [ -n "$ARM_SETTINGS" ] && XT+=(--settings "$ARM_SETTINGS")   # same plugin pin for primary, control, control_b
  XT+=(--setup "$ARM_HIDE")
  probe_out="$OUTDIR/$id"
  mkdir -p "$probe_out"

  echo ""
  echo "▶ $id — primary"
  arm_started "$id" primary
  bash "$SIM_RUNNER" --arm primary --reps "$REPS" --prompt "$input_text" \
       --mode observe --model "$MODEL" ${XT[@]+"${XT[@]}"} --out "$probe_out" ${FH_LIVE_TRACE_ARG:+"$FH_LIVE_TRACE_ARG"} \
       > "$probe_out/_runner_primary.log" 2>&1
  runner_rc=$?
  tail -n 6 "$probe_out/_runner_primary.log"
  # 🟥 fail-fast (2026-09-05) — rc=2 from the runner means its OWN usage/preflight guard tripped
  # before `claude` was ever invoked (missing --arm/--prompt, bogus --mode, no `claude` on PATH,
  # or — the incident this exists for — a launchd PATH with no `timeout(1)` resolvable). That
  # condition is identical for every remaining probe in this run, so continuing would just burn
  # the rest of the clones (up to 2*(N-1) more `claude -p` calls) to the same FAILED-TO-RUN wall.
  # Abort loudly instead of quietly producing a 12/12 FAILED-TO-RUN report with no clue why.
  if [ "$runner_rc" -eq 2 ] && [ -f "$SPEC_DIR/$id.rate.txt" ]; then
    # a capability probe (rate: excluded) — its preflight failure is its own row (FAILED-TO-RUN in the capability
    # section), never a reason to abort the regression run (codex R1)
    echo "⚠️  $id (capability probe) primary runner exited 2 — recorded, run continues" >&2
    continue
  fi
  if [ "$runner_rc" -eq 2 ]; then
    echo "" >&2
    echo "❌ $id primary runner call exited 2 (preflight failure, before \`claude\` ran)." >&2
    echo "   Aborting the whole run rather than burning the remaining clones." >&2
    echo "   Runner log:   $probe_out/_runner_primary.log" >&2
    echo "   Partial run artifacts kept at: $OUTDIR" >&2
    exit 2
  fi

  echo "▶ $id — control"
  arm_started "$id" control
  bash "$SIM_RUNNER" --arm control --reps "$REPS" --prompt "$control_text" \
       --mode observe --model "$MODEL" ${XT[@]+"${XT[@]}"} --out "$probe_out" ${FH_LIVE_TRACE_ARG:+"$FH_LIVE_TRACE_ARG"} \
       > "$probe_out/_runner_control.log" 2>&1
  runner_rc=$?
  tail -n 6 "$probe_out/_runner_control.log"
  if [ "$runner_rc" -eq 2 ] && [ -f "$SPEC_DIR/$id.rate.txt" ]; then
    echo "⚠️  $id (capability probe) control runner exited 2 — recorded, run continues" >&2
    continue
  fi
  if [ "$runner_rc" -eq 2 ]; then
    echo "" >&2
    echo "❌ $id control runner call exited 2 (preflight failure, before \`claude\` ran)." >&2
    echo "   Aborting the whole run rather than burning the remaining clones." >&2
    echo "   Runner log:   $probe_out/_runner_control.log" >&2
    echo "   Partial run artifacts kept at: $OUTDIR" >&2
    exit 2
  fi

  # OPTIONAL second known-negative — a THIRD live call per rep, spent only where one control has
  # been measured to under-discriminate. Keyed off the spec file's existence, which the selector
  # writes only when `control_input_b` is declared (so "file absent" can only mean "not declared",
  # never "declared but empty").
  if [ -f "$SPEC_DIR/$id.control_b.txt" ]; then
    control_b_text="$(cat "$SPEC_DIR/$id.control_b.txt")"
    echo "▶ $id — control_b"
    arm_started "$id" control_b
    bash "$SIM_RUNNER" --arm control_b --reps "$REPS" --prompt "$control_b_text" \
         --mode observe --model "$MODEL" ${XT[@]+"${XT[@]}"} --out "$probe_out" ${FH_LIVE_TRACE_ARG:+"$FH_LIVE_TRACE_ARG"} \
         > "$probe_out/_runner_control_b.log" 2>&1
    runner_rc=$?
    tail -n 6 "$probe_out/_runner_control_b.log"
    if [ "$runner_rc" -eq 2 ] && [ -f "$SPEC_DIR/$id.rate.txt" ]; then
      echo "⚠️  $id (capability probe) control_b runner exited 2 — recorded, run continues" >&2
    elif [ "$runner_rc" -eq 2 ]; then
      echo "" >&2
      echo "❌ $id control_b runner call exited 2 (preflight failure, before \`claude\` ran)." >&2
      echo "   Aborting the whole run rather than burning the remaining clones." >&2
      echo "   Runner log:   $probe_out/_runner_control_b.log" >&2
      echo "   Partial run artifacts kept at: $OUTDIR" >&2
      exit 2
    fi
  fi

  preserve_probe_evidence "$probe_out" "$id"
done < "$SPEC_DIR/selected_ids.txt"

echo ""
# 🟥 The live report path is the nightly RECORD. A lane or spot-check that reaches this line with the
# default overwrote a real night's distribution once (2026-09-05 10:18: test_probe_live_eval_lanes.sh FF4
# ran the real script with a stub runner and replaced the 02:30 report). Lanes pass --report-out.
REPORT_PATH="${REPORT_OUT:-$REPO_ROOT/tracks/_meta/live_eval_${RUN_DATE}.md}"
SCORE_EXTRA=()
[ -n "$TARGET" ] && SCORE_EXTRA+=(--target "$TARGET")
[ -n "$BEFORE" ] && SCORE_EXTRA+=(--before "$BEFORE")
# «Moved since previous» (2026-11-03, record only): the newest live_eval_<date>.md dated before this run. None found -> "" and
# the report says «not supplied», never «none». FH_LIVE_EVAL_PREV_DIR lets lanes point at a fixture folder.
PREV=""
for f in "${FH_LIVE_EVAL_PREV_DIR:-$REPO_ROOT/tracks/_meta}"/live_eval_[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9].md; do
  [ -e "$f" ] || continue
  b=$(basename "$f" .md); d=${b#live_eval_}
  [[ "$d" < "$RUN_DATE" ]] && PREV="$f"
done
SCORE_EXTRA+=(--prev "$PREV")
python3 "$LIB" score ${SCORE_EXTRA[@]+"${SCORE_EXTRA[@]}"} \
  --probes-live "$PROBES_LIVE" \
  --select-json "$SELECT_JSON" \
  --ids-file "$SPEC_DIR/selected_ids.txt" \
  --run-root "$OUTDIR" \
  --threshold "$THRESHOLD" \
  --model "$MODEL" \
  --report-out "$REPORT_PATH" \
  --run-date "$RUN_DATE" \
  --reps "$REPS"
score_rc=$?

# State fingerprint (2026-11-11, arXiv:2611.11216 — record only, never read by the scorer above).
# Two arms can print the same output while leaving their isolated clones in different states. The
# runner already writes `<arm>_r<n>.treediff.txt` (porcelain lines the arm added); this appends, in
# the same execution as the verdict, one line per rep: changed-path count + a hash over the treediff
# and the current bytes of every path it lists. A rep with no treediff file says MISSING — not 0.
# Appended AFTER score so no verdict row can move; score_rc is untouched.
{
  echo ""
  echo "## State fingerprint (record only — not scored)"
  echo ""
  while IFS= read -r id; do
    [ -z "$id" ] && continue
    for arm in primary control control_b; do
      [ "$arm" = control_b ] && [ ! -f "$SPEC_DIR/$id.control_b.txt" ] && continue
      r=1
      while [ "$r" -le "$REPS" ]; do
        td="$OUTDIR/$id/${arm}_r${r}.treediff.txt"
        if [ ! -f "$td" ]; then
          echo "state-fingerprint: $id $arm r$r treediff=MISSING"
        elif [ ! -r "$td" ]; then
          echo "state-fingerprint: $id $arm r$r treediff=UNREADABLE"
        else
          n=$(grep -c . "$td" 2>/dev/null); n=${n:-0}
          # A listed path we cannot read as bytes is counted as unhashed and the line says how many,
          # so «same hash» never silently covers it: git-quoted paths (spaces, non-ASCII — not decoded
          # here), rename records («a -> b»), unreadable files, directories holding unreadable files.
          # Directories (?? dir/) are otherwise hashed over their files in sorted order.
          uh=0; body="$(mktemp "${TMPDIR:-/tmp}/fh-sfp.XXXXXX")"; cat "$td" > "$body"
          while IFS= read -r p; do
            f="$OUTDIR/$id/w_${arm}_r${r}/repo/$p"
            case "$p" in
              (\"*|*" -> "*) uh=$((uh + 1)); echo "<unhashed:$p>" >> "$body" ;;
              (*)
                if [ -d "$f" ]; then
                  # find output and rc captured apart: a failing find counts the path as unhashed,
                  # never as «no unreadable files» (pipefail class-lock lane L12c).
                  _bad="$(find "$f" -type f ! -perm -u=r 2>/dev/null)"; _brc=$?
                  _all="$(find "$f" -type f 2>/dev/null)"; _arc=$?
                  if [ "$_brc" -ne 0 ] || [ "$_arc" -ne 0 ] || [ -n "$_bad" ]; then uh=$((uh + 1)); echo "<unhashed:$p>" >> "$body"
                  else
                    _sorted="$(printf '%s\n' "$_all" | LC_ALL=C sort)"
                    while IFS= read -r g; do
                      [ -n "$g" ] || continue
                      echo "<f:${g#"$f"}>" >> "$body"
                      cat "$g" >> "$body" || { uh=$((uh + 1)); echo "<unhashed:$g>" >> "$body"; }
                    done <<< "$_sorted"
                  fi
                elif [ -e "$f" ] && [ ! -r "$f" ]; then uh=$((uh + 1)); echo "<unhashed:$p>" >> "$body"
                elif [ -f "$f" ]; then cat "$f" >> "$body"
                else echo "<absent:$p>" >> "$body"; fi ;;
            esac
          done < <(cut -c4- "$td")
          h=$(shasum -a 256 < "$body" | cut -c1-16); rm -f "$body"
          echo "state-fingerprint: $id $arm r$r changed=$n unhashed=$uh sha256=$h"
        fi
        r=$((r + 1))
      done
    done
  done < "$SPEC_DIR/selected_ids.txt"
} >> "$REPORT_PATH"

# Behaviour profile (2026-11-17, arXiv:2611.17440 — record only, never read by the scorer above).
# Two arms with the same pass rate can still behave differently — one may skip verification and pass
# anyway. One line per rep: the arm's top-level tool calls in four bins, counted from the event stream
# the runner already keeps (bin rules: scripts/live_eval_trace.py). A rep with no stream says MISSING,
# an unreadable one UNREADABLE — never counts of 0. Appended AFTER score; score_rc is untouched.
{
  echo ""
  echo "## Behaviour profile (record only — not scored)"
  echo ""
  if [ -z "$FH_LIVE_TRACE_ARG" ]; then
    echo "behaviour-profile: not recorded — FH_LIVE_TRACE=0 (no event stream kept)"
  else
    while IFS= read -r id; do
      [ -z "$id" ] && continue
      for arm in primary control control_b; do
        [ "$arm" = control_b ] && [ ! -f "$SPEC_DIR/$id.control_b.txt" ] && continue
        r=1
        while [ "$r" -le "$REPS" ]; do
          st="$OUTDIR/$id/${arm}_r${r}.stream.jsonl"
          if [ ! -f "$st" ]; then
            echo "behaviour-profile: $id $arm r$r trace=MISSING"
          else
            bp="$(python3 "$REPO_ROOT/scripts/live_eval_trace.py" profile "$st" 2>/dev/null)"
            echo "behaviour-profile: $id $arm r$r ${bp:-trace=UNREADABLE}"
          fi
          r=$((r + 1))
        done
      done
    done < "$SPEC_DIR/selected_ids.txt"
  fi
} >> "$REPORT_PATH"

# Cost axis (2026-11-30, AQ-20261112-3 — record only, never read by the scorer above). The pass/fail bit
# hides what a pass cost; one line per rep from the stream's own result event (wall time · turns · tokens ·
# USD, keys in scripts/live_eval_trace.py COST_FIELDS). A field the event lacks says MISSING, a rep with no
# stream MISSING, one with no result event result=MISSING — never 0. Appended AFTER score; score_rc untouched.
{
  echo ""
  echo "## Cost axis (record only — not scored)"
  echo ""
  if [ -z "$FH_LIVE_TRACE_ARG" ]; then
    echo "cost: not recorded — FH_LIVE_TRACE=0 (no event stream kept)"
  else
    while IFS= read -r id; do
      [ -z "$id" ] && continue
      for arm in primary control control_b; do
        [ "$arm" = control_b ] && [ ! -f "$SPEC_DIR/$id.control_b.txt" ] && continue
        r=1
        while [ "$r" -le "$REPS" ]; do
          st="$OUTDIR/$id/${arm}_r${r}.stream.jsonl"
          if [ ! -f "$st" ]; then
            echo "cost: $id $arm r$r trace=MISSING"
          else
            cl="$(python3 "$REPO_ROOT/scripts/live_eval_trace.py" cost "$st" 2>/dev/null)"
            echo "cost: $id $arm r$r ${cl:-trace=UNREADABLE}"
          fi
          r=$((r + 1))
        done
      done
    done < "$SPEC_DIR/selected_ids.txt"
  fi
} >> "$REPORT_PATH"

# Arm order (record only — not scored). One field: the order the arms started in this run. A run whose
# order file could not be written or appended to says UNRECORDED, an empty one NONE — never a guessed order.
{
  echo ""
  echo "## Arm order (record only — not scored)"
  echo ""
  if [ -z "$ARM_ORDER_FILE" ] || [ ! -r "$ARM_ORDER_FILE" ]; then
    echo "arm-order: UNRECORDED"
  elif [ -n "$ARM_ORDER_BROKEN" ]; then
    echo "arm-order: UNRECORDED ($ARM_ORDER_BROKEN)"
  elif [ ! -s "$ARM_ORDER_FILE" ]; then
    echo "arm-order: NONE"
  else
    echo "arm-order: $(tr '\n' ' ' < "$ARM_ORDER_FILE" | sed 's/ $//')"
  fi
} >> "$REPORT_PATH"

if [ -n "$EVIDENCE_DIR" ]; then
  # The report is part of the evidence: a preserved body set with no verdict beside it forces the
  # next reader to re-derive what the run concluded.
  cp "$REPORT_PATH" "$EVIDENCE_DIR/_report.md" 2>/dev/null || true
  _kept=$(find "$EVIDENCE_DIR" -type f 2>/dev/null | wc -l | tr -d ' ')
  _size=$(du -sh "$EVIDENCE_DIR" 2>/dev/null | cut -f1)
  echo ""
  echo "📦 response bodies preserved: $EVIDENCE_DIR  ($_kept files, ${_size:-?}; retention ${KEEP_DAYS}d)"
fi

echo ""
echo "run artifacts kept at: $OUTDIR"
echo "(temp selection workspace $WORKDIR is NOT auto-deleted when --out was passed explicitly; ok to remove by hand)"

exit "$score_rc"
