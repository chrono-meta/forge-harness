#!/usr/bin/env bash
# session_close_check.sh — mechanical checklist for the session close chain (CLAUDE.md §Session Wrap-up ①–⑥).
#
# WHY (loop_engineering.md census, 2026-07-10): the close chain's complete/persist legs were PROSE —
# card-last ordering and step coverage lived on salience alone, and the measured misses (card
# staleness class) all landed on exactly these legs. This script is the MECH floor: it VERIFIES
# state, it does not perform the steps (the session still runs them; the script catches skips).
# Built on operator instruction 2026-07-10 (strengthen-the-weak pass; evidence-threshold override
# recorded — the miss class was already measured, only the build trigger was overridden).
#
# READ-ONLY. Exit 0 = close state consistent · exit 1 = a close invariant is violated (card-last
# broken, or a required artifact missing). Advisory lines are prefixed ⚠️ , violations ❌ .
#
# Usage: bash scripts/session_close_check.sh [repo_root]   (run at close time, before ⑥ push)

set -uo pipefail

# 상속된 git 환경변수를 끊는다 — export 된 GIT_DIR 이 있으면 `git -C "$FH"` 가 인자로 받은
# 레포가 아니라 그 레포를 잰다(Axis 2 at-floor LOW, 2026-08-06). READ-ONLY 체커라 부작용 없음.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR   # GIT_COMMON_DIR: ①-r would read another repo's receipts (codex R2, 2026-11-08)
FH="${1:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
TODAY=$(date +%Y-%m-%d)
CARD="$FH/tracks/_meta/reference_next_session_starter.md"
FAIL=0

_mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }

echo "── session close check: $FH ($TODAY) ──"

# ① status snapshot — uncommitted / unpushed work must be known, not forgotten
# DIRTY 도 같은 형태였다 — `status --porcelain 2>/dev/null | wc -l` 은 git 이 죽어도 0 을 세어
# "깨끗함"으로 승격된다(재현: `.git/index` 손상 → exit 128, 출력 0줄). 종료코드를 먼저 본다.
# ⚠️ 이 줄은 **바로 아래 UNPUSHED 수리와 같은 결함**이었고, 처음엔 아래만 고쳤다 —
# 반쪽 수리를 고치는 커밋에서 반쪽 수리를 할 뻔했다(Axis 2 챌린저가 잡음, 2026-08-06).
# `--untracked-files=all` 은 `status.showUntrackedFiles=no` config 를 덮어쓴다. 그 config 아래에서는
# git 이 **성공적으로 침묵**해(exit 0 · 빈 출력) 종료코드 가드로도 안 잡힌다 — 부재가 다시
# "깨끗함"으로 렌더된다(Axis 2 at-floor MED, 재현: 미추적 파일 1건이 0 으로 보고됨).
if _st=$(git -C "$FH" status --porcelain --untracked-files=all 2>/dev/null); then
  DIRTY_KNOWN=1
  DIRTY=$(printf '%s' "$_st" | grep -c . || true)
else
  DIRTY_KNOWN=0
  DIRTY=0
fi
# upstream 유무를 **먼저 판정**한다. `@{u}..` 는 upstream 이 없으면 실패해 0줄을 내고, 그 0을
# `wc -l` 이 0으로 세어 "nothing unpushed" 로 승격된다 — **한 번도 머신을 떠난 적 없는 커밋이
# '푸시할 것 없음'으로 읽히는 fail-open**. 부재를 깨끗함으로 읽는 것이라 0 을 신뢰하면 안 된다.
# (downstream fork's review lane caught it first; this file is the upstream original — 2026-08-06.)
if git -C "$FH" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
  UPSTREAM_KNOWN=1
  UNPUSHED=$(git -C "$FH" log --oneline @{u}.. 2>/dev/null | wc -l | tr -d ' ')
else
  UPSTREAM_KNOWN=0
  UNPUSHED=0
fi
[ "$DIRTY_KNOWN" -eq 0 ] && echo "⚠️  ① UNMEASURED — git status failed; working-tree cleanliness is UNKNOWN, not clean"
[ "$DIRTY_KNOWN" -eq 1 ] && [ "$DIRTY" -gt 0 ] && echo "⚠️  ① $DIRTY uncommitted path(s) — decide: commit or leave deliberately"
[ "$UPSTREAM_KNOWN" -eq 0 ] && echo "⚠️  ① UNMEASURED — no upstream for this branch; unpushed count is UNKNOWN, not zero"
[ "$UPSTREAM_KNOWN" -eq 1 ] && [ "$UNPUSHED" -gt 0 ] && echo "⚠️  ① $UNPUSHED unpushed commit(s) — push before close or record why"
# "as of last fetch" — 원격을 조회하지 않는다. 로컬 remote-tracking ref 가 낡았으면 이 0 도 낡은 값이다
# (Axis 2 챌린저 MED, 2026-08-06). fetch 를 넣지 않은 것은 마감 체커가 READ-ONLY·오프라인 안전이기 때문.
# 추적 파일이 assume-unchanged/skip-worktree 로 마킹돼 있으면 그 수정은 porcelain 에 **안 뜬다** —
# `-uall` 로도 안 잡히는 별개 계기다(Axis 2 at-floor MED, 재현 확인).
MASKED=$(git -C "$FH" ls-files -v 2>/dev/null | grep -c '^[a-z]' || true)
[ "${MASKED:-0}" -gt 0 ] \
  && echo "⚠️  ① $MASKED file(s) assume-unchanged/skip-worktree — their edits are INVISIBLE here"

# ★ 잰 범위 ≠ 주장 범위 (Axis 2 at-floor HIGH, 2026-08-06).
# `@{u}..` 는 **현재 브랜치만** 잰다. 다른 로컬 브랜치에만 있는 미푸시 커밋은 통째로 안 보이는데
# 화면 문구는 "nothing unpushed"(레포 전체)라고 말한다 — 이 파일의 존재 이유 정중앙이다.
# 재현: 다른 브랜치에 미푸시 커밋 1건 → `✅ nothing unpushed` 가 그대로 떴다.
# 원격이 하나도 없으면 이 값이 전 커밋 수로 부풀므로 원격 존재를 먼저 가드한다.
OTHER_UNPUSHED=0
if [ -n "$(git -C "$FH" remote 2>/dev/null)" ]; then
  OTHER_UNPUSHED=$(git -C "$FH" log --branches --not --remotes --oneline 2>/dev/null | wc -l | tr -d ' ')
fi
[ "${OTHER_UNPUSHED:-0}" -gt 0 ] \
  && echo "⚠️  ① $OTHER_UNPUSHED commit(s) on local branches never pushed anywhere (all-branch scan)"

[ "$DIRTY_KNOWN" -eq 1 ] && [ "$DIRTY" -eq 0 ] && [ "$UPSTREAM_KNOWN" -eq 1 ] && [ "$UNPUSHED" -eq 0 ] \
  && [ "${OTHER_UNPUSHED:-0}" -eq 0 ] && [ "${MASKED:-0}" -eq 0 ] \
  && echo "✅ ① working tree clean, nothing unpushed anywhere (as of last fetch)"

# ①-b open-PR sweep (surface-not-auto — requires gh; skip silently offline)
if command -v gh >/dev/null 2>&1; then
  # `gh --json` emits COMPACT single-line JSON when piped, so counting LINES returned 1 for ANY
  # non-zero number of open PRs — the sweep hid every PR after the first, in the exact step CLAUDE.md
  # pairs with count consistency. Count OCCURRENCES instead. Measured 2026-08-02 with a known pair:
  # `[{"number":227},{"number":226},{"number":225}]` → old 1, new 3; `[]` → 0 both ways — which is
  # why an environment with zero open PRs can never surface this, and why the 0-case alone is not a
  # calibration. Observed live the same day: 2 open PRs reported as 1.
  # Anchored by scripts/test_session_close_chain_lanes.sh lane ①-b-P3.
  # 🟥 `--author "@me"` ALONE counted ZERO for every cloud-session PR. Those are authored by the
  # GitHub App `app/claude`, not by the local user (`chrono-meta`), so the sweep reported 0 while
  # cloud PRs were open and a close passed silently as "no open PRs" — the same class of silence
  # the occurrence-count fix above was written to end, one layer up. Measured 2026-09-21 with a
  # known pair on MERGED PRs (the open set was empty, so the 0-case could not calibrate it):
  #   `--author app/claude` -> #785 #784 #783 #782 #781
  #   `--author @me`        -> #779 #773 #772 ...
  # The two sets are DISJOINT, and the recent merges are almost all bot-authored — so this line had
  # been blind for a long time, not just on the day it was noticed.
  # Union the two authors and dedup by NUMBER (not by line count: the same PR must never be counted
  # twice if the author filters ever overlap). `--author` is deliberately NOT dropped — dropping it
  # counts other contributors' PRs in a shared repo, which over-blocks and trains the override.
  # Anchored by scripts/test_session_close_chain_lanes.sh lane (1)-b-P4.
  # 🟥 The number extractor tolerates whitespace after the colon ON PURPOSE. The line this replaced
  # counted occurrences of the bare token `"number"`, which is spacing-insensitive; a naive
  # `'"number":[0-9]*'` is NOT — on `{"number": 782}` the `[0-9]*` matches ZERO digits, `cut` yields
  # an empty field, and the later `sed '/^$/d'` deletes it, so the sweep silently reports 0 for a
  # pretty-printed body. Measured 2026-09-21 (cross-family codex finding, then hand-verified):
  #   spaced JSON   -> naive 0 / this 2      <- the silent-wrong-count the fix would have introduced
  #   compact JSON  -> naive 2 / this 2
  #   empty array   -> naive 0 / this 0      <- over-fire control, unchanged
  # gh currently emits compact JSON when piped, so this is hardening against a formatting change,
  # not a live break — recorded because a count that degrades toward 0 is the same fail-open
  # direction this whole fix exists to close.
  _open_pr_numbers() {
    gh pr list --author "$1" --state open --json number 2>/dev/null \
      | grep -oE '"number":[[:space:]]*[0-9]+' | grep -oE '[0-9]+$'
  }
  PRS=$( { _open_pr_numbers "@me"; _open_pr_numbers "app/claude"; } | sort -u | sed '/^$/d' | wc -l | tr -d ' ')
  [ "${PRS:-0}" -gt 0 ] && echo "⚠️  ①-b $PRS open PR(s) by you — classify: self-mergeable vs awaiting-external"
fi

