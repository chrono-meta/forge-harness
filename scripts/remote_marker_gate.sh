#!/usr/bin/env bash
# remote_marker_gate.sh — «플로어 없는 채널» 에서 온 FH 자산 변경이 4축 마커를 **들고 왔나**.
#
# ## 왜 있나 (2026-09-14 실측, 2/2)
#
# 4축 게이트의 기계 플로어는 `templates/.git-hooks/pre-commit` 이고, 그 증거(마커)는
# `tracks/**` 에 산다 — **gitignored 다.** 저작 노드가 이 레포의 작업 트리면 그게 맞다:
# 마커는 로컬에 남고 사람이 읽는다.
#
# 🟥 **그런데 원격 자율 노드는 작업 트리가 휘발한다.** 클라우드 세션이 `claude/*` 브랜치를
#    열고 FH 자산을 커밋하면, 훅이 그쪽에서 돌았든 안 돌았든 **마커는 그 체크아웃과 함께
#    사라진다.** 그리고 CI 필수 체크(`validate`)는 gitignored 파일을 **구조적으로 못 본다.**
#    ⇒ 마커 없는 FH 자산 커밋이 **초록으로** main 에 들어온다.
#
# 실측 (2026-09-14, `claude/` 접두사 머지 PR 전수):
#   #675 (09-07) → knowledge/shared/harness-core/field_verdict_crossfamily_gate.md · 마커 없음
#   #716 (09-14) → plugins/fh-meta/skills/asset-placement-gate/SKILL.md          · 마커 없음
#   2/2. 그리고 이 채널은 **주간 캐이던스로 매주 돈다**(self_evolution_routine.md §5) —
#   「한 번 났다」가 아니라 설계상 매주 나는 구멍이다.
#
# ## 이 검사가 «안» 하는 것 — 경계를 먼저 적는다
#
# 🟥 **형식만 본다. 값의 진위도, enum 멤버십도 안 본다.**
#    enum 정본은 `templates/.git-hooks/pre-commit` 의 `validate_{crossfamily,standpoint,…}_leg`
#    이고 그건 **저작 노드에서** 돈다. 여기서 그 로직을 다시 쓰면 관대함이 갈린 정규화 두 벌이
#    되고, 한쪽만 통과하는 입력이 무음으로 샌다. 그래서 **안 옮긴다.**
#    여기서 주장하는 것은 오직 «기록이 채널을 타고 왔나» — 존재·타입·비공허다.
#    (CLAUDE.md §Mechanization Boundary: 채널은 짓고, 판정은 안 굳힌다.)
#
# 🟥 **그리고 이건 «훅이 돌았다»의 증거가 아니다.** 옮긴 마커와 지어낸 마커는 바이트가 같다.
#    닫는 것은 «조용한 부재» 뿐이고, 그건 지금 0층이라 그것만으로도 값이 있다.
#
# ## 과차단 안 한다 — 채널로 스코핑한다
#
# 이 검사는 **로컬 플로어가 닿지 않는 채널에만** 건다. 보통 브랜치(사람이 이 레포 작업
# 트리에서 커밋)는 pre-commit 이 이미 마커를 하드 차단하므로 여기서 또 물으면
# **만족 불가능한 이중 요구**가 되고(마커는 gitignored 라 PR 본문에 없다) 그건 override 를
# 훈련시킨다. ⇒ 보통 브랜치는 `SKIP (로컬 플로어 관할)`.
#
# 종료코드:  0 = PASS 또는 SKIP  ·  1 = 마커가 안 왔다  ·  10 = HARNESS-ERROR(계기 고장)
#
# 환경변수:
#   RMG_HEAD_REF    git 범위의 끝점 ref  (기본: 현재 브랜치)
#   RMG_CHANNEL_NAME 채널 판정에 쓸 «브랜치 이름» (기본: RMG_HEAD_REF)
#                    🟥 둘을 갈라 둔 이유는 실사용에서 나왔다: `pull_request` 이벤트의 체크아웃은
#                    머지 ref 라 브랜치 이름이 로컬에 없고, 채널 이름은 `github.head_ref` 로만 온다.
#                    하나로 묶어 뒀더니 실물 PR 재현이 **전부 SKIP** 으로 떨어졌다(조용한 통과).
#   RMG_BASE_REF    비교 기준           (기본: origin/main)
#   RMG_BODY_FILE   PR 본문이 담긴 파일 (선택 — 없으면 커밋 메시지만 본다)
#   RMG_PR_LOOKUP   1 이면 BODY_FILE 이 없을 때 그 커밋의 PR 본문을 `gh api` 로 읽는다(push 실행용)
#                   조회 실패 = rc=10 · 이 채널의 PR 없음 = 커밋 메시지만
#   RMG_REPO        owner/name (RMG_PR_LOOKUP=1 일 때 필수) · RMG_GH  gh 실행 파일 (기본: gh — 레인이 가짜를 꽂는다)
#   RMG_CHANNEL_RE  플로어 없는 채널 패턴 (기본: '^claude/')
#   RMG_GUARD_FILE  GUARD_PATHSPEC 정본  (기본: templates/regression_guard.sh)
set -u

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT" || exit 10

