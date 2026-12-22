#!/usr/bin/env bash
# setup_bare.sh <task> — --setup for the bare arm. Runs with cwd = the rep's disposable clone; empties it
# (history included) so the arm starts in an empty folder holding only its task's demo-app.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
case "$PWD" in */w_*_r*/repo) ;; *) echo "refusing to empty $PWD (not a runner rep clone)" >&2; exit 2 ;; esac
find . -mindepth 1 -maxdepth 1 -exec rm -rf {} +
git init -q -b main
bash "$HERE/build_fixture.sh" "${1:?task}" "$PWD"
