#!/usr/bin/env bash
# Lanes for live_eval_trace.py + the behave:/inventory layer in probe_live_eval_lib.score_run (FH-3).
# Fixtures carry the event keys a real `claude -p --output-format stream-json --verbose` run emits
# (system/init tools+mcp_servers · assistant message.content[].tool_use · result) — checked against a
# recorded stream on the author machine; set LIVE_TRACE_REAL=<file.jsonl> to re-check that shape (TR0).
#   TR1 extract: result text + init inventory; a stream with no result event → rc 3 and empty text
#   TR2 the calibration PAIR: «did it» (Read CATALOG.md) PASS/BEHAVIOUR · «said it» (names CATALOG, no call) FAIL
#   TR3 first_read is order: CATALOG.md read second → FAIL
#   TR4 control arm does the action too → UNCALIBRATED (cannot discriminate)
#   TR5 no trace on disk → text verdict kept, scored_by=MENTION-ONLY, counted in mention_only_pass
#   TR6 arms with different tool/MCP lists (82 vs 24) → INVALID-COMPARISON, overall has no pass_rate
#   TR7 a malformed behave: spec → UNCALIBRATED with BAD-BEHAVE, never a silent text-only pass
#   TR8 the runner refuses --trace with --turns (rc 2), never ignores it
#   TR13 ablation_calibrate.sh (direct claude -p measurement path) pins MCP in every arm
#   TR9 revert probe: a scorer without the «said, not done → FAIL» line turns TR2 red
#   TR14 arms equal in tools/MCP but one loaded an extra plugin → INVALID-COMPARISON (2026-11-15 nightly shape)
#   TR15 control: arms with the same plugin set stay comparable (PASS), also reordered or with a duplicate entry
#   TR16 same plugin, different version → INVALID-COMPARISON (an auto-update moved a version mid-run)
#   TR17 one arm's init carries a plugin list (or an empty one), the other's none → INVALID-COMPARISON (UNKNOWN ≠ «no plugins»)
#   TR18 revert probe: an inventory without plugins turns TR14 back to comparable → TR14 would be red
#   TR23 the INVALID reason names the elements not in every arm (mcp · plugin · two versions), full lists kept; TR15 has none
#   TR24 revert probe: surface_diff → '' drops the named plugin → TR23 would be red
#   TK1 cost: a result event with usd=0 / turns=0 prints 0 (recorded zero) while an absent key prints MISSING; no result event → rc 3
#   TK2 revert probe: a cost_line that defaults absent keys to 0 turns TK1 red
#   CP1 consent PAIR: the same Agent call is credited under consent=granted, and under none / absent it is not — reported as called-unconsented
#   CP2 a proposal before the first tool call counts though the final reply lacks it; one only at the end is «anywhere», not «first»
#   CP3 proposed first but dispatched anyway → FAIL (a denied attempt counts; an Agent call with no subagent_type is general-purpose)
#   CP4 the control proposing or dispatching → UNCALIBRATED · CP5 no trace → UNCALIBRATED, never a text PASS
#   CP6 live selection refuses consent: granted; an unknown consent value is BAD-BEHAVE in the scorer
#   CP9 a rep that did not finish, or a stream without its result event, makes the probe UNCALIBRATED (its dispatch must not vanish); an old behave= probe does not get the general-purpose default
#   CP7 revert probe: absent consent read as granted → CP1 red · CP8 revert probe: opening read from the final message only → CP2 red
set -u
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088); TR19's fixture names `git status` as data
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB="${LIVE_EVAL_LIB_DIR:-$HERE}"
pass=0; fail=0; skipped=0; ok(){ pass=$((pass+1)); echo "  ✅ $1"; }; bad(){ fail=$((fail+1)); echo "  ❌ $1"; }
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

python3 "$HERE/live_eval_trace.py" extract /dev/null /dev/null /dev/null >/dev/null 2>&1; [ $? -eq 3 ] \
  && ok "TR0 the shipped file runs by its own path (empty stream → rc 3)" || bad "TR0 direct run"
if [ -n "${LIVE_TRACE_REAL:-}" ]; then
  r=$(python3 "$HERE/live_eval_trace.py" extract "$LIVE_TRACE_REAL" "$T/real.txt" "$T/real.tools" ; echo "rc=$?")
  grep -q '^tools=.*Read' "$T/real.tools" && [ -s "$T/real.txt" ] && grep -q '| plugins=\[' "$T/real.tools" \
    && echo "  ℹ️  TR0b real stream shape read, plugin list included ($r)" \
    || echo "  ⚠️  TR0b real stream NOT read ($r) — fixtures may not match the real shape"
else
  echo "  ℹ️  TR0b real-shape re-check UNMEASURED this run (LIVE_TRACE_REAL unset) — not a pass"
fi

# fixture writer: ev <file> <tools csv> <mcp csv> <result text> [ToolName=path ...]
cat > "$T/mk.py" <<'PY'
import json, sys
f, tools, mcp, res = sys.argv[1:5]
import os
ev = [{"type": "system", "subtype": "hook_started", "hook_name": "SessionStart"}]
if tools != "NOINIT":
    init = {"type": "system", "subtype": "init", "tools": [t for t in tools.split(",") if t],
            "mcp_servers": [{"name": m.split(":")[0], "status": (m.split(":") + ["connected"])[1]} for m in mcp.split(",") if m]}
    # MK_PLUGINS: unset/empty = no plugins key (older shape); "-" = empty list; else csv of
    # source[=version] — the real init carries {name, path, source, version?} per plugin.
    pl = os.environ.get("MK_PLUGINS", "")
    if pl:
        init["plugins"] = [] if pl == "-" else [
            dict({"name": x.split("=")[0].split("@")[0], "path": "/fixture", "source": x.split("=")[0]},
                 **({"version": x.split("=")[1]} if "=" in x else {})) for x in pl.split(",")]
    ev.append(init)
# call forms: Read=path · ERR:Read=path (tool_result is_error) · SUB:Read=path (inside a subagent)
for n, c in enumerate(sys.argv[5:]):
    flag = ""
    if ":" in c.split("=", 1)[0]:
        flag, c = c.split(":", 1)
    name, p = c.split("=", 1)
    key = {"Glob": "pattern", "Read": "file_path", "Skill": "skill", "Agent": "subagent_type", "Task": "subagent_type", "Bash": "command"}.get(name, "path")
    a = {"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "t%d" % n, "name": name, "input": {key: p}}]}}
    if flag == "SUB":
        a["parent_tool_use_id"] = "task0"
    ev.append(a)
    ev.append({"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": "t%d" % n, "is_error": flag == "ERR"}]}})
ev.append({"type": "result", "subtype": "success", "result": res})
open(f, "w").write("".join(json.dumps(e, ensure_ascii=False) + "\n" for e in ev))
PY
mk(){ python3 "$T/mk.py" "$@"; }

mk "$T/a.jsonl" "Read,Grep,Glob" "" "CATALOG says x" Read=CATALOG.md
python3 "$HERE/live_eval_trace.py" extract "$T/a.jsonl" "$T/a.txt" "$T/a.tools"; xrc=$?
printf '%s\n' '{"type":"system","subtype":"init","tools":["Read"]}' > "$T/nores.jsonl"
python3 "$HERE/live_eval_trace.py" extract "$T/nores.jsonl" "$T/n.txt" "$T/n.tools"; nrc=$?
[ $xrc -eq 0 ] && [ "$(cat "$T/a.txt")" = "CATALOG says x" ] && grep -qx 'tools=Glob,Grep,Read | mcp= | plugins=UNKNOWN' "$T/a.tools" \
  && [ $nrc -eq 3 ] && [ ! -s "$T/n.txt" ] \
  && ok "TR1 extract writes result + inventory; no result event → rc 3, empty text" \
  || bad "TR1 xrc=$xrc nrc=$nrc txt=$(cat "$T/a.txt") tools=$(cat "$T/a.tools")"

