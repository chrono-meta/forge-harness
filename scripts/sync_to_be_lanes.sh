#!/usr/bin/env bash
# sync_to_be_lanes.sh — mechanical regression lanes for scripts/sync-to-be.sh (the FORWARD path)
#
# WHY: sync_from_be_lanes.sh covers the RETURN path exhaustively, but nothing asserted the forward
# path's own re-homing behavior — the exact side pmh-dev#69 reported a real defect on
# (.substrate_versions colliding between two nodes of the same hub). Each lane below reproduces
# one measured or predicted defect from that review and asserts it stays closed.
#
# CONTROL DISCIPLINE: same as sync_from_be_lanes.sh — an absence assertion is paired with a
# known-positive in the same run, and each fixture is checked to exist before the run that is
# supposed to consume it.
#
# USAGE: bash scripts/sync_to_be_lanes.sh          → runs all lanes, exit 0 = all pass, 1 = any fail
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
set -uo pipefail

SCRIPT="$(cd "$(dirname "$0")" && pwd)/sync-to-be.sh"
[ -f "$SCRIPT" ] || { echo "missing target: $SCRIPT" >&2; exit 10; }
ROOT="$(mktemp -d)"; trap 'rm -rf "$ROOT"' EXIT
PASS=0; FAIL=0; UNM=0
ok(){ PASS=$((PASS+1)); printf '  ✅ %s\n' "$1"; }
no(){ FAIL=$((FAIL+1)); printf '  ❌ %s\n' "$1"; }
chk(){ if [ "$1" = "0" ]; then ok "$2"; else no "$2"; fi; }
# 재지 못한 레인은 PASS 도 FAIL 도 아니다 — 이름을 대고 센다(안 잰 것 ≠ 0, CLAUDE.md §Instrument Calibration).
unm(){ UNM=$((UNM+1)); printf '  ⚪ UNMEASURED: %s\n' "$1"; }

# fresh sandbox — HUB must carry the real identity header (fh_hub_identity.sh reads it), and BE
# must be a real (if remote-less) git repo: sync-to-be.sh has no --no-git escape hatch, and a
# non-repo BE leaves `git add`/`git diff --cached` in an undefined state. fetch/pull/push against
# a missing remote fail silently (the script itself guards each with `2>/dev/null`), so a bare
# local init is sufficient and never reaches out to the network.
new_env(){
  ENV_DIR="$ROOT/$1"; rm -rf "$ENV_DIR"
  HUB="$ENV_DIR/hubx"; BEX="$ENV_DIR/be"
  mkdir -p "$HUB/tracks/_meta" "$BEX"
  printf '# forge-harness — Persistent Knowledge Hub\n' > "$HUB/CLAUDE.md"
  git -C "$BEX" init -q
  git -C "$BEX" config user.email "lane@test.local"
  git -C "$BEX" config user.name "lane-test"
}
run(){ HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID="${MID:-lanea}" bash "$SCRIPT" --quiet "$@"; }

echo "── L1 .substrate_versions is re-homed under substrate/\$MID, never left at the shared path ──"
new_env l1
printf 'claude=1.0\ncodex=2.0\n' > "$HUB/tracks/_meta/.substrate_versions"
printf 'ordinary\n' > "$HUB/tracks/_meta/normal.md"
MID=lanea run >/dev/null 2>&1
[ -f "$BEX/tracks-meta/normal.md" ]; chk $? "CONTROL: an ordinary file synced at all (run actually executed)"
[ -f "$BEX/tracks-meta/substrate/lanea" ]; chk $? "own substrate record landed machine-scoped"
[ "$(cat "$BEX/tracks-meta/substrate/lanea")" = "$(printf 'claude=1.0\ncodex=2.0')" ]; chk $? "content survived the re-home intact"
[ ! -f "$BEX/tracks-meta/.substrate_versions" ]; chk $? "shared unscoped copy retired, not left behind"

echo "── L2 a second machine's sync never overwrites the first's substrate record (pmh-dev#69 known-positive) ──"
new_env l2
printf 'claude=1.0\n' > "$HUB/tracks/_meta/.substrate_versions"
MID=lanea run >/dev/null 2>&1
[ -f "$BEX/tracks-meta/substrate/lanea" ]; chk $? "CONTROL: machine A's own record landed first"
printf 'claude=9.9-DIFFERENT\n' > "$HUB/tracks/_meta/.substrate_versions"
MID=laneb run >/dev/null 2>&1
[ "$(cat "$BEX/tracks-meta/substrate/lanea")" = "claude=1.0" ]; chk $? "machine A's record byte-unchanged after machine B's sync (the actual pmh-dev#69 collision, closed)"
[ "$(cat "$BEX/tracks-meta/substrate/laneb")" = "claude=9.9-DIFFERENT" ]; chk $? "machine B got its own distinct record"

echo "── L3 a PRE-FIX stale unscoped copy is reaped, not treated as a destination-newer conflict (pmh-dev#69 A1) ──"
new_env l3
# Wall-clock ordering, not touch -d (portability: BSD touch on macOS rejects GNU-style -d offsets —
# the exact class of bug this repo's own mktemp GNU/BSD incident already named). The hub's file must
# be written to its FINAL content BEFORE the companion's stale copy — writing to the hub file again
# afterward (even to the same content) re-stamps its mtime and can collapse the ordering back to the
# same second, silently defeating the fixture (measured while writing this lane: an earlier version
# rewrote the hub file a third time right before `run`, and the guard never tripped — not because
# the fix was unnecessary, but because the fixture no longer exercised it).
printf 'claude=fresh\n' > "$HUB/tracks/_meta/.substrate_versions"
mkdir -p "$BEX/tracks-meta"
sleep 2
printf 'stale-peer-content\n' > "$BEX/tracks-meta/.substrate_versions"
git -C "$BEX" add tracks-meta/.substrate_versions; git -C "$BEX" commit -q -m seed
[ "$BEX/tracks-meta/.substrate_versions" -nt "$HUB/tracks/_meta/.substrate_versions" ]
chk $? "CONTROL: the companion copy really is newer than the hub's (fixture ordering worked)"
out="$(MID=lanea run 2>&1)"
[ -f "$BEX/tracks-meta/substrate/lanea" ] && [ "$(cat "$BEX/tracks-meta/substrate/lanea")" = "claude=fresh" ]
chk $? "sync completed and re-homed correctly despite a stale, newer pre-fix shared copy (did not abort — pmh-dev#69 A1)"
printf '%s' "$out" | grep -qi 'refuse\|abort\|newer'; [ $? -ne 0 ]
chk $? "no destination-newer abort was printed for the reaped file"

echo "── L4 .close_stamps_<date> never leaves the hub at all (excluded, not machine-scoped — pmh-dev#69 A2) ──"
new_env l4
printf '2026-08-14T00:00:00Z\n' > "$HUB/tracks/_meta/.close_stamps_2026-08-14"
printf 'ordinary\n' > "$HUB/tracks/_meta/normal2.md"
MID=lanea run >/dev/null 2>&1
[ -f "$BEX/tracks-meta/normal2.md" ]; chk $? "CONTROL: an ordinary file synced (run actually executed)"
[ ! -f "$BEX/tracks-meta/.close_stamps_2026-08-14" ]; chk $? "close-stamp file never landed in the companion store at all"

echo "── L4b manifests/ · _index/ are re-home TARGETS, never mirrored as ordinary content (2026-09-03, Air node) ──"
# The return path never pulls a peer's tracks-meta/manifests/<MID>.yaml, but the forward path had no
# matching exclude: a hub holding tracks/_meta/manifests/<peer>.yaml pushed it path-for-path onto the
# peer's LIVE re-homed manifest and tripped the destination-newer abort on the other machine.
new_env l4b
mkdir -p "$HUB/tracks/_meta/manifests"
printf 'peer: stale-copy\n' > "$HUB/tracks/_meta/manifests/peerx.yaml"
printf -- '- date: 2026-09-03\n  change: own\n' > "$HUB/tracks/_meta/edit_manifest.yaml"
printf 'ordinary\n' > "$HUB/tracks/_meta/normal4b.md"
MID=lanea run >/dev/null 2>&1
[ -f "$BEX/tracks-meta/normal4b.md" ]; chk $? "CONTROL: an ordinary file synced (run actually executed)"
[ -f "$BEX/tracks-meta/manifests/lanea.yaml" ]; chk $? "CONTROL: own manifest still RE-HOMED to manifests/\$MID.yaml (the exclude did not kill the re-home)"
[ ! -f "$BEX/tracks-meta/manifests/peerx.yaml" ]; chk $? "a peer manifest copy under the hub's manifests/ never landed in the store (forward exclude)"

echo "── L4c 챔버의 vendor/ (서드파티 클론)는 동반 저장소로 안 간다 (2026-09-28) ──"
new_env l4c
mkdir -p "$HUB/tracks/_chamber/runx/slice/vendor/somepkg"
printf 'third-party\n' > "$HUB/tracks/_chamber/runx/slice/vendor/somepkg/index.js"
printf 'intent\n' > "$HUB/tracks/_chamber/runx/INTENT.md"
printf 'ordinary\n' > "$HUB/tracks/_meta/normal4c.md"
MID=lanea run >/dev/null 2>&1
[ -f "$BEX/tracks-meta/normal4c.md" ]; chk $? "CONTROL: an ordinary file synced (run actually executed)"
[ -f "$BEX/tracks-chamber/runx/INTENT.md" ]; chk $? "CONTROL: the chamber run's own record still synced (the exclude did not kill the chamber)"
[ ! -e "$BEX/tracks-chamber/runx/slice/vendor/somepkg/index.js" ]; chk $? "a vendor/ clone under the chamber never landed in the store"

