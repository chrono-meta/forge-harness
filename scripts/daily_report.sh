#!/usr/bin/env bash
# daily_report.sh — 어제 무엇을 했는지 **LLM 없이** 집계한다.
#
# ── 왜 (복원 기록) ──
#   이 스크립트는 2026-08-29 에 한 번 돌아 `tracks/_meta/daily_report_2026-08-28.md` 를 냈고,
#   그 뒤 **사라졌다** — git 이력에 추가된 적이 없고(`--diff-filter=A --all` 0건) plist 도
#   설치돼 있지 않았다. 그런데 운영자의 로컬 바인딩은 「매일 07:30 launchd」로 적어두고 있었다.
#   🟥 **규칙이 자기 기계를 잘못 서술하는** 형태다(`[[feedback_rule_misdescribes_its_own_machine]]`).
#   `launchd_wiring_check.sh` 를 지은 날 그 검사가 이걸 찾아냈다. 이 파일은 그 복원이고,
#   명세는 둘에서 왔다 — 운영자 바인딩(집계 대상·경로·오버라이드)과 **살아남은 산출물 1건**(포맷).
#
# ── 하는 것 / 안 하는 것 ──
#   ✅ `~/projects/*` 의 git 레포에서 **어제 하루** 본인 커밋을 모은다 (LLM 호출 0)
#   ✅ 그날의 `tracks/_meta/fh_completed_<날짜>.md` 를 통째로 싣는다
#   🟥 판단하지 않는다. 요약하지 않는다. **집계만** 한다 — 판단이 섞이면 그날의 기록이 아니라
#      그날에 대한 «해석»이 되고, 나중에 인용할 때 무엇이 사실인지 안 갈린다.
#
# ── 멱등 ──
#   「어제」는 **실행 시각 기준으로 매번 재계산**한다. 같은 날 여러 번 돌려도 같은 파일을
#   덮어쓸 뿐이다. 그래서 재실행이 안전하고, launchd 가 밀린 잡을 깨어나서 돌려도 문제없다.
#
# ── 사용 ──
#   bash scripts/daily_report.sh              # 어제분
#   DR_DATE=2026-08-28 bash scripts/daily_report.sh   # 특정 날짜(테스트/보정)
#   DR_AUTHOR=<email> bash scripts/daily_report.sh    # author 필터 오버라이드
#   bash scripts/daily_report.sh --self-test

set -uo pipefail
FH="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
PROJECTS="${DR_PROJECTS:-$HOME/projects}"

# ─────────────────────────────────────────────────────────────────────
# yesterday — 🟥 date(1) 은 GNU/BSD 가 문법이 다르다. 순서만으로 고치면 플랫폼이 하나 더
#   늘 때 또 깨지므로, **결과가 YYYY-MM-DD 인지 검증**까지 한다. 못 얻으면 빈 문자열을
#   돌려주고 호출부가 죽는다 — 틀린 날짜로 조용히 도는 것보다 낫다.
#   (같은 함정을 sync-from-be.sh:116 · digest_landing_check.sh 가 이미 주석으로 남겼다.)
# ─────────────────────────────────────────────────────────────────────
yesterday() {
  local d
  d="$(date -v-1d +%Y-%m-%d 2>/dev/null)" || d=""          # BSD/macOS
  case "$d" in ????-??-??) printf '%s' "$d"; return 0 ;; esac
  d="$(date -d 'yesterday' +%Y-%m-%d 2>/dev/null)" || d=""  # GNU
  case "$d" in ????-??-??) printf '%s' "$d"; return 0 ;; esac
  printf ''
}

# author_filter — 누구의 커밋을 모으나.
#   🟥 **레포 로컬 user.email 이 전역과 다를 수 있다** — 실측 2026-08-30: 이 레포는
#   `test@example.com` 인데 전역은 다른 값이고, 원래 리포트는 전역 쪽으로 걸러져 있었다.
#   조용히 틀린 사람으로 거르면 「그날 커밋 0건」이 나오고 그건 **미측정을 0 으로 렌더**하는 것이다.
#   그래서 값을 고르되 **불일치를 헤더에 표면화**한다(고르는 건 기계, 판단은 사람).
author_filter() {
  [ -n "${DR_AUTHOR:-}" ] && { printf '%s' "$DR_AUTHOR"; return 0; }
  git -C "$FH" config user.email 2>/dev/null || true
}
author_note() {
  [ -n "${DR_AUTHOR:-}" ] && { printf 'DR_AUTHOR 지정'; return 0; }
  local loc glob
  loc="$(git -C "$FH" config --local user.email 2>/dev/null || true)"
  glob="$(git config --global user.email 2>/dev/null || true)"
  if [ -n "$loc" ] && [ -n "$glob" ] && [ "$loc" != "$glob" ]; then
    printf '🟥 레포 로컬(%s) ≠ 전역(%s) — 의도한 쪽이 아니면 DR_AUTHOR 로 지정해라' "$loc" "$glob"
  else
    printf '레포 설정'
  fi
}

