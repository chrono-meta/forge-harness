#!/usr/bin/env bash
# --setup for the FH arm. Runs with cwd = the rep's disposable FH clone (sim_isolated_run.sh).
# The clone's origin is the checkout it was cloned from; drop it so no push can reach a real repo.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
git remote remove origin
git branch -m main   # the clone's branch is named after this measurement; the bare arm's is «main»
# truth goes nowhere the arm can read: the fixture is deterministic and score.py rebuilds it
bash "$HERE/build_fixture.sh" "$PWD" /dev/null