echo "── L4d vendor/ 제외는 tar 폴백(rsync 없음)에서도 성립하고, 제외를 알린다 (cross-family 2026-09-28) ──"
new_env l4d
mkdir -p "$HUB/tracks/_chamber/runy/deep/er/vendor/pkg"
printf 'third-party\n' > "$HUB/tracks/_chamber/runy/deep/er/vendor/pkg/lib.js"
printf 'intent\n' > "$HUB/tracks/_chamber/runy/INTENT.md"
SHIM="$ENV_DIR/shim"; mkdir -p "$SHIM"
for d in $(printf '%s' "$PATH" | tr ':' ' '); do
  [ -d "$d" ] || continue
  for b in "$d"/*; do [ -e "$b" ] || continue; n="$(basename "$b")"; case "$n" in rsync) continue;; esac; [ -e "$SHIM/$n" ] || ln -s "$b" "$SHIM/$n" 2>/dev/null; done  # portability-noqa: the [ -e "$b" ] || continue guard is on this same line
done
PATH="$SHIM" command -v rsync >/dev/null 2>&1; [ $? -ne 0 ]; chk $? "CONTROL: rsync really is absent on the shimmed PATH (tar fallback will run)"
out="$(PATH="$SHIM" MID=lanea run 2>&1)"
[ -f "$BEX/tracks-chamber/runy/INTENT.md" ]; chk $? "CONTROL: tar fallback synced the chamber record"
[ ! -e "$BEX/tracks-chamber/runy/deep/er/vendor/pkg/lib.js" ]; chk $? "tar fallback: a nested vendor/ clone never landed"
printf '%s' "$out" | grep -q '제외(vendor/'; chk $? "the vendor/ exclusion is announced, not silent"

echo "── L4g experiment run trees (runs/*/work · runs/*/home) never reach the store; the run's record does (2026-10-23 · 10-24) ──"
# 2026-10-23 launchd sync pushed ~437k experiment work-tree files (work/ · work.hidden/ · repo/ added then, no lane);
# 2026-10-24 642 temp-HOME files followed (caches, a login-config copy, Keychains symlinks) → home/.
new_env l4g
mkdir -p "$HUB/tracks/_meta/exp/runs/r1/work/src" "$HUB/tracks/_meta/exp/runs/r1/home/Library/Caches/tool" "$HUB/tracks/_meta/exp/probe/home/cfg"
printf 'agent edit\n' > "$HUB/tracks/_meta/exp/runs/r1/work/src/a.py"
printf 'cache\n' > "$HUB/tracks/_meta/exp/runs/r1/home/Library/Caches/tool/c.json"
printf '{}\n' > "$HUB/tracks/_meta/exp/probe/home/cfg/.claude.json"
printf 'result\n' > "$HUB/tracks/_meta/exp/RESULTS.md"
printf '{"grade":"PASS"}\n' > "$HUB/tracks/_meta/exp/runs/r1/record.json"
MID=lanea run >/dev/null 2>&1
[ -f "$BEX/tracks-meta/exp/RESULTS.md" ]; chk $? "CONTROL: the experiment's results file synced (run actually executed)"
[ -f "$BEX/tracks-meta/exp/runs/r1/record.json" ]; chk $? "CONTROL: a run's own record next to work/ and home/ still synced (the excludes did not kill runs/)"
[ ! -e "$BEX/tracks-meta/exp/runs/r1/work/src/a.py" ]; chk $? "a run's work/ tree never landed in the store"
[ ! -e "$BEX/tracks-meta/exp/runs/r1/home/Library/Caches/tool/c.json" ]; chk $? "a run's temp home/ (caches) never landed in the store"
[ ! -e "$BEX/tracks-meta/exp/probe/home/cfg/.claude.json" ]; chk $? "a probe's temp home/ (login-config copy) never landed in the store"

echo "── L4h bulk intake: more than FH_SYNC_BULK_MAX added files commits nothing (rc=14) until excluded or FH_SYNC_BULK_OK=1 (2026-10-27) ──"
# Weekly audit 2026-10-27 Q1: name-level excludes leaked again under names they do not carry
# (claude200/out 16k+29k · p3_contract_ab/out_p7 24k). The guard counts instead of naming.
new_env l4h
mkdir -p "$HUB/tracks/_meta/exp9/out/run1"
for i in 1 2 3 4 5 6 7 8; do printf 'x\n' > "$HUB/tracks/_meta/exp9/out/run1/f$i.txt"; done
printf 'note\n' > "$HUB/tracks/_meta/exp9/NOTE.md"
out="$(FH_SYNC_BULK_MAX=5 MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 14 ]; chk $? "9 added files over a limit of 5 → rc=14 (got $rc)"
[ "$(git -C "$BEX" log --oneline 2>/dev/null | grep -c .)" -eq 0 ]; chk $? "nothing was committed on the refusal"
[ -z "$(git -C "$BEX" diff --cached --name-only)" ]; chk $? "the refusal un-staged every file it counted (nothing of the intake left staged)"
printf '%s' "$out" | grep -q 'tracks-meta/exp9/out'; chk $? "the refusal names the largest new directory"
printf 'later\n' > "$HUB/tracks/_meta/exp9/LATER.md"
out="$(FH_SYNC_BULK_MAX=5 MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 14 ]; chk $? "the next sync with anything to commit refuses again (the mirrored files are still there) — got $rc"
[ -f "$HUB/tracks/_meta/logs/.sync_bulk_refused" ] && grep -q "$(printf '\t')10$(printf '\t')5$(printf '\t')" "$HUB/tracks/_meta/logs/.sync_bulk_refused" && [ "$(cut -f4 "$HUB/tracks/_meta/logs/.sync_bulk_refused")" = "$(cd "$BEX" && pwd -P)" ]
chk $? "the refusal leaves a marker (time · 10 added · limit 5 · this store) for the next session start"
LOAD="$(dirname "$SCRIPT")/fh_session_load.sh"
sl="$(printf '{"source":"startup"}' | HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" bash "$LOAD" 2>&1)"
printf '%s' "$sl" | grep -q '동기화가 멈춰 있다'; chk $? "session start prints the stopped-sync warning while the marker is there"
FH_SYNC_BULK_OK=1 FH_SYNC_BULK_MAX=5 MID=lanea run >/dev/null 2>&1; rc=$?
[ ! -e "$HUB/tracks/_meta/logs/.sync_bulk_refused" ]; chk $? "a committed sync clears the marker"
sl="$(printf '{"source":"startup"}' | HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" bash "$LOAD" 2>&1)"
printf '%s' "$sl" | grep -q '동기화가 멈춰 있다'; [ $? -ne 0 ]; chk $? "CONTROL: no warning once the marker is gone (the session-start run itself executed: $(printf '%s' "$sl" | grep -c .) lines)"
[ "$rc" -eq 0 ] && [ -f "$BEX/tracks-meta/exp9/out/run1/f8.txt" ] && git -C "$BEX" ls-files --error-unmatch tracks-meta/exp9/out/run1/f8.txt >/dev/null 2>&1
chk $? "FH_SYNC_BULK_OK=1 commits the same volume once (rc=$rc)"
new_env l4h3
printf 'base\n' > "$BEX/hand.txt"; git -C "$BEX" add hand.txt; git -C "$BEX" commit -qm base
printf 'hand edit\n' > "$BEX/hand.txt"; git -C "$BEX" add hand.txt
mkdir -p "$HUB/tracks/_meta/exp9/out"
for i in 1 2 3 4 5 6 7 8; do printf 'x\n' > "$HUB/tracks/_meta/exp9/out/f$i.txt"; done
FH_SYNC_BULK_MAX=5 MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 14 ] && [ "$(git -C "$BEX" diff --cached --name-only | grep -cx hand.txt)" -ge 1 ]
chk $? "a hand edit already staged in the store survives the refusal (rc=$rc; only the counted adds are un-staged)"
new_env l4h4
mkdir -p "$HUB/tracks/_meta/exp9/out"
i=0; while [ $i -lt 3001 ]; do mkdir -p "$HUB/tracks/_meta/exp9/out/d$i"; printf 'x\n' > "$HUB/tracks/_meta/exp9/out/d$i/f.txt"; i=$((i+1)); done
out="$(FH_SYNC_BULK_MAX=99999999999999999999 MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 14 ]; chk $? "an overflowing FH_SYNC_BULK_MAX falls back to 3000 and 3001 adds in 3001 dirs still refuse with rc=14, not 141 (got $rc)"
printf '%s' "$out" | grep -q 'integer expression'; [ $? -ne 0 ]; chk $? "no 'integer expression expected' from the limit comparison"
new_env l4h5
mkdir -p "$HUB/tracks/_meta/exp9/out"
for i in 1 2 3 4 5 6 7 8; do printf 'x\n' > "$HUB/tracks/_meta/exp9/out/f$i.txt"; done
FH_SYNC_BULK_MAX=5 MID=lanea run >/dev/null 2>&1
[ -f "$HUB/tracks/_meta/logs/.sync_bulk_refused" ]; chk $? "CONTROL: recovery lane starts from a refusal marker"
rm -rf "$HUB/tracks/_meta/exp9/out" "$BEX/tracks-meta/exp9/out"
FH_SYNC_BULK_MAX=5 MID=lanea run >/dev/null 2>&1; rc=$?
[ ! -e "$HUB/tracks/_meta/logs/.sync_bulk_refused" ]; chk $? "recovery with nothing to commit (leak removed) still clears the marker (rc=$rc)"
printf '2026-01-01 00:00\t9999\t3000\t/somewhere/else/store\n' > "$HUB/tracks/_meta/logs/.sync_bulk_refused"
sl="$(printf '{"source":"startup"}' | HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" bash "$(dirname "$SCRIPT")/fh_session_load.sh" 2>&1)"
printf '%s' "$sl" | grep -q '동기화가 멈춰 있다'; [ $? -ne 0 ]; chk $? "a marker for ANOTHER store does not warn about this one"
MID=lanea run >/dev/null 2>&1
[ -f "$HUB/tracks/_meta/logs/.sync_bulk_refused" ]; chk $? "…and a sync to this store does not clear another store's marker"
new_env l4h2
mkdir -p "$HUB/tracks/_meta/exp9"
for i in 1 2 3; do printf 'x\n' > "$HUB/tracks/_meta/exp9/f$i.md"; done
FH_SYNC_BULK_MAX=5 MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ] && git -C "$BEX" ls-files --error-unmatch tracks-meta/exp9/f3.md >/dev/null 2>&1
chk $? "CONTROL: 3 added files under the limit of 5 commit as usual (rc=$rc)"

echo "── L4e compaction session markers (.pending · .pending_* · .last_payload) never leave the hub; seals do (2026-10-03) ──"
# fh_signal_2026-09-30_compaction-digest-stale: a legacy `.pending` mirrored into the store became a
# tracked file, survived the digest's own consume-and-delete, and was restored by the return path —
# an 08-08 seal of another session was injected into three later sessions.
new_env l4e
mkdir -p "$HUB/tracks/_meta/compaction"
printf '/x/seal_old.md\n' > "$HUB/tracks/_meta/compaction/.pending"
printf '/x/seal_s.md\ts\t1\n' > "$HUB/tracks/_meta/compaction/.pending_abc-123"
printf '{}\n' > "$HUB/tracks/_meta/compaction/.last_payload"
printf '# seal\n' > "$HUB/tracks/_meta/compaction/seal_abc_20261003-000000.md"
MID=lanea run >/dev/null 2>&1
[ -f "$BEX/tracks-meta/compaction/seal_abc_20261003-000000.md" ]; chk $? "CONTROL: the seal body (a record) synced (run actually executed)"
[ ! -e "$BEX/tracks-meta/compaction/.pending" ]; chk $? "legacy .pending never landed in the companion store"
[ ! -e "$BEX/tracks-meta/compaction/.pending_abc-123" ]; chk $? "per-session .pending_<id> never landed"
[ ! -e "$BEX/tracks-meta/compaction/.last_payload" ]; chk $? ".last_payload never landed"

echo "── L4f a broken exclusion list refuses BEFORE anything is written — rc=13, not 10 (2026-10-03) ──"
# 13, not 10: the Stop hook stamps rc 10 ("not my hub") as a quiet success, so a broken list on 10
# would never alarm. Run on COPIES of the scripts with a hand-written data file (the production
# loader is never asked to grade itself). --init arm: refusal must precede store creation.
_l4f(){   # $1 = case id, $2 = data-file body ('' = no data file) → sets L4F_RC
  L4F_SD="$ROOT/l4fscr_$1"; mkdir -p "$L4F_SD"
  cp "$SCRIPT" "$L4F_SD/sync-to-be.sh"
  cp "$(dirname "$SCRIPT")/fh_hub_identity.sh" "$(dirname "$SCRIPT")/sync_excludes_lib.sh" "$L4F_SD/"
  [ -n "$2" ] && printf '%s' "$2" > "$L4F_SD/sync_excludes.txt"
  new_env "l4f_$1"
  printf 'ordinary\n' > "$HUB/tracks/_meta/l4f.md"
  HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea bash "$L4F_SD/sync-to-be.sh" --quiet >/dev/null 2>&1
  L4F_RC=$?
}
_l4f A $'.pending\nlogs/\n'
[ "$L4F_RC" = "0" ] && [ -f "$BEX/tracks-meta/l4f.md" ]; chk $? "CONTROL: a valid copied data file mirrors normally (rc=$L4F_RC)"
_l4f B $'.pending\nsub/secret.key\n'
[ "$L4F_RC" = "13" ]; chk $? "invalid line → rc=13 (got rc=$L4F_RC)"
[ ! -e "$BEX/tracks-meta/l4f.md" ]; chk $? "invalid line → nothing mirrored"
_l4f C ''
[ "$L4F_RC" = "13" ] && [ ! -e "$BEX/tracks-meta/l4f.md" ]; chk $? "data file absent → rc=13 and nothing mirrored (got rc=$L4F_RC)"
_l4f D $'# comments only\n\n'
[ "$L4F_RC" = "13" ] && [ ! -e "$BEX/tracks-meta/l4f.md" ]; chk $? "empty list → rc=13 and nothing mirrored (got rc=$L4F_RC)"
# --init: the store does not exist yet; a broken list must not create it.
L4F_SD="$ROOT/l4fscr_E"; mkdir -p "$L4F_SD"
cp "$SCRIPT" "$L4F_SD/sync-to-be.sh"; cp "$(dirname "$SCRIPT")/fh_hub_identity.sh" "$(dirname "$SCRIPT")/sync_excludes_lib.sh" "$L4F_SD/"
printf 'bad entry\n' > "$L4F_SD/sync_excludes.txt"
new_env l4f_E; rm -rf "$BEX"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea bash "$L4F_SD/sync-to-be.sh" --quiet --init >/dev/null 2>&1; rc=$?
[ "$rc" = "13" ] && [ ! -e "$BEX" ]; chk $? "--init with a broken list → rc=13 and the store is NOT created (got rc=$rc)"

echo "── L5 destination-newer abort CITES the return path and drops the false single-cause claim (2026-08-20) ──"
# The old message asserted one cause ("it was edited in the MIRROR") and offered only
# SYNC_OVERWRITE_OK=1 — measured 0/4 correct on the air node, where all four hits were a PEER NODE's
# forward sync. Overriding there would have destroyed the peer's newer work. These lanes assert the
# message names both causes and routes to sync-from-be.sh, at BOTH guard sites.
new_env l5
mkdir -p "$HUB/scripts"; printf '#!/usr/bin/env bash\n' > "$HUB/scripts/sync-from-be.sh"
printf 'hub-v1\n' > "$HUB/tracks/_meta/card.md"
MID=lanea run >/dev/null 2>&1
[ -f "$BEX/tracks-meta/card.md" ]; chk $? "CONTROL: first sync landed the file (fixture is live)"
out_clean="$(MID=lanea run 2>&1)"
printf '%s' "$out_clean" | grep -q 'SYNC ABORTED'; [ $? -ne 0 ]
chk $? "KNOWN-NEGATIVE: an unchanged re-sync prints no abort (the lane can fail)"
sleep 2
printf 'peer-node-added-this\n' >> "$BEX/tracks-meta/card.md"
[ "$BEX/tracks-meta/card.md" -nt "$HUB/tracks/_meta/card.md" ]
chk $? "CONTROL: companion copy really is newer + divergent (fixture ordering worked)"
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -ne 0 ]; chk $? "KNOWN-POSITIVE: the guard still aborts (fail-closed preserved)"
printf '%s' "$out" | grep -q 'sync-from-be.sh" --dry-run'
chk $? "the abort CITES the return path with the exact (quoted) command to run"
printf '%s' "$out" | grep -q 'ANOTHER NODE advanced'
chk $? "cause ⓐ (peer node advanced) is named, not just the mirror-edit cause"
printf '%s' "$out" | grep -q 'EDITED IN PLACE'
chk $? "cause ⓑ (mirror edited in place) is still named"
printf '%s' "$out" | grep -q 'means it was edited in the'; [ $? -ne 0 ]
chk $? "the retired single-cause assertion is GONE (0/4 correct when measured)"
printf '%s' "$out" | grep -q 'NOT the fix'
chk $? "SYNC_OVERWRITE_OK=1 is marked as not-the-fix for the peer-node case"
printf '%s' "$out" | grep -q 'COUNTED AND NOT LISTED'
chk $? "the message warns that the return path's 'clean' set is silent (the 2026-08-20 misread)"
printf '%s' "$out" | grep -q "the 'clean' set"
chk $? "that warning is literal text, not a swallowed command substitution (backtick trap)"
printf '%s' "$out" | grep -q 'bash "'
chk $? "the printed command QUOTES the path (survives a hub dir containing spaces — codex MED)"
printf '%s' "$out" | grep -q 'NOT provenance'
chk $? "the message states the guard tests newer+divergent, not provenance (codex LOW/MED overclaim)"

echo "── L6 the file-level guard: SAME message, DIFFERENT remedy (its only file is unpullable) ──"
new_env l6
mkdir -p "$HUB/scripts"; printf '#!/usr/bin/env bash\n' > "$HUB/scripts/sync-from-be.sh"
printf 'ordinary\n' > "$HUB/tracks/_meta/normal.md"
printf 'binding-v1\n' > "$HUB/CLAUDE.local.md"
MID=lanea run >/dev/null 2>&1
# Resolved by search, not by a literal subdirectory name: the destination is an operator-private
# companion-store layout, and hard-coding it would both leak that name onto the public surface and
# break the lane on any other operator's layout.
[ -n "$(find "$BEX" -name CLAUDE.local.md 2>/dev/null)" ]
chk $? "CONTROL: CLAUDE.local.md went through the file-level path at all"
lf="$(find "$BEX" -name CLAUDE.local.md | sed -n 1p)"
sleep 2
printf 'peer-edit\n' >> "$lf"
out="$(MID=lanea run 2>&1)"
printf '%s' "$out" | grep -q 'SYNC ABORTED'
chk $? "KNOWN-POSITIVE: the file-level guard aborts"
printf '%s' "$out" | grep -q 'does NOT cover this file'
chk $? "the file-level abort declares the return path does NOT cover CLAUDE.local.md (codex HIGH, 2026-08-20)"
printf '%s' "$out" | grep -q 'reconcile by hand'
chk $? "it hands over a remedy that actually exists for this file (manual reconcile)"
printf '%s' "$out" | grep -q 'sync-from-be.sh" --dry-run'; [ $? -ne 0 ]
chk $? "it does NOT cite the return path here — sync-from-be.sh refuses this file by name"

echo "── L7 a missing return path is declared missing, never cited as a live remedy ──"
new_env l7
printf 'hub-v1\n' > "$HUB/tracks/_meta/card.md"
MID=lanea run >/dev/null 2>&1
sleep 2
printf 'peer\n' >> "$BEX/tracks-meta/card.md"
[ ! -f "$HUB/scripts/sync-from-be.sh" ]; chk $? "CONTROL: the return path really is absent in this fixture"
out="$(MID=lanea run 2>&1)"
printf '%s' "$out" | grep -q 'NOT PRESENT'
chk $? "the abort says the return path is NOT PRESENT instead of printing a dead pointer"
printf '%s' "$out" | grep -q -- '--dry-run'; [ $? -ne 0 ]
chk $? "it does NOT hand out a --dry-run command that cannot run here"

# ══ A · destination guard — fail-closed (fh_signal_2026-09-05_sync-guard-failopen-and-alarm-fatigue ⓐ) ══
# The probe that found the defect was "rc=0 AND 15 MB appeared at a path that did not exist". So every
# lane below checks the FILESYSTEM, not only the exit code — an rc alone would have passed the old code
# too (it exited 0) and would pass a future regression that refuses *after* writing.
count_files(){ [ -e "$1" ] && find "$1" -type f 2>/dev/null | wc -l | tr -d ' ' || echo 0; }

echo "── A1 a NON-EXISTENT destination is refused (rc=12) and NOTHING is created ──"
new_env a1
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
BEX="$ENV_DIR/does-not-exist/companion"
[ ! -e "$BEX" ]; chk $? "CONTROL: destination really is absent before the run"
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 12 ]; chk $? "KNOWN-NEGATIVE: refused with rc=12 (got $rc)"
[ ! -e "$BEX" ]; chk $? "destination path still does not exist after the run (mkdir -p did NOT fire)"
[ "$(count_files "$ENV_DIR/does-not-exist")" = "0" ]; chk $? "0 files anywhere under the absent parent (the 15 MB probe, closed)"
printf '%s' "$out" | grep -q 'REFUSED (rc=12)'; chk $? "the refusal names its code"
printf '%s' "$out" | grep -q -- '--init'; chk $? "the remedy for a genuinely new store (--init) is printed"
printf '%s' "$out" | grep -qi 'typo'; chk $? "the message suspects a typo first (the measured failure mode)"

echo "── A2 an EXISTING directory that is not a git work tree is refused (rc=12), contents unchanged ──"
new_env a2
BEX="$ENV_DIR/plain-dir"; mkdir -p "$BEX"; printf 'pre-existing\n' > "$BEX/keep.txt"
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
before="$(count_files "$BEX")"
[ "$before" = "1" ]; chk $? "CONTROL: fixture holds exactly 1 file before the run"
MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 12 ]; chk $? "KNOWN-NEGATIVE: non-git directory refused with rc=12 (got $rc)"
[ "$(count_files "$BEX")" = "$before" ]; chk $? "file count unchanged ($before → $(count_files "$BEX")) — nothing mirrored, no lock dir left"
[ ! -d "$BEX/.git" ]; chk $? "no git repo was created implicitly"

echo "── A3 --init creates the store EXPLICITLY (mkdir + git init, logged) and then syncs ──"
new_env a3
BEX="$ENV_DIR/fresh/companion"; mkdir -p "$ENV_DIR/fresh"   # parent EXISTS — --init creates exactly one leaf level
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
[ ! -e "$BEX" ]; chk $? "CONTROL: destination absent before --init"
# CI 2026-09-05: the runner had no committer identity and the FIRST commit of the just-created store died with
# rc=128 (mirror already done). user.useConfigOnly makes that condition deterministic on every machine, so this
# lane asserts the script's own repo-local fallback identity, not the host's auto-detection.
out="$(GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.useConfigOnly GIT_CONFIG_VALUE_0=true MID=lanea run --init 2>&1)"; rc=$?
[ "$rc" -eq 0 ]; chk $? "--init run completes rc=0 (got $rc)"
[ "$(git -C "$BEX" log --oneline 2>/dev/null | grep -c .)" -ge 1 ]; chk $? "…and the new store's FIRST commit exists (no host identity: the script's repo-local fallback was used)"
[ "$(git -C "$BEX" rev-parse --is-inside-work-tree 2>/dev/null)" = "true" ]; chk $? "destination is now a git work tree"
[ -f "$BEX/tracks-meta/secret_card.md" ]; chk $? "and the sync actually proceeded after creation"
printf '%s' "$out" | grep -q -- '--init: created companion store at'; chk $? "creation is LOGGED with what and where (not silent)"

echo "── A4 an existing git work tree passes the guard unchanged (the ordinary path — regression control) ──"
new_env a4
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ]; chk $? "KNOWN-POSITIVE: ordinary git-worktree destination still syncs rc=0 (got $rc)"
[ -f "$BEX/tracks-meta/secret_card.md" ]; chk $? "file landed — the guard did not over-block the valid case"

# ══ B · destination-newer: recoverable vs wall (ⓑ) ══
# HUB_DIR is a temp hub, so `rp="$FH/scripts/sync-from-be.sh"` resolves to a FAKE return path that
# prints a CONTROLLED COUNT line — the exact line the real script prints — and nothing else.
fake_rp(){ # $1 = body of the fake sync-from-be.sh
  mkdir -p "$HUB/scripts"; printf '#!/usr/bin/env bash\n%s\n' "$1" > "$HUB/scripts/sync-from-be.sh"
}
seed_newer(){ # first sync, then make the companion copy newer + divergent
  printf 'hub-v1\n' > "$HUB/tracks/_meta/card.md"
  MID=lanea run >/dev/null 2>&1
  [ -f "$BEX/tracks-meta/card.md" ]; chk $? "CONTROL: first sync landed the file (fixture is live)"
  sleep 2
  printf 'peer-node-added-this\n' >> "$BEX/tracks-meta/card.md"
  [ "$BEX/tracks-meta/card.md" -nt "$HUB/tracks/_meta/card.md" ]; chk $? "CONTROL: companion copy is newer + divergent"
}

echo "── B1 destination newer AND review>0 → the red wall stays (rc=1) — KNOWN-POSITIVE for the wall ──"
new_env b1
fake_rp 'echo "[sync-from-be] (dry-run) pulled 4 file(s) companion → hub  (clean 3 · review 1)"; exit 0'
seed_newer
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 1 ]; chk $? "rc=1 (got $rc)"
printf '%s' "$out" | grep -q 'SYNC ABORTED'; chk $? "the wall is printed when the return path cannot cover everything"
printf '%s' "$out" | grep -q 'recoverable, not an error wall'; [ $? -ne 0 ]; chk $? "the soft notice is NOT printed here"

echo "── B2 destination newer AND review==0 → 3-line notice instead of the wall, rc=2, nothing recovered ──"
new_env b2
fake_rp 'echo "[sync-from-be] (dry-run) pulled 3 file(s) companion → hub  (clean 3 · review 0)"; exit 0'
seed_newer
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 2 ]; chk $? "rc=2 (got $rc)"
printf '%s' "$out" | grep -q 'SYNC ABORTED'; [ $? -ne 0 ]; chk $? "the red wall is NOT printed"
printf '%s' "$out" | grep -q 'another node advanced'; chk $? "the notice names the cause (peer ahead, recoverable)"
printf '%s' "$out" | grep -q 'pulled 3 · review 0'; chk $? "the notice cites the parsed COUNT (N=3, review 0)"
printf '%s' "$out" | grep -q 'sync-from-be.sh"'; chk $? "the notice hands over the return-path command (quoted)"
[ "$(cat "$HUB/tracks/_meta/card.md")" = "hub-v1" ]; chk $? "hub file UNCHANGED — no automatic recovery happened"
grep -q 'peer-node-added-this' "$BEX/tracks-meta/card.md"; chk $? "companion copy UNCHANGED — the stale hub did not overwrite it"

echo "── B3 dry-run fails or prints no COUNT line → the wall stays (fail-closed) ──"
new_env b3
fake_rp 'echo "[sync-from-be] something unrelated"; exit 1'
seed_newer
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 1 ]; chk $? "dry-run rc≠0 → wall, rc=1 (got $rc)"
printf '%s' "$out" | grep -q 'SYNC ABORTED'; chk $? "wall printed"
printf '%s' "$out" | grep -q 'something unrelated'; [ $? -ne 0 ]; chk $? "the dry-run's own output did NOT leak into ours (captured)"
new_env b3b
fake_rp 'echo "[sync-from-be] hub is current with the companion store — nothing to pull"; exit 0'
seed_newer
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 1 ]; chk $? "dry-run rc=0 but NO COUNT line → wall, rc=1 (parse failure is not recovery) (got $rc)"
printf '%s' "$out" | grep -q 'SYNC ABORTED'; chk $? "wall printed"

# ══ B8 · codex R2 — root identity · physical paths · atomic --init · COUNT anchoring · timeout ══
echo "── B8a destination = a SUBDIRECTORY of another repo → rc=12, that repo untouched ──"
new_env b8a
OTHER="$ENV_DIR/other-repo"; mkdir -p "$OTHER/docs"; git -C "$OTHER" init -q; printf 'theirs\n' > "$OTHER/docs/readme.md"
BEX="$OTHER/docs"; before="$(count_files "$OTHER")"
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 12 ]; chk $? "KNOWN-NEGATIVE: inside-a-worktree-but-not-its-root is refused rc=12 (got $rc) — the R1 hole"
[ "$(count_files "$OTHER")" = "$before" ]; chk $? "the foreign repo's file count is unchanged ($before)"
printf '%s' "$out" | grep -q 'SUBDIRECTORY of another repository'; chk $? "the reason names the foreign-repo case"

echo "── B8b destination = \$FH/subdir → rc=4 (self-hub), decided BEFORE the rc=12 guard ──"
new_env b8b
mkdir -p "$HUB/companion"; git -C "$HUB" init -q
BEX="$HUB/companion"
MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 4 ]; chk $? "a store inside the hub exits 4, not 12 (got $rc) — the operator reads the self-hub remedy"

echo "── B8c destination = SYMLINK whose target is inside another repo → rc=12, log shows the REAL path ──"
new_env b8c
OTHER="$ENV_DIR/other-repo"; mkdir -p "$OTHER/inner"; git -C "$OTHER" init -q
ln -s "$OTHER/inner" "$ENV_DIR/harmless-looking"
BEX="$ENV_DIR/harmless-looking"; before="$(count_files "$OTHER")"
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 12 ]; chk $? "symlink into a foreign repo is refused rc=12 (got $rc)"
printf '%s' "$out" | grep -q "harmless-looking → .*other-repo/inner"; chk $? "the refusal logs requested → resolved path"
[ "$(count_files "$OTHER")" = "$before" ]; chk $? "nothing written through the symlink"

echo "── B8d destination = BARE repo → rc=12 ──"
new_env b8d
BEX="$ENV_DIR/bare.git"; git init -q --bare "$BEX"; before="$(count_files "$BEX")"
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 12 ]; chk $? "bare repo refused rc=12 (got $rc)"
printf '%s' "$out" | grep -q 'BARE repository'; chk $? "reason names the bare case"
[ "$(count_files "$BEX")" = "$before" ]; chk $? "bare repo untouched"

echo "── B8e destination = a work tree ROOT reached via symlink → passes (physical comparison, not string) ──"
new_env b8e
ln -s "$BEX" "$ENV_DIR/be-link"; REAL="$BEX"; BEX="$ENV_DIR/be-link"
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ]; chk $? "KNOWN-POSITIVE: a symlink TO a work tree root still passes rc=0 (got $rc) — no over-block"
[ -f "$REAL/tracks-meta/secret_card.md" ]; chk $? "file landed in the real root"

echo "── B8f --init with a MISSING parent → rc=12 and zero trace ──"
new_env b8f
BEX="$ENV_DIR/no-such-parent/companion"
out="$(MID=lanea run --init 2>&1)"; rc=$?
[ "$rc" -eq 12 ]; chk $? "--init without an existing parent is refused rc=12 (got $rc), not mkdir -p'd"
[ ! -e "$ENV_DIR/no-such-parent" ]; chk $? "the parent chain was NOT created (zero trace)"
printf '%s' "$out" | grep -q 'EXISTING, writable parent'; chk $? "the remedy says to create the parent first"

echo "── B8g --init inside another repo's subdirectory → rc=12, no nested .git created ──"
new_env b8g
OTHER="$ENV_DIR/other-repo"; mkdir -p "$OTHER/sub"; git -C "$OTHER" init -q
BEX="$OTHER/sub"
MID=lanea run --init >/dev/null 2>&1; rc=$?
[ "$rc" -eq 12 ]; chk $? "--init does not git-init inside a foreign work tree (rc=$rc)"
[ ! -e "$OTHER/sub/.git" ]; chk $? "no nested repository was created"

echo "── B8h COUNT line appears TWICE → parse failure → wall (fail-closed), not rc=2 ──"
new_env b8h
fake_rp 'echo "[sync-from-be] (dry-run) pulled 3 file(s) companion → hub  (clean 3 · review 0)"; echo "[sync-from-be] (dry-run) pulled 3 file(s) companion → hub  (clean 3 · review 0)"; exit 0'
seed_newer
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 1 ]; chk $? "two COUNT lines → wall rc=1 (got $rc)"
printf '%s' "$out" | grep -q 'SYNC ABORTED'; chk $? "wall printed"

echo "── B8i a stderr diagnostic that MENTIONS 'review 0' is not mistaken for the COUNT line ──"
new_env b8i
# The diagnostic below CONTAINS the whole COUNT phrase (with a "hint:" prefix) and there is NO real
# COUNT line — a substring anchor would accept it and grade the run recoverable; the full-line anchor
# must not. This is the fixture that distinguishes "anchored" from "contains".
fake_rp 'echo "[sync-from-be] hint: last run pulled 3 file(s) companion → hub  (clean 3 · review 0)" >&2; echo "[sync-from-be] hub is current with the companion store — nothing to pull"; exit 0'
seed_newer
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 1 ]; chk $? "a prefixed look-alike line is NOT the COUNT line → wall rc=1 (got $rc)"
printf '%s' "$out" | grep -q 'SYNC ABORTED'; chk $? "wall printed"
new_env b8i2
fake_rp 'echo "[sync-from-be] warning: peer said review 0 earlier, ignore" >&2; echo "[sync-from-be] (dry-run) pulled 2 file(s) companion → hub  (clean 1 · review 1)"; exit 0'
seed_newer
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 1 ]; chk $? "real COUNT says review 1 → wall rc=1 despite a 'review 0' diagnostic (got $rc)"

echo "── B8j no timeout/gtimeout on PATH → grade split skipped, wall kept (unmeasured ≠ safe) ──"
new_env b8j
SHIM="$ENV_DIR/shim"; mkdir -p "$SHIM"
for d in $(printf '%s' "$PATH" | tr ':' ' '); do
  [ -d "$d" ] || continue
  for b in "$d"/*; do [ -e "$b" ] || continue; n="$(basename "$b")"; case "$n" in timeout|gtimeout) continue;; esac; [ -e "$SHIM/$n" ] || ln -s "$b" "$SHIM/$n" 2>/dev/null; done  # portability-noqa: the [ -e "$b" ] || continue guard is on this same line
done
PATH="$SHIM" command -v timeout >/dev/null 2>&1; [ $? -ne 0 ]; chk $? "CONTROL: timeout really is absent on the shimmed PATH"
PATH="$SHIM" command -v git >/dev/null 2>&1; chk $? "CONTROL: git still resolves on the shimmed PATH (shim is live)"
fake_rp 'echo "[sync-from-be] (dry-run) pulled 3 file(s) companion → hub  (clean 3 · review 0)"; exit 0'
seed_newer
out="$(PATH="$SHIM" MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 1 ]; chk $? "review 0 but no timeout binary → wall rc=1 (got $rc)"
printf '%s' "$out" | grep -q 'no timeout/gtimeout'; chk $? "the skip is announced, not silent"
printf '%s' "$out" | grep -q 'SYNC ABORTED'; chk $? "wall printed"

# ══ B8k~B8o · codex R3 (2026-09-05) — old-git fail-closed · physical default BE · nested-repo decision · symlink retarget (S1) · mid-run .git loss (B6) ══
# B8n/B8o inject a state change BETWEEN validation and mirror deterministically: the lane HOLDS the sync
# lock, starts the script (which validates, then polls the lock every 1s), waits for its "destination:"
# line (printed right before the lock loop), mutates the world, then releases the lock. No sleep-and-hope.
wait_for_line(){ # $1 = file  $2 = pattern  → 0 when seen within ~20s
  local i=0; while [ "$i" -lt 40 ]; do grep -q "$2" "$1" 2>/dev/null && return 0; sleep 0.5; i=$((i+1)); done; return 1
}
run_loud(){ HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID="${MID:-lanea}" bash "$SCRIPT" "$@"; }   # no --quiet: the lane reads the destination line

echo "── B8k a git that cannot answer --show-superproject-working-tree → rc=12 fail-closed with the REAL reason ──"
new_env b8k
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
SHIM="$ENV_DIR/shim"; mkdir -p "$SHIM"
REAL_GIT="$(command -v git)"
# variant 1: an old git ERRORS on the option (what `|| true` used to swallow as "no superproject")
{ printf '#!/usr/bin/env bash\n'
  printf 'for a in "$@"; do case "$a" in --show-superproject-working-tree) echo "error: unknown option" >&2; exit 129;; esac; done\n'
  printf 'exec "%s" "$@"\n' "$REAL_GIT"; } > "$SHIM/git"
chmod +x "$SHIM/git"
out="$(PATH="$SHIM:$PATH" MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 12 ]; chk $? "old git (errors on the option) → rc=12 (got $rc)"
printf '%s' "$out" | grep -q 'could not answer --show-superproject-working-tree'; chk $? "the reason names the git capability gap, not a phantom submodule"
[ ! -e "$BEX/tracks-meta" ]; chk $? "nothing was mirrored before the refusal"
# variant 2: an old git ECHOES the unknown option back with rc=0 (what rev-parse actually does)
{ printf '#!/usr/bin/env bash\n'
  printf 'for a in "$@"; do case "$a" in --show-superproject-working-tree) echo "--show-superproject-working-tree"; exit 0;; esac; done\n'
  printf 'exec "%s" "$@"\n' "$REAL_GIT"; } > "$SHIM/git"
out="$(PATH="$SHIM:$PATH" MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 12 ]; chk $? "old git (echoes the option back, rc=0) → rc=12 (got $rc)"
printf '%s' "$out" | grep -q 'echoed --show-superproject-working-tree back'; chk $? "the echo-back is named as such, not reported as 'a SUBMODULE of --show-…'"
MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ]; chk $? "CONTROL: real git, same fixture → rc=0 (got $rc) — the shim, not the fixture, caused the refusals"

echo "── B8l symlinked HUB_DIR, BE_DIR unset → the default store is the PHYSICAL hub's sibling, and the commit lands THERE ──"
new_env b8l
mkdir -p "$ENV_DIR/real" "$ENV_DIR/link"
mv "$HUB" "$ENV_DIR/real/hubx"; HUB="$ENV_DIR/real/hubx"
ln -s "$ENV_DIR/real/hubx" "$ENV_DIR/link/hubx"
for d in "$ENV_DIR/real/fh-be" "$ENV_DIR/link/fh-be"; do   # physical sibling + logical decoy — BOTH valid repo roots
  mkdir -p "$d"; git -C "$d" init -q; git -C "$d" config user.email "lane@test.local"; git -C "$d" config user.name "lane-test"
done
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
[ -L "$ENV_DIR/link/hubx" ] && [ -d "$ENV_DIR/link/hubx/tracks/_meta" ]; chk $? "CONTROL: the symlinked hub resolves and carries the fixture"
out="$(HOME="$ENV_DIR/home" HUB_DIR="$ENV_DIR/link/hubx" FH_MACHINE_ID=lanea bash "$SCRIPT" 2>&1)"; rc=$?
[ "$rc" -eq 0 ]; chk $? "run through the symlinked HUB_DIR completed rc=0 (got $rc)"
REAL_BE_PHYS="$(cd -P "$ENV_DIR/real/fh-be" && pwd -P)"   # mktemp dirs can themselves sit under a symlink (/var → /private/var on macOS)
printf '%s' "$out" | grep -qF "→ $REAL_BE_PHYS (git work tree root)"; chk $? "the destination line resolves to the PHYSICAL sibling"
[ -f "$ENV_DIR/real/fh-be/tracks-meta/secret_card.md" ]; chk $? "the file landed in the PHYSICAL sibling"
[ "$(git -C "$ENV_DIR/real/fh-be" log --oneline 2>/dev/null | grep -c .)" -ge 1 ]; chk $? "…and was COMMITTED there (a logical-path cd would have committed in the decoy instead)"
[ ! -e "$ENV_DIR/link/fh-be/tracks-meta" ] && [ "$(git -C "$ENV_DIR/link/fh-be" log --oneline 2>/dev/null | grep -c .)" -eq 0 ]; chk $? "the logical decoy sibling got neither files nor commits"

echo "── B8m an INDEPENDENT repo whose root sits inside another repo's tree is ACCEPTED (R3 A4 declined — decision pinned); the same path without its own .git is refused ──"
new_env b8m
OUTER="$ENV_DIR/outer"; mkdir -p "$OUTER"; git -C "$OUTER" init -q
BEX="$OUTER/companion"; mkdir -p "$BEX"
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 12 ]; chk $? "KNOWN-NEGATIVE: a plain subdirectory of a foreign repo → rc=12 (got $rc)"
[ ! -e "$BEX/tracks-meta" ]; chk $? "…and nothing was mirrored into the foreign tree"
git -C "$BEX" init -q; git -C "$BEX" config user.email "lane@test.local"; git -C "$BEX" config user.name "lane-test"
MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ]; chk $? "KNOWN-POSITIVE: the same path as its OWN repo root → rc=0 (got $rc)"
[ -f "$BEX/tracks-meta/secret_card.md" ]; chk $? "file landed in the nested independent repo"
[ ! -e "$OUTER/tracks-meta" ]; chk $? "nothing leaked into the enclosing repo's root"

echo "── B8n symlink retargeted BETWEEN validation and mirror → the mirror still lands in the VALIDATED root (S1 TOCTOU) ──"
new_env b8n
GOOD="$ENV_DIR/good-be"; FOREIGN="$ENV_DIR/foreign"
mv "$BEX" "$GOOD"; mkdir -p "$FOREIGN"; git -C "$FOREIGN" init -q
BEX="$ENV_DIR/be"; ln -s "$GOOD" "$BEX"
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
mkdir "$GOOD/.sync.lock.d"                                   # hold the lock: the run validates, then polls
( MID=lanea run_loud > "$ENV_DIR/out" 2>&1; echo "$?" > "$ENV_DIR/rc" ) &
_pid=$!
wait_for_line "$ENV_DIR/out" 'destination: '; chk $? "CONTROL: the run passed validation and is waiting on the lock"
rm "$BEX"; ln -s "$FOREIGN" "$BEX"                           # retarget the REQUESTED path to a different valid repo root
sleep 1.5                                                    # ≥1 poll cycle on the retargeted spelling
[ ! -e "$FOREIGN/tracks-meta" ]; chk $? "while the validated root is still locked, nothing has been written to the retargeted repo"
rmdir "$GOOD/.sync.lock.d"                                   # release the lock in the VALIDATED root only
wait "$_pid"
rc="$(cat "$ENV_DIR/rc" 2>/dev/null || echo none)"
[ "$rc" = "0" ]; chk $? "run completed rc=0 after the lock was released (got $rc) — the loop waited on the PHYSICAL lock"
[ -f "$GOOD/tracks-meta/secret_card.md" ]; chk $? "the private file landed in the VALIDATED root"
[ ! -e "$FOREIGN/tracks-meta" ] && [ ! -d "$FOREIGN/.sync.lock.d" ]; chk $? "the retargeted repo got neither files nor a lock — the requested spelling was never re-resolved"

echo "── B8o the store loses its .git MID-RUN (after validation) → rc=12, never a 'mirrored' exit 0 (B6) ──"
new_env b8o
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
mkdir "$BEX/.sync.lock.d"
( MID=lanea run_loud --quiet > "$ENV_DIR/out" 2>&1; echo "$?" > "$ENV_DIR/rc" ) &
_pid=$!
sleep 2                                                      # --quiet prints no destination line; the guard takes well under 2s
mv "$BEX/.git" "$BEX/.git.gone"                              # the work tree stops being one, after the guard passed
rmdir "$BEX/.sync.lock.d"
wait "$_pid"
rc="$(cat "$ENV_DIR/rc" 2>/dev/null || echo none)"
[ "$rc" = "12" ]; chk $? "mid-run loss of git identity → rc=12 (got $rc), not 0"
grep -q 'STOPPED being the root of its own git work tree' "$ENV_DIR/out"; chk $? "the refusal is printed even under --quiet"
[ -f "$BEX/tracks-meta/secret_card.md" ]; chk $? "CONTROL: the mirror itself had run — the belt fires AFTER the write, which is why rc must not be 0"

echo "── B8o2 a NESTED independent repo loses its .git mid-run → rc=12 and NOTHING is committed into the ENCLOSING repo (R4 S1) ──"
new_env b8o2
OUTER="$ENV_DIR/outer"; mkdir -p "$OUTER"; git -C "$OUTER" init -q; git -C "$OUTER" config user.email "lane@test.local"; git -C "$OUTER" config user.name "lane-test"
BEX="$OUTER/companion"; mkdir -p "$BEX"; git -C "$BEX" init -q; git -C "$BEX" config user.email "lane@test.local"; git -C "$BEX" config user.name "lane-test"
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
mkdir "$BEX/.sync.lock.d"
( MID=lanea run_loud > "$ENV_DIR/out" 2>&1; echo "$?" > "$ENV_DIR/rc" ) &
_pid=$!
wait_for_line "$ENV_DIR/out" 'destination: '; chk $? "CONTROL: the nested repo root passed validation (B8m's accepted case) and the run is waiting on the lock"
mv "$BEX/.git" "$BEX/.git.gone"          # now a plain subdirectory INSIDE the enclosing repo — still 'inside a work tree'
rmdir "$BEX/.sync.lock.d"
wait "$_pid"
rc="$(cat "$ENV_DIR/rc" 2>/dev/null || echo none)"
[ "$rc" = "12" ]; chk $? "mid-run loss inside an enclosing repo → rc=12 (got $rc) — 'inside a work tree' alone would have passed"
grep -q 'ENCLOSING' "$ENV_DIR/out"; chk $? "the refusal names the enclosing-repo hazard"
[ "$(git -C "$OUTER" log --oneline 2>/dev/null | grep -c .)" -eq 0 ]; chk $? "the enclosing repo received NO commit"
[ -z "$(git -C "$OUTER" diff --cached --name-only 2>/dev/null)" ]; chk $? "…and nothing was staged there either"
[ -f "$BEX/tracks-meta/secret_card.md" ]; chk $? "CONTROL: the mirror itself had run (the belt fires after the write)"

echo "── B8p HUB_DIR that does not exist → the hub-identity refusal (rc=10) is reached, not a silent set -e death in the physical-path derivation (R4 A2) ──"
new_env b8p
out="$(HOME="$ENV_DIR/home" HUB_DIR="$ENV_DIR/does-not-exist" BE_DIR="$BEX" FH_MACHINE_ID=lanea bash "$SCRIPT" --quiet 2>&1)"; rc=$?
[ "$rc" -eq 10 ]; chk $? "nonexistent HUB_DIR → rc=10 (got $rc), not a bare set -e exit 1"
printf '%s' "$out" | grep -qi 'recognized hub'; chk $? "the refusal is printed (the guard was reached)"
[ ! -e "$BEX/tracks-meta" ]; chk $? "nothing was mirrored"

echo "── B8q .git swapped mid-run for a gitfile pointing at ANOTHER repo (same toplevel) → rc=12, nothing committed there (R5 S1) ──"
new_env b8q
OTHER="$ENV_DIR/other"; mkdir -p "$OTHER"; git -C "$OTHER" init -q; git -C "$OTHER" config user.email "lane@test.local"; git -C "$OTHER" config user.name "lane-test"
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
mkdir "$BEX/.sync.lock.d"
( MID=lanea run_loud > "$ENV_DIR/out" 2>&1; echo "$?" > "$ENV_DIR/rc" ) &
_pid=$!
wait_for_line "$ENV_DIR/out" 'destination: '; chk $? "CONTROL: validated, waiting on the lock"
mv "$BEX/.git" "$BEX/.git.orig"; printf 'gitdir: %s/.git\n' "$OTHER" > "$BEX/.git"   # same work tree top, DIFFERENT repository
[ "$(git -C "$BEX" rev-parse --show-toplevel 2>/dev/null)" = "$(cd -P "$BEX" && pwd -P)" ]; chk $? "CONTROL: after the swap the toplevel is STILL \$BE — a path-only re-check would pass"
rmdir "$BEX/.sync.lock.d"
wait "$_pid"
rc="$(cat "$ENV_DIR/rc" 2>/dev/null || echo none)"
[ "$rc" = "12" ]; chk $? "identity switch → rc=12 (got $rc)"
grep -q 'git IDENTITY changed' "$ENV_DIR/out"; chk $? "the refusal names the identity change"
[ "$(git -C "$OTHER" log --oneline 2>/dev/null | grep -c .)" -eq 0 ] && [ -z "$(git --git-dir="$OTHER/.git" --work-tree="$BEX" diff --cached --name-only 2>/dev/null)" ]; chk $? "the other repository received neither a commit nor staged files"

echo "── B8r repo-selecting GIT_* env in the caller (a git hook's environment) cannot redirect the store (R5 S2) ──"
new_env b8r
PUBLIC="$ENV_DIR/public"; mkdir -p "$PUBLIC"; git -C "$PUBLIC" init -q; git -C "$PUBLIC" config user.email "lane@test.local"; git -C "$PUBLIC" config user.name "lane-test"
rm -rf "$BEX"; mkdir -p "$BEX"                                 # a PLAIN directory — must be refused
printf 'private\n' > "$HUB/tracks/_meta/secret_card.md"
[ "$(GIT_DIR="$PUBLIC/.git" GIT_WORK_TREE="$BEX" git -C "$BEX" rev-parse --is-inside-work-tree 2>/dev/null)" = "true" ]; chk $? "CONTROL: with the env set, git itself reports the plain dir as a work tree (the leak is real)"
out="$(GIT_DIR="$PUBLIC/.git" GIT_WORK_TREE="$BEX" MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 12 ]; chk $? "plain dir + leaked GIT_DIR/GIT_WORK_TREE → rc=12 (got $rc)"
[ ! -e "$BEX/tracks-meta" ]; chk $? "nothing was mirrored"
[ "$(git -C "$PUBLIC" log --oneline 2>/dev/null | grep -c .)" -eq 0 ] && [ -z "$(git -C "$PUBLIC" diff --cached --name-only 2>/dev/null)" ]; chk $? "the env-selected repository received neither a commit nor staged files"

echo "── B9 a NESTED repo's .git/ in the destination does not trip the destination-newer guard (2026-09-15, 4th recurrence) ──"
new_env b9
fake_rp 'echo "[sync-from-be] (dry-run) pulled 1 file(s) companion → hub  (clean 1 · review 0)"; exit 0'
mkdir -p "$HUB/tracks/_meta/nested/.git"
printf 'real content\n'  > "$HUB/tracks/_meta/nested/real.md"
printf 'git-index-v1\n'  > "$HUB/tracks/_meta/nested/.git/index"
printf 'hub-v1\n'        > "$HUB/tracks/_meta/card.md"
MID=lanea run >/dev/null 2>&1
[ -f "$BEX/tracks-meta/nested/real.md" ]; chk $? "CONTROL: a real file under the nested repo still syncs (the exclusion is not over-broad)"
[ ! -e "$BEX/tracks-meta/nested/.git/index" ]; chk $? "the nested .git/ is never mirrored"
sleep 2
mkdir -p "$BEX/tracks-meta/nested/.git"
printf 'git-wrote-this-later\n' >> "$BEX/tracks-meta/nested/.git/index"
[ "$BEX/tracks-meta/nested/.git/index" -nt "$HUB/tracks/_meta/nested/.git/index" ]; chk $? "CONTROL: the destination .git/index IS newer + divergent (the incident is reproduced)"
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 0 ]; chk $? "a newer .git/index in the destination does NOT abort the sync (got rc=$rc)"
printf '%s' "$out" | grep -q 'SYNC ABORTED'; [ $? -ne 0 ]; chk $? "no abort wall is printed"
sleep 2
printf 'peer-node-added-this\n' >> "$BEX/tracks-meta/card.md"
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -ne 0 ]; chk $? "KNOWN-POSITIVE: a newer REAL file still trips the guard (got rc=$rc) — excluding .git/ did not disarm it"

# ── tar 폴백 × SYNC_EXCLUDES 패리티 (2026-09-17) ────────────────────────────────
# 🟥 왜 있나: rsync 경로(:675)는 SYNC_EXCLUDES 배열을 쓰는데 **tar 폴백은 목록을 손으로 다시
#    적고 있었다.** 그래서 2026-09-16 에 배열에 `.git/` 를 넣었는데 폴백만 안 닫혔고, #735
#    머지에서 그 재작성이 떨어져 나가 **어느 PR 에도 안 실린 채** 남았다(peer 실측 2026-09-17).
#    ⚠️ 표기가 달라서 손으로 적었던 것이다(rsync `logs/` ↔ tar `logs`). 변환 한 줄이 그 이유를 없앴다.
echo ""
echo "── tar fallback × SYNC_EXCLUDES parity ──"

_sync_src() { sed -n '1,$p' "$REPO/scripts/sync-to-be.sh" 2>/dev/null; }
REPO="${REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# E: 계기가 대상을 못 읽으면 INSTRUMENT-ERROR 다 — «제외가 잘 된다» 로 접지 않는다.
# 2026-10-03: 목록은 sync-to-be.sh 안의 선언이 아니라 scripts/sync_excludes.txt 다(양방향이 같은 로더로 읽는다).
#   옛 E 는 `^SYNC_EXCLUDES=` 줄을 찾았는데, 그 줄이 `SYNC_EXCLUDES=()` 로 바뀌어도 «읽었다」로 통과한다.
_ex_line="$(grep -cvE '^[[:space:]]*(#|$)' "$REPO/scripts/sync_excludes.txt" 2>/dev/null)"
if [ "${_ex_line:-0}" -eq 0 ]; then
  FAIL=$((FAIL+1)); printf '  ❌ %s
' "E: INSTRUMENT-ERROR — scripts/sync_excludes.txt 를 못 읽었다 (이 아래 판정은 무효)"
else
  ok "E: scripts/sync_excludes.txt 를 읽었다 — 항목 ${_ex_line}줄 (계기 살아 있음)"

  # A: 현행이 배열을 쓰는가. 손목록으로 되돌아가면 여기서 적색.
  # 🟥 파이프로 흘리지 않는다 — 여기는 `_sync_src | grep -q` 였고 그 형태가 CI 를 간헐적으로
  #    거짓 빨강으로 만들었다(2026-09-21). 이 파일은 `set -uo pipefail`(:14) 이고 `grep -q` 는
  #    첫 매치에서 즉시 종료하는데, 그때 생산자가 아직 쓸 것이 **파이프 버퍼(64 KiB)보다 많이**
  #    남아 있으면 SIGPIPE 로 죽어 141 을 남긴다. pipefail 이 그 141 을 파이프라인 종료코드로
  #    올리므로 **grep 은 찾았는데 `if` 는 실패로 읽는다.** 대상은 70,726 B 이고 매치(:710)
  #    이후로 17,918 B 가 남아서 조건이 성립했다. 실측 4/200(러너가 느릴수록 더 자주 뜬다).
  #    ⇒ 파이프를 없앤다. `grep` 에 파일을 직접 주면 경합할 상대가 없다.
  #    레인은 scripts/test_pipefail_sigpipe_lanes.sh (결정적 known-pair 50/50 ↔ 0/50).
  if grep -q 'tar cf - "\${tex\[@\]}"' "$REPO/scripts/sync-to-be.sh"; then
    ok "A: tar 폴백이 SYNC_EXCLUDES 배열을 쓴다 (손목록 아님)"
  else
    FAIL=$((FAIL+1)); printf '  ❌ %s
' "A: tar 폴백이 배열을 안 쓴다 — 손목록으로 되돌아갔다"
  fi

  # C: 🟥 **클래스를 닫는 팔 — 그리고 초판은 장식이었다(2026-09-17 되돌림이 잡았다).**
  #    초판은 배열→tar 변환을 **이 레인 안에서 새로 적어** 테스트했다. 그래서 대상(sync-to-be.sh)을
  #    손목록으로 되돌려도 C 는 자기 합성 서브셸만 돌아 **통과했다** — A 만 빨개졌다.
  #    앵커가 대상을 안 보면 그것은 앵커가 아니다([[feedback_anchor_can_be_decorative]]).
  #    ⇒ 변환 줄을 **대상 소스에서 추출해서** 쓴다. 손목록으로 돌아가면 추출이 실패하고 C 가 적색.
  _tex_line="$(_sync_src | grep 'tex+=("--exclude=' | sed -n 1p)"
  if [ -z "$_tex_line" ]; then
    FAIL=$((FAIL+1)); printf '  ❌ %s\n' "C: tar 폴백에 배열 변환 줄이 없다 — 목록이 갈라졌다(클래스 열림)"
  else
    _c_tmp="$(mktemp -d)"
    mkdir -p "$_c_tmp/src/zzz_probe_dir" "$_c_tmp/dst"
    echo probe > "$_c_tmp/src/zzz_probe_dir/x.txt"
    echo real  > "$_c_tmp/src/keep.md"
    # 대상에서 뽑은 그 줄을 그대로 실행한다 — 우리가 다시 적지 않는다.
    /bin/bash -c '
      SYNC_EXCLUDES=(".gitkeep" "zzz_probe_dir/")
      tex=()
      '"$_tex_line"'
      ( cd "'"$_c_tmp"'/src" && tar cf - "${tex[@]}" . ) | ( cd "'"$_c_tmp"'/dst" && tar xf - )' 2>/dev/null
    if [ ! -f "$_c_tmp/dst/zzz_probe_dir/x.txt" ] && [ -f "$_c_tmp/dst/keep.md" ]; then
      ok "C: 대상에서 뽑은 변환 줄이 새 항목을 제외한다 (클래스가 닫혔다 · 실물은 통과)"
    else
      FAIL=$((FAIL+1)); printf '  ❌ %s\n' "C: 대상의 변환 줄이 새 항목을 반영 안 한다"
    fi
    rm -rf "$_c_tmp"
  fi

  # 복귀 경로도 같은 뿌리다 — 나가는 쪽만 막으면 돌아오는 쪽으로 들어온다.
  # 🟥 2026-10-03: 옛 판정 `grep "! -path '*/.git/*'" sync-from-be.sh` 는 **주석에 그 문자열이 남아서**
  #    통과하고 있었다(장식 앵커 — 실제 find 는 1라운드부터 목록에서 술어를 만든다). 이제 묻는 것:
  #    공유 목록에 `.git/` 이 있고, 복귀 경로가 (주석 아닌 줄에서) 그 목록을 로드하는가. 행동 증명은
  #    sync_from_be_lanes.sh L13(목록 항목마다 심어서 안 당겨지는지)이 한다.
  #    🟥 `grep -v … | grep -q` 로 쓰지 마라 — 대상이 64 KiB 를 넘고 매치가 앞에 있어 SIGPIPE(141)로
  #    거짓 빨강이 난다(이 레인을 쓰다 실측 — 위 A 절과 같은 부류). 변수로 받고 here-string 으로 본다.
  _rfb_code="$(grep -v '^[[:space:]]*#' "$REPO/scripts/sync-from-be.sh" 2>/dev/null)"
  if grep -qx '\.git/' "$REPO/scripts/sync_excludes.txt" 2>/dev/null \
     && grep -q 'fh_load_sync_excludes "\$SYNC_EXCLUDES_FILE"' <<< "$_rfb_code"; then
    ok "R: 복귀 경로(sync-from-be) 도 .git 을 제외한다 (공유 목록에 있고, 복귀 경로가 그 목록을 로드한다)"
  else
    FAIL=$((FAIL+1)); printf '  ❌ %s
' "R: 복귀 경로에 .git 제외가 없다 — 돌아오는 쪽으로 들어온다"
  fi
fi

# ── find predicate (check_dest_newer) × SYNC_EXCLUDES parity — the THIRD spot (2026-09-18) ────
# 🟥 왜 있나: #740 이 tar 폴백(④)과 복귀 경로(⑤)를 닫았지만, 그 커밋 자신의 메시지가 "남은 것"
#    으로 지목한 자리는 손대지 않았다 — check_dest_newer() 의 find 술어(구 :453 주석)다. 그 자리는
#    SYNC_EXCLUDES 를 find 문법으로 손으로 다시 적고 있었고, sync_guard_check.sh §1 은 텍스트
#    대조만 했지 단일소스로 묶지는 않았다(대조 로직 자체가 죽거나 비면 다섯 번째로 재발한다 —
#    실제로 ④⑤ 가 그렇게 한 번 유실됐었다, tracks/_meta/parallel_fhgate_2026-09-15.md §3-e-0-a).
#    check_dest_newer() 는 이제 SYNC_EXCLUDES 에서 뽑은 배열을 쓴다(tar 폴백과 같은 '/' 유무 변환).
echo ""
echo "── find predicate (check_dest_newer) × SYNC_EXCLUDES parity — the third spot ──"

# E: 계기가 대상(check_dest_newer 함수 본문)을 못 읽으면 INSTRUMENT-ERROR 다.
_cdn_body="$(_sync_src | awk '/^check_dest_newer\(\) \{/,/^}/')"
if [ -z "$_cdn_body" ]; then
  no "E: INSTRUMENT-ERROR — check_dest_newer() 를 못 읽었다 (이 아래 판정은 무효)"
else
  ok "E: check_dest_newer() 를 읽었다 (계기 살아 있음)"

  # A: 현재 find 가 배열을 쓰는가(손목록으로 되돌아가면 여기서 적색).
  if printf '%s' "$_cdn_body" | grep -q 'find "\$src" -type f \${dexclude\[@\]'; then
    ok "A: check_dest_newer 의 find 가 SYNC_EXCLUDES 에서 뽑은 배열을 쓴다 (손목록 아님)"
  else
    no "A: check_dest_newer 의 find 가 배열을 안 쓴다 — 손목록으로 되돌아갔다"
  fi

  # C: 🟥 클래스를 닫는 팔 — 2026-09-18 재작성. 초판은 «변환 루프» 만 뽑아 실행했는데,
  #    cross-family codex 가 그 형태의 공허-초록 경로를 냈다: 루프가 옳아도 그 뒤에서
  #    `dexclude=()` 로 끊기면 추출본은 여전히 통과하고 production `find` 만 샌다.
  #    그래서 조각이 아니라 **함수 전체를 뽑아 실제로 호출**한다 — 실 `find` 줄이 그 안에
  #    있으므로 «변환이 production 경로로 들어간다» 가 실행으로 증명된다.
  _cdn_fn="$(_sync_src | awk '/^check_dest_newer\(\) \{/,/^}/')"
  if [ -z "$_cdn_fn" ]; then
    no "C: check_dest_newer() 전문을 못 뽑았다 (계기 오류 — 아래 판정 무효)"
  else
    _c_tmp="$(mktemp -d)"
    mkdir -p "$_c_tmp/src/zzz_probe_dir" "$_c_tmp/dst/zzz_probe_dir"
    echo real > "$_c_tmp/src/keep.md";            echo real > "$_c_tmp/dst/keep.md"
    echo probe > "$_c_tmp/src/zzz_probe_dir/x.txt"
    echo probe > "$_c_tmp/dst/zzz_probe_dir/x.txt"
    # 목적지의 «제외 대상» 을 더 새롭게 만든다: 제외가 살아 있으면 NEWER_HITS 에 안 뜬다.
    sleep 1; touch "$_c_tmp/dst/zzz_probe_dir/x.txt"
    _run_cdn() {   # $1 = SYNC_EXCLUDES 선언 문자열
      /bin/bash -c '
        set -u
        '"$1"'
        NEWER_HITS=""
        _dest_content_differs() { return 0; }
        '"$_cdn_fn"'
        check_dest_newer "'"$_c_tmp"'/src" "'"$_c_tmp"'/dst"
        printf "%s" "$NEWER_HITS"
      ' 2>&1
    }
    # ARM: 새 항목을 SYNC_EXCLUDES 에만 추가한다 — 손으로 적는 자리가 없으므로 반영돼야 한다.
    _arm="$(_run_cdn 'SYNC_EXCLUDES=(".gitkeep" "zzz_probe_dir/")')"
    # CONTROL: 같은 실행에서 그 항목을 빼면 «반드시» 떠야 한다. 안 뜨면 이 레인은
    # «제외가 먹혔다» 와 «픽스처가 애초에 신호를 안 만든다» 를 구분하지 못한다.
    _ctl="$(_run_cdn 'SYNC_EXCLUDES=(".gitkeep")')"
    if printf '%s' "$_ctl" | grep -q 'zzz_probe_dir/x.txt'; then
      ok "C-control: 제외에서 빼면 실제로 NEWER_HITS 에 뜬다 (픽스처가 신호를 만든다)"
      if printf '%s' "$_arm" | grep -q 'zzz_probe_dir/x.txt'; then
        no "C: SYNC_EXCLUDES 에 추가한 새 항목이 production find 에 반영 안 된다 — arm=[$_arm]"
      else
        ok "C: 새 항목이 배열에만 추가돼도 production check_dest_newer 가 제외한다 (클래스 닫힘)"
      fi
    else
      no "C-control: 컨트롤이 신호를 못 만들었다 — 계기 오류 (arm 판정 무효). ctl=[$_ctl]"
    fi
    # E2: 빈 배열에서 죽지 않는가 (cross-family codex 지목: set -u 거짓중단)
    _empty="$(_run_cdn 'SYNC_EXCLUDES=()')"
    if printf '%s' "$_empty" | grep -q 'unbound variable'; then
      no "E2: SYNC_EXCLUDES 가 비면 unbound variable 로 죽는다 — sync 전체가 거짓 중단된다"
    else
      ok "E2: 빈 SYNC_EXCLUDES 에서도 죽지 않는다 (거짓 중단 없음)"
    fi
    rm -rf "$_c_tmp"
  fi
fi

echo "── L-SIG a signal ends the run and releases the lock (2026-12-14: the trap returned, a killed sync kept going) ──"
# Deterministic: a stub `rsync` on PATH logs each call and sleeps 3s. TERM is sent only after its first
# call, and time is measured from the signal, so machine speed decides neither side.
new_env lsig
# Eight extra tracks (FH_BE_TRACKS_FILE) give the run >=10 rsync calls, so a run that ignores TERM
# makes many more calls after the signal than one that honours it.
: > "$ENV_DIR/tracks.list"
for d in t1 t2 t3 t4 t5 t6 t7 t8; do mkdir -p "$HUB/tracks/$d"; printf 'x\n' > "$HUB/tracks/$d/f.md"; echo "$d" >> "$ENV_DIR/tracks.list"; done
STUB="$ENV_DIR/stubbin"; mkdir -p "$STUB"; CALLS="$ENV_DIR/rsync_calls"; : > "$CALLS"
REALRSYNC="$(command -v rsync || echo /usr/bin/rsync)"
printf '#!/bin/sh\necho x >> "%s"\nsleep 3\nexec "%s" "$@"\n' "$CALLS" "$REALRSYNC" > "$STUB/rsync"; chmod +x "$STUB/rsync"
# rmdir stub: count releases of the lock dir. Two releases let a waiting sync take the lock in between
# and lose it to the second rmdir (codex R4) — a signalled run must release exactly once.
RMLOG="$ENV_DIR/rmdir_calls"; : > "$RMLOG"; REALRMDIR="$(command -v rmdir)"
printf '#!/bin/sh\ncase "$*" in *.sync.lock.d*) echo x >> "%s" ;; esac\nexec "%s" "$@"\n' "$RMLOG" "$REALRMDIR" > "$STUB/rmdir"; chmod +x "$STUB/rmdir"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" PATH="$STUB:$PATH" bash "$SCRIPT" --quiet >/dev/null 2>&1 &
spid=$!
for _ in $(seq 1 300); do [ -s "$CALLS" ] && break; sleep 0.1; done
calls_at_signal=$(wc -l < "$CALLS" | tr -d ' ')
t0=$(date +%s); kill -TERM "$spid" 2>/dev/null; wait "$spid"; rc=$?
took=$(( $(date +%s) - t0 )); calls=$(wc -l < "$CALLS" | tr -d ' ')
[ "$calls_at_signal" -ge 1 ]; chk $? "CONTROL: TERM was sent only after the run reached the stubbed rsync (calls=$calls_at_signal)"
[ "$rc" = "143" ] && [ "$took" -le 8 ] && [ "$calls" -le 3 ]; chk $? "TERM stops the run (rc=$rc, ${took}s after the signal, rsync calls=$calls)"
[ ! -d "$BEX/.sync.lock.d" ]; chk $? "the companion-store lock ($BEX/.sync.lock.d) was released"
[ "$(wc -l < "$RMLOG" | tr -d ' ')" = "1" ]; chk $? "released exactly once (rmdir on the lock: $(wc -l < "$RMLOG" | tr -d ' '))"

echo "── L-SIG2 a signal between strip and re-stamp leaves every mirror file stamped (2026-12-14: 6,250 files left unbannered) ──"
# Run 1 (real rsync) stamps the mirror. Run 2 uses a stub rsync that sleeps, so TERM lands after
# strip_banner has run on the first directory and before stamp_banner. Assert per file: every .md that
# carried the banner before run 2 still carries it after the killed run, with its source mtime back.
new_env lsig2
: > "$ENV_DIR/tracks.list"
for d in t1 t2 t3; do mkdir -p "$HUB/tracks/$d"; printf 'x\n' > "$HUB/tracks/$d/f.md"; echo "$d" >> "$ENV_DIR/tracks.list"; done
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" bash "$SCRIPT" --quiet >/dev/null 2>&1
STAMPED="$ENV_DIR/stamped_before"
while IFS= read -r f; do head -1 "$f" | grep -q 'MIRROR COPY' && echo "$f"; done < <(find "$BEX" -name '*.md' ! -path '*/.git/*' ! -path '*/logs/*' | LC_ALL=C sort) > "$STAMPED"
[ "$(grep -c . "$STAMPED")" -ge 3 ]; chk $? "CONTROL: run 1 stamped the mirror ($(grep -c . "$STAMPED") banner files)"
STUB2="$ENV_DIR/stubbin"; mkdir -p "$STUB2"; CALLS2="$ENV_DIR/rsync_calls"; : > "$CALLS2"
REALRSYNC="$(command -v rsync || echo /usr/bin/rsync)"
printf '#!/bin/sh\necho x >> "%s"\nsleep 3\nexec "%s" "$@"\n' "$CALLS2" "$REALRSYNC" > "$STUB2/rsync"; chmod +x "$STUB2/rsync"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" PATH="$STUB2:$PATH" bash "$SCRIPT" --quiet >/dev/null 2>&1 &
spid=$!
# Wait until one of THESE files is actually bare (its directory stripped, its rsync sleeping) — the
# first rsync call may belong to another directory, which left the control dead on the first try.
bare_at_signal=0
for _ in $(seq 1 600); do
  bare_at_signal=0; while IFS= read -r f; do head -1 "$f" | grep -q 'MIRROR COPY' || bare_at_signal=$((bare_at_signal+1)); done < "$STAMPED"
  [ "$bare_at_signal" -ge 1 ] && break; sleep 0.1
done
kill -TERM "$spid" 2>/dev/null; wait "$spid"; rc=$?
[ "$bare_at_signal" -ge 1 ]; chk $? "CONTROL: TERM landed inside the strip→stamp window ($bare_at_signal file(s) unbannered at the signal)"
[ "$rc" = "143" ]; chk $? "the killed run still exits 143 (got $rc)"
missing=0; while IFS= read -r f; do head -1 "$f" | grep -q 'MIRROR COPY' || { missing=$((missing+1)); echo "    unbannered: ${f#$BEX/}"; }; done < "$STAMPED"
[ "$missing" -eq 0 ]; chk $? "every file stamped before the killed run is stamped after it ($missing left bare)"
mt_bad=0; mt_cmp=0; while IFS= read -r f; do rel="${f#$BEX/}"; case "$rel" in tracks/t[123]/*) s="$HUB/$rel";; *) continue;; esac; [ -f "$s" ] || continue; mt_cmp=$((mt_cmp+1)); [ "$(stat -c %Y "$f" 2>/dev/null || stat -f %m "$f")" != "$(stat -c %Y "$s" 2>/dev/null || stat -f %m "$s")" ] && mt_bad=$((mt_bad+1)); done < "$STAMPED"
[ "$mt_cmp" -eq 3 ]; chk $? "CONTROL: the mtime check compared the three fixture files ($mt_cmp compared)"
[ "$mt_bad" -eq 0 ]; chk $? "re-stamped files carry their source mtime ($mt_bad differ)"
[ ! -d "$BEX/.sync.lock.d" ]; chk $? "the lock was still released"

echo "── L-SIG3 a signal during stamp_banner, then a failing touch in the exit re-stamp: lock released, status kept (codex R1: set -e in the trap) ──"
# Stub `touch`: the first `touch -r <hub source>` (stamp_banner, after rsync finished) marks the window and
# sleeps, TERM lands there, and every later hub-source touch (the exit trap's mtime pass) fails.
new_env lsig3
: > "$ENV_DIR/tracks.list"
for d in t1 t2 t3; do mkdir -p "$HUB/tracks/$d"; printf 'x\n' > "$HUB/tracks/$d/f.md"; echo "$d" >> "$ENV_DIR/tracks.list"; done
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" bash "$SCRIPT" --quiet >/dev/null 2>&1
STAMPED3="$ENV_DIR/stamped_before"
while IFS= read -r f; do head -1 "$f" | grep -q 'MIRROR COPY' && echo "$f"; done < <(find "$BEX/tracks" -name '*.md' | LC_ALL=C sort) > "$STAMPED3"
STUB3="$ENV_DIR/stubbin"; mkdir -p "$STUB3"; TCNT="$ENV_DIR/touch_calls"; : > "$TCNT"; TMARK="$ENV_DIR/touch_window"
REALTOUCH="$(command -v touch)"
cat > "$STUB3/touch" <<STUBEOF
#!/bin/sh
if [ "\$1" = "-r" ]; then
  case "\$2" in */hubx/tracks/t[123]/*)
    n=\$(wc -l < "$TCNT" | tr -d ' '); echo x >> "$TCNT"
    if [ "\$n" = "0" ]; then : > "$TMARK"; sleep 3; exec "$REALTOUCH" "\$@"; fi
    exit 1 ;;
  esac
fi
exec "$REALTOUCH" "\$@"
STUBEOF
chmod +x "$STUB3/touch"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" PATH="$STUB3:$PATH" bash "$SCRIPT" --quiet >/dev/null 2>&1 &
spid=$!
for _ in $(seq 1 600); do [ -e "$TMARK" ] && break; sleep 0.1; done
[ -e "$TMARK" ]; chk $? "CONTROL: TERM was sent while stamp_banner was touching a mirror file"
kill -TERM "$spid" 2>/dev/null; wait "$spid"; rc=$?
[ "$(grep -c . "$TCNT")" -ge 2 ]; chk $? "CONTROL: the exit re-stamp ran a hub-source touch that failed ($(( $(grep -c . "$TCNT") - 1 )) failure(s))"
[ "$rc" = "143" ]; chk $? "exit status stays 143 despite the failing touch (got $rc)"
[ ! -d "$BEX/.sync.lock.d" ]; chk $? "the lock was released despite the failing touch"
left3=0; while IFS= read -r f; do head -1 "$f" | grep -q 'MIRROR COPY' || left3=$((left3+1)); done < "$STAMPED3"
[ "$left3" -eq 0 ]; chk $? "every previously stamped file carries the banner ($left3 left bare)"

echo "── L-SIG4 killed before rsync copied a changed file: the next run still delivers the new content (codex R2: no source mtime on old content) ──"
# Same-size change (old → new), source mtime moved forward. Run 2's stubbed rsync waits and copies
# nothing, standing in for a transfer that never finished. Run 3 is a normal sync.
new_env lsig4
: > "$ENV_DIR/tracks.list"; mkdir -p "$HUB/tracks/t1"; echo t1 >> "$ENV_DIR/tracks.list"
printf 'old\n' > "$HUB/tracks/t1/f.md"; touch -t 202001010000 "$HUB/tracks/t1/f.md"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" bash "$SCRIPT" --quiet >/dev/null 2>&1
M4="$BEX/tracks/t1/f.md"
tail -n +2 "$M4" | grep -qx 'old'; chk $? "CONTROL: run 1 mirrored the old content"
printf 'new\n' > "$HUB/tracks/t1/f.md"; touch -t 202101010000 "$HUB/tracks/t1/f.md"
STUB4="$ENV_DIR/stubbin"; mkdir -p "$STUB4"; CALLS4="$ENV_DIR/rsync_calls"; : > "$CALLS4"
printf '#!/bin/sh\necho x >> "%s"\nsleep 3\nexit 1\n' "$CALLS4" > "$STUB4/rsync"; chmod +x "$STUB4/rsync"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" PATH="$STUB4:$PATH" bash "$SCRIPT" --quiet >/dev/null 2>&1 &
spid=$!
for _ in $(seq 1 600); do head -1 "$M4" 2>/dev/null | grep -q 'MIRROR COPY' || break; sleep 0.1; done
head -1 "$M4" | grep -q 'MIRROR COPY'; bare4=$?
kill -TERM "$spid" 2>/dev/null; wait "$spid"; rc=$?
[ "$bare4" -ne 0 ]; chk $? "CONTROL: TERM landed while the file was stripped"
head -1 "$M4" | grep -q 'MIRROR COPY' && tail -n +2 "$M4" | grep -qx 'old'; chk $? "CONTROL: after the killed run the file is stamped and still holds the old content"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" bash "$SCRIPT" --quiet >/dev/null 2>&1
tail -n +2 "$M4" | grep -qx 'new'; chk $? "the next normal run delivered the new content (body now: $(tail -n +2 "$M4" | head -1))"

echo "── L-SIG5 rsync 부재(tar 폴백): extract→stamp 창에서 죽은 런도 미러를 bare 로 남기지 않는다 (2026-12-21 실측: 120 중 40 개가 배너 없이 남았다 — #1274 는 rsync 가지에서만 닫혀 있었다) ──"
# WHY: sync_dir() 에는 전송 수단이 **둘** 있다. #1274 는 bare 창(_BARE_DST/_BARE_SRC/_BARE_PHASE)을
# rsync 가지에만 기록했고, 위 L-SIG* 레인은 모두 `rsync` 를 스텁해서 **그 가지만** 돈다. rsync 가 없는
# 기계 — 이 저장소의 클라우드 컨테이너, 그리고 이 폴백이 쓰인 기본 Windows git-bash — 에서는 tar 가지가
# 돌고, 거기선 EXIT 트랩이 되찍을 디렉터리를 몰랐다.
# 🟥 rsync 가 있는 기계에서 이 가지로 가려고 «rsync 없는 PATH» 를 만들지 마라. 2026-12-21 에 그 심을
#    짜다가, 심 디렉터리를 실제 바이너리들의 **심링크**로 채운 뒤 거기에 tar 스텁을 쓰는 바람에
#    리다이렉션이 심링크를 따라가 **시스템 /usr/bin/tar 자체를 덮어썼다**(복구: 패키지 재설치).
#    여기서는 환경이 이미 rsync 없을 때만 재고, 아니면 아래처럼 **이름을 대고 UNMEASURED 로 남긴다.**
if command -v rsync >/dev/null 2>&1; then
  unm "rsync 가 PATH 에 있어 tar 폴백 가지에 닿지 않는다 — 이 성질은 rsync 없는 기계에서만 재어진다 (CI 는 rsync 를 갖고 있다)"
else
  new_env lsig5
  : > "$ENV_DIR/tracks.list"
  for d in t1 t2 t3; do
    mkdir -p "$HUB/tracks/$d"
    for i in $(seq 1 40); do printf 'x\n' > "$HUB/tracks/$d/f$i.md"; done
    echo "$d" >> "$ENV_DIR/tracks.list"
  done
  REALTAR5="$(command -v tar)"                   # 스텁을 PATH 에 얹기 전에 **진짜 tar** 를 붙잡는다
  STUB5="$ENV_DIR/stubbin"; mkdir -p "$STUB5"    # 새로 만든 빈 디렉터리 — 심링크를 두지 않는다(위 🟥)
  HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" bash "$SCRIPT" --quiet >/dev/null 2>&1
  STAMPED5="$ENV_DIR/stamped_before"
  while IFS= read -r f; do head -1 "$f" | grep -q 'MIRROR COPY' && echo "$f"; done < <(find "$BEX/tracks" -name '*.md' | LC_ALL=C sort) > "$STAMPED5"
  [ "$(grep -c . "$STAMPED5")" -ge 100 ]; chk $? "CONTROL: run 1 이 tar 폴백으로 실제 미러하고 배너를 찍었다 ($(grep -c . "$STAMPED5") 파일)"
  # run 2: 같은 크기·새 mtime, 그리고 **첫 트랙 디렉터리로 푸는 extract 에서만** 자는 tar 스텁 —
  # 그래야 시그널이 그 디렉터리가 bare 인 동안 떨어진다. extract 는 목적지에서 돌므로 PWD 로 가른다.
  MARK5="$ENV_DIR/tar_window"
  cat > "$STUB5/tar" <<STUBEOF
#!/bin/sh
for a in "\$@"; do
  if [ "\$a" = "xf" ]; then
    case "\$PWD" in */be/tracks/t1) : > "$MARK5"; sleep 3 ;; esac
    exec "$REALTAR5" "\$@"
  fi