# ①-r MERGE RECEIPTS — report only («advisory, does not block»; rc unchanged). `pr_merge_verified.sh` appends one
# JSON line per merge to <git-common-dir>/fh-merge-receipts.jsonl (or $PMV_RECEIPTS), but nothing at close read it:
# FH #1057 merged with `verify-incomplete` and only a hand check found it (2026-11-08 harvest H2). The flagged set is
# «last outcome is NOT `verified`» — never an enumerated list, so a new outcome name is shown, not passed. «Last» is
# FILE order (append order), not the `at` string. Only THIS repo's file is read: receipts carry no repo field and PR
# numbers collide across repos. Absent/empty file = UNMEASURED, never «all verified». Malformed lines are counted.
# Only the last FH_RECEIPT_WINDOW_DAYS (default 7) days are named; older ones are counted on their own line.
# Anchored by scripts/test_session_close_chain_lanes.sh lanes ①-r-*.
RCPT="${PMV_RECEIPTS:-}"
if [ -z "$RCPT" ]; then
  _gcd=$(git -C "$FH" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || _gcd=""
  [ -n "$_gcd" ] && RCPT="$_gcd/fh-merge-receipts.jsonl"
fi
if [ -z "$RCPT" ] || [ ! -s "$RCPT" ]; then
  echo "ℹ️  ①-r receipts: none/UNMEASURED (${RCPT:-no git dir}) — advisory, does not block"
elif ! command -v python3 >/dev/null 2>&1; then
  echo "ℹ️  ①-r receipts: UNMEASURED — python3 not found ($RCPT) — advisory, does not block"
else
  python3 -I -X utf8 - "$RCPT" <<'PYEOF' || echo "ℹ️  ①-r receipts: UNMEASURED — reader failed ($RCPT) — advisory, does not block"
import json, sys
path = sys.argv[1]
last, bad, total = {}, 0, 0
with open(path, encoding="utf-8", errors="replace") as f:
    for raw in f:
        if not raw.strip():
            continue
        total += 1
        try:
            d = json.loads(raw)
            pr, out = d["pr"], d["outcome"]
            if isinstance(pr, bool) or not isinstance(pr, int) or not isinstance(out, str) or not out:
                raise ValueError
        except Exception:
            bad += 1
            continue
        at = d.get("at")
        last[pr] = (out, at if isinstance(at, str) and at else "?")   # file order: a later line replaces an earlier one
if total == 0:   # whitespace-only file: nothing was read — UNMEASURED, never an all-clear (codex R1)
    print("ℹ️  ①-r receipts: none/UNMEASURED (%s holds no receipt line) — advisory, does not block" % path)
    sys.exit(0)
flagged = sorted((pr, o, at) for pr, (o, at) in last.items() if o != "verified")
# window (operator 2026-11-08 «판단후추천대로»): name only receipts from the last N days (default 7 = the weekly-audit
# cycle) so the same old PRs do not repeat at every close until nobody reads the line. Older ones are COUNTED, never
# dropped silently. A receipt whose `at` has no readable date is treated as recent (shown). N=0 shows everything.
import datetime, os, re
try:
    days = int(os.environ.get("FH_RECEIPT_WINDOW_DAYS", "7"))
except ValueError:
    days = 7
cutoff = (datetime.date.today() - datetime.timedelta(days=days)).isoformat() if days > 0 else None
def _recent(at):
    return cutoff is None or not re.match(r"\d{4}-\d{2}-\d{2}", at) or at[:10] >= cutoff
shown = [f for f in flagged if _recent(f[2])]
older = len(flagged) - len(shown)
if shown:
    items = " · ".join("#%d %s (%s)" % (pr, o, at[:10]) for pr, o, at in shown)
    print("⚠️  ①-r %d PR(s) whose last merge receipt is not «verified»: %s — read each; advisory, does not block" % (len(shown), items))
if older:
    print("ℹ️  ①-r %d older PR(s) (> %d days) whose last receipt is not «verified» — not named here; FH_RECEIPT_WINDOW_DAYS=0 lists all" % (older, days))
if bad:
    print("⚠️  ①-r %d malformed receipt line(s) of %d in %s — those merges are UNMEASURED; advisory, does not block" % (bad, total, path))
if not flagged and not bad:
    print("✅ ①-r merge receipts: last outcome «verified» for all %d PR(s) (%s)" % (len(last), path))
PYEOF
fi

# ── ①-d CLOSE RE-OPENED? ──────────────────────────────────────────────────────
# WHY: a session that closed cleanly and then kept working looks IDENTICAL to one that never
# closed — both read Completed from outside, and ①-c cannot separate them. Measured 2026-08-09:
# this session ran step 5 eleven times and a peer independently named the same gap. The two need
# opposite actions — an unfinished close must be FINISHED, a re-opened one must be RE-FOLDED.
# HOW: stamp each close-gated pass and count. Self-attested (whoever runs the check writes it):
# it detects the pattern, it does not prove it.
CLOSE_STAMP="$FH/tracks/_meta/.close_stamps_$TODAY"
if [ "${FH_SESSION_CLOSE:-0}" = "1" ]; then
  mkdir -p "$(dirname "$CLOSE_STAMP")" 2>/dev/null
  date -u +%Y-%m-%dT%H:%M:%SZ >> "$CLOSE_STAMP" 2>/dev/null || true
fi
if [ -f "$CLOSE_STAMP" ]; then
  CLOSE_N=$(grep -c . "$CLOSE_STAMP" 2>/dev/null | tr -d ' ')
  if [ "${CLOSE_N:-0}" -gt 1 ]; then
    echo "ℹ️  ①-d close ran $CLOSE_N times today — CLOSED-THEN-WORKED, not a stalled close."
    echo "     Both look Completed from outside; only this counter separates them."
    echo "     Every re-open owes a FULL step 5: append to fh_completed FIRST, then rewrite the card."
  fi
fi

# ── ①-c LIVE PEER SESSIONS in this same harness ─────────────────────────────────
# WHY: FH's close chain has an agreed two-axis order (peer appends → ping → **ask "더 있나" before
# folding** → fold → re-check merged PRs), and it lived only in the session card as prose. Measured
# 2026-08-09, the first two-axis close: the ping surfaced four deltas the closing session did not
# know about, and **two of them were structurally invisible to `gh pr list`** (an inheritance
# channel and a landing check — no PR exists for either). So a PR sweep is not a substitute; the
# question is. This block does the DETECTION half mechanically. It never merges anything and never
# blocks — the merge is where the loss risk is (two sessions writing one card is the shared-checkout
# hazard this repo already named), and one occurrence is below this repo's own mechanization bar.
#
# HOW: a live session owns /tmp/cc-socks/<pid>.sock. pid → cwd resolves the ONE thing that actually
# matters, "is this peer in MY harness" — which the agent-facing session list cannot answer, because
# it reports names, not directories. Stale sockets are detectable (pid gone), so absence here is a
# measurement rather than silence.
# SCOPE (operator, 2026-08-09): this is a **claude-agents / Agent-View** feature — the surface where
# sessions are deliberately run in parallel. A plain solo terminal must not be nagged because some
# other window happens to be open. Discriminator is env, set by the parent that spawns the session.
#   ⚠️ NEGATIVE ARM UNVERIFIED: a child session cannot observe a top-level session's environment, so
#   "a real top-level session lacks these vars" is asserted, not measured. The lane simulates absence
#   by unsetting them, which tests THIS SCRIPT'S logic — not that claim. Verify from a plain terminal.
if [ -z "${CLAUDE_CODE_CHILD_SESSION:-}${CLAUDE_CODE_AGENT:-}" ] && [ "${FH_PEER_SCAN_FORCE:-0}" != "1" ]; then
  : # solo/top-level surface — ①-c is out of scope here, and silence is the correct output
else
PEER_LIVE=0; PEER_UNKNOWN=0; PEER_STALE=0; PEER_SPARE=0; PEER_IDS=""
# Two more counters, added 2026-08-22. WHY they are SEPARATE values and not one bucket: a peer whose
# cwd resolves to a DIFFERENT repo has been placed — excluding it is a measurement. A peer whose cwd
# resolves to no repo at all has NOT been placed, and folding that into the same number would render
# an unmeasured thing as a decided one (not-found != zero, one level up from line 170's case).
PEER_OTHERREPO=0   # placed, and it is somebody else's repo → correctly excluded, stays quiet
PEER_OFFTREE=0     # cwd READ but placeable in neither this repo nor any repo → must not read as 0
SOCK_DIR="${FH_PEER_SOCK_DIR:-/tmp/cc-socks}"
# Self-exclusion must walk the ANCESTOR chain, not compare `$$`. This script is a grandchild of the
# session process that owns the socket, so `$$` never matches it — measured: the first run counted
# the calling session as its own peer, i.e. it would tell you to go ask yourself.
SELF_CHAIN=" $$ "
_p=$$
while :; do
  _p=$(ps -o ppid= -p "$_p" 2>/dev/null | tr -d ' ')
  case "$_p" in ''|0|1) break ;; esac
  SELF_CHAIN="$SELF_CHAIN$_p "
