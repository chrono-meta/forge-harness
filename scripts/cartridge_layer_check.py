#!/usr/bin/env python3
"""cartridge_layer_check.py — is the cartridge layer still a layer: pluggable, removable, and unable to weaken the core
floor?

  cartridge_layer_check.py [--root DIR] [--only CL1,CL3,...] [--probe CLn]

WHY. The cartridges live in this repo as plugin folders named cart-* (2026-11-30, operator «진행해»). In a separate
repo, fh_module_check.py could not check them at all — it resolves a manifest's files against THIS repo's root and
returned UNMEASURED for every cartridge there. Inside, the module contract (knowledge/shared/harness-core/
fh_module_contract.md) applies; this script applies it to the whole layer at once and adds the two checks a per-module
checker cannot make: that nothing outside the layer depends on a cartridge, and that the core checks that walk the
plugin folders give the same passing result with the cartridges removed.

CHECKS (each prints PASS / FAIL / UNMEASURED with its reason):
  CL1 manifest     every cartridge skill is provided by exactly one fh-module.yaml in its own plugin, whose id is the
                   plugin name, and `fh_module_check.py check` exits 0 on it (3 = UNCALIBRATED is refused too)
  CL2 standalone   `fh_module_check.py export` exits 0 (STANDALONE) for every manifest
  CL3 admission    `cartridge_admit.py` exits 0 with ADMIT for every cartridge, with the snapshot sha256 pinned in
                   scripts/cartridge_layer.pins; the pins name exactly the cartridges present
  CL4 no hook      in a cartridge: no hooks/ folder, hooks.json, .mcp.json, .lsp.json or settings*.json; plugin.json
                   carries only inert keys (no hooks, mcpServers, commands, agents …); no `hooks:` key in any .md
                   front matter; a manifest hook may only be SessionEnd (module contract §1.5); a front matter that
                   opens and cannot be read is a FAIL, not «no hooks»
  CL5 apart        no tracked file outside the layer names a cartridge of the layer, whole, or the prefix followed
                   by a glob, a variable or a quoted splice (`cart-*`, `cart-$X`, `cart-"…`) — except Markdown, the marketplace listing itself and the paths in
                   scripts/cartridge_layer.allow (each with its reason); a tracked symlink is judged by its target
                   too; package.json `files` names none and `npm pack --dry-run` (exit 0 required) packs none
  CL6 pull-out     two copies of the tree, one without the cartridge folders and their marketplace entries; every
                   core check in PULLOUT_CHECKS must exit 0 in BOTH copies (an equal failure is not a proof).
                   count_check.sh is one of them: the README states the total with the cartridges and the total
                   without them (the npm package has none), so the count passes in both copies

EXIT. 0 every selected check PASS · 1 any FAIL · 2 nothing failed but something could not be measured (no cartridge,
no PyYAML, no npm, an unreadable file or pins file, an empty --only). UNMEASURED is never a pass.

PROBE. `--probe CLn` makes check CLn print PASS without looking. It is accepted only together with a --root that is NOT
this script's own repository (the lane's temporary copies), so neither an inherited setting nor a typo can neuter a check
on the real tree. Lane CL8 uses it to show that each check is what catches its planted negative.

NAMED RESIDUALS. A reference built at run time (a name spliced from pieces, read from a file, a glob over every plugin)
is not seen by CL5's text scan; CL6 covers it only for the checks it runs. The pins file can be updated in the same PR
that changes a cartridge — the pin makes re-admission visible in the diff; it does not judge the change.
"""
import argparse, json, os, re, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OWN_ROOT = os.path.dirname(HERE)
LAYER = "plugins/" + "cart-"
DYNAMIC_RE = r"cart-[*$\x7b\"'(]"   # a glob, a variable or a quoted splice after the prefix


def name_re(carts):
    """The layer's own cartridge names, whole, plus the dynamic forms."""
    return re.compile("|".join([r"(?<![A-Za-z0-9_-])%s(?![A-Za-z0-9_-])" % re.escape(c) for c in carts] + [DYNAMIC_RE]))