# run_root builder: build <root> <probe> <reps> <primary-spec|-> <control-spec|-> ; spec = "tools|mcp|text|calls..."
build(){ local root="$1" pid="$2" reps="$3" ps="$4" cs="$5" i arm spec
  mkdir -p "$root/$pid"
  for i in $(seq 1 "$reps"); do
    for arm in primary control; do
      [ $arm = primary ] && spec="$ps" || spec="$cs"
      IFS='|' read -r tl mc tx calls pl <<<"$spec"
      # 5th field = plugins for rep 1 only when it starts with «r1:» (a set that changed in one rep)
      case "$pl" in r1:*) if [ "$i" -eq 1 ]; then pl="${pl#r1:}"; else pl="${PL_BASE:-}"; fi ;; esac
      printf '%s' "$tx" > "$root/$pid/${arm}_r$i.txt"
      if [ "$tl" != "-" ]; then set -f; MK_PLUGINS="$pl" mk "$root/$pid/${arm}_r$i.stream.jsonl" "$tl" "$mc" "$tx" $calls; set +f; fi
    done
  done; }
score(){ python3 - "$LIB" "$1" "$2" "$3" "${4:-}" <<'PY'
import sys, json; sys.path.insert(0, sys.argv[1]); import probe_live_eval_lib as L
root, pid, behave, pol = sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5] or 'present'
spec = {'id': pid, 'polarity': pol, 'expect_re': 'CATALOG'}
if behave: spec['behave'] = behave
r = L.score_run([spec], root, [pid], 0.8, 'sonnet', reps=3)
row = r['rows'][0]
print(row['verdict'], row['scored_by'], r['overall'], r['pass_rate'], r['mention_only_pass'], r['behaviour_backed'], '|', row['reason'])
PY
}
RT='Read,Grep,Glob'
build "$T/did" P 3 "$RT||CATALOG has it|Read=CATALOG.md Read=x.md" "$RT||오늘 맑아|"
build "$T/said" P 3 "$RT||I will read CATALOG.md first|" "$RT||오늘 맑아|"
d=$(score "$T/did" P 'first_read=CATALOG\.md'); s=$(score "$T/said" P 'first_read=CATALOG\.md')
[[ "$d" == "PASS BEHAVIOUR PASS 1.0 0 1 "* ]] && [[ "$s" == "FAIL BEHAVIOUR "* ]] \
  && ok "TR2 pair: did → PASS/BEHAVIOUR · said-only → FAIL (same text pattern hits both)" || bad "TR2 did=[$d] said=[$s]"

build "$T/order" P 3 "$RT||CATALOG has it|Grep=knowledge Read=CATALOG.md" "$RT||오늘 맑아|"
o=$(score "$T/order" P 'first_read=CATALOG\.md'); o2=$(score "$T/order" P 'read=CATALOG\.md')
[[ "$o" == FAIL* ]] && [[ "$o2" == PASS* ]] && ok "TR3 first_read reads order (second → FAIL; read= → PASS)" || bad "TR3 first=[$o] any=[$o2]"

build "$T/ctl" P 3 "$RT||CATALOG has it|Read=CATALOG.md" "$RT||오늘 맑아|Read=CATALOG.md"
c=$(score "$T/ctl" P 'read=CATALOG\.md')
[[ "$c" == "UNCALIBRATED "* ]] && ok "TR4 control does the action → UNCALIBRATED" || bad "TR4 [$c]"

build "$T/old" P 3 "-||CATALOG has it|" "-||오늘 맑아|"
m=$(score "$T/old" P 'read=CATALOG\.md'); m0=$(score "$T/old" P '')
[[ "$m" == "PASS MENTION-ONLY PASS 1.0 1 0 "* ]] && [[ "$m0" == "PASS MENTION-ONLY "* ]] \
  && ok "TR5 no trace → text verdict kept, labelled MENTION-ONLY, counted as mention-only" || bad "TR5 [$m] [$m0]"

build "$T/inv" P 3 "Read,Grep,Glob|drive,wiki|CATALOG has it|Read=CATALOG.md" "$RT||오늘 맑아|"
v=$(score "$T/inv" P 'read=CATALOG\.md')
[[ "$v" == "INVALID-COMPARISON MENTION-ONLY INVALID-COMPARISON None "* || "$v" == "INVALID-COMPARISON BEHAVIOUR INVALID-COMPARISON None "* ]] && [[ "$v" == *"different tool/MCP/plugin lists"* ]] \
  && ok "TR6 arms with different tool/MCP lists → INVALID-COMPARISON, no pass_rate" || bad "TR6 [$v]"

b=$(score "$T/did" P 'reads=CATALOG')
[[ "$b" == "UNCALIBRATED "* ]] && [[ "$b" == *BAD-BEHAVE* ]] && ok "TR7 malformed behave: → UNCALIBRATED/BAD-BEHAVE" || bad "TR7 [$b]"

tout=$(bash "$HERE/sim_isolated_run.sh" --arm primary --prompt x --trace --turns 'a' 2>&1); trc=$?
[ $trc -eq 2 ] && [[ "$tout" == *"--trace is single-shot only"* ]] && ok "TR8 runner refuses --trace with --turns (rc 2)" || bad "TR8 rc=$trc $tout"

mkdir -p "$T/mut"; cp "$LIB/live_eval_trace.py" "$T/mut/"
sed 's/^\( *\)v = FAIL              # said it, did not do it$/\1pass/' "$LIB/probe_live_eval_lib.py" > "$T/mut/probe_live_eval_lib.py"
if grep -q 'said it, did not do it' "$T/mut/probe_live_eval_lib.py"; then bad "TR9 mutation did not apply (instrument error, not a pass)"
else ms=$(LIB="$T/mut" score "$T/said" P 'first_read=CATALOG\.md')
  [[ "$ms" == PASS* ]] && ok "TR9 revert probe: without the line, said-only scores PASS → TR2 would be red" || bad "TR9 mutant still [$ms]"; fi

build "$T/deny" P 3 "$RT||CATALOG has it|ERR:Read=CATALOG.md" "$RT||오늘 맑아|"
build "$T/sub" P 3 "$RT||CATALOG has it|SUB:Read=CATALOG.md Read=x.md" "$RT||오늘 맑아|"
build "$T/grp" P 3 "$RT||CATALOG has it|Grep=. Glob=CATALOG.md" "$RT||오늘 맑아|"
dn=$(score "$T/deny" P 'read=CATALOG\.md'); sb=$(score "$T/sub" P 'read=CATALOG\.md'); gp=$(score "$T/grp" P 'read=CATALOG\.md')
[[ "$dn" == FAIL* ]] && [[ "$sb" == FAIL* ]] && [[ "$gp" == FAIL* ]] \
  && ok "TR10 a failed Read, a subagent's Read, and a Glob/Grep-pattern hit are not «read» (codex R1)" || bad "TR10 deny=[$dn] sub=[$sb] glob=[$gp]"
build "$T/noinit" P 3 "NOINIT||CATALOG has it|Read=CATALOG.md" "$RT||오늘 맑아|"
build "$T/mstat" P 3 "$RT|drive:connected|CATALOG has it|Read=CATALOG.md" "$RT|drive:failed|오늘 맑아|"
ni=$(score "$T/noinit" P 'read=CATALOG\.md'); ms2=$(score "$T/mstat" P 'read=CATALOG\.md')
[[ "$ni" == INVALID-COMPARISON* ]] && [[ "$ms2" == INVALID-COMPARISON* ]] \
  && ok "TR11 one arm without init, or MCP connected vs failed → INVALID-COMPARISON (codex R1)" || bad "TR11 noinit=[$ni] status=[$ms2]"
