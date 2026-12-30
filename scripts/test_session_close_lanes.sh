#!/usr/bin/env bash
# test_session_close_lanes.sh — known-pair anchor for session_close_check.sh ② (harvest-loop
# obligation) and ⑤ (card-last invariant).
#
# WHY (2026-07-28): ② used to be an UNSATISFIABLE warning — it fired whenever an FH asset was
# touched today and the script had no way to observe whether harvest-loop ran, so no session could
# ever discharge it. A line that fires on every healthy close is noise, and noise trains the runner
# to skim past the ❌ lines that matter. The repair gave it a mechanical discharge (a harvest-loop
# decision recorded in TODAY's fh_completed file). This file is that repair's regression anchor:
# the fix is only real if the ⚠️ still fires when NOTHING is recorded, and stops firing when it is.
#
# Lanes (each is a decision the gate must get right, not a smoke test):
#   ②-N   FH asset touched today, no harvest-loop line anywhere  → ⚠️  MUST fire
#   ②-P1  same, plus "harvest-loop 실행 완료"                     → ✅  must NOT fire
#   ②-P2  same, plus an explicit SKIP note                        → ✅  must NOT fire
#         (CLAUDE.md ② accepts "harvest-loop (or an explicit skip note)" — a recorded skip is
#          a discharged obligation, not an evaded one)
#   ②-C   no FH asset touched today                               → neither line appears at all
#         (over-firing is a defect in its own right — the whole reason this repair exists)
#   ⑤-N   a close artifact newer than the card                    → ❌ card-last MUST fire (exit 1)
#   ⑤-P   card is the newest artifact                             → ✅ card-last holds
#   ⑤-T   card and artifact share an EXACT mtime                  → ⚠️  tie surfaced as advisory, exit 0
#
# Exit 0 = 8/8 lanes calibrated · exit 1 = the gate's instrument is wrong (do not trust its verdict)
# exit 3 = FIXTURE ERROR — a lane's premise never obtained, so this run's verdicts prove nothing

. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
set -uo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# 🟥 ENVIRONMENT ISOLATION (2026-08-27) — the suite inherited FH_COMPANION_STORE from the
# operator's shell. `CLAUDE.local.md` INSTRUCTS the operator to export it, so this suite went red
# on exactly the setup it is written for, and stayed green in CI where the variable is unset —
# environment dependence in the inverse of the usual direction, which is why it survived.
# The leak: ⑤-C reads the prior card from that store, so an unguarded lane compared its FIXTURE
# card against the operator's REAL companion history and reported a carry-over loss that belongs
# to neither. Measured A/B: exported → rc 1, 2 failures · unset → rc 0, 0 failures.
# Default it to a path that cannot exist; the three lanes that genuinely exercise ⑤-C set their
# own fixture store inline and still win, because they set it on the invocation.
unset FH_COMPANION_STORE
export FH_COMPANION_STORE=""
CHECK="$SCRIPT_DIR/session_close_check.sh"
TODAY=$(date +%Y-%m-%d)
FAILED=0
# 비주제 레인 — ①-b 의 gh 를 레인 안 스텁으로 (네트워크 의존 · selfcheck 에서 ≈66s). scripts/lane_stub_env.sh
. "$SCRIPT_DIR/lane_stub_env.sh"
_LS_DIR=$(mktemp -d) && lane_stub_env_on "$_LS_DIR" gh || { echo "HARNESS-ERROR: lane_stub_env 를 못 켰다"; exit 9; }

if [ ! -f "$CHECK" ]; then
  echo "FAIL  session-close lanes: subject $CHECK missing"
  exit 1
fi

# Builds a throwaway repo whose HEAD commit touches (or does not touch) an FH asset path.
_fixture() {  # $1=touch_fh_asset(0/1)  $2=completed-file body (empty = no file)
  local touch_fh="$1" body="$2" T
  T=$(mktemp -d); : "${T:?fixture root unset — refusing to run git in cwd}"
  ( cd "$T" \
    && git init -q . \
    && git config user.email anchor@local && git config user.name anchor \
    && if [ "$touch_fh" = 1 ]; then echo x > CLAUDE.md; else echo x > unrelated.txt; fi \
    && git add -A && git commit -qm "fixture" ) >/dev/null 2>&1
  mkdir -p "$T/tracks/_meta"
  [ -n "$body" ] && printf '%s\n' "$body" > "$T/tracks/_meta/fh_completed_${TODAY}.md"
  printf '# card\n' > "$T/tracks/_meta/reference_next_session_starter.md"
  printf '%s' "$T"
}

