#!/usr/bin/env bash
# finding_fleet.sh — run a parallel, multi-family review fleet over one file and emit TYPED findings.
#
# WHY. FH's review output has always been prose, so nothing downstream could count it, filter it, or
# hand it to a second opinion. Measured 2026-09-08 over eight GHSA cases x3: FH made 52 claims with 5
# wrong about the code (9.6%); a sibling harness made 73 -- 40% more -- with 2 wrong (2.7%). The gap
# was not reading quality. That harness emits findings as typed records, has a different family stamp
# each one, and deletes the false positives with a filter. This script is the first half of that shape
# for FH: fan out to several families in parallel, each returning JSONL. The second half, the reject
# stage, is scripts/finding_verify.py, and it refuses to let a family verify its own findings.
#
# WHAT IS MECHANIZED: that each finding carries the family and role that produced it, that the members
# run in parallel and independently, and that a member which fails is recorded as failed rather than
# quietly contributing nothing. WHAT IS NOT: what counts as a defect. No rule about findings lives here.
#
# FLEET TABLE. One member per line, `family|role|command`. The command receives the review prompt BOTH
# on stdin and as a file whose path replaces the token PROMPT_FILE in the command — some CLIs take the
# prompt as an argument and their -p flag is variadic, so piping it silently turns the next flag into
# the prompt (measured 2026-09-08: `agy -p --model X` sent "--model" as the prompt and reported it).
# Must print JSONL findings on stdout. Override with --fleet <file>; the default is two external
# families so that neither is the Claude governor calling this script.
#
# Usage:  bash scripts/finding_fleet.sh <target-file> --out <dir> [--fleet <table>] [--roles-only]
#         bash scripts/finding_fleet.sh --selftest
# Exit:   0 = at least one member returned findings · 1 = all members failed (nothing was reviewed)
#         2 = usage error
set -uo pipefail
export LC_ALL=C
HERE="$(cd "$(dirname "$0")" && pwd)"
# Binaries are resolved from PATH, then from the usual install roots. Never hard-code a home path:
# this file ships in the npm package and a literal home directory is both a leak and wrong on the
# consumer's machine. Override with FH_CODEX_BIN / FH_AGY_BIN.
CODEX="${FH_CODEX_BIN:-$(command -v codex 2>/dev/null || echo "$HOME/.npm-global/bin/codex")}"
# A function named agy (exported into this shell) would outrank PATH and fool `command -v`: drop it first.
unset -f agy codex 2>/dev/null || true
AGY="${FH_AGY_BIN:-$(command -v agy 2>/dev/null || echo "$HOME/.local/bin/agy")}"
# Which model each family runs: FH_CODEX_MODEL / FH_GEMINI_MODEL, else the everyday tier of each family as listed on
# 2026-12-28 (`codex` model picker · `agy models`). Vendors retire names: the former Gemini default was gone from
# `agy models` and every run of that arm failed. A refused name still fails (no other model is tried); set the
# variable to a listed one. Same two defaults in finding_verifier.sh (lane L130).
FH_CODEX_MODEL="${FH_CODEX_MODEL:-gpt-6.2-sol}" FH_GEMINI_MODEL="${FH_GEMINI_MODEL:-gemini-4-hydrogen-high}"
# Every agy launch goes through the isolation guard (refuses unless FH_AGY_ISOLATION=container|os-user, or
# no-tools-agent — a tools: [] agent whose every run is checked; see agy_launch_guard.sh).
# How: a shim named `agy` in a private temp dir is put FIRST on PATH, and the fleet token AGY_BIN
# becomes that shim's path. So a default row, a custom row that writes AGY_BIN (quoted or not, under
# `timeout`/`env`), and a custom row that calls `agy` by name all reach the guard; and no path chosen by
# the caller is pasted into the eval'd string (a directory name with `&` or PROMPT_FILE in it cannot
# break it). Named residual: a row that calls agy by ABSOLUTE path, or resets PATH, skips the shim.
AGY_GUARD="$HERE/agy_launch_guard.sh"
# A bare name (FH_AGY_BIN=agy) would resolve back to the shim once PATH is changed: pin it to a path now.
case "$AGY" in */*) ;; *) AGY="$(command -v -- "$AGY" 2>/dev/null || echo "/nonexistent/$AGY")" ;; esac
case "$AGY" in */fh_agy_shim.*/agy) AGY="${FH_AGY_REAL:-$AGY}" ;; esac   # nested run: keep the real binary
# codex gets the same shim treatment, through the lighter codex_launch_guard.sh (refuses company-root paths)
case "$CODEX" in */*) ;; *) CODEX="$(command -v -- "$CODEX" 2>/dev/null || echo "/nonexistent/$CODEX")" ;; esac
case "$CODEX" in */fh_agy_shim.*/codex) CODEX="${FH_CODEX_REAL:-$CODEX}" ;; esac
CODEX_GUARD="$HERE/codex_launch_guard.sh"
AGY_SHIM_DIR="$(mktemp -d /tmp/fh_agy_shim.XXXXXX 2>/dev/null)" && [ -d "$AGY_SHIM_DIR" ] || {
  echo "finding_fleet: cannot create the agy shim directory — refusing to run (agy would be unguarded)" >&2; exit 1; }
trap 'rm -rf "$AGY_SHIM_DIR"' EXIT
printf '#!/usr/bin/env bash\nexec bash "$FH_AGY_GUARD_PATH" "$FH_AGY_REAL" "$@"\n' > "$AGY_SHIM_DIR/agy"
chmod +x "$AGY_SHIM_DIR/agy"
printf '#!/usr/bin/env bash\nexec bash "$FH_CODEX_GUARD_PATH" "$FH_CODEX_REAL" "$@"\n' > "$AGY_SHIM_DIR/codex"
chmod +x "$AGY_SHIM_DIR/codex"
export FH_CODEX_GUARD_PATH="$CODEX_GUARD" FH_CODEX_REAL="$CODEX"
export FH_AGY_GUARD_PATH="$AGY_GUARD" FH_AGY_REAL="$AGY"
# The shim must actually run here (a noexec /tmp would make a bare `agy` fall through to the real one):
# run it once with the marker cleared — it must come back from the guard as a refusal, nothing else.
_shim_probe="$(FH_AGY_ISOLATION= "$AGY_SHIM_DIR/agy" --version 2>&1 </dev/null)"; _shim_rc=$?
case "$_shim_probe" in AGY-REFUSED*) _shim_said=1 ;; *) _shim_said=0 ;; esac   # no early-exit reader on a pipe
if [ "$_shim_rc" -ne 3 ] || [ "$_shim_said" -ne 1 ]; then
  echo "finding_fleet: the agy shim did not run (rc=$_shim_rc) — refusing to run (agy would be unguarded)" >&2; exit 1
