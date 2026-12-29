#!/usr/bin/env bash
# test_selfdev_loop_lanes.sh — EXECUTES scripts/selfdev_loop.sh's merge pass, hermetically.
# A fixture «live» repo (with a local bare origin), a fake `gh` on PATH that answers by --json field,
# SELFDEV_DRY_RUN=1 (no build, no merge — the pass prints WOULD MERGE / HOLD into the report).
# Why this file exists: the loop's merge pass is the one place an unattended change can reach main;
# until 2026-11-04 it had only been dry-run by hand with no open PR, i.e. never exercised at all
# (CI new-code-anchor: «MENTION_ONLY»). Each lane is one condition the policy says must HOLD,
# with LP1 as the positive control that the same fixture CAN reach WOULD MERGE. LP12/LP13: SELFDEV_NO_MERGE=1
# stops a passing PR at ELIGIBLE and still holds a failing one. LP20/LP21 (2026-11-10 watchdog kill): a killed
# build's unpushed commits are named STRANDED; the builder prompt names the watchdog's own limit.
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for f in selfdev_loop.sh selfdev_queue.py selfdev_merge_tier.sh; do
  [ -f "$HERE/$f" ] || { echo "HARNESS-ERROR: $HERE/$f missing"; exit 2; }
done
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
pass=0; fail=0
# the stub builders finish at once; a 20 s watchdog poll per build run cost the file > 300 s in CI
export SELFDEV_POLL=1
ok()  { pass=$((pass+1)); echo "  ✅ $1"; }
bad() { fail=$((fail+1)); echo "  ❌ $1"; }
DATE="$(date +%Y-%m-%d)"
REQ='레인 하나 더 달자'
OID_A=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa

# setup <id> — builds $W/<id>/{origin.git,live,clone,bin,knobs}
setup() {
  local D="$W/$1"; mkdir -p "$D/knobs" "$D/bin" "$D/clone/tracks/_meta"
  git init -q --bare "$D/origin.git"
  git clone -q "$D/origin.git" "$D/live" 2>/dev/null
  ( cd "$D/live" && git config user.email t@t && git config user.name t \
    && mkdir -p scripts tracks/_meta && echo x > README.md && git add README.md \
    && git commit -qm init && git push -q origin HEAD:main 2>/dev/null )
  cp "$HERE/selfdev_loop.sh" "$HERE/selfdev_queue.py" "$HERE/selfdev_merge_tier.sh" "$D/live/scripts/"
  printf 'print("# correction moments — stub")\n' > "$D/live/scripts/correction_moments.py"
  printf '%s\n%s\n| 1 | 11-01 | %s | 🟡PARTIAL | x | 레인 미작성 | 이월 |\n' \
    '| # | 시각 | 발화(요지) | 상태 | 증거 | 사유 / 남은 것 | 제안(이번 세션 vs 이월) |' '|---|---|---|---|---|---|---|' "$REQ" \
    > "$D/live/tracks/_meta/session_checklist_${DATE}_x.md"
  printf 'crossfamily: panel(codex) — residency=CLEAN(files=1) · evidence=SHARED(diff) · R1 0\n' \
    > "$D/clone/tracks/_meta/.axes_23_passed_auto_selfdev-x_${DATE}.marker"
  # default knobs = everything the policy wants
  printf 'seed: human\nrequest: «%s»\nwhat changed: a lane\n' "$REQ" > "$D/knobs/body"
  printf 'pass\npass\n' > "$D/knobs/checks"
  printf 'ADDED\tdocs/x.md\t3\t0\n' > "$D/knobs/files"
  echo "$OID_A" > "$D/knobs/oid1"; echo "$OID_A" > "$D/knobs/oid2"
  cat > "$D/bin/gh" <<GH
#!/usr/bin/env bash
K="$D/knobs"
[ -f "\$K/fail_list" ] && [ "\$1 \$2" = "pr list" ] && exit 1
json=""; prev=""
for a in "\$@"; do [ "\$prev" = "--json" ] && json="\$a"; prev="\$a"; done
case "\$1 \$2|\$json" in
  "pr list|number,headRefName") echo 5 ;;
  "pr checks|bucket") cat "\$K/checks" ;;
  "pr view|headRefOid")
     n=\$(cat "\$K/n" 2>/dev/null || echo 0); n=\$((n+1)); echo \$n > "\$K/n"; cat "\$K/oid1" ;;
  "pr view|headRefOid,body") cat "\$K/oid2"; cat "\$K/body" ;;
  "pr view|body,headRefName") cat "\$K/body" ;;
  "pr view|headRefName") echo auto/selfdev-x ;;
  "pr view|files") cat "\$K/files" ;;
  "pr view|title,headRefOid,changedFiles,files") cat "\$K/title" 2>/dev/null || echo "selfdev: x"; cat "\$K/oid2"; cat "\$K/nfiles" 2>/dev/null || grep -c . "\$K/files"; cat "\$K/files" ;;
  "pr view|mergeCommit") echo cccccccccccccccccccccccccccccccccccccccc ;;
  "pr view|state,mergeCommit") cat "\$K/state" 2>/dev/null || echo "OPEN " ;;
  *) echo "fake gh: unhandled \$*" >&2; exit 3 ;;
esac
GH
  chmod +x "$D/bin/gh"
}
run() { # <id> [VAR=value ...] → $RC, $REP (report text)
  local D="$W/$1"; shift
  OUT=$(cd "$D/live" && env PATH="$D/bin:$PATH" SELFDEV_DRY_RUN=1 FH_SELFDEV_DIR="$D/clone" "$@" \
        bash scripts/selfdev_loop.sh 2>&1); RC=$?
  REP="$(cat "$D/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
}
expect() { # <lane label> <needle in report>
  if [ "$RC" -eq 0 ] && printf '%s\n' "$REP" | grep -qF -- "$2"; then ok "$1"
  else bad "$1 (rc=$RC, want «$2»)"; printf '%s\n' "$REP" "$OUT" | tail -6 | sed 's/^/       /'; fi
}

