#!/usr/bin/env bash
# test_fh_gate_envelope_variants_lanes.sh — the claude-backend envelope check in fh-gate.sh against
# envelopes that report failure without saying `"is_error": true`.
#
# WHY (AQ-20261209-2 · frontier digest 2026-12-09, arXiv 2612.10809): agent runtimes have been seen
# to treat a failed call as a success because one status field looked clean (an empty error string,
# a missing flag). fh-gate.sh already reads BOTH fields — `.is_error==false and .subtype=="success"`
# (scripts/fh-gate.sh, three call sites) — so this is not a repair. What was missing is a lane:
# test_fh_gate_regressions.sh drives only the `"is_error": true` envelope, so the three quieter
# shapes below were closed by the jq expression's semantics alone (null==false is false; the string
# "false" is not the boolean false), with nothing that would go red if someone loosened it to, say,
# `.is_error != true` or `(.error // "") == ""`.
#
# Lanes (each runs the real gate on a fixture subject through a fake `claude` on PATH):
#   EV0  known-negative control: is_error=false, subtype=success, clean PASS payload → exit 0
#   EV1  is_error key absent, subtype=success                                     → exit 10
#   EV2  is_error is the STRING "false", subtype=success                          → exit 10
#   EV3  is_error=false, subtype=error_max_turns, error=""                        → exit 10
#   EV4  is_error=false, subtype=success, error="" (empty error on a real success) → exit 0
# EV0 and EV4 keep the lane honest the other way: a check that blocked every envelope would turn
# EV1–EV3 green while breaking the gate.
#
# Scope: the legacy FH review pass (FH_REVIEWER=fh-legacy) — the `claude backend` call site. The
# /code-review call site and the second-opinion call site use the same jq expression but are not
# driven here (named residual; test_fh_gate_fusion_lanes.sh owns the /code-review path).
#
# Run: bash scripts/test_fh_gate_envelope_variants_lanes.sh

set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
cd "$(dirname "${BASH_SOURCE[0]}")/.." || { echo "FATAL: cannot cd to repo root"; exit 1; }

GATE="scripts/fh-gate.sh"
pass=0; fail=0
TMPROOT=$(mktemp -d "${TMPDIR:-/tmp}/fh_gate_env_XXXXXX")
trap 'rm -rf "$TMPROOT"' EXIT
export CODEX_HOME="$TMPROOT/codexhome-none"
export FH_RECORD_BASE="$TMPROOT/records"; mkdir -p "$FH_RECORD_BASE"   # never append fixture rows to the live ledger
export FH_REVIEWER=fh-legacy FH_GATE_EXEC=off FH_GATE_ELEPHANT=off

SUBJECT="$TMPROOT/subject_under_review.txt"
printf 'fixture file for envelope lanes — content is irrelevant, existence is not\n' > "$SUBJECT"

FAKEBIN="$TMPROOT/bin"; mkdir -p "$FAKEBIN"
cat > "$FAKEBIN/claude" <<'FAKE'
#!/usr/bin/env bash
cat >/dev/null
printf '%s\n' "$FAKE_ENVELOPE"
exit 0
FAKE
chmod +x "$FAKEBIN/claude"

CLEAN='{"status":"SUCCESS","verdict":"PASS","findings_count":0,"findings_a":0,"findings_b":0,"findings":[]}'

lane() {   # lane <id> <expected-exit> <envelope>
  local id="$1" expect="$2" env_json="$3" got
  env PATH="$FAKEBIN:$PATH" FH_BACKEND=claude FH_MODEL=fake FAKE_ENVELOPE="$env_json" \
    bash "$GATE" "$SUBJECT" quick test >"$TMPROOT/out" 2>"$TMPROOT/err"
  got=$?
  if [ "$got" -eq "$expect" ]; then
    printf 'PASS  %-4s exit %s\n' "$id" "$got"; pass=$((pass + 1))
  else
    printf 'FAIL  %-4s expected %s, got %s\n' "$id" "$expect" "$got"
    sed -n '1,3s/^/        /p' "$TMPROOT/err"   # no pipe: pipefail class-lock lane L12c
    fail=$((fail + 1))
  fi
}

lane EV0 0  "{\"is_error\":false,\"subtype\":\"success\",\"structured_output\":$CLEAN}"
lane EV1 10 "{\"subtype\":\"success\",\"structured_output\":$CLEAN}"
lane EV2 10 "{\"is_error\":\"false\",\"subtype\":\"success\",\"structured_output\":$CLEAN}"
lane EV3 10 "{\"is_error\":false,\"subtype\":\"error_max_turns\",\"error\":\"\",\"structured_output\":$CLEAN}"
lane EV4 0  "{\"is_error\":false,\"subtype\":\"success\",\"error\":\"\",\"structured_output\":$CLEAN}"

echo "RESULT: $pass passed, $fail failed"
[ "$fail" -eq 0 ] && echo "RESULT CLEAN" && exit 0
exit 1
