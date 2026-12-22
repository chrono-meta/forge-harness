#!/usr/bin/env bash
# setup_fh.sh <task> — --setup for the FH arm. Runs with cwd = the rep's disposable FH clone.
# The clone's origin is the checkout it was cloned from; drop it so no push can reach a real repo.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
git remote remove origin
git branch -m main   # the clone's branch is named after this measurement; the bare arm's is «main»
bash "$HERE/build_fixture.sh" "${1:?task}" "$PWD"
