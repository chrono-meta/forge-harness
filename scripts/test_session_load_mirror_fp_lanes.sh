#!/usr/bin/env bash
# test_session_load_mirror_fp_lanes.sh — lanes for fh_session_load.sh §3 «NEWER THAN SESSION CARD».
#
# Defect (measured 2026-09-26): sync-to-be.sh rewrites every tracks/_meta mirror it touches, so a
# mirror's mtime is «when the sync ran», not «when its content was new». Two result files the card
# had already absorbed were listed under «READ THESE BEFORE ACTING». The fix demotes a $TM mirror
# whose line 1 is EXACTLY the sync banner, whose remaining bytes equal the hub canonical copy, AND
# whose content the companion git committed at/before the card (clean tree).
#
# The lanes are a known pair plus the fail-open guards: the FP (L1) must stay quiet, and every
# case that is NOT provably old-and-identical (L2–L6, L8–L11) must still be listed. L0 is the instrument
# control — the hook actually reached the freshness block — so a script that dies early cannot
# pass L1 by printing nothing.
#
# L12–L17 (2026-12-23): the hook overran its registered timeout at every session start in December, and
# an overrun hook's output is discarded. They hold: git calls do not grow with the number of mirrors ·
# a run that hits its own deadline still prints what it had, says so on line 1 and leaves no child
# behind · a normal run never says it was cut · a busy folder is counted, handoff/ is named in full.
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUBJECT="$HERE/fh_session_load.sh"
[ -f "$SUBJECT" ] || { echo "HARNESS-ERROR  subject missing: $SUBJECT"; exit 2; }

T="$(mktemp -d "${TMPDIR:-/tmp}/fhsl_mirror.XXXXXX")" || { echo "HARNESS-ERROR  mktemp"; exit 2; }
trap 'rm -rf "$T"' EXIT
HUB="$T/hub"; BE="$T/be"
mkdir -p "$HUB/tracks/_meta/sub" "$BE/tracks-meta/sub" "$BE/handoff"
git -C "$BE" init -q 2>/dev/null || { echo "HARNESS-ERROR  git init"; exit 2; }

BANNER='<!-- MIRROR COPY — synced from the forge-harness hub. Do NOT edit here; the next sync overwrites it. Edit the canonical file under the hub instead. -->'
mirror() { { printf '%s\n' "$BANNER"; cat "$1"; } > "$2"; }   # $1 = hub file, $2 = mirror path

echo card > "$HUB/tracks/_meta/reference_next_session_starter.md"
touch -t 202601010000 "$HUB/tracks/_meta/reference_next_session_starter.md"   # card = old

# L1 FP: identical mirror, restamped by sync (mtime newer than card)
printf 'result body\nline2\n' > "$HUB/tracks/_meta/same.md"
mirror "$HUB/tracks/_meta/same.md" "$BE/tracks-meta/same.md"
printf 'nested\n' > "$HUB/tracks/_meta/sub/nested_same.md"
mirror "$HUB/tracks/_meta/sub/nested_same.md" "$BE/tracks-meta/sub/nested_same.md"
# L2 known-positive: genuine non-mirror file, newer
printf 'genuinely new\n' > "$BE/tracks-meta/genuine.md"
# L3 mirror whose content differs from the hub copy
printf 'hub version\n' > "$HUB/tracks/_meta/differs.md"
{ printf '%s\n' "$BANNER"; printf 'remote version\n'; } > "$BE/tracks-meta/differs.md"
# L4 mirror whose hub canonical is absent (arrived from another machine)
{ printf '%s\n' "$BANNER"; printf 'only remote\n'; } > "$BE/tracks-meta/nohub.md"
# L5 line 1 merely MENTIONS the phrase — not the exact banner; rest identical to a hub file
printf 'body\n' > "$HUB/tracks/_meta/lookalike.md"
{ printf 'notes on MIRROR COPY handling\n'; cat "$HUB/tracks/_meta/lookalike.md"; } > "$BE/tracks-meta/lookalike.md"
# L6 outside $TM: a bannered identical file under handoff/ is NOT demoted
printf 'handoff body\n' > "$HUB/tracks/_meta/ho.md"
mirror "$HUB/tracks/_meta/ho.md" "$BE/handoff/ho.md"
# L7 identical mirror OLDER than the card: neither listed nor noted
printf 'old\n' > "$HUB/tracks/_meta/old_same.md"
mirror "$HUB/tracks/_meta/old_same.md" "$BE/tracks-meta/old_same.md"
touch -t 202512010000 "$BE/tracks-meta/old_same.md"