fi
export PATH="$AGY_SHIM_DIR:$PATH"

# The model names go into the table as quoted words, not as variables: fleet.txt is reused by --reuse-r1, and a variable
# there would let round 2 run another model than round 1 did.
default_fleet() {
  printf 'codex|logic|CODEX_BIN exec --sandbox read-only --skip-git-repo-check -m %q -c model_reasoning_effort="high"\n' "$FH_CODEX_MODEL"
  # shellcheck disable=SC2016  # $(cat PROMPT_FILE) is expanded later, by the member's eval
  printf 'gemini|security|AGY_BIN --mode plan --sandbox --model %q --output-format text --print-timeout 20m -p "$(cat PROMPT_FILE)"\n' "$FH_GEMINI_MODEL"
}

PROMPT_HEAD='You are one reviewer in a parallel fleet. Review the file below for defects in your assigned area.

Output ONLY JSON Lines, one object per finding, nothing else — no prose, no code fences:
{"title":"<short claim>","file":"<name>","line":<int>,"severity":"S|A|B","category":"<one word>","detail":"<what goes wrong and when>","defeater":"<what would be OBSERVED if this claim were wrong>","confidence":<0.0-1.0>}

S = exploitable or fail-open. A = real but non-blocking. B = minor.
`defeater` is required and must name something observable — a value, an output, a code path that
would be reached — not "if I misread it". A claim whose own falsification condition cannot be stated
is a claim you are not yet entitled to make.
Report only defects you can point to a specific line for. If you find none, output nothing.

Your assigned area: '

PROMPT_HEAD_R2='You reviewed this file already. Another reviewer, from a DIFFERENT model family,
reviewed the same file independently. Both lists are below.

🟥 THIS IS NOT AN ACCEPT/REJECT PASS. You are not being asked to approve or delete the other reviewer findings.
You are being asked to produce YOUR OWN final list, having now seen theirs.

Do all of these that apply:
  - KEEP each of your findings that still holds. Do not drop one merely because the other reviewer
    did not report it — they had a different assigned area.
  - CORRECT any of yours that their list shows to be wrong, imprecise, or on the wrong line.
  - SHARPEN a finding whose `defeater` you can now state more concretely.
  - ADD findings you did not make the first time, including ones their list made you look again at.
    A finding of theirs that you can now independently confirm against the source IS yours to state —
    state it in your own words with your own defeater.
  - If you now believe one of YOUR earlier findings was wrong, drop it AND say so in a final line
    beginning `DROPPED:` naming the title and why. That line is prose and is expected.

Output ONLY JSON Lines in the same schema as before, one object per finding, then optionally the
DROPPED: lines. Your assigned area is unchanged: '
# F_r2ctrl(컨트롤) 머리 — 위와 같은 구조(KEEP/CORRECT/SHARPEN/ADD/DROPPED)에서 «다른 검토자» 언급만 뺐다.
PROMPT_HEAD_R2_BLIND='You reviewed this file already. Your own round-1 list is below.

🟥 THIS IS NOT AN ACCEPT/REJECT PASS. You are being asked to produce YOUR OWN final list on a second,
independent look at the same file.

Do all of these that apply:
  - KEEP each of your findings that still holds.
  - CORRECT any of yours that a second reading shows to be wrong, imprecise, or on the wrong line.
  - SHARPEN a finding whose `defeater` you can now state more concretely.
  - ADD findings you did not make the first time.
  - If you now believe one of YOUR earlier findings was wrong, drop it AND say so in a final line
    beginning `DROPPED:` naming the title and why. That line is prose and is expected.

Output ONLY JSON Lines in the same schema as before, one object per finding, then optionally the
DROPPED: lines. Your assigned area is unchanged: '

