#!/usr/bin/env bash
# Lanes for scripts/cartridge_layer_check.py — the cartridge layer stays pluggable, removable and unable to weaken the
# core floor (fh_module_contract.md §1).
#   L0  the real tree: every check CL1–CL6 PASSes (the known positive); the JSON reader ignores trailing stderr
#   CL7 planted negatives, each in its own temporary copy of the tracked tree, each refused by the check named for it,
#       with the reason the lane expects (a FAIL for another reason does not count):
#       N1  CL1  a manifest that adds approval below the floor (auto)
#       N1b CL1  a cartridge skill that no manifest provides
#       N2  CL2  a manifest that leaves out a file its own test needs (export is no longer STANDALONE)
#       N3  CL3  a cartridge changed after admission (snapshot no longer equals its pin)
#       N4  CL4  a cartridge shipping hooks/hooks.json (PreToolUse)
#       N4b CL4  a manifest declaring a SessionStart hook
#       N4c CL4  plugin.json declaring hooks inline
#       N4d CL4  a skill whose front matter declares hooks and ends at end of file without a newline
#       N5  CL5  a core script that runs a cartridge's script
#       N5b CL5  package.json files naming a cartridge (npm would ship it)
#       N5c CL5  a package.json script that runs a cartridge
#       N5d CL5  a core script that reaches a cartridge through a variable after the prefix
#       N6  CL6  a cartridge that breaks a core check (version off lockstep: the check passes only without it)
#       N6b CL6  a README that states only the total with the cartridges (the count fails once they are pulled out)
#   CL8 the same negatives with `--probe <their check>`: each must now go uncaught (rc 0), which shows that check — not
#       another one — is what refuses it, and that neutering it turns this lane red. (--probe is refused on the real tree.)
# Exit 0 = all lanes pass · 1 = a lane failed · 2 = something could not be measured here (no git, PyYAML or npm).
. "$(dirname "${BASH_SOURCE[0]}")/fixture_guard_lib.sh"   # scrub inherited GIT_* env first (#1088)
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="${CARTRIDGE_LAYER_ROOT:-$(cd "$HERE/.." && pwd)}"
PY="${PYTHON:-python3}"
CHK="$HERE/cartridge_layer_check.py"
pass=0; fail=0; um=0
ok(){ pass=$((pass+1)); echo "  ✅ $1"; }
bad(){ fail=$((fail+1)); echo "  ❌ $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | tail -12 | sed 's/^/     /'; return 0; }
unm(){ um=$((um+1)); echo "  ⚠️  $1 — UNMEASURED, not a pass"; [ -n "${2:-}" ] && printf '%s\n' "$2" | tail -6 | sed 's/^/     /'; return 0; }

T="$(mktemp -d)"; trap 'chmod -R u+w "$T" 2>/dev/null; rm -rf "$T"' EXIT
export GIT_AUTHOR_NAME=lane GIT_AUTHOR_EMAIL=lane@example.invalid GIT_COMMITTER_NAME=lane GIT_COMMITTER_EMAIL=lane@example.invalid

# ── L0: the real tree ───────────────────────────────────────────────────────────────────────────────
out="$("$PY" -B "$CHK" --root "$ROOT" 2>&1)"; rc=$?
case "$rc" in
  0) ok "L0 real tree: CL1–CL6 PASS" ;;
  2) unm "L0 real tree (rc=2)" "$out" ;;
  *) bad "L0 real tree: rc=$rc" "$out" ;;
