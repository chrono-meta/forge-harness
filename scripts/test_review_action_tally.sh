#!/usr/bin/env bash
# Lane for review_action_tally.py. Offline: fixtures are verbatim PR bodies of
# chrono-meta/forge-harness #1212 (all 5 findings fixed), #1258 (2 fixed, 1 rejected),
# #1259 (1 fixed, 2 named residual), #1266 (no review line), #1270 (declared: no review ran),
# #1230 (1 fixed whose disposition names a lane — the check-citation known positive; #1212 is its negative),
# plus SYNTHETIC 900001-900005 (labelled in their bodies): a same-family line for the cross split and
# codex R1 counterexamples (header-only, «R1 0 correctness findings», prose summary, «summary unavailable»),
# and 900007 («lane» only in the description, bare sha; and «fixed (no test added)» — neither may count as a check citation).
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
    print(p["number"],p["state"],*(["-"]*5 if c is None else [c["fixed"],c["named_residual"],c["rejected"],c["unclassified"],p["fixed_cites_check"]]))
t=d["totals"]; x=d["cross_family_totals"]
print("total",d["totals_cover_measured_prs"],t["fixed"],t["named_residual"],t["rejected"],t["unclassified"])
print("cross",x["fixed"],x["named_residual"],x["rejected"],x["unclassified"])
print("cited",d["fixed_cites_check_total"])')"
want="1212 MEASURED 5 0 0 0 0
1230 MEASURED 1 0 0 0 1
1258 MEASURED 2 0 1 0 0
1259 MEASURED 1 2 0 0 0
1266 NO_RECORD - - - - -
1270 DECLARED_NO - - - - -
900001 MEASURED 1 0 1 0 0
900002 UNPARSED - - - - -
900003 ZERO - - - - -
900004 UNPARSED - - - - -
900005 UNPARSED - - - - -
900006 ZERO - - - - -
900007 MEASURED 2 0 0 0 0
total 6 12 2 2 0
cross 10 2 2 0
cited 1"
if [ "$got" = "$want" ]; then echo "PASS: known pair + contrast + no-record + declared-no + check-citation pair match"; exit 0; fi
echo "FAIL: expected vs got"
printf 'want:\n%s\ngot:\n%s\n' "$want" "$got"
exit 1
