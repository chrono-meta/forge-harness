#!/usr/bin/env python3
"""Build the public cartridge repository's tree from forge-harness, and check a tree against that build.

forge-harness is the one source for the cartridges (docs/cartridges/EXPORT.md). The public repository is a generated
copy of what FH has COMMITTED (HEAD; uncommitted edits are never read, so `assume-unchanged` or core.fileMode=false
cannot slip a working-tree byte or mode into a release):

  plugins/<cartridge>/...           each file under plugins/cart-* in HEAD, byte for byte, with its executable bit
  LICENSE                           FH's LICENSE
  EVIDENCE.md, ACKNOWLEDGEMENTS.md  docs/cartridges/
  README.md                         docs/cartridges/export/README.md, with its marker line replaced by the cartridge
                                    table of docs/cartridges/README.md (links rewritten from ../../plugins/ to plugins/)
  .claude-plugin/marketplace.json   docs/cartridges/export/marketplace.json, with "plugins" set to FH's own marketplace
                                    entries for the cartridges, unchanged and in FH's order

The only text the build adds is JSON layout (two-space indent, a final newline). Nothing else is written that no FH
file holds.

  build  --out DIR [--root FH]   write the tree into DIR. DIR must be missing or empty, and must not lie inside FH or
                                 inside any git checkout (so a clone of the public repository, or a cartridge folder,
                                 is never written into). rc 0 built · 1 refused
  verify --tree DIR [--root FH]  build in memory and compare it with the COMMITTED tree (HEAD) of DIR, which must be
                                 the top of a git checkout (a clone of the public repository): uncommitted edits there
                                 are not what readers get either. Every missing, extra or different file is listed,
                                 and a different executable bit counts.
                                 rc 0 same · 1 differs · 2 UNMEASURED (not a checkout, unreadable, FH tree unbuildable)

Same precedent and exit codes as scripts/fh_techwriter_sync_check.sh (the ko-tech-writer copy); unlike it, the
builder lives here, so FH both builds and checks the public tree.

This script writes nowhere except --out. Publishing the tree is the operator's step.
"""
import argparse
import json
import os
import subprocess
import sys

PREFIX = "cart-"
MARKER = "<!-- cartridge-table: copied from docs/cartridges/README.md at export time -->"
TEMPLATE_DIR = "docs/cartridges/export"
COPIED = (("LICENSE", "LICENSE"), ("EVIDENCE.md", "docs/cartridges/EVIDENCE.md"),
          ("ACKNOWLEDGEMENTS.md", "docs/cartridges/ACKNOWLEDGEMENTS.md"))


# A hook or `git rebase --exec` exports GIT_DIR / GIT_WORK_TREE; `git -C` would then read that repository for both
# FH and the tree. Every git call here runs without inherited GIT_* variables, and with --no-replace-objects: a
# `git replace` ref would otherwise swap the tree or bytes read for the commit that is reported.
GIT_ENV = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}


class Refused(Exception):
    """FH's tree cannot be built as it stands."""


class Unmeasured(Exception):
    """A git read failed: nothing was compared."""


def git(args, cwd, inp=None):
    try:
        r = subprocess.run(["git", "--no-replace-objects", "-C", cwd] + args, input=inp, capture_output=True, timeout=120, env=GIT_ENV)
    except Exception as e:
        raise Unmeasured("git %s could not run: %s" % (args[0], e))
    if r.returncode != 0:
        raise Unmeasured("git %s failed in %s: %s" % (args[0], cwd, r.stderr.decode("utf-8", "replace").strip()[:200]))
    return r.stdout


def head_commit(repo):
    """HEAD's commit id, resolved once: the tree read and the commit reported are then the same one."""
    return git(["rev-parse", "--verify", "HEAD^{commit}"], repo).decode().strip()


