#!/usr/bin/env bash
# test_retro_age_check_lanes.sh — known pairs for scripts/retro_age_check.sh (record-only alarm).
#
# WHY (2026-11-30): close_retro was granted, yet no retrospective signal was written for 16 days
# (last: fh_signal_2026-11-14_*-close.md). The retro was bound to a full session close, and a
# long-lived governor session never closes. Nobody noticed. This alarm makes that gap visible.
#
# Each lane is a pair: the case that must print the alarm, and the case that must stay quiet.
# Dates come from the signal FILE NAME, and «now» is passed in, so no lane depends on the clock.
set -u
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env (house rule)
SUBJ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/retro_age_check.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/retro_age.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0
ALARM='ⓘ [retro]'

_uap() {   # $1 dir, $2 close_retro value ('' = no key)
  mkdir -p "$1"
  { echo '---'; [ -n "$2" ] && echo "close_retro: $2"; echo 'sidecar_consent: granted'; echo '---'; } > "$1/user_adaptation_profile.md"
}
_retro() {   # $1 dir, $2 date, $3 retro value, $4 body mode: full|empty|nosection
  local f="$1/fh_signal_$2_x.md"
  { echo '---'; echo 'type: fh-signal'; echo "date: $2"; [ -n "$3" ] && echo "retro: $3"; echo '---'
    case "$4" in
      full)  printf '## Session Retrospective\n- 정정: 1 — a\n- 자력 1 / 타력 0 — b\n- 막지 못한 통제: 없음\n- 안 돌린 축: 없음\n- 반복: 신규\n' ;;
      empty) printf '## Session Retrospective\n- 정정:\n- 자력\n- 막지 못한 통제:\n- 안 돌린 축:\n- 반복:\n' ;;
      nosection) printf '## Friction Point\n- 정정: 1\n- 반복: 신규\n' ;;
    esac; } > "$f"
}
# now = 2026-11-30 12:00 UTC
NOW=1796040000

_lane() {   # $1 name, $2 dir, $3 expect (alarm|quiet), $4 extra grep (optional)
  local out rc
  out=$(bash "$SUBJ" --meta "$2" --now "$NOW" 2>&1); rc=$?
  local got=quiet
  case "$out" in *"$ALARM"*) got=alarm ;; esac
  if [ "$rc" -eq 0 ] && [ "$got" = "$3" ] && { [ -z "${4:-}" ] || printf '%s' "$out" | grep -qF -- "$4"; }; then
    PASS=$((PASS+1)); echo "  PASS $1"
  else
    FAIL=$((FAIL+1)); echo "  FAIL $1 (rc=$rc want=$3 got=$got)"; printf '%s\n' "$out" | sed 's/^/       | /'
  fi
}