PULLOUT_CHECKS = [
    ["bash", "scripts/version_lockstep_check.sh"],
    ["bash", "scripts/validate_yaml.sh"],
    ["bash", "scripts/gate_pathspec_check.sh"],
    ["bash", "scripts/package_coverage_check.sh"],
    ["bash", "scripts/test_fh_run_resolver_lanes.sh"],
    ["bash", "scripts/test_agent_tools_pin_lanes.sh"],
    ["bash", "scripts/count_check.sh"],
]
PLUGIN_JSON_KEYS = {"name", "version", "description", "author", "engines", "homepage", "repository", "license", "keywords"}
EXEMPT = {".claude-plugin/marketplace.json"}
ALL = ["CL1", "CL2", "CL3", "CL4", "CL5", "CL6"]
PROBE = None


def clean_env():
    e = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    e.update(GIT_AUTHOR_NAME="x", GIT_AUTHOR_EMAIL="x@example.invalid", GIT_COMMITTER_NAME="x",
             GIT_COMMITTER_EMAIL="x@example.invalid")
    return e


class Res:
    def __init__(self):
        self.rows = []

    def add(self, cl, status, msg):
        self.rows.append((cl, status, msg))
        print("%-10s %s  %s" % (status, cl, msg), flush=True)

    def code(self):
        st = [s for _, s, _ in self.rows]
        if not st:
            return 2
        return 1 if "FAIL" in st else (2 if "UNMEASURED" in st else 0)


def first_json(out, opener):
    """The first JSON value in a command's output, starting at its first `opener`. run() joins stdout and stderr,
    and npm writes notices to stderr after its JSON (seen on CI: «Extra data»), so trailing text is ignored.
    A missing or broken value still raises ValueError, which the callers turn into UNMEASURED."""
    return json.JSONDecoder().raw_decode(out, out.index(opener))[0]


def run(cmd, cwd, timeout=600, env=None):
    try:
        p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout, env=env or clean_env(),
                           stdin=subprocess.DEVNULL)
        return p.returncode, p.stdout + p.stderr
    except subprocess.TimeoutExpired:
        return "TIMEOUT", ""
    except OSError as e:
        return "OSERROR", str(e)


def tracked(root):
    rc, out = run(["git", "-C", root, "ls-files", "-z"], root)
    if rc != 0:
        return None
    return [p for p in out.split("\0") if p]


def cartridges(files):
    return sorted({p.split("/")[1] for p in files if p.startswith(LAYER) and p.count("/") >= 2})


def in_layer(p):
    return p.startswith(LAYER)


def load_yaml(path):
    import yaml  # caller checks availability
    with open(path, encoding="utf-8") as f:
        return yaml.safe_load(f)


FM_RE = re.compile(r"\A---[ \t]*\r?\n(.*?)\r?\n---[ \t]*(?:\r?\n|\Z)", re.S)


def front_matter(path):
    """(present, text): present=False when the file does not open with ---; text=None when it opens and cannot be read."""
    t = open(path, encoding="utf-8").read()
    if not re.match(r"\A---[ \t]*\r?\n", t):
        return False, ""
    m = FM_RE.match(t)
    return True, (m.group(1) if m else None)


def probed(cl):
    return PROBE == cl


def cl1(root, files, carts, r):
    if probed("CL1"):
        return r.add("CL1", "PASS", "PROBE-NEUTERED (not checked)")
    try:
        import yaml  # noqa: F401
    except ImportError:
        return r.add("CL1", "UNMEASURED", "PyYAML missing")
    bad = []
    for c in carts:
        base = "plugins/%s/skills/" % c
        skills = sorted({p.split("/")[3] for p in files if p.startswith(base) and p.endswith("/SKILL.md") and p.count("/") == 4})
        mans = sorted(p for p in files if p.startswith(base) and p.endswith("/fh-module.yaml"))
        provided = []
        for m in mans:
            try:
                d = load_yaml(os.path.join(root, m)) or {}
            except Exception as e:  # noqa: BLE001
                bad.append("%s unreadable (%s)" % (m, e)); continue
            if d.get("id") != c:
                bad.append("%s id %r is not %s" % (m, d.get("id"), c))
            provided += list(((d.get("provides") or {}).get("skills")) or [])
            rc, out = run([sys.executable, "-B", os.path.join(root, "scripts", "fh_module_check.py"), "check", m], root)
            if rc != 0:
                bad.append("%s: fh_module_check check rc=%s (%s)" % (m, rc, (out.strip().splitlines() or ["-"])[-1]))
        for s in skills:
            n = provided.count(s)
            if n != 1:
                bad.append("%s skill %s is provided by %d manifests (want 1)" % (c, s, n))
        if not mans:
            bad.append("%s has no fh-module.yaml" % c)
    r.add("CL1", "FAIL" if bad else "PASS", "; ".join(bad) if bad else "%d cartridge(s), every skill in one passing manifest" % len(carts))