def head_tree(repo, oid):
    """-> {path: (bytes, executable)} for commit `oid`; a symlink or submodule entry maps to (marker, None)."""
    entries = [e for e in git(["ls-tree", "-r", "-z", "--full-tree", oid], repo).split(b"\0") if e]
    got, blobs = {}, []
    for e in entries:
        meta, path = e.split(b"\t", 1)
        mode, kind, sha = meta.split()
        rel = path.decode("utf-8", "surrogateescape")
        if kind != b"blob" or mode == b"120000":
            got[rel] = (b"<not a regular file>", None)
        else:
            blobs.append((rel, sha, mode == b"100755"))
    if blobs:
        out = git(["cat-file", "--batch"], repo, inp=b"".join(sha + b"\n" for _, sha, _ in blobs))
        i = 0
        for rel, sha, ex in blobs:
            nl = out.index(b"\n", i)
            hdr = out[i:nl].split()
            if len(hdr) != 3 or hdr[0] != sha or hdr[1] != b"blob":
                raise Unmeasured("git cat-file returned %r for %s" % (out[i:nl][:80], rel))
            size = int(hdr[2])
            got[rel] = (out[nl + 1:nl + 1 + size], ex)
            i = nl + 1 + size + 1
    return got


def source(head, rel):
    if rel not in head:
        raise Refused("%s is not committed in FH" % rel)
    data, ex = head[rel]
    if ex is None:
        raise Refused("%s is a symlink or submodule in FH" % rel)
    return data


def table(head, names):
    """The cartridge table of docs/cartridges/README.md: the first run of lines starting with «|»."""
    text = source(head, "docs/cartridges/README.md").decode("utf-8")
    rows, started = [], False
    for line in text.split("\n"):
        if line.startswith("|"):
            rows.append(line.replace("](../../plugins/", "](plugins/"))
            started = True
        elif started:
            break
    if len(rows) < 3:
        raise Refused("docs/cartridges/README.md has no cartridge table")
    if any("](../" in r for r in rows):
        raise Refused("a table row keeps a ../ link, which would dangle in the public tree")
    named = sorted(r.split("|")[1].strip().split("]")[0].lstrip("[") for r in rows[2:])
    if named != names:
        raise Refused("the cartridge table names %s; plugins/ holds %s" % (named, names))
    return rows


def readme(head, names):
    text = source(head, TEMPLATE_DIR + "/README.md").decode("utf-8")
    if text.count(MARKER) != 1:
        raise Refused("%s/README.md must hold the table marker exactly once" % TEMPLATE_DIR)
    lines = text.split("\n")
    if lines.count(MARKER) != 1:
        raise Refused("%s/README.md must hold the table marker on a line of its own" % TEMPLATE_DIR)
    return text.replace(MARKER, "\n".join(table(head, names))).encode("utf-8")


def marketplace(head, names):
    tpl = json.loads(source(head, TEMPLATE_DIR + "/marketplace.json"))
    fh = json.loads(source(head, ".claude-plugin/marketplace.json"))
    if not isinstance(tpl, dict) or tpl.get("plugins") != []:
        raise Refused("%s/marketplace.json must be an object with an empty plugins list" % TEMPLATE_DIR)
    entries = [p for p in fh.get("plugins", []) if isinstance(p, dict) and str(p.get("name", "")).startswith(PREFIX)]
    listed = sorted(str(p["name"]) for p in entries)
    if listed != names:
        raise Refused("FH's marketplace lists %s; plugins/ holds %s" % (listed, names))
    tpl["plugins"] = entries
    return (json.dumps(tpl, indent=2, ensure_ascii=False) + "\n").encode("utf-8")


def plan(root, oid):
    """-> {relative path in the public tree: (bytes, executable)}, from FH's commit `oid` only."""
    head = head_tree(root, oid)
    try:
        carts = {r: v for r, v in head.items() if r.startswith("plugins/" + PREFIX)}
        loose = sorted(r for r in carts if r.count("/") < 2)
        if loose:   # a submodule or a file sitting where a cartridge folder would be
            raise Refused("%s is not a cartridge folder (a submodule or a file)" % ", ".join(loose))
        names = sorted({r.split("/")[1] for r in carts})
        if not names:
            raise Refused("no committed plugins/%s* folder" % PREFIX)
        out = {}
        for rel in carts:
            out[rel] = (source(head, rel), head[rel][1])
        for dst, src in COPIED:
            out[dst] = (source(head, src), False)
        out["README.md"] = (readme(head, names), False)
        out[".claude-plugin/marketplace.json"] = (marketplace(head, names), False)
        return out
    except (ValueError, KeyError, TypeError, AttributeError) as e:   # UnicodeDecodeError and JSONDecodeError included
        raise Refused("a source cannot be read: %s: %s" % (type(e).__name__, e))