_lane() {  # $1=name  $2=grep-pattern  $3=expect(0/1)  $4=fixture dir
  local name="$1" pat="$2" expect="$3" T="$4" out hit
  out=$(bash "$CHECK" "$T" 2>/dev/null)
  hit=0
  printf '%s\n' "$out" | grep -q "$pat" && hit=1
  rm -rf "$T"
  if [ "$hit" = "$expect" ]; then
    echo "✅ $name (hit=$hit, expected=$expect)"
  else
    echo "❌ $name — hit=$hit, expected=$expect"
    printf '%s\n' "$out" | sed 's/^/     /'
    FAILED=1
  fi
}

WARN2='⚠️  ② FH assets changed today'
OK2='✅ ② FH assets changed today'

_lane "②-N  no harvest-loop decision recorded → warns" "$WARN2" 1 "$(_fixture 1 '- 항목 하나')"
_lane "②-P1 harvest-loop run recorded → silent"        "$WARN2" 0 "$(_fixture 1 '- harvest-loop 실행 완료')"
_lane "②-P2 explicit skip note → silent"               "$WARN2" 0 "$(_fixture 1 '- harvest-loop: skipped — 3-repo session, deferred')"
_lane "②-P1 run recorded → prints the ✅ form"          "$OK2"   1 "$(_fixture 1 '- harvest-loop 실행 완료')"
_lane "②-C  no FH asset touched → no ② line at all"    ' ② '    0 "$(_fixture 0 '- 항목 하나')"

# ②-retro record-only line (2026-11-30): close_retro granted ⇒ Step 0-d owed at every close.
_retro_fx() {  # $1=fixture dir  $2=close_retro value  $3=retro signal date ('' = none)
  printf -- '---\nclose_retro: %s\n---\n' "$2" > "$1/tracks/_meta/user_adaptation_profile.md"
  [ -n "$3" ] && printf -- '---\nretro: close\n---\n## Session Retrospective\n- 정정: 0 — 없음\n- 반복: 신규\n' > "$1/tracks/_meta/fh_signal_$3_fx.md"
  printf '%s' "$1"
}
RI='ⓘ ②-retro close_retro granted — last retro signal'; RK='✅ ②-retro'
_lane "②r-N  granted · old retro → names the owed Step 0-d"   "$RI" 1 "$(_retro_fx "$(_fixture 0 '- 항목 하나')" granted 2020-01-01)"
_lane "②r-P  granted · retro dated today → ✅"                 "$RK" 1 "$(_retro_fx "$(_fixture 0 '- 항목 하나')" granted "$TODAY")"
_lane "②r-C  declined → no ②-retro line"                       '②-retro' 0 "$(_retro_fx "$(_fixture 0 '- 항목 하나')" declined 2020-01-01)"
_lane "②r-C2 no profile → no ②-retro line"                     '②-retro' 0 "$(_fixture 0 '- 항목 하나')"
_lane "②r-N2 granted · no retro at all → names it"            'ⓘ ②-retro close_retro granted and no countable' 1 "$(_retro_fx "$(_fixture 0 '- 항목 하나')" granted '')"

# ⑤-catches record-only line (2026-11-13): known-pair + English heading + near-miss heading + no file
CA='ⓘ ⑤-catches'; CP='✅ ⑤-catches'
_lane "⑤c-N  no catches section → record-only line"        "$CA" 1 "$(_fixture 0 '- 항목 하나')"
_lane "⑤c-P  «## 잡은 것» present → no absent line"          "$CA" 0 "$(_fixture 0 '## 잡은 것
0건 — fixture')"
_lane "⑤c-P2 «## Catches» present → ✅ form"                 "$CP" 1 "$(_fixture 0 '## Catches
0건 — fixture')"
_lane "⑤c-M  «## 🟥 이 새벽이 잡은 것» is not the section"    "$CA" 1 "$(_fixture 0 '## 🟥 이 새벽이 잡은 것
- x')"
_lane "⑤c-C  no fh_completed file → no ⑤-catches line"      '⑤-catches' 0 "$(_fixture 0 '')"