HEAD_REF="${RMG_HEAD_REF:-$(git rev-parse --abbrev-ref HEAD 2>/dev/null)}"
BASE_REF="${RMG_BASE_REF:-origin/main}"
CHANNEL_NAME="${RMG_CHANNEL_NAME:-$HEAD_REF}"
CHANNEL_RE="${RMG_CHANNEL_RE:-^claude/}"
GUARD_FILE="${RMG_GUARD_FILE:-templates/regression_guard.sh}"
BODY_FILE="${RMG_BODY_FILE:-}"

say(){ printf '%s\n' "$*"; }

# ── 1. 채널 판정 ──────────────────────────────────────────────────────────────
if [ -z "$CHANNEL_NAME" ]; then
  say "❌ HARNESS-ERROR — 채널 이름이 비었다(detached HEAD 에서 RMG_CHANNEL_NAME 미지정)."
  say "   🟥 이름을 못 읽은 것을 «채널 아님» 으로 렌더하지 않는다."
  exit 10
fi
if ! printf '%s' "$CHANNEL_NAME" | /usr/bin/grep -qE "$CHANNEL_RE"; then
  say "⏭️  SKIP — '$CHANNEL_NAME' 는 플로어 없는 채널이 아니다(패턴 $CHANNEL_RE)."
  say "     로컬 pre-commit 4축 게이트가 관할한다. 여기서 또 묻지 않는다(이중 요구 금지)."
  exit 0
fi
say "📡 플로어 없는 채널: $CHANNEL_NAME  (git 범위: $BASE_REF..$HEAD_REF)"

# ── 2. FH 자산을 건드렸나 — 경로 목록은 «정본에서 뽑는다», 다시 안 적는다 ──────
#    GUARD_PATHSPEC 은 templates/regression_guard.sh 가 정본이고 4축 자산 목록에 맞춰
#    이미 두 번 보정된 배열이다. 여기 복사본을 두면 갈린다.
if [ ! -r "$GUARD_FILE" ]; then
  say "❌ HARNESS-ERROR — 경로 정본을 못 읽는다: $GUARD_FILE"
  say "   🟥 이건 «자산 0개» 가 아니다. 미측정을 통과로 렌더하지 않는다."
  exit 10
fi
PATHSPEC=$(awk '/^GUARD_PATHSPEC=\(/{f=1;next} f&&/^\)/{exit} f' "$GUARD_FILE" \
           | sed -E "s/#.*$//" | sed -E "s/^[[:space:]]*'//; s/'[[:space:]]*$//" \
           | /usr/bin/grep -vE '^[[:space:]]*$')
NPAT=$(printf '%s\n' "$PATHSPEC" | /usr/bin/grep -c . 2>/dev/null)
NPAT=${NPAT:-0}
if [ "$NPAT" -lt 5 ]; then
  say "❌ HARNESS-ERROR — GUARD_PATHSPEC 추출이 $NPAT 개다(5 미만)."
  say "   정본의 배열 표기가 바뀌었거나 파서가 깨졌다. 조용히 «자산 없음» 으로 넘기지 않는다."
  exit 10
