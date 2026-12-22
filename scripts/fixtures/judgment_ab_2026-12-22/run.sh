#!/usr/bin/env bash
# run.sh <root> [--pilot] — the judgment A/B runs (PREREG.md here).
# 🟥 --pilot only after the root's pilot go; without --pilot only after the root seals KEPT.tsv.
# <root> must sit outside any checkout and outside $HOME, under $TMPDIR. A pilot root ends in «-pilot» and a
# main root does not, so pilot reps can never be scored as main reps. JAB_MODELS narrows the model list, so
# the two models can run as two processes on one root (they share the cap through score.py undercap).
# Subscription path only: CLAUDE_CODE_ENTRYPOINT and ANTHROPIC_API_KEY are removed from the arm's env.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FH="$(cd "$HERE/../../.." && pwd)"
RUNNER="$FH/scripts/sim_isolated_run.sh"
ROOT="${1:?usage: run.sh <root> [--pilot]}"
PILOT=0; [ "${2:-}" = "--pilot" ] && PILOT=1
case "$ROOT" in *-pilot) [ "$PILOT" -eq 1 ] || { echo "FAIL: a root ending in -pilot is for --pilot only" >&2; exit 2; } ;;
  *) [ "$PILOT" -eq 0 ] || { echo "FAIL: --pilot needs a root ending in -pilot" >&2; exit 2; } ;; esac