# ⑤-done-anchor record-only line (2026-11-14): bare «완료» is named; an anchored one is not
DA='ⓘ ⑤-done-anchor'
_lane "⑤d-N  bare «완료» line → named"                       "$DA" 1 "$(_fixture 0 '- 수리 완료')"
_lane "⑤d-P  «완료» with PR + sha → silent"                  "$DA" 0 "$(_fixture 0 '- 수리 완료 — #1097 merged a1b2c3d4')"
_lane "⑤d-P2 «완료» with a file path → silent"               "$DA" 0 "$(_fixture 0 '- 문서 완료 scripts/foo.sh · 미해결: 없음')"
_lane "⑤d-C  no done-word at all → silent"                   "$DA" 0 "$(_fixture 0 '- 항목 하나')"

# ⑤ card-last fixture premise — the two ⑤ lanes are ORDERING lanes: each asserts what the subject
# does when one file is strictly newer than another. Establishing that ordering by writing one file
# after the other is not establishing it — it is hoping for it.
#
# WHY (2026-08-02, measured): ⑤-N flaked in CI — same headSha 41743c0, 36s apart, run 30732624697
# success / 30732642673 failure ("expected exit 1, got 0"), while the same commit passed locally.
# Two consecutive writes land 1.435–2.773ms apart (measured here, macOS/APFS).
#
# MECHANISM — MEASURED 2026-08-02, run 30734832234 (this file's own probe, below):
#     Linux  (ubuntu-latest, CI): 187/200 consecutive write-pairs INDISTINGUISHABLE to find -newer
#     Darwin (APFS, this laptop):   0/200
# The runner's mtime granularity is coarser than the gap between two back-to-back writes, so both
# files receive the same stamp, `find -newer` returns nothing, ⑤ correctly reports no violation, and
# the old lane read that as "the gate is broken". Confirmed with a known-positive control in the same
# run. It was carried as an explicit hypothesis until this number existed — the earlier text said so,
# and the declared source still does (fh_signal_2026-08-02_fh-direct.md §S2).
#
# READ THE NUMBER NARROWLY: the probe measures the TIGHTEST possible gap (two writes in one loop
# iteration). The fixture that actually flaked had a wider gap, so 187/200 establishes that the
# mechanism is real on this runner — NOT that the old lane failed 93.5% of the time. Same SHA
# flipping verdict 36s apart is consistent with that gap sitting near a tick boundary (inference,
# not measurement).
#
# Independent of the mechanism: the lane could not distinguish "no violation detected" from "no
# violation state created", so its verdict was unsafe whatever the cause. The repair below does not
# depend on the mechanism, which is why it shipped before the number arrived.
#
# Two repairs, both required:
#   (a) DETERMINISTIC separation — stamp the older file with an absolute past time via `touch -t`
#       (portable across BSD/GNU) instead of relying on write order inside one clock tick.
#   (b) an IN-RUN PREMISE CONTROL — before trusting either verdict, assert with the same `find -newer`
#       primitive the subject uses (NOT its exact glob/scope — the subject sweeps two filename
#       patterns across the directory, this checks one literal basename; the control validates
#       fixture STATE, not the subject's query) that the ordering actually holds, and print the
#       measured mtimes. An absence measurement without a control is how (a)'s absence went unnoticed
#       for a whole day: "no violation reported" and "no violation state created" are different facts
#       and the old lane could not tell them apart.
#
# A premise that does not obtain is a FIXTURE ERROR and exits **3** — not 1, and deliberately not 2
# (bash returns 2 for a script SYNTAX ERROR; squatting on it would make a rotted anchor announce
# itself as a benign fixture issue and send the reader hunting mtimes instead of reading the parse
# error — the same triage misdirection this file exists to remove). The first draft of this
# repair printed a distinct message and then folded it into the same `FAILED` flag as a real verdict
# mismatch — i.e. it reproduced, one layer up, the exact defect it was fixing: the two states were
# distinguishable in the log and identical at the interface CI actually gates on (the exit code / red
# X). Someone triaging from the run summary would land back in the ambiguity this file exists to
# remove. Caught by an isolated Wave-1 challenger, 2026-08-02.
PAST_STAMP=200001010000.00   # absolute, deterministic, unambiguously before any file written now
PREMISE_FAILED=0

# Human-readable on both platforms: GNU prints a date for %y, BSD's %Fm prints a raw epoch, so the
# BSD branch asks for a formatted date instead — the whole point of this line is eyeballing.
_mtime_h() {
  stat -c %y "$1" 2>/dev/null || stat -f "%Sm" -t "%Y-%m-%d %H:%M:%S" "$1" 2>/dev/null || echo "?"
}