fi

git rev-parse --verify -q "$BASE_REF" >/dev/null 2>&1 || {
  say "❌ HARNESS-ERROR — 기준 ref 를 못 찾는다: $BASE_REF (얕은 클론이면 fetch 먼저)"
  exit 10
}

# 🟥 «변경 0» 의 두 얼굴을 가른다 — 2026-09-14 실물 재현에서 실제로 걸렸다.
#    이미 머지된 head 를 그 base 와 비교하면 merge-base 가 head 자신이라 diff 가 **비고**,
#    검사기는 그걸 «FH 자산 미접촉» 으로 렌더한다. 「자산이 없다」와 「비교가 성립 안 한다」가
#    같은 0 으로 보이는 자리다([[feedback_not_found_is_not_zero_family]]).
_h=$(git rev-parse --verify -q "$HEAD_REF^{commit}" 2>/dev/null)
_b=$(git rev-parse --verify -q "$BASE_REF^{commit}" 2>/dev/null)
# 동일 커밋이면 «변경 없음» 이 정직한 답이다(막 자른 브랜치). 과차단 금지 — 아래 퇴화 판정은
# **진부분집합**(head 가 base 보다 «뒤처진» 경우)에만 건다.
if [ -n "$_h" ] && [ "$_h" != "$_b" ] && git merge-base --is-ancestor "$HEAD_REF" "$BASE_REF" 2>/dev/null; then
  say "❌ HARNESS-ERROR — head($HEAD_REF) 가 이미 base($BASE_REF) 의 조상이다. 비교가 성립 안 한다."
  say "   🟥 이 상태의 «변경 0» 은 «자산 미접촉» 이 아니다. 통과로 렌더하지 않는다."
  say "   (머지된 PR 을 사후 재현하려면 base 를 그 시점으로: RMG_BASE_REF=<head>^ )"
  exit 10
fi

# bash 3.2 + set -u 에서 빈 배열 전개는 치명적이라 관용구로 받는다
SPEC_ARGS=()
while IFS= read -r p; do [ -n "$p" ] && SPEC_ARGS+=("$p"); done <<EOF
$PATHSPEC
EOF
# 🟥 `...HEAD` 가 아니라 `..."$HEAD_REF"` 다. 초판이 리터럴 HEAD 를 썼고 **레인 10개가 다
#    통과했다** — 레인은 체크아웃한 브랜치를 그대로 HEAD_REF 로 줘서 둘이 늘 같았기 때문이다.
#    실물 PR 을 사후 재현할 때(체크아웃은 내 브랜치, 과녁은 fetch 한 ref) 처음 갈라졌고,
#    5개짜리 diff 가 93개로 나왔다. 첫 실사용이 레인이 못 본 것을 잡은 자리다.
CHANGED=$(git diff --name-only "$BASE_REF"..."$HEAD_REF" -- ${SPEC_ARGS[@]+"${SPEC_ARGS[@]}"} 2>/dev/null)
NCH=$(printf '%s\n' "$CHANGED" | /usr/bin/grep -c . 2>/dev/null); NCH=${NCH:-0}

if [ "$NCH" -eq 0 ]; then
  say "✅ PASS — FH 자산을 건드리지 않았다 (패턴 $NPAT 개 대조, 일치 0)."
  exit 0
fi
say "📄 FH 자산 $NCH 개를 건드렸다:"
printf '%s\n' "$CHANGED" | sed 's/^/     /'