setup p1; run p1; expect "LP1 control: every condition met → WOULD MERGE" "#5 WOULD MERGE"
setup p2; printf 'seed: human\nrequest: «레인»\n' > "$W/p2/knobs/body"; run p2
expect "LP2 request is a fragment of the operator row → HOLD" "request-not-in-queue"
setup p3; printf 'seed: candidate (digest)\n' > "$W/p3/knobs/body"; run p3
#   operator 2026-11-11 «후보 확인만 없앰»: the seed alone no longer holds a candidate — this lane goes red
#   if the old blanket «seed-candidate» refusal comes back (revert probe target)
expect "LP3 candidate with an AUTO-tier change → WOULD MERGE, head + seed named" "#5 WOULD MERGE (dry-run, head $OID_A, seed candidate)"
setup p4; printf 'pass\nskipping\n' > "$W/p4/knobs/checks"; run p4
expect "LP4 a skipped check is not a pass → HOLD" "ci-fail-or-skipped"
setup p5; ( cd "$W/p5/live" && git commit -q --allow-empty -m 'Revert "selfdev: x"' && git push -q origin HEAD:main 2>/dev/null ); run p5
expect "LP5 operator revert of a selfdev merge → DEMOTED, HOLD" "demoted"
setup p6; printf 'MODIFIED\ttemplates/.git-hooks/pre-commit\t2\t0\n' > "$W/p6/knobs/files"; run p6
expect "LP6 forbidden path → HOLD via tier" "tier:HOLD"
setup p7; : > "$W/p7/knobs/fail_list"; run p7
if [ "$RC" -eq 2 ] && printf '%s\n' "$REP" | grep -qF 'HARNESS-ERROR'; then ok "LP7 open-PR listing fails → rc 2 HARNESS-ERROR, not «no PRs»"
else bad "LP7 (rc=$RC)"; printf '%s\n' "$REP" | tail -3 | sed 's/^/       /'; fi
setup p8; echo bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb > "$W/p8/knobs/oid2"; run p8
expect "LP8 head moved between the checks and the final snapshot → HOLD" "head moved during checks"
setup p9; rm -f "$W/p9/clone/tracks/_meta/".axes_23_passed_*; run p9
expect "LP9 no 4-axis marker for the branch → HOLD" "no-marker"
setup p10; printf 'crossfamily: DEGRADED_SINGLE_FAMILY — codex down\n' > "$W/p10/clone/tracks/_meta/.axes_23_passed_auto_selfdev-x_${DATE}.marker"; run p10
expect "LP10 cross-family degraded → HOLD" "crossfamily-not-panel"
setup p11; printf 'seed: human\nrequest: «%s»\n' "$REQ" > "$W/p11/knobs/body"; printf 'seed: human\nrequest: «다른 요청»\n' > "$W/p11/b2"
#   body edited after the first read: the final snapshot carries a different request
cp "$W/p11/b2" "$W/p11/knobs/body2"; sed -i.bak 's#"pr view|headRefOid,body") cat "$K/oid2"; cat "$K/body" ;;#"pr view|headRefOid,body") cat "$K/oid2"; cat "$K/body2" ;;#' "$W/p11/bin/gh"
grep -q 'body2' "$W/p11/bin/gh" || { echo "HARNESS-ERROR: LP11 fixture edit did not apply"; exit 2; }
run p11; expect "LP11 request changed at the final snapshot → HOLD" "request changed or unauthorized"

setup p12; run p12 SELFDEV_NO_MERGE=1
if [ "$RC" -eq 0 ] && printf '%s\n' "$REP" | grep -qF '#5 ELIGIBLE (no-merge mode' && ! printf '%s\n' "$REP" | grep -qE 'WOULD MERGE|MERGED'; then
  ok "LP12 no-merge mode: the same fixture as LP1 stops at ELIGIBLE, never WOULD MERGE"
else bad "LP12 (rc=$RC)"; printf '%s\n' "$REP" | tail -4 | sed 's/^/       /'; fi
setup p13; printf 'seed: candidate\n' > "$W/p13/knobs/body"; printf 'MODIFIED\tCLAUDE.md\t2\t0\n' > "$W/p13/knobs/files"; run p13 SELFDEV_NO_MERGE=1
expect "LP13 no-merge mode does not skip the checks: a HOLD-tier candidate is HOLD, not ELIGIBLE" "tier:HOLD"

# real-run lanes (DRY=0): the merge helper is a stub that records its call. The clone is a git dir with an
# untracked marker, i.e. dirty → the loop skips the build (no claude call) and still runs the merge pass.
realrun() { # <id> [VAR=value ...]
  local D="$W/$1"; shift
  git -C "$D/clone" init -q
  printf '#!/usr/bin/env bash\necho called >> "%s/merge_called"; echo "stub merge"\n' "$D" > "$D/live/scripts/pr_merge_verified.sh"
  OUT=$(cd "$D/live" && env PATH="$D/bin:$PATH" SELFDEV_DRY_RUN=0 FH_SELFDEV_DIR="$D/clone" "$@" \
        bash scripts/selfdev_loop.sh 2>&1); RC=$?
  REP="$(cat "$D/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
}
setup p14; realrun p14 SELFDEV_NO_MERGE=1
if [ "$RC" -eq 0 ] && printf '%s\n' "$REP" | grep -qF '#5 ELIGIBLE (no-merge mode' && [ ! -e "$W/p14/merge_called" ]; then
  ok "LP14 real run, no-merge: ELIGIBLE and the merge helper is never called"
else bad "LP14 (rc=$RC, called=$([ -e "$W/p14/merge_called" ] && echo yes || echo no))"; printf '%s\n' "$REP" "$OUT" | tail -5 | sed 's/^/       /'; fi
setup p15; realrun p15
if [ -e "$W/p15/merge_called" ]; then ok "LP15 control: the same real run without the switch DOES call the merge helper (LP14 can see a call)"
else bad "LP15 (merge helper not called — LP14 would be blind)"; printf '%s\n' "$REP" | tail -4 | sed 's/^/       /'; fi
setup p16; realrun p16 SELFDEV_NO_MERGE=yes
if printf '%s\n' "$REP" | grep -qF '#5 ELIGIBLE (no-merge mode' && [ ! -e "$W/p16/merge_called" ]; then ok "LP16 any value other than 0 means no-merge (yes)"
else bad "LP16"; fi