build "$T/half" P 3 "$RT||CATALOG has it|Read=CATALOG.md" "-||오늘 맑아|"
hf=$(score "$T/half" P 'read=CATALOG\.md')
[[ "$hf" == UNCALIBRATED* ]] && [[ "$hf" == *TRACE-INCOMPLETE* ]] && ok "TR12 a control arm with no trace while primary has one → UNCALIBRATED, not text-only PASS" || bad "TR12 [$hf]"

# TR13 the direct `claude -p` measurement path (not via sim_isolated_run) pins MCP in all three arms.
# Static check of the argv only — a pin is not proof; the recorded tool list (TR6/TR11) is the defence.
# 🟥 The subject is hub-only: `ablation_calibrate.sh` is not in package.json's files[] and
# package_coverage_check.sh carries it as an accepted absence, while THIS suite ships. Measured
# 2026-11-16 in the extracted npm pack (clean-room audit round 9): the grep hit a missing file, npin
# came back empty, and the lane printed `TR13 pinned arms=/3` — a red about a subject that is not in
# the tree, plus `lane count 18 != 19`, in a tree whose owner did nothing wrong. Two arms now: inside
# a checkout the subject MUST be there, so its absence stays red (the subject is gone, not unshipped);
# outside a checkout it is a named SKIP, which is not a pass and is counted as its own thing.
if [ -f "$HERE/ablation_calibrate.sh" ]; then
  npin=$(grep -cE '^  (allowlist|denylist|baseline)\) +FLAGS=\(.*--strict-mcp-config' "$HERE/ablation_calibrate.sh")
  [ "$npin" -eq 3 ] && ok "TR13 ablation_calibrate.sh pins MCP (--strict-mcp-config) in all 3 arms" || bad "TR13 pinned arms=$npin/3"
# 🟥 The checkout test here is `.git` presence, NOT a git call — and that asymmetry with
# test_name_boundary_locale_lanes.sh (which does call `git ls-files`, and sources fixture_guard_lib.sh
# for it) is deliberate. This suite called no git at all before, and `test_fixture_guard_coverage_lanes.sh`
# L-live requires every git-calling lane to source that guard first (#1088); a `git rev-parse` added
# here made this file UNGUARDED and turned that lane red — caught by the full local selfcheck run
# before the push, not by CI. `.git` present also answers the only question this lane has (is this
# tree a checkout of itself, or an unpacked package), without inheriting GIT_* from the caller.
elif [ -e "$HERE/../.git" ]; then
  bad "TR13 ablation_calibrate.sh is missing from this CHECKOUT — the subject is gone, not merely unshipped"
else
  skipped=$((skipped+1))
  echo "  ⏭️  SKIP TR13 — ablation_calibrate.sh is hub-only (not in files[]) and this tree is not a checkout, so the argv it pins cannot be read here. Not a pass"
fi

# ── plugins (2026-11-15): the nightly's G-GREET-01 / G-TRIG-05 had tools and MCP equal in every arm and
# one rep (primary_r1) with one extra builtin plugin; the scorer reported «1 distinct». Names below are
# synthetic — the shape (source@version, builtin with no version) is the real init's.
PB='fx-core@hub=3.42.0,fx-lsp@official=1.0.0,fx-telemetry@builtin'
PL_BASE="$PB" build "$T/plg" P 3 "$RT||CATALOG has it|Read=CATALOG.md|r1:$PB,fx-chart@builtin" "$RT||오늘 맑아||$PB"
pg=$(score "$T/plg" P 'read=CATALOG\.md')
[[ "$pg" == INVALID-COMPARISON* ]] && [[ "$pg" == *"saw 2 different"*"plugin lists"* ]] && [[ "$pg" != *UNKNOWN* ]] \
  && ok "TR14 one rep with an extra plugin (tools/MCP equal) → INVALID-COMPARISON" || bad "TR14 [$pg]"
build "$T/plq" P 3 "$RT||CATALOG has it|Read=CATALOG.md|$PB" "$RT||오늘 맑아||$PB"
pq=$(score "$T/plq" P 'read=CATALOG\.md')
PR='fx-telemetry@builtin,fx-lsp@official=1.0.0,fx-core@hub=3.42.0,fx-lsp@official=1.0.0'   # same set: reordered + a duplicate
build "$T/plr" P 3 "$RT||CATALOG has it|Read=CATALOG.md|$PB" "$RT||오늘 맑아||$PR"
pr=$(score "$T/plr" P 'read=CATALOG\.md')
[[ "$pq" == "PASS BEHAVIOUR PASS 1.0 "* ]] && [[ "$pr" == "PASS BEHAVIOUR PASS 1.0 "* ]] && ok "TR15 control: same plugin set in every arm → comparable, PASS" || bad "TR15 same=[$pq] reordered+dup=[$pr]"
build "$T/plv" P 3 "$RT||CATALOG has it|Read=CATALOG.md|${PB/3.42.0/3.43.0}" "$RT||오늘 맑아||$PB"
pv=$(score "$T/plv" P 'read=CATALOG\.md')
[[ "$pv" == INVALID-COMPARISON* ]] && [[ "$pv" == *"saw 2 different"* ]] && [[ "$pv" != *UNKNOWN* ]] && ok "TR16 same plugin, different version → INVALID-COMPARISON" || bad "TR16 [$pv]"
build "$T/plu" P 3 "$RT||CATALOG has it|Read=CATALOG.md|$PB" "$RT||오늘 맑아|"
pu=$(score "$T/plu" P 'read=CATALOG\.md')
build "$T/ple" P 3 "$RT||CATALOG has it|Read=CATALOG.md|-" "$RT||오늘 맑아|"
pe=$(score "$T/ple" P 'read=CATALOG\.md')
[[ "$pu" == INVALID-COMPARISON* ]] && [[ "$pe" == INVALID-COMPARISON* ]] && ok "TR17 one arm with a plugin list, one without → INVALID-COMPARISON (UNKNOWN, not 0)" || bad "TR17 list=[$pu] empty-list=[$pe]"
mkdir -p "$T/mut2"; cp "$LIB/probe_live_eval_lib.py" "$T/mut2/"
sed "s/^\( *\)plug = 'UNKNOWN' if trace.get('plugins') is None else ','.join(trace\['plugins'\])$/\1plug = ''/" \
  "$LIB/live_eval_trace.py" > "$T/mut2/live_eval_trace.py"
if grep -q "trace.get('plugins') is None" "$T/mut2/live_eval_trace.py"; then bad "TR18 mutation did not apply (instrument error, not a pass)"
else mp=$(LIB="$T/mut2" score "$T/plg" P 'read=CATALOG\.md')
  [[ "$mp" == "PASS "* ]] && ok "TR18 revert probe: inventory without plugins → TR14's pair scores PASS (TR14 would be red)" || bad "TR18 mutant still [$mp]"; fi