def cl2(root, files, carts, r):
    if probed("CL2"):
        return r.add("CL2", "PASS", "PROBE-NEUTERED (not checked)")
    bad, n = [], 0
    for m in sorted(p for p in files if in_layer(p) and p.endswith("/fh-module.yaml")):
        holder = tempfile.mkdtemp(prefix="cl2-")
        try:
            rc, out = run([sys.executable, "-B", os.path.join(root, "scripts", "fh_module_check.py"), "export", m,
                           "--out", os.path.join(holder, "out")], root, timeout=900)
        finally:
            shutil.rmtree(holder, ignore_errors=True)
        n += 1
        if rc != 0 or "STANDALONE" not in out:
            bad.append("%s: export rc=%s (%s)" % (m, rc, (out.strip().splitlines() or ["-"])[-1]))
    r.add("CL2", "FAIL" if bad else "PASS", "; ".join(bad) if bad else "%d manifest(s) STANDALONE" % n)


def read_pins(root):
    p = os.path.join(root, "scripts", "cartridge_layer.pins")
    try:
        lines = open(p, encoding="utf-8").read().splitlines()
    except OSError:
        return None
    pins = {}
    for ln in lines:
        ln = ln.strip()
        if not ln or ln.startswith("#"):
            continue
        m = re.fullmatch(r"(cart-[a-z0-9-]+)\s+sha256:([0-9a-f]{64})", ln)
        if not m:
            return None
        pins[m.group(1)] = m.group(2)
    return pins


def cl3(root, files, carts, r):
    if probed("CL3"):
        return r.add("CL3", "PASS", "PROBE-NEUTERED (not checked)")
    pins = read_pins(root)
    if pins is None:
        return r.add("CL3", "UNMEASURED", "scripts/cartridge_layer.pins missing or malformed")
    bad = []
    if set(pins) != set(carts):
        bad.append("pins name %s, tree has %s" % (sorted(pins), carts))
    for c in carts:
        rc, out = run([sys.executable, "-B", os.path.join(root, "scripts", "cartridge_admit.py"),
                       os.path.join(root, "plugins", c), "--json"], root)
        try:
            d = first_json(out, "{")
        except ValueError:
            bad.append("%s: admit output unreadable (rc=%s)" % (c, rc)); continue
        if rc != 0 or d.get("verdict") != "ADMIT":
            bad.append("%s: admit rc=%s verdict %s" % (c, rc, d.get("verdict")))
        elif pins.get(c) != d.get("snapshot_sha256"):
            bad.append("%s: snapshot %s is not the pinned %s" % (c, (d.get("snapshot_sha256") or "")[:12], (pins.get(c) or "-")[:12]))
    r.add("CL3", "FAIL" if bad else "PASS", "; ".join(bad) if bad else "%d ADMIT, every snapshot equals its pin" % len(carts))


def cl4(root, files, carts, r):
    if probed("CL4"):
        return r.add("CL4", "PASS", "PROBE-NEUTERED (not checked)")
    try:
        import yaml
    except ImportError:
        return r.add("CL4", "UNMEASURED", "PyYAML missing")
    bad = []
    for p in files:
        if not in_layer(p):
            continue
        parts = p.split("/")
        base = parts[-1]
        if "hooks" in parts[2:-1] or base in ("hooks.json", ".mcp.json", ".lsp.json") or re.fullmatch(r"settings.*\.json", base):
            bad.append("%s is a hook, server or settings file" % p)
        if len(parts) == 4 and parts[2] == ".claude-plugin" and base == "plugin.json":
            try:
                d = json.load(open(os.path.join(root, p), encoding="utf-8"))
                extra = sorted(set(d) - PLUGIN_JSON_KEYS) if isinstance(d, dict) else ["<not an object>"]
            except (OSError, ValueError) as e:
                extra = ["<unreadable: %s>" % e]
            if extra:
                bad.append("%s carries %s" % (p, extra))
        if base.endswith(".md"):
            try:
                present, fm = front_matter(os.path.join(root, p))
            except (OSError, UnicodeDecodeError) as e:
                bad.append("%s unreadable (%s)" % (p, e)); continue
            if present:
                try:
                    d = yaml.safe_load(fm) if fm is not None else None
                except Exception:  # noqa: BLE001
                    d = None
                if not isinstance(d, dict):
                    bad.append("%s front matter opens and cannot be read" % p)
                elif "hooks" in d:
                    bad.append("%s front matter has hooks:" % p)
        if base == "fh-module.yaml":
            d = load_yaml(os.path.join(root, p)) or {}
            for h in ((d.get("provides") or {}).get("hooks")) or []:
                if not isinstance(h, dict) or h.get("event") != "SessionEnd":
                    bad.append("%s declares a hook on %s" % (p, h.get("event") if isinstance(h, dict) else h))
    r.add("CL4", "FAIL" if bad else "PASS", "; ".join(bad) if bad else "no hook, server or settings file in %d cartridge(s)" % len(carts))