# LP17: a clean clone lets the build start; a builder that is not logged in must be NAMED in the report
setup p17; D17="$W/p17"; rm -rf "$D17/clone"; git clone -q "$D17/origin.git" "$D17/clone" 2>/dev/null
printf '#!/usr/bin/env bash\necho "Not logged in · Please run /login"; exit 1\n' > "$D17/bin/claude-stub"; chmod +x "$D17/bin/claude-stub"
for authed in 0 1; do
  [ "$authed" = 1 ] && printf '#!/usr/bin/env bash\necho "built nothing"; exit 0\n' > "$D17/bin/claude-stub"
  rm -f "$D17/live/tracks/_meta/selfdev/report_$DATE.md"
  rm -rf "$D17/clone"; git clone -q "$D17/origin.git" "$D17/clone" 2>/dev/null   # fresh clone: the fixture has no .gitignore, so the first run's queue copy would leave it dirty
  OUT=$(cd "$D17/live" && env PATH="$D17/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 FH_SELFDEV_DIR="$D17/clone" FD_CLAUDE_BIN="$D17/bin/claude-stub" \
        bash scripts/selfdev_loop.sh 2>&1); RC=$?
  REP="$(cat "$D17/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
  if [ "$authed" = 0 ]; then
    if printf '%s\n' "$REP" | grep -q 'build finished' && printf '%s\n' "$REP" | grep -q 'builder not logged in'; then a17=1; else a17=0; printf '%s\n' "$REP" "$OUT" | tail -5 | sed 's/^/       /'; fi
  else
    if printf '%s\n' "$REP" | grep -q 'build finished' && ! printf '%s\n' "$REP" | grep -q 'builder not logged in'; then b17=1; else b17=0; fi
  fi
done
rm -f "$D17/live/tracks/_meta/logs/selfdev_loop_$DATE.log"
if [ "${a17:-0}" = 1 ] && [ "${b17:-0}" = 1 ]; then ok "LP17 «Not logged in» builder is named HARNESS-ERROR; a builder that ran is not (control)"
else bad "LP17 (not-logged-in named=${a17:-?} · control clean=${b17:-?})"; fi

# LP18: a build that opens no PR must say WHY in the report (the builder's own words); a build that
# opens one reports its number and no «no PR» block (control). The fake gh lists from a knob file the
# builder stub may rewrite — the before/after listings are what the loop compares.
setup p18; D18="$W/p18"
#   the post-build count asks for number,headRefName,createdAt (all states); the fake answers from a knob
#   the builder stub may rewrite (it ignores -q, so the knob holds the already-filtered numbers)
sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") echo 5 ;;\
  "pr list|number,headRefName,createdAt") cat "$K/list" 2>/dev/null ;;#' "$D18/bin/gh"
grep -q 'createdAt") cat' "$D18/bin/gh" || { echo "HARNESS-ERROR: LP18 fixture edit did not apply"; exit 2; }
for opens in 0 1; do
  : > "$D18/knobs/list"
  if [ "$opens" = 0 ]; then
    printf '#!/usr/bin/env bash\necho "[02:30:01] timestamped builder line"\necho "No PR this run. AQ-9 is already shipped in #1025."\nexit 0\n' > "$D18/bin/claude-stub"
  else
    printf '#!/usr/bin/env bash\necho 77 > "%s/knobs/list"\necho "opened one"\nexit 0\n' "$D18" > "$D18/bin/claude-stub"
  fi
  chmod +x "$D18/bin/claude-stub"
  rm -f "$D18/live/tracks/_meta/selfdev/report_$DATE.md" "$D18/live/tracks/_meta/logs/selfdev_loop_$DATE.log"
  rm -rf "$D18/clone"; git clone -q "$D18/origin.git" "$D18/clone" 2>/dev/null
  OUT=$(cd "$D18/live" && env PATH="$D18/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 FH_SELFDEV_DIR="$D18/clone" FD_CLAUDE_BIN="$D18/bin/claude-stub" \
        bash scripts/selfdev_loop.sh 2>&1); RC=$?
  REP="$(cat "$D18/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
  if [ "$opens" = 0 ]; then
    if printf '%s\n' "$REP" | grep -qF -- '- PRs opened this run: 0' && printf '%s\n' "$REP" | grep -qF '  > No PR this run. AQ-9 is already shipped in #1025.' \
       && printf '%s\n' "$REP" | grep -qF '  > [02:30:01] timestamped builder line'; then a18=1
    else a18=0; printf '%s\n' "$REP" "$OUT" | tail -6 | sed 's/^/       /'; fi
  else
    if printf '%s\n' "$REP" | grep -qF -- '- PRs opened this run: 1 (#77 )' && ! printf '%s\n' "$REP" | grep -qF 'no PR —'; then b18=1
    else b18=0; printf '%s\n' "$REP" "$OUT" | tail -6 | sed 's/^/       /'; fi
  fi
done
if [ "${a18:-0}" = 1 ] && [ "${b18:-0}" = 1 ]; then ok "LP18 a quiet build carries the builder's reason into the report; a build that opened #77 is counted, no «no PR» block (control)"
else bad "LP18 (reason carried=${a18:-?} · control=${b18:-?})"; fi

# LP19: subscription only — a key in the caller's env never reaches the builder unless the switch keeps
# it; the report says which happened and never prints the value. Control arms: switch on → the builder
# sees the key and the report says «bills the API»; no key at all → no NOTE line.
setup p19; D19="$W/p19"
sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") echo 5 ;;\
  "pr list|number,headRefName,createdAt") : ;;#' "$D19/bin/gh"
grep -q 'createdAt") :' "$D19/bin/gh" || { echo "HARNESS-ERROR: LP19 fixture edit did not apply"; exit 2; }
printf '#!/usr/bin/env bash\nif [ -n "${ANTHROPIC_API_KEY:-}" ]; then echo "builder saw key: yes"; else echo "builder saw key: no"; fi\nif [ -n "${ANTHROPIC_AUTH_TOKEN:-}" ]; then echo "builder saw token: yes"; else echo "builder saw token: no"; fi\necho "env dump: ${ANTHROPIC_API_KEY:-} / ${ANTHROPIC_AUTH_TOKEN:-}"\nexit 0\n' > "$D19/bin/claude-stub"; chmod +x "$D19/bin/claude-stub"
FAKE=lane-fake-value-19
for arm in strip keep none token overlap; do
  rm -f "$D19/live/tracks/_meta/selfdev/report_$DATE.md" "$D19/live/tracks/_meta/logs/selfdev_loop_$DATE.log"
  rm -rf "$D19/clone"; git clone -q "$D19/origin.git" "$D19/clone" 2>/dev/null
  case "$arm" in
    strip) KEYENV="ANTHROPIC_API_KEY=$FAKE SELFDEV_ALLOW_API_KEY=" ;;   # codex R1: never inherit the switch from the caller
    token) KEYENV="ANTHROPIC_AUTH_TOKEN=$FAKE SELFDEV_ALLOW_API_KEY=" ;;
    overlap) KEYENV="ANTHROPIC_API_KEY=$FAKE ANTHROPIC_AUTH_TOKEN=$FAKE-tail-secret SELFDEV_ALLOW_API_KEY=1" ;;   # codex R2: longest first
    keep)  KEYENV="ANTHROPIC_API_KEY=$FAKE SELFDEV_ALLOW_API_KEY=1" ;;
    none)  KEYENV="SELFDEV_ALLOW_API_KEY=" ;;
  esac
  OUT=$(cd "$D19/live" && env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN PATH="$D19/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 FH_SELFDEV_DIR="$D19/clone" FD_CLAUDE_BIN="$D19/bin/claude-stub" \
        $KEYENV bash scripts/selfdev_loop.sh 2>&1); RC=$?
  REP="$(cat "$D19/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
  ALL="$(printf '%s\n' "$REP"; cat "$D19/live/tracks/_meta/logs/selfdev_loop_$DATE.log" 2>/dev/null)"
  leak=0; printf '%s\n' "$ALL" "$OUT" | grep -qE "$FAKE|tail-secret" && leak=1
  case "$arm" in
    strip) printf '%s\n' "$ALL" | grep -qF 'builder saw key: no' && printf '%s\n' "$REP" | grep -qF 'unset for the builder (subscription only' && [ "$leak" = 0 ] && s19=1 || { s19=0; printf '%s\n' "$REP" | tail -6 | sed 's/^/       /'; } ;;
    keep)  printf '%s\n' "$ALL" | grep -qF 'builder saw key: yes' && printf '%s\n' "$ALL" | grep -qF 'env dump: *** / ' && printf '%s\n' "$REP" | grep -qF 'this build bills the API' && [ "$leak" = 0 ] && k19=1 || { k19=0; printf '%s\n' "$REP" | tail -6 | sed 's/^/       /'; } ;;
    none)  printf '%s\n' "$ALL" | grep -qF 'builder saw key: no' && ! printf '%s\n' "$REP" | grep -qF 'ANTHROPIC_API_KEY' && n19=1 || { n19=0; printf '%s\n' "$REP" | tail -6 | sed 's/^/       /'; } ;;
    overlap) printf '%s\n' "$ALL" | grep -qF 'env dump: *** / ***' && [ "$leak" = 0 ] && o19=1 || { o19=0; printf '%s\n' "$ALL" | grep 'env dump' | sed 's/^/       /'; } ;;
    token) printf '%s\n' "$ALL" | grep -qF 'builder saw token: no' && printf '%s\n' "$REP" | grep -qF -- '- NOTE: ANTHROPIC_AUTH_TOKEN was set' && [ "$leak" = 0 ] && t19=1 || { t19=0; printf '%s\n' "$REP" | tail -6 | sed 's/^/       /'; } ;;
  esac
done
if [ "${s19:-0}" = 1 ] && [ "${k19:-0}" = 1 ] && [ "${n19:-0}" = 1 ] && [ "${t19:-0}" = 1 ] && [ "${o19:-0}" = 1 ]; then ok "LP19 a caller's ANTHROPIC_API_KEY / ANTHROPIC_AUTH_TOKEN is unset for the builder and named (value never printed); SELFDEV_ALLOW_API_KEY=1 keeps it, says «bills the API» and the builder's own echo of it is redacted (control); no key → no line (control)"
else bad "LP19 (strip=${s19:-?} · keep=${k19:-?} · none=${n19:-?} · token=${t19:-?} · overlap=${o19:-?})"; fi