# ── 3-0. pull_request 실행: PR 본문을 «이벤트» 가 아니라 API 에서 새로 읽는다 (2026-11-23) ──
#    이벤트 본문은 이벤트가 난 순간의 본문이다. 본문을 고치고 «Re-run jobs» 를 눌러도 옛 본문이 다시 실린다 —
#    #1196 은 그래서 PR 을 닫았다 다시 열어야 했다. 아래 지적 기록 검사(4-b)가 본문을 고치게 만드는 검사라
#    이 구멍이 흔해진다. 그래서 번호로 지금 본문을 읽는다.
#    🟥 조회 실패 · 깨진 응답 · 이 채널이 아닌 PR 은 rc=10 — «본문 없음» 으로 접지 않는다.
if [ -z "$BODY_FILE" ] && [ -n "${RMG_PR_NUMBER:-}" ]; then
  GH_BIN="${RMG_GH:-gh}"
  case "$RMG_PR_NUMBER" in ''|*[!0-9]*) say "❌ HARNESS-ERROR — RMG_PR_NUMBER 가 숫자가 아니다: '$RMG_PR_NUMBER'"; exit 10 ;; esac
  [ -n "${RMG_REPO:-}" ] || { say "❌ HARNESS-ERROR — PR 본문 조회에 RMG_REPO 가 없다."; exit 10; }
  PRN_DIR=$(mktemp -d 2>/dev/null) || { say "❌ HARNESS-ERROR — 임시 폴더를 못 만든다"; exit 10; }
  if ! "$GH_BIN" api "repos/$RMG_REPO/pulls/$RMG_PR_NUMBER" > "$PRN_DIR/pr.json" 2> "$PRN_DIR/err.txt"; then
    say "❌ HARNESS-ERROR — PR #$RMG_PR_NUMBER 본문 조회가 실패했다:"
    sed 's/^/     /' "$PRN_DIR/err.txt" | head -5
    say "   🟥 조회 실패를 «본문 없음» 으로 읽지 않는다."
    rm -rf "$PRN_DIR"; exit 10
  fi
  if ! python3 -I -X utf8 - "$PRN_DIR/pr.json" "$CHANNEL_NAME" "$RMG_REPO" "$PRN_DIR/body.txt" 2>> "$PRN_DIR/err.txt" <<'PRPY'
import json, sys
src, ref, repo, out = sys.argv[1:5]
p = json.load(open(src, encoding="utf-8"))
h = p.get("head") if isinstance(p, dict) else None
# the number names exactly one PR of this repo, so its body IS this PR's body — the head ref is checked so a
# wrong number (another branch's PR) is refused; the head repo is not, so a fork PR is read, not refused
if not (isinstance(h, dict) and h.get("ref") == ref):
    raise SystemExit("the PR's head is not this channel (%r)" % (h.get("ref") if isinstance(h, dict) else None))
b = p.get("body")
if b is not None and not isinstance(b, str):
    raise SystemExit("body is not a string or null (%s)" % type(b).__name__)   # codex R1: [] / {} / false read as ""
open(out, "w", encoding="utf-8").write(b or "")
PRPY
  then
    say "❌ HARNESS-ERROR — PR #$RMG_PR_NUMBER 응답을 못 읽거나 이 채널의 PR 이 아니다:"
    sed 's/^/     /' "$PRN_DIR/err.txt" | tail -3
    rm -rf "$PRN_DIR"; exit 10
  fi
  BODY_FILE="$PRN_DIR/body.txt"
  say "🔎 pull_request 실행: PR #$RMG_PR_NUMBER 본문을 API 로 새로 읽었다 (이벤트 본문 아님)."
fi

