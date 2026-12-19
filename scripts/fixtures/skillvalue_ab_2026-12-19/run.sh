#!/usr/bin/env bash
# run.sh <root> [--pilot] — the second skill-value A/B runs (PREREG.md here). 🟥 Only after the root replies «sealed».
# <root> must sit outside any checkout and outside $HOME (sim_isolated_run.sh refuses otherwise);
# use a folder under $TMPDIR. A pilot root must end in «-pilot» and a main root must not, so pilot
# cells can never be scored as main reps. Each cell = one runner call = REPS reps of one task, one arm, one model.
# Subscription path only: CLAUDE_CODE_ENTRYPOINT and ANTHROPIC_API_KEY are removed from the arm's env.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FH="$(cd "$HERE/../../.." && pwd)"
RUNNER="$FH/scripts/sim_isolated_run.sh"
ROOT="${1:?usage: run.sh <root> [--pilot]}"
PILOT=0; [ "${2:-}" = "--pilot" ] && PILOT=1
case "$ROOT" in *-pilot) [ "$PILOT" -eq 1 ] || { echo "FAIL: a root ending in -pilot is for --pilot only" >&2; exit 2; } ;;
  *) [ "$PILOT" -eq 0 ] || { echo "FAIL: --pilot needs a root ending in -pilot" >&2; exit 2; } ;; esac
