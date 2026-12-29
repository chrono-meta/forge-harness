#!/usr/bin/env bash
# sync-to-be.sh — hub local (gitignored) → private companion store.
# Mirrors the irreplaceable private half so that: public repo + companion = one complete project.
#   tracks/_meta    → <companion>/tracks-meta   (session meta, signals, manifests)
#   tracks/_audit   → <companion>/tracks-audit  (sister-asset cross-audit records)
#   tracks/the_bible → <companion>/tracks/the_bible (mapped project — nested; projects nest, only hub-meta _meta/_audit flatten)
#   memory/         → <companion>/memory        (durable CC memory — else lost on machine reclaim)
#   CLAUDE.local.md → <companion>/hub-owner     (operator-specific wiring)
# This script is shared verbatim with recognized sibling hubs (e.g. PMH) that mirror to the SAME
# companion store. A non-FH hub's destination dirs get a "-<tag>" suffix (tracks-meta-pmh/, etc.)
# so two hubs never collide on one shared path — see the HUB_SUFFIX guard below. A hub not on that
# list refuses (non-zero exit) rather than writing anywhere.
# Runs from a CC Stop hook (throttled) or manually.
# Override paths via env: HUB_DIR, BE_DIR.
# Usage: bash scripts/sync-to-be.sh [--quiet] [--init]
#   --init   explicitly CREATE the companion store at $BE (mkdir -p + git init -q, one log line saying
#            what was made where). Without it a destination that is not an existing git work tree is
#            REFUSED (rc=12) — a typo in BE_DIR / FH_COMPANION_STORE must never silently clone the
#            private half somewhere new (fh_signal_2026-09-05_sync-guard-failopen-and-alarm-fatigue ⓐ).
# EXIT:  0 = mirrored (or nothing to do)
#        1 = destination-newer guard tripped and the return path does NOT recover it — or any set -e
#            mid-run failure (fail-closed: a red wall, read it)
#        2 = destination-newer, RECOVERABLE: another node advanced and `sync-from-be.sh --dry-run`
#            reports review 0 — nothing was written; run the return path, then re-run (ⓑ, 2026-09-05).
#            Nothing is recovered automatically — only the tone of the message changes.
#        4 = companion store resolves to the hub itself (refuse to commit private content into the hub)
#       10 = $FH is not a recognized hub ("not applicable here" — the Stop hook stamps on 0 or 10)
#       13 = the exclusion list (scripts/sync_excludes.txt) is missing, unreadable, empty, or has an
#            invalid line — nothing was written. Deliberately NOT 10: the Stop hook stamps 10 as a quiet
#            success, so a broken list on 10 would read as "not applicable" and never alarm (2026-10-03).
#       12 = destination guard: $BE is not the ROOT of an existing git work tree (missing · not a dir ·
#            subdirectory of another repo · bare · submodule · a git too old to rule out a submodule —
#            compared by physical path) and --init was not given, or --init could not create it
#            atomically (fail-closed: zero trace), or the store STOPPED being the root of its own work
#            tree mid-run, or its git identity (git dir · common dir) changed mid-run (mirrored, nothing
#            committed — R3 B6 · R4 S1 root re-check · R5 S1 identity pin). Repo-selecting GIT_* env is
#            unset at start so a hook's environment cannot redirect the store (R5 S2). An independent repo whose root sits inside another
#            repo's tree is accepted on purpose (R3 A4, lane B8m). Once validated, every write goes
#            through the PHYSICAL path (R3 S1, lane B8n) and the default destination is derived from
#            the physical hub (R3 S2, lane B8l).
# 🟡 Stop-hook interaction (not testable by the lanes — the hook lives in .claude/settings.local.json,
#    outside the repo): the hook stamps its cooldown only on rc 0/10, so rc=2 is NOT stamped → the
#    3-line notice repeats on every Stop until the return path is run. Whether the hook should also
#    stamp on 2 is a local decision; this script only changed a 21-line wall into 3 lines for that case.
#
# ── WHO TURNS THIS ON, AND ITS SIBLING ────────────────────────────────────────
# This script is one of TWO one-way mirror modes. They differ by AUDIENCE, not mechanism, and
# naming them that way is the point — a reader should be able to tell in one line whether it is
# theirs:
#
#   sync-to-be   (this file) — for someone keeping a PERSONAL research wiki in separate storage.
#                Direction: hub (canonical) → private companion store. Nothing here is shared;
#                the store exists so the public repo + the private half together form one whole
#                project, and so a machine reclaim does not take the private half with it.
#
#   sync-to-org  (sibling, per-org) — for someone syncing an ORGANIZATION-SHARED wiki.
#                Direction: personal canonical → the shared surface the org reads. Same transport,
#                different blast radius: a bad write is visible to other people, so the org mode
#                additionally owes residency review of what crosses (format may cross; private
#                notes and personal directory layout may not).
#
# **Both modes inherit the destination-newer guard below.** That guard is not personal-mode
# housekeeping — it is the floor for one-way mirroring as such, and the org mode needs it MORE:
# in personal mode a silent overwrite loses your own note, in org mode it can lose someone
# else's. Any new mirror mode starts by inheriting it, not by re-deciding it.
#
# Choosing: personal store → this file. Org-shared surface → the org variant, and run a residency
# pass on the crossing set first. Both → run both; they have different destinations and the guard
# keeps them from fighting.

set -euo pipefail

# 🟥 R5 S2 (codex, 2026-09-05): every `git` below must address the store BY PATH. Repo-selecting
# environment (a git hook exports GIT_DIR; a caller may carry GIT_WORK_TREE / GIT_INDEX_FILE …) makes
# `git -C "$BE" rev-parse` answer for the ENV-selected repository — a plain directory would then pass
# the root check and `git add/commit` would land the private half in that other repo. Unset them
# first; nothing here legitimately needs them (lane B8r).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_NAMESPACE 2>/dev/null || true

# THREAT MODEL (stated so severity can be graded against it): the operator's own machine, the
# operator's own store. The guard defends against TYPOS, symlinks, logical/physical path splits,
# stale copies and CONCURRENT LEGITIMATE processes (another hub's sync, a worktree operation, a git
# hook's environment) — not against an adversary who can rewrite the store between two lines of this
# script; such an adversary can rewrite the script itself. Cheap belts against mid-run change are
# still taken where they cannot over-block (identity pin below), and named as belts, not floors.

FH="${HUB_DIR:-${CLAUDE_PROJECT_DIR:-$HOME/projects/forge-harness}}"
# Physical path of an EXISTING dir (`cd -P && pwd -P`); empty if it does not exist. Defined up here
# because the DEFAULT destination already needs it (R3 S2); the destination guard below reuses it.
_phys() { (cd -P "$1" 2>/dev/null && pwd -P); }
# 🟥 R3 (codex cross-family, 2026-09-05) S2: the default companion is the sibling of the PHYSICAL hub.
# With a symlinked HUB_DIR (`/tmp/fh-link → /real/forge-harness`) the logical form `$FH/../fh-be`
# splits in two: the kernel resolves it to /real/fh-be for cp/mkdir/`git -C`, but bash's logical `cd`
# takes it to /tmp/fh-be — files mirrored in one repo, `git add/commit` run in another. Deriving from
# the physical hub keeps the whole run in one place; an explicit BE_DIR is taken as given, and is
# pinned to its physical path once the guard has validated it (S1 below) — that pin is what closes
# the split for every spelling; this derivation keeps the requested path sane before the guard.
_fh_phys0="$(_phys "$FH" || true)"   # R4 A2: a nonexistent HUB_DIR must reach the hub-identity refusal (rc=10), not die here under set -e
BE="${BE_DIR:-${_fh_phys0:-$FH}/../fh-be}"   # companion = documented sibling of the hub (derive with $FH, not a pinned literal)
QUIET=""; INIT=0
for _arg in "$@"; do
  case "$_arg" in
    --quiet) QUIET="--quiet" ;;
    --init)  INIT=1 ;;
    *) echo "[sync-to-be] ⚠️  unknown argument ignored: $_arg (known: --quiet --init)" >&2 ;;
  esac
done

# Hub-identity guard (fail-closed): $FH is context-derived (CLAUDE_PROJECT_DIR), and this is the
# WRITE/push path. Refuse to mirror if $FH is not a recognized hub — e.g. the Stop hook is
# registered globally, or CLAUDE_PROJECT_DIR points at a field project — else a wrong project's
# memory / CLAUDE.local.md would be pushed into the companion store. (Axis-2 challenger 2026-07-05 [B].)
# A refusal exits NON-ZERO — the earlier `exit 0` made a refusal indistinguishable from success to
# every caller (Stop hook, close-chain gate), so a rejected sync silently never ran (pmh-dev#68 ①).
# The code is 10, not 1: this branch now only fires for a hub that is genuinely neither FH nor PMH
# (both of THOSE proceed normally below), so it is the same "not applicable here" case
# sync-from-be.sh already gives its own dedicated code — reserving 1 for a recognized hub that
# errors mid-run (via this script's `set -e`). The distinction matters to the Stop hook specifically:
# it gates its cooldown stamp on this script's exit status (`sync-to-be.sh --quiet && echo $NOW >
# $FLAG`, .claude/settings.json), so an UNDIFFERENTIATED non-zero here — in any project that happens
# to carry this exact hook line but is neither hub — would never stamp the cooldown and re-run this
# guard on every single Stop, forever (Wave-1 review, pmh-dev#68). The hook is updated to treat 10
# the same as 0 for stamping purposes; a real failure (1, or any `set -e` exit) still doesn't stamp.
#
# HUB_SUFFIX namespaces this hub's destination paths under $BE. Two hubs sharing one companion
# store (FH + a sibling, siblings on the same machine, BE derived the same way from each) would
# otherwise both write "tracks-meta/" — the sibling's card would silently overwrite FH's card in the
# exact same file (pmh-dev#68 ②). FH keeps the unsuffixed legacy paths (canonical, oldest, most
# tooling depends on them); a recognized sibling hub gets its own "-<tag>" namespace. A hub this
# script cannot identify refuses rather than guessing a namespace for it.
#
# Resolution itself lives in fh_hub_identity.sh, shared with sync-from-be.sh and
# fh_session_load.sh — see that file's header for why a sibling hub's identifying text is never
# hardcoded in a script that ships in the PUBLIC repo, and why factoring this out (rather than three
# hand-copies) is what a PR review caught was missing: a copy that fixes the write side and forgets
# to fix the two read sides in lockstep is exactly the drift a single sourced source-of-truth closes.
_FH_IDLIB="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/fh_hub_identity.sh"
# shellcheck source=scripts/fh_hub_identity.sh
. "$_FH_IDLIB"
if ! fh_resolve_hub_identity; then
  # 10 means "not my hub" ONLY, here and in sync-from-be.sh's own use of the same code — never
  # repurpose it for a genuine mid-run failure elsewhere in this script. The Stop hook (below)
  # stamps its cooldown on 0 OR 10; reusing 10 for a real error would make that hook treat the
  # failure as a quiet success (Wave-2 review, [B]).
  echo "[sync-to-be] refuse: \$FH ($FH) is not a recognized hub — abort" >&2
  exit 10
fi

# ── Exclusion list: DATA, loaded once, BEFORE anything can write (2026-10-03) ──────────────
# scripts/sync_excludes.txt is the single list both directions read (sync-from-be.sh reads the same
# file through the same loader). It is loaded here, not where it used to be declared further down,
# because --init can create and `git init` the store before that point — a refusal must come first.
# The rationale for each entry stays in the comment block where the literal array used to be.
_FH_SXLIB="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/sync_excludes_lib.sh"
SYNC_EXCLUDES_FILE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/sync_excludes.txt"
SYNC_EXCLUDES=()
if [ -f "$_FH_SXLIB" ]; then
  # shellcheck source=scripts/sync_excludes_lib.sh
  . "$_FH_SXLIB"
fi
if ! type fh_load_sync_excludes >/dev/null 2>&1; then
  echo "[sync-to-be] refuse: exclusion-list loader missing ($_FH_SXLIB) — nothing written (rc=13)" >&2
  exit 13
fi
if ! fh_load_sync_excludes "$SYNC_EXCLUDES_FILE"; then
  echo "[sync-to-be] refuse: $FH_SYNC_EXCLUDES_ERR — nothing written (rc=13)" >&2
  exit 13
fi
# The operator-private area's directory name lives HERE, not in fh_hub_identity.sh — that file
# ships in the public npm package and this name is an operator-private token there (the pre-publish
# confidentiality scan blocked `npm publish` on it, 2026-08-21). This script does not ship, and it
# is the only consumer of $HO, so the name belongs at the consumer.
HO="hub-owner$HUB_SUFFIX"