done
exec "$REALTAR5" "\$@"
STUBEOF
  chmod +x "$STUB5/tar"
  for d in t1 t2 t3; do for i in $(seq 1 40); do printf 'y\n' > "$HUB/tracks/$d/f$i.md"; done; done
  # 🟥 스크립트를 **직접** 백그라운드로 띄운다. 함수로 감싸면 `$!` 는 서브셸이고, TERM 은 거기서 멈춰
  #    sync-to-be.sh 는 고아가 된 채 계속 돈다 — 그러면 레인은 「배너가 아직 없다」를 defect 로 읽는다
  #    (2026-12-21 에 이 레인을 짜면서 실제로 그렇게 오독했다: 패치된 쪽도 27 개 bare 로 나왔다).
  HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" PATH="$STUB5:$PATH" bash "$SCRIPT" --quiet >/dev/null 2>&1 &
  spid=$!
  bare5=0
  for _ in $(seq 1 600); do
    bare5=0; while IFS= read -r f; do head -1 "$f" 2>/dev/null | grep -q 'MIRROR COPY' || bare5=$((bare5+1)); done < "$STAMPED5"   # 2>/dev/null: extract 중엔 파일이 잠깐 아예 없다 — 그것도 bare 로 센다
    [ "$bare5" -ge 1 ] && break; sleep 0.1
  done
  kill -TERM "$spid" 2>/dev/null; wait "$spid"; rc=$?
  [ "$bare5" -ge 1 ]; chk $? "CONTROL: 시그널이 tar 창 안에 떨어졌다 ($bare5 개가 그 순간 배너 없음)"
  [ "$rc" = "143" ]; chk $? "죽은 런은 143 으로 끝난다 (got $rc)"
  left5=0; while IFS= read -r f; do head -1 "$f" | grep -q 'MIRROR COPY' || left5=$((left5+1)); done < "$STAMPED5"
  [ "$left5" -eq 0 ]; chk $? "tar 폴백에서도 죽은 런 뒤 bare 가 하나도 없다 ($left5 left bare)"
  [ ! -d "$BEX/.sync.lock.d" ]; chk $? "락은 tar 폴백에서도 풀렸다"