run_member_r2() { # $1=family $2=role $3=command $4=target $5=outdir
  local fam="$1" role="$2" cmd="$3" tgt="$4" out="$5"
  local q_codex q_agy q_pf
  q_codex="$(printf '%q' "$AGY_SHIM_DIR/codex")"; q_agy="$(printf '%q' "$AGY_SHIM_DIR/agy")"
  cmd="${cmd//CODEX_BIN/$q_codex}"; cmd="${cmd//AGY_BIN/$q_agy}"
  local raw="$out/raw2_${fam}_${role}.txt" pf="$out/prompt2_${fam}_${role}.txt"
  for _p in "$raw" "$pf" "$out/err2_${fam}_${role}.txt" "$out/part2_${fam}_${role}.jsonl" "$out/peer_${fam}_${role}.txt"; do
    [ -L "$_p" ] && { echo "finding_fleet: refusing to write through a symlink: $_p" >&2; return 1; }
  done
  # 자기 것과 «남의 것» 을 갈라서 보여준다 — 어느 쪽이 자기 것인지 모르면 수정할 수가 없다
  # 🟥 R4 #8: «mine» is the MEMBER (family+role), not the family — two roles of one family were each
  #    told the other's findings were their own. R4 #5: own rows carry `id` so a kept/revised finding
  #    keeps its identity through round 2 (a declared seed otherwise turns ABSENT while surviving).
  MINE_FAM="$fam" MINE_ROLE="$role" R2_BLIND="${ROUND2_BLIND:-0}" /usr/bin/python3 -I -X utf8 -c '
import sys, json, os
mine, kin, theirs = [], [], []
fam, role = os.environ["MINE_FAM"], os.environ["MINE_ROLE"]
blind = os.environ.get("R2_BLIND") == "1"
for l in open(sys.argv[1], encoding="utf-8"):
    l = l.strip()
    if not l: continue
    try: d = json.loads(l)
    except Exception: continue
    row = {k: d.get(k) for k in ("title","file","line","severity","category","detail","defeater")}
    if d.get("producer_family") == fam and d.get("producer_role") == role:
        mine.append(dict(id=d.get("id"), **row))
    elif d.get("producer_family") == fam:
        kin.append(row)
    else:
        theirs.append(row)
with open(sys.argv[2], "w", encoding="utf-8") as w:
    w.write("\n===== YOUR OWN ROUND-1 FINDINGS (keep the id field verbatim on any you KEEP or CORRECT) =====\n")
    for r in mine: w.write(json.dumps(r, ensure_ascii=False) + "\n")
    if not mine: w.write("(you reported none)\n")
    if kin:
        w.write("\n===== OTHER MEMBERS OF YOUR OWN FAMILY (not yours — do not keep/drop these) =====\n")
        for r in kin: w.write(json.dumps(r, ensure_ascii=False) + "\n")
    if blind:
        # F_r2ctrl 컨트롤: 상대 목록을 «감춘다». 절 자체를 안 쓴다 — «(withheld)» 라고 쓰면 모델이 그 부재를 추론 재료로 쓴다
        pass
    else:
        w.write("\n===== THE OTHER FAMILY ROUND-1 FINDINGS =====\n")
        for r in theirs: w.write(json.dumps(r, ensure_ascii=False) + "\n")
        if not theirs: w.write("(they reported none)\n")
' "$out/findings_r1.jsonl" "$out/peer_${fam}_${role}.txt" || return 1   # R3 #9: per-member — two roles of one family raced on a shared truncate/write
  local head_r2="$PROMPT_HEAD_R2"; [ "${ROUND2_BLIND:-0}" = 1 ] && head_r2="$PROMPT_HEAD_R2_BLIND"
  { printf '%s%s\n\n===== FILE: %s =====\n' "$head_r2" "$role" "$(basename "$tgt")"
    cat "$tgt"; cat "$out/peer_${fam}_${role}.txt"; } > "$pf"
  q_pf="$(printf '%q' "$pf")"
  cmd="${cmd//PROMPT_FILE/$q_pf}"
  eval "$cmd" < "$pf" > "$raw" 2>"$out/err2_${fam}_${role}.txt"
  local rc=$?
  FAM="$fam" ROLE="$role" RC="$rc" /usr/bin/python3 -I -X utf8 - "$raw" "$out/part2_${fam}_${role}.jsonl" "$out/findings_r1.jsonl" <<'PYR2'
import json, os, re, sys
own_r1 = {}   # own round-1 id -> its trusted member_id alias (or None)
try:
    for _l in open(sys.argv[3], encoding="utf-8"):
        try: _d = json.loads(_l)
        except Exception: continue
        if _d.get("producer_family") == os.environ["FAM"] and _d.get("producer_role") == os.environ["ROLE"] and _d.get("id") is not None:
            own_r1[str(_d["id"])] = _d.get("member_id")
except OSError:
    pass
own_r1_ids = set(own_r1)
own_r1_titles = {}   # R8 #1: id -> title, so a DROPPED line citing the title (not the id) still accounts for it
try:
    for _l in open(sys.argv[3], encoding="utf-8"):
        try: _d = json.loads(_l)
        except Exception: continue
        if _d.get("producer_family") == os.environ["FAM"] and _d.get("producer_role") == os.environ["ROLE"] and _d.get("id") is not None:
            own_r1_titles[str(_d["id"])] = str(_d.get("title") or "")
except OSError:
    pass
withdrawn_ids = set()
all_ids = set()      # R6 #2: every round-1 id of every member — the namespace new r2 ids must avoid
try:
    for _l in open(sys.argv[3], encoding="utf-8"):
        try: _d = json.loads(_l)
        except Exception: continue
        if isinstance(_d, dict) and _d.get("id") is not None:
            all_ids.add(str(_d["id"]))
except OSError:
    pass
minted = set()
kept_ids = set()
resp_titles = []
fam, role, rc = os.environ["FAM"], os.environ["ROLE"], os.environ["RC"]
src, dst = sys.argv[1], sys.argv[2]
n = 0
saw_bytes = False
bad_json = False
dropped = []
with open(dst, "w", encoding="utf-8") as w:
    for line in open(src, encoding="utf-8", errors="replace"):
        line = line.strip().lstrip("\ufeff")
        if line.startswith("DROPPED:"):
            _body = line[len("DROPPED:"):]
            # 🟥 A DROPPED line withdraws ONE finding: the one its body STARTS with (id or title, the longest that
            #    fits, followed by a non-[A-Za-z0-9_-] char or the end). Searching the whole line used to withdraw
            #    every finding merely named in it — «codex-logic-10» took «codex-logic-1», title «Q10» took «Q1»,
            #    «… Race condition remains valid» took «Race condition» — and the silently omitted finding then
            #    counted as accounted for, so no fallback ran (L125–L127, 2026-10-22, codex R1). An unrecognised
            #    withdrawal falls back to round 1 (the safe side). ASCII boundary so «codex-logic-1은» still counts.
            _head = _body.strip().lstrip("\"'`*#([ ").strip()
            _best = None
            for _id, _t in own_r1_titles.items():
                for _ref in (_id, _t):
                    if _ref and _head.startswith(_ref) and not re.match(r"[A-Za-z0-9_-]", _head[len(_ref):len(_ref) + 1]):
                        if _best is None or len(_ref) > len(_best[1]):
                            _best = (_id, _ref)
            if _best:
                withdrawn_ids.add(_best[0])
            # 🟥 saw_bytes 를 여기서 «올리지 않는다». DROPPED 는 2차 계약이 요구한 출력이므로
            #    「계약 밖 응답」의 증거가 될 수 없다 (cross-family #5, codex 2026-09-10).
            # 🟥 "DROPPED: none" 은 삭제가 아니다. 세면 «숨은 수확 손실» 계측이 그 자리에서 거짓이 된다.
            body = line[len("DROPPED:"):].strip().strip("().").lower()
            if body not in ("", "none", "nothing", "n/a", "na", "없음"):
                dropped.append(line)
            continue
        if line:
            saw_bytes = True
        if not line.startswith("{"):
            # R7 #1: a line that PARSES as JSON but is not an object (`[…]`, `null`, `true`, `42`) is a malformed
            #        survivor — skipping it as chatter let an array of findings vanish and a `null` certify «all withdrawn».
            if line[:1] in "[ntf0123456789-\"":   # R8 #2: a double-encoded finding (JSON string) is a malformed survivor too
                try:
                    _v = json.loads(line)
                    if not isinstance(_v, dict):
                        bad_json = True
                except json.JSONDecodeError:
                    pass
            continue
        try:
            d = json.loads(line)
        except json.JSONDecodeError:
            bad_json = True   # R5 #2: a survivor that failed to parse is evidence, not silence
            continue
        if not isinstance(d, dict) or not d.get("title"):
            bad_json = True   # R6 #1: a schema-invalid finding object is a malformed survivor, not silence
            continue
        n += 1
        resp_titles.append(str(d.get("title") or ""))
        # R4 #5: a KEPT/CORRECTED finding keeps its round-1 id (identity survives the rewrite);
        #        anything else gets a fresh routing id. Only THIS member's own r1 ids are honoured.
        # R5 #1: the alias (member_id) comes from the TRUSTED round-1 row, never from the response —
        #        a rejected foreign routing id must not survive as a seed-matchable alias.
        d.pop("member_id", None)
        if str(d.get("id")) in own_r1_ids:
            d["id"] = str(d["id"])
            if d["id"] in kept_ids:
                bad_json = True   # R7 #2: the same round-1 id KEPT twice — two rows, one identity → invalid response
                continue
            kept_ids.add(d["id"])
            if own_r1[d["id"]] is not None:
                d["member_id"] = own_r1[d["id"]]
        else:
            # R6 #2: allocate against the COMPLETE existing id set — role «logic-r2» owns r1 id
            #        `codex-logic-r2-1`, which is exactly what role «logic» would mint here.
            k = n
            cand = f"{fam}-{role}-r2-{k}"
            while cand in all_ids or cand in minted:
                k += 1
                cand = f"{fam}-{role}-r2-{k}"
            d["id"] = cand
            minted.add(cand)
        d["producer_family"] = fam
        d["producer_role"] = role
        d["round"] = 2
        w.write(json.dumps(d, ensure_ascii=False) + "\n")
# 🟥 R8 #1: 응답이 «성공» 이려면 자기 1차 발견 전부가 설명돼야 한다 — KEEP(id) 되거나 DROPPED 가 id/제목을 부르거나.
#    «A 만 KEEP» 이 B 를 조용히 지웠고, «DROPPED: B» 한 줄이 A 없이 «전원 철회» 를 냈다. 설명 안 된 1차가 남으면
#    불완전 응답 → 폴백(ZERO_NONJSON 과 같은 처분). 새 발견(ADD)은 설명 대상이 아니다.
def _accounted(i):
    if i in kept_ids or i in withdrawn_ids:
        return True
    t = own_r1_titles.get(i, "")
    # 느슨한 설명: 응답 발견의 제목이 1차 제목을 잇거나(«G1» → «G1 revised») 그 반대 — id 를 안 실은 CORRECT 형태
    return bool(t) and any((rt.startswith(t) or t.startswith(rt)) and len(rt) >= 2 for rt in resp_titles)
unaccounted = sorted(i for i in own_r1_ids if not _accounted(i))
if rc == "0" and not bad_json and unaccounted and (n > 0 or dropped):
    bad_json = True
    print(f"FLEET round2 note member={fam}/{role} unaccounted_r1={','.join(unaccounted)} — incomplete response, falling back")
# 🟥 «전부 스스로 내렸다» 는 정당한 2차 결과이고 «차단» 이 아니다 — 별 값을 준다.
# R6 #1: a response with ANY malformed survivor is not a trustworthy replacement of the member's round-1 list —
#         `n > 0` used to win over bad_json, so «valid A + broken B» silently deleted B. bad_json outranks OK.
status = ("FAILED" if rc != "0"
          else "ZERO_NONJSON" if bad_json      # R5 #2 / R6 #1: malformed survivor → fallback, never OK nor «all withdrawn»
          else "OK" if n > 0
          else "ZERO_SELFDROPPED" if dropped
          else "ZERO_NONJSON" if saw_bytes else "ZERO_EMPTY")
print(f"MEMBER2 family={fam} role={role} rc={rc} findings={n} self_dropped={len(dropped)} status={status}")
for l in dropped:
    print("   " + l[:200])
PYR2
}

