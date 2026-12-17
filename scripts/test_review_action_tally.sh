#!/usr/bin/env bash
# Lane for review_action_tally.py. Offline: fixtures are verbatim PR bodies of
# chrono-meta/forge-harness #1212 (all 5 findings fixed), #1258 (2 fixed, 1 rejected),
# #1259 (1 fixed, 2 named residual), #1266 (no review line), #1270 (declared: no review ran),
# plus SYNTHETIC 900001-900005 (labelled in their bodies): a same-family line for the cross split and
# codex R1 counterexamples (header-only, «R1 0 correctness findings», prose summary, «summary unavailable»).
# Revert check: SCRIPT=<mutated copy> bash scripts/test_review_action_tally.sh  -> must be red.
set -u
here="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="${SCRIPT:-$here/review_action_tally.py}"
FIX="$here/fixtures/review_action_tally/calibration_prs.json"
out="$(python3 "$SCRIPT" --from-json "$FIX" --json)" || { echo "FAIL: script errored"; exit 1; }
got="$(printf '%s' "$out" | python3 -c '
import json,sys
d=json.load(sys.stdin)
for p in sorted(d["prs"],key=lambda p:p["number"]):
    c=p["counts"]
    print(p["number"],p["state"],*(["-"]*4 if c is None else [c["fixed"],c["named_residual"],c["rejected"],c["unclassified"]]))
t=d["totals"]; x=d["cross_family_totals"]
print("total",d["totals_cover_measured_prs"],t["fixed"],t["named_residual"],t["rejected"],t["unclassified"])
print("cross",x["fixed"],x["named_residual"],x["rejected"],x["unclassified"])')"
want="1212 MEASURED 5 0 0 0
1258 MEASURED 2 0 1 0
1259 MEASURED 1 2 0 0
1266 NO_RECORD - - - -
1270 DECLARED_NO - - - -
900001 MEASURED 1 0 1 0
900002 UNPARSED - - - -
900003 ZERO - - - -
900004 UNPARSED - - - -
900005 UNPARSED - - - -
900006 ZERO - - - -
total 4 9 2 2 0
cross 8 2 2 0"
if [ "$got" = "$want" ]; then echo "PASS: known pair + contrast + no-record + declared-no match"; exit 0; fi
echo "FAIL: expected vs got"
printf 'want:\n%s\ngot:\n%s\n' "$want" "$got"
exit 1