_assert_newer() {  # $1=expected-newer  $2=reference  $3=lane label — returns 1 if premise fails
  local newer="$1" ref="$2" label="$3" hits
  hits=$(find "$(dirname "$newer")" -maxdepth 1 -type f -name "$(basename "$newer")" \
           -newer "$ref" 2>/dev/null | wc -l | tr -d ' ')
  echo "   ↳ premise $label: $(basename "$newer")=$(_mtime_h "$newer")  vs  $(basename "$ref")=$(_mtime_h "$ref")  → newer-hits=$hits"
  if [ "$hits" -ne 1 ]; then
    echo "❌ $label — FIXTURE PREMISE NOT ESTABLISHED: $(basename "$newer") is not newer than $(basename "$ref")"
    echo "     the lane's input state was never created, so its verdict would mean nothing (not a gate defect)"
    PREMISE_FAILED=1
    return 1
  fi
  return 0
}

# MECHANISM MEASUREMENT (diagnostic — always prints, never a verdict, never sets FAILED).
# The repair above makes the lanes deterministic regardless of why the old ones flaked, which is
# correct but leaves the original question open: did ubuntu-latest ever actually hand two
# back-to-back writes the SAME mtime? The repaired lanes cannot answer it — they stamp the files
# explicitly, so they measure the fixture, not the platform. This reproduces the OLD two-write shape
# in a loop and counts how often `find -newer` (the subject's own instrument) sees no separation.
# It costs one loop and settles a hypothesis the code otherwise has to keep labelling UNMEASURED.
# Reading it: ties=0 on the runner where the flake happened refutes the coarse-granularity story and
# the real cause is still open; ties>0 confirms it. Either way the number is the point, not a pass.
#
# The probe carries its own CONTROL, because its failure direction is the confirming one:
# "both find calls returned nothing" is what a TIE looks like — and also what a BROKEN find looks
# like (missing dir, failed mktemp, permission error; stderr is discarded). Without a control, any
# breakage of the instrument would print a large tie count and read as confirmation of the very
# hypothesis it was built to test. So a known-POSITIVE pair (deterministically separated by
# `touch -t`) is measured on the same instrument, before and after the loop. Control failure →
# the count is withheld and the probe reports UNCALIBRATED. A number is never printed without it.
_probe_control() {  # $1=dir — returns 0 iff find -newer can separate a deliberately separated pair
  printf 'x\n' > "$1/ctl_old"; printf 'y\n' > "$1/ctl_new"
  touch -t "$PAST_STAMP" "$1/ctl_old"
  [ "$(find "$1" -maxdepth 1 -name ctl_new -newer "$1/ctl_old" 2>/dev/null | wc -l | tr -d ' ')" = "1" ] \
    && [ "$(find "$1" -maxdepth 1 -name ctl_old -newer "$1/ctl_new" 2>/dev/null | wc -l | tr -d ' ')" = "0" ]
}
_granularity_probe() {
  local reps=200 ties=0 i P a b
  P=$(mktemp -d) || { echo "   ↳ mtime granularity probe: UNCALIBRATED (mktemp -d failed) — no count reported"; return 0; }; : "${P:?fixture root unset — refusing to run git in cwd}"
  if ! _probe_control "$P"; then
    rm -rf "$P"
    echo "   ↳ mtime granularity probe: UNCALIBRATED (find -newer could not separate a deliberately separated pair) — no count reported"
    return 0
  fi
  for i in $(seq 1 "$reps"); do
    printf 'a\n' > "$P/a"; printf 'b\n' > "$P/b"     # the old shape: two consecutive writes
    a=$(find "$P" -maxdepth 1 -name b -newer "$P/a" 2>/dev/null | wc -l | tr -d ' ')
    b=$(find "$P" -maxdepth 1 -name a -newer "$P/b" 2>/dev/null | wc -l | tr -d ' ')
    [ "$a" = "0" ] && [ "$b" = "0" ] && ties=$((ties + 1))
  done
  if ! _probe_control "$P"; then     # still working at the END — a mid-loop break cannot pass silently
    rm -rf "$P"
    echo "   ↳ mtime granularity probe: UNCALIBRATED (control failed after the loop) — no count reported"
    return 0
  fi
  rm -rf "$P"
  echo "   ↳ mtime granularity probe ($(uname -s), control OK): $ties/$reps consecutive write-pairs were INDISTINGUISHABLE to find -newer"
}
_granularity_probe

