#!/usr/bin/env bash
# test_subagent_tally_hook_lanes.sh — known-pair lanes for scripts/subagent_tally_hook.sh.
#
# WHAT IS PINNED: SubagentStop fires for dispatched agents AND for Claude Code's internal agents.
# Fixture shapes below are the MEASURED payloads (claude 2.1.282 headless, 2026-09-25), trimmed to
# the fields that matter:
#   dispatch, subagent_type=Explore      → agent_type "Explore"
#   dispatch, subagent_type omitted      → agent_type "general-purpose"
#   /compact (internal, PreCompact fired) → agent_type ""
# The tally must count the first two and skip the third — and must COUNT on every doubtful input
# (absent field · non-JSON · empty stdin), because under-counting a real dispatch is the silent
# fail-open ④-e exists to close.
#
# REVERT PROBE: the old inline hook (date-only append) is replayed against the internal-agent
# fixture and MUST count it. If it ever stops counting, the lane pair is no longer measuring the
# defect it was written for.
#
# Exit 0 = discriminates · 1 = would mis-tally.
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUBJ="$SCRIPT_DIR/subagent_tally_hook.sh"
FAILED=0; PASS=0
chk() { if [ "$1" -eq 0 ]; then PASS=$((PASS+1)); echo "  ✅ $2"; else FAILED=1; echo "  ❌ $2"; fi; }
[ -f "$SUBJ" ] || { echo "FAIL  subject $SUBJ missing"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "SKIP  python3 absent — the discriminator cannot run here (the hook then COUNTS everything, the safe direction). Not a pass."; exit 0; }

T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# 🟥 «today» is read around EACH hook call, not once for the whole lane. The hook reads `date` itself on
#    every call, so a lane that fixed the day at the top went red from the first call after midnight UTC
#    (main 772d6a16, CI 2026-12-27 00:00:13). pre() reads the day just BEFORE a call; day_re accepts that
#    day or the day read AFTER the call — the same value unless the day turned during the call, so a hook
#    that writes yesterday, tomorrow or a date with anything appended is still red. Named residual: during
#    a call that straddles the turn, a wrong day equal to the other side of it passes — two reads of the
#    clock cannot tell that from a correct write. The window is pre() → cnt: for the open-stdin and trickle
#    lanes it also holds the producer's remaining sleep (up to 8 s), not only the hook's run (codex R3).
D0=""
pre() { D0=$(date +%Y-%m-%d); }
day_re() { printf '(%s|%s)' "$D0" "$(date +%Y-%m-%d)"; }
# cnt: how many «today» lines $1 holds; a line that is not exactly one of those days prints OTHER_LINES:<n>
#      instead, so a «→ 0» lane cannot pass a hook that wrote yesterday or a date with text appended.
cnt() {
  [ -f "$1" ] || { echo 0; return; }
  # NUL → '@' first: BSD grep ends a line at a NUL even with -a, so «DATE\0junk» would match ^DATE$ (codex R2)
  local n all; n=$(tr '\0' '@' < "$1" | grep -cE "^$(day_re)\$"); all=$(tr '\0' '@' < "$1" | grep -c '')
  if [ "$n" = "$all" ]; then echo "$n"; else echo "OTHER_LINES:$((all - n))"; fi
}
run() {  # $1 = stdin payload ; echoes today's tally count after one invocation on a fresh file
  local f="$T/tally.$RANDOM$RANDOM"
  pre; printf '%s' "$1" | FH_TALLY_FILE="$f" bash "$SUBJ" >/dev/null 2>&1 || { echo RC_NONZERO; return; }
  cnt "$f"
}
P_EXPLORE='{"session_id":"s1","hook_event_name":"SubagentStop","agent_id":"a1","agent_type":"Explore"}'
P_GENERAL='{"session_id":"s1","hook_event_name":"SubagentStop","agent_id":"a2","agent_type":"general-purpose"}'
P_INTERNAL='{"session_id":"s1","hook_event_name":"SubagentStop","agent_id":"a3","agent_type":""}'
P_NOFIELD='{"session_id":"s1","hook_event_name":"SubagentStop","agent_id":"a4"}'