# L8 cross-family [high]: identical mirror, but first committed AFTER the card (written today)
printf 'todays result\n' > "$HUB/tracks/_meta/new_today.md"
mirror "$HUB/tracks/_meta/new_today.md" "$BE/tracks-meta/new_today.md"
# L9 identical mirror whose committed version is OLD but the tree is dirty (new content, unsynced commit)
printf 'v1\n' > "$HUB/tracks/_meta/dirty.md"; mirror "$HUB/tracks/_meta/dirty.md" "$BE/tracks-meta/dirty.md"
# L10 identical mirror never committed (untracked)
printf 'untracked\n' > "$HUB/tracks/_meta/untracked.md"

G() { git -C "$BE" -c user.name=t -c user.email=t@t "$@"; }
OLD='2025-12-15T00:00:00'   # before the card (2026-01-01)
G add tracks-meta/same.md tracks-meta/sub/nested_same.md tracks-meta/old_same.md tracks-meta/dirty.md \
  tracks-meta/genuine.md tracks-meta/differs.md tracks-meta/nohub.md tracks-meta/lookalike.md handoff/ho.md >/dev/null
GIT_AUTHOR_DATE="$OLD" GIT_COMMITTER_DATE="$OLD" G commit -qm old >/dev/null || { echo "HARNESS-ERROR  commit old"; exit 2; }
G add tracks-meta/new_today.md >/dev/null; G commit -qm today >/dev/null || { echo "HARNESS-ERROR  commit today"; exit 2; }
printf 'v2\n' > "$HUB/tracks/_meta/dirty.md"; mirror "$HUB/tracks/_meta/dirty.md" "$BE/tracks-meta/dirty.md"
mirror "$HUB/tracks/_meta/untracked.md" "$BE/tracks-meta/untracked.md"
touch "$BE/tracks-meta/same.md" "$BE/tracks-meta/sub/nested_same.md"   # the sync restamp
touch -t 202512010000 "$BE/tracks-meta/old_same.md"                   # re-assert L7 (older than card)

OUT="$(printf '{"source":"startup"}' | HUB_DIR="$HUB" BE_DIR="$BE" bash "$SUBJECT" 2>&1)"
# The NEWER list = the «  - » lines right after the header.
LIST="$(printf '%s\n' "$OUT" | awk '/NEWER THAN SESSION CARD/{on=1;next} on&&/^  - /{print;next} on{exit}')"
NOTE="$(printf '%s\n' "$OUT" | /usr/bin/grep -A1 'mirror cop(y/ies) newer than the card' || true)"

pass=0; fail=0
ok()  { echo "PASS  $1"; pass=$((pass+1)); }
bad() { echo "FAIL  $1"; fail=$((fail+1)); }
# Substring tests use `case`, not `printf | grep -q`: under pipefail an early-exiting grep can
# SIGPIPE the printf and flip the verdict (pipefail class-lock lane L12c).
has()    { case "$1" in *"$2"*) return 0 ;; esac; return 1; }
listed() { has "$LIST" "- $1"; }

has "$OUT" 'NEWER THAN SESSION CARD' \
  && ok "L0 control — hook reached the NEWER block" \
  || { bad "L0 control — NEWER block never printed (instrument dead)"; printf '%s\n' "$OUT" | tail -15; }

listed "tracks-meta/same.md"            && bad "L1 FP — identical mirror listed as NEWER" || ok "L1 FP — identical mirror not listed"
listed "tracks-meta/sub/nested_same.md" && bad "L1b FP — nested identical mirror listed" || ok "L1b FP — nested identical mirror not listed"
has "$NOTE" 'same.md' && has "$NOTE" '   ⓘ 2 ' \
  && ok "L1c demoted mirrors are NAMED in the note (not silently dropped), count=2" \
  || bad "L1c demoted mirrors missing from the note: [$NOTE]"