# LP20: 2026-11-10 — the watchdog killed a build that had committed on auto/selfdev-<date>-1 but not
# pushed; the report said only «0 PRs». A killed build with unpushed commits must name the branch and
# the commit; the control arm pushes the same branch first and must carry no STRANDED line.
setup p20; D20="$W/p20"
sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") echo 5 ;;\
  "pr list|number,headRefName,createdAt") : ;;#' "$D20/bin/gh"
grep -q 'createdAt") :' "$D20/bin/gh" || { echo "HARNESS-ERROR: LP20 fixture edit did not apply"; exit 2; }
#   arms (codex R1): olddate = a stranded branch from an earlier night is still named (a late commit, or
#   one the operator has not acted on, must not age out) · otherref = the commit is on origin under
#   another branch name → not stranded (count against every origin ref, not one)
for arm in strand pushed olddate otherref; do
  BR="auto/selfdev-$DATE-1"; [ "$arm" = olddate ] && BR="auto/selfdev-2026-01-01-1"
  push=""
  [ "$arm" = pushed ] && push="git push -q origin HEAD 2>/dev/null"
  [ "$arm" = otherref ] && push="git push -q origin HEAD:refs/heads/elsewhere 2>/dev/null"
  cat > "$D20/bin/claude-stub" <<STUB
#!/usr/bin/env bash
git switch -q -c $BR && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m 'docs: lane-20 stranded work'
$push
echo "Waiting for the selfcheck completion notice."
exec sleep 120
STUB
  chmod +x "$D20/bin/claude-stub"
  rm -f "$D20/live/tracks/_meta/selfdev/report_$DATE.md" "$D20/live/tracks/_meta/logs/selfdev_loop_$DATE.log"
  rm -rf "$D20/clone"; git clone -q "$D20/origin.git" "$D20/clone" 2>/dev/null
  for b in $(git -C "$D20/origin.git" for-each-ref --format='%(refname:short)' refs/heads); do [ "$b" = main ] || git -C "$D20/origin.git" branch -q -D "$b"; done
  OUT=$(cd "$D20/live" && env PATH="$D20/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 SELFDEV_BUILD_TIMEOUT=2 FH_SELFDEV_DIR="$D20/clone" FD_CLAUDE_BIN="$D20/bin/claude-stub" \
        bash scripts/selfdev_loop.sh 2>&1); RC=$?
  REP="$(cat "$D20/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
  case "$arm" in
    strand|olddate)
      if printf '%s\n' "$REP" | grep -qF 'build killed by watchdog (2s)' \
         && printf '%s\n' "$REP" | grep -qF -- "- STRANDED: $BR in $D20/clone has 1 unpushed commit(s)" \
         && printf '%s\n' "$REP" | grep -qF 'docs: lane-20 stranded work'; then r=1
      else r=0; printf '%s\n' "$REP" "$OUT" | tail -8 | sed 's/^/       /'; fi ;;
    *)
      if printf '%s\n' "$REP" | grep -qF 'build killed by watchdog (2s)' && ! printf '%s\n' "$REP" | grep -qF 'STRANDED'; then r=1
      else r=0; printf '%s\n' "$REP" | tail -6 | sed 's/^/       /'; fi ;;
  esac
  eval "r20_$arm=$r"