echo "── known-positive: dispatched agents are counted"
[ "$(run "$P_EXPLORE")" = 1 ] ; chk $? "agent_type Explore → counted"
[ "$(run "$P_GENERAL")" = 1 ] ; chk $? "subagent_type omitted (general-purpose) → counted"
echo "── known-negative: the internal agent is skipped"
[ "$(run "$P_INTERNAL")" = 0 ] ; chk $? "agent_type \"\" (compaction) → NOT counted"
echo "── every doubt counts (under-count is the silent direction)"
[ "$(run "$P_NOFIELD")" = 1 ] ; chk $? "agent_type absent (older CLI) → counted"
[ "$(run 'not json {')" = 1 ] ; chk $? "non-JSON stdin → counted"
[ "$(run '')" = 1 ]           ; chk $? "empty stdin → counted"
[ "$(run '[1,2]')" = 1 ]      ; chk $? "JSON but not an object → counted"
[ "$(run '{"agent_type":null}')" = 1 ] ; chk $? "agent_type null (not the empty string) → counted"

echo "── tally line format unchanged (④-e matches ^DATE\$ exactly)"
f="$T/fmt"; pre; printf '%s' "$P_EXPLORE" | FH_TALLY_FILE="$f" bash "$SUBJ"
[ "$(cnt "$f")" = 1 ] ; chk $? "the tally line is the bare date, nothing appended"
pre; printf '%s' "$P_INTERNAL" | FH_TALLY_FILE="$f" bash "$SUBJ"
grep -qE "^$(day_re)$(printf '\tinternal\t-\ts1')" "$f.detail" ; chk $? "the skipped internal agent is still RECORDED in the side file (attributable, not vanished)"

echo "── rc"
out=$(printf 'garbage' | FH_TALLY_FILE=/nonexistent-dir/x/y bash "$SUBJ" 2>&1); rc=$?
[ "$rc" -eq 0 ] ; chk $? "unwritable tally path → still exit 0 (a hook must never block a subagent)"

echo "── revert probe: the OLD inline body counts the internal agent (control)"
old() { printf '%s\n' "$(date +%Y-%m-%d)" >> "$1"; }
f="$T/old"; pre; printf '%s' "$P_INTERNAL" | old "$f"
[ "$(cnt "$f")" = 1 ] ; chk $? "control alive: date-only append DOES count compaction — the defect this lane exists for"

# 🟥 millisecond timer — whole-second `date +%s` rounds a 3.2 s run up to 4 or 5 across a second boundary,
#    and under full-selfcheck load that alone turned the deadline lane red (2026-09-26, 607/608). perl is on
#    every macOS/Linux runner this repo supports; missing perl → 99999 (loud red, never a silent pass).
now_ms() { perl -MTime::HiRes=time -e 'printf "%d", time*1000' 2>/dev/null || echo 0; }
echo "── stdin never closed (the caller keeps the pipe open) → still counts, within the limit"
f="$T/open"; pre
# 🟥 time the HOOK only — timing the whole pipeline also waits for the producer's `sleep`.
( sleep 5 ) | { s0=$(now_ms); FH_TALLY_FILE="$f" bash "$SUBJ"; s1=$(now_ms); [ "$s0" -gt 0 ] && [ "$s1" -gt 0 ] && echo $(( s1 - s0 )) > "$f.dur" || echo 99999 > "$f.dur"; }
dur=$(cat "$f.dur" 2>/dev/null || echo 99999)
[ "$(cnt "$f")" = 1 ] ; chk $? "open, silent stdin → counted (a bare \`cat\` blocked here until the hook was killed)"
[ "$dur" -le 4000 ] ; chk $? "and the hook returned by its read limit, not at the caller's EOF (${dur} ms)"
f="$T/open2"; pre; ( printf '%s' "$P_INTERNAL"; sleep 5 ) | FH_TALLY_FILE="$f" bash "$SUBJ"
[ "$(cnt "$f")" = 0 ] ; chk $? "payload delivered but pipe left open → still classified (internal skipped)"