d=$T/a1; _uap $d granted; _retro $d 2026-11-14 close full
_lane "A1  granted · last retro 16 days ago → alarm names days and file"  $d alarm "16일"
d=$T/a2; _uap $d granted; _retro $d 2026-11-29 period full
_lane "A2  granted · period retro yesterday → quiet"                      $d quiet
d=$T/a3; _uap $d granted; _retro $d 2026-11-28 close full
_lane "A3  granted · exactly 2 days → alarm (threshold N ≥ 2)"           $d alarm "2일"
d=$T/a4; _uap $d declined; _retro $d 2026-11-01 close full
_lane "A4  declined → quiet (no re-nag)"                                  $d quiet
d=$T/a5; _uap $d ''; _retro $d 2026-11-01 close full
_lane "A5  close_retro unset → quiet"                                     $d quiet
d=$T/a6; mkdir -p $d; _retro $d 2026-11-01 close full
_lane "A6  no UAP (fresh clone / worktree) → quiet"                       $d quiet
d=$T/a7; _uap $d granted; _retro $d 2026-11-29 close empty
_lane "A7  granted · fresh retro with EMPTY fields does not count → alarm" $d alarm "필드가 빈"
d=$T/a8; _uap $d granted; _retro $d 2026-11-29 '' full
_lane "A8  granted · signal without retro: line does not count → alarm"   $d alarm
d=$T/a9; _uap $d granted; _retro $d 2026-11-29 close nosection
_lane "A9  granted · retro: close but no Session Retrospective → alarm"   $d alarm
d=$T/a10; _uap $d granted
_lane "A10 granted · no signal at all → alarm says none found"            $d alarm "없다"
d=$T/a11; _uap $d granted; _retro $d 2026-11-14 close full; _retro $d 2026-11-30 close full
_lane "A11 granted · newest qualifying wins → quiet"                      $d quiet
d=$T/a12; _uap $d granted; mkdir -p $d; printf -- '---\nretro: close\n---\n## Session Retrospective\n- **정정**: 0 — 없음\n- 자력 0 / 타력 0\n- **반복**: 신규\n' > $d/fh_signal_2026-11-30_bold.md
_lane "A12 bold field keys (08-19 shape) still count → quiet"             $d quiet
d=$T/a13; mkdir -p $d; printf -- '---\nretro: close\nclose_retro: granted\n---\n' > $d/user_adaptation_profile.md
_lane "A13 key below frontmatter only counts inside frontmatter → alarm"  $d alarm
d=$T/a14; _uap $d granted; _retro $d 2026-12-05 close full
_lane "A14 signal dated in the future does not silence → alarm"           $d alarm "미래"

# A15: the checker itself fails → it must SAY so (silence is this alarm's «fresh»).
d=$T/a15; _uap $d granted; _retro $d 2026-11-29 close full; mkdir -p $T/fakebin
printf '#!/bin/sh\nexit 3\n' > $T/fakebin/python3; chmod +x $T/fakebin/python3
out=$(PATH="$T/fakebin:$PATH" bash "$SUBJ" --meta $d --now "$NOW" 2>&1); rc=$?
case "$out" in *UNMEASURED*) [ $rc -eq 0 ] && { PASS=$((PASS+1)); echo "  PASS A15 checker crash → UNMEASURED line, exit 0"; } || { FAIL=$((FAIL+1)); echo "  FAIL A15 rc=$rc"; } ;;
  *) FAIL=$((FAIL+1)); echo "  FAIL A15 checker crash printed: $out" ;; esac

# A16-A20 (codex R1): quoting/comment in the profile, unreadable profile, impossible date, no python3.
d=$T/a16; mkdir -p $d; printf -- '---\nclose_retro: "granted"\n---\n' > $d/user_adaptation_profile.md; _retro $d 2026-11-14 close full
_lane "A16 quoted «\"granted\"» is granted → alarm"                    $d alarm "16일"
d=$T/a17; mkdir -p $d; printf -- '---\nclose_retro: granted   # consent 08-19\n---\n' > $d/user_adaptation_profile.md; _retro $d 2026-11-14 close full
_lane "A17 trailing comment is stripped → alarm"                          $d alarm "16일"
d=$T/a18; _uap $d granted; _retro $d 2026-11-29 close full; chmod 000 $d/user_adaptation_profile.md
if [ -r $d/user_adaptation_profile.md ]; then echo "  SKIP A18 (running as a user who can read mode-000 files — not a pass)"
else _lane "A18 unreadable profile → UNMEASURED, not silence"           $d alarm "UNMEASURED"; fi
chmod 600 $d/user_adaptation_profile.md
d=$T/a19; _uap $d granted; _retro $d 2026-11-31 close full
_lane "A19 impossible date 11-31 does not count → alarm"                 $d alarm "없는 날짜"
d=$T/a20; _uap $d granted; _retro $d 2026-11-29 close full; mkdir -p $T/nopy
for b in bash grep dirname cut tail; do p=$(command -v $b) && ln -sf "$p" $T/nopy/$b; done
out=$(PATH="$T/nopy" "$T/nopy/bash" "$SUBJ" --meta $d --now "$NOW" 2>&1); rc=$?
case "$out" in *UNMEASURED*) PASS=$((PASS+1)); echo "  PASS A20 no python3 + granted profile → UNMEASURED";;
  *) FAIL=$((FAIL+1)); echo "  FAIL A20 no python3 printed: [$out] rc=$rc";; esac

