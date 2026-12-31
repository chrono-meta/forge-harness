#!/usr/bin/env bash
# Pin each agent definition's `tools:` restriction against scripts/agent_tools_pin.txt.
# Origin: digest 2026-11-11 (arXiv:2611.09895, «restriction silently deleted» mutant). Measured that
# day: deleting all 14 `tools:` lines left validate_yaml and the whole selfcheck unchanged — the
# restrictions were held by prose only. This lane asserts a property of the record (present and equal
# to the declared value), not whether the restriction is right.
#   T1 every declared file exists and its `tools:` line equals the declared value
#   T2 every agent file under plugins/*/agents and .claude/agents that has a `tools:` line is declared
#   T3 AGENTS.md (roster table and tool table) and .claude/registry/agent_cards.json name exactly the
#      declared agents with the same tools (2026-12-31: six agents had shipped and neither named them)
#   K1-K3 known pair on a temp copy: deletion / widening / undeclared new agent → red; untouched → green
#   K6-K11 the same for T3: untouched → green; dropped roster row / other tools / wrong count /
#      a row for no agent / an agent named twice → red
set -u
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
PIN="$ROOT/scripts/agent_tools_pin.txt"

# `tools:` read from the YAML frontmatter only (between the first two `---` lines) — a body line that
# happens to say «tools: Read» is not a restriction (codex R1).
fm_tools() { awk 'NR==1 && $0=="---" {f=1; next} f && $0=="---" {exit} f && /^tools:/ {sub(/^tools: */, ""); print; exit}' "$1"; }

check() {  # $1 = repo root; prints problems, returns count via rc (capped)
  local root="$1" pin="$1/scripts/agent_tools_pin.txt" n=0 f want got
  [ -f "$pin" ] || { echo "  pin list missing: $pin"; return 1; }
  while IFS='|' read -r f want || [ -n "$f" ]; do
    case "$f" in ''|\#*) continue ;; esac
    if [ ! -f "$root/$f" ]; then echo "  declared but missing: $f"; n=$((n+1)); continue; fi
    got="$(fm_tools "$root/$f")"
    if [ -z "$got" ]; then echo "  tools: line deleted: $f (declared: $want)"; n=$((n+1))
    elif [ "$got" != "$want" ]; then echo "  tools: changed: $f «${got}» (declared: «${want}»)"; n=$((n+1)); fi
  done < "$pin"
  local found frc d dirs=()
  # .claude/agents may legitimately not exist — only existing roots go to find, so any find error
  # (GNU quotes paths ‘…’, BSD does not — a message-text filter broke on CI) is an incomplete measurement.
  for d in "$root/plugins" "$root/.claude/agents"; do [ -d "$d" ] && dirs+=("$d"); done
  [ "${#dirs[@]}" -gt 0 ] || { echo "  discovery incomplete (no agent roots) — not measured"; return 1; }
  found="$(find "${dirs[@]}" -path '*agents*' -name '*.md' -type f 2>&1)"; frc=$?
  if [ "$frc" -ne 0 ]; then echo "  discovery incomplete (find rc=$frc) — not measured"; n=$((n+1)); fi
  while IFS= read -r f; do
    case "$f" in find:*|'') continue ;; esac
    rel="${f#"$root"/}"
    [ -n "$(fm_tools "$f")" ] || continue
    grep -q "^$rel|" "$pin" || { echo "  undeclared tools: line: $rel"; n=$((n+1)); }
  done <<< "$found"
  [ "$n" -eq 0 ]
}