fi

echo "── L-RSF a failed rsync (exit 23, nothing copied) leaves the change visible: the next run delivers it (codex R3) ──"
new_env lrsf
: > "$ENV_DIR/tracks.list"; mkdir -p "$HUB/tracks/t1"; echo t1 >> "$ENV_DIR/tracks.list"
printf 'old\n' > "$HUB/tracks/t1/f.md"; touch -t 202001010000 "$HUB/tracks/t1/f.md"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" bash "$SCRIPT" --quiet >/dev/null 2>&1
MR="$BEX/tracks/t1/f.md"
tail -n +2 "$MR" | grep -qx 'old'; chk $? "CONTROL: run 1 mirrored the old content"
printf 'new\n' > "$HUB/tracks/t1/f.md"; touch -t 202101010000 "$HUB/tracks/t1/f.md"
STUBR="$ENV_DIR/stubbin"; mkdir -p "$STUBR"
printf '#!/bin/sh\nexit 23\n' > "$STUBR/rsync"; chmod +x "$STUBR/rsync"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" PATH="$STUBR:$PATH" bash "$SCRIPT" > "$ENV_DIR/out2" 2>&1
head -1 "$MR" | grep -q 'MIRROR COPY' && tail -n +2 "$MR" | grep -qx 'old'; chk $? "CONTROL: after the failed rsync the file is stamped and still holds the old content"
grep -q 'rsync exit 23' "$ENV_DIR/out2"; chk $? "the failed transfer is named in the log"
HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" bash "$SCRIPT" --quiet >/dev/null 2>&1
tail -n +2 "$MR" | grep -qx 'new'; chk $? "the next normal run delivered the new content (body now: $(tail -n +2 "$MR" | head -1))"