run_member() { # $1=family $2=role $3=command $4=target $5=outdir
  local fam="$1" role="$2" cmd="$3" tgt="$4" out="$5"
  # 🟥 치환값은 eval 되는 문자열 «안»으로 들어간다. 결박하지 않으면 «출력 디렉터리 이름»만으로도
  #    명령이 실행된다 — cross-family security review 2026-09-09 가 무해한 printf 로 실증했다.
  #    여기는 bash `eval` 이므로 `printf %q` 가 옳은 도구다(shell=True 로 /bin/sh 에 넘기는
  #    finding_pipeline.sh 와는 사정이 다르다 — 거기서는 %q 가 dash 에서 깨져서 argv 로 갔다).
  local q_codex q_agy q_pf
  q_codex="$(printf '%q' "$AGY_SHIM_DIR/codex")"; q_agy="$(printf '%q' "$AGY_SHIM_DIR/agy")"
  cmd="${cmd//CODEX_BIN/$q_codex}"; cmd="${cmd//AGY_BIN/$q_agy}"
  local raw="$out/raw_${fam}_${role}.txt" pf="$out/prompt_${fam}_${role}.txt"
  # 🟥 심링크를 통해 쓰면 남의 파일을 덮는다. 그리고 타깃이 심링크면 그 «내용»이 외부로 나간다.
  for _p in "$raw" "$pf" "$out/err_${fam}_${role}.txt" "$out/part_${fam}_${role}.jsonl"; do
    [ -L "$_p" ] && { echo "finding_fleet: refusing to write through a symlink: $_p" >&2; return 1; }
  done
  { printf '%s%s\n\n===== FILE: %s =====\n' "$PROMPT_HEAD" "$role" "$(basename "$tgt")"; cat "$tgt"; } > "$pf"
  q_pf="$(printf '%q' "$pf")"
  cmd="${cmd//PROMPT_FILE/$q_pf}"
  eval "$cmd" < "$pf" > "$raw" 2>"$out/err_${fam}_${role}.txt"
  local rc=$?
  FAM="$fam" ROLE="$role" RC="$rc" /usr/bin/python3 -I -X utf8 - "$raw" "$out/part_${fam}_${role}.jsonl" <<'PY'
import json, os, sys
fam, role, rc = os.environ["FAM"], os.environ["ROLE"], os.environ["RC"]
src, dst = sys.argv[1], sys.argv[2]
n = 0
saw_bytes = False
with open(dst, "w", encoding="utf-8") as w:
    for line in open(src, encoding="utf-8", errors="replace"):
        line = line.strip().lstrip("﻿")
        if line:
            saw_bytes = True              # 계열이 «무언가» 를 말했다는 사실은 findings 와 별개다
        if not line.startswith("{"):
            continue                      # tolerate banners and fences around the JSONL
        try:
            d = json.loads(line)
        except json.JSONDecodeError:
            continue
        if not d.get("title"):
            continue
        n += 1
        # 🟥 The member's own id is PRESERVED before renumbering. The fleet assigns a routing id
        # (`family-role-n`) because member ids collide across members — but overwriting the original
        # made the seeded control unusable end to end: a caller cannot declare `--seeded <id>` for an
        # id that does not exist until after the run. Keeping the member id lets the control be
        # declared in the caller's own vocabulary. (Found while writing the end-to-end lane; no
        # review round named it — the lane did.)
        # R6 #4: an incoming `member_id` is never trusted — the alias is derived ONLY from the response's own
        #        `id`. Without this, a response carrying member_id="seed-never-emitted" (and no id) kept that
        #        alias, and R5's «trusted round-1 alias» then carried it into round 2.
        d.pop("member_id", None)
        if d.get("id") is not None:
            d["member_id"] = str(d["id"])
        d["id"] = f"{fam}-{role}-{n}"
        d["producer_family"] = fam
        d["producer_role"] = role
        w.write(json.dumps(d, ensure_ascii=False) + "\n")
# 🟥 «n==0» 은 «발견 0» 이 아니다. 이유를 단정하지 않고 «채널이 보여주는 것» 만 타입으로 적는다.
#    실측 2026-09-10 (F_typed case_g02.py r1~r3): gemini 가 안전필터 «차단» 문구를 냈는데 CLI 는
#    rc=0 이었고, 파서는 JSON 이 없어 findings=0 으로 기록했다. 그 계열이 producer 목록에서 사라져
#    드라이버가 «다른 계열 없음» 으로 읽고 codex 발견 2건을 통째로 미검증 처리했다(coverage 0/2).
if rc != "0":
    status = "FAILED"            # CLI 자체가 실패 (한도 소진 등)
elif n > 0:
    status = "OK"
elif saw_bytes:
    status = "ZERO_NONJSON"      # 응답은 «있는데» 계약(JSONL) 이 하나도 없다 — 검증 없는 0
else:
    status = "ZERO_EMPTY"        # 출력이 통째로 비었다
print(f"MEMBER family={fam} role={role} rc={rc} findings={n} status={status}")
PY
}