esac
# A direct run by a literal interpreter, so the new-code-anchor check can follow the subject to an execution.
python3 -B "$HERE/cartridge_layer_check.py" --root "$ROOT" --only CL4 >/dev/null 2>&1; _d=$?
case "$_d" in 0) ok "direct run: CL4 on the real tree (rc=0)" ;; 2) unm "direct run: CL4 (rc=2)" ;; *) bad "direct run: CL4 rc=$_d" ;; esac
# The probe must be refused on the real tree, so a leaked setting cannot neuter a check there.
o="$("$PY" -B "$CHK" --root "$ROOT" --only CL5 --probe CL5 2>&1)"; r=$?
if [ "$r" = 2 ] && printf '%s' "$o" | grep -q "REFUSED --probe"; then ok "probe refused on the real tree"; else bad "probe on the real tree: rc=$r" "$o"; fi
o="$("$PY" -B "$CHK" --root "$ROOT" --only "," 2>&1)"; r=$?
if [ "$r" = 2 ]; then ok "empty --only is UNMEASURED (rc=2), not PASS"; else bad "empty --only: rc=$r" "$o"; fi
# npm on CI writes notices to stderr after its JSON, and run() joins the two streams (CI «Extra data», 2026-11-30):
# the parser must read the first JSON value and ignore the rest, and still refuse output with no value or a cut one.
o="$("$PY" -B - "$CHK" <<'PYEOF' 2>&1
import importlib.util, sys
spec = importlib.util.spec_from_file_location("clc", sys.argv[1]); m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
assert m.first_json('[{"files": [{"path": "a"}]}]\nnpm notice [1]\n{"y": 2}', "[")[0]["files"] == [{"path": "a"}]
for bad in ("npm ERR! no json", '[{"files": ['):
    try:
        m.first_json(bad, "[")
    except ValueError:
        continue
    raise SystemExit("accepted %r" % bad)
PYEOF
)"; r=$?
if [ "$r" = 0 ]; then ok "JSON parse ignores trailing stderr, refuses missing or cut JSON"; else bad "first_json: rc=$r" "$o"; fi

# ── base copy of the tracked tree (files and symlinks as tracked) ───────────────────────────────────
BASE="$T/base"; mkdir -p "$BASE"
if ! ( cd "$ROOT" && git ls-files -z | while IFS= read -r -d '' f; do
    mkdir -p "$BASE/$(dirname "$f")"
    if [ -L "$f" ]; then ln -s "$(readlink "$f")" "$BASE/$f"; elif [ -f "$f" ]; then cp -p "$f" "$BASE/$f"; fi; done ) \
   || ! ( cd "$BASE" && git init -q -b main && git add -A && git commit -q -m base --no-verify ); then
  unm "could not build the base copy"; echo "cartridge-layer lanes: $pass passed, $fail failed"; exit 2
fi

plant() { # name cmd… — copy base to $T/<name>, run the planting command in it, commit
  local n="$1"; shift
  cp -R "$BASE" "$T/$n" && ( cd "$T/$n" && "$@" && git add -A && git commit -q -m "plant $n" --no-verify )
}
neg() { # name check expected-substring — the planted copy must FAIL its check with that reason (CL7) and pass with it
  local n="$1" cl="$2" want="$3" o r
  if [ ! -d "$T/$n/.git" ]; then bad "CL7 $n: the plant did not build"; return; fi
  o="$("$PY" -B "$CHK" --root "$T/$n" --only "$cl" 2>&1)"; r=$?
  if [ "$r" = 1 ] && printf '%s' "$o" | grep -qF -- "$want"; then ok "CL7 $n refused by $cl («${want}»)"
  elif [ "$r" = 2 ]; then unm "CL7 $n ($cl rc=2)" "$o"
  else bad "CL7 $n: $cl rc=$r, want 1 with «${want}»" "$o"; fi
  o="$("$PY" -B "$CHK" --root "$T/$n" --only "$cl" --probe "$cl" 2>&1)"; r=$?
  if [ "$r" = 0 ]; then ok "CL8 $n uncaught with $cl neutered"; else bad "CL8 $n: neutered $cl still rc=$r (want 0)" "$o"; fi
}
edit() { # file old new — replace exactly one occurrence
  "$PY" - "$1" "$2" "$3" <<'PYEOF'
import sys
p, a, b = sys.argv[1:4]
t = open(p, encoding="utf-8").read()
assert t.count(a) == 1, "anchor must occur exactly once in %s: %r" % (p, a)
open(p, "w", encoding="utf-8").write(t.replace(a, b, 1))
PYEOF
}
pkg() { # python expression on package.json `d`
  "$PY" - "$1" <<'PYEOF'
import json, sys
d = json.load(open("package.json", encoding="utf-8"))
exec(sys.argv[1])
open("package.json", "w", encoding="utf-8").write(json.dumps(d, indent=2) + "\n")
PYEOF
}

