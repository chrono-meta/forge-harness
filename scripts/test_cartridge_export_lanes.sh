#!/usr/bin/env bash
# Lanes for scripts/cartridge_export.py — the public cartridge repository is a generated copy of FH, and a copy that
# drifts from FH is named file by file.
# The FH side is a scratch git repo holding this tree's export sources (the plugins/cart-* folders, LICENSE,
# docs/cartridges/, the marketplace listing), copied from the working tree and committed. The public side is a
# scratch git repo holding that copy's build, committed. Each differing arm changes exactly one thing.
#   L0  build → verify SAME; a second build exits 0 and matches the first in every path, byte and mode
#   L1  independent oracle (not the script's own compare): every committed plugins/cart-* file is in the build with
#       the same bytes and the mode git records; README.md equals the template with its marker line replaced by the
#       docs table (plugins/ links), byte for byte; the marketplace's plugins list is FH's cartridge entries
#       unchanged; nothing else is in the build
#   P1–P5  public side changed and committed: a cartridge file edited · a file added · a file removed · an
#       executable bit dropped · a marketplace version changed → DIFFERS, naming that file
#   P6  public side changed but NOT committed → SAME (readers get what is committed)
#   P7  a file replaced by a committed symlink to identical-looking text → DIFFERS (not-file)
#   P8  a `git replace` ref over a committed public blob → not followed: SAME
#   F1–F2  FH side changed and committed after the build: a cartridge file · a number in the docs table → the old
#       public tree DIFFERS on that file
#   F3  FH gains a cartridge folder the docs table does not name → build refused, verify UNMEASURED (rc 2)
#   F4  an executable bit dropped and committed in FH → the old public tree DIFFERS (mode)
#   F5  an uncommitted FH edit, and a committed file deleted only in FH's working tree → neither is read: verify SAME,
#       and a build equals the first one
#   F6  FH's marketplace listing committed as broken JSON → build refused, verify UNMEASURED (rc 2), no traceback
#   F7  a submodule committed where a cartridge folder would be → build refused, verify UNMEASURED
#   R1–R5  refusals (R2b, R2c included): build into a non-empty folder · into an empty folder inside a git checkout ·
#       inside FH · into a missing folder under a clone's .git ·
#       verify a folder inside a checkout · verify a folder that is no checkout (rc 2, never SAME) · and verify run
#       with an inherited GIT_DIR still compares the two repositories it was given
# Nothing here reads or writes a real clone of the public repository.
# Exit 0 = all lanes pass · 1 = a lane failed · 2 = could not be measured here (no git or python3).
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="${CARTRIDGE_EXPORT_ROOT:-$(cd "$HERE/.." && pwd)}"
PY=python3
EXP="$HERE/cartridge_export.py"
command -v git >/dev/null 2>&1 && command -v "$PY" >/dev/null 2>&1 || { echo "NOT EXERCISED: git or python3 missing (exit 2, not a pass)"; exit 2; }
pass=0; fail=0
ok(){ pass=$((pass+1)); echo "  ✅ $1"; }
bad(){ fail=$((fail+1)); echo "  ❌ $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | tail -8 | sed 's/^/     /'; return 0; }
G(){ git -c user.name=lane -c user.email=lane@example.invalid -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"; }

T="$(mktemp -d "${TMPDIR:-/tmp}/cart_export_lanes.XXXXXX")"; trap 'chmod -R u+w "$T" 2>/dev/null; rm -rf "$T"' EXIT

# ── the FH side: this tree's export sources, committed in a scratch repo ─────────────────────────────────────────
mkdir -p "$T/fh"
( cd "$ROOT" && git ls-files -z -- 'plugins/cart-*' LICENSE docs/cartridges .claude-plugin/marketplace.json ) > "$T/src.lst" \
  || { echo "NOT EXERCISED: $ROOT is not a git checkout (exit 2)"; exit 2; }
# Copy the listed sources into $T/fh keeping their relative paths and their mode bits.
# 🟥 rsync is NOT on every machine this suite runs on — a fresh cloud container has none — and with
# rsync as the only stager the suite exits 2 before lane L0, so `cartridge_export.py` is never
# exercised there while CI, which does have rsync, stays green. tar reads the very same NUL list and
# `-p` on extract keeps the exec bit the manifest oracle compares. Staged through a FILE, not a pipe:
# `set -o pipefail` is on above, and a `tar -c | tar -x` pipeline turns a reader's early exit into a
# false failure (the pipefail/SIGPIPE class this repo has been bitten by). Neither tool present is
# still exit 2 — fail-closed — but the message then names what is missing.
stage_sources(){
  if command -v rsync >/dev/null 2>&1; then
    ( cd "$ROOT" && xargs -0 -I{} rsync -R -p "{}" "$T/fh/" ) < "$T/src.lst"
    return $?
  fi
  command -v tar >/dev/null 2>&1 || { echo "NOT EXERCISED: neither rsync nor tar is on PATH, so the sources cannot be staged (exit 2)"; return 2; }
  ( cd "$ROOT" && tar --null -T "$T/src.lst" -cf "$T/src.tar" ) || return 1
  ( cd "$T/fh" && tar -xpf "$T/src.tar" ) || return 1
  return 0
}
stage_sources; _stage_rc=$?
if [ "$_stage_rc" -ne 0 ]; then
  [ "$_stage_rc" -eq 2 ] || echo "NOT EXERCISED: could not copy the sources (exit 2)"
  exit 2
fi
for f in docs/cartridges/export/README.md docs/cartridges/export/marketplace.json; do   # before they are tracked
  [ -f "$T/fh/$f" ] || { mkdir -p "$T/fh/$(dirname "$f")"; cp -p "$ROOT/$f" "$T/fh/$f"; }
done
( cd "$T/fh" && G init -q && G add -A && G commit -qm sources ) || { echo "NOT EXERCISED: scratch FH repo (exit 2)"; exit 2; }

build(){ python3 -B "$EXP" build --root "$1" --out "$2" 2>&1; }
verify(){ python3 -B "$EXP" verify --root "$1" --tree "$2" 2>&1; }
mkpub(){  # $1 = build folder → a committed public repo at $2
  cp -Rp "$1" "$2" && ( cd "$2" && G init -q && G add -A && G commit -qm generated )
}

# ── L0 ────────────────────────────────────────────────────────────────────────────────────────────────────────
out="$(build "$T/fh" "$T/b1")"; rc=$?
if [ "$rc" -ne 0 ]; then bad "L0 build of this tree — rc $rc" "$out"; echo "cartridge-export lanes: $pass passed, $fail failed"; exit 1; fi
ok "L0 build: ${out%% into*}"
manifest(){  # every path under $1 with its kind, exec bit and sha256 — an oracle that diff -r is not (it ignores modes)
  "$PY" - "$1" <<'PY'
import hashlib, os, stat, sys
r = sys.argv[1]
for d, ds, fs in sorted(os.walk(r)):
    for n in sorted(fs + [x for x in ds if os.path.islink(os.path.join(d, x))]):
        p = os.path.join(d, n); st = os.lstat(p)
        kind = "link" if stat.S_ISLNK(st.st_mode) else "file"
        h = hashlib.sha256(open(p, "rb").read()).hexdigest() if kind == "file" else os.readlink(p)
        print(kind, bool(st.st_mode & stat.S_IXUSR), h, os.path.relpath(p, r))
PY
}
out="$(build "$T/fh" "$T/b2")"; rc=$?
manifest "$T/b1" > "$T/m1"; manifest "$T/b2" > "$T/m2"
if [ "$rc" -eq 0 ] && [ -s "$T/m1" ] && cmp -s "$T/m1" "$T/m2"; then ok "L0 a second build exits 0 and matches in every path, byte and mode"
else bad "L0 second build — rc $rc" "$(diff "$T/m1" "$T/m2")"; fi
mkpub "$T/b1" "$T/pub" || { echo "NOT EXERCISED: scratch public repo (exit 2)"; exit 2; }
out="$(verify "$T/fh" "$T/pub")"; rc=$?
if [ "$rc" -eq 0 ] && grep -qx SAME <<< "$out"; then ok "L0 verify of the fresh build: SAME"; else bad "L0 verify of the fresh build — rc $rc" "$out"; fi

# ── L1: an oracle that does not use the script's own comparison ───────────────────────────────────────────────
l1=""
n_cart=0
while IFS= read -r line; do   # git's own record of each committed file: <mode> <sha> <stage>\t<path>
  m="${line%% *}"; f="${line#*$'\t'}"
  n_cart=$((n_cart+1))
  cmp -s "$T/fh/$f" "$T/b1/$f" || l1="$l1 bytes:$f"
  if [ "$m" = 100755 ]; then [ -x "$T/b1/$f" ] || l1="$l1 mode:$f"; else [ -x "$T/b1/$f" ] && l1="$l1 mode:$f"; fi
done < <(cd "$T/fh" && git ls-files -s -- 'plugins/cart-*')
n_built=$(cd "$T/b1" && find . -type f | grep -c .)
[ "$n_built" -eq $((n_cart + 5)) ] || l1="$l1 count:built=$n_built,want=$((n_cart + 5))"
cmp -s "$T/fh/LICENSE" "$T/b1/LICENSE" || l1="$l1 LICENSE"
for f in EVIDENCE.md ACKNOWLEDGEMENTS.md; do cmp -s "$T/fh/docs/cartridges/$f" "$T/b1/$f" || l1="$l1 $f"; done
grep '^|' "$T/fh/docs/cartridges/README.md" | sed 's#](\.\./\.\./plugins/#](plugins/#' > "$T/table.want"
awk -v tf="$T/table.want" '/^<!-- cartridge-table: / { while ((getline l < tf) > 0) print l; next } { print }' \
  "$T/fh/docs/cartridges/export/README.md" > "$T/readme.want"
cmp -s "$T/readme.want" "$T/b1/README.md" || l1="$l1 README"
"$PY" - "$T/fh/.claude-plugin/marketplace.json" "$T/b1/.claude-plugin/marketplace.json" "$T/fh/docs/cartridges/export/marketplace.json" <<'PY' || l1="$l1 marketplace"
import json, sys
fh, pub, head = (json.load(open(p, encoding="utf-8")) for p in sys.argv[1:])
want = [p for p in fh["plugins"] if p["name"].startswith("cart-")]
head["plugins"] = want
sys.exit(0 if pub == head else 1)
PY
[ "$n_cart" -gt 0 ] || l1="$l1 no-cartridge-files"
if [ -z "$l1" ]; then ok "L1 oracle: $n_cart cartridge files byte- and git-mode-identical, LICENSE/EVIDENCE/ACKNOWLEDGEMENTS copied, README = template + docs table byte for byte, marketplace from FH, nothing else ($n_built files)"
else bad "L1 oracle:$l1"; fi

# ── P: the public side drifts ────────────────────────────────────────────────────────────────────────────────
pubcase(){  # $1 label  $2 expected row (fixed string)  $3 commit? (1/0)  $4 shell to run inside the copy
  local d="$T/p.$RANDOM$RANDOM"; cp -Rp "$T/pub" "$d"
  ( cd "$d" && eval "$4" ) || { bad "$1 — setup failed"; return; }
  [ "$3" = 1 ] && ( cd "$d" && G add -A && G commit -qm drift )
  local o r; o="$(verify "$T/fh" "$d")"; r=$?
  if [ -z "$2" ]; then
    if [ "$r" -eq 0 ] && grep -qx SAME <<< "$o"; then ok "$1 → SAME"; else bad "$1 — rc $r, expected SAME" "$o"; fi
  elif [ "$r" -eq 1 ] && grep -qF -- "$2" <<< "$o"; then ok "$1 → DIFFERS [$2]"
  else bad "$1 — rc $r, expected DIFFERS with [$2]" "$o"; fi
}
one_py="$(cd "$T/b1" && find plugins -path '*/scripts/*.py' -type f | LC_ALL=C sort | sed -n 1p)"
one_x="$(cd "$T/b1" && find plugins -type f -perm -u+x | LC_ALL=C sort | sed -n 1p)"
pubcase "P1 a cartridge file edited" "differs   $one_py" 1 "printf '# drift\n' >> '$one_py'"
pubcase "P2 a file added" "extra     plugins/NOTES.md" 1 "printf 'x\n' > plugins/NOTES.md"
pubcase "P3 a file removed" "missing   EVIDENCE.md" 1 "rm EVIDENCE.md"
if [ -n "$one_x" ]; then
  pubcase "P4 an executable bit dropped" "mode      $one_x" 1 "chmod -x '$one_x'"
else bad "P4 — the build has no executable file to drop the bit from"; fi
pubcase "P5 a marketplace version changed" "differs   .claude-plugin/marketplace.json" 1 \
  "sed -i.bak 's/\"version\": \"[^\"]*\"/\"version\": \"0.0.1\"/' .claude-plugin/marketplace.json && rm .claude-plugin/marketplace.json.bak"
pubcase "P6 an uncommitted edit only" "" 0 "printf '# local\n' >> '$one_py'"
pubcase "P7 a file replaced by a committed symlink" "not-file  LICENSE" 1 "rm LICENSE && ln -s EVIDENCE.md LICENSE"

d="$T/p8"; cp -Rp "$T/pub" "$d"
( cd "$d" && new="$(printf 'replaced\n' | G hash-object -w --stdin)" && G replace "$(G rev-parse "HEAD:$one_py")" "$new" ) >/dev/null 2>&1
o="$(verify "$T/fh" "$d")"; r=$?
[ "$r" -eq 0 ] && grep -qx SAME <<< "$o" && ok "P8 a git replace ref over a public blob is not followed → SAME (the committed bytes are what is compared)" || bad "P8 — rc $r" "$o"

# ── F: FH moves on after the build ───────────────────────────────────────────────────────────────────────────
fhcase(){  # $1 label  $2 expected row  $3 shell inside a copy of the FH side (committed after)
  local d="$T/f.$RANDOM$RANDOM"; cp -Rp "$T/fh" "$d"
  ( cd "$d" && eval "$3" && G add -A && G commit -qm change ) || { bad "$1 — setup failed"; return; }
  local o r; o="$(verify "$d" "$T/pub")"; r=$?
  if [ "$r" -eq 1 ] && grep -qF -- "$2" <<< "$o"; then ok "$1 → old tree DIFFERS [$2]"
  else bad "$1 — rc $r, expected DIFFERS with [$2]" "$o"; fi
}
fhcase "F1 a cartridge file changed in FH" "differs   $one_py" "printf '# fh moved\n' >> '$one_py'"
fhcase "F2 a number in the docs table changed" "differs   README.md" \
  "sed -i.bak '/^| \[/s#→ \([0-9]\)#→ 9\1#' docs/cartridges/README.md && rm docs/cartridges/README.md.bak && ! diff -q docs/cartridges/README.md '$T/fh/docs/cartridges/README.md' >/dev/null"
d="$T/f3"; cp -Rp "$T/fh" "$d"
first="$(cd "$d/plugins" && ls -d cart-* | sed -n 1p)"
( cd "$d" && cp -Rp "plugins/$first" plugins/cart-zzlane && G add -A && G commit -qm extra ) >/dev/null
o="$(build "$d" "$T/f3out")"; r=$?
o2="$(verify "$d" "$T/pub")"; r2=$?
if [ "$r" -eq 1 ] && grep -q "the cartridge table names" <<< "$o" && [ "$r2" -eq 2 ] && grep -q '^UNMEASURED' <<< "$o2"; then
  ok "F3 an unlisted cartridge folder → build refused, verify UNMEASURED"
else bad "F3 — build rc $r, verify rc $r2" "$o
$o2"; fi

d="$T/f4"; cp -Rp "$T/fh" "$d"
( cd "$d" && G update-index --chmod=-x "$one_x" && G commit -qm mode ) >/dev/null 2>&1
o="$(verify "$d" "$T/pub")"; r=$?
[ "$r" -eq 1 ] && grep -qF "mode      $one_x" <<< "$o" && ok "F4 an executable bit dropped in FH → old tree DIFFERS [mode $one_x]" || bad "F4 — rc $r" "$o"
d="$T/f5"; cp -Rp "$T/fh" "$d"
printf '# not committed\n' >> "$d/$one_py"; rm "$d/EVIDENCE.md" 2>/dev/null; rm "$d/docs/cartridges/EVIDENCE.md"
o="$(verify "$d" "$T/pub")"; r=$?
o2="$(build "$d" "$T/f5out")"; r2=$?
manifest "$T/f5out" > "$T/m5"
if [ "$r" -eq 0 ] && grep -qx SAME <<< "$o" && [ "$r2" -eq 0 ] && cmp -s "$T/m1" "$T/m5"; then
  ok "F5 an uncommitted edit and a working-tree deletion in FH are not read → SAME, and the build equals the first"
else bad "F5 — verify rc $r, build rc $r2" "$o
$o2
$(diff "$T/m1" "$T/m5")"; fi
d="$T/f6"; cp -Rp "$T/fh" "$d"
( cd "$d" && printf '{ broken\n' > .claude-plugin/marketplace.json && G add -A && G commit -qm broken ) >/dev/null
o="$(build "$d" "$T/f6out")"; r=$?
o2="$(verify "$d" "$T/pub")"; r2=$?
if [ "$r" -eq 1 ] && [ "$r2" -eq 2 ] && grep -q '^UNMEASURED' <<< "$o2" && ! grep -q Traceback <<< "$o$o2"; then
  ok "F6 broken marketplace JSON in FH → build refused, verify UNMEASURED, no traceback"
else bad "F6 — build rc $r, verify rc $r2" "$o
$o2"; fi

d="$T/f7"; cp -Rp "$T/fh" "$d"
( cd "$d" && G update-index --add --cacheinfo "160000,$(G rev-parse HEAD),plugins/cart-zzsub" && G commit -qm gitlink ) >/dev/null 2>&1
o="$(verify "$d" "$T/pub")"; r=$?
o2="$(build "$d" "$T/f7out")"; r2=$?
if [ "$r" -eq 2 ] && grep -q "not a cartridge folder" <<< "$o" && [ "$r2" -eq 1 ]; then ok "F7 a submodule committed at plugins/cart-* → build refused, verify UNMEASURED"
else bad "F7 — verify rc $r, build rc $r2" "$o
$o2"; fi

# ── R: refusals ──────────────────────────────────────────────────────────────────────────────────────────────
o="$(build "$T/fh" "$T/pub")"; r=$?
[ "$r" -eq 1 ] && grep -q "not an empty folder" <<< "$o" && ok "R1 build into a non-empty folder → refused" || bad "R1 — rc $r" "$o"
d="$T/r2"; cp -Rp "$T/pub" "$d"; mkdir "$d/empty"
o="$(build "$T/fh" "$d/empty")"; r=$?
[ "$r" -eq 1 ] && grep -q "inside a git checkout" <<< "$o" && [ -z "$(ls -A "$d/empty")" ] && ok "R2 build into an empty folder inside a checkout → refused, nothing written" || bad "R2 — rc $r" "$o"
mkdir "$T/fh/empty-out"
o="$(build "$T/fh" "$T/fh/empty-out")"; r=$?
rmdir "$T/fh/empty-out"
[ "$r" -eq 1 ] && grep -q "inside forge-harness" <<< "$o" && ok "R2b build into a folder inside FH → refused" || bad "R2b — rc $r" "$o"
o="$(verify "$T/fh" "$T/pub/plugins")"; r=$?
[ "$r" -eq 2 ] && grep -q "not the top of its git checkout" <<< "$o" && ok "R3 verify a folder inside a checkout → UNMEASURED" || bad "R3 — rc $r" "$o"
o="$(verify "$T/fh" "$T/b2")"; r=$?
[ "$r" -eq 2 ] && grep -q '^UNMEASURED' <<< "$o" && ok "R4 verify a folder that is no checkout → UNMEASURED" || bad "R4 — rc $r" "$o"

o="$(build "$T/fh" "$T/pub/.git/export")"; r=$?
[ "$r" -eq 1 ] && grep -q "inside a git checkout" <<< "$o" && [ ! -e "$T/pub/.git/export" ] && ok "R2c build into a missing folder inside a clone's .git → refused, nothing written" || bad "R2c — rc $r" "$o"
o="$(GIT_DIR="$T/fh/.git" GIT_WORK_TREE="$T/fh" python3 -B "$EXP" verify --root "$T/fh" --tree "$T/pub" 2>&1)"; r=$?
[ "$r" -eq 0 ] && grep -qx SAME <<< "$o" && ok "R5 verify with an inherited GIT_DIR still compares FH with the public tree → SAME" || bad "R5 — rc $r" "$o"

echo "cartridge-export lanes: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