roster() {  # $1 = repo root; prints problems, rc 1 on any (a file that cannot be read is a problem too)
  python3 -I - "$1" <<'PY'
import json, os, re, sys
R, bad = sys.argv[1], []
pin = [l.rstrip("\n").split("|", 1) for l in open(R + "/scripts/agent_tools_pin.txt", encoding="utf-8")
       if l.strip() and not l.startswith("#")]
def table(name, items):
    out = {}
    for k, v in items:
        if k in out:
            bad.append("%s: %s named twice" % (name, k))
        out[k] = v
    return out
want = table("pin list", [(os.path.basename(f)[:-3], (f, [t.strip() for t in v.split(",")])) for f, v in pin])
if not want:
    bad.append("no agent declared — nothing measured")
text = open(R + "/AGENTS.md", encoding="utf-8").read()
def rows(heading, cells):
    part = text.split("\n" + heading + "\n", 1)
    if len(part) == 1:
        bad.append("AGENTS.md: heading «%s» not found — not measured" % heading)
        return []
    part = re.split(r"\n#{2,3} ", part[1])[0]
    got = [[c.strip() for c in l.strip().strip("|").split("|")] for l in part.split("\n") if l.lstrip().startswith("|")][2:]
    bad.extend("%s: a row with %d cells, not %d: %s" % (heading, len(r), cells, r[0]) for r in got if len(r) != cells)
    return [r for r in got if len(r) == cells]
reg = table("roster table", [(r[0].strip("`"), r[1].strip("`")) for r in rows("## Agent Registry", 4)])
tab = table("tool table", [(r[0].strip("`"), [t.strip() for t in r[1].split(",")]) for r in rows("### Tool restrictions", 2)])
d = json.load(open(R + "/.claude/registry/agent_cards.json", encoding="utf-8"))
cards = table("agent_cards.json", [(a["id"], a) for a in d["agents"]])
for name, have in (("roster table", reg), ("tool table", tab), ("agent_cards.json", cards)):
    bad += ["%s: missing %s" % (name, n) for n in sorted(set(want) - set(have))]
    bad += ["%s: no such agent %s" % (name, n) for n in sorted(set(have) - set(want))]
for n, (f, t) in sorted(want.items()):
    if n in reg and reg[n] != f:
        bad.append("roster table: %s points at %s" % (n, reg[n]))
    if n in tab and tab[n] != t:
        bad.append("tool table: %s says %s, its file %s" % (n, tab[n], t))
    if n in cards and (cards[n]["file"] != f or cards[n]["allowed_tools"] != t):
        bad.append("agent_cards.json: %s differs from its file" % n)
if not d.get("agent_count") == len(want) == len(d["agents"]):
    bad.append("agent_cards.json: agent_count %s, cards %d, declared %d" % (d.get("agent_count"), len(d["agents"]), len(want)))
for b in bad:
    print("  " + b)
sys.exit(1 if bad else 0)
PY
}

fail=0
declared=$(grep -cvE '^(#|$)' "$PIN" 2>/dev/null); declared=${declared:-0}
if [ "$declared" -eq 0 ]; then echo "  ❌ T0 pin list empty or missing — nothing measured"; fail=1
elif out="$(check "$ROOT")"; then echo "  ✅ T1/T2 $declared declared tools: lines present, unchanged, none undeclared"
else echo "$out"; echo "  ❌ T1/T2 tools: pin drift"; fail=1; fi
if out="$(roster "$ROOT" 2>&1)"; then echo "  ✅ T3 AGENTS.md tables and agent_cards.json match the declared agents"
else echo "$out"; echo "  ❌ T3 agent roster drift"; fail=1; fi

# Known pair on a temp copy of just the files involved.
T="$(mktemp -d "${TMPDIR:-/tmp}/atp.XXXXXX")"; trap 'rm -rf "$T"' EXIT
mk() { rm -rf "$T/r"; mkdir -p "$T/r/scripts"; cp "$PIN" "$T/r/scripts/"
       ( cd "$ROOT" && find plugins .claude/agents -path '*agents*' -name '*.md' -type f 2>/dev/null ) \
         | while IFS= read -r f; do mkdir -p "$T/r/$(dirname "$f")"; cp "$ROOT/$f" "$T/r/$f"; done; }