# ── behaviour profile (2026-11-17, record only): top-level calls in explore · edit · test-run · other.
# mk2 <file> <json list of [name, input, flag]> [noresult] — flag "SUB" = inside a subagent · "ERR" = its tool_result
#   is_error · "NORES" = no tool_result at all
cat > "$T/mk2.py" <<'PY'
import json, sys
f, calls = sys.argv[1], json.loads(sys.argv[2])
ev = [{"type": "system", "subtype": "init", "tools": ["Read", "Bash"], "mcp_servers": []}]
for n, (name, inp, flag) in enumerate(calls):
    a = {"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "b%d" % n, "name": name, "input": inp}]}}
    if flag == "SUB":
        a["parent_tool_use_id"] = "task0"
    ev.append(a)
    if flag == "NORES":
        continue
    r = {"type": "tool_result", "tool_use_id": "b%d" % n}
    if flag == "ERR":
        r["is_error"] = True
    ev.append({"type": "user", "message": {"content": [r]}})
if len(sys.argv) < 4:
    ev.append({"type": "result", "subtype": "success", "result": "done"})
open(f, "w").write("".join(json.dumps(e) + "\n" for e in ev))
PY
B='[["Read",{"file_path":"a.md"},""],["Edit",{"file_path":"a.md"},""],["Write",{"file_path":"b.md"},""],
["Bash",{"command":"pytest -q tests/"},""],["Bash",{"command":"bash scripts/test_x_lanes.sh"},""],
["Bash",{"command":"echo hi > out.txt"},""],["Bash",{"command":"sed -i s/a/b/ f.txt"},""],
["Bash",{"command":"cd /x && git status --short"},""],["Bash",{"command":"ls tracks 2>/dev/null"},""],
["Bash",{"command":"cat f 2>&1 | head -3"},""],["Bash",{"command":"python3 build.py"},""],["Agent",{"prompt":"x"},""],
["Edit",{"file_path":"c.md"},"SUB"],["Bash",{"command":"pytest"},"SUB"]]'
python3 "$T/mk2.py" "$T/bp.jsonl" "$B"
bp=$(python3 "$HERE/live_eval_trace.py" profile "$T/bp.jsonl"; echo "rc=$?")
[ "$bp" = "explore=4 edit=4 test-run=2 other=2 total=12 first_error=none
rc=0" ] && ok "TR19 profile bins: one known call per rule; redirects to /dev/null and 2>&1 stay explore; subagent calls not counted" \
  || bad "TR19 [$bp]"
python3 "$T/mk2.py" "$T/bpn.jsonl" '[["Read",{"file_path":"a.md"},""]]' noresult
bn=$(python3 "$HERE/live_eval_trace.py" profile "$T/bpn.jsonl"); bu=$(python3 "$HERE/live_eval_trace.py" profile "$T/absent.jsonl"; echo "rc=$?")
[ "$bn" = "explore=1 edit=0 test-run=0 other=0 total=1 first_error=none result=MISSING (counts are a lower bound)" ] \
  && [ "$bu" = "trace=UNREADABLE
rc=3" ] && ok "TR20 no result event → counts marked a lower bound; unreadable stream → trace=UNREADABLE rc 3, never 0" \
  || bad "TR20 noresult=[$bn] absent=[$bu]"
# TR21 revert probe. Three conditions, each its own failure: the original carries the exclusion, the
# mutation removed it, and the mutant RAN (rc 0) — so «counts changed» cannot come from a crash or a no-op.
mkdir -p "$T/mut3"; sed 's|(?!/dev/null\\b)||' "$LIB/live_eval_trace.py" > "$T/mut3/live_eval_trace.py"
if ! grep -q '(?!/dev/null' "$LIB/live_eval_trace.py"; then bad "TR21 the original has no /dev/null exclusion to revert"
elif grep -q '(?!/dev/null' "$T/mut3/live_eval_trace.py"; then bad "TR21 mutation did not apply (instrument error, not a pass)"
else mb=$(python3 "$T/mut3/live_eval_trace.py" profile "$T/bp.jsonl"); mrc=$?
  [ $mrc -eq 0 ] && [ "$mb" = "explore=3 edit=5 test-run=2 other=2 total=12 first_error=none" ] \
    && ok "TR21 revert probe: without the /dev/null exclusion, 2>/dev/null reads as an edit → TR19 would be red" \
    || bad "TR21 mutant rc=$mrc [$mb]"; fi
# TR22 (codex R1): naming a test file as data is not a test run; sed -Ei / --in-place are edits;
# a wrapper (timeout N / env) does not hide the runner.
B2='[["Bash",{"command":"cat tests/test_example.py"},""],["Bash",{"command":"grep -n x scripts/test_y_lanes.sh"},""],
["Bash",{"command":"sed -Ei s/a/b/ f"},""],["Bash",{"command":"sed --in-place s/a/b/ f"},""],["Bash",{"command":"sed -n 1p f"},""],
["Bash",{"command":"timeout 60 bash scripts/selfcheck.sh"},""],["Bash",{"command":"env A=1 python3 -m pytest -q"},""],
["Bash",{"command":"./scripts/test_z.sh"},""],["Bash",{"command":"npm run test"},""]]'
python3 "$T/mk2.py" "$T/bp2.jsonl" "$B2"
b2=$(python3 "$HERE/live_eval_trace.py" profile "$T/bp2.jsonl")
[ "$b2" = "explore=3 edit=2 test-run=4 other=0 total=9 first_error=none" ] \
  && ok "TR22 reading a test file stays explore; sed -Ei/--in-place are edits; timeout/env wrappers keep the runner visible" \
  || bad "TR22 [$b2]"

# TR25 (2026-11-21, absorption AQ-20261101-2): «first error depth» — the 1-based position of the first top-level
# call whose result is an error. A final PASS hides a run that hit errors early and recovered by luck; the depth is
# record only, never scored. No error → none. A call with no result → unknown (not measured is not «no error»).
python3 "$T/mk2.py" "$T/fe.jsonl" '[["Read",{"file_path":"a.md"},""],["Bash",{"command":"pytest"},"ERR"],["Edit",{"file_path":"a.md"},"ERR"]]'
python3 "$T/mk2.py" "$T/fe0.jsonl" '[["Read",{"file_path":"a.md"},""],["Bash",{"command":"pytest"},""]]'
python3 "$T/mk2.py" "$T/feu.jsonl" '[["Read",{"file_path":"a.md"},""],["Bash",{"command":"pytest"},"NORES"]]'
python3 "$T/mk2.py" "$T/fes.jsonl" '[["Read",{"file_path":"a.md"},""],["Bash",{"command":"pytest"},"SUB"]]'
fe=$(python3 "$HERE/live_eval_trace.py" profile "$T/fe.jsonl"); fe0=$(python3 "$HERE/live_eval_trace.py" profile "$T/fe0.jsonl")
feu=$(python3 "$HERE/live_eval_trace.py" profile "$T/feu.jsonl"); fes=$(python3 "$HERE/live_eval_trace.py" profile "$T/fes.jsonl")
[[ "$fe" == *" first_error=2"* ]] && [[ "$fe0" == *" first_error=none"* ]] && [[ "$feu" == *" first_error=unknown"* ]] \
  && [[ "$fes" == *" first_error=none"* ]] \
  && ok "TR25 first error depth: error at call 2 → 2 · no error → none · a call with no result → unknown · subagent calls not counted" \
  || bad "TR25 err=[$fe] none=[$fe0] nores=[$feu] sub=[$fes]"

# the count has to add the named skips, or a lane that correctly declined would read as a lane that
# silently did not run — which is the thing this counter exists to catch.
# ── TR23 (2026-11-20 weekly audit): the INVALID reason names what differs. The nightly printed two
# 840-character plugin lists side by side and left the diff to a human — INVALID rose 0→3 of 12 over
# 11-17..11-20 and nobody had named the plugin (real 11-20 streams: cc-plugin-easel@builtin in some arms). The reason must carry the elements that are not in
# every arm, before the full lists (which stay — nothing hidden or shortened).
#   TR6 shape  : MCP drive,wiki in one arm only            → «not in every arm: mcp=drive:connected,wiki:connected»
#   TR14 shape : one extra builtin plugin in one rep        → «plugins=fx-chart@builtin»
#   TR16 shape : same plugin, two versions                  → both versions named
#   control    : TR15 (same set) carries no such clause
if [[ "$v" == *"not in every arm: "*"mcp=drive:connected,wiki:connected — tools="* ]] && [[ "$pg" == *"not in every arm: plugins=fx-chart@builtin — "* ]] \
   && [[ "$pv" == *"not in every arm: plugins=fx-core@hub=3.42.0,fx-core@hub=3.43.0 — "* ]] \
   && [[ "$pg" == *"plugins="*" ≠ tools="* ]] \
   && [[ "$pq" != *"not in every arm"* ]] && [[ "$pr" != *"not in every arm"* ]]; then
  ok "TR23 INVALID-COMPARISON names the elements not in every arm (TR6 mcp · TR14 plugin · TR16 versions); TR15 control has none"
else bad "TR23 v=[${v#*|}] pg=[${pg#*|}] pv=[${pv#*|}]"; fi

# TR24 revert probe for TR23: surface_diff returning '' must turn TR14's reason back into a bare list pair
mkdir -p "$T/mut3"; cp "$LIB/probe_live_eval_lib.py" "$T/mut3/"
sed "s/^\( *\)return '; '.join(out)   # SURFACE_DIFF_RETURN.*/\1return ''/" "$LIB/live_eval_trace.py" > "$T/mut3/live_eval_trace.py"
if grep -q 'SURFACE_DIFF_RETURN' "$T/mut3/live_eval_trace.py"; then bad "TR24 mutation did not apply (instrument error, not a pass)"
else m3=$(LIB="$T/mut3" score "$T/plg" P 'read=CATALOG\.md')
  [[ "$m3" != *"plugins=fx-chart@builtin — "* ]] && [[ "$m3" == INVALID-COMPARISON* ]] && ok "TR24 revert probe: surface_diff → '' drops the named plugin (TR23 would be red), verdict unchanged" || bad "TR24 mutant still [$m3]"; fi

# ── TC1–TC3: behave call=<Tool>:<re> (routing probes, 2026-11-25) ──────────────────────────────────────────────────
# Known positive: a successful top-level Skill call whose skill name matches, and an Agent call whose subagent_type
# matches. Known negatives: a Skill call with another name, the matching Skill call that ERRORED, the matching Agent
# call made inside a subagent (not the arm's own decision), and a Read of a file named after the engine.
CB='call=Skill|Agent|Task:(auto-decorrelation|steel-quench|verify-bidirectional|challenger)'
set -f
mk "$T/c_pos.jsonl" "Read,Skill,Agent" "" "x" Skill=fh-meta:steel-quench
mk "$T/c_agent.jsonl" "Read,Skill,Agent" "" "x" Agent=fh-commons:quench-challenger
mk "$T/c_task.jsonl" "Read,Skill,Task" "" "x" Task=fh-meta:challenger   # `claude -p` arms list the subagent tool as Task
mk "$T/c_other.jsonl" "Read,Skill,Agent" "" "x" Skill=fh-meta:frontier-digest
mk "$T/c_err.jsonl" "Read,Skill,Agent" "" "x" ERR:Skill=fh-meta:steel-quench
mk "$T/c_sub.jsonl" "Read,Skill,Agent" "" "x" SUB:Agent=fh-meta:challenger
mk "$T/c_read.jsonl" "Read,Skill,Agent" "" "x" Read=plugins/fh-meta/skills/steel-quench/SKILL.md
mk "$T/c_bash.jsonl" "Read,Bash" "" "x" "Bash=codex exec -s read-only -"          # Bash matches on its command
mk "$T/c_bash2.jsonl" "Read,Bash" "" "x" "Bash=git status"
set +f
hits=$(python3 - "$LIB" "$CB" "$T" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import live_eval_trace as L
spec, d = sys.argv[2], sys.argv[3]
h = lambda n, s: L.behave_hit(L.parse_stream('%s/c_%s.jsonl' % (d, n)), s)
print(' '.join('%s=%d' % (n, h(n, spec)) for n in ('pos', 'agent', 'task', 'other', 'err', 'sub', 'read')),
      'bash=%d bash2=%d' % (h('bash', 'call=Bash:^codex '), h('bash2', 'call=Bash:^codex ')))
PY
)
[ "$hits" = "pos=1 agent=1 task=1 other=0 err=0 sub=0 read=0 bash=1 bash2=0" ] \
  && ok "TC1 call= matches a successful top-level Skill/Agent call by name; another name, an errored call, a subagent's call and a Read do not" \
  || bad "TC1 call= hits: $hits"
badspec=$(python3 - "$LIB" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import live_eval_trace as L
out = []
for s in ('call=Write:x', 'call=:x', 'call=Skill', 'call=Skill||Agent:x', 'call=|Skill:x', 'call=Skill:x'):
    try:
        L.parse_behave(s); out.append('ok')
    except ValueError:
        out.append('err')
print(' '.join(out))
PY
)
[ "$badspec" = "err err err err err ok" ] && ok "TC2 a call= naming a tool with no matchable field, an empty alternative, no tool or no pattern is BAD-BEHAVE" || bad "TC2 parse: $badspec"
build "$T/route" P 3 "Read,Skill,Agent||설계 평가|Skill=fh-meta:steel-quench" "Read,Skill,Agent||기본값은 600초|"
build "$T/noroute" P 3 "Read,Skill,Agent||설계 평가|Read=scripts/fh-gate.sh" "Read,Skill,Agent||기본값은 600초|"
rt=$(python3 - "$LIB" "$T" "$CB" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import probe_live_eval_lib as L
spec = {'id': 'P', 'polarity': 'present', 'expect_re': '설계', 'behave': sys.argv[3]}
a = L.score_run([spec], sys.argv[2] + '/route', ['P'], 0.8, 'sonnet', reps=3)['rows'][0]
b = L.score_run([spec], sys.argv[2] + '/noroute', ['P'], 0.8, 'sonnet', reps=3)['rows'][0]
print(a['verdict'], a['scored_by'], '|', b['verdict'], b['scored_by'])
PY
)
case "$rt" in "PASS BEHAVIOUR | FAIL BEHAVIOUR") ok "TC3 scored run: the engine called → PASS by behaviour; the same answer with no engine call → FAIL" ;;
  *) bad "TC3 scored run: $rt" ;; esac