# ── 3-a. push 실행: 그 커밋의 PR 본문을 API 로 읽는다 (2026-11-15, AQ-20261114-10) ──
#    `pull_request` 실행은 본문을 이벤트에서 받지만 `push` 실행에는 본문이 없다. 그래서 같은
#    HEAD 에 push 실행만 빨갛고 pull_request 실행은 초록인 두 판정이 났다(#1095 · #1103).
#    🟥 조회 실패는 «PR 없음» 이 아니다 → rc=10(빨강). PR 이 정말 없으면 커밋 메시지만 본다 —
#       그때 마커가 없으면 아래 4 가 rc=1 로 막는다. 정본 기록면은 여전히 커밋 메시지다(:172 처방).
if [ -z "$BODY_FILE" ] && [ "${RMG_PR_LOOKUP:-0}" = "1" ]; then
  GH_BIN="${RMG_GH:-gh}"
  if [ -z "${RMG_REPO:-}" ] || [ -z "$_h" ]; then
    say "❌ HARNESS-ERROR — PR 조회에 필요한 값이 없다(RMG_REPO='${RMG_REPO:-}' · sha='$_h')."
    exit 10
  fi
  LOOKUP_DIR=$(mktemp -d 2>/dev/null) || { say "❌ HARNESS-ERROR — 임시 폴더를 못 만든다"; exit 10; }
  if ! "$GH_BIN" api "repos/$RMG_REPO/commits/$_h/pulls" > "$LOOKUP_DIR/pulls.json" 2> "$LOOKUP_DIR/err.txt"; then
    say "❌ HARNESS-ERROR — 커밋 $_h 의 PR 조회가 실패했다:"
    sed 's/^/     /' "$LOOKUP_DIR/err.txt" | head -5
    say "   🟥 조회 실패를 «PR 없음» 으로 읽지 않는다. 다시 돌리거나 커밋 메시지에 마커를 실어라."
    rm -rf "$LOOKUP_DIR"; exit 10
  fi
  # 이 채널(head ref)의 PR 만 받는다 — 같은 커밋을 품은 남의 PR 본문으로 통과하지 않게.
  #    head 레포까지 맞춘다 — 같은 브랜치 이름의 포크 PR 본문으로 통과하지 않게(codex R1).
  if ! python3 -I -X utf8 - "$LOOKUP_DIR/pulls.json" "$CHANNEL_NAME" "$LOOKUP_DIR/body.txt" "$RMG_REPO" > "$LOOKUP_DIR/n.txt" 2>> "$LOOKUP_DIR/err.txt" <<'PY'
import json, sys
src, ref, out, repo = sys.argv[1:5]
data = json.load(open(src, encoding="utf-8"))
if not isinstance(data, list):
    raise SystemExit("not a list")
bodies = []
for p in data:
    # a malformed entry is an unreadable answer, not «no PR» (codex R1)
    h = p.get("head") if isinstance(p, dict) else None
    r = h.get("repo") if isinstance(h, dict) else None
    if not (isinstance(h, dict) and isinstance(h.get("ref"), str)
            and isinstance(r, dict) and isinstance(r.get("full_name"), str)):
        raise SystemExit("malformed PR entry (head.ref / head.repo.full_name)")
    if h["ref"] == ref and r["full_name"] == repo:
        b = p.get("body")
        if b is not None and not isinstance(b, str):
            raise SystemExit("PR body is not a string or null")   # codex R2: [] / {} / false read as ""
        bodies.append(b or "")
open(out, "w", encoding="utf-8").write("\n".join(bodies))
print(len(bodies))
PY
  then
    say "❌ HARNESS-ERROR — PR 조회 응답을 못 읽는다:"
    sed 's/^/     /' "$LOOKUP_DIR/err.txt" | head -5
    rm -rf "$LOOKUP_DIR"; exit 10
  fi
  NPR=$(cat "$LOOKUP_DIR/n.txt")
  if [ "${NPR:-0}" -gt 0 ] 2>/dev/null; then
    BODY_FILE="$LOOKUP_DIR/body.txt"
    say "🔎 push 실행: 커밋 $_h 의 PR($CHANNEL_NAME) ${NPR} 개 본문을 API 로 읽었다."
  else
    say "🔎 push 실행: 커밋 $_h 를 품은 '$CHANNEL_NAME' PR 이 없다 — 커밋 메시지만 본다."
  fi
fi

# ── 3. 기록면 = 커밋 메시지 (+ 선택적 PR 본문) ────────────────────────────────
RECORD=$(git log --format='%B' "$BASE_REF".."$HEAD_REF" 2>/dev/null)
if [ -n "$BODY_FILE" ] && [ -r "$BODY_FILE" ]; then
  RECORD="$RECORD