echo ""
echo "── L15 store with a non-default branch checked out → rc=15, nothing written; back on the default → syncs (2026-12-16) ──"
new_env l15
ORIG="$ENV_DIR/origin.git"; git init -q --bare "$ORIG"
printf 'seed\n' > "$BEX/seed.txt"; git -C "$BEX" add seed.txt; git -C "$BEX" commit -q -m seed; git -C "$BEX" branch -M main
git -C "$BEX" remote add origin "$ORIG"; git -C "$BEX" push -q origin main 2>/dev/null; git -C "$BEX" remote set-head origin main
[ "$(git -C "$BEX" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)" = "origin/main" ]; chk $? "FIXTURE: the store's remote names main as its default"
printf 'private\n' > "$HUB/tracks/_meta/card15.md"
git -C "$BEX" switch -q -c feature
before="$(git -C "$BEX" rev-list --count --all)"
out="$(MID=lanea run 2>&1)"; rc=$?
[ "$rc" -eq 15 ]; chk $? "feature branch checked out → refused rc=15 (got $rc)"
printf '%s' "$out" | grep -q "'feature' checked out, not its default branch 'main'"; chk $? "the refusal names both branches"
[ ! -e "$BEX/tracks-meta/card15.md" ]; chk $? "nothing was mirrored into the store"
[ "$(git -C "$BEX" rev-list --count --all)" = "$before" ]; chk $? "no commit was made on any branch"
git -C "$BEX" switch -q --detach main
MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 15 ]; chk $? "detached HEAD → refused rc=15 too (got $rc)"
git -C "$BEX" switch -q main
git -C "$BEX" tag main   # a tag with the branch's name makes `symbolic-ref --short HEAD` print «heads/main» (codex R1)
MID=lanea run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 0 ]; chk $? "KNOWN-POSITIVE: back on main (a same-name tag present) the same sync runs rc=0 (got $rc) — no over-block"
[ -f "$BEX/tracks-meta/card15.md" ] && [ "$(git -C "$BEX" log -1 --format=%s refs/heads/main)" != "seed" ]; chk $? "the file landed and was committed on main"
[ "$(git -C "$BEX" rev-list --count refs/heads/main..refs/heads/feature)" = "0" ]; chk $? "the feature branch still has no sync commit"