# S1-S3: --status (feeds session_close_check ②-retro)
d=$T/s1; _uap $d granted; _retro $d 2026-11-30 close full
out=$(bash "$SUBJ" --status --meta $d --now "$NOW" 2>&1); [ "${out%% *}" = "days=0" ] && { PASS=$((PASS+1)); echo "  PASS S1 --status today → days=0"; } || { FAIL=$((FAIL+1)); echo "  FAIL S1 [$out]"; }
d=$T/s2; _uap $d granted
out=$(bash "$SUBJ" --status --meta $d --now "$NOW" 2>&1); case "$out" in days=none*) PASS=$((PASS+1)); echo "  PASS S2 --status no signal → days=none";; *) FAIL=$((FAIL+1)); echo "  FAIL S2 [$out]";; esac
d=$T/s3; _uap $d declined; _retro $d 2026-11-01 close full
out=$(bash "$SUBJ" --status --meta $d --now "$NOW" 2>&1); [ -z "$out" ] && { PASS=$((PASS+1)); echo "  PASS S3 --status declined → silent"; } || { FAIL=$((FAIL+1)); echo "  FAIL S3 [$out]"; }

# S4 (codex R2): local calendar day. 2026-11-29T15:30Z = 11-30 00:30 in Seoul; an 11-29 signal is
# «1 day ago» there, never «today».
d=$T/s4; _uap $d granted; _retro $d 2026-11-29 close full
out=$(TZ=Asia/Seoul bash "$SUBJ" --status --meta $d --now 1795966200 2>&1); [ "${out%% *}" = "days=1" ] && { PASS=$((PASS+1)); echo "  PASS S4 00:30 local · yesterday's signal → days=1"; } || { FAIL=$((FAIL+1)); echo "  FAIL S4 [$out]"; }

# W1/W2: WIRING — the alarm reaches the compaction-recovery output (the event a long-lived session
# reaches). Real compaction_probe.sh digest, run from a copied repo whose tracks/_meta we control.
_wire() {   # $1 name, $2 close_retro value, $3 expect alarm|quiet, $4 copy retro_age_check? yes|no
  local r=$T/w_$RANDOM; mkdir -p "$r/scripts" "$r/tracks/_meta" "$r/sd"
  cp "$(dirname "$SUBJ")/compaction_probe.sh" "$r/scripts/"
  [ "$4" = yes ] && cp "$SUBJ" "$r/scripts/"
  _uap "$r/tracks/_meta" "$2"; _retro "$r/tracks/_meta" 2026-11-14 close full
  printf '# seal\n## 열어야 할 정본 (존재하는 것만)\n- x\n' > "$r/sd/seal_S.md"
  printf '%s\tS\t%s\n' "$r/sd/seal_S.md" "$(date +%s)" > "$r/sd/.pending_S"
  local out; out=$(bash "$r/scripts/compaction_probe.sh" digest --dir "$r/sd" --session S </dev/null 2>&1)
  local got=quiet; case "$out" in *"$ALARM"*) got=alarm ;; esac
  case "$out" in *"FH 압축 복구"*) : ;; *) got="no-digest" ;; esac
  if [ "$got" = "$3" ] && { [ -z "${5:-}" ] || printf '%s' "$out" | grep -qF -- "$5"; }; then PASS=$((PASS+1)); echo "  PASS $1"; else FAIL=$((FAIL+1)); echo "  FAIL $1 (want=$3 got=$got)"; printf '%s\n' "$out" | head -8 | sed 's/^/       | /'; fi
}
_wire "W1  granted · 11-14 retro → digest carries the alarm"      granted  alarm yes "일 전이다"
_wire "W2  declined → digest has no retro line (control)"         declined quiet yes
_wire "W3  checker missing → digest says UNMEASURED, not silence" granted  alarm no

echo "retro_age_check lanes: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