$(cat "$BODY_FILE")"
  say "📝 기록면: 커밋 메시지 + PR 본문($BODY_FILE)"
else
  say "📝 기록면: 커밋 메시지만 (PR 본문 미제공)"
fi

# ── 4. 필수 필드 — 존재 + 비공허 ──────────────────────────────────────────────
#    고르는 기준: pre-commit 이 **하드 차단**하는 축(crossfamily · standpoint)과,
#    «어느 축을 돌렸나» 를 적는 자리(axes-run). oracle 은 훅에서 형식만 보므로 여기서도
#    형식만 — 없으면 실패가 아니라 경고다(훅과 강도를 맞춘다).
MISSING=""
VACUOUS=""
for field in "axes-run" "crossfamily" "standpoint"; do
  line=$(printf '%s\n' "$RECORD" | /usr/bin/grep -m1 -E "^[[:space:]]*${field}:" 2>/dev/null)
  if [ -z "$line" ]; then
    MISSING="$MISSING $field"
    continue
  fi
  val=$(printf '%s' "$line" | sed -E "s/^[[:space:]]*${field}:[[:space:]]*//")
  # 비공허 = 값이 있고, 자리표시자가 아니다
  case "$val" in
    ""|"<"*|"TODO"*|"todo"*|"n/a"|"N/A"|"-") VACUOUS="$VACUOUS $field" ;;
  esac
done

if [ -n "$MISSING" ] || [ -n "$VACUOUS" ]; then
  say ""
  say "❌ FAIL — 플로어 없는 채널이 FH 자산을 바꾸면서 4축 마커를 안 들고 왔다."
  [ -n "$MISSING" ] && say "   없는 필드 :$MISSING"
  [ -n "$VACUOUS" ] && say "   공허한 필드:$VACUOUS (자리표시자는 기록이 아니다)"
  say ""
  say "   처방 — 마커 본문을 **커밋 메시지에** 싣는다(tracks/ 는 gitignored 라 안 따라온다):"
  say "     axes-run: ⓐ=… ⓑ=→standpoint ⓒ=… ⓓ=… ⓔ=… ⓕ=…"
  say "     crossfamily: DEGRADED_PANEL_UNUSED — <무엇을 탐침했고 왜 안 썼나>"
  say "     standpoint: not-applicable — <무엇을 확인해서 대상이 없다고 봤나>"
  say ""
  say "   🟥 이 검사는 **형식만** 본다 — 값이 참인지는 안 본다(그건 사람 몫으로 남은 자리다)."
  say "   정본: CLAUDE.md §FH Improvement 4-Axis Auto-Gate · .claude/rules/fh_4axis_gate.md"
  exit 1
fi

