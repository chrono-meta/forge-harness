# fh-guard

Install it, and every Bash call your Claude Code agent makes goes through the FH destructive-op gate
first. Works in any git repo. The repo does not need FH; you keep using whatever agent setup you already
have.

There are no skills, agents or characters. The plugin makes no network calls. Its only write is one line in the session's env file (below). It
ships three hooks: the Bash gate, a gate on reading secret-named files, and a check at session start.

## Install

```
/plugin marketplace add chrono-meta/forge-harness
/plugin install fh-guard@forge-harness
```

**Turn on auto-update.** Third-party marketplaces do not auto-update by default, so a fix to the gate
does not reach you on its own. Turn it on under `/plugin` → Marketplaces → forge-harness, or run
`claude plugin update fh-guard@forge-harness` from time to time.

Requirements:
- Claude Code 2.1.295 or later (`onFailure` on hooks).
- `bash` and `python3`. On Windows you need Git for Windows (it provides Git Bash).

## What it does

The gate is a byte-for-byte copy of FH's `scripts/destructive_pre_gate.sh`. A lane in the FH repo
fails the moment the two differ.

**`bypassPermissions` and `auto` mode.** In these modes no human approves the call, so the gate
**blocks** these commands:
- `git push --force` and its other spellings
- remote branch and tag deletes (`--delete`, `-d`, `:ref`, `--mirror`, `--prune`)
- `git reset --hard`, `git clean -f`, `git checkout .`, `git stash drop` / `clear`, `git branch -D`
- `rm -rf` on `/`, `~` or `.`
- the agent switching the next layer off: `git push --no-verify`, writing `core.hooksPath`, or
  `DESTRUCTIVE_OP_OK=` set inside the command

In these modes an opt-out written into the command (`# noqa: destructive-op`) is ignored. That is on
purpose: the agent that writes the command must not be the one that grants the exception. The block
text tells the agent to stop and ask you. If you decide it should happen, you run the command from your
own terminal.

**Every other mode** (`default`, `acceptEdits`, `plan`, `dontAsk`). The gate only warns. In `default`
mode you still see Claude Code's own permission prompt before the call runs, unless one of your allow rules covers the command.

Set `FH_DESTRUCTIVE_BLOCK=1` in the shell you launch Claude from to block in every mode. Set
`FH_DESTRUCTIVE_BLOCK=0` to only warn, even in bypass and auto. The agent cannot change this from
inside a command: hooks read Claude Code's own environment, not the command's.

## Reading secret-named files

A second hook watches the Read tool, and Grep when its path is a single file. It looks at the file's
**name**, nothing else:

- `.env` and `.env.<anything>`, except exactly `.env.example`, `.env.sample`, `.env.template`, `.env.dist`
  and `.env.defaults`
- `.netrc`, `.git-credentials`, `id_rsa`, `id_ed25519`, `id_ecdsa`, `id_dsa` (not the `.pub` files)
- `*.p12`, `*.pfx`, `~/.aws/credentials`, and anything under `/proc/` or `/dev/fd/`

Names are compared without case. A symlink counts as the file it points to, so `link.txt` → `.env` is
treated as `.env`. Reading part of a file (`offset`, `limit`) does not change anything.

What happens:
- `default`, `acceptEdits`, `plan` and `auto`: the hook tells Claude Code to ask for your approval before
  the read («ask»).
- `bypassPermissions`, `dontAsk`, or a permission mode the hook cannot read: **the read is blocked**, and
  the agent is told to ask you. If you want the file read, open it yourself.
- Any other file (README, source, docs that mention `.env`): nothing happens.

Measured on Claude Code 2.1.332, headless (`claude -p`, nobody to answer), 3 runs per mode: the hook's
«ask» and its block were both refused in bypass, auto and default mode, and a README read went through. Not
measured: an interactive session showing the question to a person, and the `acceptEdits` and `plan` modes.

`*.pem`, `*.key`, `.npmrc`, `.pypirc`, `.envrc`, kubeconfig and `credentials.json` are left out on purpose.
In a name-only count over four repos on a Mac (729,083 files), every `*.pem` and `*.key` hit was a public
CA bundle or a Keynote deck. Add your own rule (below) if these hold secrets on your machine.

Turn this hook off with `FH_SECRET_READ=0` in the shell you launch Claude from. The agent cannot change it
from a command.

**What this hook does not see:**
- `cat .env`, `grep -r TOKEN .` or any other Bash command. In the 2.1.332 measurement the session offered
  no Grep tool at all, so searching a folder went through Bash, where this hook is not called. Where a Grep
  tool exists, a search over a folder is not judged either: only a Grep whose path is one file is.
- A program the agent starts that opens the file itself (a dotenv loader, a test runner), or an MCP tool.
- A hard link to the file under another name, or a symlink changed between the check and the read.
- A secret in a file whose name says nothing.

So this is a question asked at the door, not a lock. To keep a file away from the Read tool in every mode,
add a deny rule yourself, in your own `~/.claude/settings.json` or the project's `.claude/settings.json`:

```json
{
  "permissions": {
    "deny": ["Read(./.env)", "Read(./.env.local)", "Read(~/.aws/credentials)"]
  }
}
```

Measured on the same version: `Read(./.env)` refused the read in bypass, auto and default mode, and an
ordinary file in the same repo was still read. Claude Code's docs say deny rules also cover `cat`, `head`,
`tail`, `sed`, `tee` and redirections in Bash, but not programs that open the file themselves. For those,
the OS-level `sandbox.filesystem.denyRead` setting in Claude Code's sandboxing docs goes further (macOS,
Linux and WSL2). fh-guard never writes these settings for you. If you deny `.env.*`, `.env.example` is
refused too, and a deny rule refuses without asking, so you lose the chance to approve a read.