selftest() {
  local d fails; d="$(mktemp -d 2>/dev/null)" || d=""
  [ -n "$d" ] && [ -w "$d" ] || { echo "SELFTEST: ENV-BLOCKED (mktemp -d failed) — unmeasured, not a pass"; return 3; }
  printf 'def f(x):\n    return x\n' > "$d/t.py"
  local fails=0
  # Stub members are real scripts: they must consume stdin (a member that ignores it dies of SIGPIPE
  # on a large file, which is a property of the harness, not of the member) and then print.
  cat > "$d/m_ok.sh" <<'EOS'
#!/bin/sh
cat >/dev/null
echo '{"title":"t","file":"t.py","line":1,"severity":"B","confidence":0.5}'
EOS
  cat > "$d/m_prose.sh" <<'EOS'
#!/bin/sh
cat >/dev/null
echo "I reviewed it and it looks fine to me."
EOS
  cat > "$d/m_fail.sh" <<'EOS'
#!/bin/sh
cat >/dev/null
exit 1
EOS
  chmod +x "$d/m_ok.sh" "$d/m_prose.sh" "$d/m_fail.sh"
  printf 'stub|logic|sh %s\n' "$d/m_ok.sh" > "$d/fleet"
  bash "$0" "$d/t.py" --out "$d/o1" --fleet "$d/fleet" >/dev/null 2>&1
  if [ -s "$d/o1/findings.jsonl" ] && /usr/bin/grep -q '"producer_family": "stub"' "$d/o1/findings.jsonl"; then
    echo "  ✅ known-positive: a member's JSONL survives and is tagged with its family"
  else echo "  ❌ known-positive parse/tag"; fails=1; fi
  printf 'proser|logic|sh %s\n' "$d/m_prose.sh" > "$d/fleet2"
  bash "$0" "$d/t.py" --out "$d/o2" --fleet "$d/fleet2" >/dev/null 2>&1
  if [ ! -s "$d/o2/findings.jsonl" ]; then echo "  ✅ known-negative: prose contributes no findings"
  else echo "  ❌ known-negative: prose leaked into findings"; fails=1; fi
  printf 'faily|logic|sh %s\n' "$d/m_fail.sh" > "$d/fleet3"
  bash "$0" "$d/t.py" --out "$d/o3" --fleet "$d/fleet3" >/dev/null 2>&1
  if /usr/bin/grep -q 'rc=1' "$d/o3/members.txt" 2>/dev/null; then echo "  ✅ failing member recorded with its exit code"
  else echo "  ❌ failing member not recorded"; fails=1; fi
  if [ ! -s "$d/o3/findings.jsonl" ] && ! bash "$0" "$d/t.py" --out "$d/o4" --fleet "$d/fleet3" >/dev/null 2>&1; then
    echo "  ✅ all-members-failed exits non-zero (empty list must not read as clean)"
  else echo "  ❌ all-members-failed did not exit non-zero"; fails=1; fi
  /bin/rm -rf "$d"
  [ "$fails" -eq 0 ] && { echo "SELFTEST: PASS"; return 0; } || { echo "SELFTEST: FAIL"; return 1; }
}