def read_allow(root):
    allow = {}
    ap = os.path.join(root, "scripts", "cartridge_layer.allow")
    if os.path.exists(ap):
        for ln in open(ap, encoding="utf-8").read().splitlines():
            ln = ln.strip()
            if ln and not ln.startswith("#"):
                path, _, why = ln.partition(" ")
                allow[path] = why.strip()
    return allow


def cl5(root, files, carts, r):
    if probed("CL5"):
        return r.add("CL5", "PASS", "PROBE-NEUTERED (not checked)")
    allow = read_allow(root)
    NAME_RE = name_re(carts)
    bad, um, n = [], [], 0
    for path, why in allow.items():
        if not why:
            bad.append("allow entry %s has no reason" % path)
    for p in files:
        if in_layer(p) or p.endswith(".md") or p in EXEMPT or p in allow:
            continue
        full = os.path.join(root, p)
        if os.path.islink(full):
            tgt = os.readlink(full)
            if NAME_RE.search(tgt):
                bad.append("%s is a symlink to %s" % (p, tgt))
            continue
        try:
            raw = open(full, "rb").read()
        except OSError as e:
            um.append("%s unreadable (%s)" % (p, e)); continue
        if b"\0" in raw[:8192]:
            continue  # binary content: not a text reference
        n += 1
        t = raw.decode("utf-8", errors="replace")
        m = NAME_RE.search(t)
        if m:
            line = t.count("\n", 0, m.start()) + 1
            bad.append("%s:%d names %r" % (p, line, t[m.start():m.start() + 24].split("\n")[0]))
    try:
        pkg = json.load(open(os.path.join(root, "package.json"), encoding="utf-8"))
        hit = [f for f in pkg.get("files") or [] if NAME_RE.search(str(f))]
        if hit:
            bad.append("package.json files names %s" % hit)
    except (OSError, ValueError) as e:
        um.append("package.json unreadable (%s)" % e)
    npm = shutil.which("npm")
    if not npm:
        um.append("npm not found — the packed file list was not read")
    else:
        rc, out = run([npm, "pack", "--dry-run", "--json", "--ignore-scripts"], root, timeout=300)
        try:
            if rc != 0:
                raise ValueError("rc=%s" % rc)
            entries = first_json(out, "[")[0]["files"]
            packed = [e["path"] for e in entries if in_layer(e["path"])]
            if packed:
                bad.append("npm pack would ship %d cartridge file(s), e.g. %s" % (len(packed), packed[0]))
        except (ValueError, KeyError, IndexError) as e:
            um.append("npm pack --dry-run unusable (%s)" % e)
    if bad:
        r.add("CL5", "FAIL", "; ".join(bad + um))
    elif um:
        r.add("CL5", "UNMEASURED", "; ".join(um))
    else:
        r.add("CL5", "PASS", "%d text file(s) outside the layer name no cartridge (%d allowed path(s)); npm packs none" % (n, len(allow)))


def copy_tree(root, files, dest):
    for p in files:
        s, d = os.path.join(root, p), os.path.join(dest, p)
        os.makedirs(os.path.dirname(d), exist_ok=True)
        if os.path.islink(s):
            os.symlink(os.readlink(s), d)
        elif os.path.isfile(s):
            shutil.copy2(s, d)
        else:
            raise RuntimeError("tracked path %s is neither a file nor a symlink" % p)
    commit(dest, "copy", ["git", "init", "-q", "-b", "main"])


def commit(dest, msg, first=None):
    for cmd in ([first] if first else []) + [["git", "add", "-A"], ["git", "commit", "-q", "--allow-empty", "-m", msg, "--no-verify"]]:
        rc, out = run(cmd, dest)
        if rc != 0:
            raise RuntimeError("%s: %s" % (" ".join(cmd), out[-300:]))


