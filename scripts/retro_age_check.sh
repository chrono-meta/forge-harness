#!/usr/bin/env bash
# retro_age_check.sh — RECORD-ONLY alarm: «close_retro is granted, but the last retrospective signal
# is N ≥ 2 days old». Prints one line or nothing. Never blocks; exit 0 always (it runs inside hooks,
# where a non-zero exit throws stdout away).
#
# WHY (2026-11-30, measured): close_retro was granted on 2026-08-19 and 16 retro signals were written
# through 11-14 — then none for 16 days. Nothing dropped them. The retro was bound to a full session
# close (harvest-loop Step 0-d), and the operator's main line had become one long-lived governor
# session that compacts and saves but never closes. The binding drifted and no instrument noticed.
#
# WHAT IT CATCHES: the binding not firing — no qualifying retro signal for ≥ 2 days while granted.
# WHAT IT CANNOT CATCH (named, not hidden):
#   - a retro whose fields are filled with filler. It checks the record's shape (retro: line, a
#     «## Session Retrospective» section, non-empty 정정 and 반복 fields), never whether reflecting
#     happened. Writing filler silences it — that is a decoration risk this line cannot close.
#   - retros written somewhere it does not read (another store, another machine).
#   - whether a short session (< 2 days) that did close skipped its retro.
# A qualifying signal: file name fh_signal_YYYY-MM-DD_*.md, frontmatter `retro: close|period`, a
# «## Session Retrospective» section whose 정정 and 반복 lines carry a value. The date is the one in
# the FILE NAME (the record), not mtime (sync and checkouts rewrite mtime).
#
# Usage: retro_age_check.sh [--meta DIR] [--now EPOCH]
#   --meta  directory holding user_adaptation_profile.md and fh_signal_*.md (default tracks/_meta)
#   --now   epoch seconds for «today» (lanes pin it; default: the clock)
#   --status  print «days=<N|none> file=<name|->» whenever close_retro is granted (for
#             session_close_check ②-retro); still silent when not granted / no profile
# Silent when: UAP absent, close_retro not «granted» (declined is never re-nagged), python3 missing.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
META="$REPO_ROOT/tracks/_meta"; NOW=""; STATUS=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --meta) META="${2:-$META}"; [ "$#" -ge 2 ] && shift 2 || shift ;;
    --now)  NOW="${2:-}"; [ "$#" -ge 2 ] && shift 2 || shift ;;
    --status) STATUS=1; shift ;;
    *) shift ;;
  esac
done
UAP="$META/user_adaptation_profile.md"
if ! command -v python3 >/dev/null 2>&1; then
  # No python3: silent only if nothing could be granted. A profile that mentions close_retro means
  # the answer was knowable and unmeasured — say so (codex R1: a missing tool must not read as fresh).
  if [ -e "$UAP" ] && { [ ! -r "$UAP" ] || grep -q 'close_retro' "$UAP" 2>/dev/null; }; then
    echo "ⓘ [retro] python3 가 없어 회고 나이를 못 쟀다 — UNMEASURED, 신선하다는 뜻이 아니다"
  fi
  exit 0
fi
# The program is a heredoc fed straight to python3, NOT inside $( ): bash 3.2 (macOS /bin/bash)
# mis-parses quotes inside a heredoc nested in command substitution (measured: a «'"\''» in the
# Python broke the whole script with «unexpected EOF»).
_tmp=""; trap '[ -z "$_tmp" ] || rm -f "$_tmp" "$_tmp.err"' EXIT   # set first: hooks stop this script at 10 s
_tmp=$(mktemp "${TMPDIR:-/tmp}/retro_age.XXXXXX") || { echo "ⓘ [retro] 임시 파일을 못 만들었다 — 회고 나이 UNMEASURED"; exit 0; }
# stdout and stderr go to separate files: a Python warning on stderr must not become part of the
# answer (measured: a DeprecationWarning broke the --status parse in all four S lanes).
python3 -I -X utf8 - "$META" "${NOW:-}" "$STATUS" > "$_tmp" 2> "$_tmp.err" <<'PY'

import sys, os, re, glob, time, calendar, datetime
meta, now, status = sys.argv[1], sys.argv[2], sys.argv[3] == '1'
now = int(now) if now.isdigit() else int(time.time())
# Day counts are LOCAL calendar days (codex R2): the signal's file-name date is a local date, so
# «today» must be too — with UTC, a 00:30 KST close read yesterday's signal as «today».
today = datetime.date.fromtimestamp(now)