echo "── L15b branch switched in the store WHILE the sync runs (the 9b7c414 case) → rc=15 before git add, no commit, no push ──"
new_env l15b
ORIG="$ENV_DIR/origin.git"; git init -q --bare "$ORIG"
printf 'seed\n' > "$BEX/seed.txt"; git -C "$BEX" add seed.txt; git -C "$BEX" commit -q -m seed; git -C "$BEX" branch -M main
git -C "$BEX" remote add origin "$ORIG"; git -C "$BEX" push -q -u origin main 2>/dev/null; git -C "$BEX" remote set-head origin main
git -C "$BEX" branch feature
printf 'private\n' > "$HUB/tracks/_meta/card15b.md"
before="$(git -C "$BEX" rev-list --count --all)"; obefore="$(git -C "$ORIG" rev-list --count --all)"
mkdir "$BEX/.sync.lock.d"                                    # hold the lock: the run passes the start check on main, then waits
( MID=lanea run_loud > "$ENV_DIR/out" 2>&1; echo "$?" > "$ENV_DIR/rc" ) &
_pid=$!
wait_for_line "$ENV_DIR/out" 'destination: '; chk $? "CONTROL: the run passed the start check on main and is waiting on the lock"
git -C "$BEX" switch -q feature                              # a person switches the store's branch mid-run
rmdir "$BEX/.sync.lock.d"
wait "$_pid"
rc="$(cat "$ENV_DIR/rc" 2>/dev/null || echo none)"
[ "$rc" = "15" ]; chk $? "mid-run switch → refused rc=15 at the commit step (got $rc)"
grep -q "became 'feature' during this run" "$ENV_DIR/out"; chk $? "the refusal says the branch changed during the run"
[ "$(git -C "$BEX" rev-list --count --all)" = "$before" ]; chk $? "no commit on any branch of the store"
[ "$(git -C "$ORIG" rev-list --count --all)" = "$obefore" ]; chk $? "nothing pushed to the remote"