[ $# -ge 1 ] || { echo "usage: $0 <target-file> --out <dir> [--fleet <table>] [--round2|--round2-blind] [--r1-only] [--reuse-r1 <dir>] | --selftest" >&2; exit 2; }
[ "$1" = "--selftest" ] && { selftest; exit $?; }
TARGET="$1"; shift
OUT=""; FLEET=""; ROUND2=0; ROUND2_BLIND=0; R1_ONLY=0; REUSE_R1=""
while [ $# -gt 0 ]; do
  case "$1" in
    --out) OUT="${2:-}"; shift 2 ;;
    --fleet) FLEET="${2:-}"; shift 2 ;;
    --round2) ROUND2=1; shift ;;
    --round2-blind) ROUND2=1; ROUND2_BLIND=1; shift ;;   # F_r2ctrl: 2차 패스는 돌리되 상대 계열 목록을 «감춘다» — «탈상관 효과» 와 «두 번 본 효과» 를 가른다
    # ── 짝지음(paired) 설계 (F_pair, 2026-09-12) ────────────────────────────────
    # 🟥 왜 있나: F_gen 과 F_r2ctrl 을 «독립 두 팔» 로 돌렸더니 round-1 기저가 146 vs 136 (7.4 %)
    #   으로 이미 달랐다. 블라인드는 round-2 에만 걸렸는데 round-1 부터 다른 실행이라,
    #   r1→r2 증가율 비교가 «한 변수 비교» 가 아니었다 (RESULT §15 최대 잔여). 그래서:
    #   round-1 을 **한 번** 돌려 두고(--r1-only), 그 **같은** r1 에서 round-2 를 두 번 가른다
    #   (--reuse-r1 <r1dir> --round2  /  --reuse-r1 <r1dir> --round2-blind).
    #   부수 효과로 더 싸다 — r1 을 두 번 안 돌린다.
    --r1-only)   R1_ONLY=1; shift ;;
    --reuse-r1)  REUSE_R1="${2:-}"; shift 2 ;;
    *) echo "unknown flag: $1" >&2; exit 2 ;;
  esac
done
[ -f "$TARGET" ] || { echo "no such file: $TARGET" >&2; exit 2; }
# 🟥 이 파일의 «내용»은 외부 모델로 전송된다. 심링크면 체크아웃 밖 자격증명을 가리킬 수 있고,
#    그러면 리뷰 대상 대신 그 비밀이 프롬프트가 된다 (residency 위반, cross-family 2026-09-09).
[ -L "$TARGET" ] && { echo "finding_fleet: target is a symlink — refusing (content is SENT to an external model)" >&2; exit 2; }
[ -r "$TARGET" ] || { echo "finding_fleet: target is not readable: $TARGET" >&2; exit 2; }
# 프롬프트 파일은 소스 전문을 담는다 — umask 022 면 0644 로 남아 다른 계정이 읽는다.
umask 077
[ -n "$OUT" ] || { echo "--out is required" >&2; exit 2; }

# ── 짝지음 플래그 상호 배타 검사 (fail-closed: 모순 조합은 조용히 한쪽을 고르지 않고 거부) ──
[ "$R1_ONLY" -eq 1 ] && [ -n "$REUSE_R1" ] && { echo "finding_fleet: --r1-only and --reuse-r1 are mutually exclusive" >&2; exit 2; }
[ "$R1_ONLY" -eq 1 ] && [ "$ROUND2" -eq 1 ] && { echo "finding_fleet: --r1-only cannot be combined with --round2/--round2-blind" >&2; exit 2; }
[ -n "$REUSE_R1" ] && [ "$ROUND2" -eq 0 ] && { echo "finding_fleet: --reuse-r1 requires --round2 or --round2-blind (otherwise it would do nothing)" >&2; exit 2; }

mkdir -p "$OUT"

# 멤버 기록은 «매번 새로 만든 비공개 폴더» 에 멤버마다 따로 쓰고, `wait` 뒤에 명단 순서로 members.txt 에 모은다.
# 🟥 $OUT 안의 뻔한 이름(mlog_N.txt)에 두면 안 된다: --out 은 재사용되므로 미리 놓인 링크를 따라 남의 파일을
#    덮어쓰고, 치우는 glob 이 남의 파일을 지운다(cross-family, codex 2026-12-28).
[ -L "$OUT/members.txt" ] && { echo "finding_fleet: refusing to write through a symlink: $OUT/members.txt" >&2; exit 2; }
MLOG_DIR="$(mktemp -d 2>/dev/null)" && [ -d "$MLOG_DIR" ] || { echo "finding_fleet: cannot create a private folder for member logs — refusing (unmeasured, not empty)" >&2; exit 2; }
trap 'rm -rf "$AGY_SHIM_DIR" "$MLOG_DIR"' EXIT
gather_members() { # $1=prefix $2=count
  local k=1 f
  while [ "$k" -le "$2" ]; do
    f="$MLOG_DIR/$1$k"
    [ -f "$f" ] && cat < "$f" >> "$OUT/members.txt" || {
      echo "finding_fleet: the record of member $k could not be collected — refusing to report a shorter roster" >&2; exit 2; }
    # 개행 없이 끊긴 기록에도 줄 끝을 붙인다 — 안 그러면 다음 멤버의 기록이 그 줄에 붙는다.
    if [ -s "$f" ] && [ -n "$(tail -c 1 < "$f")" ]; then echo >> "$OUT/members.txt"; fi
    k=$((k+1))
  done
}

if [ -n "$REUSE_R1" ]; then
  # 공유 round-1 을 이 OUT 으로 씨앗 놓는다. round-1 멤버는 **돌리지 않는다**.
  [ -d "$REUSE_R1" ] || { echo "finding_fleet: --reuse-r1 dir not found: $REUSE_R1" >&2; exit 2; }
  _src="$(cd "$REUSE_R1" && pwd -P)"; _dst="$(cd "$OUT" && pwd -P)"
  [ "$_src" = "$_dst" ] && { echo "finding_fleet: --reuse-r1 dir is the same as --out — refusing (would overwrite its own source)" >&2; exit 2; }
  [ -s "$REUSE_R1/findings.jsonl" ] || { echo "finding_fleet: --reuse-r1 source has no non-empty findings.jsonl — an empty round-1 must not be reused as if measured" >&2; exit 2; }
  [ -f "$REUSE_R1/fleet.txt" ] || { echo "finding_fleet: --reuse-r1 source has no fleet.txt — the roster must be identical across paired branches" >&2; exit 2; }
  # 로스터가 갈리면 두 분기가 «같은 r1» 을 쓰는 의미가 사라진다 — 명시된 --fleet 와 불일치면 거부
  if [ -n "$FLEET" ] && ! /usr/bin/cmp -s "$FLEET" "$REUSE_R1/fleet.txt"; then
    echo "finding_fleet: --fleet differs from the reused r1 roster ($REUSE_R1/fleet.txt) — refusing (paired branches must share one roster)" >&2; exit 2
  fi
  set -- "$REUSE_R1"/part_*.jsonl
  [ -e "$1" ] || { echo "finding_fleet: --reuse-r1 source has no part_*.jsonl (per-member round-1 output) — the per-member fallback would silently see nothing" >&2; exit 2; }
  cp "$REUSE_R1/fleet.txt" "$OUT/fleet.txt"
  cp "$REUSE_R1"/part_*.jsonl "$OUT/" 2>/dev/null || :
  cp "$REUSE_R1/findings.jsonl" "$OUT/findings.jsonl"
  # 🟥 이 OUT 에 남아 있을 수 있는 **옛 round-2 산출**은 지운다 — 재사용한 r1 위에 남의 2차가
  #    섞이면 그 자리는 측정이 아니라 잔재다 (stale-artifact 부류).
  /bin/rm -f "$OUT"/part2_*.jsonl "$OUT"/raw2_*.txt "$OUT"/err2_*.txt "$OUT"/peer_*.txt "$OUT/findings_r2merged.jsonl"
  : > "$OUT/members.txt"
  /bin/rm -f "$OUT/INTENTIONAL_EMPTY"
  echo "FLEET r1 reused from=$REUSE_R1 (round-1 members NOT run here)" >> "$OUT/members.txt"