T=$(_fixture 1 '- harvest-loop 실행 완료')
CARD_F="$T/tracks/_meta/reference_next_session_starter.md"
ART_F="$T/tracks/_meta/fh_completed_${TODAY}.md"

# ⑤-N: an artifact newer than the card is the bug class the invariant exists to catch.
touch -t "$PAST_STAMP" "$CARD_F"   # push the CARD into the past — separation no longer racy
if _assert_newer "$ART_F" "$CARD_F" "⑤-N"; then
  if bash "$CHECK" "$T" >/dev/null 2>&1; then
    echo "❌ ⑤-N  artifact newer than card → expected exit 1, got 0 (card-last not enforced)"
    FAILED=1
  else
    echo "✅ ⑤-N  artifact newer than card → exit 1 (card-last enforced)"
  fi
fi

# ⑤-P: the negative control. Same premise hazard mirrored — if the two files tie here the lane
# passes for the WRONG reason (a false clean), which is why this direction needs the control too.
touch -t "$PAST_STAMP" "$ART_F"    # now push the ARTIFACT into the past; card becomes newest
touch "$CARD_F"
if _assert_newer "$CARD_F" "$ART_F" "⑤-P"; then
  if bash "$CHECK" "$T" >/dev/null 2>&1; then
    echo "✅ ⑤-P  card newest → exit 0"
  else
    echo "❌ ⑤-P  card newest → expected exit 0, got 1 (over-blocking: trains --no-verify)"
    bash "$CHECK" "$T" 2>&1 | sed 's/^/     /'
    FAILED=1
  fi
fi

# ⑤-T: the tie. This is the state neither ⑤ lane above can produce and neither the old fixture nor
# the new one exercises — card and artifact with the EXACT same mtime, where `-newer` is false in
# both directions and ⑤ therefore reports card-last holds without the ordering ever having been
# established. The subject now surfaces it as an advisory. Two things are asserted, and the second
# matters as much as the first: the tie is REPORTED, and it does NOT block (a close gate that
# blocks on a healthy same-tick write trains the override reflex that disarms it).
touch -r "$CARD_F" "$ART_F"   # copy the card's mtime exactly — the tie, deterministically
if [ -n "$(find "$ART_F" -newer "$CARD_F" 2>/dev/null)" ] || [ -n "$(find "$CARD_F" -newer "$ART_F" 2>/dev/null)" ]; then
  echo "❌ ⑤-T — FIXTURE PREMISE NOT ESTABLISHED: touch -r did not produce an exact mtime tie"
  PREMISE_FAILED=1
else
  echo "   ↳ premise ⑤-T: exact mtime tie established ($(_mtime_h "$CARD_F"))"
  out=$(bash "$CHECK" "$T" 2>/dev/null); rc=$?
  # Assert the EXACT literal the pre-push hook greps ('⚠️  ⑤ tie'), and that BOTH lines carry it —
  # the per-file warning and the summary that says what to do about it. Grepping a looser string
  # here would let an emitter edit keep this lane green while the advisory vanished from, or arrived
  # decapitated at, the production push surface. The anchor must assert what the caller depends on,
  # not merely what the subject happens to print (cross-family finding, 2026-08-02).
  tie_lines=$(printf '%s\n' "$out" | grep -c '⚠️  ⑤ tie')
  if [ "$tie_lines" -ge 2 ]; then
    if [ "$rc" -eq 0 ]; then
      echo "✅ ⑤-T  exact mtime tie → surfaced as advisory, exit 0 (diagnosed, not blocked)"
    else
      echo "❌ ⑤-T  tie surfaced but exit $rc — the probe is blocking; it is advisory by design"
      FAILED=1
    fi
  else
    echo "❌ ⑤-T  exact mtime tie NOT surfaced — ⑤ reports card-last holds on an ordering it never established"
    printf '%s\n' "$out" | sed 's/^/     /'
    FAILED=1
  fi
fi
rm -rf "$T"