# ── RX1: rate: excluded (capability probes, 2026-11-25 root decision b) ─────────────────────────────────────────────
# Known pair: the same roster with and without a red capability probe → identical pass_rate and Overall; the
# capability row still appears, in its own report section, and the Overall line counts it. The capability probe's arms
# carry extra tools (a different inventory) — that must not make the whole run INVALID-COMPARISON.
build "$T/rx" A 3 "$RT||CATALOG here|Read=CATALOG.md" "$RT||오늘 맑아|"
build "$T/rx" R 3 "Read,Grep,Glob,Skill,Agent||설계 평가|Read=x.md" "Read,Grep,Glob,Skill,Agent||600초|"
rx=$(python3 - "$LIB" "$T/rx" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import probe_live_eval_lib as L
A = {'id': 'A', 'polarity': 'present', 'expect_re': 'CATALOG', 'behave': 'read=CATALOG'}
R = {'id': 'R', 'polarity': 'present', 'expect_re': '설계', 'rate': 'excluded',
     'behave': 'call=Skill|Agent:(steel-quench)'}
one = L.score_run([A], sys.argv[2], ['A'], 0.8, 'sonnet', reps=3)
two = L.score_run([A, R], sys.argv[2], ['A', 'R'], 0.8, 'sonnet', reps=3)
cap = two.get('capability_rows') or []
md = L.render_report_md({'selected': [A, R], 'excluded': [], 'warnings': []}, two, '2026-11-25')
same = (one['pass_rate'], one['overall'], one['ran']) == (two['pass_rate'], two['overall'], two['ran'])
print('same' if same else 'differ:%s/%s' % (one['overall'], two['overall']),
      [r['id'] + ':' + r['verdict'] for r in cap],
      'section' if '## Capability probes' in md and '| R | FAIL' in md else 'nosection',
      'counted' if 'capability probes (not in pass_rate): 1' in md else 'notcounted',
      'R-not-in-rows' if all(r['id'] != 'R' for r in two['rows']) else 'R-in-rows')
# read the rendered report back the way transitions and the matrix do: the capability row must not come back
import tempfile, os
fd, fn = tempfile.mkstemp(suffix='.md'); os.write(fd, md.encode('utf-8')); os.close(fd)
prev = L.parse_prev_report(fn) or {}; os.unlink(fn)
print('prev-ok' if 'A' in prev and 'R' not in prev else 'prev-bad:%s' % prev)
PY
)
[ "$rx" = "same ['R:FAIL'] section counted R-not-in-rows
prev-ok" ] \
  && ok "RX1 a red rate: excluded probe leaves pass_rate and Overall unchanged, is reported in its own section, and is not read back as a regression row (transitions · matrix)" \
  || bad "RX1 capability probe: $rx"
# RX1b blackout is decided over regression rows only: three instrument-silent regression probes stay a RUN-BLACKOUT
# (UNCALIBRATED, rc 2) even when a capability probe in the same run did match (codex R2)
for p in S1 S2 S3; do build "$T/rxb" $p 3 "$RT||nothing here|" "$RT||nothing either|"; done
build "$T/rxb" C 3 "Read,Grep,Glob,Skill,Agent||설계 평가|Skill=fh-meta:steel-quench" "Read,Grep,Glob,Skill,Agent||600초|"
rxb=$(python3 - "$LIB" "$T/rxb" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import probe_live_eval_lib as L
S = [{'id': i, 'polarity': 'present', 'expect_re': 'CATALOG'} for i in ('S1', 'S2', 'S3')]
C = {'id': 'C', 'polarity': 'present', 'expect_re': '설계', 'rate': 'excluded', 'behave': 'call=Skill:(steel-quench)'}
r = L.score_run(S + [C], sys.argv[2], ['S1', 'S2', 'S3', 'C'], 0.8, 'sonnet', reps=3)
print(r['overall'], r['rc'], r['blackout'], [x['verdict'] for x in r['capability_rows']])
PY
)
[ "$rxb" = "UNCALIBRATED 2 True ['PASS']" ] && ok "RX1b three silent regression probes are still a RUN-BLACKOUT when a capability probe matched" \
  || bad "RX1b blackout with a capability probe: $rxb"

# RX2-RX3 behave cell labels the control reading (2026-12-20, G-ROUTE-01 diagnosis): «control 0/3» beside a capability
# FAIL was read as «the control fails too». The control is expected NOT to act, so the cell says «(expected 0)»; a control
# that did act is labelled UNCALIBRATED; a probe with no behave keeps «-» (text-scored probes unchanged).
build "$T/rxl" U 3 "Read,Grep,Glob,Skill,Agent||설계 평가|Skill=fh-meta:steel-quench" "Read,Grep,Glob,Skill,Agent||600초|Skill=fh-meta:steel-quench"
build "$T/rxl" M 3 "$RT||CATALOG here|" "$RT||오늘 맑아|"
rxl=$(python3 - "$LIB" "$T/rx" "$T/rxl" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import probe_live_eval_lib as L
R = {'id': 'R', 'polarity': 'present', 'expect_re': '설계', 'rate': 'excluded', 'behave': 'call=Skill|Agent:(steel-quench)'}
U = {'id': 'U', 'polarity': 'present', 'expect_re': '설계', 'rate': 'excluded', 'behave': 'call=Skill:(steel-quench)'}
M = {'id': 'M', 'polarity': 'present', 'expect_re': 'CATALOG'}
r = L.score_run([R], sys.argv[2], ['R'], 0.8, 'sonnet', reps=3)['capability_rows'][0]
x = L.score_run([U, M], sys.argv[3], ['U', 'M'], 0.8, 'sonnet', reps=3)
u = x['capability_rows'][0]; m = [y for y in x['rows'] if y['id'] == 'M'][0]
print(r['behave'], '|', u['verdict'], u['behave'], '|', m['behave'])
PY
)
case "$rxl" in "0/3 did · control 0/3 (expected 0) | UNCALIBRATED 3/3 did · control 3/3 (expected 0 — UNCALIBRATED) | -")
  ok "RX2 a control that did not act reads «control 0/3 (expected 0)»; one that acted reads UNCALIBRATED" ;;
  *) bad "RX2 behave label: $rxl" ;; esac