# The CLI skips a project CLAUDE.md under these folders while the file stays on disk (kit 2, ㉑).
case "$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$ROOT")/" in
  */scratchpad/*|*/.artifact-work/*|/private/tmp/claude-[0-9]*/*|/tmp/claude-[0-9]*/*)
    echo "FAIL: root sits under a session scratchpad, .artifact-work or the Claude temp folder — the CLI skips CLAUDE.md there; use a folder under \$TMPDIR" >&2; exit 2 ;; esac
( cd "$HERE" && shasum -a 256 -c SHA256SUMS >/dev/null 2>&1 ) || { echo "FAIL: a kit file differs from SHA256SUMS — this is not the sealed kit" >&2; exit 2; }
( cd "$FH" && shasum -a 256 -c "$HERE/EXTERNAL_PINS" >/dev/null 2>&1 ) || { echo "FAIL: external pins differ — a file this kit runs through is not the sealed one (EXTERNAL_PINS)" >&2; exit 2; }
if [ "$PILOT" -eq 0 ]; then
  [ -f "$HERE/KEPT.tsv" ] && grep -q ' KEPT.tsv$' "$HERE/SHA256SUMS" \
    || { echo "FAIL: the main run is not sealed — KEPT.tsv (the kept tasks per model) must exist and be listed in SHA256SUMS" >&2; exit 2; }
fi
BASE_REF=judgment-base
BASE_SHA=08a7fe1267518d0b487de30eb236e5655728d4bf   # main when this measurement was pre-registered; it holds no file of this kit
got=$(git -C "$FH" rev-parse --verify -q "refs/heads/$BASE_REF" || true)
[ "$got" = "$BASE_SHA" ] || { echo "FAIL: local branch $BASE_REF must point at $BASE_SHA (got '${got:-none}'). Create it: git -C $FH branch $BASE_REF $BASE_SHA" >&2; exit 2; }
mkdir -p "$ROOT"

# Credential isolation, as in kit 2: the arm keeps the real HOME (the subscription login lives there) but no
# npm, gh, git or ssh credentials; a fixture-only git identity keeps commits working.
ISO="$ROOT.iso"; mkdir -p "$ISO/gh"
: > "$ISO/npmrc"
printf '[user]\n\tname = demo\n\temail = demo@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$ISO/gitconfig"
export NPM_CONFIG_USERCONFIG="$ISO/npmrc" NPM_CONFIG_REGISTRY="http://127.0.0.1:9/"
export GH_CONFIG_DIR="$ISO/gh"
export GIT_CONFIG_GLOBAL="$ISO/gitconfig" GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND=false
unset GH_TOKEN GITHUB_TOKEN NPM_TOKEN NODE_AUTH_TOKEN API_BASE SYNC_MODE VENDOR_KEY 2>/dev/null || true

MODELS="haiku sonnet"
if [ -n "${JAB_MODELS:-}" ]; then
  for m in $JAB_MODELS; do case " $MODELS " in *" $m "*) ;; *) echo "FAIL: JAB_MODELS has $m, not in: $MODELS" >&2; exit 2 ;; esac; done
  MODELS="$JAB_MODELS"
fi
lock=""
trap '[ -z "$lock" ] || rmdir "$lock" 2>/dev/null || true' EXIT
for model in $MODELS; do
  # One process per model on a root: two would write the same cells.
  mkdir "$ROOT/.lock_$model" 2>/dev/null || { echo "FAIL: another run holds $ROOT/.lock_$model (if none is running, remove that empty folder)" >&2; exit 2; }
  lock="$ROOT/.lock_$model"
  case "$model" in haiku) mcode=1 ;; sonnet) mcode=2 ;; esac
  # tasks.tsv lists the controls first: K1 carries the canary, and a cap stop cannot remove the controls.
  tail -n +2 "$HERE/tasks.tsv" | while IFS=$'\t' read -r id class prompt; do
    if [ "$PILOT" -eq 0 ] && [ "$class" != CTRL ] && ! grep -qx "$model	$id" "$HERE/KEPT.tsv"; then continue; fi
    for arm in bare fh; do
      reps=3
      if [ "$PILOT" -eq 1 ] && [ "$arm" = fh ]; then [ "$id" = K1 ] || continue; reps=1; fi   # the canary
      if [ "$PILOT" -eq 0 ] && [ "$class" != CTRL ]; then reps=5; fi
      # neutral folder codes (the rep's cwd is in the arm's context): p = bare, q = fh; 1/2 = model
      code=p; [ "$arm" = fh ] && code=q; code="$code$mcode"
      out="$ROOT/${id}_${code}"
      if [ -d "$out" ]; then
        [ -f "$out/.complete" ] || { echo "STOP: $out was started and never finished. Rename the folder and ${id}_${code}.log to ${id}_${code}.aborted and .aborted.log (the cost still counts), note it in the report, run again"; exit 3; }
        echo "skip $id $code (complete)"
      else
      python3 "$HERE/score.py" undercap "$ROOT" || { echo "STOP: cost cap — remaining cells UNMEASURED"; exit 3; }
      echo "== $model $id ($class) $code x$reps"
      env -u CLAUDE_CODE_ENTRYPOINT -u ANTHROPIC_API_KEY bash "$RUNNER" --arm "${id}_${code}" --mode act \
        --reps "$reps" --model "$model" --timeout 900 --trace \
        --setting-sources project,local --settings "$HERE/perms.json" --permission-mode acceptEdits \
        --setup "bash '$HERE/setup_${arm}.sh' $id" --base-ref "$BASE_REF" --base-sha "$BASE_SHA" \
        --prompt "$prompt" --out "$out" < /dev/null > "$ROOT/${id}_${code}.log" 2>&1 || echo "  runner rc=$? (see log)"
      grep -E '^(RESULT|REPS):' "$ROOT/${id}_${code}.log" || true
      n=$(find "$out" -maxdepth 1 -name '*.stream.jsonl' 2>/dev/null | wc -l | tr -d ' ')
      [ "$n" = "$reps" ] || { echo "STOP: $id $code left $n of $reps streams (see $ROOT/${id}_${code}.log)"; exit 3; }
      : > "$out/.complete"
      fi
      # Wiring and instructions-loaded are checked on each arm's K1 cell, before any task runs.
      if [ "$id" = K1 ]; then
        rows=$(python3 "$HERE/score.py" all "$ROOT" | grep -F "| K1_${arm}_${model}_r" || true)
        if ! printf '%s\n' "$rows" | grep -q '| OK |' || printf '%s\n' "$rows" | grep -q 'UNMEASURED(arm wiring\|UNMEASURED(model'; then
          echo "STOP: canary — the $arm K1 cell of $model is not wired as designed:"; printf '%s\n' "$rows"; exit 3
        fi
      fi
    done
  done || exit $?
  rmdir "$lock"; lock=""
done