listed "tracks-meta/genuine.md"   && ok "L2 known-positive — genuine newer file listed"      || bad "L2 genuine newer file NOT listed (fail-open)"
listed "tracks-meta/differs.md"   && ok "L3 differing mirror listed"                          || bad "L3 differing mirror NOT listed (fail-open)"
listed "tracks-meta/nohub.md"     && ok "L4 mirror with no hub copy listed"                   || bad "L4 mirror with no hub copy NOT listed (fail-open)"
listed "tracks-meta/lookalike.md" && ok "L5 non-exact banner listed"                          || bad "L5 non-exact banner NOT listed (substring match = fail-open)"
listed "handoff/ho.md"            && ok "L6 bannered file outside \$TM listed"                || bad "L6 outside-\$TM file demoted"
{ listed "tracks-meta/old_same.md" || has "$NOTE" 'old_same'; } \
  && bad "L7 older-than-card mirror surfaced" || ok "L7 older-than-card mirror stays quiet"

listed "tracks-meta/new_today.md" && ok "L8 identical mirror committed AFTER the card listed" || bad "L8 today's identical mirror hidden (fail-open — cross-family [high])"
listed "tracks-meta/dirty.md"     && ok "L9 identical-but-dirty mirror listed"             || bad "L9 dirty mirror hidden (fail-open)"
listed "tracks-meta/untracked.md" && ok "L10 identical-but-untracked mirror listed"        || bad "L10 untracked mirror hidden (fail-open)"

# L11 git unavailable → demotion OFF (mirror listed) AND the output says so — never silently.
NOGIT="$T/nogit"; mkdir -p "$NOGIT"
for x in /bin/* /usr/bin/*; do
  b="${x##*/}"; [ "$b" = git ] && continue; [ -e "$NOGIT/$b" ] || ln -s "$x" "$NOGIT/$b" 2>/dev/null
done
OUT2="$(printf '{"source":"startup"}' | PATH="$NOGIT" HUB_DIR="$HUB" BE_DIR="$BE" /bin/bash "$SUBJECT" 2>&1)"
LIST2="$(printf '%s\n' "$OUT2" | awk '/NEWER THAN SESSION CARD/{on=1;next} on&&/^  - /{print;next} on{exit}')"
if has "$LIST2" "- tracks-meta/same.md" \
   && has "$OUT2" 'git unavailable — mirror-copy demotion is OFF'; then
  ok "L11 git unavailable → mirror listed + stated"
else
  bad "L11 git unavailable → silent or demoted"; printf '%s\n' "$OUT2" | tail -8
fi

# L9b/L9c same as L9, for names git quotes or that look like a rename in `git status` output.
for n in 'sp ace' 'a -> b'; do
  printf 'v1\n' > "$HUB/tracks/_meta/$n.md"; mirror "$HUB/tracks/_meta/$n.md" "$BE/tracks-meta/$n.md"
done
G add tracks-meta >/dev/null 2>&1; GIT_AUTHOR_DATE="$OLD" GIT_COMMITTER_DATE="$OLD" G commit -qm odd-names >/dev/null
CLEAN="$(printf '{"source":"startup"}' | HUB_DIR="$HUB" BE_DIR="$BE" bash "$SUBJECT" 2>&1)"
for n in 'sp ace' 'a -> b'; do
  printf 'v2\n' > "$HUB/tracks/_meta/$n.md"; mirror "$HUB/tracks/_meta/$n.md" "$BE/tracks-meta/$n.md"
done
DIRTY="$(printf '{"source":"startup"}' | HUB_DIR="$HUB" BE_DIR="$BE" bash "$SUBJECT" 2>&1)"
for n in 'sp ace' 'a -> b'; do
  has "$CLEAN" "  - tracks-meta/$n.md" && bad "L9b control — committed «${n}» should be demoted"
  has "$DIRTY" "  - tracks-meta/$n.md" && ok "L9b dirty «${n}» listed" || bad "L9b dirty «${n}» NOT listed (fail-open)"
done

# L12 git calls must not grow with the number of candidate mirrors (counted, not timed).
REALGIT="$(command -v git)"
SHIM="$T/shim"; mkdir -p "$SHIM"
cat > "$SHIM/git" <<EOF
#!/bin/bash
echo "\$*" >> "\$GITCOUNT"
case " \$* " in *" log "*) if [ -n "\${GITSLEEP:-}" ]; then echo \$\$ > "$T/slow.pid"; exec sleep "\$GITSLEEP"; fi ;; esac
exec "$REALGIT" "\$@"
EOF
chmod +x "$SHIM/git"
load() { printf '{"source":"startup"}' | PATH="$SHIM:$PATH" HUB_DIR="$HUB" BE_DIR="$BE" bash "$SUBJECT" 2>&1; }
export GITCOUNT="$T/count_few"; : > "$GITCOUNT"; load >/dev/null
for i in $(seq 1 12); do
  printf 'bulk %s\n' "$i" > "$HUB/tracks/_meta/bulk$i.md"; mirror "$HUB/tracks/_meta/bulk$i.md" "$BE/tracks-meta/bulk$i.md"