first="$(grep -vE '^(#|$)' "$PIN" | head -1 | cut -d'|' -f1)"
mk; check "$T/r" >/dev/null && echo "  ✅ K0 untouched copy green (control)" || { echo "  ❌ K0 control red"; fail=1; }
mk; sed -i.bak '/^tools:/d' "$T/r/$first"
check "$T/r" >/dev/null && { echo "  ❌ K1 deletion not caught"; fail=1; } || echo "  ✅ K1 deleted restriction → red"
mk; sed -i.bak 's/^tools: .*/&, Bash/' "$T/r/$first"
check "$T/r" >/dev/null && { echo "  ❌ K2 widening not caught"; fail=1; } || echo "  ✅ K2 widened restriction (+Bash) → red"
mk; mkdir -p "$T/r/plugins/zz/agents"; printf -- '---\nname: x\ntools: Read\n---\n' > "$T/r/plugins/zz/agents/x.md"
check "$T/r" >/dev/null && { echo "  ❌ K3 undeclared agent not caught"; fail=1; } || echo "  ✅ K3 undeclared new tools: line → red"

# K4 frontmatter restriction deleted, same text left in the body → still red (codex R1)
mk; awk 'BEGIN{d=0} /^tools:/ && !d {t=$0; d=1; next} {print} END{print ""; print t}' "$T/r/$first" > "$T/x" && mv "$T/x" "$T/r/$first"
check "$T/r" >/dev/null && { echo "  ❌ K4 body-only tools: line accepted"; fail=1; } || echo "  ✅ K4 restriction moved out of frontmatter → red"
# K5 pin list without a trailing newline still checks its last entry (codex R1)
mk; printf '%s' "$(cat "$T/r/scripts/agent_tools_pin.txt")" > "$T/r/scripts/agent_tools_pin.txt"
last="$(grep -vE '^(#|$)' "$PIN" | tail -1 | cut -d'|' -f1)"; sed -i.bak '/^tools:/d' "$T/r/$last"
check "$T/r" >/dev/null && { echo "  ❌ K5 last unterminated entry skipped"; fail=1; } || echo "  ✅ K5 unterminated last entry still checked → red"

# K6-K11: each red must name its own reason, so neither a crash nor a mutation that changed nothing counts as a catch
mkr() { mk; mkdir -p "$T/r/.claude/registry"; cp "$ROOT/AGENTS.md" "$T/r/"; cp "$ROOT/.claude/registry/agent_cards.json" "$T/r/.claude/registry/"; }
red() {  # $1 = lane, $2 = words the output must hold
  local got rc; got="$(roster "$T/r" 2>&1)"; rc=$?
  case "$rc:$got" in 1:*"$2"*) echo "  ✅ $1 → red" ;; *) echo "  ❌ $1 not caught (rc=$rc): $got"; fail=1 ;; esac; }
who="$(basename "$first" .md)"
mkr; if out="$(roster "$T/r" 2>&1)"; then echo "  ✅ K6 untouched roster green (control)"; else echo "  ❌ K6 control red: $out"; fail=1; fi
mkr; grep -vE "^\| *\`$who\` *\| *\`plugins/" "$ROOT/AGENTS.md" > "$T/r/AGENTS.md"; red "K7 dropped roster row" "roster table: missing $who"
mkr; sed -E "s/^\| *\`$who\` *\| *Read.*/| \`$who\` | Read, Write |/" "$ROOT/AGENTS.md" > "$T/r/AGENTS.md"; red "K8 other tools in the table" "tool table: $who says"
mkr; sed 's/"agent_count": [0-9]*/"agent_count": 1/' "$ROOT/.claude/registry/agent_cards.json" > "$T/r/.claude/registry/agent_cards.json"; red "K9 wrong agent_count" "agent_count 1,"
mkr; awk '{print} /^### Tool restrictions/{s=1} s && /^\|-/{print "| ghost | Read |"; s=0}' "$ROOT/AGENTS.md" > "$T/r/AGENTS.md"; red "K10 a row for no agent" "tool table: no such agent ghost"
mkr; awk -v w="$who" '{print} /^### Tool restrictions/{s=1} s && /^\|-/{print "| `" w "` | Read, Write |"; s=0}' "$ROOT/AGENTS.md" > "$T/r/AGENTS.md"; red "K11 an agent named twice" "tool table: $who named twice"

echo "agent_tools_pin lanes:$([ $fail = 0 ] && echo PASS || echo FAIL)"
exit $fail