def strip_marketplace(dest):
    p = os.path.join(dest, ".claude-plugin", "marketplace.json")
    m = json.load(open(p, encoding="utf-8"))
    m["plugins"] = [e for e in m["plugins"] if not (str(e.get("name", "")).startswith("cart-")
                                                    or "/cart-" in str(e.get("source", "")))]
    open(p, "w", encoding="utf-8").write(json.dumps(m, indent=2, ensure_ascii=False) + "\n")
    left = [e for e in m["plugins"] if "cart-" in json.dumps(e)]
    if left:
        raise RuntimeError("marketplace still lists a cartridge after stripping: %s" % [e.get("name") for e in left])


def cl6(root, files, carts, r):
    if probed("CL6"):
        return r.add("CL6", "PASS", "PROBE-NEUTERED (not checked)")
    base = tempfile.mkdtemp(prefix="cl6-")
    try:
        a, b = os.path.join(base, "with"), os.path.join(base, "without")
        copy_tree(root, files, a)
        copy_tree(root, [p for p in files if not in_layer(p)], b)
        strip_marketplace(b)
        commit(b, "pull-out")
        if any(in_layer(p) for p in (tracked(b) or [LAYER])):
            raise RuntimeError("the pull-out copy still tracks a cartridge path")
        core_mans = sorted(p for p in files if p.endswith("/fh-module.yaml") and p.startswith("plugins/") and not in_layer(p))
        checks = PULLOUT_CHECKS + [[sys.executable, "-B", "scripts/fh_module_check.py", "check", m] for m in core_mans]
        bad, um, rows = [], [], []
        for c in checks:
            ra, _ = run(c, a)
            rb, _ = run(c, b)
            label = " ".join(c[1:]).replace("scripts/", "")
            rows.append("%s %s/%s" % (label, ra, rb))
            if ra == 0 and rb == 0:
                continue
            if all(x in (0, 1) for x in (ra, rb)):
                bad.append("%s exits %s with the layer, %s without (both must be 0)" % (label, ra, rb))
            else:
                um.append("%s could not run (%s/%s)" % (label, ra, rb))
        detail = "[%s]" % ", ".join(rows)
        if bad:
            r.add("CL6", "FAIL", "; ".join(bad + um) + " " + detail)
        elif um:
            r.add("CL6", "UNMEASURED", "; ".join(um) + " " + detail)
        else:
            r.add("CL6", "PASS", "%d core check(s) exit 0 with and without the layer %s" % (len(checks), detail))
    except RuntimeError as e:
        r.add("CL6", "UNMEASURED", "could not build the copies: %s" % e)
    finally:
        shutil.rmtree(base, ignore_errors=True)


def main():
    global PROBE
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=OWN_ROOT)
    ap.add_argument("--only", default=",".join(ALL))
    ap.add_argument("--probe")
    a = ap.parse_args()
    root = os.path.abspath(a.root)
    sel = [x.strip() for x in a.only.split(",") if x.strip()]
    if not sel or any(x not in ALL for x in sel):
        print("UNMEASURED --only selects nothing known: %r" % a.only); sys.exit(2)
    if a.probe:
        if a.probe not in ALL or os.path.realpath(root) == os.path.realpath(OWN_ROOT):
            print("REFUSED --probe is for the lane's temporary copies only (got %r on %s)" % (a.probe, root)); sys.exit(2)
        PROBE = a.probe
    r = Res()
    files = tracked(root)
    if files is None:
        r.add("ALL", "UNMEASURED", "%s is not a git checkout (the layer is read from tracked files)" % root); sys.exit(2)
    carts = cartridges(files)
    if not carts:
        r.add("ALL", "UNMEASURED", "no tracked cartridge folder — there is no layer to check"); sys.exit(2)
    for cl in sel:
        {"CL1": cl1, "CL2": cl2, "CL3": cl3, "CL4": cl4, "CL5": cl5, "CL6": cl6}[cl](root, files, carts, r)
    rc = r.code()
    print("CARTRIDGE-LAYER: %s (%d cartridge(s): %s)" % ({0: "PASS", 1: "FAIL", 2: "UNMEASURED"}[rc], len(carts), ", ".join(carts)))
    sys.exit(rc)


if __name__ == "__main__":
    main()
