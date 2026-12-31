#!/bin/sh
# secret_read_gate.sh — fh-guard PreToolUse hook on Read|Grep: a file whose NAME says it holds a secret.
#
# WHAT IT IS, AND WHAT IT IS NOT
#   A name check on the Read tool (and on Grep when its path is one file). With a human who can answer
#   (default · acceptEdits · plan · auto) it asks; with nobody to answer (bypassPermissions · dontAsk ·
#   a missing or unknown permission_mode) it blocks with exit 2 and tells the agent why.
#   It does NOT stop secret reads in general: `cat .env` or `grep -r TOKEN .` in Bash, a child process
#   (a dotenv loader, a test runner), an MCP tool, a hard link under another name, a symlink swapped
#   between this check and the open, or a secret in a file whose name says nothing. Those are named in
#   the plugin README; permissions.deny / sandbox settings there reach further.
#
# WHY A SHELL ENTRY IN FRONT OF THE PYTHON JUDGE (design memo 2026-12-03, codex R1 S)
#   The Bash gate reads its payload with python3 and passes everything when python3 is missing. Copied
#   here, that would make the one promise of this hook false on a machine without python3. So this
#   entry runs first, with POSIX sh and grep only: when python3 does not run, a payload whose raw text
#   carries a secret-file name is blocked (exit 2) and anything else passes. This fallback is weaker than
#   the python judge, by name (codex R1 #1-#4): it does not resolve symlinks, it misses names spelled
#   with JSON escapes (`\u002e` for the dot), and it reads the whole payload, so it also blocks
#   `.env.example` and any call whose other fields (cwd, a Grep pattern) mention such a name. It exists so
#   that a missing python3 does not silently turn the plain case into a pass; the session-start notice
#   still says python3 is missing.
#   A hook that cannot start, crashes or times out is blocked by `onFailure: block` in hooks.json:
#   measured 2026-12-03 (Claude Code 2.1.332, headless, 3/3 per mode) — without it a crashing or
#   timed-out Read hook let the read through in every mode; with it the read was refused.
#
# OFF SWITCH: FH_SECRET_READ=0 in the shell that launches Claude Code (the agent cannot set it from a
#   command — hooks read Claude Code's own environment). Then this hook does nothing.
#
# Writes nothing. No network. Lanes: scripts/test_fh_guard_plugin_lanes.sh L8.

[ "${FH_SECRET_READ:-}" = 0 ] && exit 0
here=$(dirname "$0")
payload=$(cat)

if command -v python3 >/dev/null 2>&1 && python3 -I -X utf8 -c 'import json' >/dev/null 2>&1; then
  printf '%s' "$payload" | python3 "$here/secret_read_gate.py"
  exit $?
fi

# python3 absent or broken: raw-text name check (no JSON parsing available)
if printf '%s' "$payload" | grep -Eiq '(/|"|\\)\.env([."]|$)|\.netrc|\.git-credentials|id_(rsa|ed25519|ecdsa|dsa)|\.p12"|\.pfx"|\.aws(/|\\\\)credentials|"/proc/|"/dev/fd/'; then
  echo "fh-guard: this call names a secret-named file (.env, a key file, credentials) and python3 is not working, so the read gate cannot tell more — blocked. Ask the user; they can read the file themselves or fix python3." >&2
  exit 2
fi
exit 0