else
  if [ -n "$FLEET" ]; then cp "$FLEET" "$OUT/fleet.txt"; else default_fleet > "$OUT/fleet.txt"; fi

  : > "$OUT/members.txt"
  /bin/rm -f "$OUT/INTENTIONAL_EMPTY"   # R3 #8: a stale marker from an earlier run must not certify this one
  # 🟥 멤버는 «병렬로» 돈다. 한 파일에 `>>` 로 같이 붙이면 레코드가 한 줄로 뭉친다 — 기록을 내보내는 것은
  #    파이썬 `print` 이고, PYTHONUNBUFFERED=1 아래서는 본문과 개행이 **따로** 쓰이기 때문이다(이 컨테이너의
  #    환경 기본값이다). 그러면 `...status=OKMEMBER family=...` 가 되고, 명부 파서는 레코드를 **줄 끝**에
  #    앵커하므로 앞 계열이 통째로 사라진다 → `pick_verifier` 가 빈손이 되어 교차검증이 조용히 단일계열로
  #    내려앉는다(실측 2026-12-28 클린룸: 두 계열 정상 런 6회 중 3회 roster 가 한 계열, coverage=1/2, rc=3).
  #    그래서 멤버마다 **자기 파일**에 쓴다(gather_members).
  _mi=0
  while IFS='|' read -r fam role cmd; do
    [ -n "${fam:-}" ] || continue
    case "$fam" in \#*) continue ;; esac
    _mi=$((_mi+1))
    run_member "$fam" "$role" "$cmd" "$TARGET" "$OUT" > "$MLOG_DIR/r1_$_mi" 2>&1 &
  done < "$OUT/fleet.txt"
  wait
  gather_members r1_ "$_mi"

  cat "$OUT"/part_*.jsonl > "$OUT/findings.jsonl" 2>/dev/null || : > "$OUT/findings.jsonl"
fi
R1_TOTAL=$(/usr/bin/wc -l < "$OUT/findings.jsonl" | /usr/bin/tr -d ' ')

# --r1-only: 공유 round-1 을 남기고 여기서 끝낸다. round-2 는 --reuse-r1 로 두 번 갈라 돈다.
if [ "$R1_ONLY" -eq 1 ]; then
  /bin/cat "$OUT/members.txt"   # a refused or failed member must be seen here too, not only as r1=0
  echo "FLEET r1-only r1=$R1_TOTAL out=$OUT — reuse with: --reuse-r1 $OUT --round2 | --round2-blind"
  exit 0
fi