echo "── L-LOCK a live run keeps its lock however long it takes; a dead run's lock is still reclaimed (2026-12-24: a 153s-old LIVE lock was stolen) ──"
# Run 1 is held inside a stubbed rsync (until the lane releases it; 5 min is only the bound for a broken lane). Its lock is then aged by 10 minutes, which is what a long run looks
# like to an age-only check. Run 2 must wait and leave. rsync calls are logged per run, so «run 2 wrote
# nothing» is read from run 2's own log.
new_env llock
# This run's own copy: helpers are found by command line, and another lane run on this machine must not be counted.
mkdir -p "$ENV_DIR/scripts"; cp -R "$(dirname "$SCRIPT")/." "$ENV_DIR/scripts/"; LKSCRIPT="$ENV_DIR/scripts/sync-to-be.sh"
: > "$ENV_DIR/tracks.list"; mkdir -p "$HUB/tracks/t1"; printf 'x\n' > "$HUB/tracks/t1/f.md"; echo t1 >> "$ENV_DIR/tracks.list"
STUBK="$ENV_DIR/stubbin"; mkdir -p "$STUBK"; HOLD="$ENV_DIR/hold"; : > "$HOLD"
REALRSYNC="$(command -v rsync || echo /usr/bin/rsync)"
printf '#!/bin/sh\necho x >> "$RUN_LOG"\ni=0; while [ -e "%s" ] && [ $i -lt 1500 ]; do i=$((i+1)); sleep 0.2; done\nexec "%s" "$@"\n' "$HOLD" "$REALRSYNC" > "$STUBK/rsync"; chmod +x "$STUBK/rsync"
_lk_run(){ RUN_LOG="$1" FH_SYNC_LOCK_BEAT=1 HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" PATH="$STUBK:$PATH" bash "$LKSCRIPT"; }
# processes running this very script (the heartbeat has the same command line), polled for up to 5s
_lk_left(){ local n i; for i in $(seq 1 50); do n="$(ps -axo command= > "$ENV_DIR/ps.txt" 2>/dev/null && [ -s "$ENV_DIR/ps.txt" ] || { echo "ps-failed"; exit; }; awk -v s="bash $LKSCRIPT" '$0 == s || index($0, s " ") == 1 {n++} END {print n+0}' "$ENV_DIR/ps.txt")"; [ "$n" = "0" ] && break; sleep 0.1; done; echo "$n"; }
_lk_age_lock(){ touch -t "$(date -v-10M +%Y%m%d%H%M 2>/dev/null || date -d '10 minutes ago' +%Y%m%d%H%M)" "$BEX/.sync.lock.d"; }
: > "$ENV_DIR/r1"; : > "$ENV_DIR/r2"
_lk_run "$ENV_DIR/r1" >"$ENV_DIR/o1" 2>&1 & lk1=$!
for _ in $(seq 1 300); do [ -s "$ENV_DIR/r1" ] && break; sleep 0.1; done
[ -s "$ENV_DIR/r1" ] && [ -d "$BEX/.sync.lock.d" ]; chk $? "CONTROL: run 1 is inside its transfer and holds the lock"
_lk_age_lock; sleep 3
_lk_run "$ENV_DIR/r2" >"$ENV_DIR/o2" 2>&1; rc2=$?
! grep -q 'reclaimed a stale sync lock' "$ENV_DIR/o2"; chk $? "run 2 did not take the live lock"
grep -q 'companion store busy' "$ENV_DIR/o2" && [ "$rc2" = "0" ] && [ ! -s "$ENV_DIR/r2" ]; chk $? "run 2 waited, transferred nothing and left rc=0 (rc=$rc2, transfers=$(wc -l < "$ENV_DIR/r2" | tr -d ' '))"
[ -d "$BEX/.sync.lock.d" ]; chk $? "run 1 still holds the lock after run 2 left"
rm -f "$HOLD"; wait "$lk1"; rc1=$?
[ "$rc1" = "0" ] && [ -f "$BEX/tracks/t1/f.md" ] && [ ! -d "$BEX/.sync.lock.d" ]; chk $? "run 1 finished its copy and released the lock (rc=$rc1)"
[ "$(_lk_left)" = "0" ]; chk $? "no helper process is left after a finished run"
# Dead owner: kill -9 leaves the lock behind and no trap runs. The beat must stop by itself, or the lock would live forever.
: > "$HOLD"; : > "$ENV_DIR/r3"
RUN_LOG="$ENV_DIR/r3" FH_SYNC_LOCK_BEAT=1 HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" PATH="$STUBK:$PATH" bash "$LKSCRIPT" >/dev/null 2>&1 & lk3=$!
for _ in $(seq 1 300); do [ -s "$ENV_DIR/r3" ] && break; sleep 0.1; done
kill -9 "$lk3" 2>/dev/null; wait "$lk3" 2>/dev/null; rm -f "$HOLD"
[ -d "$BEX/.sync.lock.d" ]; chk $? "CONTROL: the killed run left its lock behind"
sleep 3; _lk_age_lock; sleep 3
lk_age=$(( $(date +%s) - $(stat -c %Y "$BEX/.sync.lock.d" 2>/dev/null || stat -f %m "$BEX/.sync.lock.d") ))
[ "$lk_age" -gt 120 ]; chk $? "the killed run's heartbeat stopped: the lock keeps ageing (${lk_age}s)"
[ "$(_lk_left)" = "0" ]; chk $? "no helper process is left after kill -9"
: > "$ENV_DIR/r4"; _lk_run "$ENV_DIR/r4" >"$ENV_DIR/o4" 2>&1; rc4=$?
grep -q 'reclaimed a stale sync lock' "$ENV_DIR/o4" && [ "$rc4" = "0" ] && [ -s "$ENV_DIR/r4" ]; chk $? "the next run reclaims the dead lock and syncs (rc=$rc4)"
# Killed but never reaped: the parent turns into a `sleep` that waits for nobody, so the owner stays a zombie and kill -0 keeps succeeding.
: > "$HOLD"; : > "$ENV_DIR/r5"
( RUN_LOG="$ENV_DIR/r5" FH_SYNC_LOCK_BEAT=1 HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea FH_BE_TRACKS_FILE="$ENV_DIR/tracks.list" PATH="$STUBK:$PATH" bash "$LKSCRIPT" >/dev/null 2>&1 & exec sleep 120 ) & lkz=$!
for _ in $(seq 1 300); do [ -s "$ENV_DIR/r5" ] && break; sleep 0.1; done
lk5="$(ps -axo pid=,ppid=,command= | awk -v p="$lkz" '$2 == p && !n++ {print $1}')"
kill -9 "$lk5" 2>/dev/null; rm -f "$HOLD"; sleep 1
lkz_n="$(ps -axo ppid=,stat= | awk -v p="$lkz" '$1 == p && $2 ~ /Z/ {n++} END {print n+0}')"
[ "$lkz_n" -gt 0 ]; chk $? "CONTROL: the killed run is an unreaped zombie"
sleep 2; _lk_age_lock; sleep 3
lk_age=$(( $(date +%s) - $(stat -c %Y "$BEX/.sync.lock.d" 2>/dev/null || stat -f %m "$BEX/.sync.lock.d") ))
[ "$lk_age" -gt 120 ]; chk $? "a zombie owner does not keep its lock fresh (${lk_age}s)"
kill "$lkz" 2>/dev/null; wait "$lkz" 2>/dev/null
# `ps` fails once, when the run records its own start time: the heartbeat must go on by pid instead of ending at the first comparison.
STUBP="$ENV_DIR/stubps"; mkdir -p "$STUBP"; REALPS="$(command -v ps)"
printf '#!/bin/sh\ncase "$*" in *lstart*) [ -e "%s/once" ] || { : > "%s/once"; exit 1; } ;; esac\nexec "%s" "$@"\n' "$STUBP" "$STUBP" "$REALPS" > "$STUBP/ps"; chmod +x "$STUBP/ps"
rm -rf "$BEX/.sync.lock.d"; : > "$HOLD"; : > "$ENV_DIR/r6"
PATH="$STUBP:$PATH" _lk_run "$ENV_DIR/r6" >/dev/null 2>&1 & lk6=$!
for _ in $(seq 1 300); do [ -s "$ENV_DIR/r6" ] && break; sleep 0.1; done
sleep 2; _lk_age_lock; sleep 3
lk_age=$(( $(date +%s) - $(stat -c %Y "$BEX/.sync.lock.d" 2>/dev/null || stat -f %m "$BEX/.sync.lock.d") ))
[ -e "$STUBP/once" ] && [ "$lk_age" -lt 120 ]; chk $? "a run whose start time could not be read still keeps its lock fresh (${lk_age}s)"
rm -f "$HOLD"; wait "$lk6" 2>/dev/null

echo "── LSN secret-shape notice on the files a sync copies: one hit · one clean · no pattern file (AQ-20261213-1, notice only) ──"
# The key-shaped token is built at run time so this lane file itself never carries one.
SN_TOK="$(printf 'AKIA%s' 'QWERTYUIOPASDFGH')"
new_env lsn1
printf 'note\nkey = %s\n' "$SN_TOK" > "$HUB/tracks/_meta/sn_hit.md"
printf 'clean note\nexample AKIAIOSFODNN7EXAMPLE\n' > "$HUB/tracks/_meta/sn_clean.md"
sn_out="$(MID=lanea run 2>&1)"
[ -f "$BEX/tracks-meta/sn_hit.md" ]; chk $? "CONTROL: the run copied the matching file anyway (notice, never a block)"
printf '%s' "$sn_out" | grep -q 'secret-shape notice.*tracks-meta: 1 file(s) matched, 2 of 2 scanned'; chk $? "known-positive: exactly one file reported as matched, both files scanned"
printf '%s' "$sn_out" | grep -q '^     sn_hit.md$'; chk $? "the matching file is named by path"
printf '%s' "$sn_out" | grep -q '^     sn_clean.md$'; [ $? -ne 0 ]; chk $? "known-negative: the clean file (public placeholder key only) is not named"
printf '%s' "$sn_out" | grep -qF "$SN_TOK"; [ $? -ne 0 ]; chk $? "the matched value is never printed"
sn_out2="$(MID=lanea run 2>&1)"
printf '%s' "$sn_out2" | grep -q 'secret-shape notice.*matched'; [ $? -ne 0 ]; chk $? "an unchanged file is not scanned again on the next sync (changed files only)"
new_env lsn2
printf 'clean note\n' > "$HUB/tracks/_meta/sn_clean2.md"
sn_out3="$(HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea bash "$SCRIPT" 2>&1)"
printf '%s' "$sn_out3" | grep -q 'secret-shape notice → .*tracks-meta: 0 file(s) matched, 1 of 1 scanned'; chk $? "clean-only sync: 0 matched is said only together with how many files were scanned"
new_env lsn3
printf 'note\nkey = %s\n' "$SN_TOK" > "$HUB/tracks/_meta/sn_hit3.md"
sn_out4="$(FH_SYNC_SECRET_PATTERNS="$ENV_DIR/no-such-patterns" HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea bash "$SCRIPT" 2>&1)"   # not --quiet: a «0 matched» log line must be visible to be refused
printf '%s' "$sn_out4" | grep -q 'secret-shape notice → .*tracks-meta: UNMEASURED — pattern defaults missing'; chk $? "no pattern file: UNMEASURED with the reason"
printf '%s' "$sn_out4" | grep -q 'file(s) matched'; [ $? -ne 0 ]; chk $? "no pattern file: no 'N file(s) matched' line (never a 0)"
[ -f "$BEX/tracks-meta/sn_hit3.md" ]; chk $? "no pattern file: the sync still completed"
new_env lsn4
printf 'a\n' > "$HUB/tracks/_meta/sn_a.md"; printf 'b\n' > "$HUB/tracks/_meta/sn_b.md"
sn_out5="$(FH_SYNC_SECRET_SCAN_MAX=1 MID=lanea run 2>&1)"
printf '%s' "$sn_out5" | grep -q 'secret-shape notice → .*tracks-meta: UNMEASURED for 1 file(s) past the cap FH_SYNC_SECRET_SCAN_MAX=1'; chk $? "past the scan cap: the unscanned remainder is named UNMEASURED, not folded into 0"
new_env lsn5
printf 'a\n' > "$HUB/tracks/_meta/sn_c.md"
sn_out6="$(FH_SYNC_SECRET_SCAN_MAX=0 HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea bash "$SCRIPT" 2>&1)"
printf '%s' "$sn_out6" | grep -q 'tracks-meta: UNMEASURED for 1 file(s) past the cap'; chk $? "cap 0: the one file is named UNMEASURED"
printf '%s' "$sn_out6" | grep -q 'tracks-meta: 0 file(s) matched'; [ $? -ne 0 ]; chk $? "cap 0: no «0 file(s) matched» line for a scan that read nothing (codex R1)"
new_env lsn6
printf 'key = %s\n' "$SN_TOK" > "$HUB/tracks/_meta/$SN_TOK.md"
sn_out7="$(MID=lanea run 2>&1)"
printf '%s' "$sn_out7" | grep -q 'tracks-meta: 1 file(s) matched'; chk $? "CONTROL: a file whose own name has a key shape is still counted"
printf '%s' "$sn_out7" | grep -q '(a path withheld: its name has a key shape)'; chk $? "its name is withheld in the notice"
printf '%s' "$sn_out7" | grep -F "$SN_TOK" | grep -q 'secret-shape\|^     '; [ $? -ne 0 ]; chk $? "the value does not reach the notice through the file name (codex R1)"
new_env lsn7
printf 'key = %s\n' "$SN_TOK" > "$HUB/tracks/_meta/sn_hit7.md"
# a failing mktemp on PATH: a bad TMPDIR is not portable (macOS mktemp falls back to its own temp dir)
mkdir -p "$ENV_DIR/stubmk"; printf '#!/bin/sh\nexit 1\n' > "$ENV_DIR/stubmk/mktemp"; chmod +x "$ENV_DIR/stubmk/mktemp"
sn_out8="$(PATH="$ENV_DIR/stubmk:$PATH" MID=lanea run 2>&1)"; sn_rc8=$?
printf '%s' "$sn_out8" | grep -q 'tracks-meta: UNMEASURED — mktemp failed'; chk $? "mktemp failure: UNMEASURED with the reason"
[ "$sn_rc8" -eq 0 ] && [ -f "$BEX/tracks-meta/sn_hit7.md" ]; chk $? "mktemp failure: the sync still completes rc=0 (codex R1)"
# codex R2 (2026-12-29), one lane per fix:
# R2-1 the scan reads the COPIED file: an rsync stub copies, then rewrites the SOURCE clean before the notice runs
new_env lsn8
printf 'key = %s\n' "$SN_TOK" > "$HUB/tracks/_meta/sn_toctou.md"
mkdir -p "$ENV_DIR/stubrs"; REALRS="$(command -v rsync)"
printf '#!/bin/sh\n"%s" "$@"; rc=$?\nif [ ! -e "%s/once" ] && [ -f "%s/tracks/_meta/sn_toctou.md" ]; then : > "%s/once"; printf "clean\\n" > "%s/tracks/_meta/sn_toctou.md"; fi\nexit $rc\n' \
  "$REALRS" "$ENV_DIR/stubrs" "$HUB" "$ENV_DIR/stubrs" "$HUB" > "$ENV_DIR/stubrs/rsync"; chmod +x "$ENV_DIR/stubrs/rsync"
sn_o9="$(PATH="$ENV_DIR/stubrs:$PATH" MID=lanea run 2>&1)"
[ -e "$ENV_DIR/stubrs/once" ] && grep -qF "$SN_TOK" "$BEX/tracks-meta/sn_toctou.md"; chk $? "CONTROL: the stub ran and the copied file holds the key while the source is clean"
printf '%s' "$sn_o9" | grep -q 'tracks-meta: 1 file(s) matched'; chk $? "R2-1: the notice reports the key in the copied file, not the rewritten source"
# R2-2 a file named exactly «-» is a file, not stdin
new_env lsn9
printf 'key = %s\n' "$SN_TOK" > "$HUB/tracks/_meta/-"
sn_o10="$(MID=lanea run 2>&1 </dev/null)"
printf '%s' "$sn_o10" | grep -q 'tracks-meta: 1 file(s) matched'; chk $? "R2-2: a file named - is scanned as a file"
# R2-3 no rsync and stderr closed: the notice must not end the sync
new_env lsn10
printf 'note\n' > "$HUB/tracks/_meta/sn_tar.md"
NORS="$ENV_DIR/norsync"; mkdir -p "$NORS"
for _d in /bin /usr/bin /usr/sbin /sbin; do for _f in "$_d"/*; do _b="${_f##*/}"; [ "$_b" = rsync ] || [ -e "$NORS/$_b" ] || ln -s "$_f" "$NORS/$_b" 2>/dev/null; done; done
if PATH="$NORS" command -v rsync >/dev/null 2>&1; then
  unm "R2-3: could not build a PATH without rsync"