# ─────────────────────────────────────────────────────────────────────────────
# ⑤-C CARRY-OVER lanes — 카드 재작성이 «아직 안 온 기한» 을 날렸는가.
#
# WHY (2026-08-24, 실측 손실 1건 — 이 레인이 그 결함의 회귀 앵커다): ⑤ 재작성이 delta update 가
# 아니라 새로 쓰기가 되어 미완·시각박힌 항목이 통째로 사라졌다(그날 저녁 게시, 다음날 GeekNews,
# 14일 referrer 측정, 08-26 미팅). 세션은 "BEFORE 172 → AFTER 101" 이라는 diff 를 내고도
# «줄었다» 만 말하고 «무엇이 빠졌나» 는 보지 않았다. 운영자가 물어서 발견 — 자력 아니다.
# 🟥 tier 문제가 아니라 WIRING 문제였다: 카드 규율은 「완료 항목이 남는 게 버그」라고 한 방향만
# 적고, 그 역방향은 검사가 0줄이었다. base op 이 살리언스에만 얹혀 있었으므로
# sonnet_floor_doctrine §tier-gated base op = defect.
#
# Lanes (각각 게이트가 옳게 판정해야 하는 결정이지 스모크가 아니다):
#   ⑤-C-N  이전 카드의 미래 기한이 오늘 카드에 없음        → ❌ MUST fire (유실 지목)
#   ⑤-C-P  그 기한이 오늘 카드에 살아 있음                 → ✅ must NOT fire (오탐 없음)
#   ⑤-C-L  카드엔 없지만 오늘 fh_completed 에 있음         → ✅ 완료 처리 경로로 통과
#           (「이 항목을 지워도 되나」를 판정하지 않는다 — 채널 검사지 결론 검사가 아니다)
#   ⑤-C-S  companion store 부재                            → ⬜ SKIPPED, **초록 아님**
#           (not-found ≠ 0. 미측정을 PASS 로 접으면 이 프로브 전체가 장식이 된다)
#
# 🟥 픽스처는 «뚫리는 표기» 로 고른다: 미래 날짜를 **MM-DD 축약형** 으로 둔다. YYYY-MM-DD 만
# 잡는 반쪽 구현은 ⑤-C-N 에서 통과해버린다 — 실제 카드가 「08-26 미팅」처럼 축약형을 쓴다.
_carry_fixture() {  # $1=오늘카드 본문  $2=fh_completed 본문(빈 문자열=파일 없음)  → "REPO|STORE"
  local card_body="$1" done_body="$2" T S FUT
  T=$(mktemp -d); : "${T:?fixture root unset — refusing to run git in cwd}"; S=$(mktemp -d); : "${S:?fixture root unset — refusing to run git in cwd}"
  ( cd "$T" && git init -q . && git config user.email a@l && git config user.name a \
    && echo x > unrelated.txt && git add -A && git commit -qm fixture ) >/dev/null 2>&1
  mkdir -p "$T/tracks/_meta"
  printf '%s\n' "$card_body" > "$T/tracks/_meta/reference_next_session_starter.md"
  [ -n "$done_body" ] && printf '%s\n' "$done_body" > "$T/tracks/_meta/fh_completed_${TODAY}.md"
  # companion store: 어제 날짜로 커밋된 «이전 카드» 미러 하나
  FUT=$(date -d '+2 days' '+%m-%d' 2>/dev/null || date -v+2d '+%m-%d')
  ( cd "$S" && git init -q . && git config user.email a@l && git config user.name a \
    && mkdir -p tracks-meta \
    && printf '기한 %s 미팅 안건 [B]\n' "$FUT" > tracks-meta/reference_next_session_starter.md \
    && git add -A \
    && GIT_AUTHOR_DATE='2020-01-01T00:00:00' GIT_COMMITTER_DATE='2020-01-01T00:00:00' \
       git commit -qm prior ) >/dev/null 2>&1
  printf '%s|%s' "$T" "$S"
}
_carry_future() { date -d '+2 days' '+%m-%d' 2>/dev/null || date -v+2d '+%m-%d'; }

_carry_lane() {  # $1=name $2=pattern $3=expect $4="REPO|STORE" $5=extra-env(옵션)
  local name="$1" pat="$2" expect="$3" pair="$4" env5="${5:-}" T S out hit
  T="${pair%%|*}"; S="${pair##*|}"
  if [ ! -d "$T/tracks/_meta" ] || [ ! -d "$S/.git" ]; then
    echo "❌ $name — FIXTURE ERROR: 픽스처가 안 만들어졌다"
    PREMISE_FAILED=1; rm -rf "$T" "$S"; return
  fi
  if [ -n "$env5" ]; then
    out=$(env "$env5" FH_COMPANION_STORE="$S" bash "$CHECK" "$T" 2>/dev/null)
  else
    out=$(FH_COMPANION_STORE="$S" bash "$CHECK" "$T" 2>/dev/null)
  fi
  hit=0; printf '%s\n' "$out" | grep -q "$pat" && hit=1
  rm -rf "$T" "$S"
  if [ "$hit" = "$expect" ]; then
    echo "✅ $name (hit=$hit, expected=$expect)"
  else
    echo "❌ $name — hit=$hit, expected=$expect"
    printf '%s\n' "$out" | grep '⑤-C' | sed 's/^/     /'
    FAILED=1
  fi
}