# Cross-hub mutual exclusion (Wave-1 review, pmh-dev#68 [S]; lock ordering hardened by codex
# cross-family review [A]). Before HUB_SUFFIX, a non-FH hub always refused above and never reached
# any of this, so $BE only ever had ONE writer (this hub's own Stop hook, throttled to one run per
# 300s). Now FH and PMH can both be inside it at once — un-serialized, that lets one hub's `git
# rebase --abort` (in maybe_push, below) tear down the OTHER hub's live `git pull --rebase`, or let
# one hub's add/commit land mid-write of the other's. The lock is acquired HERE — before the mirror
# phase below ever touches $BE — not later next to the git operations: git add/commit only stage
# what THIS run explicitly adds, so a same-namespace collision there was already narrow, but the
# mirror phase (`sync_dir`/`sync_file`, all rsync/tar/cp) writes files on disk with no such
# scoping, and codex's review is right that letting it run lock-free just moves the race earlier
# instead of closing it — a busy-lock timeout used to return 0 *after* dirtying the shared tree.
# `flock` would be the obvious tool but ships on neither stock macOS (this operator's platform) nor
# BSD — `mkdir` is atomic on every POSIX filesystem and needs no external binary. Shared (unsuffixed)
# lock path: both hubs must serialize against EACH OTHER, not just themselves.
#
# ── Destination guard (fail-closed) — BEFORE the lock mkdir, before anything touches $BE ──────────
# Measured 2026-09-05: `BE_DIR=/tmp/__nonexistent__ bash sync-to-be.sh` created that path and mirrored
# the private half into it — 838+93+61 files, 15 MB, rc=0, no warning. A single typo in the
# documented `export FH_COMPANION_STORE=...` line therefore cloned tracks/_meta, memory/ and
# CLAUDE.local.md to an arbitrary directory, silently. That is the publish direction, so it fails
# CLOSED here: the destination must ALREADY be the root of a git work tree, or the caller must
# say `--init` — an explicit act that logs what it makes and where. "The destination does not exist"
# never means "it may be created" (CLAUDE.md §Irreversibility: applicable-but-missing ≠ not-applicable).
# 🟥 R2 (codex cross-family, 2026-09-05): "inside SOME git work tree" was too weak — a typo that lands
# in an existing subdirectory of ANOTHER repository passed, and the private half went into a foreign
# repo (the original scenario, one level deeper). So the destination must be a git work tree's
# ROOT ITSELF, compared by PHYSICAL path (`cd -P && pwd -P` on both sides — a symlink that displays as
# a harmless BE= can resolve inside someone else's repo). Subdirectories, bare repos and submodules
# are refused. Both the requested and the resolved path are logged on refuse and on pass.
# (_phys() is defined at the top of the file — the default BE derivation already needs it.)
_be_reason=""
_be_root_ok() {   # $1 = physical dir. Sets _be_reason on failure.
  local p="$1" inside top sup
  inside="$(git -C "$p" rev-parse --is-inside-work-tree 2>/dev/null || echo none)"
  case "$inside" in
    true) ;;
    false) _be_reason="a BARE repository (or its .git dir) — not a work tree"; return 1 ;;
    *)     _be_reason="not inside any git work tree"; return 1 ;;
  esac
  # R3 A3 (codex): a git older than 2.13 does not know --show-superproject-working-tree. `rev-parse`
  # then ECHOES the unknown option back on stdout with rc=0 (measured on git 2.50 with a misspelled
  # option), so "non-empty ⇒ submodule" refused with a nonsense reason ("a SUBMODULE of --show-…"),
  # and a git that errors instead was read as "no superproject" by the old `|| true`. Both are now
  # refused with the real reason — fail-closed: a submodule cannot be ruled out, so it is not passed.
  if ! sup="$(git -C "$p" rev-parse --show-superproject-working-tree 2>/dev/null)"; then
    _be_reason="a work tree whose git could not answer --show-superproject-working-tree (git < 2.13?) — cannot rule out a submodule, refusing (fail-closed)"; return 1
  fi
  case "$sup" in
    "") ;;
    --*) _be_reason="a work tree whose git echoed --show-superproject-working-tree back instead of answering it (needs git ≥ 2.13) — cannot rule out a submodule, refusing (fail-closed)"; return 1 ;;
    *)   _be_reason="a SUBMODULE of $sup — refusing to write into a nested repo"; return 1 ;;
  esac
  top="$(_phys "$(git -C "$p" rev-parse --show-toplevel 2>/dev/null)")"
  [ "$top" = "$p" ] || { _be_reason="a SUBDIRECTORY of another repository's work tree ($top), not its root — refusing to write into a foreign repo"; return 1; }
  # R3 A4 (codex, DECLINED with grounds): an INDEPENDENT repository whose root happens to sit inside
  # another repository's tree (`/parent-repo/companion/.git`) passes — it IS a work tree root, and only
  # a deliberate act creates one there (--init refuses to initialize inside an existing tree). The
  # class this guard exists for — a typo landing in a foreign SUBDIRECTORY — never carries its own
  # .git. Walking the parents would refuse every legitimate "all my repos live under one git-managed
  # directory" layout to close a case no typo can produce. Lane B8m pins the accepted behavior.
  return 0
}
_fh_phys="$(_phys "$FH")"
if [ -d "$BE" ]; then _be_phys="$(_phys "$BE")"
elif [ -d "$(dirname "$BE")" ]; then _be_phys="$(_phys "$(dirname "$BE")")/$(basename "$BE")"
else _be_phys=""; fi
# ORDER (A2): the self-hub check runs BEFORE the destination guard, on physical paths — `$FH/subdir`
# must exit 4 ("you pointed the store at the hub itself"), not 12, so the operator reads the right
# remedy. The toplevel-equality check further down stays as a second belt for the git-resolved form.
if [ -n "$_be_phys" ] && [ -n "$_fh_phys" ] && { [ "$_be_phys" = "$_fh_phys" ] || case "$_be_phys" in "$_fh_phys"/*) true ;; *) false ;; esac; }; then
  echo "🟥 동반 저장소가 허브 자신(또는 그 하위)을 가리킨다 — 비공개 내용을 여기 커밋하지 않는다." >&2
  echo "   BE=$BE → $_be_phys" >&2
  echo "   FH=$FH → $_fh_phys" >&2
  echo "   BE_DIR 을 고쳐라. (허브가 아닌 «별도» 저장소여야 한다)" >&2
  exit 4
fi
# --init hardening (found by CI, 2026-09-05): a store this script just created has no committer
# identity of its own, and on a machine where git cannot auto-detect one (GitHub runners, some
# containers — "unable to auto-detect email address") the FIRST commit dies with rc=128 after the
# mirror already ran. A machine-local fallback identity is set in the new repo only, only when no
# identity resolves from any scope; an operator's global identity is never overridden.
_init_identity() {   # $1 = physical repo path
  git -C "$1" config --get user.email >/dev/null 2>&1 || { git -C "$1" config user.email "sync-to-be@$(hostname -s 2>/dev/null || echo local)"; echo "[sync-to-be] --init: no git identity resolved — set a repo-local fallback (user.email sync-to-be@host)" >&2; }
  git -C "$1" config --get user.name  >/dev/null 2>&1 || git -C "$1" config user.name "sync-to-be"
}
if [ "$INIT" = "1" ]; then
  if [ ! -e "$BE" ]; then
    # A4: atomic create — parent must already exist and be writable, ONE leaf level (`mkdir`, never
    # -p: a missing parent under `set -e` would otherwise leave a half-made chain), and a failed
    # `git init` rolls the leaf back so a failed --init leaves zero trace.
    _be_parent="$(dirname "$BE")"
    if [ ! -d "$_be_parent" ] || [ ! -w "$_be_parent" ]; then
      echo "🚫 sync-to-be REFUSED (rc=12) — --init needs an EXISTING, writable parent directory:" >&2
      echo "   BE=$BE   parent=$_be_parent ($([ -d "$_be_parent" ] && echo 'not writable' || echo 'does not exist'))" >&2
      echo "   Nothing was created. Create the parent yourself, then re-run with --init." >&2
      exit 12
    fi
    if ! mkdir "$BE" 2>/dev/null; then
      echo "🚫 sync-to-be REFUSED (rc=12) — --init could not create $BE (nothing created)" >&2; exit 12
    fi
    if ! git -C "$BE" init -q 2>/dev/null; then
      rmdir "$BE" 2>/dev/null || true
      echo "🚫 sync-to-be REFUSED (rc=12) — git init failed in $BE; the directory was removed again (zero trace)" >&2; exit 12
    fi
    _be_phys="$(_phys "$BE")"
    _init_identity "$_be_phys"
    echo "[sync-to-be] --init: created companion store at $BE → $_be_phys (mkdir + git init -q)" >&2
  elif [ -d "$BE" ] && [ "$(git -C "$_be_phys" rev-parse --is-inside-work-tree 2>/dev/null || echo none)" = "none" ]; then
    # Only a directory that is inside NO work tree may be initialized — `git init` inside another
    # repository's tree would create a nested repo there, which is the foreign-repo write this guard
    # exists to refuse (that case falls through to the root check below and exits 12).
    if ! git -C "$_be_phys" init -q 2>/dev/null; then
      echo "🚫 sync-to-be REFUSED (rc=12) — git init failed in existing directory $BE" >&2; exit 12
    fi
    _init_identity "$_be_phys"
    echo "[sync-to-be] --init: initialized git repo in existing directory $BE → $_be_phys" >&2
  fi
fi
if [ ! -d "$BE" ] || [ -z "$_be_phys" ] || ! _be_root_ok "$_be_phys"; then
  echo "" >&2
  echo "🚫 sync-to-be REFUSED (rc=12) — destination is not the ROOT of an existing git work tree:" >&2
  echo "   BE=$BE → ${_be_phys:-<unresolvable>}" >&2
  if [ ! -e "$BE" ]; then echo "   → the path does not exist. Nothing was created, nothing was written." >&2
  elif [ ! -d "$BE" ]; then echo "   → the path exists but is not a directory." >&2
  else echo "   → it is $_be_reason." >&2; fi
  echo "   Most likely a typo in BE_DIR / FH_COMPANION_STORE — check the spelling first." >&2
  echo "   Creating a NEW companion store is an explicit act:  bash \"$0\" --init   (parent must exist)" >&2
  exit 12
fi
# 🟥 R3 S1 (codex, 2026-09-05): from here on EVERY path below goes through the physical directory the
# guard just validated. Keeping the requested spelling (a symlink, say) would re-resolve it on each
# write — a link retargeted between validation and the mirror would redirect the private half into
# whatever it points at NOW (TOCTOU). The lock dir, the mirror, the second belt and the final `cd` all
# read $BE, so pinning it once here closes every consumer at once (lane B8n injects the retarget during
# the lock wait and asserts the mirror still lands in the validated root).
BE_REQUESTED="$BE"; BE="$_be_phys"
# R5 S1 (codex): the root check compares PATHS; a `.git` swapped mid-run for a gitfile that points at
# another repository's git dir keeps the same toplevel and would pass the belt's re-check — so the
# git IDENTITY (absolute git dir + common dir) is pinned here and must be unchanged at the belt.
# R5 B1 (codex): both pins happen BEFORE the "destination:" line below — the lanes wait for that line as
# their "validated" marker, so everything the belt later compares against must already be recorded.
_be_gitdir0="$(git -C "$BE" rev-parse --absolute-git-dir 2>/dev/null || true)"
_be_common0="$(git -C "$BE" rev-parse --git-common-dir 2>/dev/null || true)"
[ "$QUIET" = "--quiet" ] || echo "[sync-to-be] destination: $BE_REQUESTED → $BE (git work tree root)"

# DEFINED HERE, NOT AT ITS OLD SITE ~50 LINES BELOW (fixed 2026-08-16, reproduced first).
# The lock loop below calls `log`. Bash resolves an unknown name through PATH, and macOS ships
# `/usr/bin/log` — so on the CONTENTION path (and only there) `log "companion store busy…"` became
# a syslog invocation that exits 64, and `set -euo pipefail` then killed the script before the
# `exit 0` on that same line could run. The close chain saw a hard failure where the code says
# "next run will retry". Known-positive used to find and confirm it: hold the lock
# (`mkdir "$BE/.sync.lock.d"`) and run — rc was 64 with `log: Unknown subcommand`, now 0.
# The contention path only executes under contention, which is why two parallel sessions on one
# companion store were needed to surface a defect that had been shipping.
log() { [ "$QUIET" = "--quiet" ] || echo "[sync-to-be] $*"; }

# Branch guard (2026-12-16). The store is committed and pushed on whatever branch is checked out there.
# A sync that ran while a person had a feature branch checked out in the store put its commit on that
# branch (companion-store commit 9b7c414 rode a docs PR into main). Refuse before anything is written when
# the store's remote names a default branch and the checked-out branch is not it (detached HEAD included).
# Named residual: a store whose remote default is unknown (a fresh --init store, no origin/HEAD) is not
# checked — such a store has no push either. Under launchd this refusal lands only in the err log.
# Full ref names, not --short: a tag with the branch's name makes --short print «heads/main» (codex R1).
_be_default="$(git -C "$BE" symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null || true)"
_be_default="${_be_default#refs/remotes/origin/}"
# The same check runs again right before `git add` and before any push: the 9b7c414 case was a branch
# switched in the store WHILE a sync was running, which a start-only check does not see.
_be_off_default() {   # prints the checked-out branch ('' = detached) and returns 0 when it is not the default
  [ -n "$_be_default" ] || return 1
  local _h; _h="$(git -C "$BE" symbolic-ref --quiet HEAD 2>/dev/null || true)"
  [ "$_h" = "refs/heads/$_be_default" ] && return 1
  printf '%s' "${_h#refs/heads/}"; return 0
}
if _be_branch="$(_be_off_default)"; then
  echo "🚫 sync-to-be REFUSED (rc=15) — the companion store has '${_be_branch:-<detached HEAD>}' checked out, not its default branch '$_be_default'. Nothing was written." >&2
  echo "   Switch it back (git -C \"$BE\" switch $_be_default) and re-run — a sync never commits onto another branch." >&2
  exit 15
fi

LOCKDIR="$BE/.sync.lock.d"
LOCK_WAIT=0
while ! mkdir "$LOCKDIR" 2>/dev/null; do
  # A lock whose mtime is older than 120s is a killed process's leftover: a live run re-touches its lock
  # every few seconds (_lock_beat below). Reclaim rather than wait forever. Until 2026-12-24 the age was
  # measured from the START of the run, on the premise that a run finishes in seconds; with ~930,000
  # files under tracks/ a run takes 30+ minutes, so a second run stole a live lock and committed the store
  # between the first run's strip and re-stamp (769 mirror files without their banner, one emptied).
  if [ -d "$LOCKDIR" ]; then
    # `date -r` failing (non-BSD date, or the dir vanishing between the -d test and this call) must
    # NOT read as "epoch 0" — that would make age ~55 years and every lock look stale, disarming the
    # lock entirely on the very run this staleness check exists to protect (Wave-2 review, [A], and
    # independently corroborated by codex's cross-family review: "not found ≠ 0"). Unreadable mtime
    # → assume NOW (freshest possible reading; worst case is one extra wait cycle, never a false steal).
    lock_age=$(( $(date +%s) - $(date -r "$LOCKDIR" +%s 2>/dev/null || date +%s) ))
    if [ "$lock_age" -gt 120 ]; then
      # `rmdir` here (plain, unconditional) is the exact bug this line replaces: two processes can
      # BOTH read the same lock as stale and BOTH `rmdir` + loop back to `mkdir` — the second one to
      # arrive removes the FIRST one's brand-new, live lock, and mutual exclusion is broken by the
      # code that exists to protect it (Wave-2 review, [S]). `mv` on a shared source is atomic: only
      # one racer's rename can succeed (the source is gone for everyone else the instant it wins), so
      # exactly one process reclaims and the rest fall through to a normal (now-fresh) staleness read.
      if mv "$LOCKDIR" "$LOCKDIR.stale.$$" 2>/dev/null; then
        rmdir "$LOCKDIR.stale.$$" 2>/dev/null || true
        log "reclaimed a stale sync lock (${lock_age}s old — a prior run's leftover)"
      fi
      continue
    fi
  fi
  LOCK_WAIT=$((LOCK_WAIT + 1))
  [ "$LOCK_WAIT" -le 15 ] || { log "companion store busy (another hub is syncing) — next run will retry"; exit 0; }
  sleep 1
done
# Heartbeat: keep the lock's mtime fresh while THIS process is alive. The signal is the mtime, not a pid
# file, because the other hub's sync shares this lock dir and only reads its age — it needs no change.
# The loop ends by itself when the run is gone (kill -9 included), so a dead run's lock still ages out.
# stdio goes to /dev/null: a hook that waits for this script's output must not wait for the loop's sleep.
# `touch -c` never creates: a lock that is gone stays gone.
# The run is identified by pid AND start time, so a reused pid does not keep a dead run's lock fresh (codex R1);
# where `ps -o lstart=` is unavailable only the pid is compared. TERM ends the loop together with its sleep.
# Named residuals: (1) a run frozen for >120s (machine sleep, SIGSTOP) can lose its lock before the next beat;
# (2) kill -9 on this shell alone leaves its current rsync running while the lock ages out; (3) a sync script
# sharing this lock WITHOUT a heartbeat still looks dead to this one after 120s; (4) two waiters that read the
# same dead lock at the same instant: the slower `mv` can take the faster one's new lock. 2-4 are older than this.
_LOCK_BEAT_PID=""
_lock_started() { ps -o lstart= -p "$$" 2>/dev/null || true; }
_LOCK_STARTED="$(_lock_started)"
_LOCK_BEAT_S="${FH_SYNC_LOCK_BEAT:-20}"
case "$_LOCK_BEAT_S" in ''|*[!0-9]*|0*|???*) _LOCK_BEAT_S=20 ;; esac   # 1-99; anything else would beat too rarely or not at all
_lock_beat() {
  set +e   # a failed touch must not end the loop while the run goes on
  local _sl="" _now
  trap '[ -z "$_sl" ] || kill "$_sl" 2>/dev/null; exit 0' TERM
  while kill -0 "$$" 2>/dev/null; do
    case "$(ps -o stat= -p "$$" 2>/dev/null)" in *Z*) break ;; esac   # killed but not yet reaped by its parent: kill -0 still succeeds (codex R3)
    _now="$(_lock_started)"
    [ -z "$_now" ] || [ -z "$_LOCK_STARTED" ] || [ "$_now" = "$_LOCK_STARTED" ] || break   # no baseline (ps failed at the start) = pid only
    touch -c "$LOCKDIR" 2>/dev/null
    sleep "$_LOCK_BEAT_S" & _sl=$!
    wait "$_sl"
  done
}

# EXIT alone does not fire on an uncaught SIGTERM/HUP (bash kills the process outright) — and this
# script IS killed mid-run by its own Stop-hook throttle window on occasion (see maybe_push's rebase
# cleanup below, which exists for exactly that). Catch the common terminating signals too so a killed
# run's lock still gets released instead of waiting out the 120s reclaim (Wave-2 review, [B]).
# The signal traps must also END the run: listed with EXIT, the handler returned 0 and bash carried on
# after a TERM, so a killed sync kept syncing (same defect as sync-from-be.sh's trap, 2026-12-14).
# 128+N is the shell's own signal status. The signal traps ONLY exit: `exit` runs the EXIT trap, which
# releases the lock once. Releasing it in the signal trap too would release it twice, and a sync waiting
# for the lock can take it between the two — the second rmdir then frees the new holder's lock and two
# writers run at once (codex R4, 2026-12-14).
# Between strip_banner and stamp_banner one store directory holds bare (unbannered) mirror files. A run
# that ends inside that window (signal or any exit) left them bare until the next run re-stamped them —
# measured 2026-12-14: 6,250 files. sync_dir records the directory here while it is bare, and the EXIT
# trap re-stamps it BEFORE releasing the lock, so no other writer can take the store in between.
# Two phases, because the right mtime depends on whether rsync finished (codex R2):
#   pre  — rsync had not finished. A file may still hold OLD content, so it keeps its OWN mtime: giving it
#          the source's mtime would make rsync's size+mtime quick-check skip it forever if the sizes match.
#   post — rsync finished; stamp_banner was running. Content matches the source, so the source mtime goes
#          back (a fresh mtime would trip the destination-newer guard next run). This includes a file killed
#          between its mv and its touch, which stamp_banner skips because it already carries the banner.
_BARE_DST=""; _BARE_SRC=""; _BARE_PHASE=""
_on_exit() {
  # A second signal while re-stamping would `exit` from inside this trap and skip the rmdir below,
  # leaving the lock to the 120s reclaim. The re-stamp is one bounded directory: finish it, then release.
  trap '' HUP INT TERM
  # set -euo pipefail is on (top of file): one failed `touch -r` (a source removed mid-run) would end
  # this trap there — files left bare, rmdir skipped, exit status replaced (codex R1).
  set +e
  if [ -n "$_BARE_DST" ]; then
    local _f _s
    if [ "$_BARE_PHASE" = "post" ]; then
      stamp_banner "$_BARE_DST" "$_BARE_SRC"
      while IFS= read -r _f; do
        _s="$_BARE_SRC/${_f#"$_BARE_DST"/}"; [ -f "$_s" ] && touch -r "$_s" "$_f" 2>/dev/null
      done < <(find "$_BARE_DST" -type f -name '*.md' ! -path '*/logs/*' 2>/dev/null)
    else
      stamp_banner_keep_mtime "$_BARE_DST"
    fi
    _BARE_DST=""
  fi
  if [ -n "$_LOCK_BEAT_PID" ]; then kill "$_LOCK_BEAT_PID" 2>/dev/null; wait "$_LOCK_BEAT_PID" 2>/dev/null; fi
  rmdir "$LOCKDIR" 2>/dev/null || true
}
trap '_on_exit' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
_lock_beat </dev/null >/dev/null 2>&1 &
_LOCK_BEAT_PID=$!

# CC stores per-project memory under ~/.claude/projects/<encoded-abs-path>/memory.
# The encoding maps path separators (/ \ :) → '-', so it differs per OS, and git-bash's
# posix path ($HOME=/c/...) does NOT match CC's native-path encoding on Windows (C:\… →
# C--…). The dir therefore CANNOT be computed by sed-ing $FH — resolve it by globbing the
# encoded tail (parent + project folder), which is identical on macOS and Windows.
# (fh_signal 2026-06-19: Windows mis-encoded memory dir → Stop-hook never mirrored memory.)
HAVE_RSYNC=0; command -v rsync >/dev/null 2>&1 && HAVE_RSYNC=1
resolve_mem_dir() {
  local root="$1" projects="$HOME/.claude/projects" tail d
  [ -d "$projects" ] || return 0
  tail="$(basename "$(dirname "$root")")-$(basename "$root")"   # e.g. projects-forge-harness
  for d in "$projects"/*"$tail"/; do [ -d "${d}memory" ] && { printf '%s' "${d}memory"; return 0; }; done
  for d in "$projects"/*"$tail"/; do [ -d "$d" ] && { printf '%s' "${d}memory"; return 0; }; done
  return 0
}
MEM="$(resolve_mem_dir "$FH")"

TOTAL=0   # files synced (rsync mode, countable)
DIRTY=0   # cp-fallback mode can't count cheaply → mark work done, let git-diff gate decide

# sync_dir SRC DST — append-only rsync (no --delete); skips silently if SRC missing.
# ── Destination-newer guard (fail-closed) ─────────────────────────────────────
# This transport is ONE-WAY: FH is canonical, the companion store is the mirror. rsync does not
# ask whether the destination is newer — it just overwrites. That is a SILENT data-loss path, and
# it fired twice: 2026-07-26, two consecutive sessions wrote a session card directly into the
# companion store (the session-start rule says "pull the companion store and read INDEX first",
# so the store is where an agent naturally starts reading — and therefore where it writes). The
# next sync replaced card v9 (7,567 B) with the older FH v8 (5,299 B); v10 went the same way.
# Neither loss was caught by a checker: the close-check reported "card-last violated", which is a
# TIMESTAMP-ORDER complaint, not an overwrite complaint — it was measuring an adjacent symptom.
# Discovery was accidental (someone noticed a byte count matching the old version).
#
# So: before overwriting, if the destination file is NEWER than its source, ABORT. Loss is
# irreversible; an unclear case stops rather than proceeds (§Irreversibility Surface-Class
# Degrade Invariant). Override channel matches the existing gates' shape: SYNC_OVERWRITE_OK=1,
# explicit and logged.
# SINGLE SOURCE for what this transport copies. The guard below and the rsync/tar calls MUST use
# the same set: a guard that inspects files the sync never writes produces false aborts, and one
# that misses files the sync does write produces false passes. (Measured on the first calibration
# run of this very guard: `logs/` is excluded from the copy but was being scanned, so a normal
# sync aborted on two launchd log files the transport never touches. Same divergence class the
# gate pathspec hit earlier the same day — two lists describing one thing.)
# `.fh_node_state` 는 **기계 고유** 상태다(노드 id·마지막 세션 시각·그 노드가 본 HEAD).
# 컴패니언 스토어로 흘려보내면 노드마다 값이 엇갈려, 역방향 sync 가 생기는 순간 NODE_ID 가
# 번갈아 뒤집히며 모든 세션에서 재점검 배너가 뜬다(cross-family 리뷰 2026-07-30, 전방 투기적).
# `.close_stamps_<date>` 도 같은 이유로 여기 합류한다(pmh-dev#69 리뷰가 잡은 A2) — 처음엔
# merge=union 대상으로 분류했었는데, session_close_check.sh 가 이 파일을 **로컬 카운트**로
# 읽는다(grep -c . → "오늘 몇 번 닫았나"). union 은 정확히 그 소비 패턴과 충돌한다: 되돌아오는
# pull_dir 경로가 이 파일을 배제 목록에 안 넣었더니, 두 노드가 같은 날 각자 한 번씩 닫아도
# 합집합이 내려와 "2번 닫음"으로 잘못 세고, session_close_check.sh 가 불필요한 재작업을
# 지시한다 — 흔한 케이스가 흔하게 오탐한다는 뜻. 이 파일은 크로스머신 소비자가 아예 없으므로
# (기계고유 카운터), .fh_node_state 처럼 통째로 sync 대상에서 뺀다 — 머신 스코프조차 불필요.
# `manifests/` · `_index/` (2026-09-03, found by the Air node): these are the RE-HOME targets — this
# script writes its own edit_manifest.yaml to tracks-meta/manifests/<MID>.yaml (:52x) and MEMORY.md
# to memory/_index/<MID>.md. The return path never pulls a peer's copies of them (sync-from-be.sh
# `! -path '*/manifests/*' ! -path '*/_index/*'`), but the forward path had no matching exclude —
# so a hub that somehow holds tracks/_meta/manifests/<peer>.yaml pushed it path-for-path onto the
# peer's LIVE re-homed file and tripped the destination-newer abort on the other node. Symmetric
# now: a directory that exists only as a re-home target is never mirrored as ordinary content.
# '.git/' (2026-09-15, 4th recurrence): a NESTED repo's .git/index under tracks/ was picked up by
# check_dest_newer and produced a false abort. It is written by git, not by the mirror, so the
# question this guard asks ("who edited this?") does not apply to it at all.
# NAMED RESIDUAL (cross-family codex, 2026-09-15): this also excludes a *payload* directory that
# happens to be named '.git'. Accepted — that shape has never occurred here, and the alternative
# is the false abort that has now recurred four times. A '.git' that is a FILE (submodule/worktree
# link) is NOT matched by '*/.git/*' and stays guarded, which is the conservative direction.
# 'vendor/' (2026-09-28, 운영자 결정): 챔버 측정용으로 받은 **서드파티 클론**(tracks/_chamber/<run>/.../vendor/)이
# 2026-09-27 동기화로 동반 저장소에 726 파일 실렸다 — 라이선스 없는 저장소 포함. 동반 저장소는 우리 기록의
# 비공개 반쪽이지 남의 코드 보관소가 아니다. 이 스크립트는 삭제를 전파하지 않으므로(append-only) 한 번 실리면
# 로컬을 지워도 남는다 — 들어가는 문에서 막는다. 명명된 잔여: 우리 것인데 이름이 'vendor' 인 디렉터리도 빠진다
# (2026-09-28 현재 tracks/ 전체에 vendor 디렉터리는 그 챔버 하나뿐이었다 — find 실측).
# '.pending' · '.pending_*' · '.last_payload' (2026-10-03, fh_signal_2026-09-30_compaction-digest-stale):
# scripts/compaction_probe.sh 의 **세션 일회성 표지**다(압축 복구 digest 가 1회 소비하고 지우는 마커 ·
# 마지막 PreCompact 페이로드). 동반 저장소로 흘려보내면 git 추적 파일이 되고, 소비해서 지운 뒤에도
# 복귀 경로가 되살린다 — 실측: 08-08 구형식 `.pending` 이 그렇게 살아남아 09-30·10-03 세 세션에 남의
# 봉인을 주입했다. 봉인 본문(seal_*.md)은 기록이라 계속 간다. 이 목록 하나가 복귀 경로(sync-from-be.sh)의
# 제외 목록이기도 하다 — 두 스크립트가 같은 데이터 파일(scripts/sync_excludes.txt)을 같은 로더로 읽는다.
# 명명된 잔여: tracks/ 어디든 이 이름이면 빠진다(2026-10-03 find 실측: compaction/ 밖에는 0개).
# 🟥 2026-10-03: the list itself now lives in scripts/sync_excludes.txt and is loaded near the top
# (SYNC_EXCLUDES is already populated by the time this line is reached). The paragraphs above remain
# the WHY for each entry; the file is the WHAT. Do not re-declare the array here — a second
# declaration is exactly the drift this move closes.

NEWER_HITS=""

# mtime-newer is the CHEAP screen, not the verdict. Measured 2026-07-28 (n=2 files, one run):
# after a successful sync this script COMMITS the companion store and, when another machine has
# pushed, REBASES it — and a rebase re-checks-out the working tree, stamping every touched file
# with `now`. The next run then aborted on two files whose content was byte-identical to their
# source. That is the same "guard fires on this script's own output" trap the banner logic warns
# about at line ~125, arriving by a different door (git, not the decorator), so the mtime restore
# there does not cover it.
#
# Why content is the right discriminator: the loss this guard prevents is "the mirror holds
# something the hub does not". If the bytes match, an overwrite transfers nothing and CANNOT lose
# anything — so skipping the abort is not a relaxation of the guard, it is the guard's own
# definition applied precisely. A real mirror edit still differs in content and still aborts
# (verified: the 2026-07-28 session card, where the mirror was a strict superset, still trips it).
#
# This matters beyond noise: an abort that fires on every healthy run trains `SYNC_OVERWRITE_OK=1`
# into muscle memory, and a reflex-overridden guard is a decoration on an irreversible surface.
_dest_content_differs() {   # $1 = src file, $2 = dst file  → 0 if they differ (real hit)
  local s="$1" d="$2"
  # A mirrored .md carries the injected banner on line 1; compare like-for-like by dropping it.
  if head -1 "$d" 2>/dev/null | grep -q 'MIRROR COPY'; then
    ! tail -n +2 "$d" 2>/dev/null | cmp -s - "$s"
  else
    ! cmp -s "$d" "$s"
  fi
}

check_dest_newer() {   # $1 = src dir, $2 = dst dir
  local src="$1" dst="$2" rel s d
  [ -d "$dst" ] || return 0
  # 🟥 세 번째 자리 닫음 (2026-09-18) — #740 이 tar 폴백(④)·복귀 경로(⑤)를 배열에 결박한 뒤 자기
  # 커밋 메시지에서 "남은 것"으로 지목한 자리가 바로 이 find 술어였다. SYNC_EXCLUDES 를 find
  # 문법으로 손으로 다시 적지 않는다 — sync_dir() 의 tar 폴백에 있는 배열 변환과 같은 발상:
  # '/'로 끝나면 -path, 아니면 -name (줄 번호는 드리프트하니 이름으로 찾아라: sync_dir 함수 안,
  # SYNC_EXCLUDES 를 순회하며 tar 의 --exclude 인자를 만드는 for 루프).
  # SYNC_EXCLUDES 에 새 항목이 추가되면 이 배열도 같이 늘어난다 — 손으로 맞출 두 번째 자리가
  # 이제 없다 (검사는 scripts/sync_guard_check.sh §1, 클래스 증명은 scripts/sync_to_be_lanes.sh
  # 의 find-predicate parity 레인).
  # 빈 배열 가드: bash 3.2 + `set -euo pipefail`(파일 상단) 에서 "${a[@]}" 는 원소 0개일 때
  # unbound variable 로 죽는다(실측) — SYNC_EXCLUDES 가 지금은 절대 비지 않지만, 이 find
  # 호출부가 그 가정에 기대지 않도록 ${dexclude[@]+"${dexclude[@]}"} 관용구를 쓴다(같은
  # 관용구가 scripts/fh-dispatch.sh 에도 있다, "expands to nothing when unset instead of
  # erroring"로 스스로 설명).
  local dexclude=() _e
  # 🟥 `set -u` 에서 `"${SYNC_EXCLUDES[@]}"` 는 배열이 비거나 미설정이면 그 자리에서 죽는다 —
  # 그러면 이 함수가 sync 전체를 **거짓 중단**시킨다. 손으로 적던 옛 술어는 배열에 의존하지
  # 않았으므로 이건 이 변경이 새로 들이는 실패 경로다(cross-family codex 지목). 같은 관용구를
  # 아래 `dexclude` 확장과 대칭으로 쓴다.
  for _e in ${SYNC_EXCLUDES[@]+"${SYNC_EXCLUDES[@]}"}; do
    case "$_e" in
      */) dexclude+=(! -path "*/${_e%/}/*") ;;
      *)  dexclude+=(! -name "$_e") ;;
    esac
  done
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    rel="${s#$src/}"
    d="$dst/$rel"
    [ -f "$d" ] || continue
    # newer destination AND divergent content = someone edited the mirror directly
    if [ "$d" -nt "$s" ] && _dest_content_differs "$s" "$d"; then
      NEWER_HITS="$NEWER_HITS  $d  (newer than $s)