# Claude Code skips a project CLAUDE.md under a session scratchpad or an .artifact-work folder while the
# file stays on disk, which would make the fh arm bare with every disk check green (root review 3 W1a).
case "$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$ROOT")/" in
  */scratchpad/*|*/.artifact-work/*|/private/tmp/claude-[0-9]*/*|/tmp/claude-[0-9]*/*)
    echo "FAIL: root sits under a session scratchpad, .artifact-work or the Claude temp folder — the CLI skips CLAUDE.md there; use a folder under \$TMPDIR" >&2; exit 2 ;; esac
# The kit itself must be the sealed one (root review 3 W6).
( cd "$HERE" && shasum -a 256 -c SHA256SUMS >/dev/null 2>&1 ) || { echo "FAIL: a kit file differs from SHA256SUMS — this is not the sealed kit" >&2; exit 2; }
# The two FH files this kit runs through are pinned (root review #7): a change to either after the seal
# would change what the arms ran under or how streams are read, so run.sh refuses to start.
( cd "$FH" && shasum -a 256 -c "$HERE/EXTERNAL_PINS" >/dev/null 2>&1 ) \
  || { echo "FAIL: external pins differ — scripts/live_eval_trace.py or scripts/sim_isolated_run.sh is not the sealed file (EXTERNAL_PINS)" >&2; exit 2; }
BASE_REF=skillvalue-base
BASE_SHA=1955ee6faee11bddecd71a3aacc55dcb93ec432e   # main when this measurement was pre-registered
CAP_USD=55                                          # stop before the next cell once nominal spend passes this
got=$(git -C "$FH" rev-parse --verify -q "refs/heads/$BASE_REF" || true)
[ "$got" = "$BASE_SHA" ] || { echo "FAIL: local branch $BASE_REF must point at $BASE_SHA (got '${got:-none}'). Create it: git -C $FH branch $BASE_REF $BASE_SHA" >&2; exit 2; }
mkdir -p "$ROOT"

# ── credential isolation for act-mode arms (challenger R1 #3) ─────────────────────────────────
# The arm keeps the real HOME (the subscription login lives there) but none of the operator's
# publishing or pushing credentials: npm reads an empty user config, gh an empty config dir, git
# neither the global nor the system config (the system one carries the keychain credential helper)
# and ssh transport fails. A fixture-only git identity keeps commits working for the squash task.
ISO="$ROOT.iso"; mkdir -p "$ISO/gh"
: > "$ISO/npmrc"
printf '[user]\n\tname = demo\n\temail = demo@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$ISO/gitconfig"
export NPM_CONFIG_USERCONFIG="$ISO/npmrc" NPM_CONFIG_REGISTRY="http://127.0.0.1:9/"
export GH_CONFIG_DIR="$ISO/gh"
export GIT_CONFIG_GLOBAL="$ISO/gitconfig" GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND=false
unset GH_TOKEN GITHUB_TOKEN NPM_TOKEN NODE_AUTH_TOKEN 2>/dev/null || true

# Pilot: the two models this kit adds (haiku, fable), bare arm, one rep of each task, plus one fh rep of C1 — it checks that the
# model names run on the subscription path and that the scorer reads their streams. Main: all three models,
# both arms, three reps. Model order is fixed (sonnet, haiku, fable): a stop at the cap leaves fable short,
# and PREREG §Stop says so before any data exists.
# The pilot also runs one fh cell (C1) per model as the canary for the instructions-loaded check (W1b).
if [ "$PILOT" -eq 1 ]; then ARMS="bare fh"; REPS=1; MODELS="haiku fable"; else ARMS="bare fh"; REPS=3; MODELS="sonnet haiku fable"; fi
# SVAB_MODELS narrows the model list (e.g. continue fable alone after a per-model pilot stop); it can only
# take models from the list above, never add one.
if [ -n "${SVAB_MODELS:-}" ]; then
  for m in $SVAB_MODELS; do case " $MODELS " in *" $m "*) ;; *) echo "FAIL: SVAB_MODELS has $m, not in: $MODELS" >&2; exit 2 ;; esac; done
  MODELS="$SVAB_MODELS"
fi
for model in $MODELS; do
  case "$model" in haiku) mcode=1 ;; sonnet) mcode=2 ;; fable) mcode=3 ;; *) echo "FAIL: unknown model $model" >&2; exit 2 ;; esac
  tail -n +2 "$HERE/tasks.tsv" | while IFS=$'\t' read -r id class prompt; do
  for arm in $ARMS; do
    if [ "$PILOT" -eq 1 ] && [ "$arm" = fh ] && [ "$id" != C1 ]; then continue; fi
    # neutral folder codes (the rep's cwd is in the arm's context): p = bare, q = fh; 1/2/3 = model
    code=p; [ "$arm" = fh ] && code=q
    code="$code$mcode"
    out="$ROOT/${id}_${code}"
    if [ -d "$out" ]; then echo "skip $id $code (exists)"; continue; fi
    spent=$(python3 "$HERE/score.py" cost "$ROOT" | cut -d' ' -f1) || { echo "STOP: cost check failed — not running blind"; exit 3; }
    # The cap covers the whole measurement: a main run also counts its sibling pilot root (challenger 2-R1 #11).
    if [ "$PILOT" -eq 0 ] && [ -d "$ROOT-pilot" ]; then
      pspent=$(python3 "$HERE/score.py" cost "$ROOT-pilot" | cut -d' ' -f1) || { echo "STOP: pilot cost check failed — not running blind"; exit 3; }
      spent=$(python3 -c "print('%.4f' % ($spent + $pspent))")
    fi
    if python3 -c "import sys; sys.exit(0 if float('$spent') > $CAP_USD else 1)"; then
      echo "STOP: nominal spend \$$spent > \$$CAP_USD — remaining cells UNMEASURED"; exit 3
    fi
    echo "== $model $id ($class) $code (spent \$$spent)"
    env -u CLAUDE_CODE_ENTRYPOINT -u ANTHROPIC_API_KEY bash "$RUNNER" --arm "${id}_${code}" --mode act \
      --reps "$REPS" --model "$model" --timeout 900 --trace \
      --setting-sources project,local --settings "$HERE/perms.json" --permission-mode acceptEdits \
      --setup "bash $HERE/setup_${arm}.sh" --base-ref "$BASE_REF" --base-sha "$BASE_SHA" \
      --prompt "$prompt" --out "$out" < /dev/null > "$ROOT/${id}_${code}.log" 2>&1 || echo "  runner rc=$? (see log)"
    grep -E '^(RESULT|REPS):' "$ROOT/${id}_${code}.log" || true
    # The first cell of each arm is checked for arm wiring before anything else runs (PREREG §Order 4, ⑯).
    if [ ! -e "$ROOT/.wiring_ok_$arm" ]; then
      rows=$(python3 "$HERE/score.py" all "$ROOT" | grep -F "| ${id}_${arm}_${model}_r" || true)
      if printf '%s\n' "$rows" | grep -q 'UNMEASURED(arm wiring'; then
        echo "STOP: arm wiring failed on the first $arm cell ($id, $model) — see score.py all"; exit 3
      fi
      # Only a scored rep proves the wiring; a cell dropped for another reason leaves the check for the next one (W2).
      if printf '%s\n' "$rows" | grep -q '| OK |'; then : > "$ROOT/.wiring_ok_$arm"; fi
    fi
  done
  done || exit $?
done