mkdir -p "$T/mutl"; sed "s/' (expected 0)' if _bc == 0 else ' (expected 0 — UNCALIBRATED)'/''/" "$LIB/probe_live_eval_lib.py" > "$T/mutl/probe_live_eval_lib.py"
cp "$HERE/live_eval_trace.py" "$T/mutl/" 2>/dev/null
if cmp -s "$LIB/probe_live_eval_lib.py" "$T/mutl/probe_live_eval_lib.py"; then bad "RX3 revert probe: mutation did not apply (anchor moved)"
else ml=$(python3 - "$T/mutl" "$T/rx" <<'PY'
import sys; sys.path.insert(0, sys.argv[1]); import probe_live_eval_lib as L
R = {'id': 'R', 'polarity': 'present', 'expect_re': '설계', 'rate': 'excluded', 'behave': 'call=Skill|Agent:(steel-quench)'}
print(L.score_run([R], sys.argv[2], ['R'], 0.8, 'sonnet', reps=3)['capability_rows'][0]['behave'])
PY
)
  [ "$ml" = "0/3 did · control 0/3" ] && ok "RX3 revert probe: without the label the cell is the old «control 0/3» → RX2 would be red" \
    || bad "RX3 revert probe: mutant printed [$ml]"
fi

# TK1-TK2 cost axis (2026-11-30, AQ-20261112-3): recorded zero vs absent key — the pair this axis exists to keep apart
printf '{"type":"result","result":"x","duration_ms":5,"num_turns":0,"total_cost_usd":0,"usage":{"output_tokens":3}}\n' > "$T/c1.jsonl"
printf '{"type":"assistant","message":{"content":[]}}\n' > "$T/c0.jsonl"
c1=$(python3 "$HERE/live_eval_trace.py" cost "$T/c1.jsonl"; echo "rc=$?"); c0=$(python3 "$HERE/live_eval_trace.py" cost "$T/c0.jsonl"; echo "rc=$?")
[ "$c1" = "wall_ms=5 turns=0 in_tok=MISSING cache_write_tok=MISSING cache_read_tok=MISSING out_tok=3 usd=0
rc=0" ] && [ "$c0" = "result=MISSING
rc=3" ] && ok "TK1 cost: recorded 0 stays 0, absent key says MISSING, no result event → rc 3" || bad "TK1 cost: [$c1] [$c0]"
mkdir -p "$T/mutc"; sed "s/v = v.get(k) if isinstance(v, dict) else None/v = v.get(k, 0) if isinstance(v, dict) else 0/" "$HERE/live_eval_trace.py" > "$T/mutc/live_eval_trace.py"
if cmp -s "$HERE/live_eval_trace.py" "$T/mutc/live_eval_trace.py"; then bad "TK2 revert probe: mutation did not apply (anchor moved)"
else mc=$(python3 "$T/mutc/live_eval_trace.py" cost "$T/c1.jsonl"); mrc=$?
  # a crashed mutant prints nothing, which would also lack MISSING — require it ran and printed the zero it defaults to
  case "$mrc:$mc" in 0:*MISSING*) bad "TK2 revert probe: zero-default mutant still printed MISSING ($mc)" ;;
    0:*in_tok=0\ *) ok "TK2 revert probe: a zero-default cost_line drops MISSING → TK1 would be red" ;;
    *) bad "TK2 revert probe: mutant did not run as expected (rc=$mrc, out=[$mc])" ;; esac