# ── 생성시점 탈상관 (2차 패스) ─────────────────────────────────────────────────
# 🟥 여기가 이 플래그의 논지다. 선별 시점에 계열을 교차시키면(«이 발견이 맞나» 를 남에게 묻는 것)
#   오류율은 내려가지만 **수확을 지불한다** — 실측: 8건 → 6건. 옥토는 같은 오류율 수준을
#   수확을 지불하지 않고 낸다. 차이는 계열을 «언제» 만나게 하느냐다: 걸러낼 때가 아니라 «쓸 때».
#   그래서 2차 패스는 수락/거부를 묻지 않는다 — 상대의 목록을 보고 **자기 목록을 다시 쓰게** 한다.
#   자기 발견을 스스로 내리면 `DROPPED:` 로 사유를 적게 하고, 그 수를 센다(숨은 수확 손실 계측).
if [ "$ROUND2" -eq 1 ]; then
  if [ "$R1_TOTAL" -eq 0 ]; then
    echo "FLEET round2 skipped — round 1 produced no findings (nothing to decorrelate against)"
  else
    for _p in "$OUT/findings_r1.jsonl" "$OUT/findings_r2merged.jsonl" "$OUT/INTENTIONAL_EMPTY"; do
      [ -L "$_p" ] && { echo "finding_fleet: refusing to write through a symlink: $_p" >&2; exit 2; }
    done
    cp "$OUT/findings.jsonl" "$OUT/findings_r1.jsonl"
    # 라운드 2 도 같은 이유로 멤버별 파일에 쓴다(위 주석) — MEMBER2 레코드와 그 뒤의 `DROPPED:` 줄들이
    # 여러 번의 print 로 나가므로 섞일 자리가 더 많다.
    _mj=0
    while IFS='|' read -r fam role cmd; do
      [ -n "${fam:-}" ] || continue
      case "$fam" in \#*) continue ;; esac
      _mj=$((_mj+1))
      run_member_r2 "$fam" "$role" "$cmd" "$TARGET" "$OUT" > "$MLOG_DIR/r2_$_mj" 2>&1 &
    done < "$OUT/fleet.txt"
    wait
    gather_members r2_ "$_mj"
    # 🟥 교체는 **멤버별** 이다. 초판은 all-or-nothing 이었고 결함 둘을 동시에 만들었다
    #    (cross-family, codex 2026-09-10):
    #    ① `[ -s "$(ls part2_*.jsonl | head -1)" ]` 은 **glob 첫 파일만** 봤다. codex 것이 비고
    #       gemini 것이 차 있으면 «2차가 아무것도 못 냈다» 고 «거짓 보고» 하며 1차를 유지했다.
    #    ② 반대로 첫 파일이 차 있으면 **실패한 멤버의 1차 발견까지 통째로 사라졌다** — 그 멤버가
    #       2차에서 일부만 내고 죽어도 교체가 일어났고, `failed_members` 는 `^MEMBER ` 만 세어
    #       MEMBER2 실패를 못 봐서 `failed_members=0 rc=0` 으로 나갔다. 조용한 수확 삭제다.
    #    ⇒ 2차가 «성공한» 멤버만 2차 목록으로 갈아끼우고, 실패한 멤버는 자기 1차를 그대로 쓴다.
    R2_FALLBACK=0; R2_OK=0
    : > "$OUT/findings_r2merged.jsonl"
    while IFS='|' read -r _fam _role _cmd; do
      [ -n "${_fam:-}" ] || continue
      case "$_fam" in \#*) continue ;; esac
      # 🟥 R2 #3: family/role 을 정규식에 보간하면 `logic.review` 가 `logicXreview` 의 OK 를 집는다.
      #    awk 로 «필드 리터럴» 비교 — 값이 데이터로만 다뤄진다.
      # 🟥 R3 #4: awk had already split `role=logic review` into fields, so $3=="role="r never matched a
      #    role with a space → «ABSENT» → its valid round-2 discarded. Compare the fixed PREFIX
      #    `MEMBER2 family=F role=R rc=` as one literal span (index()==1); still no regex interpolation.
      # 🟥 R4 #4: a PREFIX still aliased `role=logic` onto `role=logic rc=99 …` (executed). The fixed tail
      #    ` rc=N findings=N self_dropped=N status=S$` is stripped first and the WHOLE head is compared;
      #    ENVIRON instead of -v so a backslash in a role is not escape-interpreted.
      _st=$(_FAM="$_fam" _ROLE="$_role" /usr/bin/awk 'BEGIN{p="MEMBER2 family=" ENVIRON["_FAM"] " role=" ENVIRON["_ROLE"]}
        match($0, / rc=[^ ]+ findings=[^ ]+ self_dropped=[^ ]+ status=[^ ]+$/) && substr($0,1,RSTART-1)==p {v=$NF; sub(/^status=/,"",v)} END{print v}' "$OUT/members.txt")
      _p2="$OUT/part2_${_fam}_${_role}.jsonl"; _p1="$OUT/part_${_fam}_${_role}.jsonl"
      # 🟥 R2 #4: 차단(ZERO_NONJSON)·빈 응답(ZERO_EMPTY)·미실행(부재) 은 «2차가 없다» 이지 «2차가 비었다» 가 아니다
      #    → 자기 1차로 폴백. ZERO_SELFDROPPED 만이 «의도된 빈 2차» 다(#5).
      case "${_st:-FAILED}" in
        FAILED|ZERO_NONJSON|ZERO_EMPTY) _fallback=1 ;;
        *) _fallback=0 ;;
      esac
      if [ "$_fallback" -eq 1 ]; then
        [ -f "$_p1" ] && cat "$_p1" >> "$OUT/findings_r2merged.jsonl"
        R2_FALLBACK=$((R2_FALLBACK + 1))
        echo "FLEET round2 member=$_fam/$_role ${_st:-ABSENT} — keeping ITS round-1 findings (per-member fallback)"
      else
        [ -f "$_p2" ] && cat "$_p2" >> "$OUT/findings_r2merged.jsonl"
        R2_OK=$((R2_OK + 1))
      fi
    done < "$OUT/fleet.txt"
    if [ -s "$OUT/findings_r2merged.jsonl" ]; then
      /bin/mv "$OUT/findings_r2merged.jsonl" "$OUT/findings.jsonl"
    elif [ "$R2_OK" -gt 0 ]; then
      # 🟥 R2 #5: 모든 멤버가 «성공적으로» 빈 2차(전량 자기 철회)를 냈다 — 그것은 결과이지 실패가 아니다.
      #    1차로 되돌리면 정당한 철회가 무효화된다. 빈 결과를 그대로 낸다.
      # 🟥 R3 #5: `&& R2_FALLBACK==0` 은 틀렸다 — 폴백 멤버는 이미 «자기 1차» 를 merged 에 얹었으므로
      #    merged 가 비었다는 것은 그 1차도 비었다는 뜻이다(codex 철회 + gemini 1차 0·2차 ZERO_EMPTY).
      #    그 경우 1차 전체로 되돌리면 codex 의 정당한 철회가 되살아난다. 멤버별 병합이 «구성됐으면»
      #    빈 것도 권위다. 1차로 돌아가는 것은 R2_OK==0 (아무 멤버도 2차를 못 냈을 때) 뿐이다.
      : > "$OUT/findings.jsonl"
      : > "$OUT/INTENTIONAL_EMPTY"   # R3 #8: typed marker the driver reads — «reviewed, withdrawn» ≠ «unreviewed»
      echo "FLEET round2 all members withdrew (ZERO_SELFDROPPED) — result is intentionally empty"
    else
      # 🟥 합쳐서도 비면 1차를 «대체» 하지 않는다 — 그러면 탈상관이 아니라 삭제다.
      echo "FLEET round2 produced nothing — keeping round-1 findings (a failed 2nd pass must not delete the 1st)"
    fi
    echo "FLEET round2 members_ok=$R2_OK fallback=$R2_FALLBACK blind=$ROUND2_BLIND"
    R2_TOTAL=$(/usr/bin/wc -l < "$OUT/findings.jsonl" | /usr/bin/tr -d ' ')
    echo "FLEET round2 r1=$R1_TOTAL r2=$R2_TOTAL delta=$((R2_TOTAL - R1_TOTAL))"
  fi
fi
TOTAL=$(/usr/bin/wc -l < "$OUT/findings.jsonl" | /usr/bin/tr -d ' ')
MEMBERS=$(/usr/bin/wc -l < "$OUT/fleet.txt" | /usr/bin/tr -d ' ')
OK=$(/usr/bin/grep -c 'rc=0' "$OUT/members.txt" 2>/dev/null); OK=${OK:-0}   # 🟥 never `|| echo 0` here: grep prints 0 AND the fallback echoes 0, giving "0\n0"
echo "FLEET members=$MEMBERS ok=$OK findings=$TOTAL out=$OUT"
cat "$OUT/members.txt"
[ "$OK" -gt 0 ] || { echo "🟥 every member failed — nothing was reviewed, and an empty finding list here means UNREVIEWED, not clean"; exit 1; }
exit 0