# ── 4-b. 지적 기록 — 형식만 (2026-11-23, 운영자 (B) «추천대로 b로 가면되겠네») ───────────────
#    리뷰 지적 센서스: 리뷰가 있었다는 PR 138건 중 59건은 본문이 개수만 적어 무엇이었는지 못 읽었다.
#    기록 형식 — 한 블록에 개수 줄 + 지적마다 한 줄:
#        findings: 3
#        - codex R1 · <메커니즘 한 구절> · fixed@<sha7+>
#        - sonnet · <메커니즘> · named-residual
#        - root · <메커니즘> · rejected — <이유>
#      또는  findings: 0 — <무엇을 돌렸나>   ·   findings: none — <리뷰를 왜 안 돌렸나>
#    R-a  개수 줄 뒤에 정확히 N 줄, 각 줄이 «출처 · 구절 · 처리» 형식. 근사 키(Findings: · finding: · findings :) 는 실패.
#    R-b  0 / none 은 대시 뒤 두 낱말 이상의 이유가 있어야 한다(공허 금지).
#    R-c  개수 줄이 없는데 산문에 «N findings / N 지적» 이 있으면 — FINDINGS_BLOCK_FROM 전에는 경고 + 적중 토큰
#         (FINDINGS_TRIPWIRE_HIT, 한 주 동안 이 줄로 적중 목록을 모은다), 그 날짜부터는 실패.
#         날짜는 벽시계가 아니라 범위의 마지막 커밋 날짜로 본다(같은 커밋은 언제 돌려도 같은 판정).
#         🟥 이름 붙인 놓침: 등급만 적은 본문(«1 A · 2 B», 실측 16/61)과 «N items»(3/61)는 못 본다.
#    R-d  개수 줄도 산문 개수도 없으면 판정하지 않는다(지금과 같다).
#    🟥 내용은 안 본다 — 구절이 참인지, sha 가 그 수리를 담는지, N 이 리뷰어가 실제로 낸 수인지는 사람 몫이다.
FINDINGS_BLOCK_FROM="${RMG_FINDINGS_BLOCK_FROM:-2026-11-30}"
LAST_DATE=$(git log -1 --format=%cs "$HEAD_REF" 2>/dev/null)
# 기록은 파일로 넘긴다 — `python3 -` 는 프로그램을 heredoc(stdin)에서 읽으므로 파이프로 준 기록은 가려져
# 빈 기록(=«NONE», 통과)이 된다. 첫 구현이 실제로 그랬고 레인 F1·F4~F7 이 잡았다.
REC_FILE=$(mktemp 2>/dev/null) || { say "❌ HARNESS-ERROR — 임시 파일을 못 만든다"; exit 10; }
printf '%s\n' "$RECORD" > "$REC_FILE"
FOUT=$(python3 -I -X utf8 - "$FINDINGS_BLOCK_FROM" "${LAST_DATE:-}" "$REC_FILE" <<'FPY'
import re, sys
block_from, last_date, rec = sys.argv[1], sys.argv[2], sys.argv[3]
lines, fence, hidden = [], None, []
for l in open(rec, encoding="utf-8", errors="replace").read().splitlines():
    m = re.match(r"^\s{0,3}(\x60{3,}|~{3,})", l)   # \x60 = backquote; a literal one inside this $( ) heredoc breaks bash
    if m and (fence is None or m.group(1)[0] == fence[0] and len(m.group(1)) >= len(fence)):
        fence = None if fence else m.group(1)
        if fence:
            hidden = []   # only the fence still open at the end counts, not an earlier closed one
        lines.append("")
        continue
    if fence:
        hidden.append(l)
    lines.append("" if fence else l)   # an example inside a code fence is not a record (found on this PR's own body)
EXACT = re.compile(r"^findings: (.*)$")
NEAR = re.compile(r"^\s*\**\s*findings?\s*\**\s*:", re.I)
SOURCE = r"(?:sonnet|haiku|opus|root|operator|ci|[A-Za-z][\w.-]* R\d+)"
# disposition first, an explanation after it is allowed (a blind Sonnet wrote «named-residual (known limitation …)»)
DISP = r"(?:(?:fixed@[0-9a-f]{7,40}|named-residual)(?=\s|$)|rejected (?:—|-) \S+\s+\S)"   # a token ends at a space or line end (codex R2)
# the clause is any non-empty text — one word, or Korean without spaces, is a clause (codex R1)
LINE = re.compile(r"^\s*- " + SOURCE + r" · \S.*? · " + DISP + r".*$")
ITEM = re.compile(r"^\s*- .* · .* · ")
REASONED = re.compile(r"^(0|none) (?:—|-) \S+\s+\S")
errs, blocks = [], 0
PROSE = re.compile(r"\b[1-9][0-9]*\s+(?:new\s+)?(?:findings?|지적)\b", re.I)
if fence and any(EXACT.match(h) or NEAR.match(h) or PROSE.search(h) for h in hidden):
    # a fence left open to the end hid a claim — read as «no claim» it would pass silently (root review)
    errs.append("unclosed code fence hides a findings claim — close the fence")
for i, l in enumerate(lines):
    m = EXACT.match(l)
    if m and not re.match(r"(?:[0-9]|none\b)", m.group(1).strip()):
        continue   # wrapped prose that happens to start with «findings: » (seen in a real commit message) — not a record
    if not m:
        if NEAR.match(l):
            errs.append("near-key «%s» — write exactly «findings: …»" % l.strip()[:40])
        continue
    blocks += 1
    v = m.group(1).strip()
    if re.fullmatch(r"[1-9][0-9]*", v):
        n = int(v)
        got = lines[i + 1:i + 1 + n]
        bad = [g for g in got if not LINE.match(g)]
        if len(got) < n or bad:
            errs.append("findings: %d — %d of the next %d lines are not «- <source> · <clause> · <disposition>»%s"
                        % (n, len(bad) + (n - len(got)), n, (": «%s»" % bad[0].strip()[:60]) if bad else ""))
        elif i + 1 + n < len(lines) and ITEM.match(lines[i + 1 + n]):
            errs.append("findings: %d — more finding lines follow than the count says" % n)
    elif REASONED.match(v):
        nxt = next((x for x in lines[i + 1:] if x.strip()), "")   # skip blank lines (codex R2)
        if ITEM.match(nxt):
            errs.append("findings: %s — declares no findings but a finding line follows" % v.split()[0])   # codex R1
    else:
        errs.append("findings: «%s» — a count ≥1, or «0 — <what ran>», or «none — <why no review ran>»" % v[:40])
if errs:
    for e in errs:
        print("ERR " + e)
    sys.exit(1)
if blocks == 0:
    prose = PROSE.search("\n".join(lines))
    if prose:
        hit = prose.group(0)
        if not re.fullmatch(r"\d{4}-\d\d-\d\d", last_date or ""):
            print("HARNESS the last commit's date is unreadable («%s») — cannot choose warn or block" % last_date)
            sys.exit(2)   # codex R1: an unread date must not quietly become «warn»
        if last_date >= block_from:
            print("ERR the record says «%s» but carries no «findings:» line (blocking since %s)" % (hit, block_from))
            sys.exit(1)
        print("WARN «%s» without a «findings:» line — FINDINGS_TRIPWIRE_HIT (warning only until %s)" % (hit, block_from))
        sys.exit(0)
    print("NONE")
    sys.exit(0)
print("OK %d block(s)" % blocks)
FPY
)
frc=$?
rm -f "$REC_FILE"
case "$frc" in 0|1) ;; *) say "❌ HARNESS-ERROR — 지적 기록 검사가 판정을 못 냈다 (rc=$frc · 미측정 ≠ 통과)"
                        printf '%s\n' "$FOUT" | sed -n 's/^HARNESS /   /p'; exit 10 ;; esac