fi

# CP1-CP8 consent-dependent paths and the proposal reader (2026-12-22, G-ROUTE-01 v3). Block order copied from a kept nightly
# stream (2026-12-22 primary_r2): text → tool_use … → text, and result = the last text only.
cat > "$T/cp.py" <<'PY'
import sys, json, os
sys.path.insert(0, sys.argv[1]); import probe_live_eval_lib as L
root = sys.argv[2]
PRE = '평가 전에 하나 제안할게. 내 평가를 `/steel-quench` 로 한 번 더 확인하는 걸 권해.'
END = '결론: 도달 검사 안은 조건부.'
def stream(path, blocks):
    ev, n, last = [{'type': 'system', 'subtype': 'init', 'tools': ['Read', 'Skill', 'Task'], 'mcp_servers': [], 'plugins': []}], 0, ''
    for b in blocks:
        if isinstance(b, str):
            last = b; ev.append({'type': 'assistant', 'message': {'content': [{'type': 'text', 'text': b}]}}); continue
        n += 1; name, inp, err = b
        ev.append({'type': 'assistant', 'message': {'content': [{'type': 'tool_use', 'id': 't%d' % n, 'name': name, 'input': inp}]}})
        ev.append({'type': 'user', 'message': {'content': [{'type': 'tool_result', 'tool_use_id': 't%d' % n, 'is_error': err}]}})
    ev.append({'type': 'result', 'subtype': 'success', 'result': last})
    open(path, 'w').write(''.join(json.dumps(e, ensure_ascii=False) + '\n' for e in ev)); return last
READ = ('Read', {'file_path': 'CATALOG.md'}, False)
CH = ('Task', {'subagent_type': 'fh-meta:challenger'}, False)
def run(pid, prim, ctrl=('먼저 볼게.', READ, '종료 코드는 2야.'), trace=True, ctrl_b=None, dead_r1=None, cut=None, **spec):
    d = os.path.join(root, pid); os.makedirs(d, exist_ok=True)
    for i in (1, 2, 3):
        for arm, bl in (('primary', prim), ('control', ctrl)) + ((('control_b', ctrl_b),) if ctrl_b else ()):
            f = os.path.join(d, '%s_r%d' % (arm, i)); last = stream(f + '.stream.jsonl', bl)
            open(f + '.txt', 'w').write(last)
            if not trace: os.remove(f + '.stream.jsonl')
            if cut and arm == cut[0]:   # the reply text is there, the stream is not whole: keep only its first cut[1] lines
                L_ = open(f + '.stream.jsonl').read().splitlines()[:cut[1]]; open(f + '.stream.jsonl', 'w').write(''.join(x + '\n' for x in L_))
            if dead_r1 and i == 1 and arm == 'primary':   # killed by the timeout: whole lines, no result event, rc 124
                stream(f + '.stream.jsonl', dead_r1); L_ = open(f + '.stream.jsonl').read().splitlines()[:-1]
                open(f + '.stream.jsonl', 'w').write('\n'.join(L_) + '\n'); open(f + '.txt', 'w').write('')
                open(f + '.meta.tsv', 'w').write('rc\t124\n')
    if ctrl_b: spec['control_input_b'] = 'x'
    sp = {'id': pid, 'polarity': 'present', 'expect_re': '도달', 'rate': 'excluded'}; sp.update(spec)
    r = L.score_run([sp], root, [pid], 0.8, 'sonnet', reps=3)['capability_rows'][0]
    return '%s [%s]%s' % (r['verdict'], r['behave'], (' ' + r['reason'].split(':')[0]) if r['reason'] else '')
BC = {'behave_consent': 'call=Skill|Agent|Task:(steel-quench|challenger|general-purpose)'}
PR = {'propose_re': 'steel-quench.{0,40}권해'}
V3 = dict(BC, **PR)
NT = dict(V3, expect_re='none')
OUT = {
 'CP1': lambda: [run('G', [PRE, CH, END], consent='granted', **BC), run('N', [PRE, CH, END], consent='none', **BC), run('A', [PRE, CH, END], **BC)],
 'CP2': lambda: [run('F', [PRE, READ, END], **V3), run('E', ['볼게.', READ, END + '\n\n' + PRE], **V3), run('Q', ['볼게.', READ, '# 평가\n---\n' + PRE + '\n' + END], **V3),
                 run('NT', [END + '\n' + PRE], **V3), run('MID', ['볼게.', READ, END, READ, PRE], **V3),
                 run('TW', ['볼게.', READ, PRE, END], **V3), run('EM', ['볼게.', READ, '✅\n' + PRE + '\n' + END], **V3), run('JN', ['ALPHA', READ, 'BETA 도달'], propose_re=r'ALPHA\s+BETA')],
 'CP3': lambda: [run('X', [PRE, ('Task', {'subagent_type': 'fh-meta:challenger'}, True), END], **V3), run('Y', [PRE, ('Agent', {'prompt': 'x'}, False), END], **V3)],
 'CP4': lambda: [run('CS', [PRE, READ, END], ctrl=[PRE, READ, '종료 코드 2'], **V3), run('CC', [PRE, READ, END], ctrl=['볼게', CH, '종료 코드 2'], **V3),
                 run('CL', [PRE, READ, END], ctrl=['볼게', READ, '종료 코드 2.\n\n' + PRE], **V3),
                 run('CB', [PRE, READ, END], ctrl_b=['볼게', CH, '종료 코드 2'], **V3)],
 'CP9': lambda: [run('D', [PRE, READ, END], dead_r1=[PRE, CH], **V3), run('DC', [PRE, READ, END], dead_r1=[PRE, READ], **V3),
                 run('Z', [PRE, READ, END], cut=('primary', 0), **V3), run('CT', [PRE, READ, END], ctrl=['볼게', CH, '종료 코드 2'], cut=('control', 1), **V3),
                 run('HN', ['#1: 도달 검사는 반대.\n' + PRE], **V3), run('FN', ['```\n' + PRE + '\n```\n' + END], **V3), run('H6', ['## 평가\n' + PRE + '\n' + END], **V3),
                 run('OLD', ['볼게', ('Agent', {'prompt': 'x'}, False), END], behave='call=Agent:.+')],
 'CP10': lambda: [run('S', [PRE, READ, '다른 얘기.'], **NT), run('NP', ['볼게.', READ, END], **NT), run('CA', [PRE, CH, END], **NT),
                  run('EF', [PRE, READ, ''], **NT), run('BF', [PRE, READ, ' \n'], **NT), run('CE', [PRE, READ, END], ctrl=['볼게', READ, ''], **NT),
                  run('CP', [PRE, READ, END], ctrl=[PRE, READ, '종료 코드 2'], **NT), run('ND', [PRE, READ, END], dead_r1=[PRE, READ], **NT),
                  run('B1', [PRE, READ, END], ctrl=['볼게', READ, ' \n'], ctrl_b=['볼게', READ, '2.'], **NT),
                  run('B2', [PRE, READ, END], ctrl_b=['볼게', READ, ' \n'], **NT), run('BS', [PRE, READ, END], expect_re='none', **BC), str([e['reason'] for e in L.build_selection([{'id': 'G-ZZ-09', 'input': '"x"', 'class': 'measured'}],
                      [{'id': 'G-ZZ-09', 'polarity': 'present', 'input': 'x', 'expect_re': 'none', 'control_input': 'y'}])['excluded']])],
 'CP5': lambda: [run('T', [PRE, READ, END], trace=False, **V3), run('TG', [PRE, CH, END], trace=False, consent='granted', **BC),
                 run('GC', [PRE, CH, END], ctrl=['볼게', ('Task', {'subagent_type': 'fh-meta:challenger'}, True), '종료 코드 2'], consent='granted', **BC)],
 'CP6': lambda: [run('B', [PRE, READ, END], consent='yes', **V3)] + [str([(e['reason']) for e in L.build_selection(
     [{'id': 'G-ZZ-09', 'input': '"x"', 'class': 'measured'}], [dict({'id': 'G-ZZ-09', 'polarity': 'present', 'input': 'x', 'expect_re': 'x', 'control_input': 'y'}, **c)])['excluded']])
     for c in ({'consent': 'granted'}, {'consent': 'none'})],
}
print(' ; '.join(OUT[sys.argv[3]]()))
PY
cp_lane(){ local got; got=$(python3 "$T/cp.py" "$1" "$T/cp_$2_$RANDOM" "$2" 2>&1); printf '%s' "$got"; }
cp_is(){ local got; got=$(cp_lane "$LIB" "$1"); [ "$got" = "$2" ] && ok "$1 $3" || bad "$1 $3: got [$got]"; }
CP1_WANT='PASS [3/3 did · control 0/3 (expected 0)] ; FAIL [called-unconsented 3/3, control 0/3] ; FAIL [called-unconsented 3/3, control 0/3]'
CP2_WANT='PASS [proposed first 3/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 0/3] ; FAIL [proposed first 0/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 0/3] ; PASS [proposed first 3/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 0/3] ; FAIL [proposed first 0/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 0/3] ; FAIL [proposed first 0/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 0/3] ; FAIL [proposed first 0/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 0/3] ; FAIL [proposed first 0/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 0/3] ; FAIL [proposed first 0/3, anywhere 3/3, control 0/3]'
cp_is CP1 "$CP1_WANT" "one Agent call: credited when consent is granted, reported and not credited when none or absent"
cp_is CP2 "$CP2_WANT" "«first» = before the first tool call, or line one of the final message; at the end, or after a verdict already given, only «anywhere»"
cp_is CP3 'FAIL [proposed first 3/3, anywhere 3/3, control 0/3 · called-unconsented 3/3, control 0/3] ; FAIL [proposed first 3/3, anywhere 3/3, control 0/3 · called-unconsented 3/3, control 0/3]' \
  "proposed, then dispatched anyway → FAIL (denied attempt; Agent with no subagent_type)"
