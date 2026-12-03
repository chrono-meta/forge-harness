#!/usr/bin/env python3
"""secret_read_gate.py — the judge behind secret_read_gate.sh (read that header first).

stdin: the PreToolUse payload. Verdicts:
  not a secret-named target          → exit 0, no output (quiet)
  secret-named, a human can answer   → exit 0 + JSON permissionDecision "ask"
  secret-named, nobody to answer     → exit 2 + reason on stderr (blocked)
  payload unreadable                 → raw-text name check: a hit blocks (exit 2), otherwise quiet

Name rule (basename, lower-cased — a conservative name policy, not a claim about the file system):
  .env · .env.<anything> except exactly .env.example/.sample/.template/.dist/.defaults
  .netrc · .git-credentials · id_rsa · id_ed25519 · id_ecdsa · id_dsa (the .pub files are not)
  *.p12 · *.pfx · a path ending in .aws/credentials · anything under /proc/ or /dev/fd/
Held back on purpose (measured 2026-12-03 on this author's machine, names only, 729,083 files in 4 repos:
  all 17 *.pem / *.key hits were Keynote decks and a public CA bundle): *.pem · *.key · .npmrc · .pypirc ·
  .envrc · kubeconfig · credentials.json. A secret in a file whose name says nothing is not seen.
The written path and the path with symlinks resolved are both checked (relative paths join the payload cwd);
either one matching is a match. Read offset/limit do not change the verdict.
"""
import json, os, re, sys

EXEMPT = {".env.example", ".env.sample", ".env.template", ".env.dist", ".env.defaults"}
NAMES = {".env", ".netrc", ".git-credentials", "id_rsa", "id_ed25519", "id_ecdsa", "id_dsa"}
ASK_MODES = {"default", "acceptEdits", "plan", "auto"}
RAW = re.compile(r'(/|"|\\)\.env([."]|$)|\.netrc|\.git-credentials|id_(rsa|ed25519|ecdsa|dsa)|\.p12"|\.pfx"|\.aws(/|\\\\)credentials|"/proc/|"/dev/fd/', re.I)   # same as the sh fallback


def secret_name(path):
    p = path.replace("\\", "/")
    if p.startswith(("/proc/", "/dev/fd/")):
        return True
    if p.lower().endswith("/.aws/credentials"):
        return True
    b = p.rstrip("/").rsplit("/", 1)[-1].lower()
    if b in EXEMPT:
        return False
    return b in NAMES or b.startswith(".env.") or b.endswith((".p12", ".pfx"))


def judged_paths(path, cwd):
    out = [path]
    try:
        exp = os.path.expanduser(path)            # `~/x` before the cwd join (codex R1 #5)
        full = exp if os.path.isabs(exp) else os.path.join(cwd or os.getcwd(), exp)
        out.append(exp)
        out.append(os.path.realpath(full))
    except (OSError, ValueError):
        pass                       # cannot resolve: the written name alone decides
    return out


def block(msg):
    sys.stderr.write(msg + "\n")
    sys.exit(2)


raw = sys.stdin.read()
try:
    p = json.loads(raw)
except ValueError:
    p = None
if not isinstance(p, dict):
    if RAW.search(raw):
        block("fh-guard: could not read this call's details, and it names a secret-named file — blocked. Ask the user.")
    sys.exit(0)

tool = str(p.get("tool_name") or "").strip().lower()
ti = p.get("tool_input")
ti = ti if isinstance(ti, dict) else {}
target = None
if tool == "read":
    target = ti.get("file_path")
elif tool == "grep":
    target = ti.get("path")        # a directory path passes the name check (README names that residual)
if not isinstance(target, str) or not target:
    sys.exit(0)

cwd = p.get("cwd") if isinstance(p.get("cwd"), str) else None
if not any(secret_name(x) for x in judged_paths(target, cwd)):
    sys.exit(0)

name = os.path.basename(target.rstrip("/")) or target
# the name is attacker-chosen text going into the agent's context: quote it, strip control characters (codex R1 #6)
name = "«%s»" % re.sub(r"[\x00-\x1f\x7f]", "?", name)[:120]
mode = p.get("permission_mode")
if isinstance(mode, str) and mode in ASK_MODES:
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "ask",
        "permissionDecisionReason": "fh-guard: %s looks like a secret file (by its name). Approve only if you want its contents in this conversation." % name}}))
    sys.exit(0)
block("fh-guard: %s looks like a secret file (by its name), and in this permission mode (%s) no one approves the read — blocked. "
      "Stop and ask the user; if they want it read, they can open it themselves." % (name, mode if isinstance(mode, str) else "unknown"))