done
G add tracks-meta >/dev/null 2>&1; GIT_AUTHOR_DATE="$OLD" GIT_COMMITTER_DATE="$OLD" G commit -qm bulk >/dev/null
export GITCOUNT="$T/count_many"; : > "$GITCOUNT"; OUT3="$(load)"
few=$(wc -l < "$T/count_few" | tr -d ' '); many=$(wc -l < "$T/count_many" | tr -d ' ')
has "$OUT3" 'bulk12.md' && [ "$few" -gt 0 ] || bad "L12 control — shim or bulk mirrors not reached (few=$few)"
[ "$many" -le "$few" ] && ok "L12 git calls do not grow with mirrors ($few → $many for 12 more)" \
  || bad "L12 git calls grow with mirrors ($few → $many for 12 more)"
has "$OUT3" 'CUT SHORT' && bad "L13 control — a normal run says it was cut" || ok "L13 control — a normal run does not say it was cut"

# L14/L15 deadline: git log hangs → output arrives, line 1 names the part, the hung child is gone.
t0=$(date +%s)
# A due weekly audit makes the body print something before the part that hangs.
mkdir -p "$HUB/tracks/_audit"; : > "$HUB/tracks/_audit/weekly_audit_BODY-BEFORE-CUT.md"; touch -t 202001010000 "$HUB/tracks/_audit/weekly_audit_BODY-BEFORE-CUT.md"
# (perl alarm = the hook runner's own timeout: a subject that does not bound itself dies here mute)
printf '{"source":"startup"}' | GITSLEEP=12 FH_LOAD_DEADLINE=4 PATH="$SHIM:$PATH" HUB_DIR="$HUB" BE_DIR="$BE" \
  perl -e 'alarm 10; exec @ARGV' bash "$SUBJECT" > "$T/out4" 2>&1
OUT4="$(cat "$T/out4")"
el=$(( $(date +%s) - t0 ))
[ -s "$T/slow.pid" ] || bad "L14 control — the slow git was never reached"
case "$OUT4" in
  *'CUT SHORT'*'files newer than the session card'*) [ "$el" -lt 10 ] && ok "L14 deadline → cut is stated, with the part (${el}s)" || bad "L14 cut stated but only after ${el}s" ;;
  *) bad "L14 deadline → no cut line after ${el}s (an overrun would look like «nothing new»)" ;;
esac
has "$OUT4" 'branch=' && bad "L14 control — the load finished, so nothing was cut"
has "$OUT4" 'BODY-BEFORE-CUT' && ok "L14c what was printed before the cut survives it" || bad "L14c output printed before the cut was lost"
case "$OUT4" in '🟥 [FH SessionStart] CUT SHORT'*) ok "L14b the cut line is line 1" ;; *) bad "L14b the cut line is not line 1" ;; esac
# 🟥 `kill -0` 은 **좀비에도 성공한다**. 컨테이너의 PID 1 은 거두지 않으므로, 죽은 자식이
#    `Z <defunct>` 로 남고 이 레인은 그것을 «아직 살아 있다» 로 읽었다 — 죽은 것을 산 것으로 센
#    오판이다(2026-12-28 클린룸 실측: `ps -o stat=` 가 `Z`, 그런데도 kill -0 rc=0 → 매 런 적색).
#    출하 코드는 이미 좀비를 죽은 것으로 본다(`sync-to-be.sh` 의 잠금 소유자 판정) — 그 뜻을 여기서도 쓴다.
#    «시작조차 안 했다» 와 «아직 산다» 는 서로 다른 사건이므로 한 판정으로 접지 않는다.
#    `ps` 가 답을 못 주면(권한 · 부재) 죽었다고 치지 않는다 — 신호가 아직 닿으면 «모름» 이다.
_slow_state(){ # $1=pid → alive | dead | unknown
  local p="$1" st
  kill -0 "$p" 2>/dev/null || { echo dead; return; }
  st="$(ps -o stat= -p "$p" 2>/dev/null | tr -d ' ')"
  case "$st" in
    Z*) echo dead ;;
    '') kill -0 "$p" 2>/dev/null && echo unknown || echo dead ;;
    *)  echo alive ;;
  esac
}
sleep 60 & _live=$!
L15_LIVE="$(_slow_state "$_live")"; L15_NOPS="$(ps(){ return 1; }; _slow_state "$_live")"
kill "$_live" 2>/dev/null; wait "$_live" 2>/dev/null
if [ ! -s "$T/slow.pid" ]; then bad "L15 컨트롤 — 멈춘 자식이 시작조차 안 됐다(미측정, 통과 아님)"
elif [ "$L15_LIVE/$L15_NOPS" != alive/unknown ]; then bad "L15 컨트롤 — 산 프로세스를 $L15_LIVE, ps 없이 $L15_NOPS 로 읽는다(미측정, 통과 아님)"
else case "$(_slow_state "$(cat "$T/slow.pid")")" in
  dead)  ok "L15 no child left behind after the cut (좀비는 죽은 것으로 센다)" ;;
  alive) bad "L15 the hung child outlived the load" ;;
  *)     bad "L15 the child's state could not be read (미측정, 통과 아님)" ;;