done
#   arm dirty (codex R2): a dirty clone skips the build — the stranded branch from an earlier night must
#   still be named on that night, not only on nights that build
rm -f "$D20/live/tracks/_meta/selfdev/report_$DATE.md"
rm -rf "$D20/clone"; git clone -q "$D20/origin.git" "$D20/clone" 2>/dev/null
( cd "$D20/clone" && git switch -q -c auto/selfdev-2026-01-02-1 && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m 'docs: lane-20 dirty-night work' && git switch -q main && echo x > untracked.txt )
OUT=$(cd "$D20/live" && env PATH="$D20/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 FH_SELFDEV_DIR="$D20/clone" FD_CLAUDE_BIN="$D20/bin/claude-stub" \
      bash scripts/selfdev_loop.sh 2>&1); RC=$?
REP="$(cat "$D20/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
if printf '%s\n' "$REP" | grep -qF 'HOLD build: clone dirty' && ! printf '%s\n' "$REP" | grep -qF 'build killed' \
   && printf '%s\n' "$REP" | grep -qF -- "- STRANDED: auto/selfdev-2026-01-02-1 in $D20/clone has 1 unpushed commit(s)"; then r20_dirty=1
else r20_dirty=0; printf '%s\n' "$REP" "$OUT" | tail -8 | sed 's/^/       /'; fi
if [ "${r20_strand:-0}" = 1 ] && [ "${r20_pushed:-0}" = 1 ] && [ "${r20_olddate:-0}" = 1 ] && [ "${r20_otherref:-0}" = 1 ] && [ "${r20_dirty:-0}" = 1 ]; then ok "LP20 a killed build's unpushed commits are named STRANDED with branch and subject, an earlier night's too, also on a night the dirty clone skips the build; the same branch pushed, or the commit pushed under another name → no STRANDED line (controls)"
else bad "LP20 (strand=${r20_strand:-?} · pushed=${r20_pushed:-?} · olddate=${r20_olddate:-?} · otherref=${r20_otherref:-?} · dirty=${r20_dirty:-?})"; fi

# LP21: the time limit the builder is told must BE the watchdog's limit, and the builder is told not to
# run the full suite (11-10: it ran selfcheck.sh, >30 min here, into a 2700s watchdog it never saw).
setup p21; D21="$W/p21"
sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") echo 5 ;;\
  "pr list|number,headRefName,createdAt") : ;;#' "$D21/bin/gh"
grep -q 'createdAt") :' "$D21/bin/gh" || { echo "HARNESS-ERROR: LP21 fixture edit did not apply"; exit 2; }
printf '#!/usr/bin/env bash\nprintf "%%s" "$2" > "%s/prompt"\nexit 0\n' "$D21" > "$D21/bin/claude-stub"; chmod +x "$D21/bin/claude-stub"
for t in 1234 777; do
  rm -f "$D21/prompt" "$D21/live/tracks/_meta/selfdev/report_$DATE.md"
  rm -rf "$D21/clone"; git clone -q "$D21/origin.git" "$D21/clone" 2>/dev/null
  OUT=$(cd "$D21/live" && env PATH="$D21/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 SELFDEV_BUILD_TIMEOUT=$t FH_SELFDEV_DIR="$D21/clone" FD_CLAUDE_BIN="$D21/bin/claude-stub" \
        bash scripts/selfdev_loop.sh 2>&1); RC=$?
  P="$(cat "$D21/prompt" 2>/dev/null)"
  if [ -n "$P" ] && printf '%s' "$P" | grep -qF "killed at $t seconds" && printf '%s' "$P" | grep -qF 'Do not run the full scripts/selfcheck.sh'; then eval "ok21_$t=1"
  else eval "ok21_$t=0"; printf '%s\n' "${P:-<no prompt captured>}" | head -3 | sed 's/^/       /'; fi
done
if [ "${ok21_1234:-0}" = 1 ] && [ "${ok21_777:-0}" = 1 ]; then ok "LP21 the builder prompt names the watchdog's own limit (1234 and 777 both follow SELFDEV_BUILD_TIMEOUT) and forbids the full selfcheck"
else bad "LP21 (1234=${ok21_1234:-?} · 777=${ok21_777:-?})"; fi

# LP22 (2026-12-17): the builder is told to commit its dispatch-log entry inside its PR and to leave the clone
# clean — 12-13..12-17 every run held on one log line a 12-12 build appended on main and never committed.
if [ -n "${P:-}" ] && printf '%s' "$P" | grep -qF 'append that entry on the PR branch you opened and commit it in that PR' \
   && printf '%s' "$P" | grep -qF 'if you opened no PR, put the entry in your final output instead and do not write the file on main' \
   && printf '%s' "$P" | grep -qF 'switch back to main and check that git status --porcelain prints nothing (untracked files included)'; then
  ok "LP22 the builder prompt puts the dispatch-log entry in the PR and asks for an empty git status at the end"
else bad "LP22 (clean-clone paragraph missing from the captured prompt)"; fi

# LP23 (2026-12-17): a dirty clone's HOLD line names the dirty paths — first five, then a count — and the
# loop leaves every one of them as it was. Control arm: one dirty path → named, no «more».
setup p23; D23="$W/p23"
for arm in many one; do
  rm -f "$D23/live/tracks/_meta/selfdev/report_$DATE.md"
  rm -rf "$D23/clone"; git clone -q "$D23/origin.git" "$D23/clone" 2>/dev/null
  if [ "$arm" = many ]; then
    ( cd "$D23/clone" && echo changed >> README.md && for i in 1 2 3 4 5 6 7; do echo x > "a$i.txt"; done )
  else
    ( cd "$D23/clone" && echo changed >> README.md )
  fi
  before="$(git -C "$D23/clone" status --porcelain; cd "$D23/clone" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | xargs shasum)"
  OUT=$(cd "$D23/live" && env PATH="$D23/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 FH_SELFDEV_DIR="$D23/clone" FD_CLAUDE_BIN=/usr/bin/false \
        bash scripts/selfdev_loop.sh 2>&1); RC=$?
  REP="$(cat "$D23/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
  after="$(git -C "$D23/clone" status --porcelain; cd "$D23/clone" && find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | xargs shasum)"
  if [ "$arm" = many ]; then want='- HOLD build: clone dirty (left as is): README.md a1.txt a2.txt a3.txt a4.txt (+3 more)'
  else want='- HOLD build: clone dirty (left as is): README.md'; fi
  if printf '%s\n' "$REP" | grep -qxF -- "$want" && [ "$before" = "$after" ]; then eval "r23_$arm=1"
  else eval "r23_$arm=0"; printf '%s\n' "$REP" | grep -F 'clone dirty' | sed 's/^/       /'; [ "$before" = "$after" ] || echo "       clone changed by the run"; fi
done
if [ "${r23_many:-0}" = 1 ] && [ "${r23_one:-0}" = 1 ]; then ok "LP23 a dirty clone's HOLD line names the first five dirty paths and counts the rest; one dirty path → named alone (control); the run leaves the clone exactly as it found it"
else bad "LP23 (many=${r23_many:-?} · one=${r23_one:-?})"; fi

# LC: candidate lanes (2026-11-11). A candidate reaches AUTO only through the path tier and its own shape.
cand() { setup "$1"; printf 'seed: candidate (digest 2026-11-11 #2)\nwhat changed: x\n' > "$W/$1/knobs/body"; }
holdnot() { # <label> <needle> — HOLD with the needle AND no WOULD MERGE line
  if [ "$RC" -eq 0 ] && printf '%s\n' "$REP" | grep -qF -- "$2" && ! printf '%s\n' "$REP" | grep -qE 'WOULD MERGE|MERGED'; then ok "$1"
  else bad "$1 (rc=$RC, want «$2», no merge)"; printf '%s\n' "$REP" | tail -4 | sed 's/^/       /'; fi
}
for hp in "CLAUDE.md" "scripts/selfdev_merge_tier.sh" ".claude/rules/fh_4axis_gate.md" "templates/.git-hooks/pre-commit" "knowledge/shared/rules/x.md" "knowledge/shared/harness-core/irreversibility_gate.md"; do
  id="c1_$(printf '%s' "$hp" | tr -c 'a-z0-9' _)"; cand "$id"
  printf 'ADDED\tdocs/y.md\t1\t0\nMODIFIED\t%s\t1\t0\n' "$hp" > "$W/$id/knobs/files"; run "$id"
  holdnot "LC1 HOLD-tier candidate ($hp beside a doc) is never merged" "tier:HOLD"
done
cand c2; printf 'DELETED\tdocs/x.md\t0\t9\n' > "$W/c2/knobs/files"; run c2
holdnot "LC2 candidate that deletes a file → HOLD" "candidate-deletes-file"
cand c3; printf 'MODIFIED\tdocs/x.md\t2\t9\n' > "$W/c3/knobs/files"; run c3
holdnot "LC3 candidate that removes more than it adds → HOLD" "candidate-net-removal(9>2)"
cand c4; printf 'seed: candidate\nremoves the section the ablation run measured\n' > "$W/c4/knobs/body"; run c4
holdnot "LC4 candidate body naming an ablation → HOLD" "candidate-names-ablation"
setup c5; printf 'seed: ablation\n' > "$W/c5/knobs/body"; run c5
holdnot "LC5 seed: ablation → HOLD" "seed-ablation"
setup c6; printf 'what changed: no seed line\n' > "$W/c6/knobs/body"; run c6
holdnot "LC6 no seed line → HOLD (missing is not candidate)" "seed-missing"
setup c7; printf 'seed: candidate\nseed: human\nrequest: «%s»\n' "$REQ" > "$W/c7/knobs/body"; run c7
holdnot "LC7 two seed lines → HOLD" "seed-multiple"
for cap in 0 abc; do cand "c8$cap"; run "c8$cap" SELFDEV_MAX_AUTO_MERGES=$cap
  holdnot "LC8 auto-merge cap $cap (non-number = 0) → HOLD" "auto-merge cap reached (0 of 0"; done
cand c9; printf 'seed: candidate\n' > "$W/c9/knobs/body2"
printf 'seed: ablation\n' > "$W/c9/knobs/body2"; sed -i.bak 's#"pr view|headRefOid,body") cat "$K/oid2"; cat "$K/body" ;;#"pr view|headRefOid,body") cat "$K/oid2"; cat "$K/body2" ;;#' "$W/c9/bin/gh"
grep -q 'body2' "$W/c9/bin/gh" || { echo "HARNESS-ERROR: LC9 fixture edit did not apply"; exit 2; }
run c9; holdnot "LC9 seed changed at the final snapshot → HOLD" "seed changed at final snapshot"
cand c10; realrun c10
if [ -e "$W/c10/merge_called" ] && printf '%s\n' "$REP" | grep -qF "#5 MERGED (auto, seed candidate, head $OID_A, merge commit cccccccccccccccccccccccccccccccccccccccc"; then ok "LC10 real run: candidate merged and the report names its head SHA"
else bad "LC10 (called=$([ -e "$W/c10/merge_called" ] && echo yes || echo no))"; printf '%s\n' "$REP" | tail -3 | sed 's/^/       /'; fi
cand c11; printf 'MODIFIED\tCLAUDE.md\t1\t0\n' > "$W/c11/knobs/files"; realrun c11
if [ ! -e "$W/c11/merge_called" ] && printf '%s\n' "$REP" | grep -qF "tier:HOLD"; then ok "LC11 real run: HOLD-tier candidate never reaches the merge helper (LC10 is its control)"
else bad "LC11"; printf '%s\n' "$REP" | tail -3 | sed 's/^/       /'; fi
for cap in 1 9; do cand "c12$cap"
  sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") printf "5\\n6\\n7\\n" ;;#' "$W/c12$cap/bin/gh"
  grep -q '5\\n6' "$W/c12$cap/bin/gh" || { echo "HARNESS-ERROR: LC12 fixture edit did not apply"; exit 2; }
  run "c12$cap" SELFDEV_MAX_AUTO_MERGES=$cap
  want=$cap; [ "$want" -gt 2 ] && want=2
  nm="$(printf '%s\n' "$REP" | grep -c 'WOULD MERGE')"; nc="$(printf '%s\n' "$REP" | grep -c 'auto-merge cap reached')"
  if [ "$nm" = "$want" ] && [ "$nc" = $((3 - want)) ]; then ok "LC12 cap $cap over 3 eligible PRs → $want merge(s), the rest HOLD (cap may be lowered, never raised past 2)"
  else bad "LC12 cap $cap (merges=$nm want $want · cap-holds=$nc)"; fi
done
cand c13; echo "selfdev: ablation of section X" > "$W/c13/knobs/title"; run c13
holdnot "LC13 candidate whose TITLE names an ablation → HOLD" "candidate-names-ablation"
for sw in candidate2 candidate-other; do setup "c14$sw"; printf 'seed: %s\n' "$sw" > "$W/c14$sw/knobs/body"; run "c14$sw"
  holdnot "LC14 «seed: ${sw}» is not a candidate → HOLD" "seed-other"; done
cand c15; printf 'seed: candidate\nseed: c-x\n' > "$W/c15/knobs/body"; run c15
holdnot "LC15 a second, malformed seed line still counts → HOLD" "seed-multiple"
for cap in 000 00000 ""; do cand "c16x$cap"; run "c16x$cap" SELFDEV_MAX_AUTO_MERGES=$cap
  holdnot "LC16 cap «${cap}» (zeros / set-but-empty) is 0 → HOLD" "auto-merge cap reached (0 of 0"; done
cand c17; sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") printf "5\\n6\\n7\\n" ;;#' "$W/c17/bin/gh"; run c17 SELFDEV_MAX_AUTO_MERGES=00001
[ "$(printf '%s\n' "$REP" | grep -c 'WOULD MERGE')" = 1 ] && ok "LC17 cap «00001» is 1, not 2" || bad "LC17 cap 00001"
cand c18; printf 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\n' > "$W/c18/knobs/oid2"; sed -i.bak 's#"pr view|title,headRefOid,changedFiles,files") cat "$K/title" 2>/dev/null || echo "selfdev: x"; cat "$K/oid2"#"pr view|title,headRefOid,changedFiles,files") echo "selfdev: x"; cat "$K/oid2"#' "$W/c18/bin/gh"
sed -i.bak 's#"pr view|headRefOid,body") cat "$K/oid2"; cat "$K/body" ;;#"pr view|headRefOid,body") cat "$K/oid1"; cat "$K/body" ;;#' "$W/c18/bin/gh"
grep -q 'cat "$K/oid1"; cat "$K/body"' "$W/c18/bin/gh" || { echo "HARNESS-ERROR: LC18 fixture edit did not apply"; exit 2; }
run c18; holdnot "LC18 candidate file counts read at another head → HOLD" "candidate-head-mismatch"
cand c19; sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") printf "5\\n6\\n" ;;#' "$W/c19/bin/gh"
git -C "$W/c19/clone" init -q
printf '#!/usr/bin/env bash\necho called >> "%s/merge_called"; [ "$(wc -l < "%s/merge_called")" -gt 1 ] && exit 0; echo "head moved — not merging" >\&2; exit 2\n' "$W/c19" "$W/c19" > "$W/c19/live/scripts/pr_merge_verified.sh"
OUT=$(cd "$W/c19/live" && env PATH="$W/c19/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_MAX_AUTO_MERGES=1 FH_SELFDEV_DIR="$W/c19/clone" bash scripts/selfdev_loop.sh 2>&1)
REP="$(cat "$W/c19/live/tracks/_meta/selfdev/report_$DATE.md")"
if printf '%s\n' "$REP" | grep -qF 'merge attempt FAILED' && printf '%s\n' "$REP" | grep -qF "merge commit cccccccccccccccccccccccccccccccccccccccc — undo: git revert cccccccccccccccccccccccccccccccccccccccc"; then ok "LC19 a refused merge does not use up the cap; the next merge is reported with its merge commit and revert command"
else bad "LC19"; printf '%s\n' "$REP" | tail -3 | sed 's/^/       /'; fi
cand c20; sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") printf "5\\n6\\n" ;;#' "$W/c20/bin/gh"
echo "MERGED dddddddddddddddddddddddddddddddddddddddd" > "$W/c20/knobs/state"; git -C "$W/c20/clone" init -q
printf '#!/usr/bin/env bash\necho called >> "%s/merge_called"; echo "merged but verify failed"; exit 1\n' "$W/c20" > "$W/c20/live/scripts/pr_merge_verified.sh"
OUT=$(cd "$W/c20/live" && env PATH="$W/c20/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_MAX_AUTO_MERGES=1 FH_SELFDEV_DIR="$W/c20/clone" bash scripts/selfdev_loop.sh 2>&1)
REP="$(cat "$W/c20/live/tracks/_meta/selfdev/report_$DATE.md")"
if [ "$(wc -l < "$W/c20/merge_called")" -eq 1 ] && printf '%s\n' "$REP" | grep -qF 'auto-merge cap reached (1 of 1' && printf '%s\n' "$REP" | grep -qF 'git revert dddddddddddddddddddddddddddddddddddddddd'; then ok "LC20 a merge that happened but failed verification uses up the cap (second PR HOLD) and names its revert"
else bad "LC20"; printf '%s\n' "$REP" | tail -3 | sed 's/^/       /'; fi
cand c22; sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") printf "5\\n6\\n" ;;#' "$W/c22/bin/gh"; git -C "$W/c22/clone" init -q
printf '#!/usr/bin/env bash\necho called >> "%s/merge_called"; echo "queued"; exit 6\n' "$W/c22" > "$W/c22/live/scripts/pr_merge_verified.sh"
OUT=$(cd "$W/c22/live" && env PATH="$W/c22/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_MAX_AUTO_MERGES=1 FH_SELFDEV_DIR="$W/c22/clone" bash scripts/selfdev_loop.sh 2>&1)
REP="$(cat "$W/c22/live/tracks/_meta/selfdev/report_$DATE.md")"
if [ "$(wc -l < "$W/c22/merge_called")" -eq 1 ] && printf '%s\n' "$REP" | grep -qF 'auto-merge cap reached (1 of 1'; then ok "LC22 a merge queued (rc 6, still OPEN) uses up the cap"
else bad "LC22"; printf '%s\n' "$REP" | tail -3 | sed 's/^/       /'; fi
for rc in 5 1 4; do cand "c23$rc"; sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") printf "5\\n6\\n" ;;#' "$W/c23$rc/bin/gh"; git -C "$W/c23$rc/clone" init -q
  printf '#!/usr/bin/env bash\necho called >> "%s/merge_called"; echo "HARNESS-ERROR (before merge): x"; exit %s\n' "$W/c23$rc" "$rc" > "$W/c23$rc/live/scripts/pr_merge_verified.sh"
  OUT=$(cd "$W/c23$rc/live" && env PATH="$W/c23$rc/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_MAX_AUTO_MERGES=1 FH_SELFDEV_DIR="$W/c23$rc/clone" bash scripts/selfdev_loop.sh 2>&1)
  REP="$(cat "$W/c23$rc/live/tracks/_meta/selfdev/report_$DATE.md")"
  if [ "$(wc -l < "$W/c23$rc/merge_called")" -eq 1 ] && printf '%s\n' "$REP" | grep -qF 'auto-merge cap reached (1 of 1'; then ok "LC23 helper rc $rc with the PR still OPEN (outcome not proven «no merge») uses up the cap"
  else bad "LC23 rc $rc"; printf '%s\n' "$REP" | tail -3 | sed 's/^/       /'; fi
done
cand c24; echo 101 > "$W/c24/knobs/nfiles"; run c24
holdnot "LC24 file list shorter than changedFiles (gh's 100-file page) → HOLD" "candidate-file-list-incomplete(1/101)"
cand c21; sed -i.bak 's/else print "OK" }/}/' "$W/c21/live/scripts/selfdev_loop.sh"; grep -q 'else print "OK"' "$W/c21/live/scripts/selfdev_loop.sh" && { echo "HARNESS-ERROR: LC21 mutant not applied"; exit 2; }
run c21; holdnot "LC21 a candidate check that prints nothing → HOLD (only an explicit OK clears it)" "candidate-check-failed"

# LT1–LT3 (2026-11-20 weekly audit: 7 selfdev PRs, AUTO 0 — and no report said so): every merge pass
# ends with a tally line — AUTO-eligible k of n reviewed · PRs opened this run · HOLD reasons by count —
# so the operator can set the allow-list from weeks of numbers. Measuring only: no tier or merge change.
# The reports are the ones LP1 / LP4 / LP6 already wrote above.
tal() { cat "$W/$1/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null | grep -F -- '- tier tally:'; }
t1=$(tal p1); t4=$(tal p4); t6=$(tal p6)
[[ "$t1" == *"AUTO-eligible 1 of 1 reviewed"*"HOLD reasons (tags; a PR can carry several): none"* ]] && ok "LT1 control: an all-pass PR counts as AUTO-eligible (1 of 1), no HOLD reason" || bad "LT1 [$t1]"
[[ "$t4" == *"AUTO-eligible 0 of 1 reviewed"*"ci-fail-or-skipped=1"* ]] && ok "LT2 a HOLD PR counts 0 of 1 and names its reason with a count" || bad "LT2 [$t4]"
[[ "$t6" == *"tier:HOLD=1"* ]] && [[ "$t6" == *"PRs opened this run: "* ]] && ok "LT3 a tier HOLD is tallied as tier:HOLD; the opened-this-run count is on the same line" || bad "LT3 [$t6]"

# LT4: a final-snapshot HOLD is tallied too (LP11's report); LT5: two PRs, the second stopped by the cap —
# both AUTO-eligible, the cap named as a tag (LC20's report)
t11=$(tal p11); t20=$(tal c20)
[[ "$t11" == *"AUTO-eligible 0 of 1 reviewed"*"request-changed=1"* ]] && ok "LT4 a HOLD at the final snapshot (request changed) is tallied" || bad "LT4 [$t11]"
[[ "$t20" == *"AUTO-eligible 2 of 2 reviewed"*"auto-merge-cap=1"* ]] && ok "LT5 two PRs: both eligible, the capped one tagged auto-merge-cap" || bad "LT5 [$t20]"
# LN1–LN2 (2026-11-25, Ship method borrow — one «what changed · how to undo» note per pushed PR): the loop snapshots the open
# selfdev PR heads before the build and calls scripts/selfdev_push_note.sh for each PR whose head moved, with --from only
# when the PR existed before. The helper is a stub here that records its arguments (its own lanes:
# scripts/test_selfdev_push_note_lanes.sh). LN1: #5 moved, #6 new, #7 unchanged → two calls, none for #7.
# LN2 control: the heads listing fails → UNMEASURED and no call (a failed listing is not «nothing moved»).
OH=1111111111111111111111111111111111111111; NH=2222222222222222222222222222222222222222; XH=3333333333333333333333333333333333333333
# LN3: a full 200-row listing — gh's --limit applies before the selfdev filter, so the page may hide one → UNMEASURED.
for ln in 1 2 3; do
  setup "pn$ln"; DN="$W/pn$ln"; rm -rf "$DN/clone"; git clone -q "$DN/origin.git" "$DN/clone" 2>/dev/null
  printf '5 %s auto/selfdev-a\n7 %s auto/selfdev-c\n9 %s feature/other\n' "$OH" "$XH" "$NH" > "$DN/knobs/heads"
  sed -i.bak 's#"pr list|number,headRefName") echo 5 ;;#"pr list|number,headRefName") echo 5 ;;\n  "pr list|number,headRefName,headRefOid") [ -f "$K/heads_fail" ] \&\& exit 1; cat "$K/heads" ;;#' "$DN/bin/gh"
  grep -q 'heads_fail' "$DN/bin/gh" || { echo "HARNESS-ERROR: LN$ln fixture edit did not apply"; exit 2; }
  # the builder «pushes»: #5 moves, #6 appears, #7 stays, #9 (not a selfdev branch) moves
  printf '5 %s auto/selfdev-a\n6 %s auto/selfdev-b\n7 %s auto/selfdev-c\n9 %s feature/other\n' "$NH" "$NH" "$XH" "$OH" > "$DN/knobs/heads_after"
  printf '#!/usr/bin/env bash\ncp "%s/knobs/heads_after" "%s/knobs/heads"\nexit 0\n' "$DN" "$DN" > "$DN/bin/claude-stub"; chmod +x "$DN/bin/claude-stub"
  printf '#!/usr/bin/env bash\necho "$*" >> "%s/note_calls"; exit 0\n' "$DN" > "$DN/live/scripts/selfdev_push_note.sh"
  [ "$ln" = 2 ] && : > "$DN/knobs/heads_fail"
  if [ "$ln" = 3 ]; then for i in $(seq 1 200); do echo "$((1000+i)) $XH feature/f$i"; done > "$DN/knobs/heads"; cp "$DN/knobs/heads" "$DN/knobs/heads_after"; fi
  OUT=$(cd "$DN/live" && env PATH="$DN/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 FH_SELFDEV_DIR="$DN/clone" FD_CLAUDE_BIN="$DN/bin/claude-stub" \
        bash scripts/selfdev_loop.sh 2>&1); RC=$?
  REP="$(cat "$DN/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
done
C1="$(cat "$W/pn1/note_calls" 2>/dev/null)"
if [ "$(printf '%s\n' "$C1" | grep -c .)" -eq 2 ] && printf '%s\n' "$C1" | grep -qF -- "--pr 5 --to $NH --from $OH" \
   && printf '%s\n' "$C1" | grep -F -- "--pr 6 " | grep -qvF -- '--from' && ! printf '%s\n' "$C1" | grep -qE -- '--pr (7|9) ' \
   && grep -qF '#5 push note posted (111111111111..222222222222)' "$W/pn1/live/tracks/_meta/selfdev/report_$DATE.md"; then
  ok "LN1 moved head → note with --from · new PR → note without --from · unchanged or non-selfdev PR → no note"
else bad "LN1 calls=[$C1]"; grep -F 'push note' "$W/pn1/live/tracks/_meta/selfdev/report_$DATE.md" | sed 's/^/       /'; fi
if [ ! -s "$W/pn2/note_calls" ] && grep -qF 'push notes: UNMEASURED' "$W/pn2/live/tracks/_meta/selfdev/report_$DATE.md"; then
  ok "LN2 control: heads unreadable → UNMEASURED, no note posted"
else bad "LN2 calls=[$(cat "$W/pn2/note_calls" 2>/dev/null)]"; fi
if [ ! -s "$W/pn3/note_calls" ] && grep -qF 'push notes: UNMEASURED' "$W/pn3/live/tracks/_meta/selfdev/report_$DATE.md"; then
  ok "LN3 a full 200-row page → incomplete listing, UNMEASURED, no note"
else bad "LN3 calls=[$(cat "$W/pn3/note_calls" 2>/dev/null)]"; fi
# LQ1–LQ8 (2026-12-29): the builder names finished queue rows in a file, the loop closes them in the LIVE queue. Before that the
# prompt had the builder run the close command in the clone, where the queue file does not exist — nothing was ever closed.
# LQ1-LQ6 share one run. The stub finds the file name in the prompt itself, so a prompt that stops naming it turns LQ1 red.
setup pq; DQ="$W/pq"; rm -rf "$DQ/clone"; git clone -q "$DQ/origin.git" "$DQ/clone" 2>/dev/null
cp "$HERE/absorption_queue.py" "$DQ/live/scripts/"; QF="$DQ/live/tracks/_meta/absorption_queue.tsv"
printf 'id\tadded\tsource\titem\tassets\tstatus\tclosed\tevidence\n' > "$QF"
for i in 1 2 3; do printf 'AQ-20260101-%s\t2026-01-01\tdigest:x.md\titem %s\t\topen\t\t\n' "$i" "$i" >> "$QF"; done
printf 'AQ-20260101-4\t2026-01-01\tdigest:x.md\titem 4\t\tdeclined\t2026-01-02\toverlaps another row\n' >> "$QF"
ONMAIN="$(git -C "$DQ/live" rev-parse HEAD)"
cat > "$DQ/bin/claude-stub" <<'STUB'
#!/usr/bin/env bash
f="$(printf '%s\n' "$2" | grep -oE 'tracks/_meta/selfdev_closes_[0-9_-]+\.tsv' | head -1)"; [ -n "$f" ] || exit 0
git config user.email t@t; git config user.name t; git switch -q -c auto/selfdev-side; git commit -q --allow-empty -m side
side="$(git rev-parse HEAD)"; git switch -q main 2>/dev/null || git switch -q -
{ printf 'AQ-20260101-1\t%s\tread the diff\n' "$(git rev-parse origin/main)"; printf 'AQ-20260101-2\t%s\tonly on a side branch\n' "$side"
  printf 'AQ-20260101-4\t%s\talready declined\n' "$(git rev-parse origin/main)"; printf 'not an id; x\t%s\tbad\n' "$(git rev-parse origin/main)"
  printf 'AQ-20260101-3\t\t%s\n' "$(git rev-parse origin/main)"; printf 'AQ-20260101-3\t%s\n' "$(git rev-parse origin/main)"
  printf 'AQ-20260101-3\t%s~0\ta revision, not a hash\n' "$(git rev-parse origin/main | cut -c1-12)"; printf 'AQ-20260101-9\t%s\tno such row' "$(git rev-parse origin/main)"; } > "$f"
STUB
chmod +x "$DQ/bin/claude-stub"
OUT=$(cd "$DQ/live" && env -u AQ_TODAY FH_ABSORPTION_QUEUE="$DQ/not_the_live_queue.tsv" PATH="$DQ/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 FH_SELFDEV_DIR="$DQ/clone" FD_CLAUDE_BIN="$DQ/bin/claude-stub" \
      bash scripts/selfdev_loop.sh 2>&1); RC=$?
REP="$(cat "$DQ/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
qst() { awk -F'\t' -v i="AQ-20260101-$1" '$1 == i { print $6 "|" $8 }' "$QF"; }
[[ "$(qst 1)" == "landed|commit:$ONMAIN"* ]] && [[ "$REP" == *"- queue row AQ-20260101-1 closed as landed"* ]] && ok "LQ1 a row named with a commit on main is closed in the live queue, and reported" || bad "LQ1 [$(qst 1)]"
[[ "$(qst 2)" == "open|" ]] && [[ "$REP" == *"REFUSED: «AQ-20260101-2» — the commit named is not on origin/main"* ]] && ok "LQ2 a commit that is only on a side branch closes nothing" || bad "LQ2 [$(qst 2)]"
[[ "$(qst 4)" == "declined|overlaps another row" ]] && [[ "$REP" == *"REFUSED: «AQ-20260101-4» — the row is already declined"* ]] && ok "LQ3 an already closed row keeps its record" || bad "LQ3 [$(qst 4)]"
[[ "$REP" == *"REFUSED: «notanidx» — no such row"* && "$REP" == *"REFUSED: «AQ-20260101-9» — no such row"* ]] && ok "LQ4 a name that is no row (last line, no newline, included) is refused and reported" || bad "LQ4"
[[ "$(qst 3)" == "open|" ]] && [ "$(printf '%s\n' "$REP" | grep -cF 'REFUSED: «AQ-20260101-3» — the line is not')" = 2 ] && [[ "$REP" == *"REFUSED: «AQ-20260101-3» — the commit named"* ]] \
  && ok "LQ5 an empty commit cell, a missing reason and a revision expression close nothing, each with its own line" || bad "LQ5 [$(qst 3)]"
R1Q="$(cat "$W/pn1/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
[[ "$R1Q" == *"build finished"* && "$R1Q" != *"queue close"* && "$REP" == *"- tier tally:"* && "$RC" -eq 0 ]] && ok "LQ6 a build that names no row prints no close line; the run that closed rows still reaches its tally" || bad "LQ6 rc=$RC"
FH_ABSORPTION_QUEUE="$QF" python3 "$HERE/absorption_queue.py" list > "$DQ/list.txt" 2>&1 && [ "$(grep -c 'AQ-20260101-' "$DQ/list.txt")" -eq 4 ] && ok "LQ7 the queue still loads with all four rows" || bad "LQ7 $(tail -1 "$DQ/list.txt")"
# LQ8: a hand-off path that cannot be read (a directory) must be named, and the run must still reach its later steps
printf '#!/usr/bin/env bash\nf="$(printf "%%s\\n" "$2" | grep -oE "tracks/_meta/selfdev_closes_[0-9_-]+[.]tsv" | head -1)"; mkdir -p "$f"\n' > "$DQ/bin/claude-stub"
rm -rf "$DQ/clone"; git clone -q "$DQ/origin.git" "$DQ/clone" 2>/dev/null; rm -f "$DQ/live/tracks/_meta/selfdev/report_$DATE.md"
OUT=$(cd "$DQ/live" && env -u AQ_TODAY PATH="$DQ/bin:$PATH" SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 FH_SELFDEV_DIR="$DQ/clone" FD_CLAUDE_BIN="$DQ/bin/claude-stub" \
      bash scripts/selfdev_loop.sh 2>&1); RC=$?
REP="$(cat "$DQ/live/tracks/_meta/selfdev/report_$DATE.md" 2>/dev/null)"
[[ "$REP" == *"queue tool ended with rc 10"* && "$REP" == *"- tier tally:"* && "$RC" -eq 0 ]] && ok "LQ8 an unreadable hand-off is named and the run still reaches its tally" || bad "LQ8 rc=$RC"
[ $((pass+fail)) -eq 75 ] || { echo "HARNESS-ERROR: counted $((pass+fail)) lanes, expected 75"; exit 2; }
echo "selfdev_loop lanes: $pass passed · $fail failed"
[ "$fail" -eq 0 ]