"
    fi
  done < <(find "$src" -type f ${dexclude[@]+"${dexclude[@]}"} 2>/dev/null)
}

# ── Shared abort message for BOTH destination-newer sites ─────────────────────
# ONE function, deliberately: the file-level guard below was added because "a guard applied to some
# callers of a shared hazard is not a guard; it just relocates the hole". The same argument applies
# to the guard's MESSAGE — the two copies had already drifted (the dir-level one named a remedy the
# file-level one did not), and a remedy that exists in one branch is invisible from the other.
#
# MEASURED 2026-08-20 (air node, n=4 files, one run) — why the old wording was wrong:
#   The old text asserted ONE cause: "A newer file there means it was edited in the MIRROR."
#   All four files that tripped it had last been written by a `sync:` commit from ANOTHER NODE
#   (git log -1 on each: the pro node's own forward sync), and every mirror copy was a strict
#   superset of the hub's. Nothing had been edited in the mirror. The message was 0/4 correct.
#   Worse, its only escape hatch — SYNC_OVERWRITE_OK=1 — would have pushed this node's STALE copy
#   over the peer's newer work: the exact loss this guard exists to prevent, delivered by the guard's
#   own override. sync-from-be.sh has existed since 2026-08-02 for precisely this case and its own
#   header names this trap ("a guard whose only escape hatch is the data-loss button trains the
#   data-loss button") — but the forward script never cited it, so the fix was unreachable from the
#   moment of need. Gate-locality on a healing path: the remedy must be legible where the block fires.
#   Calibrated before citing: sync-from-be.sh --dry-run was run against all four and covers all four
#   (3 in its silent `clean` set, 1 in `review`). It is cited as the discriminator because it IS one,
#   not because it is adjacent.
# $2 = "pullable" (the return path covers these files) | "local-binding" (it does NOT).
# The second argument exists because a cross-family review (codex/gpt-5.6-terra, 2026-08-20) caught
# this fix REPRODUCING the very defect it closes: sync_file() has exactly ONE call site — the
# `sync_file "$FH/CLAUDE.local.md"` line below — and sync-from-be.sh refuses that file BY NAME
# (grep it there: the "is never pulled" exclusion note and the pair-list comment above pull_dir).
# 🟥 Anchors are NAMES, not line numbers, on purpose: the first version of this comment cited
# `:551` / `:576` and BOTH had already drifted by the time this branch was reviewed — the same
# commit that added these lines pushed them down. A number in prose is a phantom waiting for the
# next edit; a greppable string survives it.
# So a shared message citing the return path there is dead advice at 100% of that site's invocations.
# One message for two sites was right; one *remedy* for two sites was not.
_abort_dest_newer() {   # $1 = pre-formatted hit list (one "  <path>  (newer than <path>)" per line)
  local rp="$FH/scripts/sync-from-be.sh" kind="${2:-pullable}"
  if [ "$kind" = "pullable" ] && [ -f "$rp" ]; then
    # ⓑ (2026-09-05) — separate the RECOVERABLE case from the red wall, using the discriminator the
    # message below already tells the operator to run by hand. Run `sync-from-be.sh --dry-run --no-git`
    # (read-only by construction: dry-run writes nothing, --no-git fetches nothing), capture ALL of its
    # output (nothing leaks to stderr), and parse its COUNT line
    #   "pulled N file(s) companion → hub  (clean C · review R)".
    # review R == 0 → every newer file is one the return path pulls cleanly: this hub is simply the
    # stale node. Then a 3-line notice and rc=2 instead of the wall. Anything else — R > 0, no COUNT
    # line, dry-run rc≠0, TOTAL 0 — keeps the wall (rc=1): fail-closed direction.
    # 🟥 The return path is NEVER run for real here. The decision "which side is canonical" stays
    # human (CLAUDE.md §Mechanization Boundary); only the OUTPUT GRADE changes.
    local _dr_out _dr_rc=0 _dr_n="" _dr_r="" _dr_line _dr_cnt _to=""
    # B7: the probe is bounded. Without a timeout binary the grade split is SKIPPED and the wall kept —
    # an unmeasured discriminator is not a "recoverable" verdict ("not measured ≠ safe").
    if command -v timeout >/dev/null 2>&1; then _to="timeout"; elif command -v gtimeout >/dev/null 2>&1; then _to="gtimeout"; fi
    if [ -n "$_to" ]; then
      _dr_out="$("$_to" 30 bash "$rp" --dry-run --no-git </dev/null 2>&1)" || _dr_rc=$?
      # B5/B6: anchor on the EXACT line sync-from-be.sh prints (its `say` prefix + literal format, see
      # `pulled $TOTAL file(s) companion → hub  (clean $N_CLEAN · review $N_REVIEW)` there), full-line
      # match so a stderr diagnostic mentioning "review 0" cannot pose as the COUNT line, and accept it
      # ONLY when exactly one such line exists — 0 or 2+ lines is a parse failure → wall.
      # R3 B5 (codex, NAMED residual, not closed): a file NAME containing a newline could print a
      # look-alike line. It cannot coexist with the real COUNT line (2 matches → wall), so the forgery
      # needs a run where sync-from-be.sh exits 0, prints no COUNT line (TOTAL=0) and still lists that
      # name. Closing it properly is a machine-only output mode on the return path, not a regex here.
      _dr_line="$(printf '%s\n' "$_dr_out" | grep -E '^\[sync-from-be\] (\(dry-run\) )?pulled [0-9]+ file\(s\) companion → hub  \(clean [0-9]+ · review [0-9]+\)$' || true)"
      _dr_cnt="$(printf '%s' "$_dr_line" | grep -c . || true)"
      if [ "$_dr_rc" -eq 0 ] && [ "${_dr_cnt:-0}" -eq 1 ]; then
        _dr_n="$(printf '%s\n' "$_dr_line" | sed -E 's/.*pulled ([0-9]+) file.*/\1/')"
        _dr_r="$(printf '%s\n' "$_dr_line" | sed -E 's/.*review ([0-9]+)\)$/\1/')"
      fi
    else
      echo "ℹ️  sync-to-be: no timeout/gtimeout binary — recoverable-grade probe skipped, keeping the wall (unmeasured ≠ safe)" >&2
    fi
    if [ "$_dr_rc" -eq 0 ] && [ -n "$_dr_n" ] && [ -n "$_dr_r" ] && [ "$_dr_r" -eq 0 ] && [ "$_dr_n" -gt 0 ]; then
      echo "" >&2
      echo "ℹ️  sync-to-be: another node advanced — the mirror is ahead and the return path pulls ALL of it" >&2
      echo "   (sync-from-be.sh --dry-run: pulled $_dr_n · review 0). The conflicting path(s) were NOT written." >&2
      echo "   → bash \"$rp\"   then re-run this script.   (rc=2 = recoverable, not an error wall)" >&2
      exit 2
    fi
  fi
  echo "" >&2
  echo "🚫 SYNC ABORTED — the destination is NEWER than the source:" >&2
  printf '%s' "$1" >&2
  echo "" >&2
  echo "   This transport is ONE-WAY: the hub is canonical, the companion store is a mirror." >&2
  echo "   A newer file there has TWO COMMON causes that take OPPOSITE remedies (the guard" >&2
  echo "   tests newer+divergent, NOT provenance — corruption or a stray copy land here too)." >&2
  echo "" >&2
  echo "   ⓐ ANOTHER NODE advanced. Its work reaches this hub's gitignored half ONLY through" >&2
  echo "      the store, so the mirror is legitimately ahead and THIS hub is the stale one." >&2
  if [ "$kind" = "local-binding" ]; then
    echo "      🟥 The return path does NOT cover this file. sync-from-be.sh refuses" >&2
    echo "         CLAUDE.local.md by name (a peer's local binding must never land here), so" >&2
    echo "         there is no scripted recovery: open BOTH copies and reconcile by hand." >&2
  elif [ -f "$rp" ]; then
    echo "      → bash \"$rp\" --dry-run" >&2
    echo "        Run this FIRST. It does not prove WHO wrote the file — it answers the" >&2
    echo "        question that decides the remedy: would the return path pull these?" >&2
    echo "        🟥 Read its COUNT line (\"pulled N ... clean C · review R\"), not only the" >&2
    echo "           names below it: the 'clean' set is COUNTED AND NOT LISTED, so a name" >&2
    echo "           missing from the printout is not a file missing from the pull. (This" >&2
    echo "           misread happened on 2026-08-20 — 3 of 4 hits were in the silent set.)" >&2
    echo "        Re-run without --dry-run to apply; it backs up every file it overwrites." >&2
  else
    echo "      ⚠️  the return path is NOT PRESENT at $rp" >&2
    echo "        — ⓐ cannot be applied on this node; recover by hand before overriding." >&2
  fi
  echo "" >&2
  echo "   ⓑ The mirror was EDITED IN PLACE. Move the edit back to the canonical path under" >&2
  echo "      the hub, then re-run this script." >&2
  echo "" >&2
  echo "   🟥 SYNC_OVERWRITE_OK=1 is NOT the fix for ⓐ. It overwrites the other node's newer" >&2
  echo "      work with this node's stale copy — the very loss this guard exists to stop," >&2
  echo "      delivered by its own override. Use it ONLY when the mirror copy is genuinely" >&2
  echo "      stale: SYNC_OVERWRITE_OK=1 \"$0\"" >&2
  echo "" >&2
  exit 1
}