def inside_checkout(path):
    """Why `path` lies in or under a git checkout or a git directory, else None. Read from the file system first
    (any ancestor named .git, or holding a .git entry), so a git error cannot make it look free; git is asked too."""
    p = path
    while True:
        if os.path.basename(p) == ".git" or os.path.lexists(os.path.join(p, ".git")):
            return p
        parent = os.path.dirname(p)
        if parent == p:
            break
        p = parent
    p = path
    while not os.path.isdir(p):
        p = os.path.dirname(p)
    try:
        r = subprocess.run(["git", "--no-replace-objects", "-C", p, "rev-parse", "--is-inside-work-tree", "--is-inside-git-dir"],
                           capture_output=True, timeout=60, env=GIT_ENV)
    except Exception as e:
        return "%s (git could not run: %s)" % (p, e)
    if r.returncode == 0 and b"true" in r.stdout:
        return p
    if r.returncode != 0 and b"not a git repository" not in r.stderr:
        return "%s (git could not tell: %s)" % (p, r.stderr.decode("utf-8", "replace").strip()[:120])
    return None


def write(tree, dest):
    for rel, (data, ex) in sorted(tree.items()):
        p = os.path.join(dest, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "xb") as fh:
            fh.write(data)
        os.chmod(p, 0o755 if ex else 0o644)


def compare(want, got):
    rows = []
    for rel in sorted(set(want) | set(got)):
        if rel not in got:
            rows.append("missing   %s" % rel)
        elif rel not in want:
            rows.append("extra     %s" % rel)
        elif got[rel][1] is None:
            rows.append("not-file  %s (a symlink or submodule)" % rel)
        elif got[rel][0] != want[rel][0]:
            rows.append("differs   %s" % rel)
        elif got[rel][1] != want[rel][1]:
            rows.append("mode      %s (executable: tree %s, FH %s)" % (rel, got[rel][1], want[rel][1]))
    return rows


def uncommitted(root):
    """How many paths of FH's working tree differ from HEAD (a note only: the build never reads them)."""
    try:
        return len([e for e in git(["status", "--porcelain=v1", "-z"], root).split(b"\0") if len(e) > 3])
    except Unmeasured:
        return "?"


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    b = sub.add_parser("build"); b.add_argument("--out", required=True); b.add_argument("--root")
    v = sub.add_parser("verify"); v.add_argument("--tree", required=True); v.add_argument("--root")
    a = ap.parse_args(argv)
    root = os.path.realpath(a.root or os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    if a.cmd == "build":
        try:
            out = os.path.realpath(a.out)
            if os.path.lexists(out) and (not os.path.isdir(out) or os.listdir(out)):
                raise Refused("%s exists and is not an empty folder; build writes only into an empty one" % out)
            if os.path.commonpath([root, out]) == root:
                raise Refused("%s is inside forge-harness; build writes only outside it" % out)
            top = inside_checkout(out)
            if top:
                raise Refused("%s is inside a git checkout or git directory (%s); build writes only outside any" % (out, top))
            sha = head_commit(root)
            tree = plan(root, sha)
            write(tree, out)
        except (Refused, Unmeasured) as e:
            print("refused: %s" % e)
            return 1
        print("built %d files into %s from forge-harness %s (HEAD; %s uncommitted path(s) not read)"
              % (len(tree), out, sha, uncommitted(root)))
        return 0
    try:
        fh = head_commit(root)
        want = plan(root, fh)
    except (Refused, Unmeasured) as e:
        print("UNMEASURED: FH's tree cannot be built: %s — not compared" % e)
        return 2
    try:
        tree = os.path.realpath(a.tree)
        if not os.path.isdir(tree):
            raise Unmeasured("%s is not a folder" % a.tree)
        top = os.path.realpath(git(["rev-parse", "--show-toplevel"], tree).decode().strip())
        if top != tree:
            raise Unmeasured("%s is not the top of its git checkout (top: %s)" % (tree, top))
        head = head_commit(tree)
        got = head_tree(tree, head)
    except Unmeasured as e:
        print("UNMEASURED: %s — not compared" % e)
        return 2
    rows = compare(want, got)
    print("cartridge export: fh=%s (HEAD; %s uncommitted path(s) not read) tree=%s@%s files=%d differs=%d"
          % (fh[:7], uncommitted(root), tree, head[:7], len(want), len(rows)))
    if rows:
        print("\n".join("  " + r for r in rows))
        print("DIFFERS")
        return 1
    print("SAME")
    return 0


if __name__ == "__main__":
    sys.exit(main())
