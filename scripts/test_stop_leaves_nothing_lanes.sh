#!/usr/bin/env bash
# test_stop_leaves_nothing_lanes.sh — a script that is told to stop (TERM) takes its child with it.
#
# WHY (2027-01-01): 33 of our scripts were stopped at 2,289 command boundaries. Two kinds of leftover were
# real: a background child that kept running after its script was gone (a paid model call, or a builder with
# its permission prompts off), and a worktree that stayed registered because its trap was set after it.
#
# Each lane starts the real script with a stub child, waits until the stub itself says it is running, sends
# TERM to the SCRIPT ONLY, and then looks for the stub by its own pid. A lane whose stub never started, or
# whose script outlived the stop, is a failure of the lane and says so — it is never counted as «nothing left».
# CONTROL: the same look finds a stub that nobody stopped.
#
# NOT covered: KILL (no script can act on it); an INT that a background launch already made ignored; processes a
# child started itself, deeper than one layer (they are the child's to stop); the --rerun command of
# post_squash_verify.sh; and the one-command gaps between making a thing (mktemp, a lock dir) and owning it.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${FH_STOP_LANES_SCRIPTS:-$HERE}"      # another copy of scripts/ can be measured with the same lanes
W="$(mktemp -d "${TMPDIR:-/tmp}/stoplanes.XXXXXX")" || exit 2
# only a pid that is still our stub is killed: a finished lane's number may belong to someone else by now
_end() {
  local f p
  for f in "$W"/*/child.pid; do
    [ -s "$f" ] || continue
    p="$(cat "$f")"; case "$(ps -o command= -p "$p" 2>/dev/null)" in "sleep 120") kill -9 "$p" 2>/dev/null ;; esac
  done
  rm -rf "$W"
}
trap _end EXIT
pass=0; fail=0
ok()  { pass=$((pass+1)); printf '  ✅ %s\n' "$1"; }
bad() { fail=$((fail+1)); printf '  ❌ %s\n' "$1"; }

# the stub child: writes its pid, then becomes a plain sleep under that same pid
stub() { mkdir -p "$1"; printf '#!/usr/bin/env bash\necho $$ > "%s/child.pid"\nexec sleep 120\n' "$1" > "$1/child"; chmod +x "$1/child"; }

_until() { local n=0; while [ "$n" -lt "$1" ]; do "${@:2}" && return 0; sleep 0.1; n=$((n+1)); done; return 1; }
_has_pid() { [ -s "$1/child.pid" ]; }
_gone() { ! kill -0 "$1" 2>/dev/null; }

# stop_lane <name> <dir> <script pid>
stop_lane() {
  local name="$1" d="$2" sp="$3" cp
  if ! _until 150 _has_pid "$d"; then bad "$name — LANE-ERROR: the stub child never started"; kill -9 "$sp" 2>/dev/null; return; fi
  cp="$(cat "$d/child.pid")"
  if _gone "$sp"; then bad "$name — LANE-ERROR: the script was gone before the stop"; return; fi
  kill -TERM "$sp" 2>/dev/null
  if ! _until 80 _gone "$sp"; then bad "$name — the script itself was still there 8 s after TERM"; kill -9 "$sp" 2>/dev/null; return; fi
  if _until 30 _gone "$cp"; then ok "$name"; else bad "$name — its child (pid $cp) still runs without it"; fi
}

# C0 control: a stub nobody stopped is seen as running
stub "$W/c0"; "$W/c0/child" & _c0=$!
{ _until 50 _has_pid "$W/c0" && ! _gone "$(cat "$W/c0/child.pid")"; } && ok "C0 control: a child nobody stopped is seen as running" || bad "C0 control: the look cannot see a running child"
disown "$_c0" 2>/dev/null

# P1 sidecar_wait.sh — the wrapped command is a model call in real use
stub "$W/p1"
SIDECAR_POLL=2 bash "$SRC/sidecar_wait.sh" "$W/p1/out" 60 -- "$W/p1/child" >/dev/null 2>&1 </dev/null & _s=$!; disown "$_s"
stop_lane "P1 sidecar_wait: the wrapped command stops with the wrapper" "$W/p1" "$_s"

# P5 sidecar_wait.sh at its time limit — a child that cleans up on TERM is told once, not twice
mkdir -p "$W/p5"
cat > "$W/p5/slow" <<SH
#!/usr/bin/env bash
trap 'echo t >> "$W/p5/terms"' TERM
: > "$W/p5/ready"
n=0; while [ "\$n" -lt 70 ]; do sleep 0.1; n=\$((n+1)); done
SH
chmod +x "$W/p5/slow"; : > "$W/p5/terms"
SIDECAR_POLL=1 bash "$SRC/sidecar_wait.sh" "$W/p5/out" 4 -- "$W/p5/slow" >"$W/p5/v" 2>/dev/null </dev/null; _rc=$?; sleep 1
_n="$(wc -l < "$W/p5/terms" | tr -d ' ')"
if [ ! -e "$W/p5/ready" ]; then bad "P5 LANE-ERROR: the child was not ready within the time limit"
elif [ "$_rc" -eq 1 ] && [ "$_n" = 1 ]; then ok "P5 sidecar_wait: one TERM at the time limit"
else bad "P5 sidecar_wait: rc=$_rc, $_n TERM(s) at the time limit (want 1 and 1)"; fi

# P2 frontier_digest_daily.sh — claude -p in the background
stub "$W/p2"; mkdir -p "$W/p2/fh/tracks/_meta/logs"
printf -- '---\nsatellite_profile: v1\nforbidden_paths: [none]\noutput_location: tracks/_meta\negress_sinks: [none]\n---\n' > "$W/p2/fh/.satellite-profile.md"
env FD_FH_DIR="$W/p2/fh" FD_PROFILE=.satellite-profile.md FD_CLAUDE_BIN="$W/p2/child" FD_ATTEMPT_TIMEOUT_SECS=60 FD_POLL_SECS=2 FD_RETRY_SLEEP_SECS=1 \
  bash "$SRC/frontier_digest_daily.sh" >/dev/null 2>&1 </dev/null & _s=$!; disown "$_s"
stop_lane "P2 frontier_digest_daily: the model run stops with the runner" "$W/p2" "$_s"

# P3 selfdev_loop.sh — the unattended builder runs with its permission prompts off, and the lock is freed on exit
stub "$W/p3"; D="$W/p3"; mkdir -p "$D/bin"
git init -q --bare "$D/origin.git"; git clone -q "$D/origin.git" "$D/live" 2>/dev/null
git -C "$D/live" config user.email t@t; git -C "$D/live" config user.name t
mkdir -p "$D/live/scripts" "$D/live/tracks/_meta"; echo x > "$D/live/README.md"
git -C "$D/live" add README.md; git -C "$D/live" commit -qm init; git -C "$D/live" push -q origin HEAD:main 2>/dev/null
git clone -q "$D/origin.git" "$D/clone" 2>/dev/null; mkdir -p "$D/clone/tracks/_meta"
cp "$SRC/selfdev_loop.sh" "$SRC/selfdev_queue.py" "$SRC/selfdev_merge_tier.sh" "$D/live/scripts/"
printf 'print("# correction moments — stub")\n' > "$D/live/scripts/correction_moments.py"
printf '| # | 시각 | 발화(요지) | 상태 | 증거 | 사유 / 남은 것 | 제안(이번 세션 vs 이월) |\n|---|---|---|---|---|---|---|\n| 1 | 11-01 | 레인 하나 더 달자 | 🟡PARTIAL | x | 레인 미작성 | 이월 |\n' > "$D/live/tracks/_meta/session_checklist_$(date +%Y-%m-%d)_x.md"
printf '#!/usr/bin/env bash\ncase "$1 $2" in "pr list") exit 0 ;; *) exit 3 ;; esac\n' > "$D/bin/gh"; chmod +x "$D/bin/gh"
( cd "$D/live" && exec env PATH="$D/bin:$PATH" SELFDEV_POLL=2 SELFDEV_DRY_RUN=0 SELFDEV_NO_MERGE=1 FH_SELFDEV_DIR="$D/clone" FD_CLAUDE_BIN="$D/child" \
  bash scripts/selfdev_loop.sh ) >"$D/log" 2>&1 </dev/null & _s=$!; disown "$_s"
stop_lane "P3 selfdev_loop: the unattended builder stops with the loop" "$D" "$_s"
[ -s "$D/child.pid" ] || tail -5 "$D/log" | sed 's/^/       /'

# P4 stale_clone_guard.sh — a fetch on a wedged transport
stub "$W/p4"; D="$W/p4"; mkdir -p "$D/shim" "$D/mark"
git init -q --bare "$D/origin.git"; git clone -q "$D/origin.git" "$D/a" 2>/dev/null
git -C "$D/a" config user.email t@t; git -C "$D/a" config user.name t; echo x > "$D/a/f"
git -C "$D/a" add f; git -C "$D/a" commit -qm init; git -C "$D/a" push -q -u origin HEAD 2>/dev/null
printf '#!/usr/bin/env bash\nfor a in "$@"; do [ "$a" = fetch ] && exec "%s/child"; done\nexec "%s" "$@"\n' "$D" "$(command -v git)" > "$D/shim/git"; chmod +x "$D/shim/git"
printf '{"tool_name":"Write","tool_input":{"file_path":"%s/a/new.py"}}' "$D" > "$D/in.json"
env PATH="$D/shim:$PATH" FH_STALE_CLONE_FETCH_BUDGET_TENTHS=140 FH_STALE_CLONE_MARKER_DIR="$D/mark" bash "$SRC/stale_clone_guard.sh" < "$D/in.json" >/dev/null 2>&1 & _s=$!; disown "$_s"
stop_lane "P4 stale_clone_guard: the fetch stops with the hook" "$D" "$_s"

# T1 retro_age_check.sh — python3 replaced by the stub, so the stop lands while both temp files exist
stub "$W/t1"; D="$W/t1"; mkdir -p "$D/bin" "$D/tmp" "$D/meta"; cp "$D/child" "$D/bin/python3"
printf -- '---\nclose_retro: granted\n---\n' > "$D/meta/user_adaptation_profile.md"
env PATH="$D/bin:$PATH" TMPDIR="$D/tmp" bash "$SRC/retro_age_check.sh" --meta "$D/meta" >/dev/null 2>&1 </dev/null & _s=$!; disown "$_s"
if ! _until 100 _has_pid "$D"; then bad "T1 LANE-ERROR: the stub python3 never started"
else
  _n0=$(find "$D/tmp" -type f | wc -l | tr -d ' ')
  kill -TERM "$_s" 2>/dev/null; sleep 0.3; kill "$(cat "$D/child.pid")" 2>/dev/null
  _until 50 _gone "$_s" || bad "T1 LANE-ERROR: the script was still there 5 s after the stop"
  _n1=$(find "$D/tmp" -type f | wc -l | tr -d ' ')
  { [ "$_n0" -ge 1 ] && [ "$_n1" -eq 0 ]; } && ok "T1 retro_age_check: $_n0 temp file(s) at the stop, 0 after it" || bad "T1 retro_age_check: $_n0 temp file(s) at the stop, $_n1 after it"
fi

# T2 post_squash_verify.sh — the stop lands inside `git worktree add` (a shim holds it open until the stop was sent)
D="$W/t2"; mkdir -p "$D/shim" "$D/tmp"; R="$D/r"; git init -q -b main "$R"
git -C "$R" config user.email t@t; git -C "$R" config user.name t
echo 1 > "$R/a"; git -C "$R" add a; git -C "$R" commit -qm init --no-verify
git -C "$R" switch -qc feat; echo 2 > "$R/a"; git -C "$R" commit -qam feat --no-verify; TIP=$(git -C "$R" rev-parse HEAD)
git -C "$R" switch -q main; git -C "$R" merge --squash -q feat >/dev/null 2>&1; git -C "$R" commit -qm squash --no-verify
cat > "$D/shim/git" <<SH
#!/usr/bin/env bash
hit=0; prev=""; for a in "\$@"; do [ "\$prev \$a" = "worktree add" ] && hit=1; prev="\$a"; done
"$(command -v git)" "\$@"; rc=\$?
[ "\$hit" = 1 ] && { : > "$D/added"; n=0; while [ ! -e "$D/go" ] && [ "\$n" -lt 300 ]; do sleep 0.1; n=\$((n+1)); done; }
exit \$rc
SH
chmod +x "$D/shim/git"; _added() { [ -e "$D/added" ]; }
env PATH="$D/shim:$PATH" TMPDIR="$D/tmp" bash "$SRC/post_squash_verify.sh" --repo "$R" --tip "$TIP" --rerun 'grep -q 2 a && echo ok' >/dev/null 2>&1 </dev/null & _s=$!; disown "$_s"
if ! _until 100 _added; then bad "T2 LANE-ERROR: the worktree was never added"
else
  _w0=$(git -C "$R" worktree list | wc -l | tr -d ' ')
  kill -TERM "$_s" 2>/dev/null || bad "T2 LANE-ERROR: the script was gone before the stop"
  : > "$D/go"; _until 80 _gone "$_s" || bad "T2 LANE-ERROR: the script was still there 8 s after the stop"
  sleep 0.5
  _w1=$(git -C "$R" worktree list | wc -l | tr -d ' ')
  { [ "$_w0" -eq 2 ] && [ "$_w1" -eq 1 ]; } && ok "T2 post_squash_verify: the worktree is gone after a stop inside the add" || bad "T2 post_squash_verify: $_w0 worktree(s) at the stop, $_w1 after it (want 2 then 1)"
fi

[ $((pass+fail)) -eq 8 ] || { echo "HARNESS-ERROR: counted $((pass+fail)) lanes, expected 8"; exit 2; }
echo "stop lanes: $pass passed · $fail failed"
[ "$fail" -eq 0 ]