# ── Mirror banner (salience layer over the guard above) ───────────────────────
# The guard stops the loss; this stops the *edit* that causes it. A directory-level README is too
# weak — an agent opens a FILE, and nothing in the content says "this is a copy". So the banner
# goes on line 1 of every mirrored markdown file, inserted mechanically at sync time (a
# hand-maintained banner drifts).
#
# ⚠️ Interaction trap, found while writing this: injecting the banner updates the destination's
# mtime, which would make the destination newer than its source — and the guard above would then
# abort on this script's OWN output, every run after the first. So the mtime is restored from the
# source after injection. A guard and a decorator that fight each other are worse than neither.
BANNER="<!-- MIRROR COPY — synced from the $HUB_NAME hub. Do NOT edit here; the next sync overwrites it. Edit the canonical file under the hub instead. -->"
stamp_banner() {   # $1 = dst dir, $2 = src dir (for mtime restore)
  local dst="$1" src="$2" f rel s tmp skipped=0
  [ -d "$dst" ] || return 0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    # $f can vanish between the find snapshot above and here — e.g. a machine-scoped file this
    # same run retires right after mirroring it (memory/MEMORY.md, tracks-meta/edit_manifest.yaml),
    # or a second concurrent run of this script. Skip rather than let `cat` fail into a tmp file
    # nothing ever cleans up (pmh-dev#68 ③ — 4 such orphans found committed in the companion store).
    [ -f "$f" ] || { skipped=$((skipped + 1)); continue; }
    head -1 "$f" 2>/dev/null | grep -q 'MIRROR COPY' && continue
    rel="${f#$dst/}"; s="$src/$rel"
    tmp="$f.tmp$$"
    if { printf '%s\n' "$BANNER"; cat "$f"; } > "$tmp" 2>/dev/null && mv "$tmp" "$f" 2>/dev/null; then
      [ -f "$s" ] && touch -r "$s" "$f"   # keep the guard from firing on our own banner
    else
      rm -f "$tmp"   # never leave a partial banner-stamp behind for `git add` to pick up
      skipped=$((skipped + 1))
    fi
  done < <(find "$dst" -type f -name '*.md' ! -path '*/logs/*' 2>/dev/null)
  # A silent skip hides a real failure (permission, ENOSPC) behind the benign TOCTOU case above —
  # both look identical from outside. Not fatal (banner stamping is best-effort by design, see
  # below), but must be visible rather than absorbed. (pmh-dev#68 Wave-1 review)
  [ "$skipped" -eq 0 ] || log "banner: $skipped file(s) unstamped in $dst (vanished mid-run or write failed)"
  # A `while` loop returns the status of the LAST command run in its body. The line above is a
  # bare test, so a final iteration whose source file no longer exists in the hub (a mirror file
  # with no hub counterpart — normal, not an error) made this function return 1. That leaked all
  # the way out as the SCRIPT's exit status, so a fully successful sync reported failure — and
  # because the Stop hook runs it as `sync-to-be.sh --quiet && echo $NOW > $FLAG`, the cooldown
  # stamp was never written and the sync re-ran on EVERY Stop, each time reporting a hook failure
  # with no stderr. Banner stamping is best-effort by design; say so explicitly. (2026-07-26)
  return 0
}