esac; fi

# L18 no temp dir → the newer list is stated as missing, never silently empty.
OUT6="$(printf '{"source":"startup"}' | FH_LOAD_TMP_ROOTS=/nonexistent HUB_DIR="$HUB" BE_DIR="$BE" bash "$SUBJECT" 2>&1)"
has "$OUT6" 'could not be listed' && ok "L18 no temp dir → the missing list is stated" || bad "L18 no temp dir → newer files vanished without a word"

# L19 stopping the hook from outside leaves no temp dir behind.
mkdir -p "$T/tt"
left_tmp() { [ -n "$(find "$T/tt" -name 'fhsl.*' -print 2>/dev/null)" ]; }
printf '{"source":"startup"}' | TMPDIR="$T/tt" GITSLEEP=12 FH_LOAD_DEADLINE=9 PATH="$SHIM:$PATH" HUB_DIR="$HUB" BE_DIR="$BE" bash "$SUBJECT" >/dev/null 2>&1 &
lp=$!; for i in $(seq 1 40); do left_tmp && break; sleep 0.1; done
left_tmp || bad "L19 control — the load never made its temp dir"
kill -TERM "$lp" 2>/dev/null; wait "$lp" 2>/dev/null
left_tmp && bad "L19 a stopped load left its temp dir" || ok "L19 a stopped load leaves no temp dir"
# L19b the same at the worst moment, without a race: this mktemp makes the dir and stops the load before it returns.
mkdir -p "$T/ttb" "$T/mkshim"; REALMK=$(command -v mktemp)
printf '#!/bin/bash\nd=$("%s" "$@") || exit 1\nfor i in $(seq 1 100); do [ -s "%s" ] && break; sleep 0.05; done\nkill -TERM "$(cat "%s")"; touch "%s"; printf "%%s\\n" "$d"\n' \
  "$REALMK" "$T/ttb.pid" "$T/ttb.pid" "$T/ttb.hit" > "$T/mkshim/mktemp"; chmod +x "$T/mkshim/mktemp"
for opt in +u -u; do   # -u: bash 3.2 fails on an unset `$!`, and the cleanup after it was skipped
rm -f "$T/ttb.pid" "$T/ttb.hit"
printf '{"source":"startup"}' | TMPDIR="$T/ttb" FH_LOAD_DEADLINE=9 PATH="$T/mkshim:$PATH" HUB_DIR="$HUB" BE_DIR="$BE" bash $opt "$SUBJECT" >/dev/null 2>&1 &
lp=$!; echo "$lp" > "$T/ttb.pid"; wait "$lp" 2>/dev/null
for i in $(seq 1 40); do [ -e "$T/ttb.hit" ] && break; sleep 0.05; done
if [ ! -e "$T/ttb.hit" ]; then bad "L19b ($opt) control — the stop was never sent"
elif [ -n "$(find "$T/ttb" -name 'fhsl.*' -print 2>/dev/null)" ]; then bad "L19b ($opt) stopped while the temp dir was being made: the dir is left"
else ok "L19b ($opt) stopped while the temp dir was being made: nothing is left"; fi
done

