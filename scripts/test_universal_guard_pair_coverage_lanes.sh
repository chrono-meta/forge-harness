#!/usr/bin/env bash
# test_universal_guard_pair_coverage_lanes.sh — the pair-coverage check in universal_guard_check.sh
# (Pair 10: every HIGH row of .claude/rules/.public-surface-patterns.defaults is matched by a BLOCK
# case) must turn red when a HIGH row with no matching case is added, and stay green on the file as
# shipped.
#
# Each lane runs the anchor in a throwaway repo holding the four files it reads: the hook, the
# defaults, the scan library and the anchor itself, copied from this working tree.
#   PC1  control — defaults as shipped                      → rc 0, «N/N HIGH rows each matched»
#   PC2  one HIGH row no case can match is appended          → rc 1, that row named
#   PC3  a HIGH row that LOOKS paired (an existing prefix, AKIA, with one more character than the
#        AKIA fixture has) is appended — a count or prefix check would call it covered → rc 1
#   PC4  the shipped defaults with CRLF line endings          → still N/N paired (the scanner strips CR)
# PC1 is what keeps PC2/PC3 honest: if the throwaway copy could not run the anchor at all, PC2 and
# PC3 would be red for the wrong reason and PC1 would be red with them.
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
set -uo pipefail
REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
FILES=(templates/.git-hooks/pre-commit .claude/rules/.public-surface-patterns.defaults
       scripts/psa_scan_lib.sh scripts/universal_guard_check.sh)
TMPROOT=$(mktemp -d) || { echo "FATAL: mktemp"; exit 10; }
trap 'rm -rf "$TMPROOT"' EXIT
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf '  ✅ %s\n' "$*"; }
bad() { FAIL=$((FAIL+1)); printf '  ❌ %s\n' "$*"; }

mkcopy() {  # $1 = name → echoes the copy's path
  local d="$TMPROOT/$1" f
  for f in "${FILES[@]}"; do
    mkdir -p "$d/$(dirname "$f")" || return 1
    cp "$REPO_ROOT/$f" "$d/$f" || return 1
  done
  ( cd "$d" && git init -q && git -c user.name=fixture -c user.email=fixture@example.invalid \
      -c commit.gpgsign=false commit -q --allow-empty -m seed ) >/dev/null 2>&1 || return 1
  printf '%s' "$d"
}
run_anchor() {  # $1 = copy → sets OUT / RC
  case "${1:-}" in "$TMPROOT"/*) : ;; *) echo "FATAL: run outside the fixture root: '${1:-}'"; exit 10 ;; esac
  OUT="$(cd "$1" && env -u GIT_INDEX_FILE -u GIT_DIR -u GIT_WORK_TREE bash scripts/universal_guard_check.sh 2>&1)"
  RC=$?
}

echo "── universal-guard pair coverage (Pair 10) ─────────────────────────────────────"
NHIGH=$(grep -c '^HIGH	' "$REPO_ROOT/.claude/rules/.public-surface-patterns.defaults" || true)
[ "${NHIGH:-0}" -gt 0 ] || { echo "FATAL: no HIGH row in the shipped defaults — nothing to measure"; exit 10; }

d=$(mkcopy pc1) || { echo "FATAL: copy pc1"; exit 10; }
run_anchor "$d"
if [ "$RC" = 0 ] && printf '%s' "$OUT" | grep -qF "✅ $NHIGH/$NHIGH HIGH rows each matched by a BLOCK case"; then
  ok "PC1 control — shipped defaults: $NHIGH/$NHIGH HIGH rows paired, rc 0"
else
  bad "PC1 control — shipped defaults, expected rc 0 and $NHIGH/$NHIGH paired, got rc=$RC"
  printf '%s\n' "$OUT" | tail -15 | sed 's/^/        /'
fi

d=$(mkcopy pc2) || { echo "FATAL: copy pc2"; exit 10; }
printf 'HIGH\tzzunpairedsecret[0-9]{8}\n' >> "$d/.claude/rules/.public-surface-patterns.defaults"
run_anchor "$d"
if [ "$RC" = 1 ] && printf '%s' "$OUT" | grep -qF 'HIGH row with no BLOCK case that matches it: zzunpairedsecret[0-9]{8}'; then
  ok "PC2 unpaired HIGH row appended → rc 1, the row is named"
else
  bad "PC2 unpaired HIGH row appended — expected rc 1 naming the row, got rc=$RC"
  printf '%s\n' "$OUT" | tail -15 | sed 's/^/        /'
fi

d=$(mkcopy pc3) || { echo "FATAL: copy pc3"; exit 10; }
printf 'HIGH\tAKIA[0-9A-Z]{17}\n' >> "$d/.claude/rules/.public-surface-patterns.defaults"
run_anchor "$d"
if [ "$RC" = 1 ] && printf '%s' "$OUT" | grep -qF 'HIGH row with no BLOCK case that matches it: AKIA[0-9A-Z]{17}'; then
  ok "PC3 look-alike HIGH row (AKIA prefix, one char longer than any fixture) → rc 1, named"
else
  bad "PC3 look-alike HIGH row — expected rc 1 naming the row, got rc=$RC"
  printf '%s\n' "$OUT" | tail -15 | sed 's/^/        /'
fi

# PC4 — the same shipped defaults with CRLF line endings. The scanner strips a trailing CR before it
# uses a row (psa_load), so every row is still paired; a coverage check that kept the CR would call
# all of them unpaired — red for a file the scanner reads fine (codex R1, 2026-12-26).
d=$(mkcopy pc4) || { echo "FATAL: copy pc4"; exit 10; }
sed 's/$/\r/' "$REPO_ROOT/.claude/rules/.public-surface-patterns.defaults" > "$d/.claude/rules/.public-surface-patterns.defaults"
if ! grep -q $'\r$' "$d/.claude/rules/.public-surface-patterns.defaults"; then
  bad "PC4 setup — the CRLF copy has no CR; the lane would measure nothing"
else
  run_anchor "$d"
  if printf '%s' "$OUT" | grep -qF "✅ $NHIGH/$NHIGH HIGH rows each matched by a BLOCK case" \
     && ! printf '%s' "$OUT" | grep -qF 'HIGH row with no BLOCK case'; then
    ok "PC4 CRLF defaults → every HIGH row still paired"
  else
    bad "PC4 CRLF defaults — expected $NHIGH/$NHIGH paired and no unpaired row (anchor rc=$RC)"
    printf '%s\n' "$OUT" | grep -E 'HIGH|❌' | head -15 | sed 's/^/        /'
  fi
fi

echo "universal-guard pair-coverage lanes: PASS $PASS · FAIL $FAIL"
[ "$FAIL" -eq 0 ] || exit 1
exit 0