def frontmatter(path):
    if not os.path.exists(path):
        return None, []
    try:
        lines = open(path, encoding='utf-8', errors='replace').read().splitlines()
    except OSError:
        return 'UNREADABLE', []
    if not lines or lines[0].strip() != '---':
        return {}, lines
    fm = {}
    for i, l in enumerate(lines[1:], 1):
        if l.strip() == '---':
            return fm, lines[i + 1:]
        m = re.match(r'^([A-Za-z_]+):\s*(.*?)\s*$', l)
        if m:
            v = re.sub(r'\s+#.*$', '', m.group(2)).strip()          # trailing YAML comment
            if len(v) >= 2 and v[0] == v[-1] and v[0] in '"\'':      # quoted scalar
                v = v[1:-1]
            fm.setdefault(m.group(1), v)
    return {}, lines   # unterminated frontmatter: treat as none

uap, _ = frontmatter(os.path.join(meta, 'user_adaptation_profile.md'))
if uap == 'UNREADABLE':
    print('ⓘ [retro] user_adaptation_profile.md 를 못 읽었다 — 회고 나이 UNMEASURED (없는 것과 다르다)')
    sys.exit(0)
if not uap or uap.get('close_retro') != 'granted':
    sys.exit(0)

FIELD = lambda key: re.compile(r'^-\s*(\*\*)?' + key + r'(\*\*)?\s*:?\s*(\*\*)?\s*(.*)$')
F_FIX, F_REP = FIELD('정정'), FIELD('반복')
best = None; empty = 0; future = 0; baddate = 0
for p in glob.glob(os.path.join(meta, 'fh_signal_*.md')):
    m = re.match(r'fh_signal_(\d{4})-(\d{2})-(\d{2})', os.path.basename(p))
    if not m:
        continue
    fm, body = frontmatter(p)
    if not fm or fm.get('retro') not in ('close', 'period'):
        continue
    sec, inside = [], False
    for l in body:
        if l.startswith('## '):
            inside = l.strip() == '## Session Retrospective'
            continue
        if inside:
            sec.append(l)
    if not sec:
        continue
    def filled(rx):
        for l in sec:
            mm = rx.match(l.strip())
            if mm and mm.group(4).strip(' *—-'):
                return True
        return False
    if not (filled(F_FIX) and filled(F_REP)):
        empty += 1
        continue
    try:
        day = datetime.date(int(m.group(1)), int(m.group(2)), int(m.group(3)))   # 11-31 must not roll to 12-01
    except ValueError:
        baddate += 1
        continue
    if day > today:
        future += 1
        continue
    if best is None or day > best[0]:
        best = (day, os.path.basename(p))

extra = ''
if empty:
    extra += ' · 필드가 빈 회고 신호 %d개는 안 셌다' % empty
if baddate:
    extra += ' · 없는 날짜의 회고 신호 %d개는 안 셌다' % baddate
if future:
    extra += ' · 미래 날짜 회고 신호 %d개는 안 셌다' % future
tail = ' — 마감 없이 이어지는 세션이면 harvest-loop Step 0-d 의 기간 회고(period)를 써라 (record only)'
if status:
    print('days=%s file=%s%s' % ('none' if best is None else (today - best[0]).days, '-' if best is None else best[1], extra))
    sys.exit(0)
if best is None:
    print('ⓘ [retro] close_retro 가 granted 인데 셀 수 있는 회고 신호가 없다%s%s' % (extra, tail))
    sys.exit(0)
days = (today - best[0]).days
if days >= 2:
    print('ⓘ [retro] close_retro 가 granted 인데 마지막 회고 신호가 %d일 전이다 (%s)%s%s' % (days, best[1], extra, tail))
PY
_rc=$?
_out=$(cat "$_tmp" 2>/dev/null); _err=$(tail -n1 "$_tmp.err" 2>/dev/null)
# A crash must not read as «retro is fresh»: silence is this alarm's «all good», so an error says so.
if [ "$_rc" -ne 0 ]; then
  echo "ⓘ [retro] 회고 나이 검사가 실패했다(rc=$_rc) — UNMEASURED, 신선하다는 뜻이 아니다: $(printf '%s' "$_err" | cut -c1-120)"
elif [ -n "$_out" ]; then
  printf '%s\n' "$_out"
fi
exit 0