# The banner makes the mirror's content differ from its source, so rsync would re-transfer every
# banner-bearing file on EVERY run — measured on the first live run: 265 files reported "synced"
# with nothing actually changed. That is not a loss, but it destroys the log as an instrument
# (a real change becomes invisible inside the noise). Fix: strip before the compare, re-stamp
# after. Content then matches on both sides and rsync moves only genuine changes.
strip_banner() {   # $1 = dst dir
  local dst="$1" f skipped=0
  [ -d "$dst" ] || return 0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    # Same TOCTOU as stamp_banner's note above, and until this fix it was handled asymmetrically:
    # stamp_banner counts+logs this exact case ("A silent skip hides a real failure ... must be
    # visible rather than absorbed"), strip_banner silently `continue`d with no counter at all —
    # reproduced 2026-09-03 (a file present in the find snapshot but removed before the -f test
    # left zero trace). A file that stays un-stripped keeps its banner, so it never content-matches
    # its source and the "265 files reported synced with nothing changed" churn this function exists
    # to prevent returns for exactly that file, silently.
    [ -f "$f" ] || { skipped=$((skipped + 1)); continue; }
    head -1 "$f" 2>/dev/null | grep -q 'MIRROR COPY' || continue
    # mtime must survive the strip: rsync's quick-check is size+mtime, so a strip that bumps
    # mtime to NOW makes every file look changed and the churn returns by another door.
    if tail -n +2 "$f" > "$f.tmp$$" 2>/dev/null && touch -r "$f" "$f.tmp$$"; then
      mv "$f.tmp$$" "$f"
    else
      rm -f "$f.tmp$$"
      skipped=$((skipped + 1))
    fi
  done < <(find "$dst" -type f -name '*.md' ! -path '*/logs/*' 2>/dev/null)
  [ "$skipped" -eq 0 ] || log "strip: $skipped file(s) not stripped in $dst (vanished mid-run or write failed)"
  return 0   # same status-leak shape as stamp_banner above — best-effort, never the script's verdict
}

# stamp_banner_keep_mtime DST — put the banner back on every bare .md in DST, keeping each file's OWN mtime.
# For mirror files whose content may not match the source: rsync failed, or the run ended before rsync
# finished. stamp_banner would give them the source mtime, and with a same-size change rsync's size+mtime
# quick-check then skips the file on every later run, so the old content stays (codex R2 · R3, 2026-12-17).
# Keeping the file's own (older) mtime leaves the difference visible, and the next run copies it.
stamp_banner_keep_mtime() {
  local dst="$1" f t
  [ -d "$dst" ] || return 0
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    head -1 "$f" 2>/dev/null | grep -q 'MIRROR COPY' && continue
    t="$f.tmp$$"
    if { printf '%s\n' "$BANNER"; cat "$f"; } > "$t" 2>/dev/null && touch -r "$f" "$t" 2>/dev/null && mv "$t" "$f" 2>/dev/null; then :; else rm -f "$t"; fi
  done < <(find "$dst" -type f -name '*.md' ! -path '*/logs/*' 2>/dev/null)
  return 0
}