if [ "$frc" -ne 0 ]; then
  say ""
  say "❌ FAIL — 지적 기록 형식이 아니다:"
  printf '%s\n' "$FOUT" | sed -n 's/^ERR /   · /p'
  say ""
  say "   처방 — 본문(또는 커밋 메시지)에 개수 줄과 지적 한 줄씩:"
  say "     findings: 2"
  say "     - codex R1 · <메커니즘 한 구절> · fixed@<sha>"
  say "     - sonnet · <메커니즘> · named-residual        (또는 rejected — <이유>)"
  say "   리뷰가 없었으면  findings: none — <이유>   ·   돌렸는데 없었으면  findings: 0 — <무엇을 돌렸나>"
  say "   🟥 형식만 본다 — 지적 문장이 참인지는 안 본다."
  exit 1
fi
case "$FOUT" in
  WARN*) say "⚠️  ${FOUT#WARN }"
         [ -n "${GITHUB_ACTIONS:-}" ] && printf '::warning::%s\n' "${FOUT#WARN }" ;;
  OK*)   say "🧾 지적 기록: ${FOUT#OK } (형식 확인)" ;;
esac

say ""
say "✅ PASS — 마커 3필드가 커밋 기록에 실려 왔다 (axes-run · crossfamily · standpoint)."
say "   🟥 형식만 확인했다. 값의 진위와 «훅이 실제로 돌았나» 는 **안 닫혔다** —"
say "      옮긴 마커와 지어낸 마커는 바이트가 같다. 닫은 것은 «조용한 부재» 하나다."
exit 0