f="$T/nul"; pre; printf '%s\0 ' "$P_INTERNAL" | FH_TALLY_FILE="$f" bash "$SUBJ"
[ "$(cnt "$f")" = 1 ] ; chk $? "raw NUL after an internal payload → counted (OUTCOME lane: json rejects NUL — the bash reader that turned it into whitespace is gone; codex 2026-09-25)"
f="$T/big"; pre; { printf '{"agent_type":"","pad":"'; head -c 9000000 /dev/zero | tr '\0' x; printf '"}'; } | { s0=$(now_ms); FH_TALLY_FILE="$f" bash "$SUBJ"; s1=$(now_ms); [ "$s0" -gt 0 ] && [ "$s1" -gt 0 ] && echo $(( s1 - s0 )) > "$f.dur" || echo 99999 > "$f.dur"; }; e=$(cat "$f.dur" 2>/dev/null || echo 99999)
[ "$(cnt "$f")" = 1 ] ; chk $? "payload over the 8 MiB cap → truncated → DOUBT → counted"
[ "$e" -le 8000 ] ; chk $? "and the cap bounds the read time (${e} ms)"

# 🟥 time the HOOK only (see the «stdin never closed» lane above) — CI runners ignore SIGPIPE, so the
#    producer keeps sleeping after the hook exits and a whole-pipeline timer read 8 s there (4 s on macOS).
f="$T/trickle"; pre; ( for i in 1 2 3 4 5 6 7 8; do printf ' '; sleep 1; done; printf '%s' "$P_INTERNAL" ) | { s0=$(now_ms); FH_TALLY_FILE="$f" bash "$SUBJ"; s1=$(now_ms); [ "$s0" -gt 0 ] && [ "$s1" -gt 0 ] && echo $(( s1 - s0 )) > "$f.dur" || echo 99999 > "$f.dur"; }; e=$(cat "$f.dur" 2>/dev/null || echo 99999)
[ "$(cnt "$f")" = 1 ] ; chk $? "slow trickle (1 byte/s, never idle 2 s) → deadline cuts it → counted"
[ "$e" -le 4500 ] ; chk $? "and the deadline lands inside the settings.json hook timeout (5 s) with margin (${e} ms — a 5 s deadline raced the kill, which lands BEFORE the append)"

echo "── wiring: EXECUTE the shipped template command (a grep for the path matched the _readme text)"
TPL="$SCRIPT_DIR/../templates/subagent-tally-hook.json"
CMD=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["hooks"]["SubagentStop"][0]["hooks"][0]["command"])' "$TPL" 2>/dev/null)
[ -n "$CMD" ] ; chk $? "template command extracted from hooks.SubagentStop[0].hooks[0].command"
tpl_run() {  # $1 = hub dir · $2 = payload → today's count in that hub's tally
  pre; printf '%s' "$2" | CLAUDE_PROJECT_DIR="$1" bash -c "$CMD" >/dev/null 2>&1
  cnt "$1/tracks/_meta/.subagent_dispatch_tally"
}
H1="$T/hub_with"; mkdir -p "$H1/scripts"; cp "$SUBJ" "$H1/scripts/"
[ "$(tpl_run "$H1" "$P_INTERNAL")" = 0 ] ; chk $? "template + script present: internal agent → 0 (the command really calls the script)"
[ "$(tpl_run "$H1" "$P_EXPLORE")" = 1 ]  ; chk $? "template + script present: Explore → 1"
H2="$T/hub_without"; mkdir -p "$H2"
[ "$(tpl_run "$H2" "$P_INTERNAL")" = 1 ] ; chk $? "template + script MISSING (older clone): falls back to counting → 1, never silence"

echo ""
if [ "$FAILED" -eq 0 ]; then echo "PASS  subagent tally hook: $PASS lanes"; exit 0; fi
echo "FAIL  subagent tally hook"; exit 1