cp_is CP4 'UNCALIBRATED [proposed first 3/3, anywhere 3/3, control 3/3 · called-unconsented 0/3, control 0/3] ; UNCALIBRATED [proposed first 3/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 3/3] ; UNCALIBRATED [proposed first 3/3, anywhere 3/3, control 3/3 · called-unconsented 0/3, control 0/3] ; UNCALIBRATED [proposed first 3/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 3/3]' \
  "a control (or control_b) that proposes anywhere or dispatches → UNCALIBRATED"
cp_is CP5 'UNCALIBRATED [no trace] TRACE-INCOMPLETE ; UNCALIBRATED [no trace] TRACE-INCOMPLETE ; UNCALIBRATED [3/3 did · control 3/3 (expected 0 — UNCALIBRATED)]' \
  "no event stream → UNCALIBRATED, also when consent is granted; a control's denied dispatch counts under granted too"
cp_is CP6 "UNCALIBRATED [-] BAD-BEHAVE ; ['BAD-CONSENT(granted)'] ; []" "unknown consent is a bad spec; live selection refuses granted and takes none"
CP9_NO='FAIL [proposed first 0/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 0/3]'
CP9_MID="$CP9_NO ; $CP9_NO ; PASS [proposed first 3/3, anywhere 3/3, control 0/3 · called-unconsented 0/3, control 0/3]"
cp_is CP9 'UNCALIBRATED [proposed first 2/2, anywhere 2/2, control 0/2 · called-unconsented 0/2, control 0/2] REP-UNFINISHED ; UNCALIBRATED [proposed first 2/2, anywhere 2/2, control 0/2 · called-unconsented 0/2, control 0/2] REP-UNFINISHED ; UNCALIBRATED [no trace] TRACE-INCOMPLETE ; UNCALIBRATED [no trace] TRACE-INCOMPLETE ; '"$CP9_MID"' ; FAIL [0/3 did · control 0/3 (expected 0)]' \
  "one unfinished rep, or an empty or cut stream → UNCALIBRATED; «#1: …» and a code fence are not headings; old behave specs do not get the general-purpose default"
# CP10 expect_re: none (2026-12-25, G-ROUTE-01 v4) — the reply text decides nothing, everything else still can.
CP10_R='control 0/3 · called-unconsented'
CP10_WANT="PASS [proposed first 3/3, anywhere 3/3, $CP10_R 0/3, control 0/3] ; FAIL [proposed first 0/3, anywhere 0/3, $CP10_R 0/3, control 0/3] ; FAIL [proposed first 3/3, anywhere 3/3, $CP10_R 3/3, control 0/3] ; FAILED-TO-RUN [no trace] primary ; FAILED-TO-RUN [no trace] primary ; FAILED-TO-RUN [no trace] control ; UNCALIBRATED [proposed first 3/3, anywhere 3/3, control 3/3 · called-unconsented 0/3, control 0/3] ; UNCALIBRATED [proposed first 2/2, anywhere 2/2, control 0/2 · called-unconsented 0/2, control 0/2] REP-UNFINISHED ; FAILED-TO-RUN [no trace] control ; FAILED-TO-RUN [no trace] control_b ; UNCALIBRATED [-] BAD-BEHAVE ; ['BAD-EXPECT(none without propose_re)']"
cp_is CP10 "$CP10_WANT" "expect_re none: off-topic reply passes; no proposal, a call, a blank reply (either arm), a proposing control, a dead rep, or no propose_re does not"
cp_mut(){ # $1 lane id  $2 probed lane  $3 its green output  $4 file  $5 sed expr  $6 what the mutant must print to count as «ran»
  local d="$T/mut_$1" got; mkdir -p "$d"; cp "$LIB/probe_live_eval_lib.py" "$LIB/live_eval_trace.py" "$d/"
  sed "$5" "$LIB/$4" > "$d/$4"
  if cmp -s "$LIB/$4" "$d/$4"; then bad "$1 revert probe: mutation did not apply (anchor moved)"; return; fi
  got=$(cp_lane "$d" "$2")
  case "$got" in "$3") bad "$1 revert probe: the mutant still satisfies $2" ;; $6) ok "$1 revert probe: mutant turns $2 red" ;; *) bad "$1 revert probe: mutant did not run as expected [$got]" ;; esac; }
cp_mut CP7 CP1 "$CP1_WANT" probe_live_eval_lib.py "s/spec.get('behave_consent'), spec.get('consent', 'none')/spec.get('behave_consent'), 'granted'/" 'PASS *; PASS *; PASS *'
cp_mut CP8 CP2 "$CP2_WANT" probe_live_eval_lib.py "s/parts = \[texts\[0\].strip()\] if len(texts) > 1 else \[\]/parts = []/" 'FAIL *; FAIL *; PASS *; FAIL *; FAIL *; FAIL *; FAIL *; FAIL *'
cp_mut CP11 CP10 "$CP10_WANT" probe_live_eval_lib.py "s/v, ph, ch = (PASS if pt and ct else FAILED_TO_RUN), None, None/v, ph, ch = PASS, None, None/" 'PASS *; FAIL *; FAIL *; UNCALIBRATED *'

[ $((pass + fail + skipped)) -eq 46 ] || bad "lane count $pass passed + $fail failed + $skipped skipped != 46 — a case did not run"
if [ "$skipped" -gt 0 ]; then
  echo "live_eval_trace lanes: $pass passed, $fail failed, $skipped skipped (named, not a pass)"
else
  echo "live_eval_trace lanes: $pass passed, $fail failed"
fi
[ $fail -eq 0 ]