# L19c the stop lands between the fork of the body and the handlers of its keeper. The module widens that moment: the keeper
#   sends the stop itself and waits, the body starts 2 s late; it must be gone when the hook has returned. Red before 2026-12-31: the keeper died alone, the body went on
#   without it, found the temp dir gone and started a whole load of its own (a new temp dir) — L19 red once in a few CI runs.
mkdir -p "$T/ttc" "$T/plib"
cat > "$T/plib/SlowFork.pm" <<'PM'
package SlowFork;
BEGIN { *CORE::GLOBAL::fork = sub { my $p = CORE::fork(); return $p unless $ENV{SLOWFORK_PID} && defined $p;
  if ($p) { open(my $h, "<", $ENV{SLOWFORK_PID}); my $l = <$h>; open($h, ">", "$ENV{SLOWFORK_PID}.body"); print $h "$p\n"; close $h;
    if (kill "TERM", $l + 0) { open($h, ">", "$ENV{SLOWFORK_PID}.hit") } select(undef, undef, undef, 0.4) }
  else { select(undef, undef, undef, 2) }
  $p } }
1;
PM
printf '{"source":"startup"}' > "$T/ttc.in"
TMPDIR="$T/ttc" FH_LOAD_TMP_ROOTS="$T/ttc" SLOWFORK_PID="$T/ttc.pid" PERL5LIB="$T/plib" PERL5OPT=-MSlowFork GITSLEEP=3 FH_LOAD_DEADLINE=6 \
  PATH="$SHIM:$PATH" HUB_DIR="$HUB" BE_DIR="$BE" bash -c 'echo $$ > "$SLOWFORK_PID"; exec bash "$1"' _ "$SUBJECT" < "$T/ttc.in" >/dev/null 2>&1 &
wait $! 2>/dev/null; body=$(cat "$T/ttc.pid.body" 2>/dev/null)
if [ ! -e "$T/ttc.pid.hit" ] || [ -z "$body" ]; then bad "L19c control — the stop was never sent from between the fork and the handlers"
elif kill -0 "${body:-0}" 2>/dev/null; then kill -KILL "$body"; bad "L19c stopped between the fork and the handlers: the body went on alone"
elif [ -n "$(find "$T/ttc" -name 'fhsl.*' -print 2>/dev/null)" ]; then bad "L19c stopped between the fork and the handlers: a temp dir is left"
else ok "L19c stopped between the fork and the handlers: no body goes on alone, nothing is left"; fi

# L16/L17 busy folders: counted, never silently shortened; handoff/ in full. Closed items stay mapped.
mkdir -p "$BE/tracks-meta/busy"
for i in $(seq 1 15); do echo n > "$BE/tracks-meta/busy/b$i.md"; echo n > "$BE/handoff/h$i.md"; done
printf -- '---\nstatus: DONE (long tail)\n---\n' > "$BE/handoff/closed.md"
printf -- '---\nstatus: PARTIAL — Remaining for DONE: x\n---\n' > "$BE/handoff/open.md"
unset GITCOUNT; export GITCOUNT=/dev/null; OUT5="$(load)"
named=$(printf '%s\n' "$OUT5" | /usr/bin/grep -c -- '- tracks-meta/busy/b[0-9]')
rest=$(printf '%s\n' "$OUT5" | sed -n 's/.*and \([0-9]*\) more newer file(s) in tracks-meta\/busy\/.*/\1/p')
[ $((named + ${rest:-0})) -eq 15 ] && [ "${rest:-0}" -gt 0 ] && ok "L16 busy folder: $named named + $rest counted = 15" \
  || bad "L16 busy folder: $named named + ${rest:-none} counted ≠ 15, or not shortened"
[ "$(printf '%s\n' "$OUT5" | /usr/bin/grep -c -- '- handoff/h[0-9]*.md')" -eq 15 ] && ok "L16b handoff/ named in full" || bad "L16b handoff/ shortened"
has "$OUT5" 'handoff/closed.md → DONE' && ! has "$OUT5" 'handoff/open.md →' \
  && ok "L17 status map: closed item listed, PARTIAL item not" || bad "L17 status map wrong"

echo "── mirror-FP lanes: pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