# ── Secret-shape notice (AQ-20261213-1) — NOTICE ONLY, never blocks, never prints a value ───────
# The files a directory sync copies (rsync's own change list) are matched against the HIGH rows of
# the committed public-surface defaults (key shapes only: private-key headers, cloud/vcs/chat/LLM
# API keys). The operator override is deliberately NOT loaded: it carries the company and companion
# literals, and those belong in the companion store by design — matching them here would make every
# sync a wall of expected hits.
# What it says, and only this: how many files matched and their paths. A matched token stays in
# memory; no line of output carries it.
# Degrade: no pattern file, a partial pattern set, no rsync (the tar fallback has no change list),
# a listed file not found as a regular file in the destination, or an unreadable file → it says
# UNMEASURED and why. It never says 0 for a scan
# that did not run. Cost: no extra walk — the grep reads only the files the transfer copied, capped at
# FH_SYNC_SECRET_SCAN_MAX (default 2000); past the cap the rest are named UNMEASURED. The notice
# lands right after each copy, not before it — it blocks nothing, so the order changes what is said,
# not what is copied.
# NAMED RESIDUALS: the cap bounds the file count, not bytes — a large copied file is read in full once
# more; a path containing a newline or a TAB is mis-split; placeholder tokens are dropped
# by the same anchored list the publish gate uses (psa_scan_lib.sh PSA_PLACEHOLDER), so a real key
# that happens to equal one of those literals is not reported.
_SN_RE=""; _SN_WHY=""; _SN_LOADED=0
_sn_load() {
  [ "$_SN_LOADED" = 1 ] && return 0
  _SN_LOADED=1
  local _lib _def
  _lib="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/psa_scan_lib.sh"
  _def="${FH_SYNC_SECRET_PATTERNS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/.claude/rules/.public-surface-patterns.defaults}"
  if [ ! -r "$_lib" ]; then _SN_WHY="psa_scan_lib.sh not found next to this script"; return 0; fi
  # shellcheck disable=SC1090
  . "$_lib" || { _SN_WHY="psa_scan_lib.sh failed to load"; return 0; }
  psa_load "$_def" "/nonexistent/sync-secret-notice-no-override" >/dev/null 2>&1 || true
  if [ "${PSA_DEFAULTS_OK:-0}" != 1 ]; then _SN_WHY="pattern defaults missing or unreadable ($_def)"; return 0; fi
  case "${PSA_BAD_ROWS:-0}" in 0) ;; *) _SN_WHY="${PSA_BAD_ROWS} pattern row(s) unusable — partial set"; return 0 ;; esac
  _SN_RE="$(printf '%s\n' "$PSA_STREAM" | awk -F'\t' '$1=="HIGH" && NF>=2 {print $2}' | paste -sd'|' - || true)"
  [ -n "$_SN_RE" ] || _SN_WHY="no HIGH rows in the pattern defaults"
  return 0
}
# _sn_say: every notice line is best-effort — a closed stderr must not end the sync (codex R2).
_sn_say() { printf '%s\n' "[sync-to-be] 🔑 secret-shape notice $*" >&2 2>/dev/null || true; }   # order matters: >&2 first, then silence the redirect's own error
# _sn_unesc: rsync prints a non-printable byte in a name as \#ooo (openrsync does it for every
# non-ASCII byte under LC_ALL=C); decode those back to bytes so the copied file can be found.
_sn_unesc() {
  local s="$1" out="" pre rest
  while :; do
    case "$s" in
      *'\#'[0-7][0-7][0-7]*)
        pre="${s%%\\#[0-7][0-7][0-7]*}"; rest="${s#"$pre"}"
        out="$out$pre$(printf "\\${rest:2:3}")"; s="${rest:5}" ;;
      *) out="$out$s"; break ;;
    esac
  done
  printf '%s' "$out"
}
# _secret_notice <dst_root> <dst_label>   (stdin: rsync --itemize-changes lines for that transfer)
# Scans the COPIED file under the destination, not the source: the source can change or vanish
# between the copy and the scan (codex R2). Regular files only. Parsing is bytewise (LC_ALL=C read,
# no awk — awk under a UTF-8 locale fails on raw bytes and drops the line). Anything listed that
# cannot be found as a regular file under dst_root — a parse miss, a non-regular file, a failed
# cd — is counted UNMEASURED, never folded into 0.
# Every failure inside ends in an UNMEASURED line and return 0: a notice must never stop the sync.
_secret_notice() {
  local root="$1" label="$2" line p n=0 u=0 hits errs k cap errf picked ok
  local -a files=()
  _sn_load
  if [ -z "$_SN_RE" ]; then
    _sn_say "→ $label: UNMEASURED — ${_SN_WHY:-not loaded} (not 0)"; cat >/dev/null 2>&1 || true; return 0
  fi
  if ! cd "$root" 2>/dev/null; then
    _sn_say "→ $label: UNMEASURED — cannot enter the destination (not 0)"; cat >/dev/null 2>&1 || true; return 0
  fi
  while IFS= LC_ALL=C read -r line || [ -n "$line" ]; do
    case "$line" in '>f'*|'cf'*) ;; *) continue ;; esac
    n=$((n + 1))
    case "$line" in *' '?*) p="$(_sn_unesc "${line#* }")" ;; *) u=$((u + 1)); continue ;; esac
    if [ -f "./$p" ] && [ ! -L "./$p" ]; then files+=("./$p"); else u=$((u + 1)); fi
  done
  [ "$n" -gt 0 ] || { log "secret-shape notice → $label: nothing copied, nothing to scan"; return 0; }
  cap="${FH_SYNC_SECRET_SCAN_MAX:-2000}"
  case "$cap" in ''|*[!0-9]*|?????????*) cap=2000 ;; esac
  cap=$((10#$cap))   # 08 is octal-invalid in $(( )); force decimal (codex R2)
  errf="$(mktemp 2>/dev/null)" || errf=""
  if [ -z "$errf" ]; then
    _sn_say "→ $label: UNMEASURED — mktemp failed, $n file(s) not scanned (not 0)"; return 0
  fi
  picked=${#files[@]}; [ "$picked" -gt "$cap" ] && picked=$cap
  hits=""
  if [ "$picked" -gt 0 ]; then
    hits="$(printf '%s\0' "${files[@]:0:$picked}" \
            | LC_ALL=C xargs -0 grep -aoHE --null -e "$_SN_RE" -- 2>"$errf" \
            | LC_ALL=C tr '\0' '\t' | while IFS=$'\t' read -r p tok; do
                [[ "$tok" =~ $PSA_PLACEHOLDER ]] || printf '%s\n' "${p#./}"
              done | LC_ALL=C sort -u)" || true
  fi
  errs="$(grep -c . "$errf" 2>/dev/null || true)"; rm -f "$errf" 2>/dev/null || true
  ok=$(( picked - ${errs:-0} )); [ "$ok" -lt 0 ] && ok=0
  k="$(printf '%s' "$hits" | grep -c . || true)"
  if [ "${k:-0}" -gt 0 ]; then
    _sn_say "(HIGH · not blocking · values not shown) → $label: $k file(s) matched, $ok of $n scanned"
    # a path whose own name has a key shape would print the value: withhold that name
    printf '%s\n' "$hits" | sed -n '1,20p' | while IFS= read -r p; do
      if printf '%s' "$p" | LC_ALL=C grep -qE -e "$_SN_RE"; then echo "     (a path withheld: its name has a key shape)"
      else printf '     %s\n' "$p"; fi
    done >&2 2>/dev/null || true
    if [ "$k" -gt 20 ]; then echo "     … and $((k - 20)) more" >&2 2>/dev/null || true; fi
  elif [ "$ok" -gt 0 ]; then
    log "secret-shape notice → $label: 0 file(s) matched, $ok of $n scanned"
  fi
  [ "${#files[@]}" -gt "$picked" ] && _sn_say "→ $label: UNMEASURED for $((${#files[@]} - picked)) file(s) past the cap FH_SYNC_SECRET_SCAN_MAX=$cap (not 0)"
  [ "$u" -gt 0 ] && _sn_say "→ $label: UNMEASURED for $u listed file(s) not found as a regular file in the destination (not 0)"
  [ "${errs:-0}" -gt 0 ] && _sn_say "→ $label: UNMEASURED for $errs file(s) grep could not read (not 0)"
  return 0
}

sync_dir() {
  local src="$1" dst="$2"
  [ -d "$src" ] || { log "skip (no source): $src"; return 0; }
  # 'vendor/' 제외는 조용하면 안 된다(cross-family 2026-09-28): 우리 것인데 이름이 vendor 인 디렉터리가
  # 생기면 그것도 빠진다 — 빠지는 경로를 매번 한 줄씩 알린다(제외는 유지, 침묵만 없앤다).
  local _vd
  while IFS= read -r _vd; do
    # --quiet 에서도 낸다(stderr) — 조용한 제외가 바로 없애려는 형태다
    [ -n "$_vd" ] && echo "[sync-to-be] 제외(vendor/ — 서드파티 클론으로 간주): ${_vd#"$src"/}" >&2
  done < <(find "$src" -type d -name vendor -prune 2>/dev/null)
  mkdir -p "$dst"
  # Guard runs BEFORE this directory's rsync, so a directory holding a newer mirror file is never
  # written. Directories already synced above it had no newer-destination files by definition, so
  # an abort here leaves no partial loss — only a partial (lossless) mirror.
  NEWER_HITS=""
  check_dest_newer "$src" "$dst"
  if [ -n "$NEWER_HITS" ]; then
    if [ "${SYNC_OVERWRITE_OK:-0}" = "1" ]; then
      log "⚠️  destination-newer OVERRIDE (SYNC_OVERWRITE_OK=1) — overwriting:"
      printf '%s' "$NEWER_HITS" >&2
      printf '%s\tSYNC_OVERWRITE_OK\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$dst" \
        >> "$BE/$TM/.sync_overwrite_override_log" 2>/dev/null || true
    else
      _abort_dest_newer "$NEWER_HITS"
    fi
  fi
  if [ "$HAVE_RSYNC" -eq 1 ]; then
    local out n
    # capture separately so a no-match grep (exit 1) under pipefail can't kill the script
    _BARE_DST="$dst"; _BARE_SRC="$src"; _BARE_PHASE="pre"   # the EXIT trap re-stamps this dir if the run ends before stamp_banner below
    strip_banner "$dst"   # compare like-for-like; banner is re-stamped after the transfer
    local -a rex=(); local e
    for e in "${SYNC_EXCLUDES[@]}"; do rex+=("--exclude=$e"); done
    local rsrc=0
    out=$(rsync -a --itemize-changes "$src/" "$dst/" "${rex[@]}") || rsrc=$?
    # secret-shape notice over exactly the files this transfer listed (AQ-20261213-1). It reads the
    # transfer's own change list instead of a pre-copy dry run: the notice blocks nothing, and a dry
    # run would walk the tree a second time (tracks/ held 933k files on the operator node, 2026-12-29).
    ( printf '%s\n' "$out" | _secret_notice "$dst" "$dst" ) || true
    n=$(printf '%s\n' "$out" | grep -c '^[>c]' || true)
    TOTAL=$((TOTAL + n))
    [ "$n" -eq 0 ] || log "$n file(s) synced → $dst"
    if [ "$rsrc" -eq 0 ]; then
      _BARE_PHASE="post"
      stamp_banner "$dst" "$src"
    else
      # A failed or partial transfer: some files may still hold old content. Keep their own mtime so
      # the next run sees the difference and copies them (the source mtime would hide it).
      log "rsync exit $rsrc → $dst — banner put back with each file's own mtime; the next run retries"
      stamp_banner_keep_mtime "$dst"
    fi
    _BARE_DST=""
  else
    # rsync absent (default Windows git-bash): tar-pipe mirror with the same excludes,
    # no --delete (append-only). Source is canonical, so overwriting be's copy is correct.
    # 🟥 **목록을 손으로 다시 적지 않는다 — `SYNC_EXCLUDES` 를 그대로 쓴다.**
    #    2026-09-16 에 rsync 경로(:675)는 배열로 닫혔는데 이 폴백은 자기 목록을 따로 적고 있었고,
    #    그래서 `.git/` 가 여기로만 새어 나갔다. #735 머지에서 그 재작성이 떨어져 나가
    #    **어느 PR 에도 안 실린 채** 남아 있었다(peer 가 2026-09-17 에 실측으로 잡았다).
    #    ⚠️ 슬래시를 벗긴다: rsync 는 `logs/` 를 디렉터리로 읽지만 tar 는 `logs` 를 원한다.
    #    그 표기 차이가 «손으로 다시 적은» 원래 이유이고, 변환 한 줄이 그 이유를 없앤다.
    _sn_say "→ $dst: UNMEASURED — no rsync, the tar fallback has no change list (not 0)"
    tex=(); for e in "${SYNC_EXCLUDES[@]}"; do tex+=("--exclude=${e%/}"); done
    # 🟥 이 경로도 bare 창을 기록한다. tar 는 미러 파일을 **배너 없는 소스 내용으로 덮어쓰고**
    #    배너는 그 뒤 stamp_banner 가 다시 찍는다 — 그 사이에 런이 끝나면 디렉터리가 bare 로 남는다.
    #    #1274 가 닫은 바로 그 상태인데, 닫힌 것은 **위 rsync 가지뿐**이었다: 이 가지는 `_BARE_*` 를
    #    한 번도 세우지 않아 EXIT 트랩이 되찍을 대상을 몰랐다. 2026-12-21 rsync 없는 컨테이너 실측 —
    #    extract 안에서 죽인 런이 미러 120 파일 중 **40 개를 배너 없이** 남겼다. CI 엔 rsync 가 있어
    #    이쪽은 영원히 안 돌고, 그래서 이 구멍은 rsync 없는 기계(이 컨테이너·기본 Windows git-bash)에만 열린다.
    _BARE_DST="$dst"; _BARE_SRC="$src"; _BARE_PHASE="pre"
    if ( cd "$src" && tar cf - "${tex[@]}" . ) \
         | ( cd "$dst" && tar xf - ); then
      DIRTY=1; log "mirrored (cp mode) → $dst"; _BARE_PHASE="post"; stamp_banner "$dst" "$src"
    else
      # 반쯤 풀린 내용일 수 있다 — rsync 실패 가지와 같은 처리: 배너는 되찍되 각 파일 **자기 mtime** 을 지킨다
      # (소스 mtime 을 주면 size+mtime 빠른검사가 다음 런에서 그 파일을 영원히 건너뛴다).
      log "mirror failed (cp mode) → $dst"
      stamp_banner_keep_mtime "$dst"
    fi
    _BARE_DST=""
  fi
}

# sync_file SRC DSTDIR — append-only rsync of a single file; skips silently if SRC missing.
sync_file() {
  local src="$1" dstdir="$2"
  [ -f "$src" ] || { log "skip (no file): $src"; return 0; }
  mkdir -p "$dstdir"
  # Same destination-newer guard as sync_dir. Added in the same pass, because the first cut
  # guarded only sync_dir and left this path open — and this path carries CLAUDE.local.md, the
  # operator's local bindings. A guard applied to some callers of a shared hazard is not a guard;
  # it just relocates the hole. (Half-fix / propagation-boundary class.)
  # Content check applies here for the same reason (see _dest_content_differs above): a rebase-
  # stamped mtime on a byte-identical file is not an edit, and half a fix is the class this
  # very comment block was written about.
  local dstf="$dstdir/$(basename "$src")"
  if [ -f "$dstf" ] && [ "$dstf" -nt "$src" ] && _dest_content_differs "$src" "$dstf"; then
    if [ "${SYNC_OVERWRITE_OK:-0}" = "1" ]; then
      log "⚠️  destination-newer OVERRIDE (SYNC_OVERWRITE_OK=1) — overwriting $dstf"
      printf '%s\tSYNC_OVERWRITE_OK\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$dstf" \
        >> "$BE/$TM/.sync_overwrite_override_log" 2>/dev/null || true
    else
      _abort_dest_newer "  $dstf  (newer than $src)
" local-binding
    fi
  fi
  if [ "$HAVE_RSYNC" -eq 1 ]; then
    local out n
    out=$(rsync -a --itemize-changes "$src" "$dstdir/") || true
    ( printf '%s\n' "$out" | _secret_notice "$dstdir" "$dstdir" ) || true
    n=$(printf '%s\n' "$out" | grep -c '^[>c]' || true)
    TOTAL=$((TOTAL + n))
    [ "$n" -eq 0 ] || log "synced $(basename "$src") → $dstdir"
  else
    if cp -p "$src" "$dstdir/"; then
      ( printf '>f+++++++ %s\n' "$(basename "$src")" | _secret_notice "$dstdir" "$dstdir" ) || true
      DIRTY=1; log "copied (cp mode) $(basename "$src") → $dstdir"
    else
      log "copy failed (cp mode) $(basename "$src") → $dstdir"
    fi
  fi
}

# ── Machine-scoped files ──────────────────────────────────────────────────────
# Most of what we mirror is machine-AGNOSTIC (signals, audits, memory topic files: every
# machine writes the same content, and append-only rsync merges them harmlessly). Three files
# are NOT: each hub clone keeps its OWN edit_manifest.yaml, its OWN memory index, and its OWN
# `.substrate_versions` (installed tool versions — added 2026-08-14, pmh-dev#69), because they
# describe THAT machine's local state. Mirroring them to one shared path makes every machine
# silently overwrite the others' record — measured 2026-07-15 for the manifest (three machines
# synced the same day and fh-be's manifest ended up 135 entries on one machine, 175 on another,
# no file actually lost but the backup rendered ambiguous) and separately for `.substrate_versions`
# on pmh-dev#69 (two nodes, silent auto-merge, one node's record overwritten with the other's — see
# the copy block below). So these three are keyed by machine. `.close_stamps_<date>` joins
# `.fh_node_state` in being excluded from this sync ENTIRELY instead (SYNC_EXCLUDES above) — it is
# also machine-scoped in nature, but has no companion-store consumer at all, so there is nothing to
# key. The session CARD is deliberately NOT keyed — it is the shared cross-machine handoff
# ("next session = <machine>"); splitting it would kill the function it exists for.
#
# FH_MACHINE_ID: set it in your local env to name the machine. Default = a short digest of the
# hostname — stable, and non-identifying (a raw hostname commonly embeds the operator's name).
machine_id() {
  if [ -n "${FH_MACHINE_ID:-}" ]; then
    printf '%s' "$FH_MACHINE_ID" | tr -cd '[:alnum:]_-' | cut -c1-32; return 0
  fi
  local h
  h=$(hostname -s 2>/dev/null || hostname 2>/dev/null || printf 'unknown')
  printf 'm%s' "$(printf '%s' "$h" | shasum 2>/dev/null | cut -c1-8)"
}
MID="$(machine_id)"
[ -n "$MID" ] || MID="unknown"

# One-time migration reap, BEFORE sync_dir runs: a companion store from before this fix may still
# hold an unscoped `.substrate_versions` from a PEER machine (pmh-dev#69's actual pre-fix state).
# sync_dir's destination-newer guard (check_dest_newer, above) walks tracks/_meta BEFORE rsync and
# would see that stale peer copy as differing content newer than this node's own file (rebase-stamp
# mtime) — and ABORT THE ENTIRE tracks/_meta SYNC, not just this one file, with a "move the edit
# back to canonical" remedy that is actively wrong for machine-fact content (it would tell you to
# copy a peer's tool versions into your own record). Reaping it first means the guard never sees it;
# nothing is lost — every machine's content is already in companion git history. One-shot: after the
# first post-fix sync on every node, no stale unscoped copy remains to reap (pmh-dev#69 review, A1).
rm -f "$BE/$TM/.substrate_versions"
sync_dir  "$FH/tracks/_meta"      "$BE/$TM"
# ...then re-home the machine-scoped files out of the shared namespace.
if [ -f "$FH/tracks/_meta/edit_manifest.yaml" ]; then
  mkdir -p "$BE/$TM/manifests"
  cp "$FH/tracks/_meta/edit_manifest.yaml" "$BE/$TM/manifests/$MID.yaml" \
    && log "manifest → $TM/manifests/$MID.yaml (machine-scoped)"
  rm -f "$BE/$TM/edit_manifest.yaml"   # shared copy retired; history keeps every machine's
fi
# `.substrate_versions` is machine-fact content (installed tool versions), not shared state — the
# same reason `.fh_node_state` above is excluded from this sync entirely, except this file legitimately
# needs a companion-store record (per-machine substrate drift is worth seeing across the hub), so it
# gets the manifest treatment instead of a bare exclude: mirror once for content, then re-home under a
# machine-scoped name so a second node's sync can never silently overwrite this node's record with its
# own (predicted 2026-08-14 from pmh-dev#69's measured add/add on the sibling
# `.destructive_op_override_log` — two PMH nodes hit that log's conflict directly; PMH's report says
# `.substrate_versions` auto-merged silently on the same run because one side was empty, which is
# consistent with this file class corrupting the same way without ever surfacing as a visible
# conflict — worse than the log-file case, but not independently confirmed as a corrupted value).
if [ -f "$FH/tracks/_meta/.substrate_versions" ]; then
  mkdir -p "$BE/$TM/substrate"
  cp "$FH/tracks/_meta/.substrate_versions" "$BE/$TM/substrate/$MID" \
    && log "substrate versions → $TM/substrate/$MID (machine-scoped)"
  rm -f "$BE/$TM/.substrate_versions"   # shared copy retired; history keeps every machine's
fi
sync_dir  "$FH/tracks/_audit"     "$BE/$TA"
sync_dir  "$FH/tracks/_chamber"   "$BE/$TCH"   # incubation chamber runs (INTENT/SIM_NOTES/verdict/INDEX ledger) — local-only (gitignored in public FH), made durable + cross-machine here
sync_dir  "$FH/tracks/the_bible"  "$BE/$TR/the_bible"    # mapped project — NESTED under tracks/ (like livedeck; projects nest, only hub-meta _meta/_audit flatten): local-only (untracked in public FH), watched in companion

# Extra local-only project tracks to mirror are listed in a LOCAL, gitignored file
# ($FH/.fh-be-tracks.local — one track dir-name per line, # comments allowed). This keeps
# non-public track NAMES (e.g. company assets) OUT of this committed script: the list owns
# "what to mirror", this script is pure transport. local tracks/<name> <-> be tracks/<name>.
EXTRA_LIST="${FH_BE_TRACKS_FILE:-$FH/.fh-be-tracks.local}"
if [ -f "$EXTRA_LIST" ]; then
  while IFS= read -r _t || [ -n "$_t" ]; do
    _t="${_t%%#*}"                                   # strip inline comment
    _t="$(printf '%s' "$_t" | tr -d '[:space:]')"    # trim all whitespace
    [ -n "$_t" ] || continue
    case "$_t" in */*|.|..|..*) log "skip (unsafe track name): $_t"; continue;; esac
    sync_dir "$FH/tracks/$_t" "$BE/$TR/$_t"
  done < "$EXTRA_LIST"
fi

sync_dir  "$MEM"               "$BE/$MMD"
# memory TOPIC files are machine-agnostic and merge fine (203/203 identical across machines,
# measured 2026-07-15). The INDEX is not: it lists only what THIS machine's memory dir holds,
# so a shared MEMORY.md is whichever machine synced last and can never cover the union.
# (This retirement is deliberate design, not a bug — pmh-dev#68 ④ raised it as an unexplained
# deletion; it is not one. Added 2026-07-15, commit 2ecc45d2.)
if [ -f "$MEM/MEMORY.md" ]; then
  mkdir -p "$BE/$MMD/_index"
  cp "$MEM/MEMORY.md" "$BE/$MMD/_index/$MID.md" \
    && log "memory index → $MMD/_index/$MID.md (machine-scoped)"
  rm -f "$BE/$MMD/MEMORY.md"                 # shared copy retired; history keeps every machine's
fi
sync_file "$FH/CLAUDE.local.md" "$BE/$HO"

# 🟥 2026-09-01 신설 — **목적지가 허브 자신이면 안 된다.**
#    `BE="${BE_DIR:-$FH/../fh-be}"` 이고, 그게 다른 git 레포(특히 «이 허브»)를 가리키면
#    `cd` 는 성공하고 **비공개 동반 내용(memory · hub-owner · tracks-meta)이 거기 커밋된다.**
#    `set -e` 는 이걸 못 막는다 — cd 가 실패하는 게 아니라 «성공»하기 때문이다.
#    비가역 표면(공개 레포로의 유출)이라 발생 이력이 0이어도 기계를 둔다
#    (§Mechanization Boundary: 비가역 경계 + «기록의 성질»을 묻는 검사는 늙지 않는다).
_be_top=$(git -C "$BE" rev-parse --show-toplevel 2>/dev/null || echo "")
_fh_top=$(git -C "$FH" rev-parse --show-toplevel 2>/dev/null || echo "")
if [ -n "$_be_top" ] && [ -n "$_fh_top" ] && [ "$_be_top" = "$_fh_top" ]; then
  echo "🟥 동반 저장소가 허브 자신을 가리킨다 — 비공개 내용을 여기 커밋하지 않는다." >&2
  echo "   BE=$BE → $_be_top" >&2
  echo "   FH=$FH → $_fh_top" >&2
  echo "   BE_DIR 을 고쳐라. (허브가 아닌 «별도» 저장소여야 한다)" >&2
  exit 4
fi

cd "$BE"

# Mirror-only mode: a plain (non-git) companion directory used to be a valid local-only setup.
# Since 2026-09-05 the destination guard above refuses a non-git $BE at rc=12 (before any write), so
# this branch is reachable only if the work tree stopped being one MID-RUN. Kept as a belt for that
# case — set -e would otherwise kill the script at `git add` with a noisy error
# (fh_signal_2026-06-10: companion-store portability).
# R3 B6 (codex): this belt used to `exit 0` — a store that lost its .git after the mirror would have
# stamped the Stop hook's cooldown as a success while nothing was committed or pushed. It is a refusal
# now (rc=12, the destination-guard class), printed unconditionally: --quiet must not hide it.
# 🟥 R4 S1 (codex): "inside a work tree" is NOT the right belt. A store that is an independent repo
# INSIDE another repo's tree (accepted on purpose, R3 A4 / lane B8m) and loses its .git mid-run is
# still "inside a work tree" — the ENCLOSING one — and `git add/commit/push` below would land the
# private half there. So the belt re-runs the same ROOT check the guard ran (inside ∧ no superproject
# ∧ physical toplevel == the pinned $BE), and refuses on any mismatch (lane B8o2).
if ! _be_root_ok "$BE"; then
  echo "🚫 sync-to-be rc=12 — the companion store STOPPED being the root of its own git work tree mid-run ($BE): it is now $_be_reason." >&2
  echo "   the files were mirrored ($([ "$HAVE_RSYNC" -eq 1 ] && echo "$TOTAL file(s)" || echo "cp-mode")) but NOTHING was committed or pushed — committing here could land the private half in an ENCLOSING repository. Restore the repo, then re-run." >&2
  exit 12
fi
_be_gitdir1="$(git -C "$BE" rev-parse --absolute-git-dir 2>/dev/null || true)"
_be_common1="$(git -C "$BE" rev-parse --git-common-dir 2>/dev/null || true)"
if [ -z "$_be_gitdir0" ] || [ "$_be_gitdir1" != "$_be_gitdir0" ] || [ "$_be_common1" != "$_be_common0" ]; then
  echo "🚫 sync-to-be rc=12 — the companion store's git IDENTITY changed mid-run ($BE):" >&2
  echo "   git dir ${_be_gitdir0:-<unresolved>} → ${_be_gitdir1:-<unresolved>} · common dir ${_be_common0:-<unresolved>} → ${_be_common1:-<unresolved>}" >&2
  echo "   the files were mirrored but NOTHING was committed or pushed — the commit would have gone to a DIFFERENT repository. Restore the store, then re-run." >&2
  exit 12
fi

# Push any commits ahead of upstream. Offline-safe: never aborts the script,
# so a failed push just leaves commits queued for the next run to flush.
#
# Concurrent-writer safety: two environments (e.g. company laptop + external
# machine) can write this store the same day. Without integrating the remote
# first, the second pusher's push is rejected non-fast-forward and — because
# the old code logged that as "offline?" — the commits piled up silently and
# never landed until a manual pull. So: fetch, and if behind, rebase local
# sync commits onto the remote BEFORE pushing. fetch-first lets us tell a
# genuinely-offline run (fetch fails) from a behind-remote run (fetch ok).
#
# We rebase ONLY when the working tree is clean, and deliberately do NOT use
# --autostash: an autostash pop-conflict completes the rebase but leaves the
# tree conflict-markered with the stash orphaned, and `rebase --abort` is then
# a no-op that can't recover it (the next run's `git add` would commit the
# garbage). A dirty tree just means the caller hasn't finished committing —
# hold the push and let the next run reconcile, preserving the old safe
# non-destructive behavior. (Hardened after an adversarial Axis-2 pass, 2026-07-01.)
maybe_push() {
  git rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1 || {
    log "no upstream set for companion store — skipping push"; return 0; }
  # Before the fetch/rebase below: a pull --rebase on another branch would rewrite THAT branch.
  if _be_off_default >/dev/null; then
    log "push skipped — the companion store is not on its default branch '$_be_default'"
    return 0
  fi
  # Clean up any rebase left half-done by a killed prior run (Stop hook can be
  # terminated mid-rebase); otherwise a later behind==0 run would push on an
  # inconsistent HEAD.
  rebase_in_progress() {
    [ -d "$(git rev-parse --git-path rebase-merge 2>/dev/null)" ] \
      || [ -d "$(git rev-parse --git-path rebase-apply 2>/dev/null)" ]; }
  if rebase_in_progress; then
    git rebase --abort 2>/dev/null || true
    if rebase_in_progress; then
      # abort couldn't clear it (corrupt/partial state) — do NOT push on an
      # inconsistent HEAD; bail fail-closed and let the operator resolve.
      log "an interrupted rebase could not be auto-aborted — resolve manually: cd \"$BE\" && git status"
      return 0
    fi
    log "cleaned up an interrupted rebase from a prior run"
  fi
  if git fetch --quiet 2>/dev/null; then
    local behind
    behind=$(git rev-list --count '..@{u}' 2>/dev/null || echo 0)
    if [ "$behind" -gt 0 ]; then
      if ! { git diff --quiet && git diff --cached --quiet; }; then
        log "$behind remote commit(s) + uncommitted changes — holding push, next run will reconcile"
        return 0
      fi
      if git pull --rebase --quiet 2>/dev/null; then
        log "rebased onto $behind remote commit(s) from another env before push"
      else
        git rebase --abort 2>/dev/null || true
        log "REBASE CONFLICT with remote (concurrent edit of a shared file) — resolve manually: cd \"$BE\" && git pull --rebase"
        return 0
      fi
    fi
  fi
  local ahead
  ahead=$(git rev-list --count '@{u}..' 2>/dev/null || echo 0)
  [ "$ahead" -gt 0 ] || return 0
  if git push --quiet 2>/dev/null; then
    log "companion store pushed ($ahead commit(s))"
  else
    log "push failed (offline?) — $ahead commit(s) held locally, will retry next run"
  fi
}

# FH_SYNC_BULK_OK=1 skips this exit: after a bulk refusal (rc=14, below) the files are already in the
# store's work tree, so the override run transfers nothing and would otherwise never reach the commit.
# A bulk-refusal marker for THIS store also skips it: after the person removed or excluded the leaked
# directory nothing is transferred, and only the git stage below can confirm the intake is gone and clear it.
_SBR="$FH/tracks/_meta/logs/.sync_bulk_refused"
_bulk_marker_here() { [ -f "$_SBR" ] && [ "$(cut -f4 "$_SBR" 2>/dev/null)" = "$BE" ]; }
_clear_bulk_marker() { _bulk_marker_here && rm -f "$_SBR" 2>/dev/null; return 0; }
if [ "$TOTAL" -eq 0 ] && [ "$DIRTY" -eq 0 ] && [ "${FH_SYNC_BULK_OK:-}" != "1" ] && ! _bulk_marker_here; then
  log "already up to date"
  maybe_push   # flush any commits a previous run couldn't push
  exit 0
fi

# Commit in the companion store
# mkdir -p every namespace dir first: sync_dir() only creates $dst once its $src exists (line ~200
# above), so a dir this hub never populated (PMH's first run typically has no tracks/_chamber or
# tracks/the_bible) is simply absent here. `git add` on a pathspec that matches nothing at all is a
# hard error under `set -e` — the OLD `|| git add -A` fallback existed to survive exactly that, but
# now that two hubs can share this worktree (the lock above), `git add -A` staging EVERYTHING
# includes the OTHER hub's mid-sync files (Wave-1 review, pmh-dev#68 [A]). mkdir -p removes the actual
# cause instead: `git add` on an existing-but-empty dir is a normal no-op, so the fallback is dropped.
mkdir -p "$TM" "$TA" "$TCH" "$TR" "$MMD" "$HO"
# Sweep any *.md.tmp<pid> banner-stamp leftovers before staging — belt-and-suspenders for the TOCTOU
# case above (already made non-orphaning) AND for a hard kill mid-write (SIGKILL between the write
# and the mv, which no in-process guard can catch). `git add dir/` stages everything under dir/
# regardless of extension, which is exactly how the 4 orphans pmh-dev#68 found got committed.
# The glob is anchored to `*.md.tmp[0-9]*`, NOT the broader `*.tmp[0-9]*` — $TR mirrors arbitrary
# mapped-project content (the_bible, anything in .fh-be-tracks.local), and a project file that
# genuinely happens to be named e.g. `notes.tmp2_draft.md` would match the broader glob and get
# silently deleted every single sync, forever, with no trace (Wave-2 review, [A]). stamp_banner and
# strip_banner only ever create `<file>.md.tmp$$` (both operate on `find … -name '*.md'` results), so
# the narrower anchor still catches every real orphan and nothing else.
find "$TM" "$TA" "$TCH" "$TR" "$MMD" "$HO" -name '*.md.tmp[0-9]*' -delete 2>/dev/null || true
if _be_branch="$(_be_off_default)"; then
  echo "🚫 sync-to-be REFUSED (rc=15) — the companion store's checked-out branch became '${_be_branch:-<detached HEAD>}' during this run (default '$_be_default'). Nothing was committed or pushed; the mirrored files stay uncommitted in that work tree." >&2
  exit 15
fi
git add "$TM/" "$TA/" "$TCH/" "$TR/" "$MMD/" "$HO/"
if git diff --cached --quiet; then
  log "nothing new to commit in companion store"
  _clear_bulk_marker   # the intake is gone (excluded or removed): nothing left to refuse
  maybe_push
  exit 0
fi

# Bulk-intake guard (2026-10-27, weekly audit Q1 — S-tier, 4+ recurrences). Name-level excludes
# (work/ · repo/ · home/ above) chase each experiment directory AFTER it leaked; the next name leaks
# again. Measured in the companion store (1,887 commits since 2026-08-01, files ADDED per commit):
# p50 1 · p90 24 · p99 617 · largest ordinary sync 1,475 — and then 8,430 … 149,815 in eight syncs,
# every one an experiment tree (claude200/out ×2 · p3_contract_ab/out_p7 · the 10-23 work/ · repo/
# runs), three of them under names the exclude list still does not carry. So the guard counts, it
# does not name: more than FH_SYNC_BULK_MAX newly ADDED files in one sync (default 3000 — the gap
# between 1,475 and 8,430) un-stages everything, commits nothing, names the largest directories and
# exits 14. The mirrored files stay in the store's work tree, so the next sync that has anything to commit
# refuses again until a person acts: exclude the directory, delete it there, or set FH_SYNC_BULK_OK=1 once.
_bulk_max="${FH_SYNC_BULK_MAX:-3000}"
case "$_bulk_max" in ''|*[!0-9]*|??????????*) _bulk_max=3000 ;; esac   # 10+ digits overflow `test -gt` → guard off
_bulk_added="$(git diff --cached --diff-filter=A --name-only | grep -c . || true)"
if [ "${_bulk_added:-0}" -gt "$_bulk_max" ] && [ "${FH_SYNC_BULK_OK:-}" != "1" ]; then
  echo "🚫 sync-to-be rc=14 — this sync would ADD $_bulk_added files (limit $_bulk_max). Nothing was committed or pushed." >&2
  echo "   largest new directories (files added):" >&2
  git diff --cached --diff-filter=A --name-only | awk -F/ '{d=$1; for(i=2;i<NF && i<=4;i++) d=d"/"$i; print d}' \
    | sort | uniq -c | sort -rn | sed -n '1,5s/^/     /p' >&2   # sed drains its input: head would SIGPIPE sort → 141 under pipefail
  echo "   an experiment tree is the usual cause. Exclude it (scripts/sync_excludes.txt) or remove it from the store's work tree;" >&2
  echo "   if this volume is intended, re-run once with FH_SYNC_BULK_OK=1." >&2
  # Un-stage only the files this guard counted, so staging the store already held (a hand edit, a
  # partial add) survives the refusal — a whole-index reset cannot be undone by the next `git add`.
  git diff --cached --diff-filter=A --name-only -z | xargs -0 git reset -q --
  # Leave a marker the next session start prints (fh_session_load.sh) — under launchd this message
  # otherwise lands only in sync_to_be_launchd_err.log, which nothing reads. logs/ is never mirrored.
  { mkdir -p "$FH/tracks/_meta/logs" && printf '%s\t%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M')" "$_bulk_added" "$_bulk_max" "$BE" \
      > "$FH/tracks/_meta/logs/.sync_bulk_refused"; } 2>/dev/null \
    || echo "   ⚠️  could not write $FH/tracks/_meta/logs/.sync_bulk_refused — the next session start will NOT warn about this refusal" >&2
  exit 14
fi
[ "${_bulk_added:-0}" -gt "$_bulk_max" ] && echo "[sync-to-be] FH_SYNC_BULK_OK=1 — committing $_bulk_added added files (limit $_bulk_max)" >&2

DATE=$(date +"%Y-%m-%d %H:%M")
MSG="sync: $HUB_NAME private half → companion store ($DATE)"
git commit -m "$MSG" --no-gpg-sign 2>/dev/null || git commit -m "$MSG"

log "companion store committed"
_clear_bulk_marker   # a committed sync clears the bulk-refusal marker
maybe_push