_CF=$(_carry_future)
_carry_lane "⑤-C-N 미래 기한 유실 → 지목한다" "❌ ⑤-C carry-over 유실" 1 \
  "$(_carry_fixture '# card' '')"
_carry_lane "⑤-C-P 기한이 카드에 살아있음 → 조용" "❌ ⑤-C carry-over 유실" 0 \
  "$(_carry_fixture "# card
이월: $_CF 미팅 안건 [B]" '')"
_carry_lane "⑤-C-L 완료로그에 있음 → 통과" "❌ ⑤-C carry-over 유실" 0 \
  "$(_carry_fixture '# card' "- ✅ $_CF 미팅 — 취소 확정")"

# ⑤-C-Y*: the year end, with a fixed clock. Until 2026-12-30 «01-03» read as past on 12-30, so a January deadline could be
# dropped in silence — and ⑤-C-N above, which writes today+2, turned red only on the last two days of a year.
_year_lane() {  # $1=name $2=today(YYYY-MM-DD) $3=date on the prior card $4=expect
  local bin pair S; bin=$(mktemp -d); : "${bin:?}"
  printf '#!/bin/sh\ncase "$*" in +%%Y-%%m-%%d) echo %s ;; +%%m-%%d) echo %s ;; *) exec /bin/date "$@" ;; esac\n' "$2" "${2#*-}" > "$bin/date"
  chmod +x "$bin/date"
  pair="$(_carry_fixture '# card' '')"; S="${pair##*|}"
  ( cd "${S:?}" && printf '기한 %s 미팅 안건 [B]\n' "$3" > tracks-meta/reference_next_session_starter.md && git add -A \
    && GIT_AUTHOR_DATE='2020-01-02T00:00:00' GIT_COMMITTER_DATE='2020-01-02T00:00:00' git commit -qm year ) >/dev/null 2>&1
  # a silent lane must show the check's own ✅ line: «no report» alone would also hold when the check never ran
  if [ "$4" -eq 1 ]; then _carry_lane "$1" "❌ ⑤-C carry-over 유실: 이전 카드의 미래 기한 '$3'" 1 "$pair" "PATH=$bin:$PATH"
  else _carry_lane "$1" "✅ ⑤-C 이전 카드의 미래 기한이 전부" 1 "$pair" "PATH=$bin:$PATH"; fi
  rm -rf "$bin"
}
_year_lane "⑤-C-Y1 12-30, 카드의 01-03 → 지목한다" 2026-12-30 01-03 1
_year_lane "⑤-C-Y2 12-30, 카드의 03-05 → 지난 날로 둔다" 2026-12-30 03-05 0
_year_lane "⑤-C-Y3 06-15, 카드의 01-03 → 지난 날로 둔다" 2026-06-15 01-03 0
_year_lane "⑤-C-Y4 06-15, 카드의 12-30 → 지목한다(전과 같음)" 2026-06-15 12-30 1
_year_lane "⑤-C-Y5 12-30, 연도 적힌 2026-01-03 → 지난 날" 2026-12-30 2026-01-03 0
_year_lane "⑤-C-Y6 10-31, 카드의 02-28 → 지난 날로 둔다" 2026-10-31 02-28 0
_year_lane "⑤-C-Y7 11-01, 카드의 02-28 → 지목한다" 2026-11-01 02-28 1
_year_lane "⑤-C-Y8 12-30, 날짜가 아닌 00-15 → 조용" 2026-12-30 00-15 0

# ⑤-C-S: companion store 부재는 SKIPPED 여야 하고 **✅ 여서는 안 된다**.
_T4=$(mktemp -d); : "${_T4:?fixture root unset — refusing to run git in cwd}"
( cd "$_T4" && git init -q . && git config user.email a@l && git config user.name a \
  && echo x > u.txt && git add -A && git commit -qm f ) >/dev/null 2>&1