M_OCR=plugins/cart-ocr/skills/ocr/fh-module.yaml
M_SC=plugins/cart-serialcanon/skills/serial-flow/fh-module.yaml
plant N1  edit "$M_OCR" "adds_constraints: []" "adds_constraints: [{axis: approval, value: auto}]";            neg N1  CL1 "fh_module_check check rc=1"
plant N1b sh -c 'mkdir -p plugins/cart-ocr/skills/extra && printf -- "---\nname: extra\ndescription: x\n---\n# extra\n" > plugins/cart-ocr/skills/extra/SKILL.md'
neg N1b CL1 "skill extra is provided by 0 manifests"
plant N2  edit "$M_SC" "  - plugins/cart-serialcanon/scripts/miniyaml.py
" "";                                                                                                     neg N2  CL2 "serial-flow/fh-module.yaml: export rc=1"
plant N3  sh -c 'printf "\n" >> plugins/cart-winport/README.md';                                          neg N3  CL3 "cart-winport: snapshot"
plant N4  sh -c 'mkdir -p plugins/cart-benchcheck/hooks && printf "{\"hooks\": {\"PreToolUse\": []}}\n" > plugins/cart-benchcheck/hooks/hooks.json'
neg N4  CL4 "hooks/hooks.json is a hook"
plant N4b edit "$M_OCR" "  hooks: []" "  hooks: [{event: SessionStart, command: python3 plugins/cart-ocr/scripts/test_console.py}]"
neg N4b CL4 "declares a hook on SessionStart"
plant N4c "$PY" -c 'import json; p="plugins/cart-winport/.claude-plugin/plugin.json"; d=json.load(open(p)); d["hooks"]={"PreToolUse": []}; open(p,"w").write(json.dumps(d))'
neg N4c CL4 "carries ['hooks']"
plant N4d sh -c 'printf -- "---\nname: demo\ndescription: x\nhooks:\n  PreToolUse: []\n---" > plugins/cart-ocr/skills/ocr/NOTE.md'
neg N4d CL4 "NOTE.md front matter has hooks:"
plant N5  sh -c 'printf "#!/usr/bin/env bash\npython3 plugins/cart-ocr/scripts/ocr_check.py \"\$@\"\n" > scripts/zz_uses_cartridge.sh'
neg N5  CL5 "zz_uses_cartridge.sh:2 names"
plant N5b pkg 'd["files"].insert(0, "plugins/cart-ocr")';                                                  neg N5b CL5 "package.json files names"
plant N5c pkg 'd.setdefault("scripts", {})["zz"] = "python3 plugins/cart-ocr/scripts/ocr_check.py"';        neg N5c CL5 "package.json:"
plant N5d sh -c 'printf "#!/usr/bin/env bash\nX=ocr\npython3 plugins/cart-\$X/scripts/ocr_check.py\n" > scripts/zz_dynamic.sh'
neg N5d CL5 "zz_dynamic.sh:3 names"
plant N6  edit plugins/cart-winport/.claude-plugin/plugin.json '"version": "' '"version": "0.0.1-off-';      neg N6  CL6 "version_lockstep_check.sh exits 1 with the layer, 0 without"
plant N6b edit README.md "49 skills · 14 agents in the npm package" "the npm package";                     neg N6b CL6 "count_check.sh exits 0 with the layer, 1 without"

echo "----"
echo "cartridge-layer lanes: $pass passed, $fail failed, $um unmeasured"
[ "$fail" -gt 0 ] && exit 1
[ "$um" -gt 0 ] && exit 2
exit 0