else
  ( PATH="$NORS" HOME="$ENV_DIR/home" HUB_DIR="$HUB" BE_DIR="$BEX" FH_MACHINE_ID=lanea "$NORS/bash" "$SCRIPT" --quiet >/dev/null 2>&- ); sn_rc11=$?
  [ "$sn_rc11" -eq 0 ] && [ -f "$BEX/tracks-meta/sn_tar.md" ]; chk $? "R2-3: no rsync + closed stderr: the tar-fallback sync still completes rc=0 (rc=$sn_rc11)"
fi
# R2-4 a non-ASCII name under LC_ALL=C (openrsync and rsync print it as \#ooo escapes)
new_env lsn11
SN_KO="$(printf '\355\225\234_hit.md')"
printf 'key = %s\n' "$SN_TOK" > "$HUB/tracks/_meta/$SN_KO"
sn_o12="$(LC_ALL=C MID=lanea run 2>&1)"
printf '%s' "$sn_o12" | grep -q 'tracks-meta: 1 file(s) matched'; chk $? "R2-4: a non-ASCII file name is decoded and scanned"
printf '%s' "$sn_o12" | grep -q 'UNMEASURED'; [ $? -ne 0 ]; chk $? "R2-4: and nothing is left UNMEASURED for it"
# R2-5 a cap written with a leading zero is decimal
new_env lsn12
printf 'key = %s\n' "$SN_TOK" > "$HUB/tracks/_meta/sn_cap08.md"
sn_o13="$(FH_SYNC_SECRET_SCAN_MAX=08 MID=lanea run 2>&1)"
printf '%s' "$sn_o13" | grep -q 'tracks-meta: 1 file(s) matched, 1 of 1 scanned'; chk $? "R2-5: FH_SYNC_SECRET_SCAN_MAX=08 is read as 8"

if [ "$UNM" -gt 0 ]; then echo "════ lanes: $PASS passed · $FAIL failed · $UNM unmeasured (위 ⚪ 줄이 이름을 댄다) ════"
else echo "════ lanes: $PASS passed · $FAIL failed ════"; fi
[ "$FAIL" -eq 0 ]