done
_peer_cwd() { # $1=pid → cwd on stdout, empty if unresolvable
  if [ -r "/proc/$1/cwd" ]; then readlink "/proc/$1/cwd" 2>/dev/null; return; fi
  command -v lsof >/dev/null 2>&1 || return 0
  lsof -a -p "$1" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | sed -n 1p
}
# Repo identity, NOT directory prefix. Measured 2026-08-22 (probe_2026-08-22_A2_replication.md):
# `--show-toplevel` yields the WORKTREE's own path, and a worktree by definition lives outside the
# main tree — so `"$FH"/*` prefix matching fails STRUCTURALLY for every worktree of this repo, in
# both directions. From the main tree it silently dropped the worktree peer (no counter moved at
# all); from a worktree it printed a confident "✅ no live peer" with three live same-repo sessions
# running. `git rev-parse --git-common-dir` returns the MAIN tree's .git from inside any worktree,
# which is exactly the equality this question needs — the same property templates/.git-hooks/pre-commit
# already relies on to reach evidence from a worktree.
#   ⚠️ It can return a RELATIVE path (plain '.git' when run at a repo root — measured here, git 2.50),
#   so the raw output of the main tree and of its own worktree DIFFER as strings. Normalising to an
#   absolute real path is not tidiness; comparing raw output would reproduce the very bug being fixed.
_repo_id() { # $1=dir → absolute real path of the repo's COMMON .git, empty if not placeable in a repo
  ( cd "$1" 2>/dev/null || exit 0
    _c=$(git rev-parse --git-common-dir 2>/dev/null) || exit 0
    [ -n "$_c" ] || exit 0
    cd "$_c" 2>/dev/null || exit 0
    pwd -P )
}
# Computed once. Empty = $FH itself is not inside a git repo; then repo-identity cannot decide
# anything and every off-prefix peer falls through to PEER_OFFTREE (unplaceable), never to "absent".
FH_REPO_ID="$(_repo_id "$FH")"
if [ -d "$SOCK_DIR" ]; then
  for _s in "$SOCK_DIR"/*.sock; do
    [ -e "$_s" ] || continue
    _pid="${_s##*/}"; _pid="${_pid%.sock}"
    case "$_pid" in ''|*[!0-9]*) continue ;; esac
    case "$SELF_CHAIN" in *" $_pid "*) continue ;; esac   # 나 자신(조상 체인)
    if ! ps -p "$_pid" >/dev/null 2>&1; then PEER_STALE=$((PEER_STALE+1)); continue; fi
    # bg-spare = pre-warmed worker, NOT a session. It owns a socket and a cwd like everything else,
    # so cwd matching alone counts it as a peer — measured 2026-08-09, and it is a pure false
    # positive with a clean signature. Exclude mechanically rather than explaining it away.
    case "$(ps -p "$_pid" -o args= 2>/dev/null)" in *--bg-spare*) PEER_SPARE=$((PEER_SPARE+1)); continue ;; esac
    _pcwd="$(_peer_cwd "$_pid")"
    if [ -z "$_pcwd" ]; then
      # Alive but undirected. NOT zero — a peer we cannot place is exactly the case that must not
      # render as "no peers" (not-found != zero).
      PEER_UNKNOWN=$((PEER_UNKNOWN+1)); continue
    fi
    case "$_pcwd" in
      "$FH"|"$FH"/*) PEER_LIVE=$((PEER_LIVE+1)); PEER_IDS="$PEER_IDS $_pid" ;;
      *)
        # The `default` arm that was missing until 2026-08-22. Every peer that reaches here has a
        # READ cwd that is not under $FH, and previously left the loop without touching a single
        # counter — so the ladder below could not tell it from "there was nobody". Three outcomes,
        # and the point is that they are three, not two.
        _prepo="$(_repo_id "$_pcwd")"
        if [ -n "$FH_REPO_ID" ] && [ "$_prepo" = "$FH_REPO_ID" ]; then
          # Same repo, different worktree — a real peer of THIS harness. The case this fix exists for.
          PEER_LIVE=$((PEER_LIVE+1)); PEER_IDS="$PEER_IDS $_pid"
        elif [ -n "$_prepo" ]; then
          # Placed in a DIFFERENT repo. Excluding it is a measurement, so it stays quiet on purpose:
          # warning here would nag every close about unrelated projects, and an advisory that fires
          # on every close trains skimming past the lines that matter.
          PEER_OTHERREPO=$((PEER_OTHERREPO+1))
        else
          # cwd read, but it belongs to no repo we can name (or $FH is not in a repo). UNPLACEABLE —
          # routed to the existing UNPLACEABLE branch below rather than to a new verdict of its own.
          PEER_OFFTREE=$((PEER_OFFTREE+1))
        fi
        ;;
    esac
  done
else
  PEER_UNKNOWN=-1
fi
if [ "$PEER_UNKNOWN" = "-1" ]; then
  echo "ℹ️  ①-c peer scan UNMEASURED — no session-socket dir at $SOCK_DIR (not 'no peers')"
elif [ "$PEER_LIVE" -gt 0 ]; then
  echo "⚠️  ①-c $PEER_LIVE peer CANDIDATE(s) in THIS harness —$PEER_IDS"
  echo "     The surplus over the fleet view Working list is MIXED — do not read it as one thing."
  echo "     Measured 2026-08-09, three kinds land here and only the first needs a message:"
  echo "       working session   → ask before folding"
  echo "       idle terminal     → a real session sitting at a prompt. Not working. Usually skip."
  echo "       lingering process → a close that never finished (seen once, had to be killed by hand)"
  echo "     Only the fleet view separates them. An earlier version of this text called the whole"
  echo "     surplus unfinished closes; that was one case generalised, and it was wrong."
  echo "     Do NOT switch to the job state file to narrow it: it marked THIS session done"
  echo "     (firstTerminalAt set) while it was still running — it under-reports as hard as"
  echo "     sockets over-report. Cross-read with the fleet view; neither source alone is right."
  echo "     THIS IS A DETECTION LIST, NOT A RECIPIENT LIST — do not message all of them."
  echo "     What survives here is: a live PROCESS whose cwd is this harness, minus pre-warmed"
  echo "     spares. That still includes IDLE TERMINALS sitting at a prompt. It is NOT a list of"
  echo "     sessions that are working — nothing here can tell you that; the fleet view can."
  echo "     Notify only the ones actually WORKING/BUSY right now. Messaging a finished session"
  echo "     is noise, burns a recipient approval, and does not land in their record."
     echo "     Of those still working, ASK '지금부터 마감이다, 더 있나' — the question is wider than a"
  echo "     PR sweep: a peer's inheritance-channel or landing-check work has no PR to find."
  echo "     Then fold, then re-check \`gh pr list --merged\`. Merging their delta stays MANUAL."
  echo "     SENDING IS NOT DELIVERING — a cross-session message can be held for the recipient"
  echo "     user approval and never arrive; the send call still reports success. Measured"
  echo "     2026-08-09: 2 of 5 notices were held while the card already claimed all 5 informed."
  echo "     Record ANSWERS, not sends, and put the unanswered count in the card."
  [ "$PEER_UNKNOWN" -gt 0 ] && echo "     + $PEER_UNKNOWN live session(s) whose directory is UNKNOWN (counted, not dismissed)"
  [ "$PEER_OFFTREE" -gt 0 ] && echo "     + $PEER_OFFTREE live session(s) whose directory belongs to NO repo (counted, not dismissed)"
elif [ "$PEER_UNKNOWN" -gt 0 ] || [ "$PEER_OFFTREE" -gt 0 ]; then
  echo "⚠️  ①-c 0 peers placed in this harness, but $((PEER_UNKNOWN+PEER_OFFTREE)) live session(s) are UNPLACEABLE"
  echo "     ($PEER_UNKNOWN with no readable cwd · $PEER_OFFTREE whose cwd belongs to no repo)"
  echo "     — treat as possible peers and ask; do not read this as 'closing alone'."
else
  # The parenthetical must account for EVERY kind that was dropped, not only the flattering ones.
  # Before 2026-08-22 it listed stale+spare while silently discarding same-repo worktree peers, so
  # "0 stale · 0 spare" read as "three kinds swept, all empty" at the exact moment three real peers
  # had been thrown away. A green line is only allowed to be green about what it actually counted.
  echo "✅ ①-c no live peer in this harness (${PEER_STALE} stale · ${PEER_SPARE} pre-warmed spare(s) · ${PEER_OTHERREPO} in other repo(s) — all placed)"
fi

fi

# ── ①-f UTTERANCE LANDING (advisory) ─────────────────────────────────────────
# WHY. 마감 체크는 **형식**만 본다 — 카드가 로그보다 새로운가, 필수 아티팩트가 있는가.
# **운영자 발화가 기록에 착지했는지는 아무도 안 봤다.** `utterance_landing_check.sh` 가 그걸
# 재려고 2026-08-08 에 지어졌는데 probes.tsv 를 **손으로** 짜야 해서 호출부가 0 개였다
# (2026-09-05 실측: 이 파일에서 그 스크립트를 부르는 줄이 하나도 없었다). 그 사이의 빠진 칸이
# `utterance_intake.sh` 다 — 전사본에서 발화를 뽑아 프로브를 자동 생성한다.
# 근거: 같은 날 운영자의 교리·설계급 발화 6 건이 착지한 경로가 전부 **거버너의 손**이었다.
#
# 🟥 라벨이 `①-e` 가 아닌 이유: 그건 아래 stray-path 블록이 **이미 쓰고 있다.** 한 라벨을 두
#    검사가 나눠 쓰면 「어느 ①-e 가 울렸나」를 아무도 못 가른다 — 이 배선을 준비한 진단은
#    «①-e 는 비어 있다» 고 적었고, 그건 거짓이었다(레인 L13 이 «배선 전인데 초록» 으로 잡았다).
#
# 🟥 **advisory 다 — 막지 않는다.** 프로브는 키 낱말이라 기록이 같은 뜻을 다른 낱말로 적으면
#    과차단이 난다(안전한 방향이지만 소음이다). 노출 사다리(shadow) 로 몇 세션 관찰한 뒤
#    close push 차단으로 승격할지는 **운영자 결정**이고, 그때까지 FAIL 을 세우지 않는다.
_UI_SUT="$FH/scripts/utterance_intake.sh"
if [ -f "$_UI_SUT" ]; then
  # 세션 id 의 정본은 `branch_claim.sh` 다 — **새 판정기를 짓지 않는다**(재발명 금지).
  # `show` 의 `세션ID` 줄이 그 값이고, 값이 `pid-` 로 시작하면 런타임이 id 를 안 준 것이라
  # 전사본을 특정할 수 없다. 그때는 «다른 세션 것을 대신 읽는» 대신 UNMEASURED 로 남긴다 —
  # 남의 전사본으로 낸 착지 판정은 틀린 답이지 근사값이 아니다.
  _UI_SID=""
  if [ -f "$FH/scripts/branch_claim.sh" ]; then
    _UI_SID=$(LC_ALL=C bash "$FH/scripts/branch_claim.sh" show 2>/dev/null \
              | LC_ALL=C sed -n 's/^세션ID[[:space:]][[:space:]]*//p' | sed -n 1p)
  fi
  case "$_UI_SID" in pid-*|'') _UI_SID="" ;; esac
  # 전사본 slug = 프로젝트 절대경로에서 `/` `.` `_` 를 `-` 로 (실측 2026-09-05, ~/.claude/projects 대조)
  _UI_SLUG=$(printf '%s' "$FH" | tr '/._' '---')
  _UI_TRDIR="${FH_TRANSCRIPT_DIR:-$HOME/.claude/projects/$_UI_SLUG}"
  _UI_TR="$_UI_TRDIR/$_UI_SID.jsonl"
  if [ -z "$_UI_SID" ]; then
    echo "ℹ️  ①-f UNMEASURED — 세션 id 미상(런타임이 CLAUDE_CODE_SESSION_ID 를 안 줬다)"
    echo "     전사본을 특정할 수 없다. «발화가 다 적혔다» 가 아니라 «못 쟀다» 다."
  elif [ ! -f "$_UI_TR" ]; then
    echo "ℹ️  ①-f UNMEASURED — 전사본 부재: $_UI_TR"
    echo "     부재를 0 으로 접지 마라 — 발화가 없었다는 뜻이 아니다."
  else
    # 기록 대상: 오늘자 산출 + 상시 카드/UAP. 배열로 모은다(zsh word-split 함정 회피).
    _UI_RECS=()
    for _p in "$FH/tracks/_meta/fh_completed_$TODAY.md" \
              "$FH/tracks/_meta/user_adaptation_profile.md" \
              "$FH/tracks/_meta/reference_next_session_starter.md"; do
      [ -f "$_p" ] && _UI_RECS+=("$_p")
    done
    for _p in "$FH"/tracks/_meta/fh_signal_"$TODAY"_*.md "$FH"/tracks/*/*_"$TODAY".md; do
      [ -f "$_p" ] && _UI_RECS+=("$_p")
    done
    if [ "${#_UI_RECS[@]}" -eq 0 ]; then
      echo "⚠️  ①-f 오늘자 기록 파일이 하나도 없다 — 발화 착지를 잴 대상이 없다(UNMEASURED)"
      echo "     ④/⑤ 가 아직 안 돌았다는 뜻일 수 있다. 마감 순서를 확인해라."
    else
      _UI_OUT=$(bash "$_UI_SUT" "$_UI_TR" "${_UI_RECS[@]}" 2>&1); _UI_RC=$?
      case "$_UI_RC" in
        0) echo "✅ ①-f 발화 착지 — 프로브 전건 착지 (${#_UI_RECS[@]} 파일 대조)"
           echo "     ⚠️ 발화별 최장 토큰 ⌈n/2⌉ 일치 기준(키 2 개 이하는 OR) — «제대로 적혔다» 의 증명이 아니다." ;;
        1) echo "⚠️  ①-f 미착지 발화가 있다 — advisory, 막지 않는다. 아래를 **확인**해라(기록 강제 아님):"
           printf '%s\n' "$_UI_OUT" | sed 's/^/     /' ;;
        *) echo "⚠️  ①-f 발화 착지 검사 UNMEASURED/계기이상 (rc=$_UI_RC) — 0 으로 읽지 마라"
           printf '%s\n' "$_UI_OUT" | sed 's/^/     /' ;;
      esac
    fi
  fi
else
  echo "⚠️  ①-f utterance_intake.sh 없음 — skipped, not passed (UNMEASURED)"
fi

# ── ①-g REQUEST CHECKLIST RESULT SHEET (advisory) ─────────────────────────────
# WHY. ①-f asks «did the utterance reach a record»; the operator asked a different question twice:
# «체크리스트에 받아적고 마무리시점이나 중간에 한번씩 파악해보는거» (2026-10-18) and, on 2026-09-18, a close
# report «like TCs — done / partly / not done, with reasons and proposals» (fh_signal_2026-09-18_request-
# checklist-close-report.md). session_checklist.py was built for that and never called from here; ①-f's own
# history (a checker with zero call sites) repeated. utterance_checklist_hook.sh nudges it mid-session; this
# line asks for it at the close. Advisory: the table is a surface the operator reads and contests row by row,
# not a gate (form is checked, truth is not — session_checklist.py header).
_SC_PY="$FH/scripts/session_checklist.py"
if [ -f "$_SC_PY" ]; then
  _SC_FILES=()
  # this session's sheet (any date — a session can cross midnight); without a session id, today's sheets
  # (codex R1 B11: a sheet from another session must not satisfy this one's close)
  if [ -n "${_UI_SID:-}" ]; then
    for _p in "$FH"/tracks/_meta/session_checklist_*_"${_UI_SID:0:8}".md; do [ -f "$_p" ] && _SC_FILES+=("$_p"); done
  else
    for _p in "$FH"/tracks/_meta/session_checklist_"$TODAY"_*.md; do [ -f "$_p" ] && _SC_FILES+=("$_p"); done
    [ "${#_SC_FILES[@]}" -gt 0 ] && echo "ℹ️  ①-g 세션 id 미상 — 오늘자 결과서 ${#_SC_FILES[@]} 개를 본다(다른 세션 것일 수 있다: «이 세션 결과서가 있다» 의 증명이 아니다)"
  fi
  if [ "${#_SC_FILES[@]}" -eq 0 ]; then
    echo "⚠️  ①-g 오늘자 요청 체크리스트 결과서가 없다 — advisory, 막지 않는다"
    if [ -n "${_UI_TR:-}" ] && [ -f "${_UI_TR:-/nonexistent}" ]; then
      printf '     만들기: python3 scripts/session_checklist.py extract --transcript %q --out %q\n' "$_UI_TR" "tracks/_meta/session_checklist_${TODAY}_${_UI_SID:0:8}.md"
    else
      echo "     만들기: python3 scripts/session_checklist.py extract --transcript <이 세션 전사본> --out tracks/_meta/session_checklist_${TODAY}_<세션8>.md"
    fi
    echo "     → 상태 칸을 증거·사유와 함께 채우고, 열린 줄을 운영자에게 표로 보여라(영혼 다지기)."
  else
    for _f in "${_SC_FILES[@]}"; do
      _SC_OUT=$(python3 "$_SC_PY" check --file "$_f" 2>&1); _SC_RC=$?
      case "$_SC_RC" in
        0) echo "✅ ①-g 결과서 형식 OK — ${_f#$FH/} (형식만 본다: 상태가 참인지는 운영자가 본다)" ;;
        1) echo "⚠️  ①-g 결과서에 빈 칸·사유 없는 미완 줄이 있다 — ${_f#$FH/}"
           printf '%s\n' "$_SC_OUT" | tail -8 | sed 's/^/     /' ;;
        4) echo "⚠️  ①-g 결과서 표에 행이 0 개다(DEAD CONTROL) — ${_f#$FH/} · «잴 게 없었다» 가 아니라 «안 적었다» 다" ;;
        *) echo "⚠️  ①-g 결과서 검사 UNMEASURED (rc=$_SC_RC) — ${_f#$FH/}"
           printf '%s\n' "$_SC_OUT" | tail -4 | sed 's/^/     /' ;;
      esac
    done
  fi
else
  echo "⚠️  ①-g session_checklist.py 없음 — skipped, not passed (UNMEASURED)"
fi

# ② FH assets changed today → harvest-loop owed
# NOTE: no `grep -q` here — under `set -o pipefail`, -q's early exit SIGPIPEs git log (141),
# masking a real match as pipeline failure so the warning NEVER fired on true positives
# (caught by a Sonnet blind probe 2026-07-10, 5/5 deterministic repro). `grep -c` reads the
# whole stream; `|| true` guards its exit-1-on-zero.
#
# SATISFIABLE (2026-07-28): this warning used to fire on EVERY close that touched an FH asset, with
# no way for the session to discharge it — the script had no means of observing whether harvest-loop
# ran. A permanently-firing line is noise, and noise trains the runner to skim past the ❌ lines that
# do matter (the same objection raised against pre-push:484 on 2026-07-28 — one standard, both places).
# So the obligation now has a mechanical discharge: a `harvest-loop` mention in TODAY's fh_completed
# file. HONEST SCOPE: this tests ACKNOWLEDGMENT, not execution — the script cannot see a skill run.
# Recording "harvest-loop: skipped, <reason>" discharges it exactly as recording a run does, which is
# correct: CLAUDE.md ② accepts "harvest-loop (or an explicit skip note)". What it now catches is the
# real miss class — closing with FH assets changed and *no decision recorded either way*.
FH_CHANGED=$(git -C "$FH" log --since="today 00:00" --name-only --pretty=format: 2>/dev/null \
     | grep -cE '^(plugins/.*SKILL\.md|\.claude/rules/|templates/|CLAUDE\.md|knowledge/)' || true)
if [ "${FH_CHANGED:-0}" -gt 0 ]; then
  HL_NOTED=0
  [ -f "$FH/tracks/_meta/fh_completed_${TODAY}.md" ] \
    && HL_NOTED=$(grep -ciE 'harvest[-_]loop' "$FH/tracks/_meta/fh_completed_${TODAY}.md" || true)
  if [ "${HL_NOTED:-0}" -gt 0 ]; then
    echo "✅ ② FH assets changed today ($FH_CHANGED path-touch(es)) — harvest-loop decision recorded in fh_completed_${TODAY}.md"
  else
    echo "⚠️  ② FH assets changed today ($FH_CHANGED path-touch(es)) and fh_completed_${TODAY}.md records no"
    echo "     harvest-loop decision — run it, or write one line stating the skip and why (either discharges this)"
  fi
fi

# ②-retro (RECORD-ONLY, 2026-11-30). close_retro granted ⇒ Step 0-d is owed at every close, assets
# changed or not. Measured: a blind Sonnet close read ② and never opened the profile, so the retro
# was skipped as «no FH assets changed». This line names the obligation and the age of the last
# retro signal; it never sets FAIL. A retro signal dated today discharges it. It checks the record's
# shape (retro: line + filled 정정/반복), not whether reflecting happened.
# The checker is resolved next to THIS script (the target repo may be a checkout without it).
if _RS="$(bash "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/retro_age_check.sh" --status --meta "$FH/tracks/_meta" 2>/dev/null)"; then
  case "$_RS" in
    '') : ;;   # not granted, declined, or no profile — nothing owed
    'days=0 '*) echo "✅ ②-retro close_retro granted — today's retro signal is present (${_RS#days=0 })" ;;
    days=none*) echo "ⓘ ②-retro close_retro granted and no countable retro signal exists — write the retro signal now (harvest-loop Step 0-d); the grant is already recorded, do not ask again (record only)" ;;
    days=*) _rd="${_RS%% *}"; echo "ⓘ ②-retro close_retro granted — last retro signal ${_rd#days=} day(s) ago (${_RS#* }); write the retro signal now (harvest-loop Step 0-d) — the grant is already recorded, do not ask again; no FH asset change only skips the rest of harvest-loop (record only)" ;;
    *) echo "ⓘ ②-retro $_RS" ;;   # the checker's own UNMEASURED line
  esac
else
  echo "ⓘ ②-retro retro_age_check.sh failed — retro status UNMEASURED (not «nothing owed»)"
fi

# ④-log real-time completion log — required whenever any commit landed today.
# NAMING: this block does NOT implement CLAUDE.md's ④ (memory hygiene). It implements the
# "Real-time completion tracking" paragraph that sits above the chain. Labelling it ④ meant a green
# "④" told a reader memory hygiene had been verified when nothing had checked it — false coverage,
# the same class as a summary line that prints PASS while the exit code refuses. The label now says
# what it checks. (Numbering mismatch found 2026-08-02 by the lane-writing pass.)
COMMITS_TODAY=$(git -C "$FH" log --since="today 00:00" --oneline 2>/dev/null | wc -l | tr -d ' ')
FC="$FH/tracks/_meta/fh_completed_${TODAY}.md"
if [ "$COMMITS_TODAY" -gt 0 ] && [ ! -f "$FC" ]; then
  echo "❌ ④-log commits landed today but tracks/_meta/fh_completed_${TODAY}.md is missing"
  FAIL=1
fi

# ⑤-catches (RECORD-ONLY — never sets FAIL). Wrap-up ⑤(a) asks every close for a «## 잡은 것» section
# (or «## Catches»), which scripts/catch_tally.py counts. Measured 2026-11-13: 0 of 69 daily files
# (2026-09-01..11-13) carried it, 6 of them after the step shipped (#1058) — nothing reported the absence.
# This line states a property of today's record (present / absent), not a verdict on the session.
if [ -f "$FC" ]; then
  if grep -qE '^##[[:space:]]+(잡은 것|Catches)[[:space:]]*$' "$FC"; then
    echo "✅ ⑤-catches fh_completed_${TODAY}.md has a «## 잡은 것» section"
  else
    echo "ⓘ ⑤-catches fh_completed_${TODAY}.md has no «## 잡은 것» section (record only) — add the table, or «0건 — <what you looked at>»"
  fi
fi

# ⑤-done-anchor (RECORD-ONLY — never sets FAIL, 2026-11-14). A «완료/done» line is a claim about the
# world handed to the next session. arXiv:2611.14654 measured what a tidied record costs the reader:
# an agent's own «completed» action next to an error still in the world lowered recovery 50% → 44%,
# while a truthful note beside the preserved error raised it 51% → 66% (vs a matched neutral note).
# This line checks only a property of the record — does each done-line carry a world anchor (commit
# sha · #PR · run id · file path · URL) — never whether the work is actually done.
if [ -f "$FC" ]; then
  _DONE_RE='완료|[Dd]one|DONE|[Cc]losed'
  _ANCHOR_RE='[0-9a-f]{7,40}|#[0-9]+|[0-9]{8,}|[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+|[A-Za-z0-9_-]+\.(md|sh|py|js|json|yml)|https?://'
  _bare=$(grep -E "$_DONE_RE" "$FC" | grep -vE '^[[:space:]]*#' | grep -vcE "$_ANCHOR_RE")
  if [ "${_bare:-0}" -gt 0 ]; then
    echo "ⓘ ⑤-done-anchor ${_bare} «완료» line(s) in fh_completed_${TODAY}.md name no commit · PR · file (record only) — pair each with its world state, and say what is still unresolved:"
    grep -E "$_DONE_RE" "$FC" | grep -vE '^[[:space:]]*#' | grep -vE "$_ANCHOR_RE" | head -3 | cut -c1-140 | sed 's/^/     /'
  fi
fi

# ④-b npm freshness — files[] assets changed since last version tag → republish owed.
# Patterns are NARROWED to the actually-shipped subpaths (package.json files[]): knowledge/ ships only
# shared/{harness-core,dialogue,rules}; docs/ ships only {codex-compat,CONTRIBUTING,pillars}. A broad
# ^knowledge/ / ^docs/ over-matched git-tracked-but-UNshipped files (e.g. knowledge/shared/learnings/
# subagent_invocations_log.yaml, which changes almost every self-dev session) → guaranteed per-session
# false positive that trains the runner to ignore the line (Axis-2 challenger catch 2026-07-13).
SHIP_RE='^(plugins/|knowledge/shared/(harness-core|dialogue|rules)/|docs/(codex-compat|CONTRIBUTING|pillars)|README|AGENTS\.md|CLAUDE\.md|CHEATSHEET|CATALOG\.md)'
LAST_TAG=$(git -C "$FH" describe --tags --abbrev=0 2>/dev/null || true)
if [ -n "$LAST_TAG" ] && [ -f "$FH/package.json" ]; then
  CHANGED_SINCE_TAG=$(git -C "$FH" diff --name-only "$LAST_TAG"..HEAD 2>/dev/null)
  if printf '%s\n' "$CHANGED_SINCE_TAG" | grep -qE "$SHIP_RE"; then
    echo "⚠️  ④-b npm-shipped assets changed since $LAST_TAG — propose lockstep republish (never auto)"
    # env-purity advisory (2026-08-10, 운영자 «자체점검기 모듈화»): 큰 업그레이드 시점 = 출하자산
    # 변경 시점 — 공유층의 환경-전용 산문을 세서 포인터화/독해규칙 후보를 표면화한다 (advisory).
    [ -x scripts/env_purity_scan.sh ] && bash scripts/env_purity_scan.sh 2>/dev/null | tail -3
  fi
  # ④-b-drift: auto-FIRE a drift-CANDIDATE reminder (not a parity verdict) — **in BOTH directions**.
  # The two entry points are read by DIFFERENT runtimes (CLAUDE.md → Claude Code · AGENTS.md/codex-compat
  # → Codex/OpenCode and other non-CC runtimes). A rule that lands in only one is INVISIBLE to the other,
  # so either file changing alone is a candidate — not just the CC→Codex direction.
  # HONEST SCOPE: this tests file co-occurrence, not topical parity — false-positive (a genuinely
  # runtime-specific change needs no mirror) and false-negative (file touched for an unrelated reason)
  # are both possible. The reminder is mechanized; the drift DETERMINATION stays judged (sync, or record
  # drift:none).
  # Origin (2026-07-19): the REVERSE direction was unwired and a real miss slipped through — a field
  # harness's boundary-crossing behavior rules landed in AGENTS.md only, leaving Claude Code sessions
  # unaware of a rule whose violation destroys a downstream harness's identity. Half a check caught none
  # of it, because the miss happened to travel the unwired way.
  _ENTRY_CC='^(CLAUDE\.md|knowledge/shared/(harness-core|dialogue|rules)/)'
  _ENTRY_CX='^(AGENTS\.md|docs/codex-compat)'
  if printf '%s\n' "$CHANGED_SINCE_TAG" | grep -qE "$_ENTRY_CC" \
     && ! printf '%s\n' "$CHANGED_SINCE_TAG" | grep -qE "$_ENTRY_CX"; then
    echo "⚠️  ④-b drift candidate (CC→Codex): shipped CLAUDE.md/knowledge changed but AGENTS.md/docs/codex-compat did not — JUDGE entry-point parity (sync, or record drift:none if genuinely unaffected)"
  fi
  if printf '%s\n' "$CHANGED_SINCE_TAG" | grep -qE "$_ENTRY_CX" \
     && ! printf '%s\n' "$CHANGED_SINCE_TAG" | grep -qE "$_ENTRY_CC"; then
    echo "⚠️  ④-b drift candidate (Codex→CC): AGENTS.md/docs/codex-compat changed but CLAUDE.md/knowledge did not — JUDGE entry-point parity (a rule living only in AGENTS.md is invisible to Claude Code sessions)"
  fi
fi

# ④-e DISPATCH-LOG RECONCILIATION — mechanical, because prose failed completely.
# CLAUDE.md makes an invocation-log entry MANDATORY immediately after any custom sub-agent
# invocation (it feeds the 60/40 promotion gate and the UAP loop). Measured 2026-08-02: a single
# session dispatched 20+ subagents and logged ZERO — not a marginal lapse, a total one, in the same
# session that RECOVERED that very log file from a branch about to be deleted. An obligation that
# loses 20 times out of 20 is not under-emphasised; it is unmechanized. Per this repo's own rule
# (1-2 occurrences -> prose; N>=3 or a repeat on another surface -> mechanize), this is well past it.
#
# The check is a RECONCILIATION, not an auto-writer. A hook cannot fill `outcome` or `evidence`
# without fabricating judgment, and a fabricated log entry is worse than a missing one — it would
# poison the promotion gate with invented outcomes. So the hook only TALLIES (SubagentStop appends a
# date line) and this step compares the tally against today's entries.
#
# It deliberately does NOT demand 1:1. Consolidating twenty challenger rounds into one entry with
# measured counts is better bookkeeping than twenty stubs, and punishing it would train stub-spam.
# What it catches is the failure that actually happened: dispatches occurred and NOTHING was written.
# ABSENCE IS NOT ZERO. The tally comes from a SubagentStop hook configured in `.claude/settings.json`,
# which is GITIGNORED by design (it also carries local permissions). So a fresh clone, another
# machine, or a wiped settings file has no hook — and without this branch the check would read an
# empty tally as "no dispatches today" and pass in silence. That is the exact fail-open this whole
# step exists to close, re-created inside it; caught before commit by asking where the tally comes
# from. Installable snippet: templates/subagent-tally-hook.json.
TALLY="$FH/tracks/_meta/.subagent_dispatch_tally"
LOG="$FH/knowledge/shared/learnings/subagent_invocations_log.yaml"
# 🟥 2026-09-26 — «installed» means CURRENT, not PRESENT. The old test was
# `grep -q '"SubagentStop"'`, which also passed an install still carrying the pre-2026-09-25
# INLINE hook (date-only append, counts Claude Code's internal agents as dispatches). The template
# itself says «RE-MERGE», and nothing compared the gitignored installed copy against it. So the
# verdict now comes from hook_drift_check.sh: CURRENT → measured · STALE → old hook, re-merge ·
# ABSENT → none · UNKNOWN (read failure / checker missing) → NOT MEASURED, never folded into OK.
# Lane: scripts/test_hook_drift_lanes.sh (incl. a revert probe back to the presence grep).
HOOK_OK=0
HOOK_STATE=UNKNOWN
if [ -f "$FH/scripts/hook_drift_check.sh" ]; then
  HOOK_STATE=$(bash "$FH/scripts/hook_drift_check.sh" --settings "$FH/.claude/settings.json" \
                 --templates "$FH/templates" --only subagent_tally_hook.sh --verdict 2>/dev/null)
  case "$HOOK_STATE" in (CURRENT|STALE|ABSENT|UNKNOWN) ;; (*) HOOK_STATE=UNKNOWN ;; esac
fi
[ "$HOOK_STATE" = CURRENT ] && HOOK_OK=1
case "$HOOK_STATE" in
  (STALE)
    echo "⚠️  ④-e dispatch log NOT MEASURED — 옛 훅: the SubagentStop tally hook in .claude/settings.json"
    echo "     differs from templates/subagent-tally-hook.json (re-merge needed — an old inline hook"
    echo "     counts internal agents as dispatches). Re-merge that block, then re-run." ;;
  (ABSENT)
    echo "⚠️  ④-e dispatch log NOT MEASURED — no SubagentStop tally hook in .claude/settings.json"
    echo "     (that file is gitignored, so a fresh clone has none). An unmeasured dispatch count is"
    echo "     NOT a count of zero. Install: templates/subagent-tally-hook.json → .claude/settings.json" ;;
  (UNKNOWN)
    echo "⚠️  ④-e dispatch log NOT MEASURED — could not determine whether the tally hook is current"
    echo "     (settings unreadable, or scripts/hook_drift_check.sh missing). Not a pass." ;;
esac
# `grep -c` PRINTS 0 and EXITS 1 when the count is zero. Under `set -o pipefail` (line 16) that
# makes the pipeline fail, `|| echo 0` appends a SECOND line, and the value becomes "0\n0" — which
# `[ -eq ]` rejects as a bash error, so the branch it guards is skipped. The guard was therefore
# disarmed in EXACTLY the case it exists for (zero log entries). Measured 2026-08-04 during a close:
# the check printed ✅ while `[: 0\n0: integer expression expected` went to stderr.
# Fix = no `|| echo`, plus integer sanitation. This is the documented prescription for this class
# ([[feedback_pipefail_fallback_disarms_guard]]) applied to the checker that cited it.
_int() { case "${1:-}" in (''|*[!0-9]*) echo 0 ;; (*) echo "$1" ;; esac; }
# 🟥 2026-08-26 (cross-family/codex) — the fix above closed the `0\n0` half and left the OTHER
# half open: `|| true` + `_int` folded a READ FAILURE into the same 0 as a genuine no-match, so an
# unreadable tally rendered as "✅ no sub-agent dispatches tallied today" — a green nobody measured.
# `grep -c` separates the three cleanly: rc 0 = matched, rc 1 = no match (a REAL zero), rc >= 2 =
# grep itself failed. Only the first two are counts; the third is UNMEASURED and must not be 0.
# ([[feedback_not_found_is_not_zero_family]] — `not found` != `0`, applied to this checker.)
# 🟥 Kept as a HELPER + a ONE-LINE assignment on purpose: test_dispatch_log_lanes.sh lifts the
# subject's own `^DISPATCHED=` / `^LOGGED=` line and evaluates it, precisely so the lane cannot go
# green on a needle that no longer matches real behaviour. A multi-line if/else defeats that lift.
_cnt() {  # $1 = a path that must EXIST (or "" to skip that test); rest = the reader command.
          # Three states, not two — the lane below pins all three:
          #   path absent        -> 0          a tally that was never written IS zero dispatches;
          #                                    calling that UNMEASURED false-blocks every clean
          #                                    close on a fresh install, and an over-blocking close
          #                                    gate trains the --no-verify reflex that disarms the
          #                                    Destructive-Op gate sharing that hook.
          #   reader rc 0 or 1   -> the count  (rc 1 = grep's honest "no match")
          #   reader rc >= 2     -> UNMEASURED the reader ITSELF failed; folding that into 0 printed
          #                                    "no dispatches tallied today" on something nobody read.
  _c_f="$1"; shift
  if [ -n "$_c_f" ] && [ ! -e "$_c_f" ]; then echo 0; return; fi
  _c_out=$("$@" 2>/dev/null); _c_rc=$?
  if [ "$_c_rc" -ge 2 ]; then echo UNMEASURED; else _int "$(printf '%s' "$_c_out" | tr -d ' ')"; fi
}
DISPATCHED=$(_cnt "$TALLY" grep -c "^$TODAY$" "$TALLY")
# Both quotings, because the file carries both: hand-written entries use `- date: 2026-08-02`
# while anything appended via yaml.dump renders `- date: '"'"'2026-08-02'"'"'`. Matching one form counted
# half the entries as absent — a divergent-normalizer miss inside the check that exists to catch
# missing records. Known-pair calibrated below in test_dispatch_log_lanes.sh.
# ── 전환 설계: 레거시 단일 파일 ∪ 세션별 디렉터리를 **둘 다** 읽는다 ────────────
# WHY: 같은 파일 끝에 여러 세션이 append 하면 브랜치 병합이 확정 충돌이고, 그 해소가
# 조용히 손상된다 — git 이 엔트리 헤더 한 줄을 공통 접두로 밀어내서 «양쪽 다 보존»이라는
# 정답 해소가 엔트리를 흡수시킨다(2026-08-09 재현: 항목 133/정답 134, 파싱은 통과).
# 처방은 세션당 한 파일. 다만 **마이그레이션과 배선을 같은 커밋에 묶으면** 아직 머지 안 된
# 원장 브랜치와 대형 충돌이 나므로, 소비자를 먼저 «둘 다 읽게» 만든다. 그러면 데이터가
# 언제 옮겨가든 이 검사는 안 깨진다. 두 상태 모두 known-pair 로 고정돼 있다.
LOGDIR="$FH/knowledge/shared/learnings/subagent_invocations"
_cat_logs() {  # 다중 파일에 grep -c 를 직접 걸면 파일별 `경로:개수` 를 찍어 합산이 깨진다(실측).
  { [ -f "$LOG" ] && cat "$LOG"; [ -d "$LOGDIR" ] && cat "$LOGDIR"/*.yaml; } 2>/dev/null
}
_log_grep() {  # 🟥 MUST stay multi-line: the lane lifts defs with /^_name\(\) \{/,/^\}/ and a
               # one-liner has no `}` at column 0, so the range never closes and the extraction
               # silently swallows the rest of the file (measured 2026-08-26).
  _cat_logs | grep -cE "^- date: *'?$TODAY'?"
}
LOGGED=$(_cnt "" _log_grep)   # _cat_logs already renders absence as empty, not as an error
if [ "$DISPATCHED" = UNMEASURED ] || [ "$LOGGED" = UNMEASURED ]; then
  echo "❌ ④-e dispatch log: COULD NOT MEASURE (tally=$DISPATCHED, log=$LOGGED) — a read error is"
  echo "     not a count of zero. Fix the read before closing; do not treat this as 'no dispatches'."
  FAIL=1
elif [ "${DISPATCHED:-0}" -gt 0 ] && [ "${LOGGED:-0}" -eq 0 ]; then
  echo "❌ ④-e $DISPATCHED sub-agent dispatch(es) today and ZERO invocation-log entries — the 60/40"
  echo "     promotion gate and the UAP loop both read that file; an unlogged session is invisible to"
  echo "     them. Append to knowledge/shared/learnings/subagent_invocations_log.yaml (consolidated"
  echo "     per class is fine — record counts and outcomes, not one stub per dispatch)."
  FAIL=1
elif [ "${DISPATCHED:-0}" -gt 0 ]; then
  echo "✅ ④-e dispatch log: $DISPATCHED dispatch(es) today, $LOGGED log entr(ies) recorded"
elif [ "$HOOK_OK" -eq 1 ]; then
  echo "✅ ④-e dispatch log: no sub-agent dispatches tallied today"
fi

# ④-f CONFIG FINGERPRINT (advisory, never blocks) — 2026-09-26.
# A sub-agent's measurement run overwrote this checkout's .claude/settings.json and CLAUDE.md on 2026-09-26 and
# nothing noticed: settings is gitignored (no status line, no undo). fh_session_load.sh snaps
# sha256+mtime of six config files at SessionStart; this compares and NAMES what changed.
# Advisory because a session may change its own settings on purpose. No snapshot → NOT MEASURED
# (never «unchanged»). Lane: scripts/test_session_config_fingerprint_lanes.sh.
if [ -f "$FH/scripts/session_config_fingerprint.sh" ]; then
  # Capture FIRST, then decorate — piping into sed hid the checker's rc (2026-09-26, cross-family).
  _FP_OUT=$(bash "$FH/scripts/session_config_fingerprint.sh" compare --fh "$FH" 2>&1); _FP_RC=$?
  printf '%s\n' "$_FP_OUT" | sed 's/^/④-f /'
  case "$_FP_RC" in
    (0|1|3) ;;   # unchanged · changed (advisory) · NOT MEASURED — all already printed above
    (*) echo "⚠️  ④-f config fingerprint NOT MEASURED — checker exited $_FP_RC (instrument error, not «unchanged»)" ;;
  esac
else
  echo "⚠️  ④-f config fingerprint NOT MEASURED — scripts/session_config_fingerprint.sh missing"
fi

# ⑤ CARD-LAST invariant — the card must be the NEWEST close artifact. A card older than
# fh_completed / signal files written this session = ⑤ ran before ①–④ finished (the bug class).
if [ -f "$CARD" ]; then
  CARD_E=$(_mtime "$CARD")
  NEWER=$(find "$FH/tracks/_meta" -maxdepth 1 -type f \( -name "fh_completed_*.md" -o -name "fh_signal_*.md" \) -newer "$CARD" 2>/dev/null | wc -l | tr -d ' ')
  if [ "$NEWER" -gt 0 ]; then
    echo "❌ ⑤ card-last violated — $NEWER close artifact(s) newer than the session card; re-run ⑤ (delta update)"
    # NAME the offenders. Recurrence N=3 (2026-07-28, three closes in one day): every repair so far
    # was a prose vow ("next time I'll write the finding into the card first") and every one failed,
    # because the reflex fires mid-close. What is mechanizable is not the reflex but the COST of the
    # miss — a bare count makes ⑤ a re-read of the whole session, while naming the files and showing
    # what landed after the card makes the delta update a minute's work, which is what actually gets
    # done rather than deferred. Diagnosis, not prevention: this line does not claim to stop the miss.
    find "$FH/tracks/_meta" -maxdepth 1 -type f \( -name "fh_completed_*.md" -o -name "fh_signal_*.md" \) -newer "$CARD" 2>/dev/null \
      | while IFS= read -r f; do
          echo "     ↳ ${f#"$FH"/}"
          tail -n 3 "$f" 2>/dev/null | sed 's/^/         │ /'
        done
    echo "     → fold the above into the card, save the card LAST, then re-push."
    FAIL=1
  else
    echo "✅ ⑤ card is the newest close artifact (card-last holds)"
  fi

  # ⑤ tie probe (ADVISORY — never changes the verdict, never blocks).
  # `-newer` is a STRICT comparison, so an artifact whose mtime exactly equals the card's is invisible
  # to the check above: ⑤ reports card-last holds when the ordering was never actually established.
  # That is the same blind spot that made the ⑤-N *lane* flake in CI on 2026-08-02, one layer down —
  # and the lane repair hardened the fixture, not this production path, which still runs against
  # ordinary session writes with no deterministic separation.
  # Why advisory and not a verdict: tightening ⑤ to treat a tie as a violation would BLOCK a healthy
  # close whose two writes happened to land in one clock tick, and an over-blocking close gate trains
  # the override reflex that disarms it (the same reasoning the ⑤-P lane already encodes). Whether
  # real closes ever tie is UNMEASURED — so this line measures it instead of guessing at a fix.
  # Diagnosis, not prevention; promote it to a verdict only on evidence that ties actually occur.
  #
  # COST, measured before shipping (this runs on every push via the pre-push hook, so an unbounded
  # per-file cost is a live regression, not a design risk). `! -newer "$CARD"` does the only safe
  # narrowing: strictly-newer files are already reported by ⑤ above, so the in-loop "is it newer?"
  # check is redundant and dropped — one fork per candidate, not two.
  # A `-mtime -1` bound was tried and REMOVED: it scopes the window to *now*, but the invariant is
  # anchored to the *card*, and this script runs on every push — routinely against a card written
  # days ago. Two artifacts tied with an old card then fall outside the window and ⑤ reports
  # card-last holds on an ordering never established, with the probe scoped out of seeing it. Speed
  # that hides the thing being measured is not speed. Measured cost of the correct form on the
  # current corpus: 140 candidates, 0.57s. Linear in tracks/_meta; revisit if that reaches thousands.
  #
  # Both emitted lines start with the same literal `⚠️  ⑤ tie` on purpose — the pre-push hook greps
  # for it, and when the two lines carried different prefixes the hook surfaced the warning while
  # dropping the sentence that says what to do about it, leaving a reader with only "⑤'s strict
  # comparison cannot see it" — precisely the misreading the summary line exists to prevent.
  # Keep the shared prefix; test_session_close_lanes.sh ⑤-T asserts the hook's exact pattern.
  TIES=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    [ -n "$(find "$CARD" -newer "$f" 2>/dev/null)" ] && continue      # strictly older → fine
    TIES=$((TIES + 1))
    echo "⚠️  ⑤ tie: ${f#"$FH"/} shares the card's exact mtime — ⑤'s strict comparison cannot see it"
  done <<EOF
$(find "$FH/tracks/_meta" -maxdepth 1 -type f \( -name "fh_completed_*.md" -o -name "fh_signal_*.md" \) ! -newer "$CARD" 2>/dev/null)
EOF
  # What a recurring tie would actually license (cross-family correction, 2026-08-02): NOT making ⑤'s
  # comparison non-strict. Ties do not show the comparison is too strict — they show **mtime is not a
  # reliable witness of close ordering on this machine**. A non-strict ⑤ would convert every same-tick
  # healthy close into a false block, which is the failure mode ⑤-P exists to prevent. The fix that
  # ties would justify is an explicit ordering record (the card writing a marker ①–④ can be compared
  # against) or a deterministic close write sequence — not a looser comparison.
  [ "$TIES" -gt 0 ] && echo "⚠️  ⑤ tie → $TIES artifact(s) ordering-ambiguous. If this recurs, mtime is not a sound ordering witness here; the fix is an explicit ordering record, NOT making ⑤ non-strict (that would false-block every healthy same-tick close)."
else
  echo "❌ ⑤ session card missing: $CARD"
  FAIL=1
fi

# ⑤-b card-drift probe — 카드의 "부재 주장"을 실물과 대조 (advisory, never FAIL).
# WHY (N=3, 2026-07-22 주간감사 🟥1): 카드 🔴 "frontier-digest 미가동 — 로그도 산출물도 0"이
# 오판정이었다(실측 launchd 14/14 발화·산출 12/14). 07-20 S-4 재발에 이어 3회째 →
# operations.md §Recurrence escalation: 습관 규칙이 아니라 기계 프로브.
# HONEST SCOPE: 카드 🔴/🟡 줄에서 부재-주장 키워드를 잡고, 그 줄의 이름/경로 토큰으로
# 실물을 글롭 검색한다. 어휘가 안 겹치면 못 잡는다(무음 FN) — 앵커지 floor 가 아니다.
# 방향은 advisory: 가역 표면에서 하드 블록은 --no-verify 를 학습시킨다(#165 HIGH-1 동일 원리).
# COLLATION-FREE BY CONSTRUCTION (2026-07-31, diagnosed ON the runner after two local hypotheses
# were refuted). This regex used to contain the Hangul RANGE `[^가-힣]`. A multibyte range inside a
# bracket expression is collation-dependent, and GNU grep in the C locale — the GitHub runner's
# default — rejects it outright:  `grep: Invalid collation character`.
# The failure mode is what makes it serious: grep writes that to stderr, exits 2, and emits NOTHING.
# Downstream this is indistinguishable from exit 1 "no match", so the pipeline produced zero lines
# and the probe concluded "no absence claims in the card" — CLEAN — on every input, positive and
# negative alike. Its 7 lanes had passed 3/3 on macOS for weeks because BSD grep accepts the range.
# Same shape as the pyyaml CI trigger caught earlier the same day: grep's ERROR status folded into
# its NO-MATCH branch. `not found != 0`, and neither is `could not look`.
# The replacement uses an ASCII-only class, which has no collation to be invalid. SEMANTIC SHIFT,
# stated rather than hidden: the original meant "산출물 then non-Hangul then 0" (keep the claim
# inside one clause); this means "산출물 then no DIGIT within 20 chars then 0". Slightly wider, and
# the lanes below are what pin that it did not become too wide.
_ABSENCE_RE='미가동|산출물[^0-9]{0,20}0|로그[^0-9]{0,20}0|0건|부재|안 돌|미생성|not running|no output|zero output'
# 부정/정정 문맥 가드 — 부재-주장을 **인용하며** 정정하는 줄만 건너뛴다. 판별자는 debunk
# 어휘 단독이 아니라 **부재-키워드가 인용부호 안에 있는가** — challenger A-1 실측: 살아있는
# 주장 + 무관한 '정정 필요' 가 같은 줄이면 debunk-단독 가드가 진짜 경고를 무음 삼켰다(FN).
_DEBUNK_RE='오판정|정정|거짓|아니었|반증'
_QUOTED_ABSENCE_RE='["“”'"'"'『][^"“”'"'"'』]*(미가동|부재|미생성)'
if [ -f "$CARD" ]; then
  DRIFT_HITS=0
  while IFS= read -r line; do
    # 부재-주장 줄에서 검증 가능한 토큰 2계층 추출:
    #  (a) 명시 경로/글롭 (슬래시나 * 포함) — 그대로 글롭 확장
    #  (b) 이름 토큰 (하이픈/언더스코어 포함 ≥6자, e.g. frontier-digest) — -/_ 정규화 후
    #      tracks/_meta{,/logs} 파일명 부분일치 검색
    # `*` 는 추출 클래스에서 제외 — 마크다운 강조(**tok**)가 토큰에 붙어 글롭 분기로
    # 오폭한다(known-pair P 픽스처가 잡은 계기 불량, 2026-07-23). 경로 판정은 슬래시로만.
    tokens=$(printf '%s\n' "$line" | grep -oE '[A-Za-z0-9_./-]+' \
             | sed 's/^[.-]*//; s/[.-]*$//' \
             | grep -E '(/|[A-Za-z0-9]+[-_][A-Za-z0-9]+)' | grep -E '.{6,}' \
             | grep -vE '^[0-9._-]+$' | sort -u)   # 날짜/숫자 토큰 제외 (실카드 FP)
    [ -z "$tokens" ] && continue
    while IFS= read -r tok; do
      found=0
      case "$tok" in
        */*)  # (a) 경로 — **파일만** 인정(-f). 디렉토리를 세면 카드의 위치-언급
              # (tracks/_meta/ 등)이 "실물"로 잡힌다(challenger A-2 FP). 인프라 루트 제외.
          case "$tok" in tracks/_meta|tracks/_meta/|tracks/_meta/logs|tracks/_meta/logs/) continue ;; esac
          # shellcheck disable=SC2086
          for f in $FH/$tok $FH/${tok}*; do [ -f "$f" ] && found=$((found+1)); done ;;
        *)         # (b) 이름 토큰 — 양쪽 구분자 변형으로 검색
          norm_u=$(printf '%s' "$tok" | tr '-' '_'); norm_h=$(printf '%s' "$tok" | tr '_' '-')
          found=$(find "$FH/tracks/_meta" -maxdepth 2 -type f ! -name "$(basename "$CARD")" \( -name "*${norm_u}*" -o -name "*${norm_h}*" \) 2>/dev/null | wc -l | tr -d ' ') ;;
      esac
      if [ "${found:-0}" -gt 0 ]; then
        echo "⚠️  ⑤-b card-drift: 카드가 부재를 주장하는데 실물이 있다 — 토큰 '$tok' 매치 ${found}건. 줄: $(printf '%s' "$line" | cut -c1-80)…"
        echo "     → 주장을 손검증하라 (미가동≠산출누락 — 07-22 오판정 클래스). advisory, 차단 아님."
        DRIFT_HITS=$((DRIFT_HITS+1)); break
      fi
    done <<CARD_TOK_EOF
$tokens
CARD_TOK_EOF
  done <<CARD_LINE_EOF
$(grep -E '(🔴|🟡)' "$CARD" 2>/dev/null | grep -E "$_ABSENCE_RE" | grep -v '^description:' \
   | while IFS= read -r _l; do
       if printf '%s\n' "$_l" | grep -qE "$_DEBUNK_RE" \
          && printf '%s\n' "$_l" | grep -qE "$_QUOTED_ABSENCE_RE"; then continue; fi
       printf '%s\n' "$_l"
     done || true)
CARD_LINE_EOF
  [ "$DRIFT_HITS" -eq 0 ] && echo "✅ ⑤-b no card absence-claim contradicted by on-disk artifacts"
fi

# ⑤-S STATUS-TAG probe (ADVISORY — never sets FAIL). Each «🌅 다음에 볼 것» item in the newest card
# block should open with one tag from a closed set, so the next session reads state instead of
# re-deriving it. Presence/type only; whether the tag is true stays judgment. Anchor: card_status_tags.sh.
if [ -f "$FH/scripts/card_status_tags.sh" ]; then
  bash "$FH/scripts/card_status_tags.sh" "$CARD"
  _ST_RC=$?
  [ "$_ST_RC" = 0 ] || [ "$_ST_RC" = 3 ] || echo "⚠️  ⑤-S status tags NOT MEASURED — checker exited $_ST_RC (instrument error)"
else
  echo "⚠️  ⑤-S status tags NOT MEASURED — scripts/card_status_tags.sh missing"
fi

# ⑤-C CARRY-OVER probe — 카드 재작성이 «아직 안 온 기한» 을 날렸는가.
# WHY (2026-08-24, 실측 손실 1건): ⑤ 재작성이 delta update 가 아니라 새로 쓰기가 되어 미완·
# 시각박힌 항목이 통째로 사라졌다 — 그날 저녁 19:00 게시, 다음날 GeekNews, 14일 referrer 측정,
# 08-26 미팅. 세션은 "BEFORE 172 → AFTER 101" 이라는 diff 를 출력하고도 «줄었다» 만 말하고
# «무엇이 빠졌나» 는 보지 않았다. 운영자가 물어서 발견 — 자력 아니다.
# 🟥 이것은 tier 문제가 아니라 WIRING 문제다. 카드 규율(§Session Wrap-up)은 「완료 항목이
# 남는 게 버그」라고 한 방향만 적고 있고, 그 역방향(미완이 사라지는 것)은 검사가 0줄이었다.
# 규율이 한 방향만 적혀 있으면 그 반대는 안 보인다. base op 이 살리언스에만 얹혀 있었으므로
# sonnet_floor_doctrine §tier-gated base op = defect 에 해당한다 — N 을 세기 전에 닫는다.
#
# WHAT IT ASSERTS (채널이지 결론이 아니다 — CLAUDE.md §Mechanization Boundary):
#   「이전 카드에 있던 **미래 날짜**가 오늘 카드나 오늘 fh_completed 에 여전히 나타나는가」
#   = 기록의 성질(존재·귀속). 「이 항목을 지워도 되는가」는 **판정하지 않는다** — 그건 판단이고
#   얼리면 오늘의 판단이 내일의 천장이 된다. 완료 처리했으면 fh_completed 에 날짜가 남으므로
#   그 경로로 통과한다.
#
# HONEST SCOPE:
#   · 판별자는 `YYYY-MM-DD` / `MM-DD` 토큰뿐이다. 날짜 없이 적힌 미완(«4090 부팅 UNKNOWN»)은
#     구조적으로 못 잡는다 — 앵커지 floor 가 아니다.
#   · 이전 카드는 companion store 의 git 이력에서 온다. 그게 없는 install(대부분의 소비자)에서는
#     **SKIP 이고 PASS 가 아니다** — 미측정을 초록으로 접지 않는다.
#   · ASCII 클래스만 쓴다. 다국어 RANGE 를 bracket 안에 넣으면 C 로케일 GNU grep 이
#     `Invalid collation character` 로 exit 2 하고 **아무것도 안 뱉는다** → no-match 와 구분 불가
#     (⑤-b 가 2026-07-31 에 정확히 그렇게 무음 통과했다).
# DEGRADE: 이전 카드 못 구함 → SKIP(미측정 표기) · 구했는데 미래날짜 유실 → FAIL=1.
#   FAIL 은 FH_SESSION_CLOSE=1 인 close push 만 막고 일반 push 는 surface 한다(가역 표면 규율).
#   과차단 시 override: FH_CARRYOVER_OK=1 (무엇을 우회했는지 출력에 남는다).
# 기본값을 두지 않는다 — companion store 의 이름은 install 마다 다르고, 특정 이름을 공개
# 파일에 박으면 그 자체가 operator-private 토큰이다(이 줄은 실제로 그렇게 한 번 차단됐다).
# 설정은 각자의 로컬 바인딩에서 FH_COMPANION_STORE 로 준다.
_CARRY_STORE="${FH_COMPANION_STORE:-}"
_CARRY_MIRROR="tracks-meta/reference_next_session_starter.md"
if [ ! -f "$CARD" ]; then
  : # ⑤ 가 이미 카드 부재를 FAIL 로 보고했다 — 여기서 중복 보고하지 않는다
elif [ "${FH_CARRYOVER_OK:-0}" = "1" ]; then
  echo "⚠️  ⑤-C SKIPPED by FH_CARRYOVER_OK=1 — 이전 카드의 미래-날짜 유실 검사를 우회했다"
elif [ -z "$_CARRY_STORE" ] || [ ! -d "$_CARRY_STORE/.git" ]; then
  echo "⬜ ⑤-C SKIPPED (not PASS) — companion store 미설정/부재 (FH_COMPANION_STORE). 이전 카드를 못 구해 UNMEASURED"
else
  _TODAY_YMD=$(date +%Y-%m-%d)
  # 오늘 이전에 기록된 마지막 카드 버전. 오늘자 sync 커밋들은 이미 재작성본이라 제외한다.
  _PRIOR_SHA=$(git -C "$_CARRY_STORE" log --before="${_TODAY_YMD}T00:00:00" -1 --format=%H -- "$_CARRY_MIRROR" 2>/dev/null || true)
  if [ -z "$_PRIOR_SHA" ]; then
    echo "⬜ ⑤-C SKIPPED (not PASS) — 오늘 이전 카드 버전이 이력에 없다 (첫 세션?) — UNMEASURED"
  else
    _PRIOR_CARD=$(git -C "$_CARRY_STORE" show "$_PRIOR_SHA:$_CARRY_MIRROR" 2>/dev/null || true)
    if [ -z "$_PRIOR_CARD" ]; then
      echo "⬜ ⑤-C SKIPPED (not PASS) — 이전 카드를 읽지 못했다 ($_PRIOR_SHA) — UNMEASURED"
    else
      # 이전 카드의 날짜 토큰 중 «오늘 이상» 인 것만. YYYY-MM-DD 와 MM-DD 둘 다 본다.
      _TODAY_MD=$(date +%m-%d)
      _FUTURE_DATES=$(printf '%s\n' "$_PRIOR_CARD" \
        | grep -oE '20[0-9]{2}-[0-9]{2}-[0-9]{2}|(^|[^0-9])[01][0-9]-[0-3][0-9]([^0-9]|$)' 2>/dev/null \
        | grep -oE '20[0-9]{2}-[0-9]{2}-[0-9]{2}|[01][0-9]-[0-3][0-9]' 2>/dev/null \
        | sort -u | while IFS= read -r d; do
            # bash 3.2(macOS)는 $( ) 안의 case 패턴 ')' 를 오파싱한다 — 길이로 가른다
            _ref="$_TODAY_MD"
            if [ ${#d} -eq 10 ]; then _ref="$_TODAY_YMD"; fi
            if [ "$d" = "$_ref" ]; then printf '%s\n' "$d"
            elif [ "$d" \> "$_ref" ]; then printf '%s\n' "$d"
            # A date without a year wraps at the year end: on 12-30 a card's «01-03» is next week, not last January.
            # Only 11-12월 → 01-02월 is read that way; the rest of the year keeps the plain order.
            elif [ ${#d} -eq 5 ] && [ "$_TODAY_MD" \> "10-31" ] && [ "$d" \> "01-00" ] && [ "$d" \< "03-01" ]; then printf '%s\n' "$d"
            fi
          done)
      _LOST=0
      if [ -n "$_FUTURE_DATES" ]; then
        _TODAY_LOG="$FH/tracks/_meta/fh_completed_${_TODAY_YMD}.md"
        while IFS= read -r d; do
          [ -z "$d" ] && continue
          if grep -qF "$d" "$CARD" 2>/dev/null; then continue; fi
          if [ -f "$_TODAY_LOG" ] && grep -qF "$d" "$_TODAY_LOG" 2>/dev/null; then continue; fi
          _CTX=$(printf '%s\n' "$_PRIOR_CARD" | grep -F "$d" | head -1 | cut -c1-90)
          echo "❌ ⑤-C carry-over 유실: 이전 카드의 미래 기한 '$d' 가 오늘 카드에도 fh_completed 에도 없다"
          echo "     이전 카드 원문: $_CTX"
          _LOST=$((_LOST+1))
        done <<CARRY_EOF
$_FUTURE_DATES
CARRY_EOF
      fi
      if [ "$_LOST" -gt 0 ]; then
        echo "   ⇒ ⑤ 는 delta update 다. 완료면 fh_completed 에 적고, 이월이면 카드에 남겨라."
        echo "     정당하게 취소된 항목이면: FH_CARRYOVER_OK=1 FH_SESSION_CLOSE=1 git push"
        FAIL=1
      else
        echo "✅ ⑤-C 이전 카드의 미래 기한이 전부 카드/완료로그에 살아 있다 (prior=${_PRIOR_SHA%%??????????????????????????????????})"
      fi
    fi
  fi
fi

# ── ①-e STRAY PATH (advisory) ────────────────────────────────────────────────
# 🟥 `git status` 는 **빈 디렉터리를 안 보여준다**(`--porcelain` 도 `-uall` 도 0; 파일 하나
#    넣으면 1 — known-pair 로 확인). 그래서 「트리 깨끗」이 이 클래스에 대해선 **부재 증명이
#    아니다.** 2026-08-31 하루에 세 번 났고(거버너 레포 2 · 병렬 팔 레포 1) 세 번 다 «깨끗»
#    보고 뒤에 발견됐다. 그중 하나는 채점기 레인의 전수 grep 을 rc=2 로 죽였다.
# 🟥 **advisory 다 — 막지 않는다.** 빈 디렉터리 하나로 push 를 막으면 그것이 `--no-verify` 를
#    훈련시키고, 같은 훅의 Destructive-Op 게이트를 무장해제한다. 시끄럽게 하되 안 막는다.
if [ -x "$FH/scripts/stray_path_scan.sh" ]; then
  _sp_out=$(bash "$FH/scripts/stray_path_scan.sh" "$FH" 2>&1); _sp_rc=$?
  case "$_sp_rc" in
    1) printf '%s\n' "$_sp_out" ;;
    2) echo "⚠️  ①-e stray-path 스캔 불가 — UNMEASURED (0 으로 읽지 마라)" ;;
  esac
else
  echo "⚠️  ①-e stray_path_scan.sh 없음 — skipped, not passed"
fi

# ── ①-f PUSH-ZONE advisory (surface-not-block; mirrors the pre-push hook's own zone check) ────
# WHY: templates/.git-hooks/pre-push blocks a single push whose remote sits outside the owner-
# account list, but it only ever sees the ONE push in front of it. The 2026-07-26 miss this whole
# axis exists for was a multi-repo ROUND — CLAUDE.local.md §REST API push 계정규칙 was applied
# correctly to one org repo and forgotten on another in the SAME round. `scripts/push_zone_check.sh`
# is the hand-run ENUMERATE tool for that round; wiring it here means it runs at least once per
# close without the operator separately remembering to ask for it — same shape as the ①-b open-PR
# sweep above. Advisory only: it lists, it never blocks (CLAUDE.md §Surface-Class Degrade Invariant,
# reversible half — a session-close check is not the irreversible boundary; that is the pre-push
# hook's job). Applicability is mechanical: both the script and an owner-account list must exist,
# or this reports UNCALIBRATED rather than guessing.
_PZ_SCRIPT="$FH/scripts/push_zone_check.sh"
_PZ_OWNERS="${PUSH_ZONE_OWNERS:-$FH/.claude/rules/.push-zone-owners}"
if [ -x "$_PZ_SCRIPT" ] && [ -f "$_PZ_OWNERS" ]; then
  if _pz_out=$(bash "$_PZ_SCRIPT" 2>&1); then
    # Counts only — the enumerator prints owner-account names and per-repo owners, and this close
    # output lands in transcripts and session cards. The pre-push block never prints the list; this
    # advisory must not either (codex #9, 2026-09-05). The names are one command away for the operator.
    _pz_n=$(printf '%s\n' "$_pz_out" | grep -cE '^(✅|🔶) ' 2>/dev/null || true)
    _pz_rest=$(printf '%s\n' "$_pz_out" | grep -cE '^🔶 ' 2>/dev/null || true)
    echo "⚠️  ①-f push-zone: ${_pz_n:-0} repo(s) enumerated · ${_pz_rest:-0} outside the owner accounts (REST channel) — names withheld here; run: bash scripts/push_zone_check.sh"
  else
    # Verified 2026-09-05: push_zone_check.sh does not exit non-zero merely because `gh` is
    # missing (its own `active="(unknown)"` fallback absorbs that) — the only documented non-zero
    # exit is UNCALIBRATED for a missing owner list, already excluded by the `-f "$_PZ_OWNERS"`
    # guard above. A non-zero exit reaching here is therefore an unanticipated failure; report it
    # as UNMEASURED rather than silently treating empty/partial output as "nothing to enumerate".
    echo "⚠️  ①-f push-zone: UNMEASURED — push_zone_check.sh exited non-zero, could not enumerate"
  fi
else
  echo "⏭️  ①-f push-zone UNCALIBRATED — script or owner-account list absent"
fi

# ── ①-g STALE REF (advisory) ─────────────────────────────────────────────────
# WHY THIS IS HERE AND NOT AT COMMIT TIME. `scripts/stale_ref_scan.py` (#770) exists because the
# three sibling instruments — halffix_propagation_scan · claim_propagation_scan · doc_claim_triad_scan
# — all presuppose that SOMEONE TOUCHED SOMETHING. An aging reference satisfies no such trigger:
# nobody edits a DOI on the day it stops being the latest version. #773 then shipped the tool with
# its own residual: «배선 안 함 — 이 계기는 지금 아무도 안 부른다». Measured 2026-09-21: its only
# call sites were its own lane suite and that suite's selfcheck wiring, BOTH `--offline-fixture`.
# So nothing had ever asked the question of the real corpus.
#
# 🟥 A commit-time trigger would rebuild the exact blind spot — it would fire only when someone
#    touches the file. A close-time sweep has no touch precondition, which is the whole point.
# 🟥 **advisory — it never blocks.** #773 states the corpus false-positive rate is UNMEASURED and
#    some stale citations are deliberate pins; blocking a reversible surface on an unmeasured
#    instrument trains `--no-verify` and disarms the Destructive-Op gate in the same hook
#    (CLAUDE.md §Surface-Class Degrade Invariant, reversible half).
# 🟥 **못 읽음 ≠ 깨끗함.** The scanner folds SUPERSEDED and UNRESOLVED into one rc (its own header
#    says so), so this block reads the VERDICT LINE's counters instead of the exit code — the #767
#    lesson about scanners reporting "could not read" as "clean" applies to the caller too.
# SCOPE: tracked files only, `tracks/**` excluded — those are past local records that must not be
# edited, and #770 measured most corpus hits landing there. Including them would be pure noise.
_SR_SCAN="$FH/scripts/stale_ref_scan.py"
if [ ! -f "$_SR_SCAN" ]; then
  echo "⏭️  ①-g stale-ref: stale_ref_scan.py 없음 — skipped, not passed (UNMEASURED)"
elif ! command -v python3 >/dev/null 2>&1; then
  echo "⏭️  ①-g stale-ref: python3 없음 — skipped, not passed (UNMEASURED)"
elif ! command -v git >/dev/null 2>&1 || ! ( cd "$FH" && git rev-parse --git-dir >/dev/null 2>&1 ); then
  # 🟥 대상 목록을 `git grep` 으로 만든다. git 이 없으면 목록이 **빈다** — 그리고 빈 목록은
  #    아래에서 「참조 없음」으로 읽힌다. 「못 세었다」와 「0 이다」를 같은 침묵으로 두지 않는다.
  echo "⚠️  ①-g stale-ref: git 없음/비-레포 — 대상 목록을 못 만들었다. UNMEASURED 지 「참조 없음」이 아니다"
else
  _sr_files=$( cd "$FH" && git grep -lI -e 'zenodo' -- '*.md' '*.cff' '*.html' '*.json' 2>/dev/null \
                 | grep -v '^tracks/' || true )
  if [ -z "$_sr_files" ]; then
    echo "⏭️  ①-g stale-ref: 스캔할 Zenodo 참조가 추적 파일에 없다 — 대상 없음"
  else
    # 🟥 전체 상한을 건다. per-request 8초 × 서로 다른 id 수가 상한이라, 매달리는 네트워크에서
    #    마감이 1분 가까이 멈출 수 있다 — 그것이 `--no-verify` 를 학습시키는 모양이다. 상한에
    #    걸리면 판정 줄이 안 나오고, 그 경로는 아래에서 UNMEASURED 로 떨어진다(레인 L4).
    #    실측(네트워크 차단, 22파일 · 서로 다른 id 7): 1초.
    # shellcheck disable=SC2086
    if command -v timeout >/dev/null 2>&1; then
      _sr_out=$( cd "$FH" && timeout 45 python3 scripts/stale_ref_scan.py --timeout 8 --body $_sr_files 2>&1 )
    else
      _sr_out=$( cd "$FH" && python3 scripts/stale_ref_scan.py --timeout 8 --body $_sr_files 2>&1 )
    fi
    _sr_v=$(printf '%s\n' "$_sr_out" | grep -E '^stale-ref verdict:' | tail -1)
    if [ -z "$_sr_v" ]; then
      echo "⚠️  ①-g stale-ref: UNMEASURED — 스캐너가 판정 줄을 안 냈다 (0 으로 읽지 마라)"
    else
      _sr_sup=$(printf '%s' "$_sr_v" | sed -n 's/.*SUPERSEDED=\([0-9]*\).*/\1/p')
      _sr_unr=$(printf '%s' "$_sr_v" | sed -n 's/.*UNRESOLVED=\([0-9]*\).*/\1/p')
      _sr_uns=$(printf '%s' "$_sr_v" | sed -n 's/.*UNSCANNABLE=\([0-9]*\).*/\1/p')
      if [ "${_sr_sup:-0}" -gt 0 ] 2>/dev/null; then
        echo "⚠️  ①-g stale-ref: ${_sr_sup} 개 id 가 폐기된 버전을 가리킨다 — advisory, 막지 않는다."
        echo "     🟥 의도한 pin 일 수 있다 — 눈으로 확인하고 고쳐라(발행 스냅샷이면 파일 첫머리에 '<!-- stale-ref: pinned -->', 옛 판을 일부러 가리키는 한 줄이면 그 줄에 '<!-- stale-ref: pinned-line=<id> -->'). 일부러 빨갛게 둔 것(예: replace 전 arXiv 판)은 그대로 둔다."
        printf '%s\n' "$_sr_out" | grep -E '^ +🟥 SUPERSEDED' | sed 's/^/     /'
      fi
      if [ "${_sr_unr:-0}" -gt 0 ] 2>/dev/null || [ "${_sr_uns:-0}" -gt 0 ] 2>/dev/null; then
        echo "⚠️  ①-g stale-ref: UNRESOLVED=${_sr_unr:-?} UNSCANNABLE=${_sr_uns:-?} — 못 읽은 것이 있다. UNMEASURED 지 깨끗함이 아니다"
      fi
      if [ "${_sr_sup:-0}" = "0" ] && [ "${_sr_unr:-0}" = "0" ] && [ "${_sr_uns:-0}" = "0" ]; then
        echo "✅ ①-g stale-ref: 살아있는 Zenodo 인용이 전부 최신을 가리킨다"
      fi
    fi
  fi
fi

echo "── close check: $([ "$FAIL" -eq 0 ] && echo CONSISTENT || echo VIOLATIONS) ──"
exit "$FAIL"
