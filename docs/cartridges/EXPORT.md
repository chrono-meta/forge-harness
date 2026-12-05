# The public cartridge repository is generated from forge-harness

The cartridges live in forge-harness under `plugins/cart-*`. The public repository
[chrono-meta/fh-cartridges](https://github.com/chrono-meta/fh-cartridges) is a generated copy of them, for people who
want a cartridge without the rest of forge-harness. Changes are made here, never there. This is the same arrangement as
ko-tech-writer and its published copy, fh-techwriter.

## What the copy holds, and where each file comes from

| file in the public repository | comes from, in forge-harness |
|---|---|
| `plugins/cart-*/…` | every committed file under `plugins/cart-*`, byte for byte, with the executable bit git records |
| `LICENSE` | `LICENSE` |
| `EVIDENCE.md`, `ACKNOWLEDGEMENTS.md` | `docs/cartridges/` |
| `README.md` | `docs/cartridges/export/README.md`, with its marker line replaced by the cartridge table of `docs/cartridges/README.md` (links rewritten from `../../plugins/` to `plugins/`) |
| `.claude-plugin/marketplace.json` | `docs/cartridges/export/marketplace.json` (name, owner, description), with its `plugins` list set to forge-harness's own marketplace entries for the cartridges, unchanged and in the same order |

Every source is read from forge-harness's HEAD, never from the working tree. An uncommitted edit, a file marked
`assume-unchanged`, or a mode change under `core.fileMode=false` cannot reach a release.

The builder adds no text of its own apart from JSON layout (two-space indent, a final newline). The measured numbers in
the README table therefore have one source: the table in `docs/cartridges/README.md`. A table row that keeps a `../`
link would dangle in the public tree, so it is refused.

The builder copies these files as they are; it does not check what they say. As of this change, forge-harness's
files hold the following, and so the next public copy will too, compared with today's:

- Each `plugin.json` and marketplace entry carries forge-harness's version. forge-harness's version lockstep check
  keeps them on it.
- Every cartridge has its `fh-module.yaml`.
- Each `plugin.json` carries `author` and `engines`.
- Each description starts with «Cartridge, opt-in».
- The README says the repository is generated and where changes go.

## Commands

```
python3 scripts/cartridge_export.py build  --out DIR      # writes the tree into an empty DIR
python3 scripts/cartridge_export.py verify --tree CLONE   # compares a clone's committed tree with a fresh build
```

**`build`** writes only into a folder that:

- is missing or empty;
- is outside forge-harness;
- is outside any git checkout or git directory.

The checkout test is made twice: once by looking for `.git` in the folder's ancestors, and once by asking git. Either
one alone refuses a clone, and a git error counts as a refusal. So the build never writes into a clone of the public
repository, into its `.git`, or into a cartridge folder.

It resolves forge-harness's HEAD to one commit, reads the tree of that commit, and prints that commit. A submodule or a
loose file sitting where a cartridge folder would be is refused.

**`verify`** reads the committed tree (HEAD) of the clone you pass. Uncommitted edits there are not what readers get, so
they do not count. It lists every file that is:

- missing;
- extra;
- different in content;
- different in its executable bit;
- not a regular file.

Exit codes:

- 0: the same;
- 1: differs;
- 2: not measured. The folder is not the top of a checkout, a git read failed, or forge-harness's own tree cannot be
  built (for example, a broken marketplace file).

A 2 is never «the same». Inherited `GIT_DIR` or `GIT_WORK_TREE` variables (set inside a git hook) are dropped for every
git call, so the two repositories named on the command line are the ones compared. Replacement refs (`git replace`)
are ignored, so the committed bytes are what is read on both sides.

## Releasing the copy (the operator's step)

1. On forge-harness `main` at the release, run the suite. Its cartridge-layer lane covers each
   cartridge's module check, standalone export and admission pin.
2. `build --out` into an empty folder.
3. In a clone of fh-cartridges, replace the tracked tree with the built one. Commit it with the forge-harness commit in
   the message, then run `verify --tree` on that clone until it says `SAME`.
4. Run the Pre-Publish checks on the built tree. Then push, or open a pull request there. Publishing is a human step:
   nothing in forge-harness writes to the public repository.

## The lane

`scripts/test_cartridge_export_lanes.sh` runs in the suite. It has no network and never reads a real clone of the
public repository. It builds this tree's sources in a scratch repository and checks the following.

- **Same result twice.** A second build exits 0 and matches the first in every path, byte and mode.
- **Matches FH.** A check that does not use the builder's own comparison confirms these:
  - every cartridge file arrived with the same bytes and the mode git records;
  - the README equals the template with its marker line replaced by the docs table, byte for byte;
  - nothing else is in the tree.
- **Public-side drift.** Each of these, committed in the public copy, is reported as a difference on that file:
  - an edited file;
  - an added file;
  - a removed file;
  - a dropped executable bit;
  - a changed marketplace version;
  - a symlink.
- **An uncommitted edit** in the public copy is not reported, and a `git replace` ref there is not followed.
- **FH-side drift.** A change made in forge-harness after the build (a cartridge file, a number in the docs table) makes
  the old copy differ.
- **FH-side changes that are not committed** are not read. An uncommitted edit, or a deletion only in the working
  tree, still gives SAME and an identical build.
- **Refused or not measured.** These cases are refused, or reported as not measured, never as SAME:
  - a new cartridge folder that the docs table does not name;
  - a broken marketplace file;
  - a submodule where a cartridge folder would be;
  - a destination that is not empty, or lies inside a checkout, a clone's `.git` or forge-harness;
  - a tree that is not the top of a checkout.
- **Inherited `GIT_DIR`.** With `GIT_DIR` set, verify still compares the two repositories it was given.

The lane was then run against nine neutered copies of the builder. Each one turned red the lanes named for what it
broke. This was a one-time run by the author; the neutered copies are not kept in the tree.

| neutered builder | lanes that went red |
|---|---|
| the comparison returns nothing | P1–P5, P7, F1, F2, F4 |
| every executable bit dropped | L1, P4, F4 |
| one line of prose appended to the README | L1 |
| both destination checks removed (either one alone keeps R2 and R2c green) | R2, R2c |
| the check for a submodule at a cartridge path removed | F7 |
| `--no-replace-objects` dropped, so a `git replace` ref is followed | P8 |
| inherited `GIT_*` variables kept | R5 |
| a broken JSON file not caught | F6 |
| sources read from the working tree instead of HEAD | F5 |

## What this does not do

- It does not publish, push, archive or edit the public repository.
- It does not compare against the live public repository in the suite. Run `verify --tree` on a local clone for that.
- It does not record which forge-harness commit a copy came from inside the copy. `build` prints it, and the commit
  message on the public side carries it.
- It does not check what the copied files say. Versions are kept by forge-harness's lockstep check, not by this lane.
- Names containing a newline or invalid UTF-8 are not tested.
- A cartridge's standalone run and its admission are not checked here. The cartridge-layer lane does both.