## When the gate is not really there

| State | What happens |
|---|---|
| The hook cannot start (no `bash`), times out (10 s), exits with a code other than 0 or 2, or prints broken output | **The Bash call is blocked** (`onFailure: block`). |
| `python3` is missing, or is a stub that does not run (the Windows Store `python3` alias) | The gate cannot read the call and lets it through. At session start you see one line: **"fh-guard is NOT active in this session"**. |
| The read hook cannot start, crashes or times out (10 s) | **The read is blocked** (`onFailure: block`). Measured on 2.1.332: without that setting, a crashing or timed-out read hook let the read through in every mode. |
| The read hook runs but `python3` does not | It falls back to a plain text check on the raw call: one that spells out a secret-named file is blocked, anything else goes through. This fallback is weaker. It does not follow symlinks and misses a name written with a JSON escape (`\u002e` for the dot), so those reads go through. It reads every field of the call, so it also blocks `.env.example` and any call whose other fields mention such a name. At session start you still see the «not active» line. This is a chosen trade: blocking every Read without python3 would make Claude Code unusable on that machine, and the likely answer to that is disabling the plugin, which removes both gates. The named-file case stays blocked. |

The python3 check runs once, at session start. If python3 stops working later in the same session (removed,
or a changed PATH), the gate goes quiet again and nothing says so until the next session. Checking python3 on
every Bash call would close that, but it would also block every Bash call on a machine without python3. That
is a different trade from the one above, so it is left open and named here.

🟥 **Windows without Git for Windows (no Git Bash): every Bash tool call is blocked**, and Reads are
expected to be blocked too. Claude Code falls back to PowerShell, which cannot run the `bash` command the
Bash hook uses, and `onFailure: block` turns that into a block. The read hook runs `sh` the same way; if it
cannot start, `onFailure: block` is meant to refuse the read. The read hook on Windows was not measured,
with or without Git Bash. This is a deliberate trade. A gate that is silently off looks exactly like a
guarded session. Install Git for Windows, or disable the plugin.

## What it does not stop

These are named on purpose, not overlooked:
- **Indirection.** A force push inside a script (`bash deploy.sh`), a Makefile target, or an alias. The
  gate reads the command string, not what it runs.
- **Non-git data leaks**, for example `curl --data-binary @.env`. This gate is not an outbound-content
  filter.
- **Deletes through the GitHub API** (`gh api -X DELETE …/git/refs/…`).
- **The agent editing settings** to disable the plugin for the next session.
- **Anything in `default` mode** beyond a warning. There you are the approver.

The hard floor for your remote is server-side branch protection: restrict force pushes and deletions
in your Git host's settings. No client-side hook replaces it.

Some of the gate's text is written for an FH checkout, not for your repo:
- The warning text points at `templates/predelete_check.sh`. That path exists in the FH repo, not in yours.
- The rows for `--no-verify`, `git -c core.hooksPath=…` / `GIT_CONFIG_*`, and `DESTRUCTIVE_OP_OK=` speak of
  «the pre-push layer». fh-guard ships no pre-push hook (a plugin cannot install one), so in your repo
  this hook is the only layer.

The copy is kept byte-identical to the FH gate, so the text changes only when the FH gate changes.

## If you also use FH itself

In an FH checkout whose `.claude/settings.json` already registers the same gate, the gate runs twice.
Claude Code runs a plugin's copy of a hook separately from settings hooks. The verdicts are the same,
so in block mode you see the same message twice. That is noise, not a gap.

## Turn it off

- `/plugin disable fh-guard@forge-harness`, or uninstall it. If you change this outside the `/plugin`
  panel, run `/reload-plugins` or start a new session.
- `disableAllHooks: true`, or a managed `allowManagedHooksOnly`, also turns it off. With either set,
  fh-guard is not running.

## Bash calls do not inherit the session's message channel

Claude Code puts two variables into a session's environment, `CLAUDE_CODE_MESSAGING_SOCKET` and
`CLAUDE_CODE_MESSAGING_TOKEN`. Without fh-guard, every Bash call and every child it starts (a script, a
`make` target) inherits both: a script the agent runs holds the channel the session uses to message
other sessions. At session start, fh-guard appends one line to the file Claude Code runs before each Bash
command (`$CLAUDE_ENV_FILE`):

```
unset CLAUDE_CODE_MESSAGING_SOCKET CLAUDE_CODE_MESSAGING_TOKEN
```

The session's own tools (sending a message to another session) are not Bash calls and keep working. A
`claude -p` started from Bash sets its own channel. Measured on macOS with bash, Claude Code 2.1.330: the names
seen by a Bash call and by a `make` child went from 2 to 0, in 3 of 3 runs; with the plugin loaded
through `--plugin-dir`, a Bash call and its child saw 0 in 3 of 3 runs, against 2 in 3 of 3 without it.

Not covered:
- **Windows, Git Bash included.** PowerShell never runs that file. On Windows the plugin writes nothing,
  because an `unset` line would stop PowerShell commands receiving other hooks' plain `export` lines, and
  the hook cannot tell whether PowerShell commands also run in the session. The channel stays inherited
  there.
- **No env file, or a failed write.** An older Claude Code that gives the hook no `$CLAUDE_ENV_FILE`, or a
  file that cannot be written: the hook stays silent and the channel stays inherited.
- Finding the channel by another route than these two variables. This was not measured.

The line is appended at every session start (resume and compact included). If the same file is reused,
the line repeats; `unset` twice does the same as once.

## What it writes

One line, appended to `$CLAUDE_ENV_FILE` (above), when Claude Code provides that file and the system is
not Windows. Claude Code stores the plugin itself under `~/.claude/plugins/cache/`. The two gates and the
preflight create no logs, ledgers or other files. A lane in the FH repo checks this.