# repo_commits — 한 레포의 그날 커밋. 없으면 **빈 출력**이고, 호출부가 「없음」을 적는다.
#   🟥 «커밋 0건»과 «레포가 아님»을 같은 침묵으로 내지 않는다 — 호출부에서 갈라 적는다.
repo_commits() {
  local repo="$1" day="$2" who="$3"
  # 🟥 `-E` 가 없으면 `--author` 는 **BRE** 라 `|` 가 리터럴이 되고, 여러 신원을 한 필터로
  #    묶으려는 순간 **조용히 0건**이 나온다(실측 2026-08-30: `-E` 117건 vs 기본 0건).
  #    「커밋이 없었다」와 구분이 안 되는 실패라 이 스크립트에서 가장 위험한 자리였다.
  #    ⚠️ 컨트롤만 보면 못 잡는다 — 없는 author 는 두 모드 모두 0 을 낸다.
  #    known-positive(실재하는 다중 신원)를 같이 재야 갈린다.
  git -C "$repo" log -E --all --no-merges \
      --since="${day} 00:00:00" --until="${day} 23:59:59" \
      ${who:+--author="$who"} \
      --pretty=format:'  - %h %s (%cr)' 2>/dev/null
}

build() {
  local day="$1" out="$2" who; who="$(author_filter)"
  {
    printf '# Daily Report — %s (어제)\n\n' "$day"
    printf '> Generated %s by scripts/daily_report.sh · author filter: %s (%s)\n\n' \
           "$(date '+%Y-%m-%d %H:%M')" "${who:-<없음 — 전체 author>}" "$(author_note)"
    printf '## Git commits\n\n'
    local any=0 d name c
    for d in "$PROJECTS"/*/; do
      [ -d "$d/.git" ] || continue
      name="$(basename "$d")"
      c="$(repo_commits "$d" "$day" "$who")"
      [ -n "$c" ] || continue
      any=1
      printf '### %s\n%s\n\n' "$name" "$c"
    done
    [ "$any" = 1 ] || printf '_그날 %s 명의 커밋이 없다._\n\n' "${who:-(전체)}"

    local fc="$FH/tracks/_meta/fh_completed_${day}.md"
    printf '## FH 완료 로그 (fh_completed_%s.md)\n\n' "$day"
    printf '> 잡은 것: %s\n\n' "$(catch_line "$fc")"
    if [ -f "$fc" ]; then
      cat "$fc"
    else
      # 🟥 부재를 「한 일이 없다」로 렌더하지 않는다. 파일이 없는 것과 빈 것은 다르다.
      printf '_파일 없음: `tracks/_meta/fh_completed_%s.md` — 기록이 «없다»이지 «일이 없었다»가 아니다._\n' "$day"
    fi
  } > "$out"
}

# 그날 마감 기록의 «잡은 것» 절 상태 한 줄 (2026-12-16). 판정은 catch_tally.py 의 parse_section 그대로 — 파서 두 벌을 두지 않는다.
# 🟥 미기록 · 못 셈은 0 이 아니다. 머리줄에 덧말이 붙어 절로 안 읽히는 경우(12-16 실측)는 따로 이름 붙인다.
catch_line() {
  local fc="$1"
  [ -f "$fc" ] || { printf '🟥 미기록 — 마감 파일이 없다(0 이 아니다)'; return 0; }
  python3 - "$FH/scripts" "$fc" <<'PY' 2>/dev/null || printf '⚠️ 못 셈 — catch_tally.py 로 읽지 못했다(0 이 아니다)'
import re, sys
sys.path.insert(0, sys.argv[1])
import catch_tally as c
text = open(sys.argv[2], encoding="utf-8").read()
state, rows, invalid = c.parse_section(text)
if state == "ROWS":
    out = "%d건" % len(rows)
elif state == "ZERO":
    out = "0건(살펴본 범위가 적혀 있음)"
elif any(re.match(r"^#+\s*(잡은 것|Catches)", l) and not c.HEAD_RE.match(l) for l in text.splitlines()):   # 바른 머리줄은 여기 안 온다(codex R1)
    out = "⚠️ 머리줄이 형식 밖 — «## 잡은 것» 뒤에 덧말이 붙었거나 단계가 달라 절로 읽히지 않는다(0 이 아니다)"
elif any(c.HEAD_RE.match(l) for l in text.splitlines()):
    out = "🟥 미기록 — «## 잡은 것» 절은 있으나 읽을 행이 없다(0 이 아니다)"
else:
    out = "🟥 미기록 — «## 잡은 것» 절이 없다(0 이 아니다)"
if invalid:
    out += " · ⚠️ 형식 밖 줄 %d개" % len(invalid)
print(out, end="")
PY
}

notify() {  # best-effort. 실패해도 리포트는 이미 디스크에 있다.
  command -v osascript >/dev/null 2>&1 || return 0
  osascript -e "display notification \"$1\" with title \"FH Daily Report\"" >/dev/null 2>&1 || true
}

self_test() {
  local T; T="$(mktemp -d)" || return 10
  local P=0 F=0
  chk(){ if [ "$2" = "$3" ]; then P=$((P+1)); echo "  ✅ $1"; else F=$((F+1)); echo "  ❌ $1 (got=$2 want=$3)"; fi; }

  local y; y="$(yesterday)"
  case "$y" in ????-??-??) chk "L1 yesterday 가 YYYY-MM-DD 를 낸다(플랫폼 무관)" ok ok ;;
               *)          chk "L1 yesterday 가 YYYY-MM-DD 를 낸다(플랫폼 무관)" "[$y]" ok ;; esac
  # 컨트롤: 오늘과 «달라야» 한다. 같으면 -v-1d/-d 가 무시된 것이고 그건 조용한 실패다.
  local today; today="$(date +%Y-%m-%d)"
  if [ "$y" != "$today" ]; then chk "L1-CTRL 어제 ≠ 오늘 (오프셋이 실제로 먹었다)" diff diff
  else chk "L1-CTRL 어제 ≠ 오늘 (오프셋이 실제로 먹었다)" same diff; fi

  # 픽스처 레포 — 실제 커밋을 만들어 집계가 «잡는지» 본다(빈 레포로는 아무것도 증명 못 한다)
  # 🟥 신원은 `git config` 로 못 고정한다 — `GIT_AUTHOR_*` **환경변수가 repo config 를 이긴다**,
  #    그리고 자동화 환경(클라우드 세션·CI 러너)은 그것을 **미리 export 해 둔다**. 실측
  #    2026-09-21, 갓 클론한 컨테이너: 이 픽스처의 커밋이 `me <me@t>` 가 아니라 그 환경의
  #    신원으로 찍혀 L2 known-positive 가 miss 를 냈다. 그러면 known-negative(L3)는 **여전히
  #    초록**이다 — 아무것도 안 잡히면 「다른 author 는 안 잡는다」도 참이기 때문이다. 즉
  #    known-positive 하나가 없었으면 죽은 계기가 조용히 8/8 을 냈다. 명시적으로 덮어쓴다.
  mkdir -p "$T/projects/demo" && ( cd "$T/projects/demo" && git init -q . \
    && git config user.email me@t && git config user.name me \
    && echo x > a.txt && git add a.txt \
    && GIT_AUTHOR_NAME=me GIT_AUTHOR_EMAIL=me@t \
       GIT_COMMITTER_NAME=me GIT_COMMITTER_EMAIL=me@t \
       GIT_AUTHOR_DATE="$y 12:00:00" \
       GIT_COMMITTER_DATE="$y 12:00:00" git commit -qm "fixture: 어제 커밋" ) >/dev/null 2>&1
  # 계기 교정 — 픽스처가 의도한 신원으로 찍혔나. 안 찍혔으면 아래 L2/L4b 는 «회귀»가 아니라
  #    «계기 오류»다. 둘을 같은 ❌ 로 내면 읽는 쪽이 원인을 틀린 데서 찾는다.
  if [ "$(git -C "$T/projects/demo" log -1 --format='%ae' 2>/dev/null)" != "me@t" ]; then
    echo "  ❌ L0 계기 오류 — 픽스처 커밋의 author 를 고정하지 못했다 (GIT_AUTHOR_* 가 덮였다)."
    echo "     🟥 아래 known-positive 의 miss 는 회귀가 아니라 미측정이다."
    F=$((F+1))
  fi
  local got; got="$(repo_commits "$T/projects/demo" "$y" "me@t")"
  case "$got" in *"fixture: 어제 커밋"*) chk "L2 known-positive: 어제 커밋을 잡는다" hit hit ;;
                 *)                      chk "L2 known-positive: 어제 커밋을 잡는다" miss hit ;; esac
  # known-negative — 다른 author 로 필터하면 안 잡혀야 한다. 없으면 「항상 잡는다」와 구분 안 됨
  local none; none="$(repo_commits "$T/projects/demo" "$y" "someone-else@t")"
  [ -z "$none" ] && chk "L3 known-negative: 다른 author 는 안 잡는다(판별력)" empty empty \
                 || chk "L3 known-negative: 다른 author 는 안 잡는다(판별력)" "nonempty" empty
  # 🟥 다중 신원 정규식이 실제로 먹나 — `-E` 누락이면 여기서 0 이 나온다.
  #    known-negative(없는 author)만으로는 못 잡는다: 두 모드 다 0 이기 때문이다.
  local multi; multi="$(repo_commits "$T/projects/demo" "$y" 'zzz-nobody|me@t')"
  case "$multi" in *"fixture: 어제 커밋"*) chk "L4b 다중 신원 정규식(a|b)이 먹는다 — -E 앵커" hit hit ;;
                   *)                      chk "L4b 다중 신원 정규식(a|b)이 먹는다 — -E 앵커" miss hit ;; esac

  # 날짜 창 — 그저께로 물으면 안 잡혀야 한다
  local other; other="$(repo_commits "$T/projects/demo" "1999-01-01" "me@t")"
  [ -z "$other" ] && chk "L4 다른 날짜 창은 안 잡는다" empty empty \
                  || chk "L4 다른 날짜 창은 안 잡는다" nonempty empty

  # 멱등 — 두 번 돌려 바이트 동일
  DR_PROJECTS="$T/projects" PROJECTS="$T/projects"
  build "$y" "$T/r1.md"; build "$y" "$T/r2.md"
  # Generated 시각 줄만 빼고 비교(그 줄은 의도적으로 매번 다르다)
  if diff <(grep -v '^> Generated' "$T/r1.md") <(grep -v '^> Generated' "$T/r2.md") >/dev/null 2>&1; then
    chk "L5 멱등: 재실행이 같은 내용을 낸다(시각 줄 제외)" same same
  else chk "L5 멱등: 재실행이 같은 내용을 낸다(시각 줄 제외)" diff same; fi

  # author 불일치 표면화 — 조용히 틀린 사람으로 거르는 것이 이 스크립트의 최대 실패다
  local _n; _n="$(DR_AUTHOR=x@y author_note)"
  [ "$_n" = "DR_AUTHOR 지정" ] && chk "L7 DR_AUTHOR 가 있으면 그렇게 표기한다" ok ok \
                               || chk "L7 DR_AUTHOR 가 있으면 그렇게 표기한다" "$_n" ok
  build "$y" "$T/r4.md"
  grep -q 'author filter:' "$T/r4.md" && chk "L8 헤더가 필터를 «항상» 명시한다(침묵 금지)" ok ok \
                                      || chk "L8 헤더가 필터를 «항상» 명시한다(침묵 금지)" missing ok

  # 🟥 부재를 「일이 없었다」로 렌더하지 않는다.
  #    초판은 «어제» 날짜로 검사했는데 이 레포엔 어제자 fh_completed 가 **실재**해서
  #    부재 분기를 한 번도 안 탔다 — 픽스처가 조건 위에 있지 않은 판
  #    (`[[feedback_anchor_can_be_decorative]]` 원인 5). 없는 날짜로 강제한다.
  build "1999-01-01" "$T/r3.md"
  grep -q '기록이 «없다»이지 «일이 없었다»가 아니다' "$T/r3.md" \
    && chk "L6 fh_completed 부재를 «일이 없었다»로 안 적는다" ok ok \
    || chk "L6 fh_completed 부재를 «일이 없었다»로 안 적는다" missing ok
  # 컨트롤: 실재하는 날짜면 그 문구가 «안» 나와야 한다. 없으면 「항상 그 문구」와 구분 안 됨.
  local _real; _real="$FH/tracks/_meta/fh_completed_${y}.md"
  if [ -f "$_real" ]; then
    grep -q '기록이 «없다»이지' "$T/r1.md" \
      && chk "L6-CTRL 실재하면 부재 문구가 안 나온다(판별력)" 나옴 안나옴 \
      || chk "L6-CTRL 실재하면 부재 문구가 안 나온다(판별력)" 안나옴 안나옴
  else
    echo "  ⏭  L6-CTRL SKIP — 어제자 fh_completed 가 없어 컨트롤 성립 불가 (**통과 아님**)"
  fi

  # L9 «잡은 것» 한 줄 — 네 상태를 서로 다른 출력으로 가른다(미기록을 0 으로 적지 않는다)
  printf '## 잡은 것\n| 결함 | 잡은 방법 | 놓친 쪽 | 근거 |\n|---|---|---|---|\n| x | self | author | #1 |\n' > "$T/c_rows.md"
  printf '## 잡은 것\n0건 — 문서 PR 하나만 봄\n' > "$T/c_zero.md"
  printf '# 그날\n- 한 일\n' > "$T/c_none.md"
  printf '## 잡은 것 (오후 갈래)\n| x | self | author | #1 |\n' > "$T/c_near.md"
  case "$(catch_line "$T/c_rows.md")" in "1건") chk "L9 known-positive: 표 한 줄 → 1건" ok ok ;; *) chk "L9 known-positive: 표 한 줄 → 1건" "$(catch_line "$T/c_rows.md")" ok ;; esac
  case "$(catch_line "$T/c_zero.md")" in 0건*) chk "L9b 범위 적은 0건 → 0건" ok ok ;; *) chk "L9b 범위 적은 0건 → 0건" "$(catch_line "$T/c_zero.md")" ok ;; esac
  case "$(catch_line "$T/c_none.md")" in *미기록*) chk "L9c 절 없음 → 미기록(0 아님)" ok ok ;; *) chk "L9c 절 없음 → 미기록(0 아님)" "$(catch_line "$T/c_none.md")" ok ;; esac
  case "$(catch_line "$T/c_near.md")" in *형식\ 밖*) chk "L9d 덧말 붙은 머리줄 → 형식 밖(미기록과 구분)" ok ok ;; *) chk "L9d 덧말 붙은 머리줄 → 형식 밖(미기록과 구분)" "$(catch_line "$T/c_near.md")" ok ;; esac
  case "$(catch_line "$T/no-such.md")" in *"마감 파일이 없다"*) chk "L9e 파일 없음 → 미기록(0 아님)" ok ok ;; *) chk "L9e 파일 없음 → 미기록(0 아님)" "$(catch_line "$T/no-such.md")" ok ;; esac
  printf '## 잡은 것\n0건 —\n' > "$T/c_badzero.md"
  case "$(catch_line "$T/c_badzero.md")" in *"읽을 행이 없다"*"형식 밖 줄 1개") chk "L9g 바른 머리줄 + 범위 없는 0건 → 미기록 · 형식 밖 줄(머리줄 탓 아님)" ok ok ;; *) chk "L9g 바른 머리줄 + 범위 없는 0건 → 미기록 · 형식 밖 줄(머리줄 탓 아님)" "$(catch_line "$T/c_badzero.md")" ok ;; esac
  grep -q '^> 잡은 것: ' "$T/r1.md" && chk "L9f 리포트에 잡은 것 줄이 실린다(배선)" ok ok || chk "L9f 리포트에 잡은 것 줄이 실린다(배선)" missing ok

  rm -rf "$T"
  echo; echo "SELFTEST: $P passed, $F failed"
  [ "$F" = 0 ] || return 1
  return 0
}

case "${1:-run}" in
  --self-test) self_test ;;
  run)
    DAY="${DR_DATE:-$(yesterday)}"
    case "$DAY" in
      ????-??-??) ;;
      *) echo "🟥 날짜를 못 만들었다 — date(1) 이 GNU 도 BSD 도 아니다. 중단한다." >&2; exit 10 ;;
    esac
    mkdir -p "$FH/tracks/_meta"
    OUT="$FH/tracks/_meta/daily_report_${DAY}.md"
    build "$DAY" "$OUT"
    echo "✅ $OUT"
    notify "$DAY 리포트 — $(basename "$OUT")"
    ;;
  *) echo "usage: daily_report.sh [run|--self-test]" >&2; exit 2 ;;
esac