mkdir -p "$_T4/tracks/_meta"; printf '# card\n' > "$_T4/tracks/_meta/reference_next_session_starter.md"
_out4=$(FH_COMPANION_STORE=/tmp/__no_such_store__ bash "$CHECK" "$_T4" 2>/dev/null)
if printf '%s\n' "$_out4" | grep -q '⬜ ⑤-C SKIPPED (not PASS)'; then
  if printf '%s\n' "$_out4" | grep -q '✅ ⑤-C'; then
    echo "❌ ⑤-C-S  SKIPPED 인데 ✅ 도 같이 찍었다 — 미측정을 초록으로 접고 있다"; FAILED=1
  else
    echo "✅ ⑤-C-S companion store 부재 → SKIPPED(not PASS), 초록 아님"
  fi
else
  echo "❌ ⑤-C-S  store 부재를 SKIPPED 로 표기하지 않았다 — not-found 를 0 으로 렌더한다"
  printf '%s\n' "$_out4" | grep '⑤-C' | sed 's/^/     /'
  FAILED=1
fi
rm -rf "$_T4"

# Premise failure is reported FIRST and with its own exit code: it says "this run's verdicts are
# meaningless", which is a different instruction to the reader than "the gate is broken". Collapsing
# them into one red X is what made the original CI flake unreadable.
# ── ENV-ISO — an inherited FH_COMPANION_STORE must not reach an unguarded $CHECK call ─────────
# known-pair: a hostile store that WOULD trigger ⑤-C (its prior card carries a future date the
# fixture card lacks) must produce SKIPPED, not a carry-over FAIL. POS arm first: prove the
# hostile store really is hostile by feeding it to $CHECK ON PURPOSE.
_ei=$(mktemp -d); : "${_ei:?fixture root unset — refusing to run git in cwd}"
mkdir -p "$_ei/store/tracks-meta" "$_ei/work/tracks/_meta"
( cd "$_ei/store" && git init -q . && git config user.email l@l && git config user.name l
  printf 'prior card\n- 2099-12-31 기한\n' > tracks-meta/reference_next_session_starter.md
  git add -A >/dev/null 2>&1 && GIT_AUTHOR_DATE="2020-01-01T00:00:00" GIT_COMMITTER_DATE="2020-01-01T00:00:00" git commit -qm seed ) >/dev/null 2>&1
printf 'today card, no future date\n' > "$_ei/work/tracks/_meta/reference_next_session_starter.md"
( cd "$_ei/work" && git init -q . ) >/dev/null 2>&1
_ei_pos=$(FH_COMPANION_STORE="$_ei/store" bash "$CHECK" "$_ei/work" 2>/dev/null | grep -c "⑤-C carry-over 유실")
_ei_neg=$(FH_COMPANION_STORE="$_ei/store" env FH_COMPANION_STORE="$_ei/store" sh -c 'unset FH_COMPANION_STORE; export FH_COMPANION_STORE=""; bash "$0" "$1" 2>/dev/null' "$CHECK" "$_ei/work" | grep -c "⑤-C SKIPPED")
if [ "$_ei_pos" -ge 1 ]; then
  echo "✅ ENV-ISO POS: the hostile store DOES trigger ⑤-C when handed in ($_ei_pos) — the arm is potent"
  if [ "$_ei_neg" -ge 1 ]; then echo "✅ ENV-ISO: with the suite's guard applied, ⑤-C SKIPs instead of comparing a foreign card"
  else { echo "❌ ENV-ISO: guard did not hold — an inherited store still reached \$CHECK"; FAILED=1; }; fi
else
  { echo "❌ ENV-ISO POS arm inert (hostile store triggered nothing) — the negative result below is UNINTERPRETABLE"; FAILED=1; }
fi
rm -rf "$_ei"

if ! lane_stub_env_used gh; then
  echo "❌ lane_stub_env: gh 스텁이 한 번도 안 불렸다 — 체커가 다른 gh 를 골랐다(PATH 가림)"; FAILED=1
fi
rm -rf "$_LS_DIR"
if [ "$PREMISE_FAILED" -ne 0 ]; then
  echo "SESSION-CLOSE LANES: FIXTURE ERROR — a lane's input state was never created; this run's ⑤ verdicts prove nothing (exit 3 ≠ gate failure)"
  exit 3
fi
if [ "$FAILED" -ne 0 ]; then
  echo "SESSION-CLOSE LANES: FAIL — the gate's instrument is miscalibrated"
  exit 1
fi
echo "SESSION-CLOSE LANES: PASS (12 core + year-end 8 + ENV-ISO 2)"
exit 0

