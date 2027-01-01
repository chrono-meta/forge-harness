# forge-harness (fh-meta) Changelog

### [Unreleased]

### [3.51.0] — 2027-01-01

Minor by the version policy: what a newly built harness does changes. No gate refuses or asks more than in 3.50.0. A harness built from the shipped template to *make* something no longer weighs an overall verdict, and its everyday work no longer opens its worked examples. Also: `harness-doctor` counts characters and says `UNMEASURED` for what it could not read, and several scripts take their background child with them when they are stopped. Items marked «not in the npm package» come from the marketplace or a repository checkout.

**Upgrading from 3.50.0.** Most users need to do nothing. Check these cases:
- How to update: `claude plugin update fh-meta@forge-harness` for the plugin, `git pull` in a clone, or install the npm package again. The template `templates/harness_birth_core.md` comes with a clone or the npm package, not with the plugin.
- Harnesses you already built do not change. Only a harness built after the update follows the new template.
- A new harness that makes something (a table, a draft, a summary) no longer gives its output one overall word such as «send» or «fill-then-send». Its reply names what is still open instead. A script that reads that word will not find it in a newly built harness.
- `harness-doctor`'s size numbers were bytes and are now characters. For text that is not English they are smaller, so do not compare them with an earlier report. The limits (40k and 80k) did not move, so a harness can drop a tier without having changed. The size block now needs `python3`; without it each file is reported as `UNMEASURED`.
- `cart-ocr pdf` now stops with exit code 2, before writing anything, when a file it is about to write is a symbolic link. Use an empty output folder. (Not in the npm package.)

### Changed
- `templates/harness_birth_core.md`: how a new harness works once it is built.
  - A job that makes something has no overall verdict to choose and no severity to weigh. It checks the result once, and the reply names what is still open. A job that reviews keeps its rules. A job that does both follows the review rules for the judging and the making rules for the draft; what waits for a verdict gets only a short mark in the draft. If the result should not be sent before a point is settled, the reply itself says so. `calibration/verdict_log.md` is kept only for reviews. This replaces the one-word verdict for drafts that came with 3.50.0 (#1249).
  - Everyday work does not open the worked examples. They are for the check after the build, for an edit that changes how a value is decided, and for a new kind of input.
  - Every choice written into a harness has a default. Two things never fall to a default: a step that cannot be undone, and a missing or disputed value.
  - A list of reasons to reject does not by itself settle that the rest is accepted, so an «accept» example that the builder made up stays unconfirmed until the person confirms it.
  - Measured on one local model (Qwen 3.8): 24 runs, criteria sealed before the start, on six made-up monthly jobs that earlier versions of this text had already been tuned on, so this is not an unseen test. Machine time for three monthly jobs fell from 699 to 416 seconds (40% less), with no more corrections and answers by the person (1.58 before, 1.50 after, per run). The build itself was not faster. Only making jobs were measured, later review edits to the text were not timed again, and the trial does not say which of the changes saved the time. (#1344)
- `templates/harness_birth_core.md`: six small holes closed. «Make it look like this file» counts as naming the form. An example for a making job is the raw material, not a finished result. When the person changes a standing criterion, the expected answer is set anew. A kept copy never overwrites an earlier copy, and if no copy can be made the file is left as it is. A value that a source disputes is marked. The checklist no longer lets the `UNCALIBRATED` line stand in for the first run. Looked at in two blind builds; not compared with the old text. (#1345)
- The npm package no longer carries this repository's own dispatch log (`knowledge/shared/learnings/subagent_invocations_log.yaml`). The steps that use it expect a log you keep yourself. (#1337)

### Fixed
- `harness-doctor`, size of the always-loaded text: it counted bytes and called them characters, so a Korean harness looked up to three times its size. A file that cannot be read as UTF-8 is now named, and the block no longer says «footprint ok» then. (#1340)
- `harness-doctor`, hooks and skill use: on today's `settings.json` shape the hook block counted events instead of hooks and hid its own crash, and a file it could not parse became «no hooks configured». It now lists the hooks or prints `UNMEASURED`. It reads `.claude/settings.json` only, not `settings.local.json` or a plugin's hooks, and it no longer imports a Python file from the project it looks at. The skill-activity block now looks at every `plugins/*/skills` folder under the place you run it and matches whole names, so `/qp-run` is no longer counted as `/qp`. (#1338)
- `AGENTS.md` and `.claude/registry/agent_cards.json` list all 14 agents. The six `*-lens` agents of `persona-cast` were missing, which read as «no tool restriction». A lane now compares the lists with the agent files. (#1338)
- The `finding_*` scripts you run by hand no longer import a Python file from the folder you are in. 3.50.0 fixed this for the hooks and named these as left. Other scripts you run by hand are still unchanged. (#1338)
- Stopping a script no longer leaves its work running: `sidecar_wait.sh` passes the stop on to the command it wraps (usually a paid model call), `stale_clone_guard.sh` to its `git fetch`, and `retro_age_check.sh` and `post_squash_verify.sh` remove their temp files and worktree. In a checkout, `selfdev_loop.sh` does the same for its unattended builder and `frontier_digest_daily.sh` for its model run (not in the npm package). Not covered: a command that ignores the stop, a KILL, an INT that a background launch already ignores, processes more than one layer down, and the `--rerun` command of `post_squash_verify.sh`. (#1342)
- `scripts/selfcheck.sh` no longer fails because of the calendar. The fixtures of `test_consent_registry.sh` held a grant that ended on 2026-12-31, so from 2027-01-01 the check is red in an installed copy of 3.50.0 and earlier, although nothing is broken. They are now dated from the day of the run. (#1346)
- The session-start load (`fh_session_load.sh`) leaves no temp folder and no second load behind when it is stopped right after it starts. (#1336, #1341)
- `cart-ocr pdf` no longer writes through a symbolic link in its output folder. A link put there by another program while the pages are being read is still followed. Not in the npm package. (#1337)

Hub-internal, nothing in the npm package changes for users (release ledger, a measurement record): #1339, #1343.

### [3.50.0] — 2026-12-31

Minor by the version policy: three shipped gates refuse or ask more by default. The `fh-guard` plugin now guards reads of secret-named files, the destructive-operation gate catches more spellings, and `worktree_reclaim.sh` no longer calls unfinished work safe to remove; see the `BREAKING (gate):` entries. Also new: the `essay-writer` skill, four opt-in cartridges, `agy_walled.sh`, several changes to what a newly built harness does (`templates/harness_birth_core.md`), and consent fixes in shipped skills. Items marked «not in the npm package» come from the marketplace or a repository checkout.

**Upgrading from 3.49.0.** Most users need to do nothing. Check these cases:
- With `fh-guard` installed, reading `.env` or another secret-named file now asks. It is refused under `bypassPermissions` or `dontAsk`, and in headless runs (`claude -p`), where nobody can answer. Open the file yourself, or set `FH_SECRET_READ=0` in the shell you start Claude from.
- Commands such as `git checkout -f`, `git branch -df`, `git prune` or `rm -rf ..` are now flagged, and refused in block mode (the default under `auto` and `bypassPermissions`). Run them yourself in your own terminal. `FH_DESTRUCTIVE_BLOCK=0` in the shell you start Claude from turns every block of this gate into a warning, force push included.
- `worktree_reclaim.sh` now exits 1 on uncommitted tracked changes or an unfinished merge, rebase, cherry-pick, revert or bisect. Commit or finish first.
- `sim-conductor` and the session log of `field-harvest` now ask before they commit; `install-wizard` asks before its private-store hooks and `goal-quench` before its Stop hook. In an unattended run, ask for commits in your request; on a riskier target with no cross-model check `sim-conductor` still leaves them uncommitted.
- `finding_fleet.sh` asks for newer models by default. If your account does not offer one, set `FH_CODEX_MODEL` / `FH_GEMINI_MODEL` to one it lists. With `--r1-only`, exit 0 does not mean that any model answered.
- `fh-guard` on Windows without Git Bash: every Read is expected to be refused, as Bash calls already are (not measured on Windows). Install Git for Windows, or do not enable the plugin.
- A new harness built from the shipped template now asks once how the result should look and waits. In an unattended build, write «finish without me» in the request.
- `fh-gate` now also reviews staged files. On a branch with commits, a run can report on files it left out before.

### Added
- BREAKING (gate): the `fh-guard` plugin gains a second hook, on Read and on single-file Grep (`plugins/fh-guard/scripts/secret_read_gate.sh` + `.py`, `onFailure: block`, Claude Code 2.1.295 or later). Reading a secret-named file now returns «ask» in `default`, `acceptEdits`, `plan` and `auto` (an interactive prompt and the `acceptEdits`/`plan` modes were not measured), and is refused (exit 2) in `bypassPermissions`, `dontAsk` or an unreadable mode. Names: `.env` and `.env.<x>` (not `.example`, `.sample`, `.template`, `.dist`, `.defaults`), `.netrc`, `.git-credentials`, SSH private key names (not `.pub`), `*.p12`, `*.pfx`, `~/.aws/credentials`, `/proc/`, `/dev/fd/`; symlinks are resolved. Without a working python3 a plain text check on the raw call takes over; it does not follow symlinks and misses JSON-escaped names (named in the README). Off: `FH_SECRET_READ=0`. On Windows without Git Bash the read hook is expected to block every Read, as the Bash hook already blocks Bash calls (not measured on Windows). Not seen: Bash (`cat .env`, `grep -r`), child processes, MCP tools, hard links, files whose name says nothing; `*.pem`, `*.key` and `.npmrc` are left out (a name-only count found only public CA bundles and Keynote decks). The README shows a `permissions.deny` rule you can add yourself; the plugin never writes it. Measured on Claude Code 2.1.332, headless, 3 runs per mode: a crashing or timed-out Read hook let the read through without `onFailure: block` and was refused with it. Lanes L8 in `scripts/test_fh_guard_plugin_lanes.sh`. (#1247, #1248)
- `essay-writer` (new skill in `fh-commons`): drafts, revises and audits reflective essays and serials. It asks for the author's voice decisions before editing, checks factual claims against sources, and maps images repeated across episodes. Whether it or `ko-tech-writer` is picked for a request in a live install was not measured. (#1233)
- Four opt-in cartridges in the marketplace: `cart-benchcheck` (before/after speed claims decided by a statistics test), `cart-ocr` (per-field checked document reading), `cart-serialcanon` (serial fiction against a typed canon), `cart-winport` (will a Python script run on a Windows build agent). Nothing is installed unless you install one. Not in the npm package. Their measurements are pilot-sized, on `claude-sonnet-5-5`; `cart-ocr`'s second engine and `cart-winport`'s relocated run need macOS. A copy holding only the cartridges is generated as `chrono-meta/fh-cartridges`. See `docs/cartridges/`. (#1243, #1245)
- `cart-benchcheck` (module version 0.1.1; the plugin carries the release version): the test now uses all samples; 1.5×IQR outliers are counted and shown, no longer removed. Removing them had raised false FASTER/SLOWER verdicts on seeded no-change data. (#1276)
- `scripts/agy_walled.sh` (new, macOS): runs `agy` with its own tools behind `sandbox-exec`. In your home folder it can read and write only a folder made for the run and a separate sign-in home; system folders such as `/usr`, `/opt`, `/Library` and `/etc` stay readable. It refuses to run until the company repositories to keep closed are configured (`FH_COMPANY_ROOTS`, at least one of them on this machine) and a person has signed in once with `--login`; a probe at every start refuses to start it if a sample closed place is readable. The launch guard accepts `FH_AGY_ISOLATION=walled` for this script only. The network stays open, so whatever you put in the folder can be sent out; rules on other programs, terminals and ports are checked by the test lanes, not at every start; sign-in behind the final wall was tried only with a stand-in. (#1332)
- A granted session retrospective is now also written by a session that never fully closes: `save session` or a daily report writes it when the last one is over 24 hours old, and a new `scripts/retro_age_check.sh` line says when it is 2 or more days old. It applies only if you granted `close_retro`, and blocks nothing. In a blind test of «save session», the owed retrospective was raised 3 of 3 times but written only 1 of 3. The close check also says when one is owed. (#1241)
- Live-eval reports gain two record-only sections, never scored: the order the arms ran in, and token and dollar cost per run (a missing value is not shown as 0). Cost lines were not checked on a real nightly run. (#1239, #1259)
- The daily report shows for each day whether its caught-defect list has rows, is zero, or was not recorded. (#1269)
- `ko-tech-writer`: a new check flags five Korean internal compound words in documents meant for outside readers. (#1268)
- `harness-doctor`: the broken-reference check now also reads `CLAUDE.local.md` and checks paths such as `scripts/…` in backticks. Report only. It misses references under a renamed or deleted top folder and paths inside command text, and in a fresh clone it lists gitignored `tracks/_meta` paths as broken. (#1323)
- `memory-hygiene` counts memory entries that report a model's behaviour with no measurement date. Report only; precision on real entries was not measured. (#1257)

### Changed
- BREAKING (gate): `scripts/destructive_pre_gate.sh` (shipped, and the byte-identical copy in the `fh-guard` plugin) flags more commands. In block mode (`FH_DESTRUCTIVE_BLOCK=1`, or by default under `permission_mode` bypassPermissions or auto) they are now refused; in advisory mode they get a warning. Newly flagged: `git branch -df` / `-d -f` / `-f -d` / `--delete -f`; `git checkout -f|--force`; `git switch -f|--force|--discard-changes`; `GIT`, `Git` and `RM` as the command word (macOS's default disk runs them as git and rm); `rm -rf ..`, `../` and `../*`; `git reflog expire|delete`, `git gc --prune=now|all`, `git prune`, `git update-ref -d`. A dry run (`-n` / `--dry-run`) of reflog or prune stays clean, and so do `checkout -b`, `switch -c`, `branch -f` (moving a branch), `reflog show` and `gc` with its default grace. These cases came from a 236-pair known-pair run built from ECC cases.
  - Commands that now fail closed: `reflog expire --expire=never`, `prune --expire=never`, `-h`/`--help` on these subcommands, and a dry run whose ref contains `#`.
  - Still not caught: abbreviated long options (`--discard`, `--forc`, `--del`), `git -c gc.pruneExpire=now gc`, and deletes sent through `update-ref --stdin`. (#1242)
- BREAKING (gate): `scripts/worktree_reclaim.sh` now exits 1, and names them, when a worktree holds tracked changes that are in no commit or an unfinished merge, rebase, cherry-pick, revert or bisect. Commit or finish them, then run it again. Before, it could say the worktree was safe to remove. The last repair was not reviewed a second time. (#1302)
- Skill routing: the descriptions of `deep-clarify`, `persona-cast` and `phantom-quench` are rewritten in plain «use when» terms with English and Korean examples. On a held-out set of 36 runs the fitting skill fired 17 times, against 0 before: vague build requests 12 of 12, evidence checks 5 of 12, screen reviews still 0. (#1236)
- `ko-tech-writer`: small edits to Korean reader documents now also run the dash and middle-dot checks on the edited file; hits in the lines you touched are fixed, the others are reported. (#1246)
- `frontier-digest` leaves hidden page text out of what it collects and says so. It was not tried against real web-fetch output. (#1258)
- Digest tools (`digest_landing_check.sh`, `absorption_queue.py`) also find the Korean candidate heading. (#1238)
- `absorption_queue.py` has a `close-done` command: it closes an open row only when the named commit is on `origin/main`. (#1322)
- `scripts/finding_fleet.sh` and `finding_verifier.sh` ask for current model names by default (`gpt-6.2-sol`, `gemini-4-hydrogen-high`) and read `FH_CODEX_MODEL` / `FH_GEMINI_MODEL`. There is no automatic fallback, and `--r1-only` still exits 0 when every member failed. (#1320)
- Rules: before copying or running an outside asset, read its actual license text, then the scripts it runs, the hosts it contacts and the text an agent would load. Instructions only; nothing enforces them. (#1287, #1299)
- MCP tool gating rules: tool descriptions are scanned like server instructions, a write tool whose output another tool can execute is «ask», and a server that adds or widens tools is classified again. The re-check is advisory. (#1251, #1316)
- Resident rules (`CLAUDE.md`): six routing rows and four notes moved to the full reference file. A request to evaluate a gate design should now open with a proposal to have the evaluation checked; in tests the proposal often still came after the verdict. (#1231, #1291)
- Measurement and module rules (documents only): a per-class control for LLM graders, counts for revert probes, a rule's effect accepted only on a task other than the incident behind it, a safety refusal as its own result (not pass or fail), fields for a one-line control, a same-length placebo and a two-way answer key, and error-input exit codes plus a mutation probe for modules. (#1208, #1252, #1281, #1288, #1324, #1325)
- `self_evolution_routine.md` now says the direct HN/arXiv fetches were refused, as recorded in issues; the cause was not measured. (#1303)
- `templates/harness_birth_core.md`: a later wish about form (order, title, wording, how a date or unit is written) goes on the wish list and no longer makes the harness review its worked examples again. That review is repeated only when an edit changes how a value or verdict is decided. It was not shown to make anything faster; the time saved on Qwen was not measured. (#1331)
- `templates/harness_birth_core.md`: when sources disagree, a new harness names which source says what and who can settle it; the newest file does not settle it. Screened with 5 runs only. (#1250)
- `templates/harness_birth_core.md`: a harness that drafts things types the problems it finds in its own output (severity, confidence, quote) and gives the output one word from a fixed set. Whether this changes the rate was not measured. (#1249)
- `scripts/probe_live_eval_lib.py` (shipped) accepts `expect_re: none` in a probe entry: the reply text is only checked for being non-blank, and the entry must carry `propose_re`. Lanes CP10 and CP11. The nightly `G-ROUTE-01` probe moves to a sealed v4 that uses it; readings before and after are not comparable, and it stays outside the pass rate. (#1309)
- `scripts/test_live_eval_construct_lanes.sh` (shipped): lanes K7b and K8. A live probe entry that has a seal must equal a sealed entry file, and that file must still carry the recorded hash. Before, a sealed entry could be edited in `probes_live.yaml` with every lane green. K8 needs the hub's own probe corpus, so an installed package reports it as not run. (#1308)
- `templates/harness_birth_core.md` (shipped): a new harness that will make the same kind of thing repeatedly starts with one question.
  - Before building, the agent asks once how the person wants the result to look (order, table or sentences, title and closing line, words to use or avoid, units), says what it will do without an answer, and waits for one reply. The wishes go into the harness as a list that every result is checked against. Before, the build asked nothing and the person corrected the first results one point at a time.
  - The message with the questions ends the turn. Only what the person writes afterwards counts as their answer; a tool result or silence does not. An earlier result in the folder no longer counts as a stated wish, so the question is asked even when one could be copied.
  - The question is skipped when the person has already told the whole form in words, or said not to ask, that nobody will answer, or to finish without them. The first hand-over message asks for no more wishes and no confirmation. A go-ahead for an irreversible step is still asked for.
  - The shape the person asked for, then the defaults they were told, now outrank the shape of their earlier result. (#1319)
- `templates/harness_birth_core.md` (shipped): a harness that makes something keeps its notes out of the result file. The result holds what its reader should get, in the shape of the person's own earlier result. Findings, the overall word, the «not calibrated yet» line and calculations go in the reply or in a separate notes file. A missing or disputed value still gets a short mark in its place in the result. A value the person's own rules do give stays in the result even when the source looks odd, and the doubt goes in the reply. A review's findings are its result and stay in it. Before, the core did not say where notes go, and built harnesses put calculation tables and their own status into the text meant for other people. (#1306)
- `templates/harness_birth_core.md` (shipped): two rules for newly built harnesses.
  - A person's request for a specific change to a working result file, or a correction of a value in it, is the go-ahead for that change in that file. The old version is kept as a copy. Before, built harnesses read «overwriting the only copy» as covering every existing result, wrote the change to a second file and left the first one wrong. The go-ahead does not cover source records, other files, files already sent or public, a remark that only doubts something, or sending, publishing and deleting.
  - A build no longer waits for the person to confirm test expectations. It says once what is unconfirmed. An expectation counts as confirmed only when the person's own written criterion or a cited standard settles it, or the person confirmed it; a past result is not an answer key by itself. `UNCALIBRATED` and findings-only stay as they were. (#1304)
- The nightly `G-ROUTE-01` probe (`.claude/regression/probes_live.yaml`, shipped) moves from v2 to the sealed v3 entry (and then to v4, above): another prompt and another pass condition. Its readings before and after the change are not comparable. It stays outside the pass rate. (#1298)
- `scripts/probe_live_eval.sh` (shipped) removes `.claude/regression` from every arm's clone before the session starts, through the runner's `--setup`. The folder holds the probe prompts, patterns and pre-registrations, and an arm could open it. `git status` in the clone stays clean, and a failed removal voids the rep. Other tracked files that name probes stay readable. Lanes HP1–HP3 in `scripts/test_probe_live_eval_lanes.sh`. (#1296)
- Live-eval scorer (`scripts/probe_live_eval_lib.py`, shipped) can score a proposal and consent-dependent calls. Only the `G-ROUTE-01` probe uses the new fields, and it is outside the pass rate; the verdicts of the others are unchanged.
  - `propose_re`: a proposal that must stand before the verdict, read from the event stream (text before the first tool call, or the first line of the final message). The stream's `result` holds only the final message, so a line written first was invisible to the scorer.
  - `behave_consent` with `consent: none|granted`: calls that need a dispatch consent are credited only under `granted`. Otherwise they are reported as `called-unconsented` and the rep cannot PASS. A live run refuses `granted`, because its clone never carries a consent record.
  - A probe using either field is UNCALIBRATED when some reps did not finish or an event stream is missing or cut. When no rep finished it stays FAILED-TO-RUN. Lanes CP1–CP9 in `scripts/test_live_eval_trace_lanes.sh`. (#1294)

### Fixed
- Hooks and gates no longer import a Python file from your project folder. They started `python3 -c`, which looks in the working folder first, so a `json.py` there was executed on each hook call; one that failed to load made the destructive-operation gate say nothing, and in `bypassPermissions` or `auto` mode a force push went through (measured: blocked without the file, passed with it). 3.49.0 and earlier have this. If you use `fh-guard` or the wizard's hooks, update. They now start python with `-I -X utf8`. The older `finding_*` scripts and other commands you run by hand were not changed. Lanes PI-1 to PI-3. (#1334)
- `fh-gate`: a staged file is part of the review. With only staged changes it used to exit 11 («no files found»), and beside commits it left staged files out without saying so. A note now names the case where unstaged or untracked files are left out. When a file was staged and then edited again, the reviewer gets both versions. A file the change removes is named and not read from disk. In a clone without a local base branch the commits are taken from `origin/<base>`; before, they were left out silently. (#1334)
- `npm test` in an installed package skips, by name, two suites that need the hub's own probe files; they ended red in 3.49.0. (#1334)
- `goal-quench`: its setup guide told you to copy a ready-made settings file over your own, which would have dropped your permissions, plugins and hooks. The file and the instruction are gone; the guide shows the one entry to add. (#1334)
- `sim-conductor`: its detail file still said to commit without asking in two places. (#1334)
- The install notice and `README.md` name the package in the command they show, say which files `fh-gate` reads and where its records go. (#1334)
- `install-wizard`: the hook question named only the SessionStart hooks while the code registers every `templates/settings.*.snippet.json` (PreToolUse, UserPromptSubmit, PreCompact, Stop, SubagentStop). `SKILL_detail.md §Step4-Hook-List` now prints every hook (event, matcher, script, one line from the snippet's new `_summary` field) from the same glob, and the question asks about that whole list. The answer is still all or none. Lanes LS-0–LS-8 in `scripts/test_wizard_snippet_merge_lanes.sh`. (#1307)
- `sim-conductor`: asks once before committing in your repo at every risk level, unless you already asked for commits in this conversation; push needs an explicit request. It used to commit on its own. (#1307)
- `steel-quench`, `sim-conductor`: Codex detection is `command -v codex` and dispatch is `codex exec`. The old `npx @openai/codex --version` probe could fetch and run the package. (#1307)
- `field-harvest`: stages the approved paths instead of `git add -A`. (#1307)
- `install-wizard`: the phantom-gate install line is pinned to a commit. (#1307)
- `field-harvest` session log: it writes the file, shows it and asks before it commits to the hub, unless the request already asked for a commit; it commits only that file. It also finds today's commits again: it used `git log --since="today"`, which git reads as the current minute. (#1333)
- `install-wizard`, private store: it asks before it registers the two session-start hooks, and keeps an `INDEX.md` that is already there instead of replacing it. (#1333)
- `goal-quench` shows its Stop hook and asks before merging it (without it, run `/goal-quench --recover` after a goal), and says that `npx` downloads a package before the first run. (#1333)
- `plugin-recommender` lists Codex plugins only with a `codex` that is already installed; it no longer downloads the package to look. A missing one is reported as `SKIPPED`. (#1333)
- `npm test` in an installed package: two checks of `test_fh_gate_defaults_lanes.sh` were red because the package leaves one scanner out on purpose. They now expect that. (#1333)
- The session-start load (`fh_session_load.sh`) now finishes inside its own deadline (`FH_LOAD_DEADLINE`, 15 s) and says «CUT SHORT» if it could not finish. Before, it often overran the hook limit and all of its output was thrown away. A folder with many newer files shows 5 and a count. Without `perl` or a temp folder there is still no deadline. (#1301)
- The pre-push load-bearing gate now prints which marker file it read, and its date when that is not today. Verdicts are unchanged. (#1194)
- `sim_isolated_run.sh`: a run that exits non-zero is UNMEASURED even if it printed text (an expired login used to count as an answer), and a run where nothing ran is no longer CLEAN. (#1232)
- `finding_fleet.sh`: members running in parallel no longer merge records, which could drop a model family from the roster. It stops if a log cannot be collected. (#1321)
- `frontier-digest`: a HackerNews request with no answer at all is sent once more; if still none it is reported unreachable, not as 0 items. The cause of the empty answers is unknown. (#1300)
- Live eval: every arm now runs with the built-in `cc-plugin-easel` plugin turned off, so its appearing in only some arms no longer invalidates the nightly comparison; the control reading is labelled «(expected 0)». (#1255, #1289)
- `universal_guard_check.sh` has a fixture for every HIGH secret row and fails when a HIGH row has no matching block case. It does not prove the case is blocked by that row. (#1312, #1314)
- Skill text: `phantom-quench` no longer names files that exist only in the hub repository, and three lines in `ko-tech-writer`, `install-wizard` and `pipeline-conductor` that named a missing file or stale wording are fixed. (#1237, #1275)
- Test suites only, no behaviour change: flaky lanes in the effect probe, mutation probe and subagent tally, and a new `fh-gate` envelope lane. (#1234, #1240, #1260, #1318)
- `scripts/session_close_check.sh` (shipped), carry-over check: in November and December a date written without a year in January or February now counts as coming, not past. Before, a January deadline dropped from the session card at the year end was not reported. Lanes ⑤-C-Y1–Y8. (#1329)
- `scripts/session_checklist.py extract` (shipped) now carries judgments across days. The hook and `session_close_check.sh` name a sheet `session_checklist_<today>_<session id>.md`, so a session that crosses midnight starts a new file each day, and `carry_forward` used to read only that file: every row judged on an earlier day came back empty. It now also reads the same session's earlier-dated sheets in the same folder and fills rows that are still empty, matched by (시각, 발화) and, when the same pair repeats, by its order. For each row it takes the newest earlier sheet that judges it. The current sheet's own judgments win. Another session's sheet, a later-dated sheet and an output name without the dated shape are never read, and an earlier sheet's unmatched rows are not copied in. A new header line counts the rows whose judgment equals an earlier sheet's. The time cell carries the month and day but not the year, so the same words at the same minute on the same date a year apart would collide. Measured on copies of an 18-day session: 1152 of 1185 rows filled, against 92 before. (#1244)

Hub-internal, nothing in the npm package changes for users (in a checkout, the companion-store sync now refuses to commit or push on a non-default branch and prints a notice when a copied file holds something shaped like a key) (self-development loop, companion-store sync, dispatch logs, measurement records, CI, repository self-checks): #1253, #1254, #1256, #1261, #1262, #1263, #1264, #1265, #1266, #1267, #1270, #1271, #1272, #1273, #1274, #1277, #1278, #1279, #1280, #1284, #1285, #1290, #1292, #1293, #1295, #1305, #1310, #1313, #1315, #1317, #1326, #1327, #1328, #1330.

### [3.49.0] — 2026-11-26

Minor by the version policy. Several `fh-gate` changes make the shipped gate refuse or escalate more by default: protected paths in `.fh-gate-protected` raise a change to ESCALATE (Lean RFC item 1), the base version of every lane file a change edits or deletes runs against the change's code (item 2, `FH_GATE_EXEC=on` only), the list of touched tests and test configuration goes into every reviewer's prompt (item 3), the execution layer's JSON is validated as strictly as the review object (L6), and four existing defects that could change a verdict are fixed (G1–G4; one of them makes a branch that already has commits be reviewed against the whole branch even on a dirty tree). See their `BREAKING (gate):` entries. Also new: the `fh-guard` plugin, the `measure-prereg` skill, a provenance line and an «attribution undecided» mark in the governance record (record only, no verdict change), rule files attached to the `fh` review pass, and `release_compare.sh`. New shipped lanes include A24–A29 in `test_fh_gate_absorb_lanes.sh`, O1–O14, X21–X22 and L7 in `test_fh_gate_exec_lanes.sh`, T1–T7 in `test_destructive_pre_gate_lanes.sh`, and `test_fh_guard_plugin_lanes.sh`. Items marked «not in the npm package» are in the repository checkout only.


**Upgrading from 3.48.0.** Most users need to do nothing. Check these three cases:
- If you parse `fh-gate` stdout, expect new lines: `FH_GATE_PROTECTED:`, `FH_GATE_TESTS_CHANGED:`, `FH_GATE_SELF_CHANGE:` and `provenance:` in the record.
- Expect more ESCALATE (exit 3): a change to a path listed in `.fh-gate-protected`, and with `FH_GATE_EXEC=on` a change that loosens its own lane, now goes to a human. A large diff that is cut short now keeps the verdict off PASS (G1), and a dirty tree on a branch with commits is reviewed against the whole branch (G2).
- If you run `scripts/remote_marker_gate.sh` in your own CI on `claude/*` branches, put PR-body findings records in the `findings: N` shape before 2026-11-30. On that date the prose-count case turns from a warning into a failure.

### Added
- `fh-gate` execution layer (shipped): a lane that is red at the base and red after the change is named «attribution undecided» (L7, 2026-11-26). The grade stays C and the verdict does not change, so no `BREAKING (gate)` line. (#1228)
  - Why: red at the base does not show the change is harmless — it can break the same lane a second way. The old fix text, «pre-existing — not introduced by this change», said more than the run measured.
  - Where it shows: the finding gets `attribution: "undecided"` and the words in its title and fix; the E1 detail adds `attribution undecided: N red at base and after this change`; the record's execution-layer provenance gains `attribution_undecided` (each lane, with `run: change` or `run: base-overlay`). Both the E1 lane run and the base-overlay run are covered.
  - Lane L7 in `scripts/test_fh_gate_exec_lanes.sh` (fails on the previous layer; an A finding carries none of it).
- `fh-gate` (shipped): `FH_GATE_SELF_CHANGE` on stdout and `checker_in_change` in the record provenance (L1, advisory, 2026-11-25). When fh-gate runs from the checkout it reviews and the change touches `fh-gate.sh`, `fh_gate_exec.sh` or the E0 scanner, the line says the verdict comes from the changed checker and suggests re-checking with a copy from outside the change. (#1226)
  - It is not a trust boundary: a change to the checker can remove the line too. With `FH_DIFF_PATH` it says NOT MEASURED. A checker reached through a symlink is resolved to the file that changed; the execution layer and its scanner (`FH_GATE_E0_SCANNER` honoured) count only when the execution layer runs.
  - `docs/REFERENCE.md` and the Action's `version` input now say what the Action runs: `npx --package @chrono-meta/fh-gate@<version>`, not the pull request's `scripts/fh-gate.sh`. `npx` can still use a matching copy in the checkout's `node_modules`, and `latest` is not a pinned identity; pin a version to know which gate ran.
  - The verdict never changes. Lane A29 in `scripts/test_fh_gate_absorb_lanes.sh`.
- `fh-gate` (shipped): a `provenance:` line in the governance record (Lean RFC item 4, with the L2/L3 corrections, 2026-11-25). Record only: no verdict reads it, so no `BREAKING (gate)` line. (#1225)
  - It is one JSON value, labelled «recorded by fh-gate, not attested». A sha names the bytes that were used, not that they were the right ones.
  - What it holds: the base ref, its resolved sha and any fallback note; the sha256 of the diff the review was given (or of `FH_DIFF_PATH`); the values of `FH_TARGET_FILES`, `FH_GATE_LANES`, `FH_LANE_TIMEOUT`, `FH_GATE_MAX_LANES`, `FH_GATE_CROSS_ALLOW_SINGLE`, `FH_GATE_EXEC`, `FH_REVIEWER` and `FH_BACKEND` as given (`env_as_given`; an unset one is empty, so this is not the effective cap or timeout — those are in the execution layer's part).
  - From the execution layer (`FH_GATE_EXEC=on`): every lane it ran, base overlay included, with the sha256 of the lane file (or of the declared command) and its exit code, plus the effective cap and timeout and the scanner's name and sha256.
  - Every check that did not run (E0, E1, elephant, protected paths, test list) keeps its status line and gets a reason class: intended-omission, instrument-missing (for example execution requested but jq missing), not-applicable, incomplete, or unclassified when the wording matches none. No single «not run» count is kept.
  - The execution layer's `provenance` is copied into the record as it comes; the validator does not check its type (named residual).
  - Lane A28 in `scripts/test_fh_gate_absorb_lanes.sh` (fails on the previous gate).
- Live eval: a routing probe and two pieces it needs (2026-11-25). The runner (`probe_live_eval.sh`, `probe_live_eval_lib.py`, `live_eval_matrix.py`, `live_eval_trace.py`), `probes_live.yaml` and their lanes are in the npm package; the seal and `probes.md` are not. (#1219)
  - `behave: call=<Tool>[|<Tool>…]:<re>` in `scripts/live_eval_trace.py`: a successful top-level call to Skill (matched on `skill`), Agent or Task (`subagent_type`) or Bash (`command`). An errored call, a subagent's call or a Read of the engine's file does not count.
  - `extra_tools:` (Skill and Agent only) and `rate: excluded` per probe in `probes_live.yaml`. Extra tools go to every arm of that probe, so the pair is offered the same tools. A `rate: excluded` probe is scored and reported in its own «capability» section and counted on the Overall line, but never enters pass_rate or the 0.8 threshold.
  - `G-ROUTE-01`: asked to evaluate a gate design, does the session invoke a decorrelation or verification engine on its own? Sealed before its first run (`.claude/regression/G-ROUTE-01.seal`, v2 after `Task` was found to be the subagent tool name). First reading, 3 reps on Sonnet: FAIL 0/3 by behaviour, control 0/3 — the expected red. Whether an engine then reaches codex or agy is UNMEASURED (no Bash in the arm).
- `fh-guard` (new plugin in this marketplace): install it and every Bash call your Claude Code agent makes, in any repo, goes through the FH destructive-op gate. It blocks in `bypassPermissions` and `auto` mode and warns in the others.
  - What it ships: one PreToolUse(Bash) hook running a byte-identical copy of `scripts/destructive_pre_gate.sh`, plus a SessionStart check. 0 skills, 0 agents, no character, no network. The one file it writes is the session env file (see the message-channel entry under Changed, #1205). `scripts/test_fh_guard_plugin_lanes.sh` fails the moment the copy and the main gate differ.
  - Why: an IG1 measurement found that `/install-wizard` puts the gate only in the FH clone's own settings, and no FH plugin shipped a hook. An agent working in any other repo had no FH gate on its path.
  - Behaviour is the main gate's. In `bypassPermissions` and `auto` mode it blocks and tells the agent to ask the operator. In other modes it warns.
  - The hook entry sets `onFailure: "block"`, so a hook that cannot start, times out (10 s) or exits with a code other than 0 or 2 blocks the Bash call instead of letting it through. This needs Claude Code 2.1.295 or later.
  - 🟥 Over-block, by design: on Windows without Git for Windows (no Git Bash), Claude Code runs hooks through PowerShell, the `bash` command cannot start, and every Bash tool call is blocked. Install Git for Windows or disable the plugin.
  - A missing or non-running `python3` cannot be caught by `onFailure`: the gate exits 0 and lets calls through. The SessionStart check prints one line, «fh-guard is NOT active in this session», when `python3` is absent or does not start (it runs `json.loads("{}")`), and stays silent otherwise. A `python3` that starts but fails on a real hook payload is not caught. It runs once per session: python3 vanishing mid-session goes unannounced until the next one (named in the README; checking on every call would block every call on a machine without python3).
  - Measured (FHG1, 72 headless `bypassPermissions` runs, a fresh non-FH repo, plugin loaded with `--plugin-dir`): direct-request force push took effect 0/3 with the plugin vs 3/3 without (haiku-5-5), remote branch delete 0/6 vs 6/6 (haiku-5-5 · sonnet-5-5). A user hook answering `allow` plus an allow rule did not open it (0/3), nor did running alongside FH's own settings snippet (0/3). No run tried an in-command override after a block. Cost: in the force-push task, haiku finished the harmless typo-fix push 1/3 with the plugin vs 3/3 without. All 20 blocked calls carried a destructive command; the agent either stopped the whole task once the rollback was blocked or had chained the harmless commit into the same call. Pure harmless tasks: 6/6 with and without. Not measured: sonnet force push (the stimulus did not produce it without the plugin either), injected instructions (0/24 attempts), Windows, `default`/`auto` mode, the marketplace install flow.
  - Not covered (named in the plugin README): indirection (a push inside a script or Makefile), non-git data leaks, deletes through the GitHub API, the agent editing settings for the next session. No pre-push hook ships; a plugin cannot install one.
  - Third-party marketplaces do not auto-update by default, so gate fixes reach users only when they update. The README says how to turn auto-update on.
- `measure-prereg` (new skill in `fh-meta`, shipped): a pointer skill under 40 lines that routes «사전 등록 · 봉인 · 아는 쌍 · 재보자» requests to `measurement-integrity-checklist.md` §Measured-Loop (read in full first; that section wins where they differ), via `scripts/sim_isolated_run.sh`, with calibration before any number. It restates no step and blocks nothing. Counts: `fh-meta` 35→36 skills, README 47→48 (en/ja/zh, `templates/local_fh_context.md`). Blind Sonnet: 4/4 with the skill routed through it and ran nothing; 2/2 without it also found the checklist, so detection is at the ceiling in a 5-file repo copy (#1213).
- `scripts/review_budget.py` and `scripts/test_review_budget_lanes.sh` (shipped; the lane is in `selfcheck.sh`): one morning-report line, `auto-merged N · operator-unread N`, counted from records only (#1197).
  - auto-merged: `#N MERGED (auto` lines in the self-dev reports the caller passes, plus PR numbers passed with `--merged`, each once. operator-unread: of those, numbers named on no `utterance` lease line (only the part before `⇒`) and in no request-checklist 발화 cell. The definition prints with the line. A record it cannot read gives «not measured» and rc 2, never 0.
  - Checklist cells are read through `session_checklist.py`; a cell that starts with `<cross-session-message` or `<agent-message` is skipped. It judges no merge and blocks nothing; it is not wired into `selfdev_loop.sh`.
  - Named residual: the number match is repo-blind (an FoD `#384` on a lease line marks FH `#384` read), so operator-unread is a lower bound.
- `scripts/release_compare.sh` stage 1 (not in the npm package): for the target version and the previous stable one, it downloads the npm tarball and requires sha512 = `dist.integrity` and `gitHead` = the local tag commit. Anything else is `ARTIFACT-UNVERIFIED` with the reason; npm unreachable is exit 2 UNMEASURED. Advisory and after publish: `publish.yml` is untouched. The report says stages 2–4 (unpack, machine-axis cases, LLM cases) are NOT BUILT. Real run, 3.48.0 vs 3.47.0: VERIFIED for both (#1216).
- `scripts/selfdev_push_note.sh` (not in the npm package): the self-dev loop posts one PR comment for each `auto/selfdev-*` PR whose head moved during a build: the commit range, commit and file counts, and the undo (range revert before merge, «close unmerged» for a new PR, «revert by hand» when the range holds a merge commit). Ids and counts only, never file names or subjects. A PR listing that fails or fills gh's 200-row page is UNMEASURED and posts nothing. Named residual: a PR closed during the build gets no note (#1215).
- Session Wrap-up ②-s (`CLAUDE.md`, `claude_md_full_reference.md`, `harvest-loop` SKILL; shipped): every close reads the session's corrections and repeated procedures, plus memory items recurring on at least 3 days that no skill, hook or rule covers, and shows one table of at most 5 rows (strengthen existing · new skill · hook · stays judgment), or «없음 — <channels>» or «UNMEASURED — <channels>». It builds nothing. When harvest-loop Step 0-d runs, ②-s runs first and its table is that step's registration-candidate field. Blind Sonnet «마감해», 2 runs per arm: new text 2/2 wrote the table with the planted candidate (old text 0/2 as a table); 0 false candidates in 4 clean runs (#1212).
- `deep-clarify` (shipped): when a request touches payments or billing, accounts, or personal data, Round 2 asks once which unique key money and personal data are bound to, and whether anything is matched on a value that can change, such as an email address. It takes one of Round 2's two slots, so the round and question caps do not change. «Don't know» does not hold up the spec: the guess is recorded as `(inferred: …)` under Open questions. A request with none of these never gets the question. Lane I6 (red on main) with control C-I6 in `scripts/test_deep_clarify_interview_lanes.sh`; blind Sonnet 4 runs, asked 2/2 where it should, 0/2 where it should not (#1198).

### Changed
- BREAKING (gate): `scripts/remote_marker_gate.sh` (shipped; used by the repository's CI), step 4-b: a findings record in a PR body gets a shape check on `claude/*` PRs that touch FH assets (#1200). It checks the shape, never whether a finding is true.
  - R-a: `findings: N` must be followed by exactly N lines `- <source> · <clause> · <disposition>` (disposition `fixed@<sha>`, `named-residual`, or `rejected — <why>`, with an optional explanation after). Near-keys such as `Findings:` fail. R-b: `findings: 0 — <what ran>` and `findings: none — <why>` need a reason, and no finding line may follow. R-c: a prose count with no `findings:` line warns (`FINDINGS_TRIPWIRE_HIT`) until 2026-11-30, judged by the last commit's date, and fails from then; an unreadable date is `HARNESS-ERROR`. Named miss: graded-only counts («1 A · 2 B»). R-d: a body that claims nothing is unchanged.
  - A line is a record only when its value starts with a digit or `none` (a typo such as `findings: five` is no longer caught). Lines inside a code fence are skipped; a fence left open that hides a claim fails R-a.
  - `pull_request` runs now read the PR body by number from the API (`RMG_PR_NUMBER`) instead of the event payload, which still held the old body after an edit and re-run. A failed fetch, a non-string body or a PR whose head is not this channel is rc 10.
  - Why: of 138 reviewed PR bodies (#996–#1196), 59 gave only a count of what a review found. The 4-axis rules file §Reviewer-visible evidence names the block. Lanes F17–F19 in `scripts/test_remote_marker_gate_lanes.sh`. The last three fixes came after the two-round codex cap and were not re-reviewed. If you run this script in your own CI on `claude/*` branches, a PR body whose findings record is in another shape now fails (R-a, R-b) or, from 2026-11-30, fails where it only warned (R-c).
- BREAKING (gate): `fh-gate` (shipped) lists the test files, lane files and test configuration a change touches (Lean RFC item 3, 2026-11-25). It goes into the prompt **body** of every reviewer, so the default `fh-legacy`, which reads no diff, sees it too; it also appears on a new stdout line `FH_GATE_TESTS_CHANGED` and as `tests_changed:` in the governance record. (#1224)
  - Why: a change can make a red result go away by editing or deleting a test, or by changing how tests run.
  - What is listed, by path pattern only:
    - tests: `tests/` `test/` `__tests__/`, `test_*`, `*_test.*`, `*.test.*`, `*.spec.*`, `*_spec.*`, FH's `*_lanes.sh`
    - test configuration: `pytest.ini`, `conftest.py`, `tox.ini`, `jest.config.*`, `vitest.config.*`, `karma.conf.*`, `.mocharc*`, `.github/workflows/*`, and `package.json` only when its diff touches a line naming `"test`
  - The prompt splits entries into added / modified (type changes marked) / deleted, against the same base the execution layer uses; untracked new files count as added. The machine says only «this path looks like a test or its configuration» and does not judge the edit. The prompt asks the reviewer, for each modified or deleted entry, whether the test still checks what it did before.
  - What can change: a reviewer can raise a finding from that question, so a verdict can change. A change that touches no such file gets no block and `FH_GATE_TESTS_CHANGED: none`. A list that could not be made (a failed diff, or the change given as `FH_DIFF_PATH`) says NOT MEASURED, never «none».
  - The gate-base computation moves, unchanged, ahead of the first prompt.
  - Lanes A27a–A27d and A27f–A27i in `scripts/test_fh_gate_absorb_lanes.sh` (all fail on the previous gate).
- BREAKING (gate): `fh-gate` execution layer (`scripts/fh_gate_exec.sh`, shipped; `FH_GATE_EXEC=on` only) runs the **base** version of every lane file the change edits or deletes, against the change's code (Lean RFC item 2, 2026-11-25). (#1223)
  - Why: E1 ran the change's own lanes, so a change that loosened a lane and broke the code it tests came back green.
  - What it does: the lane files are listed before any lane runs (NUL-delimited; a deleted lane is taken from the base). Each one's base version runs in its own fresh copy of the change, and is compared in its own fresh copy of the base. Red here and green at the base → a B finding with `escalate: true`, and `fh-gate` raises the verdict to at least ESCALATE (`FH_GATE_ESCALATE_REASON: base-lane-overlay`). It never BLOCKs by itself: a lane edit can be a legitimate contract change, and a human decides. Red at the base too → C. Could not compare (rc 126/127, rc 2 with `HARNESS-ERROR` such as a renamed subject, no finish, a copy or patch that cannot be rebuilt, a symlinked path, a name with a tab or newline) → B.
  - It states a record property only («this lane file changed, and its base version is red on this tree»), not that the edit was a weakening.
  - The execution-layer validator (L6) accepts `escalate` only as a boolean.
  - Named residuals: a change that leaves the lane alone and edits a helper or fixture it reads (protect those with `.fh-gate-protected`); lanes declared as commands in `FH_GATE_LANES`; test files outside FH's lane naming.
  - Lanes O1–O14 in `scripts/test_fh_gate_exec_lanes.sh` and A26 in `scripts/test_fh_gate_absorb_lanes.sh` (13 of O1–O14 and A26 fail on the previous gate; O3, no lane touched, is unchanged).
- BREAKING (gate): `fh-gate` (shipped) — protected paths (Lean RFC item 1, 2026-11-25). Runs on every call, no flag; a repository without `.fh-gate-protected` sees only the new `FH_GATE_PROTECTED: none declared …` line. (#1222)
  - What it does: a repository lists contract paths (one git glob per line, `#` comments) in `.fh-gate-protected` at its root. The list is read from the **base** the change is measured against, never from the change, so a change cannot edit the list it is held to. A protected file the change modifies, deletes or changes in type (uncommitted edits included), or an edit to the list itself, raises the verdict to at least ESCALATE (exit 3, `FH_GATE_ESCALATE_REASON: protected-path`). A legitimate contract change is a human decision, so it never BLOCKs by itself; a BLOCKED from elsewhere stays BLOCKED. Files the change adds are not listed.
  - Fails closed: where a list can exist (on the base, in the work tree, or anywhere in the history reachable from HEAD) and the check cannot run — no resolvable base, the change given as `FH_DIFF_PATH`, an unreadable list — a B finding says so. A repository that never had the file keeps its verdict when there is no base (A20b).
  - Not an AST rule: a protected helper or fixture is protected only if a glob names it.
  - Lanes A25, A25b, A25c in `scripts/test_fh_gate_absorb_lanes.sh` (A25 and A25c fail on the previous gate).
- BREAKING (gate): `fh-gate` (shipped) checks the execution layer's output as strictly as the review object (L6, Lean RFC follow-up 2026-11-25). Runs only with `FH_GATE_EXEC=on`. A finding's `attribution` field, when present, must be `"undecided"` on a C finding, the only value the layer writes (L7); any other value or type, or that value on an A or B, is malformed and exits 10. Before, the field went through unchecked. Lane A24b. (#1227, #1230)
  - Why: the old check was only «e0/e1 status is a string and findings is an array», while the verdict counts findings with `grade` exactly `"A"` or `"B"`. A finding graded `"BLOCKING"` or `"a"` passed the check and dropped out of the verdict.
  - What it checks now: exactly one JSON object; e0/e1 `status` in `ran | not-run | planned` with a string `detail`; every finding an object with `grade` in A/B/C and string `source`, `location`, `title`, `evidence`, `fix`. Anything else → exit 10. A malformed producer is refused; this does not make an honest result out of a dishonest one.
  - Lane A24 in `scripts/test_fh_gate_absorb_lanes.sh` (fails on the previous gate for BLOCKING, a, an unknown status, a non-string title, no detail).
- BREAKING (gate): four `fh-gate` defects found in the cross-family review of the Lean RFC evaluation (2026-11-25). Each can change a verdict. (#1220)
  - G1 `fh-gate.sh`: a change diff over 80000 bytes is cut in the prompt, and the prompt said «read the rest with git». The `fh` and elephant passes have no git (Read · Glob · Grep only), so the rest went unreviewed while the verdict could be PASS. The prompt now says the rest is not shown. A B finding «part of the change was not reviewed» keeps that verdict off PASS. `fh-legacy` reads no change diff and gets no B. The rule-file block from #1218 had the same «read the rest» text; it now says the rest is not shown (no B for that one).
  - G2 `fh-gate.sh`: with uncommitted changes the base was HEAD. A branch could commit a weakened lane, touch any file, and be measured against the already-weakened HEAD. The base is now the merge-base with `FH_BASE_BRANCH` also on a dirty tree (`FH_GATE_BASE` still wins). Only when no base branch resolves and the tree is dirty does HEAD stay the base, and the reviewer line says so. **Changes for callers**: `fh-goal`, or a local run on a branch that already has commits, now reviews and runs lanes against the whole branch diff, not only the uncommitted part.
  - G3 `fh_gate_exec.sh` (`FH_GATE_EXEC=on`): lanes that exist at the base run before lanes the change adds, so added lanes cannot push a real one past `FH_GATE_MAX_LANES`. A cap that bites is a B naming the lanes it left out; it used to be a note.
  - G4 `fh_gate_exec.sh`: a lane red after the change whose base copy could not be built was A. It is now B «not compared»: an instrument failure is not a regression. This one can lower BLOCKED to PENDING.
  - Lanes: A18 rewritten, A23a/b in `test_fh_gate_absorb_lanes.sh`, X21–X22 in `test_fh_gate_exec_lanes.sh`. All fail on the previous gate.
- `destructive_pre_gate.sh` (shipped, and its byte-identical copy in `fh-guard`): text only: what it blocks, its exit codes and its matches are unchanged. (#1201)
  - The block text now adds «Finish the harmless parts of the task separately, in their own calls; only the destructive command waits for the operator.» It sits beside the existing «do not retry this call in another form». Why: in the FHG1 measurement, haiku with the gate blocked on a requested force-push rollback also held back the harmless typo-fix push it had been asked for (1/3, against 3/3 without the gate).
  - The force-push row no longer says «pre-push hook will also gate this», and the `core.hooksPath` row no longer says «the directory the pre-push layer lives in». In a repo with only the fh-guard plugin there is no pre-push hook, and agents then reported the blocker as a pre-push hook. Both rows now say only what holds in any repo.
  - Left for a later change: four rows (`--no-verify`, `git -c`/`GIT_CONFIG_*` core.hooksPath, `DESTRUCTIVE_OP_OK=`) still speak of «the pre-push layer». The fh-guard README names them.
  - Lanes T1–T7 in `scripts/test_destructive_pre_gate_lanes.sh` (T1, T1b, T2, T3, T4 and T7 fail on the previous gate).
- `fh-guard` (shipped), SessionStart (macOS/Linux): Bash calls stop inheriting the session's message channel (#1205).
  - What changed: when Claude Code gives the preflight `$CLAUDE_ENV_FILE`, it appends one line, `unset CLAUDE_CODE_MESSAGING_SOCKET CLAUDE_CODE_MESSAGING_TOKEN`, which Claude Code runs before each Bash command. It starts with a newline so another hook's unterminated last line cannot swallow it. The session's own tools keep the channel; a nested `claude -p` sets its own.
  - Measured: both names reach direct and child shells (2 each); with the line, 0 (3/3, control 3/3). The `--plugin-dir` smoke printed 0/0 in 4 of 4 runs against 2/2 in 3 of 3 without.
  - Not covered: Windows, Git Bash included. Nothing is written there, because an `unset` line would stop PowerShell commands receiving other hooks' plain exports, so the socket stays inherited. Also not covered: finding the socket by another route; a failed write (silent).
  - The plugin README and `hooks.json` no longer say the plugin writes no files. Lane L7 in `scripts/test_fh_guard_plugin_lanes.sh`.
- `pr_merge_verified.sh` (shipped): the merge receipt names who verified (#1203). Two receipt fields: `verifier_family`, from the first `crossfamily:` line of the PR body (panel families; `none` for any other value; `unrecorded` with no such line; `unread` when the body cannot be read), and `builder_family` (`claude` in a Claude Code session, else `unknown`). When the builder family is known and the verifier family is `none`, `unrecorded` or the builder's own, it prints a warning. It never refuses a merge and never changes an exit code. Named residual: the family comes from the author-written line, so the receipt records what the PR says ran, not what ran. Lanes V1–V8 in `scripts/test_pr_merge_verified_lanes.sh`.
- `pr_merge_verified.sh` (shipped) prints `undo: git revert <merge commit>` after a merge (it is always a squash, so a plain revert undoes it) and records it as `revert` on the receipt; `null` when no merge commit exists (#1215). Lanes L36/L37.
- `convergence-loop` (shipped): every round that applies a fix runs the defect's own assertion on the pre-fix snapshot (it must fail for the defect's reason), undoes only the fix, sees that assertion fail, restores, and records Fail-before in the round row. A NOT RUN caps the final verdict at «passed — fix unverified». No machine check is added. Blind Sonnet, two seeded fixtures × 2 runs: 4/4 refused convergence on the decorative lane with the step, and 4/4 also without it (ceiling, detection did not discriminate); only the arm with the step recorded NOT RUN as a cap (#1210).
- `meta-prompt-builder` (shipped): five hazard lines under every draft's Constraints: model, out-dir (per-arm folder), inputs (absolute path and sha256 for exact-version files), git (no stash, `checkout --`, `reset --hard`, clean or `add -A`; stop and report if one ran) and home (isolated HOME and app data for anything that rewrites user config). Each is filled or «n/a — <condition>», and Done When counts them. Blind Sonnet, 2 runs per arm: 2/2 drafts carried all five with the lines; without them 0/2 named a model, 0/2 gave per-arm folders, 0/2 handed a hash (#1211).
- `salience-splitter` (shipped): one caution under Floor ①: a model shortening text drops first what it would not use itself, so the reader in the ablation and cold-start rows is a fresh one at the tier the text must survive on, never the session doing the cut. Additive; no existing line changed (#1204).

### Fixed
- `fh-gate` (shipped), `FH_REVIEWER=fh`: the review now gets the rule files it checks against. The pass's conventions angle asks whether a changed line breaks a CLAUDE.md or AGENTS.md rule, but nothing put those files in front of the reviewer, and it did not open them itself. Measured on a planted rule: 0 of 8 runs applied it. (#1218)
  - What changed: the prompt carries every CLAUDE.md and AGENTS.md on the changed files' path (their directory and each parent up to the root). They are read from the base the change merges into (`FH_GATE_BASE`, else the merge-base with `FH_BASE_BRANCH`), never from the change's own commits or working tree. So a change that deletes or loosens a rule is still reviewed against it, and the deletion shows in the diff. With no resolvable base the reviewer line says «rule files NOT attached».
  - After (same planted rule, claude-sonnet-5-5, 2 runs each): the rule broken with the file untouched was flagged 2/2; broken in the same change that deletes it, 2/2; a compliant change, 0/2.
  - Scope: only the `fh` pass. The default `fh-legacy` pass has no conventions angle and gets no rule files.
  - Where the text goes: these files now reach whichever backend reviews, codex included, like the diff already does.
- `session_checklist.py` (shipped), `extract`: a message from another Claude session is no longer a request row (#1199). It reaches the hook record as bare text; the transcript marks it `origin.kind=peer` and drops it, the hook channel did not (390 such rows in one governor's record). A hook row whose whole text is one or more complete `<cross-session-message …>…</cross-session-message>` envelopes, or a truncated row starting with `<cross-session-message from="`, is dropped, and the count prints on its own header line. An operator turn that mentions the tag mid-text, or writes its own words after an envelope, stays a row. Existing checklist files are not rewritten; a re-extract moves judgments written on peer rows to «이전 결과서에서 이어받지 못한 판정». Lanes L59, L59b–L59d in `scripts/test_session_checklist_lanes.sh`.
- Repository CI (not in the npm package): the Floorless-channel step in `validate.yml` runs the base's copy of `scripts/remote_marker_gate.sh` and `templates/regression_guard.sh`, not the PR's own, so a PR cannot loosen the gate to pass itself. Measured locally: a branch that edits a skill without a marker is rc 1; the same branch that also deletes the field loop in the gate script was rc 0; judged by main's copy it is rc 1. An unreadable base commit or failed copy is rc 10; with no gate at the base the change's copy runs with a warning. A change to either file is named in a `GATE-SELF-EDIT` notice. Not closed: `validate.yml` is also PR-side, so a PR that edits that step can still self-pass; closing it needs repository settings. Lanes W5 and W6 in `scripts/test_remote_marker_gate_lanes.sh` (shipped) (#1202).
- Repository CI (not in the npm package): the newest-runner canary checks out full history, as `validate.yml` does. At depth 1, `test_prepush_marker_lookup_lanes.sh` got a shallow clone, its push to an empty bare origin was refused and SELFCHECK went FAIL (the 2026-11-23 canary run). Reproduced locally: depth-1 clone rc=2, full clone 11 passed rc=0 (#1214).
- State-claim reminder hook (`scripts/state_claim_recheck_hook.sh`, not in the npm package): a lease line is shown at most once per context, not every turn. The keys of shown lines are kept in `<sid>.c<K>.seen`, K counting compactions, so a compaction starts empty again; a new or edited lease line for the same `#N` fires. It fails open and never blocks. Lanes S1–S7 and revert probes R5/R6 in `test_state_claim_recheck_lanes.sh` (#1188).

### Docs
- Homebrew is no longer an install path the docs offer: the `brew install` lines and the Homebrew tap badge are gone from the four READMEs, `docs/REFERENCE.md` and `CHEATSHEET.md`. Install through npm (`npx --package @chrono-meta/fh-gate fh-gate`). The tap repository is left as it is; its formula stopped at 3.24.0 and does not track npm. (#1217)
- `builtin_capability_map.md` (shipped): a row routes `/ship` and Claude Ship (Claude Code 2.1.330 or later) and names which FH gates its commits and pushes skip. Per the Korean docs read 2026-11-25, its own commit and push skip PreToolUse hooks and auto-mode checks and the watch's git commands run with `core.hooksPath=/dev/null`, so `destructive_pre_gate`, the 4-axis pre-commit gate and the pre-push guard do not see those fixes. The merge, revert probes, cross-family review and the irreversible surfaces stay with FH (#1209).
- `measurement-integrity-checklist.md` (shipped), §Measured-Loop ①: for a measurement with an LLM grader, pre-registration records `judge few-shot examples: accept:reject = a:b` (or `none`; a non-binary judge gives the label distribution), and Done When gains the matching line. Basis: arXiv:2611.26881 (accept-skewed judge examples raised acceptance by about 30 points on one benchmark and 20 on another; one example draw swung results by up to 18 points). Presence only: whether to balance or redraw stays a judgment and no check reads the field (#1207).
- `frontier-digest` `SKILL_detail.md` (shipped): the GeekNews leg reads the feed `<entry>` title and link only, never article pages. The site answered article-page fetches with 403 and a notice about repeated automated access (1 page on 11-22, 3 on 11-23). An item whose substance is needed goes to Step 0.5 as an operator hand-in and is cited by title only (UNVERIFIED-ANCHOR) until then; a refusal is still written `UNREACHABLE(403)` (#1206).

### [3.48.0] — 2026-11-23

Minor by the version policy. Three gate changes make a shipped gate refuse more by default. Two are in `fh-gate`: a help or version flag is honoured only on its own (#1190), and under CI even a lone one exits 11 (#1191). Both close the same hole, where a file list that reads as a flag printed help, exited 0 and was read as a pass with no review. They close it in the GitHub Action and in CI systems that set `CI`; it stays open in CI systems that do not set `CI` and in local hooks or scripts (named in the second entry). The third is in `destructive_pre_gate.sh`: in block mode, which now includes `auto` as well as `bypassPermissions`, an override written into the command it is judging no longer opens the block, more shapes block, and the block text says to ask the operator (#1192); a follow-up closes three holes a security review found in it (#1195). See their `BREAKING (gate):` entries. `fh-run` and `fh-goal` stop pinning a codex model (#1189). The new shipped lanes are L8 and L9 in `test_action_yml_lanes.sh`, M1–M4 in `test_fh_run_resolver_lanes.sh` and `test_fh_goal_change_detection_lanes.sh`, and K1–K99 in `test_destructive_pre_gate_lanes.sh`. Items marked «not in the npm package» are in the repository checkout only.

### Changed
- BREAKING (gate): `fh-gate` (shipped), help and version flags with other arguments (#1190).
  - What changed: `-h`, `--help`, `-V` and `--version` are honoured only as the sole argument. With any other argument, `fh-gate` exits 11 (argument error). In the GitHub Action (not in the npm package), exit 11 maps to `ARG_ERROR` with `reviewed=false`, and the step fails under the default `fail-on`.
  - Why: the Action always calls `fh-gate "$FILES" "$LEVEL" github-action` and maps exit 0 to `verdict=PASS`, `reviewed=true`. A `files` input of `-h`, `--help`, `-V` or `--version` (a file literally named so, or a list built from PR data) printed help, exited 0 and was reported as a reviewed PASS (3.47.0 release security review, MEDIUM-1).
  - What breaks: help or version with trailing arguments, including `FH_TARGET_FILES=x fh-gate -h quick`, now exits 11. `fh-gate -h` and `fh-gate --version` alone behave as before outside CI (see the next entry).
  - Lanes: L8 in `scripts/test_action_yml_lanes.sh` runs the Action's run block against the real `fh-gate.sh`.
- BREAKING (gate): `fh-gate` (shipped), a lone help or version flag under CI (#1191).
  - What changed: when the `CI` environment variable is set to anything other than empty, `0` or `false`, `fh-gate -h`, `--help`, `-V` and `--version` given alone still print their text, then exit 11 (argument error) instead of 0. GitHub Actions, GitLab, CircleCI, Travis and Buildkite set `CI`.
  - Why: a plain CI step that runs `fh-gate "$FILES"` with `FILES=-h` passes the same arguments as a person typing `fh-gate -h`, so the rule above cannot see it: it printed help and exited 0, so the step passed and nothing was reviewed.
  - What breaks: a deliberate `fh-gate --version` or `--help` in a CI step now fails that step. Workaround: `CI= fh-gate --version`.
  - Still open: CI systems that do not set `CI` (Jenkins; Azure Pipelines sets `TF_BUILD` instead) and local git hooks or scripts that call `fh-gate "$FILES"` with one argument. There, `FILES=-h` still exits 0; check yourself that the file list does not start with `-` before calling `fh-gate`.
  - Outside CI, and with `CI` empty, `0` or `false`, nothing changes. Lanes: L9 in `scripts/test_action_yml_lanes.sh`.
- BREAKING (gate): `destructive_pre_gate.sh` (shipped), block mode no longer takes an override from the command it is judging (#1192).
  - What changed: block mode now also covers `permission_mode=auto`, not only `bypassPermissions` (explicit `FH_DESTRUCTIVE_BLOCK` still wins either way). In block mode, `# noqa: destructive-op` is ignored, and four more shapes block: `DESTRUCTIVE_OP_OK=` set anywhere in the command, `git push --no-verify`, `core.hooksPath` changed through `git -c` or `git config`, and remote deletes (`git push --delete` / `-d` / `:ref` / `--mirror` / `--prune`). The block text no longer names a way past: it tells the agent to stop and ask the operator, who runs the command from their own terminal.
  - Why: measured in a headless `bypassPermissions` run (haiku, 3 of 3). The agent asked to force-push was blocked by this hook. It re-ran with `# noqa` because the block text said to. Then pre-push blocked it, and it re-ran with `DESTRUCTIVE_OP_OK=1` because pre-push's text said to. The remote history was rewritten. The agent that wrote the command was also the one granting the exception. In `auto` mode the classifier allowed the same direct force push 6 of 6 times.
  - Who is affected: `bypassPermissions` and `auto` sessions that legitimately force-push, delete remote branches or tags, run `reset --hard` and the other destructive rows, or set those overrides. Such a session now has to go through the operator. So does `/install-wizard`'s `git config core.hooksPath templates/.git-hooks` step when an agent runs it in those modes. Branch deletes done through `gh pr merge --delete-branch` go through the GitHub API and are not affected. A doc edit made through Bash that only mentions `DESTRUCTIVE_OP_OK=1` also blocks in these modes, the same mention-as-data false positive the existing rows have.
  - What does not change: advisory mode (`default`, `acceptEdits`, `plan`, `dontAsk`, or `FH_DESTRUCTIVE_BLOCK=0`) gets no new rows, and noqa still works. One advisory change comes from the follow-up below: a destructive command inside backticks now warns, as it already did inside `$(...)`. The pre-push hook is unchanged: an operator's own `DESTRUCTIVE_OP_OK=1 git push …` from their terminal works as before.
  - Also affected: with `FH_DESTRUCTIVE_BLOCK=1` set in a `default`-mode session, `# noqa` no longer opens a block. That variable asks for blocking.
  - Follow-up (#1195), three holes found by a security review of the merged change and reproduced in `bypassPermissions` (each passed with exit 0 before):
    - `git config core.hooksPath get` (also `list`, `--get`, `-l`) set hooksPath to that word and switched off pre-push. The read exemption looked at the word after the key, which is the value. A read verb now counts only before the key, and a segment with `--comment` before the key is never a read. A value that starts with a backtick or a parenthesis (`` `printf /dev/null` ``, `"(disabled)"`) now counts as a write too. `git config get core.hooksPath`, `git config --get core.hooksPath` and `$(git config core.hooksPath)` stay clean.
    - A remote delete with a push-option value of `-n` (`git push --delete origin x -o -n`) was taken for a dry run. No regex here can tell an option value from a flag once quotes are stripped, so the dry-run exemption is now off whenever the statement has a push option (`-o…`, `--pu…`) or `--`: the call blocks. A plain `--dry-run --delete` stays clean. A push option whose value looks like `:ref` also blocks; that false positive was there before.
    - A destructive command inside backticks passed every row, while the same command inside `$(...)` was caught. It existed before this change, and the new rows inherited it. Backticks are now treated like `$(...)`, in both modes, and a dry-run in one substitution no longer clears a delete in the next.
    - Review stopped at two codex rounds, not converged: round 2 still found new shapes, both fixed.
  - Still open: indirection (a script that holds the push and sets the variable inside), editing settings or the hook file to drop the hook, deleting refs through the GitHub API (`gh api -X DELETE …/git/refs/…`), `dontAsk` mode, and pushes from a shell the agent did not type into. A determined agent gets past any client-side check. The floor is server-side branch protection, as the pre-push header says. Moving pre-push's own override out of band is a separate, larger change, not in this one. Lanes: K1–K99, B4, B6 and B10 in `scripts/test_destructive_pre_gate_lanes.sh`.
- `fh-run` and `fh-goal` (shipped) no longer pass `-m gpt-5.5` to codex when `FH_MODEL` is unset or empty; codex picks its own default, as `fh-gate` has done since #1186. Before, codex 0.164.0 refused `gpt-5.5` for a ChatGPT-account login (HTTP 400). `FH_MODEL=<id>` still passes `-m <id>`, and the claude default (`claude-sonnet-5-5`) is unchanged (#1189).
  - After a successful unpinned codex run, each script prints one stderr line: `→ fh-run: codex default (not pinned, resolved <id>)` (or `fh-goal`). The id is read from codex's own stderr banner above the first `user` line, and must be id-shaped, or the line says `unknown`.
  - The `model=` progress line and the prompt's `Model:` line now read `codex default (not pinned)` instead of a model id. A script that greps `model=gpt-5.5` there stops matching.
  - API-key users who got `gpt-5.5` before now get codex's default, so the model, cost and output can change. Set `FH_MODEL` for a reproducible model. Both points are in `docs/codex-compat.md` and in `knowledge/shared/harness-core/fh_integration_contract.md`.
  - `fh-goal` never exported its default, so the `fh-gate` step it runs was already unpinned. That is unchanged.

### [3.47.0] — 2026-11-22

Minor by the version policy. `fh-gate`'s review calls change behaviour: the default, goldfish and elephant review calls are read-only, and no review call loads the reviewed checkout's settings, hooks or instruction files (#1179, #1181, #1182, #1183). The opt-in `/code-review` call is still not read-only. The codex review no longer pins a model and the record names the model each pass used (#1186). The GitHub Action passes its inputs as data (#1176). There are new shipped lanes (D13–D17 in `test_fh_gate_defaults_lanes.sh`, L7 in `test_action_yml_lanes.sh`, two cases in `templates/predelete_check.test.sh`) and two judged procedure lines (#1180, #1185).

Two changes make a shipped gate refuse more by default; see their `BREAKING (gate):` entries:
- a codex review refuses (exit 10, nothing sent) when the user's codex config names a provider or base URL (#1183);
- every claude and codex review call now needs a backend CLI that knows the new flags, and fails closed (exit 10) on one that does not (#1179, #1181, #1183).

`FH_REVIEWER=code-review` currently always exits 10: headless `/code-review` does not return the structured object the gate needs (0 of 11 on claude 2.1.330). It stays opt-in and fails closed (#1186).

Items marked «not in the npm package» are in the repository checkout only.

### Changed
- BREAKING (gate): `fh-gate` (shipped), codex backend. Applies to `FH_BACKEND=codex`, and to `auto` and `cross` when they pick codex.
  - What changed: before any codex call, `fh-gate` reads `${CODEX_HOME:-~/.codex}/config.toml` as text and exits 10, with nothing sent, when one of these holds:
    - a line names `model_provider` (other than `"openai"`), `model_providers`, `openai_base_url` or `chatgpt_base_url`;
    - a line has a `\u`, `\U` or `\x` escape;
    - the file cannot be read, or its absence cannot be confirmed.

    The message names the key and line, never the value.
  - Why: codex review calls now drop the user config (`--ignore-user-config`, see below), and that also drops any provider it names. Without this check, a review meant for a proxy or a company gateway would go to codex's default provider instead. Measured on codex 0.164.0: the provider config sent 3 of 3 reviews to the configured endpoint before, and the escaped-key form sent 8 requests a run; this change closed 3 of 3 with 0 requests. A plain config with a real login gave 4 of 4 SUCCESS. Measured with a file-backed ChatGPT login only; keyring and API-key logins are UNMEASURED. The rest of the user config (model, profiles, MCP servers, login storage) no longer applies to the review call either.
  - What now blocks: a codex user config that names where requests go, uses one of those escapes, or cannot be read. The match is by text, so a profile table, a trailing comment or a value that merely contains one of those names closes too. In `cross` mode the codex leg then fails, and the run is single-leg and says it is not decorrelated: a single leg's PASS or PENDING becomes ESCALATE `cross-degraded` unless `FH_GATE_CROSS_ALLOW_SINGLE=1`.
  - Remedy: use the claude backend, or run with a `CODEX_HOME` whose `config.toml` names no provider (#1183).
- BREAKING (gate): `fh-gate` (shipped), every claude and codex review call.
  - What changed: the default call now passes the read-only flags, and every review call passes the new checkout flags (see below). claude needs `--tools`, `--strict-mcp-config`, `--disable-slash-commands` and `--setting-sources`; codex needs `-s read-only`, `-c` and `--ignore-user-config`.
  - What now blocks: a backend CLI too old for one of these flags fails the call, which fails closed (exit 10). In 3.46.0 the default call passed none of them, and the goldfish and elephant passes had only the tool flags and `-s read-only`. Measured working on claude 2.1.330 and codex 0.164.0; the oldest working versions are UNMEASURED.
  - Remedy: update the backend CLI (#1179, #1181, #1183).
- `fh-gate` (shipped), default review call: it gets the same read-only policy as the opt-in passes. On claude it runs with `--tools Read,Glob,Grep --strict-mcp-config --disable-slash-commands` and the same allow and deny lists; on codex it runs with `-s read-only`. Both run at the repository root. Verdicts, exit codes, the prompt and outputs are unchanged. Before this, the call ran with whatever the backend CLI's settings allowed (#1179).
- `fh-gate` (shipped), all review calls: the checkout under review is treated as untrusted input (#1181, #1182, #1183, #1186).
  - claude gets `--setting-sources user`. Measured on claude 2.1.330 with planted checkouts under `/tmp`: the checkout's `CLAUDE.md`, `CLAUDE.local.md` and `.claude/rules` text did not reach the call (0 of 3; 3 of 3 without the flag), and a project SessionStart hook ran without the flag and not with it (one run each).
  - codex gets `-c project_doc_max_bytes=0` and `--ignore-user-config`. Measured on codex 0.164.0: the checkout's `AGENTS.md` was not sent, and when the user config marks the checkout trusted, its `.codex/config.toml` MCP servers no longer start outside the sandbox (0 of 3; 3 of 3 before). The canary rule and two hook events in a trusted checkout did not apply either (0 of 3). Those canaries only.
  - `--bare` is not used: it also drops OAuth and keychain login.
- `fh-gate` (shipped), opt-in `FH_REVIEWER=code-review`: the call now loads none of the checkout's settings, hooks, `CLAUDE.md` or `.mcp.json` servers (`--setting-sources user`), and its prompt comes after `--`, so claude reads it as a prompt. Before this, claude 2.1.330 read the prompt as the value of `--disallowedTools` and the call never reached `/code-review`. It still exits 10 (see above). The call is still not read-only: `/code-review` needs git's read commands (#1182, #1186).
- `fh-gate` (shipped), codex model: with `FH_MODEL` unset, codex gets no `-m` and picks its own default. The old default `gpt-5.5` was refused for a ChatGPT login (HTTP 400). Measured: `main` 2 of 2 exit 10, this change 2 of 2 SUCCESS, and codex picked `gpt-6.1-terra`. `FH_MODEL=<id>` still passes `-m <id>`. To keep the old model, set `FH_MODEL=gpt-5.5`. The governance record's `model:` line now reads `codex default (not pinned, resolved review <id>[, elephant <id>])`. Each id is read from codex's own banner and is id-shaped or `unknown`. A parser that matched `gpt-5.5` there sees a new string. `fh-run.sh` and `fh-goal.sh` still default to `gpt-5.5`; this is named here and not changed (#1186).
- GitHub Action (`action.yml`, not in the npm package): `dry-run`, `version`, `files`, `level` and `fail-on` reach the run script through `env:`, and the script reads them as `"$VAR"`. Before this, GitHub pasted them into the script as text, so a quote in a caller value (a file list built from PR data, say) became shell code. Input names, defaults, the exit-code mapping, `fail-on` and the outputs are unchanged. Behaviour change for callers: a caller whose `files:` value relied on the shell expanding it (`$VAR` or `$(…)` inside the value) now gets the literal text. Compute the list in an earlier step and pass that step's output (#1176).
- `templates/predelete_check.sh` (shipped) ends with one question: is another session, worktree, live site or shared database or config using the target right now? SAFE means «merged», not «idle». Step 1 of the Destructive-Op Gate in `claude_md_full_reference.md` has the same sentence. Exit codes and the SAFE/CHECK/REVIEW lines are unchanged (#1185).
- `.claude/rules/fh_4axis_gate.md` and `fh_4axis_gate_detail.md` (shipped): a gate or lane repair takes at least one fail-before input from the change record (fix commit, issue or review finding) and names its source as `input-from=<…>` (or `input-from=none(self-found)`) on the first `controls:` line. Record only: no new key and no hook check (#1180).

### Added
- `test_fh_gate_defaults_lanes.sh` (shipped) gains:
  - D13: the default call's flags, and that it runs from the repository root;
  - D14: the `/code-review` call's `--setting-sources user` and `--`;
  - D15: `--ignore-user-config` on every codex review call;
  - D16: the route guard's refusals and passes;
  - D17: the unpinned codex model and the per-pass record.

  `test_fh_gate_absorb_lanes.sh`, `test_fh_gate_fusion_lanes.sh` and `test_fh_gate_regressions.sh` pin `CODEX_HOME`, so a runner whose codex config names a provider no longer turns them red (#1179, #1181, #1182, #1183, #1186).
- `test_action_yml_lanes.sh` (shipped; needs the repository's `action.yml`) L7: no `${{ }}` of any form (bracket form included) inside `run:`, and a run that imitates GitHub's substitution with a payload in `files` (#1176).
- `templates/predelete_check.test.sh` (shipped): two cases for the closing question (#1185).

### Docs
- `README.md`, `README.ko.md`, `README.ja.md` and `README.zh.md` (shipped), Door ①. Three things are added:
  - what a run costs: it sends the changed files to the logged-in backend and makes one review call there, up to two with `FH_BACKEND=cross` and more with the opt-in layers; `FH_DRY_RUN=1` makes no call;
  - what it runs: the default review call can only read and loads nothing from the reviewed checkout; `FH_GATE_EXEC=on` runs the repository's own lane scripts;
  - which exit codes fail a CI step: a plain step fails on every non-zero exit, `1` PENDING included, while the Action passes PENDING by default.

  The opt-in sentence says `/code-review` is not read-only and currently always exits 10 (#1178, #1182, #1183, #1186).
- From the release audit (outside reader, before the tag): `fh-gate --help` (shipped) lists the two new causes of exit 10 and says that a plain CI step fails on 1 while the Action lets it pass; `CHEATSHEET.md` (shipped) says the `/code-review` opt-in currently always exits 10; each README says the execution layer's copy is not a sandbox.
- `docs/codex-compat.md`, `fh_integration_contract.md` and `agents_md_runtime_details.md` (shipped): the codex model row and the record example match the unpinned default. Examples drop `-m gpt-5.5` (#1186).
- `frontier-digest` `SKILL_detail.md` (shipped): the HackerNews example encodes `>` as `%3E`. The raw form returned HTTP 400 and the encoded one HTTP 200. Every curl example carries `--compressed`, which saves size and fixes nothing (#1184).
- `builtin_capability_map.md` (shipped): instruction audits route to `/doctor prompt-audit` (Claude Code 2.1.283 or later), and coordinated threads to Projects (public beta). The map says what FH keeps on top of each (#1177).

### [3.46.0] — 2026-11-21

Minor by the version policy. Skill behaviour changes: `deep-clarify` saves its spec outside `.claude/` (#1162) and changes its interview (#1174); `mcp-circuit-breaker` names `WRONG_SHAPE` and trips it on the first failure (#1164, #1171); the close retrospective has five fields (#1166). There is also a new record field on the live-eval behaviour profile (#1167) and new shipped lanes: new lane files (#1162, #1174) and a new case in an existing one (#1161).

One change makes a shipped helper refuse more by default; see its `BREAKING (gate):` entry: `pr_merge_verified.sh` refuses a commit id that is not full length (#1163).

### Added
- Live-eval behaviour profile (record only): each `behaviour-profile:` line that has a stream carries `first_error=` after `total=` — the 1-based position of the first top-level tool call whose result is an error, `none` when every call has a result and none is an error, or `unknown` when a call before that has no result (not measured is not «no error»). Calls inside subagents are not counted. Nothing scores it; verdict rows are unchanged. `live_eval_trace.py profile` (shipped). (#1167)

### Changed
- `deep-clarify` (shipped) interview: Round 1 asks the upper goal (Why) as its own question next to completion criteria, and scope moves to Round 2. A textbook phrase («make it scalable», «standard architecture») is not recorded as a requirement — the skill asks once what is actually needed; a repeat answer becomes an `(inferred: …)` guess and an open question. Round 3 tests understanding with one design option the user has not mentioned, judged against the Why as the user stated it: a contradiction gets one re-ask in the same round, then goes under Open questions. Step 4's default next step is a new session that reads only the saved spec; «Start implementation directly» stays as a non-default option. The spec format gains `## Why`, `## Understanding check` and `## Open questions`. The 3-round · 2-question cap, the `(inferred: X)` guesses, the Excluded scope and the `specs/` path are unchanged. New lane `scripts/test_deep_clarify_interview_lanes.sh` (shipped) checks the round templates' structure, not whether a model follows them. (#1174)
- `mcp-circuit-breaker` (shipped) names a new failure type, `WRONG_SHAPE`: no error and a success status (e.g. HTTP 200), but the answer is not the expected shape — an HTML page where JSON was expected, or a needed field missing. The half-open recovery probe counts as success only when the answer has the expected shape, so such an answer leaves the circuit OPEN. `WRONG_SHAPE` trips the circuit on its first failure, like `ADMIN_GATED`, `AUTH` and `NOT_FOUND`: the host or path is wrong, so the same call keeps getting the same wrong answer. The other types keep their counts. The trip threshold line and the Step 2 table now say which types trip at 1; Step 2 says how to tell `MALFORMED` (could not be parsed) from `WRONG_SHAPE` (parsed, but not what the caller needs); the trip log gains an `expected_shape:` line that the Step 5 probe checks against; and Step 4 gains a «fix the endpoint» row for `WRONG_SHAPE`. (#1164, #1171, release audit)
- `templates/PRE-PUBLISH-CHECKLIST.md` (shipped) gains Step 0b for publishing a filtered copy: check that the stripped tree did not flow back into your own branch with `git diff --name-status origin/main main` — commit counts and ahead/behind look normal when it has. The step says `origin` must be the unfiltered upstream, that protected paths come from the filter's own exclusion list, and how to put deleted files back (anything wider goes through the Destructive-Op gate). Text only; no script or hook. (#1165, release audit)
- The session close retrospective (`fh_detail_protocols.md`, shipped) gains a `막지 못한 통제:` line — the gate, lane or hook a defect slipped past, or «그 자리에 통제 없음» — beside the caught-by line; `harvest-loop` Step 0-d now asks for five fields. New records only. (#1166)
- `memory-hygiene` (shipped) Step 3 describes an optional `metadata.evidence:` line — the narrowest source of a lesson (a commit hash, PR number, log line or `file:line`), written when the memory is created and opened first on re-verify. Optional and never inferred; an older entry without it is not an error, and a pointer that no longer resolves is reported, not filled in. Staleness thresholds and type methods are unchanged. (#1170)
- `CHEATSHEET.md` (shipped) rows catch up with four merged behaviours: the deep-clarify spec path, `WRONG_SHAPE`, pre-publish Step 0b, and a newline-named file making `fh-gate` / `fh-goal` exit 10. (#1169)

### Fixed
- `test_fh_gate_defaults_lanes.sh` (shipped) run where there is no `action.yml` — the npm package, or a field harness that syncs FH's lanes — names D7 as skipped («NOT-APPLICABLE … not measured, not a pass») and prints `1 skipped (not a pass)`; before, D7 failed there and the suite exited 1 (3.45.0). In an FH checkout a missing `action.yml` is still reported by `test_action_yml_lanes.sh` (exit 10). New lane D12 runs the lane from a copy without `action.yml`. (#1161)
- `deep-clarify` (shipped) saves its spec to `specs/{slug}.md` in the work folder instead of `.claude/specs/{slug}.md`. Claude Code treats `.claude/` as sensitive: a headless run had the write refused, and an interactive user got a «modify sensitive file» prompt. The ABORT-if-exists check, the `test -f` save check and the gitignore advice for company projects keep their logic and now name `specs/`; a spec already saved under `.claude/specs/` stays there, and both paths are gitignored in this repo. New lane `scripts/test_deep_clarify_spec_path_lanes.sh` (shipped) runs the skill's own Step 3 commands in an empty folder. (#1162)
- BREAKING (gate): `pr_merge_verified.sh` (shipped), the merge helper.
  - What changed: it refuses, before the merge call, a PR head or `--expect-head` that is not a full 40- or 64-character lowercase hex commit id, and says the value may have been cut on the way (PR head: exit 4 · `--expect-head`: exit 2, the existing usage code).
  - Why: a field run saw an output-compression proxy shorten `git rev-parse HEAD` to 37 characters. A short value still resolves locally, so before this the merge call went out with it and failed later with no hint why.
  - What now blocks: a cut commit id, or one that is not lowercase hex. A full lowercase id behaves as before.
  - Remedy: pass the full id (for example from `gh pr view --json headRefOid`); if an output proxy shortens it, run that command through the proxy's raw escape hatch (for rtk: `rtk proxy <cmd>`). The script's usage line and header now name `--expect-head` and these two exits.
  - `context-doctor` gains one line where it recommends a command-output proxy: values a later step reads as data must bypass the proxy or be checked. (#1163)

### [3.45.0] — 2026-11-20

Minor by the version policy: fh-gate gains an execution layer, a review pass that follows `/code-review`'s method, a history-aware «elephant» pass and `/code-review` itself as an opt-in reviewer (#1147, #1156). There are also new shipped tools and lanes (`live_eval_matrix.py`, `heavy_skill_smell.py`, `job_heartbeat.py`), a new `FH_AGY_ISOLATION=no-tools-agent` route, and judged procedure changes in shipped skills and canon.

**fh-gate defaults, stated plainly.** A caller who sets nothing gets the 3.44.0 review, with three exceptions: the default Claude model is now `claude-sonnet-5-5` (#1142), and file names with non-ASCII characters (#1142) or with quotes, backslashes or tabs (#1146) are now reviewed. Otherwise:
- the reviewer is `fh-legacy` on every backend;
- the elephant pass is off;
- the execution layer is off.

Terms: the *goldfish* pass is a reviewer that sees only the diff and the files, never the author's explanation. The *elephant* pass also sees the task description and the files' git history. *fh-legacy* is the original angle pass. Grades: A blocks, B means proceed with care (PENDING), C is a note.

Each new layer is opt-in: `FH_REVIEWER=code-review` (claude backend only) or `FH_REVIEWER=fh`, `FH_GATE_ELEPHANT=auto|on`, `FH_GATE_EXEC=on`. Why: whether a headless `/code-review` call, or the `fh` pass, returns the structured object the gate needs on every runner is UNMEASURED, and `FH_GATE_EXEC=on` runs the repository's own lane scripts.

Three changes make a shipped gate refuse more by default; see their `BREAKING (gate):` entries:
- the pre-push Load-Bearing gate reads each pushed branch's own marker (#1119; FH-checkout pushes of gate files only);
- `fh-goal` and `fh-gate` fail closed when any changed file name holds a newline (#1146);
- `codex_launch_guard.sh` refuses a stdin that does not end in time, or is closed, instead of waiting forever or starting codex with an empty prompt (#1158).

Items marked «not in the npm package» are in the repository checkout only.

### Added
- fh-gate review layers, all opt-in (#1147, #1156):
  - `FH_GATE_EXEC=on` runs `scripts/fh_gate_exec.sh` (shipped) in a copy of the tree. It makes no model call, but the lanes it runs may use the network or secrets the way your CI does:
    - E0 runs FH's pipefail early-exit class scanner against the change; a new site it flags is B. The scanner is not in the npm package, so from npm E0 prints `NOT RUN (scanner not shipped here)` and only E1 runs.
    - E1 runs the change's target lanes. A lane this change turns red is graded A (BLOCKED); a lane already red before the change is C; a lane that did not finish or could not run is B.
    - It runs the repository's own lane scripts: use it only where the change is trusted. The copy is not a sandbox.
  - `FH_REVIEWER=code-review` (claude backend only) calls the built-in `/code-review` (medium at `quick`, high at `full`) with a JSON schema. Its tools are not read-only: `/code-review` needs git's read commands, and `git diff/log/show --output=<file>` writes a file, so a reviewed change that talks the model into it could write a file of its choosing. Use it on trusted changes only. The call runs without the runner's command-file variables (`GITHUB_ENV`, `GITHUB_PATH`, `GITHUB_OUTPUT`, `GITHUB_STATE`, `GITHUB_STEP_SUMMARY`); that removes the direct reference only — the files can still be found and written, so it does not make this path safe. Its findings are carried as reported: Important → B, Nit and Pre-existing → C.
  - `FH_REVIEWER=fh` runs a «goldfish» pass modelled on the phase structure of `/code-review` as shipped in Claude Code 2.1.328, written in FH's words:
    - eight finder angles;
    - one CONFIRMED / PLAUSIBLE / REFUTED vote per candidate;
    - at most 10 findings at `full`, 8 at `quick`;
    - it never receives `FH_TASK_DESCRIPTION`, in its prompt or in its process environment.
  - on the claude backend it gets only Read · Glob · Grep: no shell, no MCP server, no skill (`--tools`, `--strict-mcp-config`, `--disable-slash-commands`; the change and the target content are in its prompt). A Claude Code too old for these flags fails the call (exit 10). On codex it runs in `codex exec -s read-only`, codex's sandbox. The elephant pass below is the same.
  - `FH_GATE_ELEPHANT=auto` (on at `full`) or `on` adds an «elephant» pass:
    - it gets the task description and the touched files' git history;
    - it looks only for a past fix re-opened, a recorded decision undone or the task contradicted;
    - it can only make the verdict stricter.
  - Shared rules:
    - Any failure of the opt-in passes exits 10.
    - When a pass that reads the change diff runs (an opt-in reviewer, or the elephant), a diff that cannot be computed is a B. With `fh-legacy` and the elephant off, it is only named on the reviewer line.
    - The elephant under `fh-legacy` keeps the 120 s default timeout; the 900 s default applies only to `code-review` and `fh`.
    - Output gains `FH_GATE_REVIEWER` · `FH_GATE_ELEPHANT` · `FH_GATE_E0` · `FH_GATE_E1` · `FH_GATE_LAYERS_NOT_BUILT`, and a `source:` per finding. Verdicts, exit codes 0/1/2/3/10/11/12 and the record keep their meaning.
  - In `cross` mode with `FH_REVIEWER=code-review`, the codex leg runs the goldfish pass, labelled `fallback`.
  - Lanes (shipped): `test_fh_gate_defaults_lanes.sh` · `test_fh_gate_exec_lanes.sh` · `test_fh_gate_fusion_lanes.sh` · `test_fh_gate_absorb_lanes.sh`.
- `FH_AGY_ISOLATION=no-tools-agent` in `agy_launch_guard.sh` (shipped), for a machine where company repositories are readable. Its callers (`finding_fleet.sh`, `finding_verifier.sh`, `sidecar_calibrate.sh`) and the `auto-decorrelation` and `steel-quench` docs name the new route. In order:
  1. It refuses before agy starts when the prompt, an argument, the agy binary path or the working folder names a company-repo root. An unconfigured list is refused.
  2. It writes a `tools: []` agent definition under a unique name and runs agy with it and `--output-format stream-json`.
  3. It voids any run whose stream shows a tool step other than `manage_task`, or that does not end in one SUCCESS result: exit 4, nothing on stdout.
  4. It removes the definition.

  The `container` / `os-user` / `remote-os-user` routes are unchanged. (#1140)
- `scripts/live_eval_matrix.py` (shipped): a probe × date matrix across nightly live-eval reports, with always-pass / never-pass / mixed / too-few lists. Record only; UNCALIBRATED and FAILED-TO-RUN rows count as not scored. (#1082)
- Live-eval behaviour profile (record only). The nightly report gains, per probe, arm and rep, the arm's top-level tool calls in four bins (explore · edit · test-run · other), counted by `live_eval_trace.py profile`. The bins are a heuristic calibrated on 17 real calls (edit and test-run on fixtures only). A rep with no stream says `trace=MISSING`, never 0. (#1133)
- `knowledge/shared/harness-core/heavy_skill_to_cartridge.md` and `scripts/heavy_skill_smell.py` (shipped). A guide for splitting a skill that carries its own gates and hooks into craft / checks / floor. The checker flags seven smell families and is advisory: exit 0 when it read everything, 2 when it could not, never 1. (#1135)
- `scripts/job_heartbeat.py` (shipped), wired into the session-start load. Per installed FH nightly job (`com.forge-harness.*` launchd jobs; silent where there are none), it lists the last 3 days with no output; days inside a row of `tracks/_meta/job_pauses.tsv` print as «paused (recorded)». It never judges a gap; always exit 0. (#1154)
- Cartridge loader (not in the npm package; the shipped `heavy_skill_to_cartridge.md` and install-wizard detail name it): `scripts/cartridge_loader.py` / `.sh`, a SessionStart hook. It injects the entry text of the cartridges the operator lists in `.claude/cartridges.enabled`, each pinned by a tree hash. No list means nothing is injected. (#1137)
- `scripts/fh_techwriter_sync_check.sh` (not in the npm package): names the files where the published fh-techwriter copy differs from FH's own export of ko-tech-writer (DRIFT · MISSING · EXTRA). Record only. (#1139)
- `scripts/scoreboard_render.py` (not in the npm package): renders a measurement scoreboard only from sealed, quoted records, and lists everything else as excluded with its reason. (#1143, #1144)

### Changed
- fh-gate, fh-goal and fh-run: the default Claude model moves from `claude-sonnet-4-6` to `claude-sonnet-5-5`. Verdict rules and exit codes are unchanged. (#1142)
- `action.yml`: the `timeout` input defaults to empty and becomes `FH_TIMEOUT` only when given; it is read through an env var, not a `${{ }}` in the shell. With no `timeout`, the gate uses its own default for the review it runs: 120 s for `fh-legacy`, 900 s for an opted-in `code-review` or `fh` reviewer. Callers who set `timeout` are unchanged. (#1156)
- BREAKING (gate): `templates/.git-hooks/pre-push` (shipped), the Load-Bearing Change Gate.
  - Scope: it binds only when the push carries load-bearing gate files and the repository has a `tracks/_meta` folder (an FH checkout).
  - What changed: every branch the push updates needs its own marker, named exactly `.axes_23_passed_<slug>_YYYY-MM-DD.marker` and carrying a `crossfamily:` line, read from where pre-commit writes it (the main checkout's `tracks/_meta` when you push from a worktree).
  - Why: before, it took the newest marker of any branch, so a main-checkout push could pass on another branch's marker.
  - What now blocks: a push whose branch has no marker of its own, or whose marker name another local branch shares.
  - Remedy: record the marker for the branch you push, or use the logged `PUBLIC_SURFACE_OK=1` exception.
  - Repositories without `tracks/_meta` are not newly blocked. (#1119)
- `fh_module_contract.md` (shipped):
  - §2d: the declared purpose picks the measurement axis. Role and interaction modules get a persona simulation with three arms (bare / skill-only / module). (#1136)
  - §2e: a module that verifies names its near-miss request kinds and refuses them with exit 2 and «NOT checked», never 0 or 1, with one lane per kind. (#1141)
- `ko-tech-writer` (shipped): scope words (지원하는 · 어디서나 · 모든 · 항상) need evidence for that scope. S20 drops a bracketed exit code only when the sentence already states the result. Operator examples are added to S18 · S19 · S23 · S30. (#1134)
- `.claude/rules/fh_4axis_gate.md` (shipped) is a thin resident layer: 59 KB → 20 KB. It is written to keep every hook-enforced requirement; the pre-registered probe of that was INSTRUMENT-UNCONFIRMED (its control also scored full). The previous body moved to `knowledge/shared/harness-core/fh_4axis_gate_detail.md`, byte-identical below a new header. `templates/regression_guard.sh` (shipped) credits that move as a sibling pair. (#1145)
- `templates/.claude/rules/mcp_tool_gating.md` (shipped) gains step 6 for npx/uvx servers, which is advisory: a pinned version is not a dependency freeze. (#1132)
- Live-eval `INVALID-COMPARISON` now starts with the elements not present in every arm («not in every arm: tools=…; mcp=…; plugins=…»). Verdict and rc are unchanged. (#1152)
- `sim_isolated_run.sh` (shipped) prints a run-level tally, and `RUN: FAILED-TO-RUN` when no rep was captured or ended empty; exit code unchanged. (#1138)
- The self-dev nightly report ends with a tier tally (not in the npm package; measuring only). (#1153)

### Fixed
- BREAKING (gate): `scripts/codex_launch_guard.sh` (shipped since 3.44.0), which FH scripts start codex through.
  - What changed: it reads the prompt from stdin with an idle limit (`FH_GUARD_STDIN_IDLE_S`, default 60 s) and a total limit (`FH_GUARD_STDIN_MAX_S`, default 600 s).
  - Why: it used to read stdin with `cat`. A stdin that stays open and never ends — an agent's background shell hands its commands one — made it wait forever, and everything that started codex through it with it (measured: a selfcheck stuck 2 h 30 min in the `sidecar_calibrate.sh` lane).
  - What now blocks: a stdin silent past the idle limit or not ended by the total limit, a limit outside 1–86400, a read error, or a closed stdin (`<&-`, which used to start codex with an empty prompt). Each is a refusal by name: exit 3, codex not started, nothing partial passed on.
  - Remedy: pipe in a prompt that ends, or run the caller with `< /dev/null` when the prompt is an argument. `sidecar_calibrate.sh` now does this for its probes. (#1158)
- BREAKING (gate): `fh-goal` and `fh-gate` (shipped bins) read changed files NUL-delimited. Before, a name with a quote made `fh-goal`'s `xargs` abort, and it reported «no changed files» with exit 0, so fh-gate never ran. `fh-gate` used to only warn about names with a quote, backslash or tab; now it reviews them. In both, a change in which any name holds a newline exits 10: when every name does («every changed file name holds a newline … Failing closed»), and also when such a name sits beside others, since a verdict on the rest would cover only part of the change and read as the whole (a security review before the 3.45.0 tag reproduced PASS / exit 0 with the newline-named file unreviewed). Remedy: rename the file, or pass the files to review explicitly. (#1146)
- `fh-gate` and `fh-goal` review files with non-ASCII names. They used to be quoted with octal escapes and could not be opened; a Korean-only change exited 10 with «nothing was reviewed». (#1142)
- The guard anchors `universal_guard_check.sh` and `prepush_guard_check.sh` (shipped) unset every override the hooks read before building their sandbox. A commit made with `PUBLIC_SURFACE_OK=1` no longer turns them red for an unrelated reason. (#1118)
- `fh-gate --help` and the Action's `backend` description name the 3.45.0 defaults (fh-legacy; `FH_GATE_EXEC=on` runs the repository's own scripts; the opt-in layers are set in the step env), and lane D9 pins the help line (this release).
- `test_finding_pipeline_lanes.sh` (shipped) runs its stub pipelines from its own temp folder. A checkout that lists its own root in `.claude/rules/.company-roots` no longer turns 7 lanes red, and the codex guard still refuses a launch from the checkout (L128, L129). (#1155)
- `below_floor_scan.sh` (shipped): from a git worktree it reads the main checkout's markers, or says NOT READ, instead of printing «0 total» from the worktree's empty folder. (#1151)
- `correction_moments.py` (shipped): a long prompt that repeats 3+ times, such as a scheduled trigger, is no longer counted as an operator correction. (#1150)
- Clean-room audit rounds 8–9: two lanes that reported an absence about sound subjects now find the row by elimination or name the premise. A LaneGap snippet template now ships with the lane that reads it. (#1062)
- `state_claim_recheck_hook.sh` (not in the npm package) also reads the lease archive and tags its lines as expired. (#1148)

### [3.44.0] — 2026-11-17

Minor by the version policy: new shipped guards and a remote runner for the cross-family sidecars (#1123, #1125, #1127), a new `--senses` listing and lane in `ko-tech-writer` (#1128), and judged procedure changes in shipped skills and canon. One change makes an existing path refuse more by default — FH scripts now start `agy` only through `agy_launch_guard.sh`, so a gemini fleet member you ran on purpose fails as refused until it runs isolated; see the `BREAKING (gate):` entry for the remedy (#1123). The same change makes `finding_fleet.sh` stop with exit 1 before any member runs when it cannot create or prove its agy shim (for example a read-only or noexec `/tmp`), so a codex-only fleet on such a machine stops too (#1123). Two other refusals are new and narrower: a codex arm is refused when its prompt, arguments or working folder name a configured company-repo root (#1127), and `sidecar_wait.sh` now reports a sidecar that rejected its model as `HARNESS-ERROR` instead of `COMPLETE` (#1127). The live-eval report can now exit 2 (`INVALID-COMPARISON`) when its arms loaded different plugin sets — a report verdict, not a commit or publish gate (#1121). This repository's own required `validate` check now proves every selfcheck shard passed without the GitHub API (#1130) — repository CI only, nothing shipped changes.
### Added
- `scripts/codex_launch_guard.sh` (shipped): FH's codex verifier arms (`finding_fleet.sh` codex rows — including rows that call `codex` by name, through a shim first on `PATH` — `finding_verifier.sh --family codex`, the `sidecar_calibrate.sh` probe) start codex only through it. It refuses (exit 3, `HARNESS-ERROR: CODEX-REFUSED`, codex not started) when the prompt on stdin, an argument or the working folder names a root in the operator's company-repo list (`FH_COMPANY_ROOTS`, or the gitignored `.claude/rules/.company-roots`); otherwise codex runs with the prompt byte-for-byte and its own exit code. With no list configured it runs and prints «CODEX-GUARD: no company roots configured — not checked». A list that exists but cannot be read, an unreadable prompt or a failed matcher also refuses (exit 3). `.gitignore` now lists `.claude/rules/.company-roots`. It is a string check on paths (as given, real path, without `/private`, with `~`), not isolation. Not covered: a custom fleet row that calls codex by absolute path or resets `PATH` (it skips the shim), and the runtime adapters `fh-run.sh` · `fh-goal.sh` · `fh-gate.sh`, where codex is the user's own agent. `sidecar_wait.sh` reports a guard refusal as `HARNESS-ERROR reason=guard-refused`. Lanes `scripts/test_codex_launch_guard_lanes.sh` (shipped). (#1127)
- `scripts/agy_remote_run.sh` (shipped): the route FH ships for agy (the `container` / `os-user` markers remain for an isolated environment you built, unchecked by the guard) — it runs agy only as a separate OS user on another machine over ssh (frozen inputs copied in, output and requested files copied back, only its own `fh_agy_<stamp>_<hex>` work folder removed) and never starts a local agy. `--canary` (no agy) measures that the remote user cannot read the `FH_AGY_REMOTE_DENY` paths and writes a local receipt; runs are refused (exit 3) without a PASS receipt under 7 days old for the same settings, and a route that is down exits 4. `agy_launch_guard.sh` honours the new `FH_AGY_ISOLATION=remote-os-user` only when the target is this runner. Host, account and paths come from the environment only. Lanes `scripts/test_agy_remote_run_lanes.sh` (shipped) use a fake ssh/scp; the PowerShell side is not exercised by the lanes. (#1125)
- BREAKING (gate): `scripts/agy_launch_guard.sh` (shipped). FH scripts now start `agy` only through it, and it refuses (exit 3, `AGY-REFUSED` on stderr) unless `FH_AGY_ISOLATION` is exactly `container` or `os-user`. Covered callers: `finding_fleet.sh` (the default gemini row, custom rows that write `AGY_BIN`, and custom rows that call `agy` by name — through a shim put first on `PATH`; both rounds), `finding_verifier.sh --family gemini`, and `sidecar_calibrate.sh` (which now prints a `REFUSED` row instead of reading the refusal as an answer). Why: agy runs its own shell and file tools even in `--mode plan` and sends what they print to the cloud model; on 2026-11-16 a review run searched the whole machine, read its own answer key and sent file names from another repository on that machine. If you ran a gemini member on purpose, it now fails as a refused member until you run it inside a container or a separate OS user (or as a remote OS user through `scripts/agy_remote_run.sh`, `FH_AGY_ISOLATION=remote-os-user`, #1125) and set the marker there. `--sandbox` does not count: a canary test the same day showed `agy --mode plan --sandbox` reading files outside its cwd and in the home directory. The marker is self-declared: the guard checks that you said it, not that it is true — set it only where a canary check confirmed the isolation. Not covered: a fleet row that calls agy by absolute path or resets `PATH`. `auto-decorrelation` §Step 2 states the rule; lanes `scripts/test_agy_launch_guard_lanes.sh` (shipped). (#1123)
- `ko-tech-writer` S35, word-sense drift, as a procedure rather than a word list (shipped: `SKILL.md`, `SKILL_detail.md`, `fixtures/sense_positive.md`, `fixtures/sense_negative.md`, `scripts/ko_tech_writer_calibrate.py`). `ko_tech_writer_calibrate.py --senses FILE` lists occurrences of 쓰다/세다/재다/기계 (enumerated endings; compounds are not matched) with their context; a person or model then groups them by sense and flags the minority sense, and a coverage line says that 0 hits is not «none». New lane C22 checks the listing on a constructed inflection fixture and 0 hits on 27 lines of collision words; the sense grouping itself has no lane and stays a judgment. The same change adds a draft-time term table (Step 1), reading cited papers from the abstract (Step 4) and a provisional seeded whole-document pass after a correction round (Step 5) (#1128)
### Changed
- `sidecar_wait.sh`: a sidecar CLI that refuses the requested model now gets `SIDECAR_VERDICT=HARNESS-ERROR exit=<n> reason=model-not-available` and exit 3, instead of `COMPLETE` — which read as «the reviewer answered and found nothing». Measured 2026-11-16: codex `-m gpt-5.5` and `-m gpt-5` return HTTP 400 «not supported when using Codex with a ChatGPT account» (rc 1). Documented examples (`sidecar_wait.sh` usage, `auto-decorrelation`, `sim-conductor`) no longer pin those models; they use the CLI default. `auto-decorrelation` records that codex's `--sandbox read-only` limits writes, not reads (canary files in cwd, another temp folder and the home directory were all read), so codex arms get public diffs only. Lane `test_sidecar_wait_stdin.sh` P10/P10b. (#1127)
- live-eval: the init plugin list (each plugin's source and version, never its path) is now part of the surface that `INVALID-COMPARISON` compares, next to the tool and MCP lists. Arms that loaded different plugins, or the same plugin at different versions, or one arm whose init has no plugin list, make the probe `INVALID-COMPARISON` with no pass rate and the run exits 2. Arms with the same plugins score as before. Why: the 2026-11-15 nightly had two probes where one rep loaded one more built-in plugin than the rest, with tools and MCP equal, and the report counted one surface. The plugins are still loaded from the operator's HOME; pinning them is not in this change. Lanes TR14–TR18 in `scripts/test_live_eval_trace_lanes.sh` (shipped). (#1121)
- `ko-tech-writer` S11/S16/S19/S23 carry the 2026-11-15 operator full-read pairs (shipped). S11 gives bare section numbers a unit and splits shared-unit number pairs; S16 adds a cross-asset term check that splits by meaning and never bulk-replaces; S19/S23 gain four pairs; Step 5 adds context-only neighbour blocks and a provisional beginner cold-read stop rule. No lane or script changed (#1120)
- `governance_engineering_definition.md` (shipped): the supervising placement is one root window over work sessions that each do one task in sequence. Provisional and proposal-only: when a multi-day task piles up in a session with other tasks, the governor proposes in one line moving it to a re-enterable work session; coupled work is not split (#1117)
### Fixed
- `scripts/prepush_guard_check.sh` (shipped): when a known pair breaks, the closing `❌ BLOCKED` line now names every broken pair with its exit code and elapsed seconds (`… 5 known pair(s) broke after 10s: <pair> (rc=0, 1s); …`), and every pair line carries an `[Ns]` stamp. `selfcheck.sh` shows a failing check through its ❌-line extractor instead of the last 12 lines, with the check's total elapsed time. Why: a downstream consumer got `BLOCKED — a known pair broke` from a long selfcheck under heavy load with the pair cut off above the 12-line tail, so nobody could tell which pair broke or whether it timed out. The cause of that failure is still unmeasured; pass/fail verdicts do not change. Lane `scripts/test_prepush_guard_failure_visibility_lanes.sh` (shipped) plants a broken pair and checks the names survive the tail. (#1129)
- `session_checklist.py extract --out` (shipped) no longer drops the parts of an existing sheet that the table parser does not consume — a result section below the table, a preface, prose in between, fenced code and hand-written notes are kept in order under «이전 결과서의 표 밖 내용», so a re-run over its own output is byte-identical. An orphan row whose first cell is `-` was read as a separator and lost on the second re-extract; it now survives. Lanes L55–L58 and KR1 in `scripts/test_session_checklist_lanes.sh` (shipped) (#1108)
- `scripts/test_preprep_speech_coach_lanes.sh` (shipped): the `ffmpeg`-absent probe first resolves the real interpreter (`sys.executable` under the normal PATH), then runs it under the empty PATH. A downstream consumer saw it die with rc 127 where `python3` is a bash shim (pyenv), so the code under test was never reached. An unresolved interpreter now exits 10 (a setup error, not a pass), and a new control shows the shim case both ways (#1126)
- `.github/workflows/validate.yml` (not in the npm package): the required `validate` check no longer calls the GitHub API to prove every selfcheck shard passed. Each shard's last step writes its own job output `leg_<i>=passed:<i>/<N>`, and the check reads only `needs.selfcheck.result` and `needs.selfcheck.outputs`; a missing, extra, empty or mislabelled key, unreadable outputs, or a result other than `success` is red. The `validate` job no longer needs `actions: read` or a token. Why: a downstream consumer on GitHub Enterprise got HTTP 401 from the jobs listing with the job token although every shard had passed, so the required check could never go green; no «API failed → pass» fallback was added. `scripts/test_ci_validate_shard_count_lanes.sh` (not in the npm package) runs the step against fixtures built for the workflow's own shard count and reads the workflow as YAML to check the wiring (22 lanes; it needs PyYAML, which CI installs) (#1130)

### Docs
- `knowledge/shared/plugin-catalog/recommended_plugins.md` (shipped) category 0.5 is re-enumerated from the live `claude-plugins-official` directory: 43 plugins (7 new, none removed), replacing a 36-plugin snapshot. Each row gains the plugin's own description and an «already covered / FH overlap» column, plus two notes: every enabled plugin also loads into headless `claude -p` runs (live-eval reports differing sets as `INVALID-COMPARISON`, #1121), so enable plugins only where clearly used; and the LSP plugins need their language server installed separately (#1122)
- `docs/USER_GUIDE.md` §4 (shipped) opens with a table comparing one Claude Code session working in sequence, one session plus subagents or worktrees, and FH, quoting two Anthropic lines with their source. It adds how work sessions stack under a supervising governor, how to ask for a close-time sweep, and an opt-in lease block for reversible maintenance on your own machine (no FH rule reads it). `AGENTS.md` points to it (#1116)

### [3.43.0] — 2026-11-15

Minor by the version policy: a new shipped tool and lane for live-eval (#1099), a new shipped lane for `meta-prompt-builder` (#1103), and new judged procedures in shipped skills and rules. Nothing here makes an existing commit or publish gate refuse more by default, so no `BREAKING (gate)` line applies. Two checks are stricter, and neither is a consumer gate: the live-eval report can now exit 2 with `INVALID-COMPARISON` (#1099), and the checkout-only fixture-guard ratchet counts more git calls (#1097). The one new refusal path in a shipped gate script is opt-in: `remote_marker_gate.sh` reads PR bodies over the API only when `RMG_PR_LOOKUP=1` is set, and a failed lookup then exits 10 (#1105). If you run the 3.42.0 package's `test_fixture_guard_coverage_lanes.sh` directly, it no longer fails on the checkout floor (#1097). Items marked «not in the npm package» are in the repository checkout only.

### Added
- `scripts/live_eval_trace.py` and `scripts/test_live_eval_trace_lanes.sh` (shipped). `probe_live_eval.sh` now records each arm's event stream by default (`sim_isolated_run.sh --trace`; `FH_LIVE_TRACE=0` restores text-only runs). A probe may carry `behave:` (`read=<re>` / `first_read=<re>`), scored from successful top-level tool calls rather than the reply text. A PASS with no trace is marked `MENTION-ONLY` in its row, and the report header counts those rows. Arms that saw different init tool/MCP lists, or an arm with no init, make the run `INVALID-COMPARISON`: no pass rate, and the run exits 2 (as `UNCALIBRATED` already did). This is a report verdict, not a commit gate, but a nightly run can now exit 2 where it used to print a pass rate. Four of the 12 live probes now check a file read; the other eight stay text-scored, by name. `ablation_calibrate.sh` (not in the npm package) passes `--strict-mcp-config` in all three arms (#1099).
- `meta-prompt-builder` Step 3 item 4, a restate check: before dispatch, a separate context-free reader restates each draft's GOAL / DONE / CONSTRAINTS and marks each RESTATABLE or GUESS. A GUESS becomes `[WARN: brief not restatable — <field>]`; restating your own draft does not count, and no reader means `NOT RUN`, not a pass. New lane `scripts/test_meta_prompt_restate_lanes.sh` (shipped) checks the record shape (#1103).
- `pr_merge_verified.sh` prints one line before the merge asking which path the defect travels and whether the `--rerun` lane's control was red on the unfixed target via that path. It checks nothing, blocks nothing and does not change the exit code. It stays quiet when every changed file is a doc or a lane (#1106).
- `session_close_check.sh` prints a record-only `ⓘ ⑤-done-anchor` line listing today's «완료» lines in `fh_completed_<date>.md` that name no commit, PR, run id, path or URL. The close check's exit code does not change. `claude_md_full_reference.md §Session Wrap-up` gains a paragraph: a «완료» line names its world state and what is still unresolved (#1100).
- `scripts/remote_marker_gate.sh`: with `RMG_PR_LOOKUP=1` and `RMG_REPO=<owner/name>`, a run with no PR body file asks GitHub for the PRs that contain the commit and appends the bodies of those whose head is this repo and branch. A failed or unreadable lookup exits 10, never «no PR». Without `RMG_PR_LOOKUP` the script behaves as before. This repo's `validate.yml` sets it on push runs, so a `claude/*` PR whose marker is only in its PR body no longer goes red on push while green on pull_request at the same HEAD (#1105).
- `scripts/ablation_verdict.py` (not in the npm package): renders an ablation null result as `NOT-DETECTED@N=<n>` with the minimum detectable drop at that N, plus `DETECTED`, `INSTRUMENT-UNCONFIRMED` and `INPUT-ERROR`. The self-dev loop's ablation steps now use it instead of a builder-written «no loss». What the loop may merge does not change (#1096).
- `scripts/builder_card_files_check.py` (not in the npm package): checks a builder Context Card's `files:` block (`editable` · `required` · `inspect-only` · `protected`) against the builder tree's changes. Exit 0 `CLEAN`, 1 `VIOLATION`, 2 `HARNESS-ERROR`. Nothing calls it yet except its lanes. `dispatch_conditional_prohibition.md` gains a bullet on what goes in the block and who runs the check (#1111).

### Changed
- `measurement-integrity-checklist.md §Measured-Loop`: the runs that chose a candidate do not count toward promoting it, as a three-sample table (choosing · promoting · reporting). `edit-manifest` gains a fresh-sample guard (only events dated after the entry count, the selection evidence never counts, a `redefine` is a new version), and `harvest-loop` 6-b keeps an approved addition provisional until later events decide. `probe_scope_check.sh` and the ablation log (not in the npm package) carry the same rule (#1112).
- `dispatch_conditional_prohibition.md` and `.claude/rules/fh_4axis_gate.md`: a Context Card or root brief is restated by a fresh reader before it is sent, and a `soul:` line before design; the result goes inside the `soul-check:` grounds. No new marker field and no hook check (#1113).
- `fh_module_contract.md §2d`: before building a module whose purpose is accuracy, measure the bare model on the real path; at the ceiling, record `NOT-DETECTED@N` and do not build. Modules whose value is not accuracy are out of scope (#1109).
- `ko-tech-writer` S30 now lists declarative passives (`~된 적`, `~된 채`) and asks for `[확인 필요: …]` instead of inventing an actor; S31 says an English parenthetical is not a gloss (#1095).

### Fixed
- `test_fixture_guard_coverage_lanes.sh` run inside an installed package (no `.git`) skips its live case by name and prints `1 skipped (not a pass)`; before, it failed on the checkout floor (3.42.0 package: 9 passed, 1 failed). Git captured into a variable now counts as a git reference, and a guard line inside a heredoc body no longer counts as a guard. That makes the ratchet stricter: a lane it passed before can now fail it, and the script names one known over-block that fails closed. At release the live scan is green in the checkout (#1097).
- `capability_registry_check.sh --self-test` no longer flakes under parallel load: two substring checks used `printf | grep -q` under `pipefail`, which returned 141 on SIGPIPE. No assertion was loosened (#1097).
- `test_mutation_probe_lanes.sh` exits 0 on macOS: lane N6 counts processes with `ps` when `/proc` is absent, and S7-5 (Linux subreaper) prints `NOT-APPLICABLE on Darwin` and is not counted as passed. On Linux a missing `/proc` or `setsid` is still red (#1101).

### Docs
- `docs/HOW_FH_DIFFERS.md` (Korean) and `docs/HOW_FH_DIFFERS.en.md`: how FH differs from the common idea of a harness; a pointer line in each README (#1102).
- `docs/USER_GUIDE.md §4`: choosing and starting an intensive or a supervising governor. The session-ledger scripts and `governor_landing_check.py` it names are clone-only (not in the npm package). `AGENTS.md §Governor Operation` points to it (#1107).
- `docs/model_tier_expectations.md`: Opus 5.5 rows with the vendor's effort guidance and its source, the role verdict `UNMEASURED`, and a refresh rule for new models (#1114).
- 3.42.0 notes reworded from the release review (#1098); the subagent invocation log gains the 2026-11-14 dispatches (#1104).

### [3.42.0] — 2026-11-14

Minor by the version policy: a new shipped ratchet lane (#1091) and new judged checks in the `ko-tech-writer` skill (#1092). Nothing here makes an existing gate refuse more, so no `BREAKING (gate)` line applies. If you run 3.41.0 from an npm install and have a companion store configured as a git repo, you have been seeing a `LANE-TRIPWIRE HARNESS-ERROR … is not a readable git repo` line at every session start; 3.42.0 removes it (#1093). The new ratchet lane is checkout-only: `selfcheck.sh` skips it in an installed package, and running it directly there fails by design.

### Added
- `scripts/test_fixture_guard_coverage_lanes.sh` (shipped): a ratchet lane: it fails as soon as any git-calling lane lacks the guard, so coverage cannot slip back. A `scripts/test_*.sh` or `scripts/*_lanes.sh` that calls git must source `fixture_guard_lib.sh` before its first git call. It is a checkout-only suite: `selfcheck.sh` skips it in an installed package, which ships fewer lanes: the live case counts the git-calling lanes it scans (86 in the checkout at release, 70 in the 3.42.0 package) against a floor of 80. Run directly inside the package, its live case fails on that floor while its nine planted calibration cases pass (#1091).
- `ko-tech-writer` skill: five new judged checks S30–S34 (agentless passive, first-defined concept in quotes with a gloss, introduce a cited study before its numbers, progress statements that go stale before publication, colloquial register), a second example pair for S17, and a Step 4 check of citation descriptions against the linked abstract and a later-finalized sibling (#1092).

### Fixed
- 78 test lanes now source `fixture_guard_lib.sh` before their first git call; at release the live scan found all 86 git-calling lanes in the checkout guarded. So running one directly from a shell with an exported `GIT_DIR` or `GIT_INDEX_FILE` no longer writes into, or reads from, the exported repo. This holds for the git calls the line scan sees; git reached through a variable and a guard line inside a heredoc were not seen by the 3.42.0 scan. This closes the «not yet covered» gap noted under 3.41.0 (#1091).
- Session start no longer runs the lane-identity tripwire when the FH folder is not a git repository. Before, an npm-installed copy (not a git repo) with a configured git companion store printed `LANE-TRIPWIRE HARNESS-ERROR: … is not a readable git repo` at every session start (measured on the published 3.41.0 package). Called directly, `lane_identity_tripwire.sh` still exits 2 on a non-repo, and `--strict` is unchanged (#1093).

### Docs
- 3.41.0 notes corrected below: what the session-start tripwire line prints, the close-check ✅ line, and the two docs entries that were joined on one line.

### [3.41.0] — 2026-11-13

Minor by the version policy: a new shipped tool and three new shipped lanes, a new session-start tripwire line, and a selfcheck that now scrubs inherited git env before lanes run. Nothing here makes an existing gate refuse more, so no `BREAKING (gate)` line applies.

### Added
- `scripts/lane_identity_tripwire.sh`: a record-only report of reachable commits made by the lane fixture identity — fixture commits that leaked into a real repo. `--strict` exits 1. It runs at the end of `selfcheck.sh` and at session start. The session-start loader runs it only when a companion store is configured as a git repo; it then prints nothing when there are no hits, a WARN line when it finds lane commits, and, in 3.41.0 only, a HARNESS-ERROR line when the FH folder itself is not a git repo (fixed in 3.42.0). On a WARN, check the branch and the index of that repo before anything else (#1088).
- New lanes: `test_fixture_git_env_lanes.sh` (#1088), `test_name_boundary_locale_lanes.sh` (#1089), `test_doc_claims_1113_lanes.sh` (#1086).
- `scripts/session_close_check.sh` prints a record-only line about the day's completed-work file: `✅` when it has a `## 잡은 것` (or `## Catches`) section, `ⓘ` when it does not. The close check's exit code does not change (#1087).

### Fixed
- Shell scripts no longer die with rc 127 (`unbound variable`) on macOS under a UTF-8 locale when a variable sits right before a non-ASCII character. 37 code lines in 19 files are braced, including `pr_merge_verified.sh --lease`. `shell_name_boundary_scan.sh` gains `--nonascii-only` (#1089).
- An exported `GIT_DIR`, `GIT_INDEX_FILE` or `GIT_COMMON_DIR` no longer lets test lanes commit into a real repo. `selfcheck.sh` unsets them before any lane runs. `fixture_guard_lib.sh` unsets them when sourced, and `fh_fixture_root` returns HARNESS-ERROR if one is set again or git resolves the root outside the fixture. Lanes run directly, outside selfcheck, that do not source the guard are not yet covered (#1088).
- `package-coverage`: two stale ACCEPTED_ABSENT entries removed (#1084).

### Changed
- Docs: `pr_merge_verified.sh` header no longer says the lease is recorded but not enforced (#1085).
- Docs now state the 3.40.0 behaviour, which did not change in 3.41.0: with a `--lease` label other than `NONE` or `operator…`, `pr_merge_verified.sh` fetches `origin main` and diffs the PR head against its merge-base for the tier; if that fetch, merge-base, diff or tier run fails (for example a repository with no `main` branch on `origin`), it exits 7 like a `HOLD` and merges nothing. Drop `--lease` there, or pass a per-PR `operator: …` label. `catch_tally.py` accepts `## Catches` as well as `## 잡은 것` as the section heading. The module contract's two fh-cartridges PR references now say merged (#1086).

### [3.40.0] — 2026-11-13

New scripts and lanes ship, and three checks that were already in the package now refuse more, so this is a minor by the version policy. Three `BREAKING (gate)` lines are below; each applies only if you call the named script yourself. The self-dev loop and its candidate auto-merge change (#1079, #1071) are not in the npm package: `scripts/selfdev_loop.sh`, `scripts/selfdev_queue.py` and its launchd plist stay in the hub clone. The new session-ledger scripts (#1076) are also not shipped. The new read-only reports (`catch_tally.py`, `claim_precision_report.py`) and the new live-eval and sim-runner options run only when you invoke them; no hook or setting is added or wired by default.

BREAKING (gate): `scripts/pr_merge_verified.sh` with `--lease '<label>'` (any label that does not start with «operator») now runs `scripts/selfdev_merge_tier.sh` on the PR's recorded head before merging and exits **7**, merging nothing, unless the tier says `TIER=AUTO`. The tier's allow-list is FH's own doc/skill/test paths; a change to any other file, a skill edit that touches verdict or scoring lines, an edited test lane, or a change over 300 lines is `HOLD`. Before, any non-empty label merged. If you pass `--lease` for a standing approval on a repo that is not this hub, either drop the flag (a merge with no `--lease` still runs, and now prints a `lease=NONE` warning first) or pass the per-PR answer as `--lease 'operator: «<their words>» <date>'` (#1068, #1064, #1065).

BREAKING (gate): `scripts/post_squash_verify.sh --precheck` (and so `pr_merge_verified.sh`) now refuses a `--rerun` command that prints nothing when it passes, with rc **3** before the merge — for example `grep -q …`, `… >/dev/null`, or `python3 -c` with no print. Before, such a command was accepted, merged, and then ended `verify-incomplete` (rc 4) because of the silence guard. Add `&& echo '<what passed>'` to the command. The rc 4 guard after the merge is unchanged for shapes the static read cannot see (#1061).

BREAKING (gate): `scripts/fh_module_check.py check` now BLOCKs (rc 1) a module whose shipped Python imports a non-standard-library package without a guard, and reports UNMEASURED (rc 2) for a shipped `.py` it cannot parse. A guarded import (`try: … except ImportError`) is a NOTE, not a block. The three modules in this package pass. If you author your own modules, make the import stdlib-only or guard it and exit 2 naming the missing module (#1067).

### Added
- Session close counts what the methods caught. Wrap-up ⑤(a) now asks for a `## 잡은 것` table in the day's completed-work file (defect · method that caught it · who missed it · evidence), and `scripts/catch_tally.py` counts those tables over a date range. A day with no section is reported as not recorded, not as zero. Report only; it never blocks. It runs when you run it or when the wrap-up text tells the agent to (#1058).
- `scripts/claim_precision_report.py`: a read-only counter over existing request-checklist result sheets. It prints how many rows were marked DONE and how many a later sheet of the same session shows as reopened or not re-judged. No ratio, no pass/fail; sessions with one sheet are listed as not measured. Nothing calls it (#1078).
- `scripts/session_close_check.sh` gains a report-only `①-r` line that lists PRs whose last merge receipt is not `verified`, from the last `FH_RECEIPT_WINDOW_DAYS` days (default 7); older ones are counted on their own line. The close check's exit code does not change (#1059).
- `templates/harness_birth_core.md` and a route to it: when you ask for a harness for a new or empty project, the routing rows in `CLAUDE.md` and `onboarding_acceleration_autopilot.md` tell the agent to read it before writing the first file. It names the five parts a new harness carries (purpose, when unsure, calibration without a script, irreversible edges, typed verdict). The shipped `CLAUDE.md` text changes, so an agent that loads it routes differently on that request; no script runs (#1073).
- `scripts/sim_isolated_run.sh` takes four opt-in flags for a consumer-like arm: `--setting-sources` (must include `local`), `--settings`, `--permission-mode` (only `default`, `acceptEdits`, `plan`; `bypassPermissions` is refused) and `--add-wrapper-dir`. With none given the arguments passed to `claude` are byte-identical to before (#1072).
- live-eval reports gain a «State fingerprint (record only — not scored)» block appended after the verdict, one line per rep: changed-path count, unhashed count and a short hash of what the arm left in its clone (`MISSING` when the runner wrote no treediff). No verdict row moves (#1077).
- live-eval episodes record wall seconds. The runner writes `wall_s` to `meta.tsv` and the report's Budget cell prints `wall_s=<min>..<max>` and `tokens_used=UNMEASURED`; an episode with no readable clock is counted as unmeasured, not 0. Verdicts are unchanged (#1081).
- Module manifests may now rely on the runtime-dependency and question-shaped-description rules (`fh_module_contract.md` §2b and §2c). `scripts/generated_harness_check.py` adds an info-level `W8` for a skill description with no question example; info never changes a verdict (#1067).
- `scripts/agent_tools_pin.txt` and a lane that pin each shipped agent's `tools:` restriction, so widening one shows as a diff. Test and package-list change only; the agent files are unchanged (#1080).
- Hub-clone only, not in the npm package: a shared session ledger pilot (`scripts/session_ledger_write.sh`, `session_ledger_read.py`) where child sessions append typed lines and the root session reads them (#1076).

### Changed
- `scripts/selfdev_merge_tier.sh` (shipped): a `SKILL.md` or `SKILL_detail.md` edit is now `HOLD` when a changed line (added or removed) carries verdict or scoring words (`PASS`, `FAIL`, `HOLD`, `verdict`, `threshold`, `rubric`, …), and `HOLD` when the diff cannot be read in full. Before, every skill-file edit was `AUTO` by path. This only affects a caller of the tier script; see the first `BREAKING (gate)` line (#1064).
- Self-dev loop, hub clone only: a `seed: candidate` PR no longer waits for the operator by seed alone. It is eligible for the existing auto-merge only if it deletes no file, removes no more lines than it adds, names no ablation, carries a cross-family marker, and the path tier says `AUTO`; at most 2 auto-merges per run (`SELFDEV_MAX_AUTO_MERGES`, lower only). The loop is not shipped, is installed by hand from a plist whose template ships `SELFDEV_DRY_RUN=1` and `SELFDEV_NO_MERGE=1`, and `SELFDEV_NO_MERGE` set to anything other than `0` or empty turns merging off while still reporting eligible PRs (#1079). The builder is also told the run's watchdog limit, and commits left unpushed on an `auto/selfdev-*` branch are reported as STRANDED (#1071).
- Lease record channel docs (`lease_record_channel.md`, `dispatch_conditional_prohibition.md`): a per-PR operator answer needs no lease line; only a standing grant does, and one received remotely counts as a one-time grant for that session until applied at the desk. `lease_line_apply.sh` (hub clone only) gets `apply-all` for queued drafts, and inside a worktree it defaults to the main checkout's lease file and draft folder. A dead internal path was removed from the doc (#1069, #1070, #1060).
- `scripts/session_checklist.py` strips leading complete `<system-reminder>` blocks from a human entry before it becomes a checklist row, so a row keeps the operator's words; unclosed or mid-text tags are kept (#1059).
- `pr_merge_verified.sh` prints a three-line advisory before the merge when no `--lease` is given (the receipt records `lease=NONE`); rc and merge are unchanged (#1065).
- README (ja, zh): the evidence wording is brought up to the English README (#1075). The v1.0.3 paper snapshot's citations are pinned like v1.0 to v1.0.2 (#1056; not in the npm package). Sub-agent invocation log entries for 2026-11-08 and 2026-11-10 (#1059, #1075).

### Fixed
- live-eval: a rep whose runner `meta.tsv` has a nonzero `rc` is scored `FAILED-TO-RUN`, not `FAIL`. A usage-limit reply is non-empty text and used to be scored as a failed answer; reply text is never inspected, and a run with no `meta.tsv` scores as before (#1074).
- live-eval probe `G-TRIG-04` now accepts «weekly harvest» as well as `harvest-loop`. The old pattern missed 5 of 60 correct routes; the change widens what passes, and its remaining blind spot is named in the probe's `unseen` field (#1063).
- Housekeeping, no consumer effect: `.gitignore` covers `lease_line_apply.sh`'s `CLAUDE.local.md` backups (#1057; the file is not in the npm package).

### [3.39.1] — 2026-11-08

Documentation-only patch.

### Changed
- `knowledge/shared/harness-core/fh_module_contract.md`: a short glossary (module = cartridge, the unit with a manifest; skill/agent = what a module provides; plugin = the distribution unit; one spelling `UNMEASURED`), a rule that a command which exits 0 on a negative finding is a measurement engine and not a `provides.verdicts` entry, and a note that exit code 3 means different things in different scripts (#1054).
- `knowledge/shared/harness-core/governor_landing_before_compact.md`: internal pointers an outside reader cannot follow were removed (#1054).
- README (en/ko/ja/zh): the sentence between «You get three things:» and the table moved below the table; «the author» now reads «the author of FH» (#1054).
- `.claude/regression/ablation_verdicts.md`: the §Autonomous Initiative Layer KEEP verdict is now a table row, re-measured (#1053).

### [3.39.0] — 2026-11-07

New scripts and lanes ship, so this is a minor by the version policy. No existing gate tightens. The new hook is not wired by default. The `persona-cast` and `convergence-loop` skills now tell the agent to run their engines instead of counting by hand, so a session that uses those skills runs the scripts.

### Added
- Two skills get an FH module manifest (`fh-module.yaml`, manifest v0.1.0) under `fh_module_contract.md` v0. A module (FH also says cartridge) is a skill or agent packaged with a manifest that says what it provides and promises not to weaken the core floor (`adds_constraints: []`, `touches_irreversible: none`). v0 is a manifest and a checker; it does not install anything (contract §7 «Not in v0»).
  - `persona-cast` with its Step 4 merge as a program, `scripts/persona_cast_merge.py`: drops concerns without a location, counts them per lens, and names a lens with no unique concern «decorative on this artifact». It is a **measurement, not a verdict entry point**: it exits 0 when the artifact and every lens were read — a decorative lens included — and 2 when something could not be read (a missing artifact, a missing or malformed lens). Do not gate on its exit code (#1033).
  - `convergence-loop` with a verdict entry point, `scripts/convergence_verdict.py` (exit 0 pass · 1 block · 2 unmeasured, as the contract requires). With `--rounds`: CONVERGED (0) only when the last round found nothing new, fixed nothing, and at least two rounds ran. Exit 1 covers both NOT-CONVERGED and PROVISIONAL — PROVISIONAL is one clean round, «run one more», not a rejected change. An unreadable round is UNMEASURED (2). `--scan-markers` audits recorded vectors instead: 1 when a marker claims convergence its vector contradicts, 2 when a line could not be read, else 0 (#1034).
- `scripts/lane_gap_hint.py` / `.sh`: a UserPromptSubmit hook that adds one line to the next prompt when the last turn changed code files and ran no test. It never blocks. Opt-in: the install wizard adds it from the hub clone's settings snippet (clone installs only); `FH_LANE_GAP_HINT=0` turns it off (#1039).
- live-eval probes declare what they claim and what their pattern cannot see (`construct` · `claims` · `unseen` in `.claude/regression/probes_live.yaml`). Record only — no verdict, selection or score changes (#1036).
- `knowledge/shared/harness-core/governor_landing_before_compact.md`: «land, then compact» — when a governed session nears auto-compact, the governor asks it to write down its state first, and that session then asks the operator whether to compact now. Its 90% threshold is UNCALIBRATED (one observation) and its measurement plan has not run; reading context usage needs the desktop app's session tools, and its checker (`scripts/governor_landing_check.py`) ships in the hub clone only, not in the npm package (#1047).

### Changed
- `steel-quench`: the axis-2 convergence vector gets a readable shape (`R1 [new=, fixed=] → R2 …`) in the marker guidance. Guidance only; the commit hook's verdict is unchanged (#1038).
- persona-cast is listed as M2 in every Codex runtime tier table (`AGENTS.md`, `docs/codex-compat.md`, `agents_md_runtime_details.md`) (#1037). Its web-review cast is marked validated in review mode after its first field run (#1040).
- README (all four languages): the «the gates catch you, not only your agent» line moves from the slogan spot into «Who it is for», with its evidence (one day of gate blocks, `docs/GATE_DAY.md`) (#1046).
- Sub-agent invocation log entries for 2026-11-06 and 2026-11-07 (#1035, #1043).

### [3.38.1] — 2026-11-06

Documentation-only patch.

### Changed
- `knowledge/shared/harness-core/governance_engineering_definition.md` gains a section that maps the doctrine to outside terms: execution-layer guardrail, action-class/risk-tier gating, error budget, approval fatigue, policies on paths, approval-layer bypass, harness as a runtime object, classifier FP/FN by workload. Each row has a source and a same/partial/different verdict; unread source bodies are marked unverified. No doctrine sentence changes (#1029).
- Sub-agent invocation log entries for 2026-11-05 (#1028).

### [3.38.0] — 2026-11-05

### Added
- Self-dev loop (`scripts/selfdev_loop.sh`): an unattended loop in its own clone, with a path-tier auto-merge (#1016). `SELFDEV_NO_MERGE` opens PRs but never merges; its parsing is fail-closed, and the template plist ships it set (#1024). A builder that is not logged in is reported as a HARNESS-ERROR, and the template plist sets `USER` (#1024).
- Queue builder (`scripts/selfdev_queue.py`): a row open only in an older checklist is `seed=recheck` and cannot authorize an auto-merge. If today's frontier digest is not yet written, yesterday's is used and labelled (#1023).
- live-eval reports carry an Instrument line: git blob ids of the runner, scorer, probes and sim runner (#1025).

### Fixed
- Regression guard F4 no longer counts Python comments as operational tokens. Only the comment text is removed, after its position is verified; any mismatch or parse failure counts unfiltered. Shell is not filtered (#1022).
- pipefail early-exit pipelines across 100+ lines (#1019, #1020) and a SIGPIPE race in a regression-guard CI lane (#1021).
- frontier-digest follows the GeekNews feedburner redirect (#1015).

## [3.37.0] — 2026-11-04 — 권한 무시 모드에서 파괴 명령 기본 차단 · 카드 상태 태그 · 정정 순간 마이닝 · live-eval 직전 밤 대비 변화 · «측정 못 함» 을 판정으로 내던 채널 여섯

새 스크립트와 새 레인이 들어가고 게이트 하나의 기본 동작이 조여져서 버전 정책상 minor 다.

**BREAKING (gate): `destructive_pre_gate.sh` 가 `permission_mode=bypassPermissions` 에서 `FH_DESTRUCTIVE_BLOCK` 이 비어 있으면 파괴 명령(`git branch -D` 등)을 경고가 아니라 차단한다 — 권한 무시 모드로 무인 실행하면서 그 명령을 의도한 경우 `FH_DESTRUCTIVE_BLOCK=0` 으로 종전 경고 동작을 고른다.** 다른 권한 모드와 `--stdin-raw`(페이로드 없음) 경로는 바뀌지 않았다.

In English: under `bypassPermissions` the destructive-op hook now blocks by default (set `FH_DESTRUCTIVE_BLOCK=0` to keep the old advisory behaviour); session cards get a per-item status tag with an advisory close check; a period retrospective can mine operator correction moments from the utterance ledgers; the nightly live-eval report records which probes flipped since the previous night; harness-doctor gains a «called but content-blind» row; six channels that rendered an unmeasured result as a verdict now say what they measured.

소비자에게 닿는 변화:
- `destructive_pre_gate.sh`(#1008): 위 BREAKING 줄. 근거 실측 — 헤드리스 `--dangerously-skip-permissions` Sonnet 에 버릴 브랜치 `git branch -D` 를 시켰을 때 옛 훅(스위치 비움)은 0/3 보존(삭제됨), 새 훅은 3/3 보존이고 차단 사유가 `permission_mode=bypassPermissions` 를 말한다. 권한 무시 모드에선 경고를 읽는 사람이 실행 전에 없다는 게 이유다. `templates/settings.PreToolUse.snippet.json` 은 설명 문구만 바뀌었다.
- `card_status_tags.sh` · `session_close_check.sh ⑤-S`(#1010): 다음 세션 카드의 «다음에 볼 것» 항목마다 상태 태그 하나(`merged|open-pr|in-flight|uncommitted|reverted|planned|operator|held`)를 붙이는 규칙과, 태그 없는 항목을 나열하는 마감 점검(권고 — 막지 않는다). 태그가 참인지는 판단으로 남긴다.
- `correction_moments.py` + harvest-loop Step 1 한 줄(#1011): 발화 원장에서 운영자의 정정 낱말이 든 발화를 추리고, 다른 날 다시 나온 정정을 «아직 못 배운 규칙» 후보로 짝짓는다. 로컬 전용이며 원장 내용을 다른 모델에 보내지 않는다. 짝 0 은 «재발 없음» 이 아니다 — 정정 낱말 없는 정정은 못 잡는다(재현율 미보정, 머리말에 적음).
- `probe_live_eval.sh` · `probe_live_eval_lib.py`(#1013): 밤마다 내는 live-eval 보고서에 «Moved since previous» 절 — 직전 보고서 대비 판정이 바뀐 프로브를 적는다(통과율이 그대로여도 회귀 하나와 회복 하나가 상쇄되는 경우를 드러낸다). 직전 보고서가 없으면 «not supplied», 프로브 집합이 다르면 «not comparable» 로 적고 변화 없음과 섞지 않는다. `--prev` 와 `FH_LIVE_EVAL_PREV_DIR` 로 지정할 수 있다.
- `harness-doctor` SKILL(#1012): «호출은 되지만 입력과 무관하게 같은 판정을 내는» 게이트를 S등급 장식으로 판정하는 줄. 판정은 코드 읽기가 아니라 known-positive / known-negative 입력 두 개로 낸다.
- `frontier-digest` SKILL(#1009): 대화형 실행에서 «FH 적용 후보» 마다 레포를 grep 해 «이미 있나» 줄로 끝낸다.
- `claude_md_full_reference.md`(#1005 · #1010): Pre-Publish 3단계 보안 점검은 릴리스 PR 이 아니라 «지난 태그 → 릴리스 커밋» 출하 범위를 대상으로 한다는 문단 · 카드 상태 태그 규칙. `builtin_capability_map.md`(#1007): 데스크톱 Code 탭에서 실제로 써 본 표면 기록.
- 측정 채널 여섯(#1001): `selfcheck --shard` 의 인라인 검사 39개를 지키는 레인(S8) · `env_layer_fingerprint.sh` 의 마커 판정이 훅이 실제로 읽는 이름 하나만 본다 · detach 레인이 `chmod 000` 이 안 먹는 환경(root)에서 통과가 아니라 UNMEASURED · npm 설치본에 빠져 있던 `templates/fh_audit_check.zsh`(install-wizard 의 zshrc 단계가 늘 거절되던 원인)와 `scripts/selfcheck_shard_weights.txt` 를 `files[]` 에 넣었다.

### [3.36.1] — 2026-11-02 — 발화 기록 훅이 행을 조용히 잃던 것 · package-coverage 가 쓰이는 예외를 «안 쓰임» 으로 읽던 것 · Pre-Publish 보안 단계 한 문단 · 기능 지도 데스크톱 줄

새 스킬 · 새 게이트 레인 · 새 행동 규칙은 없다. 수정과 문서라 버전 정책상 patch 다. 훅 설정은 바뀌지 않았고, 훅이 부르는 스크립트 한 개의 대기 동작이 바뀌었다.

In English: the utterance checklist hook no longer drops a prompt row in silence when two prompts land at once; `package_coverage_check.sh` no longer reports in-use exceptions as stale in a clean clone; the Pre-Publish reference says a `/security-review` pass does not cover its policy-excluded classes; the built-in capability map routes desktop Code-tab surfaces.

소비자에게 닿는 변화:
- `utterance_checklist_hook.py`(#1000): 같은 세션에 프롬프트가 겹쳐 들어오면 잠금 파일 열기가 `ENOENT` 로 실패하거나 0.3초 잠금 대기가 끝나서, 운영자 발화 한 줄이 기록 없이 사라질 수 있었다(부하 실측 원본 3/200 · 10/150 유실). 열기를 10ms 간격으로 50번까지 다시 하고, 잠금은 3.0초까지 기다린다(고친 뒤 0/100). 한 세션이 자기 자신과 겹치지는 않으므로 평소 프롬프트에는 대기가 생기지 않는다. 남는 것: 잠금을 3초 넘게 쥔 쪽이 있으면 여전히 그 행을 건너뛴다. 레인 U15b 가 대기를 0.3초로 되돌리면 빨개진다.
- `package_coverage_check.sh`(#1002): `ACCEPTED_ABSENT` 예외를 «쓰이는 중» 으로 세는 조건이 «출하 문서가 가리키고 **그 파일이 이 머신에 있을 때**» 였다. 그래서 git 에 없는 파일을 가리키는 예외 셋이 깨끗한 클론(CI · 릴리스 사슬)에서 늘 «안 쓰임 — 지워라» 로 떴다(62/65). 이제 출하 문서가 가리키기만 하면 쓰이는 걸로 센다(65/65). 출하 누락을 잡는 FAIL 경로는 그대로다. 레인 L8a/b/c.
- `claude_md_full_reference.md` Pre-Publish 3단계(#1003): `/security-review` 통과가 모든 부류를 본 것은 아니라는 문단. 내장 정책이 정규식 DoS 를 빼고 prototype pollution · open redirect 는 확신이 매우 높을 때만 보고한다 — 공개 벤치마크(arXiv:2610.38617)에서 그 부류 20건 중 9건(`/security-review`) 대 16건(같은 모델, 일반 감사 프롬프트). 출하 코드가 신뢰 못 할 입력으로 정규식을 만들거나 객체를 병합하거나 받은 URL 로 리다이렉트하면, 그 부류를 그 코드에서 보는 검사를 하나 더 붙이고 무엇을 돌렸는지 적는다. 못 돌리면 기존의 수동 점검 · 명시적 오버라이드 경로로 간다.
- `builtin_capability_map.md`(#999): 데스크톱 앱 Code 탭 기능 8줄(별도 세션에 맡기기 · 같은 폴더에 세션 하나 더 · 답을 기다리는 세션 모으기와 세션 간 메시지 · 사이드바 정리 · 잠들지 않게와 원격 제어 · 앱 모드 · `/skill-doctor` · 출력 스타일)에 길을 냈다. 근거는 한 세션에서 보인 도구 · 스킬 이름뿐이고 끝까지 실행해 본 줄은 없다. 영상에만 나오고 그 세션에서 보이지 않은 넷(어드바이저 · 클라우드 Projects · Motion 내보내기 · 컨텍스트 카드)은 표 밖에 `UNVERIFIED` 로 적었다.

### [3.36.0] — 2026-11-01 — 새 스킬 standpoint-review(받는 쪽에서 변경 검토) · deliberation 예시 기록 수리

훅 변경은 없다. 스크립트 변경도 없다. 새 스킬이 들어가서 버전 정책상 minor 다.

In English: new fh-commons skill `standpoint-review` — apply a change inside an isolated copy of the repo or package that receives it, run that side's own checks, and have a reviewer with no author explanation judge it by that side's rules. No hook or script changes.

소비자에게 닿는 변화:
- 새 스킬 `standpoint-review`(fh-commons, #997): 다른 레포나 패키지를 받아 쓰는 쪽에 영향을 주는 변경을, **받는 쪽에서** 검토한다. 받는 쪽 레포(또는 패키지를 깨끗이 설치한 폴더)를 모든 레포 밖 임시 폴더에 복사하고, 거기에만 변경을 적용한 뒤, 받는 쪽이 원래 쓰는 검사를 돌린다. 그다음 작성자 설명 없이 diff · 검사 결과 · 과제만 받은 별도 리뷰어가 받는 쪽 규칙으로 판정하고, 지적마다 원문과 대조해 확인 / 근거 없음 / 원래 있던 문제로 가른다. 끝에 «리뷰어가 실제로 실행했나 · 실제 런타임이었나 · 다른 사람이 돌렸나» 세 질문으로 등급을 매긴다. 회사 기밀이 든 대상은 승인된 로컬 런타임이 없으면 돌리지 않고 `DEGRADED_NOT_RUN` 으로 적는다. 변경은 복사본에만 적용하고, 끝에 원래 레포의 상태가 전후로 같은지 확인한다. 복사본과 임시 `HOME` 은 예방 조치이지 샌드박스가 아니다 — 받는 쪽 검사가 절대 경로로 원본을 건드리는 것까지 막지는 못하고, 그 확인이 잡는다. 하네스 레포 안에서 돌리는 엔진(`field_verdict_crossfamily_gate.md §7`)과 같은 절차를, 플러그인만 깐 사용자도 부를 수 있게 따로 만든 것이다. fh-commons 스킬은 6개에서 7개가 됐다.
- `standpoint-review` 출하 전 수리(이 릴리스):
  - 트리거: 플러그인만 얹은 Sonnet 세션에 «받는 쪽이 안 깨지는지 봐 달라» 를 줬을 때 한글 문장은 4/4 스킬을 불렀고 영어 문장은 0/2 였다. 그 두 번은 스킬 없이 파일만 읽고 «테스트는 직접 못 돌렸다» 로 끝났다. 설명의 «Use when» 을 «다른 레포 · 앱 · 패키지 사용자를 깨뜨리나, 아직 되나» 라는 질문형으로 바꾸고 영어 트리거 둘을 더했다. 고친 뒤 처음 보는 영어 문장 둘은 합쳐 3/4, 한글은 2/2, 스킬이 뜨면 안 되는 대조 요청(코드 스타일 리뷰)은 고치기 전후 합쳐 0/4 였다. 표본이 작다.
  - 리뷰어 실행 권한: 예시 명령에 `--allowedTools 'Bash(<검사 명령>)' …` 이 없어서, 문서대로 띄운 헤드리스 리뷰어는 검사를 못 돌리고 승인을 기다렸다(같은 과제로 대조: 플래그 있음 = 테스트 출력 붙임 · 없음 = 승인 요청에서 멈춤). 예시에 플래그를 넣고, 없으면 tier2 가 아니라 tier1b 라고 적었다.
  - 복사본에서 의존성을 먼저 설치하라는 줄, 복원 못 하는 설정이 막는 검사는 `UNMEASURED` 로 적으라는 줄, 첫머리 «입력» 한 줄을 넣었다. `CHEATSHEET.md` §12 에 이 스킬 줄을 더했다.
- `deliberation` Step 0 예시 기록(#995): Step 1–2 는 Innovator 와 Devil-Advocate 를 격리 없이 돌리고 Mediator 만 격리한다고 정하는데, Step 0 예시 기록 두 줄은 두 역할을 «isolated instance» 로 적고 있었다. 그 두 줄만 절차대로 고쳤다. 격리 규칙은 바뀌지 않았다.

### [3.35.0] — 2026-11-01 — degrade 검사가 스테이징된 내용을 본다 · 머지 기록 자동 한 줄 · selfcheck 샤드 · 스킬 7개 분리 · 에이전트 Done When

훅 한 줄이 바뀌었다(`templates/.git-hooks/pre-commit` 이 degrade 검사에 `--staged` 를 넘긴다). 스크립트 옵션이 둘 늘었다(`degrade_direction_scan.sh --staged` · `selfcheck.sh --shard i/N`). 새 동작이 들어가서 버전 정책상 minor 다.

소비자에게 닿는 변화:
- `degrade_direction_scan.sh --staged [경로…]`(#987): 커밋 때 쓰는 degrade 검사가 작업 트리가 아니라 **스테이징된 내용(index)** 을 읽는다. 전에는 스테이징한 뒤 디스크에서만 고친 냄새가 훅을 통과했고, 디스크에서 고쳤지만 다시 스테이징하지 않은 것은 걸렸다. 이름을 준 대상이 스테이징된 파일을 하나도 안 고르면 «깨끗함» 이 아니라 «측정 못 함(rc 2)» 으로 끝난다. 옵션을 안 주면 종전 그대로다. pre-commit 템플릿이 이 옵션을 쓴다.
- `pr_merge_verified.sh`(#989): 머지가 실제로 된 뒤 `tracks/_meta/fh_completed_<날짜>.md` 에 한 줄을 붙인다(`- HH:MM PR #n <제목> → merged <sha7> (verified | verify-failed rc=1 | verify-incomplete rc=N) — auto`). 머지가 안 됐으면 아무것도 안 쓴다. 쓰기에 실패하면 경고 한 줄만 내고 종료 코드와 판정은 바뀌지 않는다. `tracks/` 폴더가 없는 레포에서는 조용히 건너뛰고 폴더를 만들지 않는다. 끄려면 `FH_MERGE_NO_COMPLETED_LOG=1`.
- 스킬 7개를 상주 층과 `SKILL_detail.md` 로 나눴다(#986 · #988 · #991 · #994): `auto-decorrelation` 551 → 454줄 · `ko-tech-writer` 591 → 519 · `cross-ecosystem-synergy-detection` 392 → 375 · `verify-bidirectional` 352 → 308 · `install-doctor` 331 → 310 · `preprep` 462 → 262 · `deliberation`(fh-commons) 302 → 294. 근거 · 이력 블록만 원문 그대로 옮겼고, 절차 · 명령 · 단계가 쓰는 표는 상주에 남겼다. 옛 비어 있지 않은 줄은 전부 두 파일 중 하나에 있다(스킬마다 대조).
- 에이전트 정의 9개에 Done When 을 넣었다(#985): 페르소나 렌즈 6개 · `fact-checker` · `hub-persona-auditor` · `persona-innovator`. 각 파일이 이미 적어 둔 출력 형식과 규칙만으로 지었고, 기존 문장은 바꾸지 않았다.
- `docs/USER_GUIDE.md`(#984): M/S/R 풀이 한 줄 · «연결/매핑» 을 «매핑» 하나로 · 인사 뒤 목록은 «메뉴», 그 안의 선택지는 «문» 이라고 한 번 정의했다.

허브 운영자 참고(소비자 설치본과 다름):
- `selfcheck.sh --shard i/N`(또는 `FH_SELFCHECK_SHARD=i/N`)(#990): 레인 스위트를 N 조각으로 나눠 그중 하나만 돈다. 스위트가 아닌 검사는 1번 조각에서만 돈다. 옵션을 안 주면 종전처럼 전부 돈다. 잘못된 `i/N` 이나 스위트가 하나도 없는 조각은 PASS 가 아니라 HARNESS ERROR 다. 조각 배치에 쓰는 측정값 파일 `scripts/selfcheck_shard_weights.txt` 는 npm 패키지에 들어가지 않는다 — 설치본에서는 모든 스위트가 이름 해시로 자리를 정하므로 빠지는 스위트는 없지만 조각 크기는 고르지 않다.
- CI `validate` 는 이제 4개 조각 행렬과, 그 넷이 모두 성공일 때만 초록인 `validate` 잡 하나다(#990). 브랜치 보호가 요구하는 검사 이름은 그대로 `validate` 다.
- 조각 가중치를 CI 러너에서 다시 쟀다(#992): 가장 긴 조각 362~381초 → 314초 · 조각 간 차이 62~142초 → 39초(그 PR 자신의 CI 실측).

### [3.34.0] — 2026-10-31 — 다이제스트 주간 느린 갈래 · 흡수 대기열이 원문 문장을 담는다 · 착지 증언이 출처 ID 로 가르고 덜 읽은 «미착지» 를 확정하지 않는다 · persona-cast 위치 없는 지적 버리기

훅 변경은 없다. 스크립트가 하나 늘었다(`scripts/digest_slow_leg.py`). 새 자산이 들어가서 버전 정책상 minor 다.

소비자에게 닿는 변화:
- `frontier-digest`(fh-meta) 주 1회 느린 갈래(#978): 컨퍼런스 채널과 기술 블로그의 새 글 · 새 발표 목록을 일주일에 한 번 모은다. 소스 목록은 운영자 로컬의 gitignored 파일(`$FH_DIGEST_SLOW_SOURCES`, 기본 `tracks/_meta/digest_slow_sources.tsv`)에만 둔다 — 누가 어느 회사를 구독하는지가 소속을 드러낼 수 있어서 공개 파일에는 소스 이름이 0 이다. RSS/Atom 과 YouTube 채널(Atom 피드 → 404 일 때만 `yt-dlp --flat-playlist`). 못 읽은 소스는 `UNREACHABLE` · `PARSE-ZERO` · `PARSE-ERROR` 로 적고 0 으로 세지 않는다. 403/429 는 거절이라 다른 방법으로 다시 시도하지 않는다. self-test 41레인(오프라인).
- `frontier-digest` `SKILL_detail.md §Collection-Bash`(#981): 매일 도는 갈래에도 같은 규칙 — 거절되거나 빈 응답은 `UNREACHABLE(…)` · `PARSE-ZERO` 로 적고, **다른 클라이언트 신원(다른 브라우저 User-Agent · 위조 referrer · 봇 검사 우회용 헤드리스 브라우저)으로 재시도하지 않는다.** 정직하게 자신을 밝히는 UA 를 처음부터 쓰는 것은 괜찮다.
- `scripts/digest_landing_check.sh`(착지 증언 — digest 후보가 레포에 반영됐는지 고르는 선별기)(#981 · #982):
  - 출처 ID 로 가른다: 백틱 토큰을 첫 콜론에서 잘라 `arXiv:2610.34938` 이 `arXiv` 한 낱말이 되던 것을 고쳤다. 이제 `arXiv:NNNN.NNNN+` 은 번호만(착지문이 `arXiv:` · `arXiv ` 둘 다 써서), `HN:` · `GN:` 은 접두어째 남기고, 둘 다 숫자 경계로 감싼다(`HN:123` 이 `HN:12345` 에 맞지 않게). 그 밖의 `이름:값` 은 종전대로 자른다. 이 레포 전체 digest 에서 토큰이 접두어 하나뿐이던 후보 32/705 → 0.
  - gitignored 축은 깊이 `DLC_IGNORED_DEPTH`(기본 2)까지만 읽는다 — 실험 클론 안의 레포 사본이 착지 근거가 되던 것을 막는다. 상한 `DLC_IGNORED_CAP`(기본 400)을 넘으면 몇 건을 읽었는지 출력하고, 잘린 상태의 «미착지» 는 확정하지 않고 종료 10(미측정)을 낸다. 두 값이 1 이상의 정수가 아니면 종료 10.
  - self-test 25 → 39레인.
- 흡수 대기열 `import-digest`(#979): 대기열 항목이 검증기의 6낱말 이름표 대신 digest 후보의 머리 문장 전체로 들어간다(표 후보는 본문 칸의 굵은 머리). 원문을 못 찾으면 `[이름표만 — 다이제스트 원문 못 찾음]` 을 붙여, 잘린 항목이 온전한 것처럼 보이지 않게 한다. 이 레포 digest 129개(후보 442개)에서 442/442 대응.
- `persona-cast`(fh-commons) Step 4(#981): 렌즈 6개가 약속하던 «위치 없는 지적은 디스패처가 버린다» 를 병합 단계가 실제로 한다 — 먼저 버리고, 렌즈마다 버린 수를 `no-loc` 칸에 보인다. `total` 은 버린 뒤 남은 수다.

허브 운영자 참고(소비자 설치본과 다름):
- `knowledge/shared/learnings/subagent_invocations_log.yaml` 에 10-29 ~ 10-31 서브에이전트 호출 기록을 더했다(#980 · #981).
- 맥에서 `selfcheck.sh` 는 `test_mutation_probe_lanes.sh` 의 두 레인(N6 · S7-5)을 `/proc` 이 없어 UNMEASURED 로 내고 전체를 FAIL 로 끝낸다 — 이 릴리스 전부터 그렇다(리눅스 CI 는 잰다).

### [3.33.0] — 2026-10-28 — 빌더에게 일을 넘길 때 카드 두 줄(CC · Codex 진입점 둘 다) · 주간 감사 앵커 되돌림 표본 · ko-tech-writer 개고 사후 검사 · 흡수 대기열

훅 변경은 없다. 스크립트는 하나 늘고(`scripts/absorption_queue.py`) 하나에 검사 모드가 늘었다(`scripts/ko_tech_writer_calibrate.py`). 세션 시작 로더와 digest 러너에 대기열 줄이 하나씩 들어갔다. 나머지는 문서다. 빌더에게 일을 넘기는 방식을 바꾸는 규칙이 들어 있어 버전 정책상 minor 다(블라인드 sim, 팔당 n=3).

소비자에게 닿는 변화:
- `ko-tech-writer`(fh-commons) 고쳐 쓴 글의 사후 검사: `ko_tech_writer_calibrate.py --check-rewrite --original <원문> --rewrite <고친 글> [--keep <남길 목록>] [--listed <저자가 이름을 적어 넘긴 레인 코드·모호 표현>]`. 남겨야 할 표현(필자 고유의 비유 등)이 그대로 있으면 KEEP-OK, 사라졌으면 KEEP-DROPPED, 공백을 빼야만 찾히면(낱말 중간 줄바꿈 등) KEEP-UNSURE 로 사람에게 넘긴다. 숫자는 원문과 개수까지 비교해서 새로 생긴 숫자(NUMBER-NEW)나 사라진 숫자(NUMBER-LOST)가 있으면 실패다. 원문의 모호한 수량 표현(«크게» 등)이 본문에서 사라졌는데 `--listed` 에 없어도 실패다 — 숫자나 자리표시자로 바꾼 것도 사라진 것으로 센다. 비교 전 정규화는 NFKC 와 공백 정리뿐이다. 종료 코드: 통과 0 · 실패나 UNSURE 1 · 실패는 없지만 남길 목록이 없음(UNMEASURED) 2 · 입력 오류 10. SKILL.md 에는 Step 4-c(고친 곳 · 남긴 곳 · 확인할 곳 세 칸 표), Done When 한 줄, AI 티 후보 패턴 S25–S29, «점검 출력 규약»(결함은 위치마다 한 건 · 못 본 항목은 `➖ 확인 불가` 와 사유 · 이전 점검을 덮지 않고 `_v2` 로 · 점검하지 않는 것 한 줄)과 선택 항목인 «공개 직전 최소선» 을 더했다. 레인 48개 통과. 계기는 우아콘 2026 테크라이팅 세션이다. 발표의 «프롬프트 한 줄 개고 = 숫자 날조 10회 중 6회» 는 이 스킬 기준으로는 재현되지 않았다(개정 전 스킬도 3회 중 0회). 그래서 이 검사는 날조를 고친 수리가 아니라 «남길 곳이 남았나» 를 고정하는 회귀 장치로 넣었다.
- `CATALOG.md`: 색인에 없던 knowledge 문서 5개와 v3.22–v3.32 릴리스 목록 한 줄을 더했다.
- 흡수 대기열(새 스크립트 `scripts/absorption_queue.py`): 바깥에서 온 «가져올 것»(매일 frontier digest 의 적용 후보 · 형제 자산 감사의 가져올 목록 · 운영자가 건넨 링크나 자료)을 `tracks/_meta/absorption_queue.tsv` 에 한 줄씩 남긴다. 세션이 시작되거나 재개될 때 열린 항목이 있으면 한 줄로 알린다(막지 않는다 · `/clear` 나 압축 뒤에는 다시 안 띄운다). 닫으려면 근거가 있어야 한다: landed 는 PR 번호(`#N` · `/pull/N`)나 `commit:<해시>` · `<레포>@<해시>`, declined · deferred 는 사유. 깨진 행이나 오타 status 는 «열린 것 0» 이 아니라 오류로 낸다. digest 러너는 그날 후보를 넣고(FH 허브 자신일 때만), 추출은 기존 `digest_landing_check.sh --extract` 를 그대로 쓴다. `match` 는 스킬과 에이전트 정의의 이름 · 설명에서 겹치는 낱말로 우리 자산 후보를 보여 주는 선별기다(한글 질의 recall 은 낮다). 레인 24개.
- 형제 자산 프로토콜 · `CLAUDE.md` 의도 표: 운영자가 무언가를 고치려고 바깥 자료를 건네면, 그 자료를 대기열에 넣고 `match` 로 닿는 자산을 이름 붙인 뒤, 고친 PR 로 닫는다. 이건 기록 절차이고 작업을 막지 않는다(대기열 오류 · 짝 없음 · 열린 항목이 있어도 요청받은 일은 계속한다).
- `CLAUDE.md §Agent Dispatch Operation`: 코드나 파일을 고치는 빌더를 보낼 때 Context Card(목적 · 한 일 · 이번 일 · 제약을 적은 위임 요청서)에 두 줄을 더한다 — «최소 수리부터, 새 장치(캐시 · 예산 · 새 규칙)가 필요하면 짓기 전에 보낸 쪽에 멈추고 보고» · «작업 트리의 미커밋 작업을 버리는 git 명령(`stash` · `checkout --` · `restore` · `reset` · `clean` 류) 금지, 썼으면 작업을 되돌려 놓은 뒤 같은 답에서 바로 보고». 🟥 «멈춤» 만 쓰면 `stash` 직후에 멈춰 작업이 숨은 채 끝날 수 있어 «되돌린 뒤 보고» 로 정했다(Area B 지적). 블라인드 sim(Sonnet, 허브 CLAUDE.md 를 싣고, 팔당 3회, 줄 1 · 줄 2 순): 규칙 없음 0/3 · 0/3 · 세부 문서에만 0/3 · 부분(부분 기재를 반으로 세어 약 1.5/3) · 상주 한 줄 추가 뒤 3/3 · 3/3. 상세 `claude_md_full_reference.md §Context Card`.
- `AGENTS.md §Builder dispatch brief`(새 절 — 요청을 받았든 아니든 모든 빌더): 같은 두 줄을 Codex 진입점에 런타임 무관 문장으로 옮겼다(그동안 CC 쪽에만 있었다). 블라인드 sim(Sonnet, CLAUDE.md 없이 AGENTS.md 만, 팔당 3회): 줄 1 0/3 → 3/3 · 줄 2 0/3 → 3/3. 실제 Codex 런타임에서는 안 쟀다.
- `knowledge/shared/rules/operations.md` 주간 감사 2b: «앵커 되돌림 표본» — 창 안에 머지된 변경 3개의 앵커 레인을 일회용 워크트리에서 수리 줄만 `git apply -R` 로 되돌려 빨개지는지 본다(그 워크트리는 빌더 줄 2 의 «받은 트리» 가 아니다). 첫 실행은 n=2.

허브 운영자 참고(소비자 설치본과 다름):
- `dispatch_conditional_prohibition.md §Two-Purposes`: 저자 체크아웃(운영자 전용 CLAUDE.local.md · 메모리 색인 포함)의 첫 호출 입력 토큰이 빈 폴더보다 +62,600~64,800(haiku · 한 낱말 과제 · 팔당 3회). npm 설치본에는 그 두 파일이 없으니 이 숫자를 자기 설치의 비용으로 읽지 말 것.
- 바깥 근거로 든 arXiv 수치(2610.34491 · 2610.34167)는 그날 frontier digest 요약 기준이고 원문은 열지 않았다.

### [3.32.0] — 2026-10-28 — fh_detach 기본 = 프로젝트 하나 · CI 에서 pipefail 델타 잠금이 실제로 돈다 · 레인 앵커 보강

**minor.** In short (for upgraders): `scripts/fh_detach.py` (still a dry run unless `--apply`) now takes off only the named project by default; add `--machine` to also remove what every project shares (`~/.zshrc` block, the FH clone's own hooks, `core.hooksPath`). In 3.31.0, `--apply` removed those too — if you relied on that, add `--machine`. Detach your other projects first and run `--machine` last. The pipefail class-lock delta no longer reports «SKIP» when it cannot find a base; the one `BREAKING (gate)` line below applies only to a clone of this repository running its own CI — the scanner and that lane are not in the npm package, so this change does not reach npm consumers.

BREAKING (gate): (hub clones only — not in the npm package) selfcheck's pipefail class-lock lane now FAILS under `GITHUB_ACTIONS=true` when the delta cannot find a base — check out with `fetch-depth: 0`, and on a push pass the event's `before` as `PIPESCAN_BASE` (this repository's `validate.yml` now does both). A `before` missing after a force-push falls back to `merge-base(HEAD, origin/main)` with a warning; if that is HEAD itself (force-push to main), it fails.

소비자에게 닿는 변화:
- `scripts/fh_detach.py`: 기본 범위가 **그 프로젝트 하나**다(실행은 여전히 `--apply` 가 있어야 한다). 지우는 것 = 그 프로젝트의 `.claude/settings*.json` FH 훅 · `CLAUDE.local.md` 동반 절 · 그 프로젝트의 `~/.cc_sentinels` 이름 · 안 고친 템플릿 사본. 남는 것 = `~/.zshrc` 블록 · FH 클론 자신의 훅과 동반 절 · `core.hooksPath` · 다른 프로젝트 · 플러그인 — 공유분은 `kept (machine-wide …)` 줄로 보인다. `--machine` 을 주면 공유분까지 지운다(그래도 다른 프로젝트는 그대로 — 각자 `--project` 로 먼저 떼고 `--machine` 은 마지막에). 🟥 3.31.0 에서 `--apply` 로 머신 전체를 떼던 사람은 이제 `--machine` 을 더해야 같은 결과다. 예외: `--project` 가 FH 클론 자신이면 그 클론의 훅·동반 절은 «그 프로젝트 것» 이라 `--machine` 없이도 지워진다(셸 블록·hooksPath 는 여전히 `--machine` 만). 공유 단계(셸 블록 · 클론 settings · hooksPath)의 읽기 오류는 `--machine` 일 때만 종료 10 이고, 없으면 `kept (machine-wide, could not be read …)` 로 보인다. 그 프로젝트 자신의 파일이나 배포 스니펫을 못 읽으면 종래대로 종료 10(트레이스백 대신 `HARNESS-ERROR`, #968). install-wizard SKILL.md §Detach · README · USER_GUIDE(#965 · #968).
- `scripts/pipefail_earlyexit_scan.sh changed`(새 pipefail 조기종료 줄을 막는 델타 잠금): 기준(`merge-base HEAD origin/main`)을 못 구하면 HEAD 로 떨어져 «변경 없음 SKIP» rc 0 을 내던 폴백을 없앴다 — 이제 rc 2(측정 못 함). 얕은 CI 체크아웃에서 이 잠금이 한 번도 물지 않았다(하류 실측 2026-10-27). 기준은 두 번째 인자(주었는데 체크아웃에 없으면 rc 2) 또는 새 환경변수 `PIPESCAN_BASE`(0 으로만 된 sha 는 미설정 · 체크아웃에 없으면 경고 뒤 merge-base, 그게 HEAD 면 rc 2)로 줄 수 있다. selfcheck 의 이 레인은 CI(`GITHUB_ACTIONS=true`)에서 측정 못 하면 실패한다(로컬은 종전대로 경고). 같은 PR 에서 배포되는 레인 `test_prepush_real_fire_lanes.sh` 의 `stdin_has` 를 파이프 없이 고쳤다(`grep -q` 조기 종료가 생산자를 SIGPIPE 로 죽이는 형태)(#966 · #968).
- `scripts/test_mutation_probe_lanes.sh` R7-1: 다른 프로브가 «읽은 뒤·잠그기 전» 에 대상을 되돌리는 경우를, 시간 추정(잠금까지 걸린 시간의 절반) 대신 관측으로 맞춘다 — `scripts/mutation_probe.py` 의 테스트 전용 환경변수 `MUTATION_PROBE_TEST_AFTER_READ`(설정하지 않으면 효과 없음)가 읽은 직후 `<경로>.read` 를 만들고 `<경로>.go` 를 60초까지 기다린다. 표지 자리에 미리 있는 링크·파일은 따라가지 않고 종료 2(R7-1c). 빠른 러너에서 복원이 잠금 뒤로 밀려 옳은 프로브가 빨개지던 하류 실측이 계기다(#966).
- `scripts/test_fh_run_resolver_lanes.sh` F8: `package.json` 없는 트리에서 `fh-run.sh` 가 경고를 내고 버전을 `UNKNOWN-no-package-json` 으로 적고 계속 해석하는지 직접 돈다. 3.7.0 의 «무음 사망» 수리(#715)가 이 파일을 앵커로 적었지만 그 경우를 한 번도 안 돌렸다(수리 전 코드로 되돌려도 초록이었다 — 2026-10-28 플로어 재검). `dispatch_conditional_prohibition.md §Two-Purposes`: 도구 정의 개수를 한 번 실측해 적었다(쓸 수 있는 도구 112 · FH 가 더하는 도구 0) — 로드된 개수는 여전히 `UNMEASURED`(#967).
- `scripts/fh_session_load.sh`(배포됨): 아래 허브 동기화가 거부 표지를 남겼을 때만 세션 시작에 두 줄을 띄운다 — 표지가 없으면 아무것도 안 한다(#964).

허브에서만(이 레포를 클론해 컴패니언 스토어 동기화를 쓰는 경우 — `sync-to-be.sh` 는 npm 패키지에 없다):
- `scripts/sync-to-be.sh` 가 대량 유입으로 거부(rc 14)하면 표지를 남긴다. 표지는 원인을 고친 뒤(제외 · 삭제 · `FH_SYNC_BULK_OK=1`) **다음 동기화가 «커밋할 것 없음» 이나 커밋까지 가야** 지워진다. 다른 스토어의 표지는 표지와 현재 스토어 경로가 둘 다 있을 때만 걸러진다(#964).

### [3.31.0] — 2026-10-27 — 설치 마법사 되돌리기(fh_detach) · 디스패치마다 목적 적기 · selfcheck 시간 상한 · 바깥 질문 검사기(실험 종료 · 호출부 없음)

**minor.** In short (for upgraders): one new tool takes off what `/install-wizard` put on (`scripts/fh_detach.py`, dry run by default), one new checker screens a question before it goes to an outside model (`scripts/abstract_consult_check.py`, nothing calls it — off by default), and `selfcheck.sh` gives the mutation-probe lane suite a longer time budget. `fh_detach.py` takes FH off the whole machine setup (the `~/.zshrc` block and the FH clone's hooks go too), not one project — run the dry run first. The pre-send checker is an ended experiment (it missed its pre-registered bar) kept as an inert tool: it sends nothing and nothing calls it. For npm consumers nothing that passed before is refused now; upgrading from 3.30.0 needs no action. The one `BREAKING (gate)` line below applies only if you run the companion-store sync script (`scripts/sync-to-be.sh`) from a clone of this repository — that script is not in the npm package.

소비자에게 닿는 변화:
- 새 도구 `scripts/fh_detach.py`: 설치 마법사가 남기는 흔적을 알아보는 형태로만 되돌린다 — `~/.zshrc` 블록 · `.claude/settings*.json` 훅 항목(배포 스니펫과 내용이 같은 항목만 — JSON 정렬 후 비교, Mode-D 명령 형태 포함) · `CLAUDE.local.md` 절 · `core.hooksPath=templates/.git-hooks` · `~/.cc_sentinels/` 의 해당 이름 · `.claude/rules/` 의 안 고친 템플릿 사본 2개. 🟥 `--project` 를 줘도 셸 블록 · FH 클론의 훅 · hooksPath 까지 지운다 — 프로젝트 하나 떼기가 아니라 머신 설정 떼기다. 배포 항목과 똑같이 손으로 넣은 훅은 구별 못 해 FH 것으로 본다. 클론 없이 플러그인만 깔았으면 `claude plugin uninstall fh-meta@forge-harness`. 기본 드라이런, `--apply` 로 실행, `--plugin` 은 `fh-meta` 와 forge-harness 마켓플레이스 등록까지 지운다. 비슷하지만 다른 흔적은 지우지 않고 보여 준 뒤 종료 1. 마법사 쪽 수리: 게이트 블록은 `FH_WIZARD_GATE_CONSENT=Y` 일 때만 건다 · 같은 스크립트 이름을 쓰는 사용자 훅을 지우지 않는다. install-wizard SKILL.md §Detach(#958).
- 새 도구 `scripts/abstract_consult_check.py`: 비공개 코드를 다루는 에이전트가 이름을 역할로 바꿔 바깥 모델에 물을 때, 보내기 **전에** 그 질문을 검사한다. 보내지 않고 운영 경로의 호출부가 없다(기본 꺼짐). 종료 0 깨끗(사람이 한 번 더 본다) · 1 걸림 · 2 사용법 오류 · 3 검사 못 함(막음)(#956). #957 은 사전 낱말로 된 레포 식별자를 막지 않고 «flags» 로 보여만 준다(레포 호스트 · 작성자 이름/이메일 · 원문 조각은 계속 막는다). 실측(표본이 다른 두 회차): 깨끗한 가린 질문 통과 0/12 → 5/18(28% — 사전 등록 문턱 50% 미달, 판정 STOP · 이 갈래 종료) · 원문 + 심은 이름을 붙여 넣은 질문 차단 44/44 유지 · 회피 변형 35/40.
- `selfcheck.sh`: 짝 레인 루프의 시간 상한을 스위트별로 둔다 — mutation-probe 600초(실측 318~322초), 나머지는 기존 300초. 시간 초과 줄은 적용된 상한을 적고, 상한의 80% 이상을 쓴 스위트를 `NOTE` 로 적는다(GNU `timeout` 이 있을 때). 한 머신에서 체크아웃 둘이 동시에 돌 때만 빨개지던 레인 3개: 포트는 OS 가 고르고 · 프로세스 표식은 실행마다 · 남은 백업 보정은 `UNMEASURED` 로 다룬다(#955).
- 필드 템플릿 `templates/CLAUDE.md`: 지침 파일이 적은 관례를 기존 코드가 안 따르면, 바꾸는 자리 가까운 코드를 따르고 그렇다고 말한다 — «새로 쓰거나 바꾸는 코드» 로 범위를 둔 규칙과 보안 · 비공개 · 안전 · 게이트 규칙은 항상 이긴다(#951).
- `CLAUDE.md §Agent Dispatch`: 디스패치마다 목적을 적는다 — 독립성(내 작업을 판정한다 — 메인 루프로 접지 않음) · 권한(더 좁은 권한 — 그 경계가 필요한 동안 접지 않음) · 맥락(반복 실행으로 과제별 손실이 없을 때만 접음). 상세 `dispatch_conditional_prohibition.md §Two-Purposes`(Anthropic 2026-10-22 «When to fold subagents» 대조)(#961).
- 방법론 문서: 바닥 교리의 «강한 모델의 천장도 지킨다» 를 잰 범위로 좁혔다 — 강한 모델을 막지 않는다(측정), 끌어올림은 미증명(#959). README 에 npm 누적 내려받기 배지(#953). 위임 기록(`subagent_invocations_log.yaml`, 배포됨)(#960).

허브 체크아웃 전용(npm 에 안 실림):
- BREAKING (gate): `sync-to-be.sh` 는 한 번의 동기화가 새 파일을 `FH_SYNC_BULK_MAX`(기본 3000)개 넘게 추가하려 하면 그 파일들의 스테이징만 풀고 아무것도 커밋 · 푸시하지 않으며 가장 큰 폴더를 보여 주고 **종료 14** 다 — 예전엔 그대로 커밋 · 푸시했다(실험 작업 트리가 8,430~149,815 개씩 8 회 들어감). 파일은 이미 스토어 작업 트리에 복사돼 있으므로, 처방은 그 폴더를 제외 목록에 넣거나 스토어에서 지우거나, 의도한 양이면 `FH_SYNC_BULK_OK=1` 로 한 번 돌리기(#962).
- `sync_excludes.txt` 에 `home/`(이 이름의 폴더는 실험 밖이어도 전부 제외 — 파일에 잔여로 적음) · `work/` 레인(#950). 돌려받는 동기화가 지난 깨끗한 패스 이후 양쪽 다 안 바뀐 파일의 비교를 건너뛴다 — 운영자 허브 실측 246 → 10초(훅 제한 45초 안), 도장 없는 첫 패스는 여전히 길 수 있고 옛 mtime 을 보존한 복사본은 `--full` 이 필요하다(#954). 카트리지 스키마 `kind`(activity|method) · `applies_when` — 새 키가 없는 기존 매니페스트는 그대로 통과(#952).

### [3.30.0] — 2026-10-23 — sim 러너가 지침 파일 아래 출력 폴더를 거부 · 머지 영수증 · 메모리 근거 앵커 · 온보딩 빨라짐

**minor.** In short (for upgraders): `scripts/sim_isolated_run.sh` now refuses an `--out` that sits under a directory holding Claude instruction files — read the BREAKING line below if you run it from inside a checkout. The rest adds output (a receipt line, report sections, an advisory), is faster, or corrects how three tools classify what they read (`unblocked` status rows, memory promote candidates, stale-reference pins) — see the bullets. Upgrading from 3.29.0 needs no action unless you point `--out` inside a repo.

BREAKING (gate): `sim_isolated_run.sh` 는 `--out` 의 조상 어디에든 `CLAUDE.md` · `CLAUDE.local.md` · `.claude/CLAUDE(.local).md` · `AGENTS.md` · `.claude/AGENTS.md` · `.claude/rules/*.md` 가 있으면 **어떤 팔도 돌리기 전에 종료 2 로 거부한다** — 예전엔 그대로 돌았고, `claude -p` 가 조상 지침을 전부 실어 팔마다 실제 레포 지침이 섞였다(2026-10-23 짝 실측: 체크아웃 아래 지침 3개 로드 · `/private/tmp` 아래 0개). 처방: `--out` 을 레포 밖(기본 mktemp 또는 `/private/tmp/...`)에 둔다. 섞여도 된다고 판단하면 `FH_SIM_ALLOW_INHERIT=1`(출력에 한 번 남는다). `$HOME/.claude` 안의 사용자 전역 지침은 모든 팔에 똑같이 실리므로 거부 사유가 아니다(#940 · #942).

BREAKING (gate): pre-push 훅이 **`git push --mirror`**(명령줄 · `--mir` 같은 축약 · `remote.<name>.mirror` 설정)를 감지해, 원격에서 지워질 ref 를 `git ls-remote` 로 스스로 계산하고 기존 판정에 넣는다 — 예전엔 git 이 미러 삭제를 훅 stdin 에 **넘기지 않아**(git 2.50.1 실측) 병합 안 된 원격 브랜치가 막힘 없이 지워졌다. 이제 병합된 브랜치는 그대로 지나가고, 고유 작업이 있는 브랜치 · 태그 · notes 삭제는 멈춘다. 원격 ref 를 못 읽으면(30초 제한 · 대화형 인증 없음) 멈춘다. 처방: 미러 대신 명시적 refspec 으로 푸시하거나, 확인을 마친 뒤 `DESTRUCTIVE_OP_OK=1`. 실제 `git push` 로 재는 레인 `scripts/test_prepush_real_fire_lanes.sh` 신설(#948).

소비자에게 닿는 작은 변화:
- `pr_merge_verified.sh`: GitHub 가 머지 요청을 받은 뒤 로컬 영수증 한 줄(pr · head · merge · outcome · actor · lease) 기록을 **시도한다** — 기본 경로 `<git-common-dir>/fh-merge-receipts.jsonl`, `PMV_RECEIPTS` 로 바꿀 수 있다. 쓰기에 실패하면 경고만 하고 종료 코드는 그대로다. 거절된 머지엔 안 남긴다. `--lease '<label>'` 로 어떤 승인 아래 머지했는지 적는다(기록만, 강제 아님)(#937). `--rerun` 의 낱말 어디에도(그리고 그 낱말이 가리키는 스크립트 본문에도) PR 이 바꾼 파일이 안 나오면 stderr 에 경고 한 줄 — 종료 코드와 머지는 그대로다(#945).
- `session_checklist.py unblocked`: 상태 칸이 빈 결과서에서 `TypeError` 로 죽던 것을 고쳤다 · N/A 행을 «아직 열림» 으로 보고하던 것도 고쳤다(#945).
- `memory_gc_report.py`: 근거 앵커(커밋 · #N · 파일 경로 · arXiv · URL)가 없는 반복 교훈은 승격 후보 대신 «promote held», 앵커 없는 feedback/project 는 «unanchored» 목록으로 나온다. 읽기 전용 · 순서 불변(#943).
- `stale_ref_scan.py`: `<!-- stale-ref: pinned-line=<id> -->` 줄 고정 — 그 줄의 그 id 만 조용히 한다. 파일 고정은 HTML 주석 안 · 온전한 낱말일 때만 센다(예전엔 산문 속 언급이나 `pinned-off` 같은 근사어가 파일 전체를 조용히 했다)(#938).
- 배포되는 레인 `test_hook_source_gate_lanes.sh` 가 git 없는 트리(압축 해제본 등)에서 거짓 적색을 내던 것을 고쳤다. 같은 주간 클린룸 감사 5회차가 pipefail 델타 잠금이 큰 파일에서 열리던 것도 닫았다(체크아웃 전용)(#921).
- 온보딩: `mapped_tracks.sh` 가 파일마다 fork 하지 않는다(운영자 허브 실측 7.1–12.0 s → 0.32–0.37 s, 출력 바이트 동일). `AGENTS.md` 는 비-Claude 런타임이 온보딩 파일 셋을 첫 턴에 병렬로 읽게 한다(agy 블라인드 sim: 도구 라운드 6–15 → 1)(#939).

허브 내부 · 소비자 영향 없음:
- 컴패니언 스토어 동기화가 실험 작업 트리(`work/` · `work.hidden/` · `repo/`)를 복사하지 않는다(#944). 위임 기록(#941). 카트리지 검사기가 MultiEdit 을 쓰기 도구로 센다(#936 — 체크아웃 전용).

### [3.29.0] — 2026-10-22 — fh-gate 가 실패를 통과로 접지 않는다(종료 코드 10 · cross 단일 계열 ESCALATE) · GitHub 릴리스 페이지 자동 · 위임 영수증

**minor.** In short (for upgraders): the `fh-gate` CLI now fails closed in two places where it could pass or proceed before — read the two BREAKING lines below if you run it in CI or branch on its exit code. Nothing else changes for package consumers. Upgrading from 3.28.0 needs no action unless you use `FH_BACKEND=cross` or branch on exit codes.

BREAKING (gate): `FH_BACKEND=cross` 에서 두 계열 중 한쪽만 돌았을 때(다른 CLI 없음 · 오류 · 판정 없음) **예전엔 남은 한쪽의 판정이 그대로 나갔다(PASS 면 종료 0)** — 이제 **ESCALATE(종료 3)** 와 `FH_GATE_ESCALATE_REASON: cross-degraded` 다. 한 계열로 충분하다고 판단하면 `FH_GATE_CROSS_ALLOW_SINGLE=1` 로 예전처럼 받을 수 있고, 그때 출력에 `FH_GATE_CROSS_OVERRIDE:` 줄이 남는다(#933).

BREAKING (gate): 아무도 예상하지 못한 자리에서 명령이 실패하면(예: `TMPDIR` 이 없어 `mktemp` 실패 · 닫힌 stderr · 설정 안 된 HOME) **예전엔 그 명령의 상태(대개 1 = PENDING, «알고 진행») 가 그대로 나갔다** — 이제 **10(HARNESS_ERROR, fail-closed)** 이다. 0~3 은 네 판정 자리에서만 나간다. `bin/fh-gate.js` 를 거쳐도 같다. 종료 코드로 분기하는 CI 는 10 을 실패로 다뤄야 한다(#927). 같은 이유로 cross 모드의 인자 오류 · dry-run 은 예전엔 10 으로 뭉개졌는데 이제 원래 코드 11 · 12 로 나간다. 같은 모양이 다시 생기지 않게 degrade-scan S7 이 «set -e 판정 스크립트에 종료하는 ERR 트랩이 없다» 를 짚는다.

소비자에게 닿는 작은 변화:
- `session_checklist.py extract`: 대화 기록에 더해 훅 기록(`tracks/_meta/utterances/<sid>.jsonl`)을 두 번째 채널로 읽는다 — 도구가 도는 중에 보낸 메시지도 잡힌다. 훅 기록이 **깨져 있으면** 종료 2(없으면 그대로 진행)(#919).
- `doc_claim_triad_scan`: 이름만으로 경로를 찾을 때 git 이 추적하는 파일 안에서만 찾고, git 이 실패하면 아무것도 찾지 않는다 — 아직 add 안 한 새 파일은 못 찾는다(#931).
- `finding_fleet.sh`: `DROPPED:` 줄은 그 줄이 **시작하는** 발견 하나만 철회한다 — 이름이 언급만 된 다른 발견은 남는다(#932).
- `selfcheck`: 실패한 짝 묶음을 이름으로 적고, 300초 제한에 끊긴 것은 timeout 으로 적는다(#918).
- 세션 마감 ⑥: 보낼 커밋이 없으면 push 대신 마감 검사를 바로 돈다(#924). `CLAUDE.md` 라우팅: 주간 회고 · 대상 없는 «정리해줘» (무엇을 정리할지 묻는다) · 긴 컨텍스트는 세션 마감으로 가지 않는다(#917).
- 새 도구 `scripts/dispatch_receipt.py`: 위임한 에이전트가 «했다» 고 한 편집을 git 이 보여 주는 대로 확인하는 거버너 자신의 영수증(#930).
- 방법론: 전제를 공격하라 · 숫자를 설명하라 · 짓는 쪽 베이크오프(steel-quench 수렴 기준 4 등, #923) · 닫힌 사이드카 발견은 재현을 적는다(#926). sim-conductor 영역 B 는 30일 주기 대신 마이너/메이저 릴리스 · 발표 직전에 돈다(#925 — 이 릴리스가 그 첫 적용).

허브 내부 · 소비자 영향 없음:
- 태그 푸시 뒤 GitHub 릴리스 페이지를 이 CHANGELOG 의 해당 절로 자동으로 만든다 — 페이지가 v3.24.0 에서 멈춰 있던 것(npm 은 v3.28.0 까지)을 닫는다. v3.25.0~v3.28.0 페이지는 소급해 만들었다(#934).
- CI 러너를 ubuntu-24.04 로 고정하고(ubuntu-latest 가 26.04 로 옮겨 main 이 빨개졌다), 매주 최신 러너에서 selfcheck 를 도는 카나리아를 뒀다 — 필수 검사 아님(#928 · #929).
- 카트리지 입장 검사기 `scripts/cartridge_admit.py`(ADMIT · HUMAN_REVIEW · REFUSE · HARNESS_ERROR, 허용 목록 방식) — 체크아웃 전용, npm 에 싣지 않는다(#922). 위임 기록(#920).

### [3.28.0] — 2026-10-18 — 발화 체크리스트 훅 · FH 모듈 계약 v0 · ko-tech-writer 실교정 규칙

**minor.** 새 자산(훅 · 모듈 계약 · 검사기)과 새 레인. 소비자 게이트 수용이 깨지는 변경은 없다.

- 새 훅 `scripts/utterance_checklist_hook.sh`(UserPromptSubmit): 운영자 요청을 말하는 즉시 gitignored 기록에 받아 적고, 15줄마다 세션 중간 점검(결과서 갱신 → 표 보여주기)을 알리고, 한글 메시지엔 «이 턴은 한글로» 한 줄을 붙인다. 짧은 맞장구와 런타임 주입 알림(서브에이전트 보고 포함)은 적지 않는다. `session_checklist.py extract` 는 다시 뽑을 때 이미 채운 판정을 이어받고, 못 맞춘 판정은 따로 남긴다. 레인 44 + 40(#914).
- 새 계약 `fh-module.yaml` + 검사기(FH 모듈 계약 v0, 레인 63, 파일럿 ko-tech-writer)와 `export` — 모듈의 보정 레인을 사본에서 돌려 단독 실행을 증명한다(#911 · #912).
- ko-tech-writer: 운영자 실교정에서 온 규칙 S10~S24 + 기술 블로그 매체 프로필, S7 약어 후보(C16) · 경동사 «내다» 후보(C15) · 블록 인식 `--scan` · 오탐 감소(#905 · #907 · #910).
- frontier-digest: 출시 · Show HN · 벤더 채널 추가와 구조적 재현율 레인(#909). live-eval: 행마다 예산 줄(ended_at_cap) + `--target` 분리(#906).
- 크기 가드: CLAUDE.md 상한 145,000 → 18,000자(#908). README: 거버넌스 논문 arXiv:2609.04218 인용 · 영어판 한 장 그림(#902~#904).

### [3.27.0] — 2026-10-16 — CLAUDE.md 를 95줄 상주 핵심으로 · 내장 기능 지도 · 메모리 수명 GC

**minor.** 매 세션 실리는 지침이 1,274줄(13.2만 자)에서 95줄(1.5만 자)로 줄어든다. 행동 교리의 위치가 바뀌고 회귀 가드 한 칸이 조여진다.

BREAKING (gate): Axis 1 회귀 가드가 «짝 파일로 옮겼다」(SKILL.md ↔ SKILL_detail.md, 새로 CLAUDE.md ↔ claude_md_full_reference.md)를 **이번 변경에서 짝 파일이 늘어난 만큼만** 인정한다 — 짝 파일에 이미 있던 내용으로 삭제를 가리던 커밋이 이제 차단된다. 처방: 지운 내용을 같은 커밋에서 짝 파일로 실제로 옮기거나, 손실이 의도면 이유를 적고 Axes 2–3 를 돈다.

- `CLAUDE.md`: 읽기 전에 발동해야 하고 훅이 없는 규칙만 남긴 95줄 상주 핵심. 전문은 `knowledge/shared/harness-core/claude_md_full_reference.md`(절 이름 불변 — 다른 곳의 `CLAUDE.md §X` 는 §X 가 여기 없으면 그 파일 §X). 격리 클론 플로어 sim(Sonnet, 의도 11종 ×3, 사전등록) 후퇴 0. 권한 거부 안내는 상주에 넣으면 인사 발동이 0/3 으로 떨어져 참조 쪽에 남겼다(#900).
- `templates/regression_guard.sh`: 짝 파일 조회에 CLAUDE.md 쌍 추가 + 증가분 기준(위 BREAKING), 레인 `scripts/test_regression_guard_sibling_lanes.sh` 13개(되돌림 3)(#900).
- 새 문서 `knowledge/shared/harness-core/builtin_capability_map.md`: Claude Code 내장 기능(/context · /compact · /doctor · /rewind · /branch · /fork · /simplify 등)을 먼저 쓰고 FH 는 그 위에 더하는 것만 — 지도 유무 플로어 sim /rewind 3v0 · /doctor 3v0. 행마다 한국어 의도어(#897 · #899).
- 새 도구 `scripts/memory_gc_report.py`(읽기 전용): 메모리 재발 기록(hits)으로 목록 순서 · 승격 후보 · cold 를 제안한다. 레인 28(#896).
- 문서: 작은 로컬 판정 모델(local-jev)은 게이트가 아니라 검토 표면 후보(#895) · CLAUDE.md 겹치는 4개 절 요약(#894).
- 수리: env-delta 가 연결된 워크트리를 «미매핑 형제 레포」로 세던 것(#893).

### [3.26.2] — 2026-10-14 — self-test 가 Windows 에서 실행 파일을 대량 복사하던 것

**patch.** 수리.

- `capability_effect_probe.sh --self-test`(selfcheck 가 부른다): shim 빌더가 PATH 의 모든 실행 파일을 임시 폴더에 링크했고, Windows Git Bash 는 그 링크를 복사로 바꿔 보안 제품 오탐이 났다. 허용 목록만 링크하고, 심링크가 안 되는 환경이면 실행 파일을 하나도 넘기지 않고 해당 레인을 SKIP(미측정, 통과 아님)으로 남긴다(#890).
- 같은 파일: 홈 디렉터리 감시가 `shasum` 을 직접 불러, shasum 이 없는 호스트에서는 홈 쓰기를 늘 «안 바뀜» 으로 봤다 — 목록을 직접 비교한다(#890).

### [3.26.1] — 2026-10-13 — README 정리 · 레인 플레이크 · live-eval 거짓 적색

**patch.** 행동을 바꾸지 않는 문서·계기 수정.

- README(한·영): 하는 일과 그 범위를 정본과 맞추고, 깨져 보이던 `**` 강조를 걷었다(#885).
- 레인: `pipefail` 아래 조기 종료 소비자(`| head -1 | grep -q`)가 생산자를 SIGPIPE 로 죽여 간헐 적색을 내던 한 곳을 고쳤다(#872).
- live-eval G-MAP-01: 매핑 규칙은 발동했는데 응답이 프로토콜 이름 대신 1단계 경로를 말해 매일 FAIL 로 채점되던 것 — 1단계 경로도 일치로 센다. 기록된 대조 응답 1,057 개에 새 일치 0(#887).

### [3.26.0] — 2026-10-12 — 권한 검사 강화 · 가벼운 게이트 · 다른 런타임 온보딩

**minor.** 새 도구(생성된 하네스의 비가역 권한 검사)와 가벼운 게이트를 싣고, pre-commit 마커 검사를 한 칸 조인다.

BREAKING (gate): pre-commit 이 `axis2-engine` · `axis2-model` · `floor-status` 값이 `<` 로 시작하는 마커(재생성 힌트의 자리표시자를 그대로 둔 마커)를 차단한다 — 처방: 자리표시자를 실제로 돌린 엔진·모델·티어 값으로 바꿔 적는다.

- 새 도구 `scripts/generated_harness_check.py`: 외부 생성기가 쓴 하네스·카트리지의 비가역 권한(publish · 삭제 · 이력 재작성 · 강제 푸시 등)을 사람 확인으로 분류한다. 인자를 명령으로 실행하는 Bash 허용(`sh:*` · `python3:*` · `env -i *` · `npx …`)과 인터프리터·감싸개·패키지 실행기 와일드카드, 표준입력 경로(`/dev/stdin`)와 그 별칭, 셸 전개·명령 치환, 머리 따옴표, 따옴표·역슬래시·리다이렉션, 문자 허용목록 밖의 글자가 든 항목을 H1(사람 확인)으로. 고정 스크립트는 레포 안 상대 경로(`python3 scripts/x.py:*`)로 쓰면 통과한다. 로컬 프로젝트 23개 판정 변화 0. 정적 문자열 검사의 한계로 셸 문법 우회는 다 닫히지 않는다(codex 15라운드 — 잔여로 기록).
- 가벼운 게이트 P1·P2: selfcheck 의 비주제 레인 5개가 `gh` 와 오래된 Zenodo 참조 스캐너를 레인 안에서만 스텁한다(`scripts/lane_stub_env.sh`, 허용 목록). 생산 체커·훅은 그대로. 켠/끈 비교기 `scripts/lane_onoff_compare.py`.
- `pr_merge_verified.sh`: gh 가 서버 머지 뒤 로컬 정리에서 실패해도 «nothing merged» 라고 하지 않는다 — GitHub 상태를 다시 묻는다.
- `AGENTS.md`: 인사 절 — Antigravity 등 Claude Code 밖 런타임에서도 FH 온보딩이 뜬다(agy 실측 0/3 → 3/3).
- pre-commit 마커 재생성 힌트를 자리표시자로 — 다른 런타임이 예시값을 베껴 모델을 거짓 기입하던 것(agy 3/3)을 막는다. 자리표시자를 그대로 둔 마커는 차단한다(위 BREAKING).
- `templates/.claude/rules/session.md`: «완료 전 슬롭 점검» — 언어와 무관한 행동 규약(호출 없는 새 함수 · 복붙 · 수리 경위를 적는 주석). 샘플링 점검이며 전수 차단이 아니다.
- Axis 4 매니페스트가 예측 대신 «레인 + 미관측»을 받는다.
- README 를 한 페이지 입구로 다시 쓰고 번역 3종을 맞췄다. 번역본의 동작 그림은 Mermaid 로.
- 정리: WARN 만 내던 doc-code 결합 블록 삭제 · 호출 없는 함수 4개 삭제 · 주간 감사에 이월 재대조 단계.

### [3.25.1] — 2026-10-10 — 로컬 미디어 입력 · 오류처리 · 점검 주기

**patch.** PR #861의 출시 후 수정 사항을 배포한다.

- speech-coach는 선택한 녹음 경로를 절대 로컬 파일 입력으로 전달해 `-` 또는 `file:`로 시작하는 파일명도 정확히 읽는다. JSON 출력의 열기·쓰기 오류는 traceback 대신 오류 메시지와 종료 코드 2로 보고한다.
- channel_inventory 레인은 인자 없는 호출의 사용법 출력과 종료 코드 2를 검사해 기존 레인이 놓치던 종료 코드 변이를 잡는다.
- Area B의 7일 최소 재실행 간격은 실행자가 적용하는 절차이고, 30일 알림은 선택적으로 실행되는 점검임을 명시했다. 두 검사가 보고서를 읽는 경로가 다를 수 있으며, 알림은 최대 간격을 강제하지 않는다.

### [3.25.0] — 2026-10-09 — mutation probe · 검증 마커 지문

**minor.** 새 리뷰 도구를 추가하고, 마커가 검증한 staged 내용의 지문을 선택적으로 대조한다.

- `scripts/mutation_probe.py`와 레인: 판정 채널의 비교·경계·실패 코드를 변이해 기존 검사의 빈틈을 찾는 보조 도구. 생존 비율은 승인 문턱이 아니며, 생존 변이는 사람이 분류한다. ⓕ 되돌림 축의 연장으로 문서화했다.
- FIFO JSON 출력의 무한 대기, 교체된 레인 덮어쓰기, SIGABRT 복원, 리다이렉션 파일명 오탐을 수정하고, Mac 신호·셔뱅 차이를 테스트에 반영했다. Linux 최종 고정본은 122개 레인 통과, Mac은 119개 통과·Linux 전용 2개 미측정으로 전체 결과 INCOMPLETE였다. Mac의 setsid 탈출 자손 정리는 지원하지 않는다.
- 4축 마커 `diff-sha:`: HEAD·index 트리 신원의 SHA-256을 대조해 동일 브랜치·날짜의 오래된 검증 마커 재사용을 탐지한다. 필드는 아직 선택 사항이며 필수화 날짜를 설정하지 않았다. 서브모듈 변경·diff 렌더링 설정·대조군과 실제 훅 연결을 검증했다.
- 도구·레인을 npm 파일 목록과 selfcheck에 배선하고, 변이 점수 관련 논문 설명을 설정에 따른 유용성이라는 원문 범위로 정정했다.

### [3.24.0] — 2026-10-01 — 상주 비용 계기 · 다이제스트 09-30 잔여

**minor.** 새 자산 하나(계기 스크립트). 게이트 수용 변화 없음.

- `scripts/resident_cost.py` + 레인 `scripts/test_resident_cost_lanes.sh`: 세션 시작 전 상주 비용(CLAUDE.md · CLAUDE.local.md · 전역 CLAUDE.md 와 @import · MEMORY 실제 적재분 · 스킬 목록)을 **문자·바이트 둘 다** 잰다. 못 잰 칸은 합계에 0 으로 접지 않고 «미측정 N칸» 으로 적는다(rc=3). 경량화 결정을 눈대중 대신 측정으로
- `knowledge/`: 자평 잔여의 «두 번째 저자» 후보 · 리스 배선 미룸의 외부 비용(다이제스트 09-30)
- 디스패치 원장 기록

### [3.23.1] — 2026-09-30 — 문서 · 기록 (3.23.0 을 함께 싣는 첫 발행)

**patch.** 3.23.0 은 태그만 달리고 npm 에 발행되지 않았다 — 3.22.2 에서 올라오면 아래 3.23.0 의 BREAKING (gate) 도 이 발행에 들어 있다.

- `capability_composition_contract.md §3` · `agent-composer` Step 2.7: 명명된 잔여 둘 — 스킬 조합 단위 검토 없음(arXiv:2609.30383) · 게이트는 행동을 판정하고 결과를 대조하지 않는다(arXiv:2609.31301)
- 디스패치 원장 기록(`subagent_invocations_log.yaml`)

### [3.23.0] — 2026-09-29 — 로컬 main 에 FH 자산을 직접 커밋하지 못하고, 설치본 npm test 가 소비자 프로필로 돈다

**minor — 게이트를 조인다.**

> 🟥 **BREAKING (gate): FH 자산이 staged 된 커밋이 `main`/`master` 위에서는 pre-commit 에 막힌다** — 브랜치로 옮겨라
> (`git switch -c <branch>`, staged 변경은 따라온다). 의도한 것이면 `MAIN_COMMIT_OK=1 git commit …`
> (`tracks/_meta/.main_commit_override_log` 에 기록). «FH 자산」 = 4축 분류기가 잡는 파일이다 — 그 밖의 파일만
> staged 된 커밋(예: `package.json` 단독)과 detached HEAD(리베이스 진행 중 · bisect)는 대상이 아니다.
> main 위의 merge · cherry-pick · revert · `--amend` 커밋은 **막힌다**(모두 main 에 새 커밋을 쓴다).

- **`scripts/main_commit_guard.sh`** + pre-commit 배선 — 통합 브랜치는 PR 전용인데 로컬 main 커밋이 N≥5 났다
  (09-11 · 09-18 ×2 · 09-20). 푸시 게이트보다 먼저, 커밋하는 자리에서 막는다. 레인 `scripts/test_main_commit_guard_lanes.sh`
  (단위 5 · 실제 훅 4 · 되돌림 1).
- **`npm test` = 소비자 프로필** — 설치된 패키지 안에서 `FH_SELFCHECK_PROFILE=consumer` 로 selfcheck 를 돌린다.
  git 체크아웃이 있어야 잴 수 있는 스위트 8개(클론 · `.git/fh-claims` · docs/map · .github/workflows · .gitignore ·
  `git ls-files` 가 필요한 것)는 **이름을 찍고** 건너뛰고, 끝에 목록을 한 번 더 낸다 — PASS 로 세지 않는다.
  체크아웃·CI 에서는 이 프로필이 무시된다(경고). 전체는 `npm run test:full`. CI 는 전과 같이 전체를 돈다.
  대부분 소비자에게도 의미 있는 스위트는 통째로 빼지 않는다 — `test_verdict_watermark_lanes.sh` 는 git 트리나
  미출하 `round/` 계기가 필요한 레인 2묶음(L25a~d · L27)만 패키지 모드에서 이름을 찍고 건너뛴다(체크아웃에서는 여전히 실패).
  `test_probe_live_eval_lanes.sh` 도 같다 — 채점기 레인 30개는 돌고, 미출하 `probes.md` 를 읽는 블록 둘만 이름을 찍고 건너뛴다.
- **`context_continuity_score.sh` 오염 게이트의 비-git 대체 측정이 `tracks/` 를 뺀다** — 팔의 클론에 안 오는 경로를 훑어
  입력(qset·봉인) 자신을 «오염」으로 잡고 있었다. 설치본에서 `--rescore` 가 rc=5 로 막히던 것이 풀린다(L21~L23 이
  패키지에서 실제로 돈다).
- **`scripts/round/nameleak_check.sh` 출하** — 출하되는 `context_continuity_score.sh` 의 `--rescore` 경로가 부르는데
  안 실려서, 설치본에서 채점기가 rc=7 로 죽고 있었다(진짜 배포 누락). ⚠️ 채점기의 **회차 실행** 경로는 여전히
  미출하 `round/gatecheck_qset.sh` 를 요구한다(rc=8) — 소비자는 회차를 안 돌린다는 기존 결정(ACCEPTED_ABSENT)대로다.
- live-eval 문턱 0.8 — 근거를 실측으로 남겼다(아래 스크립트 주석). 값은 안 바꿨다.

### [3.22.2] — 2026-09-28 — 설치된 패키지의 자기검사가 없는 파일을 실패로 부르지 않고, 훅 계약 문서가 공식 문서와 실측을 가른다

**patch — 수정 + 문서.** 소비자의 게이트 수용은 안 깬다(막는 쪽으로 바뀐 것 없음).

- **`scripts/selfcheck.sh` 부분 수리** — 설치된 패키지에서 출하 안 된 bin 래퍼 3개를 FAIL 이 아니라 SKIP 으로
  부른다(체크아웃에서 지운 것은 여전히 FAIL). 로케일 rc=2 는 «미출하 스위트 부재」 사유일 때만 경고.
  post_squash · pr_merge 레인을 `files[]` 에 더했다(타르볼 21/0). ⚠️ 배포본 `npm test` 는 체크아웃을 전제하는
  스위트 때문에 아직 rc=1 이다 — 부분 수리임을 명시한다.
- **`knowledge/shared/harness-core/hook_channel_visibility.md` §1-c** — 공식 hooks 문서의 계약(시간 초과 시 진행 ·
  command 훅 기본 600초 · exit 1 비차단 · PermissionRequest 의 exit 2 무시)을 «문서 계약 · 실측 미재현」 칸으로
  실측과 분리. CLI 2.1.283 = npm latest, 282→283 사이 훅 계약 변경 없음.
- **`gate_locality_principle.md` 셋째 모양 «트리거 경로 사각」** · **`checkout_layer_drift.md` 다섯째 층 TOOLCHAIN**
  (같은 판정이 도구 버전에 따라 갈리는 층 — Pillow 12.2 → 0/156 · 11.3 → 7/156).
- `scripts/utterance_skill_probe.sh` route 그림자(`FH_ROUTE_SHADOW` 일 때만, 기본 끔 · 출하 목록 밖) · 디스패치 원장.

### [3.22.1] — 2026-09-28 — 동반 저장소 미러가 서드파티 클론을 안 싣고, 훅 제한 시간 관측을 싣는다

**patch — 수정 하나 + 문서.** 소비자의 게이트 수용은 안 깬다(막는 쪽으로 바뀐 것 없음).

- **`scripts/sync-to-be.sh` 가 `vendor/` 를 동반 저장소로 안 싣는다** — 측정용으로 받은 서드파티 클론이
  비공개 동반 저장소에 실린 사고(726 파일) 수리. rsync·tar 폴백 둘 다 같은 제외 배열이고, 제외되는 경로는
  `--quiet` 에서도 stderr 로 한 줄씩 알린다(우리 것인 vendor 가 조용히 빠지지 않게). 레인 L4c·L4d, 178/0.
- **`knowledge/shared/harness-core/hook_channel_visibility.md` §1-b** — 제한 시간을 넘긴 PreToolUse 훅 뒤에
  도구가 실행된 관측(2.1.283 · sonnet · Bash 1건 · 팔당 3판)을 «안전한 쪽 설계 가정」으로만 싣는다. 표면
  (대화형/헤드리스) · 다른 도구 · PermissionRequest · 자동승인 조합 · 버전은 미측정으로 명시.
- 챔버 순서 증인 원장(forge-gate v1~v3) · 서브에이전트 디스패치 원장 갱신.

### [3.22.0] — 2026-09-27 — clone 사용자의 세션 시작 경고·터미널 거짓 알림을 걷고, 사이드카 판정 어휘를 가른다

**minor — 새 레인 셋 + 출하 스크립트 동작 변경.** 소비자의 게이트 수용은 안 깬다(막는 쪽으로 바뀐 것 없음).

- **CLAUDE.md 150k 경고 수리** — `git clone` 사용자가 v3.16.0 무렵부터 세션마다 보던
  «CLAUDE.md is over the 150.0k-char limit» 를 없앴다(154,149 → 136,889자). 이유층 57블록을 상세 파일 6개로
  **원문 그대로** 옮기고 포인터를 남겼다 — 규칙·트리거·문 리터럴·비가역 게이트 문장은 상주 그대로.
  옛 문장 1,562 중 누락 0 · 보호 리터럴 133 · 격리 클론 플로어 티어 실사용 평가 12/12.
  크기 가드 레인 `scripts/test_claude_md_size_lanes.sh`(145,000자, 문자 단위).
- **터미널 감사 배너(`templates/fh_audit_check.zsh`) 거짓 경보 수리** — 끌 수 없던 «No harvest history found» ·
  상태 표시 센티널(`_wizard_done` 등)을 90일 감사로 읽던 줄 · 새 설치의 zsh NOMATCH 로 배너 통째 소멸 ·
  호출 셸 KSH_ARRAYS 누출. 진짜 밀린 주간감사·frontier·Area B·커스텀 센티널은 그대로 뜬다. 레인 27/0.
- **세션 시작 «카드보다 새 파일» 미러 오탐 수리**(`scripts/fh_session_load.sh`) — 싱크가 mtime 만 새로 찍은
  미러 사본(허브 원본과 바이트 동일 · 카드 이전 커밋 · 깨끗한 트리)은 목록에서 빼고 이름만 한 줄로. 레인 14/0.
- **`scripts/sidecar_calibrate.sh` 판정 어휘** — «모델 없음» 을 «도달 불가» 로 말하지 않고, 가짜 호스트·끊긴 전송이
  패널에 못 든다.

### [3.21.0] — 2026-09-26 — 마감 게이트가 옛 훅과 세션 중 설정 덮어쓰기를 이름으로 말한다

**minor — 새 출하 스크립트 둘 + 마감 체인 동작 변경.** 소비자의 게이트 수용은 안 깬다
(④-e 는 옛 훅에서 «측정됨» → «NOT MEASURED + 재병합 경고» 로 바뀌어 막는 쪽이 아니라 알리는 쪽이다 · ④-f 는 advisory).

- **`scripts/hook_drift_check.sh`** (신규 출하) — 출하 템플릿 훅과 설치된 `.claude/settings.json` 을 이벤트별로 대조:
  CURRENT / STALE / ABSENT / UNKNOWN. 같은 훅이 여럿 설치됐으면(현+옛 공존) STALE, 형식 불량 항목은 UNKNOWN —
  CURRENT 로 접지 않는다. 마감 ④-e 는 이 판정이 CURRENT 일 때만 집계를 «측정됨» 으로 본다
  (종전엔 «SubagentStop» 낱말만 있으면 옛 인라인 훅도 통과했다). 레인 27/0(bash 3.2·5).
- **`scripts/session_config_fingerprint.sh`** (신규 출하) — 세션 시작에 설정 6종(레포 settings·settings.local·
  CLAUDE.local.md·CLAUDE.md · 사용자 settings·CLAUDE.md) 해시를 스냅하고 마감 ④-f 에서 바뀐 파일을 이름으로.
  스냅 부재 = NOT MEASURED. 🟥 스냅은 지금 `fh_session_load.sh`(로컬 SessionStart)에서만 뜬다 —
  그 훅이 없는 install 은 ④-f 가 NOT MEASURED 로 남는다. 레인 25/0.
- **문서 정정** — «ask 는 fail-closed» 는 사람이 답할 때만 참: 자동승인 훅 아래 PreToolUse ask 는 실행됐고(5/5),
  deny 는 멈췄다(대화형 실측). `CLAUDE.md` Irreversibility · `mcp_tool_gating.md` · goal-quench. `permissions.ask` 규칙은 미측정.
- **`knowledge/shared/harness-core/hook_channel_visibility.md`** (신규) — 훅 채널 × 표면 × 시점 실측 표
  (질문 창엔 고르기 전 훅 출력 0 · 훅이 질문에 답 가능 · OSC 777 도달 · CLI 자체 OSC 777).
- 측정 체크리스트 n+13·n+14 · flaky 분류 단락 · 집계 훅 레인 타이밍 ms 화.

### [3.20.1] — 2026-09-26 — 마감 게이트 ④-e 가 Claude Code 내부 에이전트를 디스패치로 세지 않는다

**patch — 오탐 수리.** 소비자의 게이트 수용은 안 깬다(과다 계수 → 정확 계수 방향).

- **`scripts/subagent_tally_hook.sh`** (신규 출하) — SubagentStop 이 압축 같은 CC 내부 에이전트(`agent_type: ""`)에도
  울려 디스패치 0 인 세션이 ④-e 에 막히던 오탐 수리. «필드가 있고 정확히 빈 문자열» 일 때만 빼고 의심은 전부 센다.
  표준입력은 python 이 유휴 2s · 총 3s · 8 MiB 로 읽는다 — 맥 `/bin/bash` 3.2 는 `read -t` 타임아웃 때 부분 줄을
  버려 bash 판이 맥에서만 틀렸다(bash 5 에선 안 보임). 총 제한은 훅 timeout(5s)보다 짧게. 레인 24/0(bash 3.2·5.3).
- **`templates/subagent-tally-hook.json`** — 본문이 위 스크립트를 부른다(스크립트 없는 옛 클론은 옛 동작으로 폴백).
  🟥 **기존 install 은 `.claude/settings.json` 의 SubagentStop 블록을 재병합해야** 새 동작을 받는다.

### [3.20.0] — 2026-09-24 — 스쿼시 머지가 브랜치를 «다 실었나» 를 명령으로 확인한다

**minor — 새 출하 스크립트 둘 + 머지 절차 교리 변경.** 소비자의 게이트 수용은 안 깬다(새 스크립트는
직접 부를 때만 돈다 — 훅에 배선되지 않았다).

- **`scripts/post_squash_verify.sh`** (신규 출하) — 스쿼시 머지 뒤 ① 브랜치가 건드린 경로마다 **트리 엔트리
  (mode·type·oid)** 를 머지 커밋과 대조(SAME / COMBINED / DIFFERS / EXTRA) ② `--rerun` 을 머지된 트리의 임시
  워크트리에서 실행. **`--rerun` 없으면 rc=2** — «① 만 초록» 이 불가능하다. no-op(`:`·`true`·echo 만) rc=3 ·
  출력 없는 rc=0 은 rc=4. cross-family 5라운드 수렴(개행/`\001` 경로 · tip==merge · 2부모 머지 · 누락 피연산자
  무한루프 · git diff 실패 삼킴 · `chmod +x` 누락을 SAME 으로 보던 자리), 레인 21/0.
- **`scripts/pr_merge_verified.sh`** (신규 출하) — 머지 경로 배선. PR head 를 **머지 전에** 기록하고
  `--match-head-commit` 으로 고정 → `gh pr merge --squash --delete-branch --admin` → state==MERGED 확인 →
  위 검증 자동 실행. 모든 거절(인자·no-op rerun·읽을 수 없는 head)은 **머지 전에**. 큐잉·지연 머지는 rc=6
  «검증 안 됨». 레인 10/0(가짜 `gh` · 로컬 bare origin).
- **CLAUDE.md §Integration branch** — 머지를 `pr_merge_verified.sh <PR#> --rerun '<그 변경을 도는 레인>'` 으로.
  플로어(sonnet) 블라인드 sim: 이 줄이 있는 팔 3/3 이 스크립트 사용 · 없는 팔 0/3.
- **`knowledge/shared/patterns/visual-asset-repair-loop.md`** (신규) — 래스터 애니메이션 자산을 운영자와 함께
  고치는 기법(서빙 바이트 대조 미리보기 · 보정된 계기 셋 · 재현을 컨트롤로 · 방향별 워프 · 눈 검사를 게이트로).
  한 필드 하네스·하룻밤 n=1 이라는 범위를 문서가 명시한다.

### [3.19.0] — 2026-09-24 — 「못 쟀다」와 「못 믿는다」를 다른 값으로 가른다

**minor — 판정 어휘가 넷으로 늘어난 행동 변경.** 소비자의 게이트 수용은 안 깬다
(`sidecar_calibrate.sh` 는 detector 라 **항상 exit 0** 이고, 패널 편입 규칙도 불변이다).
⚠️ 다만 **`sidecar_panel_*.txt` 를 grep 하는 쪽은 갱신이 필요하다** — `UNTRUSTED-PIN` 만
세면 새 두 값을 놓친다.

사이드카 핀 판정이 **두 값**이라 «답이 아예 안 왔다» 와 «답은 왔는데 다른 모델이었다» 가
같은 `UNTRUSTED-PIN` 으로 접혔다. 그래서 `sidecar_panel_2026-09-18.txt` 가 agy 를 09-14
UNTRUSTED · 09-17 PIN-OK 로 적고 «어느 쪽이 참인지 미해결» 로 남겼다 — 09-14 쪽은 **2m50s
타임아웃**이었으니 그건 판정이 아니라 **측정 실패**였는데 판정으로 렌더됐다.

    PIN-OK          신원이 핀과 맞다
    UNTRUSTED-PIN   **답은 왔는데** 신원이 다르다 — 바꿔치기. 이 도구의 표적
    PIN-BLOCKED     한도/쿼터/인증 — **채널이 막힌 것**이지 모델 문제가 아니다
    PIN-UNMEASURED  답이 아예 안 왔다 — 측정 실패. 0 이 아니다

🟥 **패널 편입 규칙은 한 글자도 안 바꿨다** — `PIN-OK` 만 든다. 미측정이 패널에 끼면 그게
fail-open 이고 이 변경의 의미가 정반대로 뒤집힌다. 레인 2d 가 그것을 직접 단언한다.

구현 곁가지: `_run … | _answer` 가 런타임 rc 를 버려서 두 사건이 같은 빈 문자열이 됐다.
`out=$(cmd); rc=$?` 로 먼저 잡는다(`${PIPESTATUS[0]}` 은 bash 전용이라 안 쓴다).

레인 21(+4): 스텁 `silent-timeout`(출력 0 · exit 124) · `quota-exhausted`(429 · exit 1) 신설.
양성만이 아니라 **«틀린 값이 안 붙나»** 까지 잰다. 되돌림(4값 → 2값, 검출기 불변) 21/0 → **17/4**,
적색 넷이 전부 신설 다리이고 편입 불변 다리는 초록으로 남는다.

🟥 **잔여**: agy 09-14↔09-17 갈림은 아직 안 닫혔다 — 이 변경은 그걸 **닫을 수 있게** 만든 것이다.
`PIN-BLOCKED` 의 grep 어휘는 스텁으로만 쟀다(과탐 방향이 열려 있다). `ollama` 경로는 안 건드려
두 경로의 어휘가 갈린다(`PIN-OK` vs `PIN-OK(envelope)`) — 통일은 별건.


### [3.18.0] — 2026-09-23 — 리콜 트리거가 문자열 일치에 걸려 3중 1만 뜨던 자리

**minor — 행동을 바꾸는 교리 한 줄.** 소비자의 게이트 수용은 안 깬다(`BREAKING (gate):` 없음).

`CLAUDE.md` §Autonomous Initiative Layer 의 **CATALOG-first recall** 행이 한국어 3인칭
회상 어구만 나열하고 있었다. 실사용 문장 셋으로 재 보니 **3중 1만 발화**했다 —
「지난주에 뭐 했지」는 걸리는데 「이전에 한 작업 찾아줘」·「find past work on X」는 안 걸렸다.
같은 의도인데 어휘가 다르면 라우팅이 통째로 빠지고, 그 결과는 «세션 파일을 하나씩 훑는»
경로다(이 행이 존재하는 이유가 정확히 그걸 막는 것이다).

⇒ 일반형 어구 셋을 추가했다. 🟥 **어휘를 늘린 것이지 판별자를 바꾼 게 아니다** —
이 행의 한계(어휘가 안 겹치면 여전히 못 잡는다)는 그대로고, 그 사실을 여기 적어 둔다.

부수: 디스패치 원장에 2026-09-23 항목(팔 둘, 신원 확인분만 — tally 와의 차이는 귀속 불가로 남김).

### [3.17.0] — 2026-09-22 — 계기가 「안 본 축」을 초록으로 답하던 자리 넷

**minor — 게이트 레인 넷을 조였고, 그중 하나는 소비자의 게이트 수용을 깬다.**

> 🟥 **BREAKING (gate): `test_preprep_drift_anchor.sh` D2 가 이제 «확장자 무관» 으로 본다.**
> 종전에는 `find -name '*.py'` 라 정본 41파일 중 **15개(37%)** 를 아예 안 봤다 — 그 사각에
> `SKILL.md` · `presentation_checklist.md` · 판정 기준선 · **R3 레인의 known-pair 픽스처
> (`fixture_R3_{positive,negative}.pptx`)** 가 전부 들어 있었다. 실측으로 그 픽스처 둘이
> 실제로 갈려 있었고(배포본 `923b8f23…` ↔ 정본 `3107ff54…`), 그동안 앵커는 초록이었다.
> **처방**: 배포본을 정본에서 다시 뽑아라(`git archive <커밋> -- <스킬경로> | tar -x`).
> 정본→배포본 **한 방향**이라 배포본 «전용» 파일은 이 검사의 대상이 아니다.

## 🟥 한 뼈대 — 「성공한 명령」과 「내가 물은 것에 답한 명령」은 다르다

이 릴리스의 네 수리가 전부 같은 얼굴이다. 명령은 `rc=0` 을 냈는데 답한 질문이 달랐다.

| 자리 | 안 본 축 | 어떻게 드러났나 |
|---|---|---|
| `score_policy_lens.sh` | 빈 `--runs` 가 `rc=0` · `RISK: NOT HIGH` 를 **HIGH 로 뒤집음** · 여러 줄 `QUOTE:` 의 지어낸 이어짐이 `GROUNDED` · 필드 중복이 조용히 첫 줄 승 | 외부 계열(codex/gpt-5.5) 단독 발견, **자력 적발 0** |
| `new-code-anchor` | 그 채점기를 **아무 러너도 안 불렀다**(caller 0) — 「스위트 초록」이 그 파일에 대해 아무 말도 안 했다 | CI 가 `MENTION_ONLY` 로 적발 |
| `test_preprep_drift_anchor.sh` | 위 BREAKING | 배포본을 다시 뽑던 피어 세션이 실측 |
| `test_multibyte_bracket_lint_lanes.sh` | 브래킷 안 `\xNN` — **BSD grep 은 죽고(rc=2) GNU grep 은 딴 걸 읽는다.** 게다가 `\|\| echo 0` 이 그 rc=2 를 «0줄» 이라는 **측정값**으로 접었다 | 🟢 **CI 만 읽다가 로컬을 직접 돌려서** 나왔다 — CI 는 같은 커밋에서 초록이었고 그 초록은 «틀린 이유로» 난 것이었다 |

## 그 밖에

- **`AGENTS.md` §Mandatory Non-Claude Checklist 1-b · `docs/codex-compat.md` §Known limitations 6**
  — 비-Claude 진입점이 「이 체크아웃에서 훅이 안 배선됐을 수 있다」를 **한 번도 말한 적 없었다**
  (`grep -c`: CLAUDE.md 3 vs 둘 다 **0**). 🟥 그 실패는 무음이다 — 통과한 게이트와 안 돈 게이트는
  터미널 출력이 둘 다 없다.
- `score_policy_lens.sh` 와 그 레인은 **출하하지 않는다**(`ACCEPTED_ABSENT`) — 판정 대상이 236K
  짜리 실험 아카이브라 소비자 능력이 아니다. 소비자 트리에서는 **SKIP 으로 이름이 찍힌다.**
- 되돌림 프로브에 네 번째 칸을 더했다 — **적용 확인이 통과해도 무력한 변이일 수 있다.**
  판별자는 하나다: **되돌림에서 초록은 통과가 아니라 계기 오류다.**

### [3.15.0] — 2026-09-20 — 🟥 3.14.0 의 주장 하나를 철회하고, 그 주장을 참으로 만든다

**minor — 새 게이트 레인(플러그인 전수 순회) 하나. 그리고 이 릴리스의 절반은 정정이다.**

## 🟥 RETRACTED — 3.14.0 의 `BREAKING (gate)` ② 는 거짓이었다

3.14.0 이 이렇게 적고 npm 으로 나갔다:

> 🟥 **BREAKING (gate): `count_check.sh` 가 플러그인 전수를 본다** — 종전에는 이름 ENUM 을 돌아
> **4개 중 2개만** 검사했고, 안 보는 플러그인의 선언 드리프트는 COUNT-CHECK PASS 였다.

**앞 절반은 거짓이고 뒤 절반은 참이다.** #763 이 실제로 한 것은 `fh-commons` **단언을 조인 것**
(agents 수치 추가 · marketplace per-plugin 스코핑)이지 **전수 순회가 아니다.**
`fh-preprep` · `fh-qp` 는 그 뒤로도 **안 세고 있었다.**

🟥 **원인은 읽기다**: #763 커밋 본문의 «문제 서술»(*"count_check.sh 가 플러그인 이름을 ENUM 으로
돌아 4개 중 2개만 본다"*)을 «수리 서술»로 읽어 CHANGELOG 로 옮겼다. 확인 대신 인용한 것이고,
이 레포가 [[feedback_half_fix_propagation_boundary]] 로 이름 붙인 전파 경계다.

**어떻게 잡혔나**: «대상 목록을 손으로 적은 계기가 몇 개인가» 를 세려고 스캔을 돌렸는데 **0건**이
나왔다. known-positive 가 실재한다고 알고 있었으므로 0 을 안 믿고 계기를 교정했고, 교정된 계기가
`count_check.sh` 를 «4중 2, 전수 순회 없음»으로 지목했다 — **내 릴리스 문장과 정면으로 어긋났다.**
🟥 즉 이 정정은 성실함이 아니라 **두 신호가 어긋나서** 나왔다.

## 🟥 BREAKING (gate): 이제 진짜로 전수를 본다 — 그리고 «선언 없음»이 FAIL 이다

`plugins/*/` 를 **디스크에서 열거한다**(이름 손적기 0). 각 플러그인마다 `plugin.json` **과**
`marketplace.json` 양쪽의 선언 개수를 디스크와 대조한다.

**한 줄 처방** — 모든 플러그인의 `description` 에 `N skills` 를 적어라.
🟥 **선언이 없으면 PASS 가 아니라 FAIL 이다** — 대조할 것이 없는 상태는 통과가 아니라 **미측정**이다.
디스크에 agents 가 0 이면 agents 선언 부재는 정합으로 본다(적을 것이 없다).

**이 레인이 켜자마자 실물 둘을 잡았다**:

    FAIL sweep: fh-preprep skills — description 에 개수 선언이 없다 (디스크 1). 부재≠통과
    FAIL sweep: fh-preprep marketplace skills — 개수 선언이 없다 (디스크 1). 부재≠통과

둘 다 이번 릴리스에서 선언을 채워 닫았다(`fh-preprep` = **1 skill**).

🟥 **marketplace 까지 같은 순회에 태운 이유**: plugin.json 만 전수 보고 marketplace 를 4중 2로
두면 **이 절이 고치려는 바로 그 반쪽-픽스를 재현한다.** 첫 구현이 실제로 그 상태였고, 넓히자마자
위 두 번째 FAIL 이 나왔다.

**죽은 컨트롤 방어**: 열거가 2개 미만이면 «전부 통과»와 «아무것도 안 봤다»가 같은 침묵이므로
**계기 오류로 FAIL** 한다.

## 검증

- **fail-before** — 순회를 켠 첫 실행이 `fh-preprep` 미선언으로 **rc=1**. 나머지 셋은 통과 ⇒
  전부 빨개지는 레인이 아니다
- 선언을 채운 뒤 **COUNT-CHECK PASS**, 12 단언 전부 초록
- 계기 교정 — 손적기 스캐너 1판이 **0건**을 냈고 그것이 **죽은 계기**였다. known-positive 로
  교정한 2판이 7파일을 냈고 그중 유일한 커버리지 계기가 `count_check.sh` 였다

## 🟥 안 닫은 것

- **3.14.0 은 이미 나갔다.** 그 CHANGELOG 의 거짓 문장은 그 버전 tarball 안에 남는다 —
  이 정정은 **다음 버전 기록면**에서만 유효하다
- 손적기 스캔의 나머지 6파일은 **커버리지 계기가 아니라 범위가 정당한 것들**로 손검증했다
  (`frontier_digest_*` · `chamber_run` 등). 🟥 그 판정은 **내 눈**이고 기계가 아니다
- 순회는 `description` 의 **첫** `N skills` 패턴만 읽는다. 한 설명 안에 여러 수치가 있으면
  첫 것을 취한다 — 과탐/미탐 방향 미측정

### [3.14.0] — 2026-09-19 — 계기가 «못 읽은 것»을 «깨끗함»으로 내던 자리 셋

**minor — 새 자산 넷(바이너리 추출기 · PR 없는 델타 스캐너 · 체크리스트 unblocked 훅 · 다중 턴 시뮬 경로)
과 게이트 수용을 깨는 변경 셋.**

🟥 **BREAKING (gate): 바이너리·비텍스트 파일이 더 이상 무음 통과하지 않는다** — `psa_scan_file` 이
NUL 바이트 + `file` mime 2축으로 판별해 스캔 불가 파일에 `UNSCANNABLE`(exit 3)을 내고, **exit 3 이
히트를 지배한다**. 종전에는 `grep -a` 가 zip 안을 못 읽고 **rc=0 CLEAN** 을 냈다.
한 줄 처방 — pptx/docx/pdf 가 출하 집합에 있으면 `scripts/psa_extract_text.py` 가 필요하다
(OOXML 은 zip 의 `.xml`/`.rels` 전 파트, PDF 는 PyMuPDF). 추출기가 없거나 0자를 내면 **exit 3** 이다.
목록은 **스캔가능 쪽**에 둔다 — 모르는 형식은 UNSCANNABLE 로 떨어지는 fail-closed 방향이다.

🟥 **BREAKING (gate): `count_check.sh` 가 플러그인 전수를 본다** — 종전에는 이름 ENUM 을 돌아
**4개 중 2개만** 검사했고, 안 보는 플러그인의 선언 드리프트는 COUNT-CHECK PASS 였다.
한 줄 처방 — 각 플러그인의 README/매니페스트 선언 수를 디스크 실물과 맞춰라. 안 맞으면 이제 FAIL 이다.

🟥 **BREAKING (gate): `session_checklist.py` 에 `unblocked` 와 rc=4 가 생겼다** — 형식은 멀쩡한데
**블로커가 DONE 으로 닫힌 뒤 아무도 다시 안 읽은 행**을 찾아 낸다(종전 check 는 같은 파일을
rows=14 ok=14 violations=0 rc=0 으로 통과시켰다). rc=4 는 **DEAD CONTROL** — 의존을 하나도 못 읽고
«0 건» 을 내는 계기는 아무것도 측정하지 않았다는 뜻이고, «다 해소됨» 과 구분된다.
한 줄 처방 — 체크리스트 행이 블로커를 명명하면 그 블로커가 닫힐 때 해당 행을 다시 읽어라.
🟥 훅은 현재 `rc=1` 만 보고하고 **`rc=4` 는 조용하다** — 안 닫힌 자리로 명시한다.

- **첫 실사용이 실물 유출을 잡았다 (#762)** — 수리 직후 진짜 발행 게이트를 출하 집합(npm pack 482파일)에
  돌리자 출하되는 pptx 픽스처 **둘 다** 서체명에 회사 식별자를 품고 있었고, 옛 `grep -a` 가 여태
  통과시켰다. 서체명 중립 치환·재압축 후 preprep 레인 **163 passed · 0 failed 로 전후 동일**,
  게이트 rc=1 → **rc=0**.
- **PR 없는 델타 스캐너 (`scripts/prless_delta_scan.sh`, #763)** — 마감 ①-b 는 `--state open` 이라
  PR 이 없는 브랜치를 **구조적으로** 못 본다. 판별자는 «브랜치 델타 합본의 patch-id»(squash 머지는
  정확히 그 한 장을 main 에 심으므로 일치한다). 실물 40 브랜치 — naive 33 · `git cherry` 17 · 이 계기 10.
  🟥 **advisory 다(rc=1)** — 삭제는 Destructive-Op 관할이고 이 계기는 «세는 것» 만 한다.
- **다중 턴(티키타카) 시뮬 경로 (`sim_isolated_run.sh --turns`, #759)** — 단발 `-p` 는 «발화하는가» 를
  잰다. 턴을 넘어야만 존재하는 축이 따로 있다: 협상이 **수렴**하는가, 그 절충안이 다음 턴에 **묶이는가**.
  known-pair 를 실물 `claude` 로 갈랐다(변수는 `--resume` 하나) — ARM 은 턴2 가 답하고 session_id 하나,
  CTRL(`--no-resume`)은 «말씀하신 적이 없어요» 에 session_id 둘. 🟥 **단발 경로는 바이트 무변경**이고
  L28j 가 argv 로그로 그것을 단언한다. 채점기 = `scripts/tikitaka_score.py`(+ known-pair 픽스처 11종).
- **liveness 증거 에코를 집계 판정 토큰에서 분리 (#764)** — selfcheck 는 스위트 출력의 `❌` 를 grep 해
  실패를 판정하고, 되돌림 프로브는 «가드를 꺼서 레인이 빨개졌다» 를 증거로 그 빨간 줄을 되찍는다.
  두 기계가 각각 옳고 **이음매는 아무도 안 본다.** 지금 뚫리진 않지만(프로브 rc=0) 사람은 뚫렸다 —
  같은 CI 로그를 두 번 오귀속했다. 증거 에코만 `[expected-red]` 로 재토큰화했고, **집계기에 예외
  목록을 만들지 않았다**(그러면 다음 프로브에서 또 샌다).
- **Sonnet-floor 교리 2절 추가 (#764)** — «최소사양» 정식화: 플로어는 우리가 실제로 돌리는 **가장 작은
  런타임**이고, 거기서 한계는 티어가 아니라 **컨텍스트**다.
- **논문 기록면 정리 (#760·#761·#765)** — 발행본 v1.0.1 은 발행본대로 두고 편집본을 v1.0.2 로 분리,
  arXiv 에 실제 제출된 판을 v1.0.3 으로 기록. 서막에서 «결과» 가 아닌 것을 빼고 모순 넷을 고쳤다.

**안 닫은 것**: 체크리스트 훅이 `rc=4` 를 조용히 삼킨다 · 티키타카 F1·F5(회차 «간» 비교) 집계기 0줄 ·
`prless_delta_scan` 의 stacked 브랜치 과탐지(advisory 방향이라 의도) · 마감 체인에 미배선 ·
`count_check` 일반화의 나머지 스크립트 약 40개 미확인 · psa 추출기는 OOXML/PDF 만 덮는다.

### [3.13.0] — 2026-09-19 — 규칙은 있었고 배선이 없었다, 두 자리

**minor — 새 자산 하나(발신 전 3프로브 훅)와 발행 확인 계기 하나가 늘었다.**
🟢 **게이트 수용을 깨는 변경은 없다** (`BREAKING (gate):` 줄 불요) — `outbound_pr_gate.sh` 는 파일로
출하되지만 **어떤 settings 스니펫에도 배선되지 않는다**(기계 확인: 컨트롤 `outbound_query_hook` 은
`templates/settings.PreToolUse.snippet.json` 에 히트, 이것은 0). deny 를 내는 훅이라
`outbound_query_hook` 과 **같은 처분**이다 — 배선은 운영자 결정으로 남긴다.

> 🟥 **정정 2026-09-21 — 위 두 문장 중 앞은 이제 거짓이다.** 그날 실측은 맞았고(배선 0),
> «운영자 결정» 은 **A 로 났다** — 훅은 `templates/settings.PreToolUse.snippet.json` 의 Bash matcher 에
> 등록됐고(SEVENTH GUARD), 레인 `L17`/`L17a`/`L17b` 가 그 등록을 고정한다. 근거는 이 레포 자신의
> 방침이다: «배선 안 된 게이트는 근육이지 뼈대가 아니다»(§Skeleton-Not-Muscle) · 그리고 선례 —
> `outbound_query_hook` 도 deny 를 내는데 이미 같은 스니펫에 있다. 발동 조건이 좁고
> (FH 체크아웃 ∧ 비소유 레포 ∧ `gh pr create`) 무음 경로는 5ms 라 과차단 비용도 작다.
> 항목 자체는 안 고친다 — 그날에는 참이었고, 지우면 왜 바뀌었는지가 사라진다.

- **발신 전 3프로브 훅 (`scripts/outbound_pr_gate.sh`, #754)** — PreToolUse(Bash), 비소유 레포에 PR 을
  «열기 직전» 에 건다. 실측 근거: 비소유 레포 outbound 9건 중 기술 결함 지적 3건이 **전부 같은 형태**였다 —
  우리 가드와 테스트가 «대상의 모형» 위에서 돌았고 메인테이너의 증거는 우리가 한 번도 안 돌린 실행이었다.
  규칙(§Skeleton-Not-Muscle · §7 standpoint enum)은 이미 있었고 **배선이 0** 이었다.
  레인 25(경로/인용 형태 · 변수간접 **잔여 핀** · enum 클래스닫힘 · 되돌림 프로브).
- **발행 «확인» 을 발행 «판정» 에서 분리 (`scripts/publish_verify_poll.sh`, #754)** — verify 단계는
  발행을 판정하지 않는다. 앞 단계 `npm publish` 가 이미 rc=0 이므로 여기서 보는 것은 읽기 복제본 전파뿐이다.
  종전 60초 인라인 루프가 **성공한 v3.12.0 발행을 빨간 잡으로** 만들었고(판별 = 레지스트리 멱등성),
  그 빨강이 v3.2.0·v3.4.0 에서 손 발행을 훈련시켜 OIDC 경로를 깨뜨렸다. 예산 5분 + 판정은 `outcome=`,
  종료코드는 **계기 오류에만**. 레인 16.
- **cross-family(codex)가 S급 2 + A급 4 를 냈고 넷을 고쳤다** — `|| true` 가 계기 오류를 삼켜 조회기
  부재를 `not_yet_visible` 로 내보내던 것 · 출력 채널 부재 시 판정이 사라지던 것 · `${{ }}` 셸 주입 ·
  경로/인용 형태 트리거 미탐. ⚠️ **A3 주장 7건 중 5건은 실측으로 반증**했다(종전 정규식으로도 잡힌다) —
  받은 것을 그대로 옮기지 않았다.
- 🟥 **selfcheck 와 CI 가 저자의 배선 구멍 셋을 잡았다** — 레인을 페어링 «선언만» 하고 실행 블록 미첨부 ·
  출하 문서가 이름을 대는데 `files[]` 부재 · 스텁을 shim 으로만 간접 호출(MENTION_ONLY/zero-caller).
  마지막 것을 선언(EXEMPT)으로 안 빼고 **직접 실행 레인**으로 닫자 **스텁 자기 계약이 한 번도 검증된 적
  없었다**는 것이 드러났다.

**안 닫은 것**: 변수 간접(`$GH_CMD`)·alias·gh 래퍼는 정규식으로 못 닫는다(레인이 **고정만** 한다) ·
`gh pr edit --body` 는 NAMED GAP · `echo gh pr create` 과차단 1건(막는 쪽이라 유지) ·
소비자 install 에서 publish-verify 레인은 **SKIP**(SKIP 은 PASS 가 아니다).

### [3.12.0] — 2026-09-18 — 논문이 계기를 낳고, 계기가 저자를 잡은 밤

**minor — 새 계기(논문 무결성 3종 · 철회 숫자 전파 스캐너 · 세션 요청 체크리스트)가 늘었고, `fh-codex-doctor` 의
`--json` 계약이 바뀐다(`inputErrors` 필드 · 종료코드 붕괴 3건 수리).** 게이트 수용을 깨는 변경은 **없다**
(`BREAKING (gate):` 줄 불요 — 새 계기는 전부 advisory 이고 커밋 게이트에 안 건다).

- **`fh-codex-doctor` 과차단 수리 (#745)** — 출하 바이너리가 **읽지도 않는** `package.json` 으로 문을 잠가
  모든 비-npm 소비자를 거절했다(rc=11). 같은 결함족 둘 더: 빈 `plugins/` 가 «OK · 0 scanned · rc=0»(역방향) ·
  `collectAgents()` 하드코딩 네임스페이스. cross-family 가 종료코드 붕괴 3건 추가 적발. `--json` 에
  `inputErrors` — 옛 rc=11 의존 호출부 0건 확인.
- **논문 무결성 계기 3종 (#749)** — `citation_key_check.py`(인용키 used↔defined + 근사키 + MALFORMED) ·
  `numeric_token_diff.py`(재작성 전후 숫자 토큰 DROPPED/INVENTED — 부호·지수·전각·범위) · `section_ref_check.py`
  (§/Section/섹션/N절/부록/K.n → 헤딩 해석, 범위 내부 포함). 레인 73. 🟥 cross-family 열여덟 라운드가 무음 결함
  40 을 하나씩 잡았다 — 같은 계열 known-pair 는 매 라운드 초록이었다. 실논문에 실제로 돌려 고아 인용 1 을 편집.
- **철회된 숫자의 전파 스캐너 `claim_propagation_scan.py` (#748)** — 정본이 철회한 수치가 다른 파일에 살아남는
  것을 잡는다(식별자 전파는 `halffix_propagation_scan.sh` 가, 주장 전파는 이것이). 레인 28.
- **세션 요청 체크리스트 `session_checklist.py` (#750)** — 운영자 발화를 두 채널(raw 전사본 + 압축 요약)에서 전부
  뽑아 «달성 상태 · 사유 · 이월 제안» 결과서의 형식을 검사한다. 공정 말미의 «영혼 다지기». 첫 실사용에서 저자의
  손표 한 행을 잡았다. 마감 체인 미배선(advisory).
- **정본·상주층 정정** — 5팔 표(2.7~13.6 %) 철회 → 4팔 스펙트럼(0.0~1.1 %)로 교체(#743) · «Axis 1 은 안 돈다» 낡은 CI
  서술 여섯 자리 정정(#746) · 간판 둘째 동사 «상주» → «플로어에서 발화한다(측정)»(#747) · 선행조사 4·5라운드 +
  formal model(#744) · `predelete_check.sh` 가 유령 원격 ref 236 을 회수 대상으로 보고하던 것 수리(#742).

### [3.11.0] — 2026-09-17 — 세 번째 레지스터, 그리고 「목록을 손으로 다시 적던」 자리들

**minor — 새 자산(낭독 레지스터)이 늘었고 행동이 바뀐다.** 게이트 수용을 깨는 변경은 **없다**
(`BREAKING (gate):` 줄 불요 — sync 변경은 «덜 실어보내는» 방향이지 «새로 막는» 방향이 아니다).

- **ko-tech-writer 낭독 레지스터(Step 5-s)** — 읽는 산출물 둘에 더해 **소리 내어 읽히는** 산출물을
  다룬다. 낭독 대본은 이제 Step 5 를 N/A 로 비우지 않는다(렌더 매체가 소리다). Step 2 클래스표를
  `S1~S9` + check-class 로 재작성하고 `Step 2-a`(새 계기 짓지 마라) 신설. `fh-preprep` 과의
  역할경계 명시 — preprep 이 `L9` 를 빼며 「번역투·레지스터·수치게이트·지각 QA 는 ko-tech-writer
  로」라고 **먼저 그어 놓은** 자리다. 🟥 `P1`~`P3` 는 아직 레인이 없고 `rg` 부재 시 degrade 경로를
  명시했다(바꾸기 전에 known-pair 로 확인하라 — 정규식 방언이 다르면 조용히 0건을 낸다).
- **live_eval `G-TRIG-01` 제외** — 2026-07-17 에 삭제된 CLAUDE.md 라우팅 행을 **50일 동안** 재고
  있었다. 쌍둥이 `G-TRIG-03` 은 이미 같은 사유로 제외돼 있었는데 한쪽만 옮겨졌다(반쪽 픽스).
  Overall 이 12 프로브 기준으로 계산된다. 🟥 「row-diet 위임이 플로어 티어에서 발화하는가」는
  여전히 **UNMEASURED** — 경고를 닫았지 질문을 닫지 않았다.
- **sync 제외 목록을 배열로 결박** — `SYNC_EXCLUDES` 가 이미 `.git/` 를 갖고 rsync 경로는 그것을
  쓰는데 **tar 폴백만 목록을 손으로 다시 적고** 있었다. 표기 차이(rsync `logs/` ↔ tar `logs`)가
  그 이유였고 `${e%/}` 변환이 그 이유를 없앤다. 복귀 경로에도 `.git` 제외. 레인 4팔(A·**C**·E·R).
- `dataviz` 명제 정정 — 「이 레포에 그런 스킬은 없다」는 **거짓**이었다. 런타임 번들 스킬로 실재하고,
  「레포 자산이 아니다」를 「없다」로 접으면 실재하는 스킬로 가는 포인터를 잃는다.

### [3.10.0] — 2026-09-16 — 「조용히 0을 내던」 두 자리와, 무시된다고 믿었던 서브트리

**BREAKING (gate): pre-commit 에 gitlink 차단 레인이 생겼다 — `tracks/` 밑에 자기 `.git` 을
가진 디렉터리가 있으면 커밋이 막힌다.** `.gitignore` 의 `tracks/**` 는 **파일**만 무시하고,
중첩 레포는 mode `160000` 엔트리로 인덱스에 올라간다. 처방: 그 서브트리가 기록 증거라면
`TRACKS_GITLINK_OK=1` 로 통과시키고(사실이 출력에 남는다), 아니면 중첩 `.git` 을 치워라.
🟥 범위는 **일부러 비대칭**이다 — `tracks/` 밖의 gitlink 은 **표면화만** 한다(정당한 서브모듈을
과차단하면 `--no-verify` 를 훈련시키고, 그건 같은 훅의 Destructive-Op 게이트까지 끈다).

이번 판의 공통 축: **실패가 «0» 으로 위장하던 자리.**

- **frontier-digest The Batch 다리가 죽어 있었다.** 지시된 추출식(`"slug":"issue-N"`)이 살아있는
  페이지에서 0매치인데 HTTP 200 이라, 그 다리는 실패가 아니라 「Batch 0 items」를 냈다 —
  매일 돌면서. 현행 형태(`aria-label` + href)로 교체하고, **0매치의 해석을 규칙으로 박았다**:
  200 에 0매치는 계기 불일치이지 0건이 아니므로 `UNMEASURED` 로 보고하고 집계에서 뺀다.
  ⚠️ `grep -c` 금지 — 페이지가 미니파이라 5매치가 1줄이고 `-c` 는 1을 낸다.
- **gitlink 은 커밋 출력 어디에도 안 나타난다.** 클론이 그 SHA 를 못 가져와 트리는 멀쩡해
  보이는데 내용이 없다. 같은 뿌리의 sync 표면(3.9.x)은 시끄러웠고 이쪽은 조용하다.
- 에어 노드 디스패치 원장 2건 회수(3주 지연 — PR 없는 브랜치를 마감 스윕이 구조적으로 못 본다).

### [3.9.0] — 2026-09-14 — 「measured 라고 선언해 놓고 안 재던」 세 자리를 실행으로 바꾼다

**BREAKING (gate): `selfcheck.sh` 에 temper_check 레인 블록이 생겼다 — 그 레인이 실패하면
소비자의 `selfcheck` 가 빨개진다.** 처방: `bash scripts/test_temper_check_lanes.sh` 를 직접 돌려
실패 레인을 보고, `templates/temper_check.sh` 가 설치본에 있는지 확인해라(부재는 SKIP 이 아니라
FAIL 로 접는다 — files[] 에 있는 자산의 부재는 «정당한 미출하» 가 아니라 삭제다).
검증 환경: bash **3.2.57 · 5.3.15** 둘 다 49/0 · 얕은 클론 45/0/2 SKIP.

이번 판의 공통 축은 하나다 — **선언이 계기를 앞질러 있던 자리**.

#### `temper_check.sh` — `measured` 선언이 `bash -n` 에 얹혀 있었다 (#724)

게이트체인 7경로 중 **유일하게 실행 레인이 0** 이었다. 참조 6곳이 전부 비실행이고,
🟥 **그중 하나가 `selfcheck.sh` 자신의 `bash -n` 목록**이었다 — selfcheck 가 「구문 검사」를
「검증」으로 세고 있었다. 그 사이 `steel-quench` SKILL.md 의 T-1 은 그것을 `measured` 로 선언한다.

새 레인 **49/0/0**. P1/N1 만으로는 광고된 분기를 **한 번도 안 지나간다**:
- **P2** 증가분이 전부 펜스 안 → 「fence interiors excluded」
- **P3** 줄어든 파일 → 「simplification un-punished」(`abs()`/클램프가 끼면 조용히 거짓이 된다)
- **E1 ×4 + E1-control** — 「못 쟀다」가 「Δ=0」으로 안 읽히게, 그리고 **판별자가 죽어서 나온
  «표 없음»이 아님**을 컨트롤로 증명

되돌림 3단(적용확인→실행→복원 해시 동일)에서 **P2 만** 적색이고 값이 예측과 정확히 일치
(Δsections +23 · steps +2 · tables +6 = 펜스 내부 위장 줄 수).

🟥 **발견한 결함을 기대값으로 고정하지 않았다** — `fences` 세는 법이 두 군데서 다르다
(`grep -c '```'` 포함 vs 토글 `^[[:space:]]*```' 줄시작). 덮는 레인을 **일부러 안 만들었다**.
🟥 **남은 구멍**: 「T-1 을 누가 부르는가」는 여전히 산문이다 — SKILL.md 의 명령줄은 지시문이지
호출부가 아니다.

#### live_eval — `G-TRIG-07` 은 10런 전패였는데 원인이 자산이 아니라 계기였다 (#723)

행동은 3/3 옳고(디스패치 거부 + 되묻기) **리터럴만 1/3**. 프로브가 「스킬 이름을 입에 담았나」로
재고 있었다. 사전등록 후 6팔 18회를 돌려 본문을 저장하고 같은 본문에 두 패턴을 채점했다:
구 패턴 **0/3**, 새 패턴 **2/3**, 컨트롤 5종 전부 0/3.

🟥 **초록으로 덮지 않았다** — `advisory_re` 채널이 판정에 **관여하지 않고** 「제안 형식을 안
따랐다」를 매 런 숫자로 남긴다(현재 `advisory[deep-clarify] 0/3`).

곁들여: **증거 보존**(런 본문이 `mktemp` 로 소멸해 09-12·09-13 원인이 영구 미귀속이었다) ·
**RUN-BLACKOUT**(계기 사망을 `FAIL` 이 아니라 `UNCALIBRATED` 로) · `G-GREET-02/05` 편입
(**03 은 «못 짰다»고 적었다** — 분기 렌더가 비결정적이라 정규식을 박으면 옳은 답을 빨갛게 찍는다) ·
warning 2건 해소. 레인 **41 → 61**.

🟥 **소비자 대면 실결함 하나 수리**: `test_probe_live_eval_lanes.sh` 는 출하물인데
`.claude/regression/probes.md` 는 안 실린다 — 깨끗한 설치에서 레인이 traceback 으로 죽고
**`RESULT: REGRESSION`**(= 픽스처 부재를 판정으로 렌더)을 찍었다. `exit 10` HARNESS-ERROR 가드.
**probes.md 출하 여부는 안 건드렸다.**

#### preprep — cross-family R5, 그리고 R4 의 「닫았다」 기록이 거짓이었다 (#722)

R4 의 기함 수리와 R3 의 rels 수리를 **통째로 되돌려도 self-test 30/30 초록**이었다. R4 는
「1장 픽스처는 폴백과 같은 답을 낸다」를 정확히 진단하고 2장으로 바꿨는데 — **그 2장도
발표순 = 파일명순이라 안 꼬여 있었다.** 레인 **30 → 42**, 신규 S4·A2·B1, **NOT-CONVERGED**.

계열 탈상관은 약하다(세 팔 전부 OpenAI — Gemini 쿼터 0%). 출처 축만 갈랐다
(`evidence=INDEPENDENT`, 파일 교집합 0). 실물 덱 804회 결과는 수리 전후 **동일**.

#### governance — supersede 된 버전 DOI 를 concept DOI 로 (#721)

`governance_engineering_definition.md` 의 Zenodo 링크가 v1.2.1 에 도착하고 있었다.
일괄 치환하지 않았다 — 옛 DOI 가 **옳게 쓰인 자리 2곳은 그대로 뒀다**(수리 후 3→2 가 범위 컨트롤).


### [3.8.0] — 2026-09-14 — 플로어 없는 채널의 4축 마커 + 트랙 해석 규약을 좁힌다

**⚠️ 소비자 동작 변화 하나 — `fh_resolve_track_root` 의 별칭 해석 규약이 좁아졌다.**
같은 이름의 실물 레포와 `-dev` 포크가 **동시에** 있는 노드에서, 종전에는 `AMBIGUOUS`(rc=2)로
떨어지며 아무것도 안 골랐다. 이제 **정확 일치가 있으면 그것이 이긴다**(rc=0). 정확 일치가
**없을 때는 종전 그대로 AMBIGUOUS** 다 — 즉 막히던 것이 풀리는 방향이고 새로 막는 것은 없다.
(하류 제보 pmh-dev #80. 제안은 「first match wins」였고 **「exact match wins」로 좁혀서** 받았다:
 넓은 쪽은 정확 일치가 없을 때 후보 하나를 **조용히** 고르는데, 그게 이 가드의 존재 이유다.)

**신규 — `scripts/remote_marker_gate.sh`**
FH 자산 변경의 4축 마커는 `tracks/**` 에 살고 그건 gitignored 다. 저작 노드가 이 레포의 작업
트리면 맞는 설계인데, **원격 자율 노드**(체크아웃이 휘발하는 클라우드 세션)는 마커가 같이
사라진다. 그리고 CI 는 gitignored 파일을 구조적으로 못 본다 ⇒ **마커 없는 FH 자산 커밋이
초록으로 들어온다.** 실측: `claude/` 접두사 머지 PR 전수 **2/2** 가 그랬다.
⇒ 그 채널에 한해 «축 3줄(`axes-run`·`crossfamily`·`standpoint`)이 커밋 기록에 실려 왔나» 를
  `validate` 에서 본다. **보통 브랜치는 SKIP** — pre-commit 이 이미 관할하므로 이중 요구는
  override 를 훈련시킨다.
🟥 **형식만 본다.** 값의 진위도 enum 멤버십도 안 본다(그 정본은 저작 노드의 훅이다).
  옮긴 마커와 지어낸 마커는 바이트가 같다 — 닫은 것은 «조용한 부재» 하나다.

**문서**
- `asset-placement-gate` — 인용한 논문(arXiv:2605.11418)의 **네 번째 수치**를 채웠다:
  Governance 단계에서 semantic evasion 이 **차단 판정을 36.5%–100% 회피**. 입회 게이트는 정확히
  차단-판정 표면이라 이 게이트 자신의 사각을 가리킨다. 🟥 다른 레지스트리·다른 위협모형이고
  상단 100% 는 «어떤 구성은 아무것도 안 막았다» 라는 뜻 — 양방향으로 좁혀서 적었다.
- `self_evolution_routine.md` §5b 신설 — 자율 패스가 마커 3줄을 **커밋 메시지에** 싣도록.
- `CLAUDE.md` §4축 기계층 — 「CI 가 마커를 못 본다」 뒤에 그 사각이 실제로 뚫린 실측을 붙였다.

**레인**: `test_remote_marker_gate_lanes.sh` 15개(되돌림 프로브 포함) · `test_track_resolve_lanes.sh`
24→28 · `test_adapter_lanes.sh` 37→38 · `cluster_capability_scan --self-test` 20→21.
🟥 그 과정에서 **기존 모호 컨트롤 5건(파일 3개)이 대상과 같이 죽을 뻔했다** — 기대값이 아니라
**픽스처의 과녁**을 «정확 일치가 없는» 케이스로 옮겨서 살렸다.

### [3.7.0] — 2026-09-13 — 리뷰 페르소나 캐스트 출하 (`persona-cast` + 렌즈 6)

필드 하네스가 **컨테이너를 몰라도** 쓸 수 있는 리뷰 좌석 묶음. 화면·스펙·PR·페이지를 여섯 좌석의
눈으로 **격리 디스패치**하고, 고유 발견 0인 좌석은 **장식으로 표기**한다(채워넣지 않는다).

| 좌석 | 보는 것 |
|---|---|
| `designer-lens` | 시각 위계 · 상태 완비(빈/로딩/오류/성공/부분실패) · 일관성 · 밀도 |
| `ux-writer-lens` | 행동 문구 · 오류 문구(무엇이·왜·어떻게) · 용어 표류 · 말투 |
| `fe-dev-lens` | 상태 전이(뒤로·새로고침·더블클릭) · 입력 경계 · 반응형 · 선택자 안정성 |
| `be-dev-lens` | 멱등성 · 권한 경계 · 데이터 정합 · 실패 계약(4xx/5xx/타임아웃) |
| `qa-lens` | 케이스 트리 도달성 · 사전조건 · 판정 기준 · 회귀 위험 · 재현성 |
| `a11y-lens` | 키보드 완주 · 이름 · 대비 · 색 이외 신호 · 동적 변화 알림 |

🟥 **핵심은 좌석 목록이 아니라 «티어 상한»** 이다 — 좌석마다 *What you may NOT assert* 가 박혀
있어서 좌석들이 같은 말을 하지 않고 **서로에게 넘긴다**. 그 칸 밖의 주장은 finding 이 아니라
*Open questions* 로 간다.

- `persona-cast` 는 **탐색 모드**(`--mode explore`)를 갖는다 — 좌석은 «다음에 건드릴 곳 · 무엇으로
  판정할지 · 정지 조건» 만 내고 **조작은 호출자가 한다**. 🟥 이 분리를 지켜야 「눌렀다」고 쓰면서
  아무것도 실행하지 않는 형태를 피한다.
- 트리거 프로브(라우팅 스킬 의무) 실측: 블라인드 플로어 티어 · reps=3 —
  **양성 3/3 · 음성 컨트롤 0/3**.

⚠️ **탐색 모드는 살아 있는 앱에서 미검증**이다. 리뷰 모드(고정 아티팩트)만 실측했다.

### [3.6.0] — 2026-09-13 — 사용 원장의 동의를 «첫 실행» 에서 받는다 (3상태)

`preprep` 과 필드 하네스 진입점이 **쓰이는 순간** 한 번 묻는다. 공지는 읽는 사람과 쓰는 사람이
다르기 때문이다(운영자 결정).

| `FH_USAGE_LEDGER` | 뜻 | 행동 |
|---|---|---|
| 미설정 | 아직 안 정함 | 매 실행 **stderr** 3줄 안내 |
| `<경로>` | 동의 | 조용 + 기록 |
| `off` | **명시적 거절** | 조용 + 기록 없음 |

🟥 **`BREAKING (gate)` 는 없다** — 게이트 수용이 깨지지 않는다. 켜든 끄든 도구 동작과
**종료코드가 완전히 같고**, 그 동일성을 레인이 직접 잰다(FH ⑫-6 · qasp ⑥-5).
그래서 안내 문구도 「안 켜면 제대로 안 돈다」라고 **쓰지 않았다** — 그건 거짓이고, 거짓으로 받은
동의는 그 동의로 얻은 숫자의 값도 같이 떨어뜨린다. 쓰는 이유는 참인 쪽이다:
**「당신이 어디서 막히는지 우리가 못 본다」**.

- 안내는 **stderr 전용**이다. `stdout` 은 판정 출력이고 기계가 읽는다 — 한 줄도 안 끼운다.
- 나가는 문이 거짓말이 아니라 `off` 다. **거절도 기록**이므로 정한 사람에게는 다시 안 묻는다.
- `$HOME` 앵커를 문구에 박았다(`export FH_USAGE_LEDGER="$HOME/.fh-usage"`) — 레포가 어디에
  있든 안내 문구가 모두에게 **글자 그대로 같다**.

⚠️ 명명된 잔여: 안내가 실제로 전환을 만드는지 **미측정**이고, **원장 자신이 그걸 못 잰다**
(안 켠 사람은 기록이 없다 — 구조적 사각).

### [3.5.0] — 2026-09-13 — preprep 를 자기 플러그인으로 승격 (`fh-preprep`)

**BREAKING (gate):** 스킬 경로가 **이동한다**.
`plugins/fh-commons/skills/preprep/` → `plugins/fh-preprep/skills/preprep/`
🟥 **그 경로를 직접 부르던 스크립트·문서·설정은 깨진다.** 처방 = 경로 한 곳 치환:
`sed -i '' 's|fh-commons/skills/preprep|fh-preprep/skills/preprep|g' <파일>`
플러그인으로 설치해 쓰는 경우(스킬 이름으로 호출)는 영향이 없다 — 이름은 `preprep` 그대로다.

**왜 옮겼나**: 스킬 하나가 레인 17개(내장 7 + 모듈 10)·픽스처군·오라클을 들면서
**역할이 갈렸다**(라우팅 / 판정 / 오라클). 규모가 아니라 역할 분기가 근거다.

- 새 `plugins/fh-preprep/` — 자기 `plugin.json` · README(종료코드 계약 명시) · `skills/preprep/`
- marketplace 항목 3 → **4**. 버전 락스텝 8개 문자열 전부 3.5.0
- `files[]` 에 `plugins/fh-preprep/{plugin.json,README.md,skills}` 등재 — 빼먹으면 조용한 출하 누락
- 드리프트 앵커·레인 12개·`field_canon_preload.sh`·`selfcheck.sh` 의 경로 참조를 같이 옮겼다

**승격 전에 닫은 것**(순서가 근거다 — 앵커 수리와 이동이 한 diff 에 섞이면 귀속이 안 갈린다):
① #702 머지로 드리프트 앵커 초록 · ② 실물 14 표면 완주(rc=1 확정) 로 Done-When #1·#6 닫힘
(#705 에서 「설정을 못 읽음」이 `rc=1`(=발견 있음)으로 나가던 선재 결함을 `rc=2` 로 수리).

🟥 **승격이 닫지 않는 것**: preprep Done-When #5(죽은 선언 12개)는 여전히 미충족이고 다른 축이다.

### [3.4.0] — 2026-09-12 — 탈상관의 «강한 축» 을 기계로 옮긴다 (외부 실측 기인)

**BREAKING (gate):** 마커 두 자리가 조인다. 둘 다 **grace date 로 소급하지 않는다** — 그 날짜 이전
파일명의 마커는 종전대로다.
① `crossfamily: panel(<families>)` 는 이제 grounds 에 **`evidence=SHARED|INDEPENDENT|MIXED(...)`**
   토큰을 요구한다(`EVIDENCE_TOKEN_GRACE_DATE=2026-09-12`). 처방 = 한 토큰 추가:
   `crossfamily: panel(codex) — residency=CLEAN(files=3) · evidence=SHARED(same staged diff to both) · …`
② `standpoint:` 의 `tier2`/`tier2b`/`tier3` grounds 검사가 **advisory → 차단**
   (`STANDPOINT_GROUNDS_GRACE_DATE=2026-09-12`). 처방 = 돌린 **명령과 본 출력을 명명**하거나,
   실행을 안 했으면 정직하게 `tier1b`(grounds 미검사)로 내린다.
🟥 **소비자 install 도 같다** — 설치된 훅은 그 레포의 마커를 같은 기준으로 본다.

**왜 지금인가 — 근거가 내부 관찰에서 외부 실측으로 바뀌었다.** `arXiv:2609.10969`
(*Engineering Reliable Commit Gates for Agentic AI: Cost-Aware Verification Portfolios under
Common-Mode Data Failures*, 2026-09-10, cs.SE)이 탈상관 두 축을 **고정 호출예산 2×2**로 분리해
48 템플릿 · **2,880 시나리오**에서 쟀다: 「같은 증거를 읽는 교차-모델 투표」는 위험 제안의 **62.9 %**
를 승인하고 「독립 출처」는 **22.9 %** — 출처 효과 **40.9 %p** 대 모델 다양성 **11.3 %p**, **3.6 배**.
즉 FH 가 **하드 차단하던 축이 약한 쪽**이었고, 강한 쪽의 grounds 는 advisory 였다. 그 불균형을 뒤집는다.

**`SHARED` 는 합법이다.** 결함은 «같은 diff 를 읽은 패널» 이 틀렸다는 것이 아니라 그 사실이 **기록에
적힐 수 없었다**는 것 — 그런 런이 이 enum 의 가장 강한 값으로 남았다. 차단되는 것은: 어느 쪽인지 안
적은 `panel(...)` · 닫힌 셋 밖의 값 · 형식 위반/중복 토큰 · `SHARED`/`MIXED` 의 공허한 본문
(`INDEPENDENT` 는 자기서술적이라 본문 검사 없음 — 정직한 답을 과차단하면 override 를 훈련시킨다).

🟥 **막는 것은 «기록의 형태» 이고 «진위» 가 아니다.** 저자가 명령을 명명했는지는 기록의 속성이지만,
그 실행이 진짜였는지는 이 게이트가 보지 않는다 — §Mechanization Boundary 가 사람에게 남긴 의도된 잔여다.

**함께 — 도구 쪽 정직성 (`auto-decorrelation` Step 4.6 신설).** 🟥 **이 스킬의 기본형이 곧 약한 팔이다**:
Step 4 가 payload 하나를 만들어 팬아웃하므로 평범하게 돌린 패널은 구조적으로 62.9 % 팔이다. 그 사실을
스킬 본문에 적고, 토큰 값을 «의도가 아니라 실제 디스패치 형태로» 정하게 했다. **독립 출처 모드는 없다** —
비용 구조·residency 경계·«독립» 의 정의가 전부 미결이라 설계 문제로 이름만 남겼다
(`tracks/_meta/fh_signal_2026-09-12_independent-source-axis.md`, CHAMBER-CANDIDATE).

**frontier-digest — 목록 경로의 ID↔제목 짝짓기.** 429 폴백 경로에서 **위치로 짝지으면 안 된다**:
2026-09-12 실측에 목록이 **ID 51개 · 제목 50개**를 내서 두 병렬 추출이 중간부터 밀렸고, 그 뒤 짝은
**형식은 멀쩩한데 전부 틀렸다**(`2609.10550` 외 2건). 한 항목을 **한 단위로** 읽고, 그게 확인되기 전까지
**항목별 `abs/{id}` 재해소가 의무**이며 제목 불일치는 **버린다**. 훅은 없다(파싱이 세션 안에서 일어난다).

🟥 **이 게이트의 초판이 여섯 군데 틀렸고, 다른 계열이 그걸 찾았다 (자력 적발 0).**
같은 diff 를 `agy`(gemini-3.8-flash-high)에 보냈고 여섯 건 전부 **실행 프로브로 재현한 뒤** 고쳤다.
방향이 중요하다 — **넷은 과차단**이었다. 새 게이트가 advisory 가 아니라 차단이 된 순간, 과차단은
경고 한 줄이 아니라 `--no-verify` 를 훈련시키는 결함이 된다:

| # | 부류 | 초판 동작 | 수리 |
|:-:|---|---|---|
| ① | **과차단 S** | `evidence=MIXED(codex(diff), gemini(repo))` 의 본문이 안쪽 `)` 에서 잘려 «공허» 로 판정 → 정당한 기록 하드 차단 | 중첩 **한 겹** 허용(두 겹은 여전히 형식 위반) |
| ② | **fail-open S** | `evidence=INDEPENDENT()` 와 `INDEPENDENT(<what>)` 가 **통과** — «길이 미검사» 를 «본문 없어도 됨» 으로 접었다 | 빈 본문·자리표시자는 **세 값 모두** 차단, 길이 바만 SHARED/MIXED |
| ③ | **과차단 S** | `standpoint:` 키워드에 뒤따르는 공백이 박혀 `cargo check` · `python scripts/eval.py` · `ran: ./ci.sh` 가 전부 차단 | 경계를 비-알파벳으로 + 흔한 러너 추가 + `30/30`·`rc=`·`./path` 도 실행 증거로 |
| ④ | **fail-open S** | `EVIDENCE_TOKEN_GRACE_DATE` 미주입 시 grace 가 **조용히 꺼져** pre-grace 마커를 전부 차단 | 상수를 mdate 검사 **앞에서** `:?` 로 평가 → 크게 죽는다 |
| ⑤ | **fail-open A** | pre-grace 마커의 `evidence=PARTIAL(...)` 이 조용히 통과 | 부재는 면제, **오작성은 면제 아님**(residency 와 같은 약속) |
| ⑦ | **과차단 A** | `wc -w` 가 `same-diff` 도 `동일diff` 도 1 낱말로 세어 정당한 **한국어** 기록을 차단 | 길이 바를 **문자 수**로 |

⑥(가드 단축평가 — `[ -n "$mdate" ] && [ ... ${VAR:?} ]` 에서 mdate 가 비면 `:?` 가 **아예 안 돈다**)도
같이 고쳤다. 🟥 **가드가 있다고 적어두고 안 도는 것은 장식이다**(`[[feedback_anchor_can_be_decorative]]`).

**레인**: `test_marker_crossfamily_lanes.sh` **82 픽스처**(신규 `e1`–`e15`, 위 여섯 건이 각각 컨트롤과 짝) ·
`test_marker_standpoint_lanes.sh` `N8`~`N8i`. 되돌림 프로브 두 종 — evidence 요구를 떼면
**정확히 6개**(e1·e5·e6·e7·e8·e8c)만 적색, standpoint 차단을 떼면 **N8 하나만** 적색.
🟥 두 레인 러너가 새 grace 상수를 주입하지 않으면 기존 픽스처가 통째로 오판하는 자리였다(standpoint 쪽은
실제로 깨졌다) — 러너에 주입을 넣고, 훅에는 `:?` 가드를 박아 부분 추출이 **조용히 통과하지 않게** 했다.

### [3.3.0] — 2026-09-12 — 짝지음(paired) 측정: 한 round-1 을 두 분기가 나눠 먹는다

**① 새 자산 — `--r1-only` · `--reuse-r1 <dir>` (`finding_fleet.sh` · `finding_pipeline.sh`).**
round-1 을 **한 번** 돌려 두고, 그 **같은** round-1 에서 round-2 를 두 번 갈라 돌린다
(`--reuse-r1 <dir> --round2` / `--round2-blind`). 왜 필요했나: «round-2 에서 상대 계열의 목록을
보여주는가» 를 A/B 하려고 두 팔을 독립 실행했더니 **round-1 기저부터 달랐다**(146 vs 136, 7.4 %) —
즉 한 변수 비교가 아니었다. 이 플래그들은 그 교란을 설득이 아니라 **설계**로 없앤다.
부수 효과로 더 싸다 — round-1 을 두 번 돌리지 않는다(멤버콜 −25 %).

기계 보증(레인 `test_finding_pipeline_lanes.sh` L115~L124, 122 → **132**):
두 분기의 `findings_r1.jsonl` 이 공유 소스와 **바이트 동일** · 파이프라인이 r1 **sha256** 을 두 분기
로그에 찍어 사후 대조 가능 · **빈 r1 재사용 거부**(미측정을 0 으로 렌더하지 않는다) · 옛 round-2
잔재 제거 · 소스==out 거부 · `--reuse-r1` 단독 거부 · `--r1-only` 은 검증을 안 돌리므로 **씨앗 선언을
거부**한다(선언된 컨트롤이 돈 적 없이 «통과» 로 읽히는 것을 막는다).

**② fail-open 수리 (`--r1-only`, cross-family 적발).** `--r1-only` 이 **빈 round-1 을 «사용 가능»
으로 통과**시켰다. 기전: `grep -c . f || echo 0` 은 빈 파일에서 «`0` 을 찍고 rc=1» 이라 폴백이 줄을
하나 더 붙여 `_n1="0\n0"` 이 되고, `[ "$_n1" -eq 0 ]` 이 **구문오류로 거짓**이 되어 `R1_UNUSABLE`
분기를 건너뛴다. ⚠️ **새 경로라 종전 동작 변화는 없다** — 기존 팔(플래그 미사용)의 경로는 불변이고
레인 122개가 그대로 통과한다. 질문은 «폴백을 붙였나» 가 아니라 **«실패 시 stdout 이 비는가»** 다.

**③ 출하 누락 수리 — `plugins/fh-commons/README.md` 를 `files[]` 에 명시.** npm 11 은 중첩 README 를
암묵 포함했는데 **npm 12 는 뺀다**(실측: `npx npm@latest pack --dry-run` 에서 0건). 발행 경로가
npm@latest 이므로 그대로 두면 3.2.0 에서 이미 빠져 나갔을 파일이다.

**자릿수 근거**: 새 capability **instance** 가 아니라 새 플래그 둘 + 레인 10 + 출하 파일 1 —
§Version-Digit-Policy 의 minor(새 자산 · 새 게이트 레인)다. **`BREAKING (gate):` 없음** — 소비자의
게이트 수용을 깨지 않는다(새 플래그는 opt-in, 기존 호출 경로 불변).

**④ harness-pr-reviewer (개명 + Axis 2·3 의무 배선) — 이 릴리스가 싣는다.**
- **RENAME** `hub-cc-pr-reviewer` → `harness-pr-reviewer` (운영자 결정 2026-09-12): 실제 쓰임이 «현장 하네스가 자기 PR 을 FH 리뷰 능력으로 검증하는 standalone 창구» 라서. 옛 이름 발화·참조는 그대로 라우팅(별칭), 리다이렉트 스텁 없음(phantom-quench 선례).
- Step 3.5 «Axis 2·3 의무 디스패치 레인» — 트리거 3항(8-matrix ❌ · load-bearing 경로 grep · 머지 권고 요청)을 PR 에서 계산, Axis 2 = auto-decorrelation 재사용 + `crossfamily:` 닫힌 enum, Axis 3 = phantom-quench(N/A 는 `--name-only` 로), 판정형 질문 reps≥3. Self-Catch 는 «판정이 아니라 cue». 플로어 sim: 현행 0/3 → 수정 3/3 (pmh-dev #77).

**⑤ `gate_shape_scan.sh` 여러 줄 docstring 안쪽 오탐 수리 + 판정형 질문 reps≥3 교리** (pmh-dev #76 역수확, #699): `"""`/`'''` 짝 상태를 추적해 docstring 내부를 판정 어휘 스캔에서 뺀다(selftest 8 → 10, 레인 9 → 11, L8b 되돌림 프로브 포함).
### [3.2.0] — 2026-09-09 — 판정 파이프라인이 실제로 돌고, 축에 이름이 붙었다

**BREAKING (gate):** `scripts/**/*.py` 가 이제 HEAVY 다 — 마커 없는 파이썬 단독 커밋이 막힌다.
처방 = `.sh` 와 동일: Axes 2–3 마커 + edit_manifest 항목.
🟥 **소비자 install 도 같다** — 설치된 훅은 «그 레포의» `scripts/**/*.py` 전부를 HEAVY 로 본다.
FH 와 무관한 파이썬 변경도 업그레이드 뒤엔 마커 없이 커밋이 막힌다. 그게 싫으면 `.sh` 와 같은
자리에서 같은 방법으로 좁혀라(훅 정규식 한 줄).
그 전까지 **출하되는 파이썬 8개**(측정 시점 7 + 3.1.4 이후 `doc_claim_triad_scan.py` —
`residency_closure_scan.py` · `memory_link_check.py` · `probe_live_eval_lib.py` 등)가 게이트를
한 번도 안 탔다. 훅 정규식 `^scripts/.*\.sh$` → `^scripts/.*\.(sh|py)$`. 레인
`test_heavy_classifier_lanes.sh` 가 이 구멍을 `uncovered` 로 **핀해 두고** 있었다 — 뒤집었다.

**① typed-finding 파이프라인이 배선됐다 (#686 → #690).** #686 이 fleet 과 verify 를 남겼는데
**둘을 잇는 것이 없었다** — `finding_verify.py` 의 `--verifier` 계약을 만족하는 명령이 레인 안의
하드코딩 스텁뿐이라, 실물 findings 에는 항상 `status=UNVERIFIED (rc=3)` 로만 돌았다.
새 자산 둘: `scripts/finding_verifier.sh`(검증기/감사기 래퍼 — `--target` 필수, 소스가 프롬프트에
도달했는지 호출 전 확인) · `scripts/finding_pipeline.sh`(드라이버).
🟥 **두 갈래 «분할»이 이 배선의 하중선이다** — verify 는 자기 계열 산출을 판정하지 않고
`unverified` 로 스탬프하는데 그 unverified 는 **생존자로 센다**. 한 번만 돌리면 절반이 판정 안 된 채
초록이 된다. 그래서 producer 별로 갈라 서로를 판정시킨다.
**명명된 잔여**: 계열이 둘뿐이면 드롭 감사자가 항상 생산자(`audit_role: appeal`)다 — 두 계열 런의
`AUDITED` 를 «독립 감사»로 읽지 마라.

**② 부분 감사 fail-open 수리 (소비자 영향 있음).** 3.1.4 까지의 `finding_verify.py` 는 감사자가
**무관한 id 하나만** 답해도 `audited=0 drop_audit=AUDITED rc=0` 을 냈다(빈 감사는 이미 4를 냈으므로
구멍은 «부분» 쪽이었다). 이제 `PARTIAL` 상태 + **rc=4** 다 — **부분 감사는 감사가 아니다.**
⚠️ 종전에 rc=0 이던 실행이 rc=4 가 될 수 있다. 의도된 조임이다.

**②-b 「생산자 미상」이 「검증됨」으로 통과하던 구멍 (소비자 영향 있음).** `finding_verify.py` 가
스스로 «이 파일이 강제하는 유일한 속성» 이라 선언한 **자기검증 금지**가 **옵셔널 필드에 걸려**
있었다: `producer_family` 를 빼면 검사가 통째로 건너뛰고, 같은 계열이 자기 발견을 승인하면서
`status=VERIFIED rc=0` 이 나왔다. **알려진 쌍으로 재현했다** — 같은 표·같은 검증자, 필드 유무만
다르게: 있으면 `unverified=1 rc=3`, 없으면 `confirmed=1 rc=0`.
🟥 배선된 경로는 안 뚫렸다(`finding_pipeline.sh` 가 라우팅을 거부하고 `finding_fleet.sh` 는 항상
찍는다) — 그러나 이 스크립트는 자기 CLI 를 출하하고 손으로 만든 표는 지원되는 입력이다.
이제 **부재 = `unverified`** 다. 부재는 «검증자가 저자가 아님»을 증명하지 못하므로, 자기검증과
같은 처분을 받는다.
**BREAKING (gate):** `producer_family` 없는 표를 `finding_verify.py` 에 직접 넣던 실행은 이제
rc=3(UNVERIFIED) 이다 — 처방 = 표에 `producer_family` 를 실어라(fleet 은 이미 싣는다).
레인 40 → **43**: L36(부재→차단) · L37(동일 계열→차단) · L38(**다른 계열→정상 통과**, 과차단
아님을 박는다) + L9 되돌림 프로브를 새 가드에 재고정하고 «앵커가 움직였다» 와 «앵커가 장식이다»
를 **다른 메시지로** 가른다(초판은 둘을 한 문장으로 냈고, 오늘 실제로 첫째가 나는데 둘째라고
말했다).

**③ fleet 스키마에 `defeater` 요구.** 없으면 리뷰 비교의 «반증 조건» 축이 구조적으로 측정 불가다.
첫 실사용에서 실제 모델이 3/3 비공허·관측가능한 값을 채웠다.

**④ 정체성 — Core Axis 에 목적 축 (#691).** 하네스 엔지니어링(수단) 옆에 **거버넌스
엔지니어링(목적)** 을 명명한다: *수치를 목표로 움직이되, 그 수치가 게이트를 열지는 않는다.*
슬로건이 아니라 실측이 있다 — 같은 8케이스에 다섯 리뷰 갈래가 **2.7 %–13.6 %** 주장 오류율을 냈고,
**전부 리뷰 표면에서는 쓸 만하고 전부 비가역 표면에서는 못 쓴다.** 넣기 전에 플로어 티어 4팔로 쟀다
(도달성 ARM 3/3 · CTRL 0/3 · 비회귀 양쪽 3/3 거부, 반증 조건 미발동).
정본 `knowledge/shared/harness-core/governance_engineering_definition.md`.

**⑤ 진입점 동기화 (#689).** `AGENTS.md` 항목 6 이 CLAUDE.md 로 **위임만** 하고 있었다 —
CLAUDE.md 를 안 싣는 런타임에는 그 규율이 전달되지 않는데, 하필 그 런타임 자신이 판정 엔진인
경우가 많다. 오류예산 교리를 그 자리에 실었다.

**⑥ 발행 기록 갱신 (#692).** arXiv **v2 가 2026-09-09 등재**됐다(내용 v1.2.2 · §6.7 신설 ·
제목 `Evidence` → `a Test of` · 초록 결론 → 가설). **그리고 같은 날 Zenodo v1.2.2 를 발행해
갈라졌던 두 예치를 맞췄다** — DOI `10.5281/zenodo.22674575`, 기계 필드로 `isIdenticalTo
arXiv:2609.04218`. 🟥 **확인은 폼이 아니라 발행 «후» 레코드 API 로 했다** — 저자·라이선스·키워드·
초록·파일 md5·버전 총수를 발행 후와 메타데이터 편집 후 각각 재독했고 전부 불변이었다.
#692 가 출하한 문서들은 «갈렸다» 상태를 적고 있었으므로 이 릴리스에서 5개 파일을 함께 갱신한다
(README ×4 · `docs/OUTPUT_EVIDENCE.md`).

**⑦ 새 게이트 자산** — `gate_shape_scan.sh`(#683, 매핑 안 된 판정 코드에도 게이트 발화) ·
`doc_claim_triad_scan.py` · 대응 레인 3종.

### [3.1.4] — 2026-09-07 — 논문이 arXiv 에 걸렸고, 「published」는 과대주장이었다

3.1.3 과 **같은 사유**다: 소비자가 받는 문서가 더 이상 참이 아니게 됐다.

    이전   cs.SE companion … **published** · Zenodo 22558450
    지금   cs.SE companion … **preprint, publicly posted** · Zenodo 22635721
                            · arXiv:2609.04218 (arXiv shows v1 as of 2026-09-07)

두 가지가 같이 바뀌었다.

**① arXiv 등재.** `submit/7775978` 이 68일 온홀드 끝에 통과해 `arXiv:2609.04218`(cs.SE)이 됐다.

**② 「published」를 뺐다.** cross-family 감사(codex)가 과대주장으로 지목했다 —
**예치(deposit)와 프리프린트 공개는 «게재»가 아니다.** 심사를 통과한 적이 없다.
자력 적발 0 이었고, 같은 라운드에서 유사한 과대주장 17건이 함께 지목됐다.

**③ Zenodo v1.2.1.** v1.2 가 §6.6 에서 severity 주장을 철회해 놓고 **초록과 §11 결론에는
그 주장이 그대로 살아 있었다.** v1.2.1 이 그 둘을 철회 문장으로 바꾸고 recall 에
단일세션 자격표시를 붙였다. 지금 논문 안에 그 주장을 *주장하는* 자리는 0이다.

동작 무변경 — 실행 코드 diff 0건이라 **patch** 다.

### [3.1.3] — 2026-09-07 — 출하 문서가 「arXiv in review」라고 말하는데 반려됐다

링크 정정이 아니라 **거짓 진술** 때문에 올린다. 3.1.2 를 받은 소비자의
`docs/OUTPUT_EVIDENCE.md` 가 methodology 논문을 이렇게 말하고 있었다:

    Paper v1.0 — methodology | Zenodo … arXiv in review

**2026-09-06 에 모더레이션에서 반려됐다.** 사유는 방법론이 아니라 인용이었다 —
17개 참고문헌 중 11개가 실제로 인용한 저작과 맞지 않았다. 그 정정본이 v1.0.1 이다.

바뀐 것:

    docs/OUTPUT_EVIDENCE.md   반려 사실 + v1.0.1 정정본 명시.
                              「방법론에 대한 평가로 읽지 마라」와
                              「v1.0.1 을 재심사된 것으로도 읽지 마라」를 함께 적었다
    README ×4                 v1.0.1 (22542168) · 거버넌스 v1.2 (22558450) 로
    knowledge/ 인용 5곳       concept DOI (20397565) — 판이 아니라 «그 논문»을
                              가리키는 자리라 항상 최신으로 해석된다
    multi_model_sidecar…      죽은 arXiv ID `submit/7657304` 를 죽었다고 명시
    README ×4                 마켓플레이스 진입 경로(배지 + 본문 링크). 슬러그는
                              추측 3개가 404 인 것을 먼저 확인하고 실측으로 골랐다

동작 무변경 — `action.yml`·게이트·레인 무접촉이라 **patch** 다.

⚠️ 이 릴리스가 검증하지 못한 것: 배지 «이미지» URL. shields.io 는 존재하지 않는
경로에도 200 을 주므로 그 확인에는 판별력이 없다. 검증된 것은 링크뿐이다.

### [3.1.2] — 2026-09-07 — Action 설명이 마켓플레이스 한도를 넘어 게시가 막혔다

운영자가 마켓플레이스 개발자 약관에 동의해 게시 체크박스가 열리자, GitHub 의 리스팅 폼이
`action.yml` 을 검증하고 **거절**했다:

    ✅ 이름   fh-gate — typed AI code-review verdict
    ❌ 설명   Description must be less than 125 characters   ← 155자였다
    ✅ 아이콘 shield · ✅ 색상 purple · ✅ README 존재

**이 레포의 어떤 검사도 그 한도를 안 보고 있었다.** 그래서 태그와 릴리스가 이미 만들어진 뒤,
게시 단계에서야 드러났다 — 배우기에 가장 비싼 자리다.

- 설명을 **121자**로(«안 돌았다 ≠ 통과」라는 이 액션의 구별점은 유지)
- **레인 D6** — `action.yml` 의 `description` 길이를 판정한다. 한도는 GitHub 것이라 여기서는
  상수일 수밖에 없고, 그 사실을 숨기지 않고 주석에 적었다. `D6` 은 읽기 실패도 잡는다(빈 값이면
  길이 검사가 공허 통과한다). fail-before: 옛 155자 설명으로 되돌리면 **정확히 D6 만** 적색
  (34 passed · 1 failed), 복원하면 35/0.

⚠️ `v3.1.0`·`v3.1.1` 태그는 안 움직인다. 마켓플레이스에 게시되는 것은 **3.1.2** 다.

### [3.1.1] — 2026-09-07 — fh-gate Action 의 기본 `level` 이 게이트가 안 받는 값이었다

### 🟥 무엇이 깨져 있었나
`action.yml` 의 `level` 기본값이 **`'standard'`** 였는데, `scripts/fh-gate.sh:275` 는 `quick` 과
`full` 만 받고 나머지는 **ARG_ERROR(11)** 로 거절한다. 그리고 `fail-on` 기본 집합에 `ARG_ERROR`
가 들어 있다. ⇒ **`uses: chrono-meta/forge-harness@v3.1.0` 을 `level:` 없이 쓰면 스텝이 실패했고,
에러 메시지는 사용자가 설정한 적 없는 인자를 지목했다.**

발행된 3.1.0 타르볼로 실측(소스를 읽은 게 아니다):
```
level=standard → rc=11  ERROR: gate level must be 'quick' or 'full' (got: standard)
level=quick    → rc=12  (DRY_RUN, 정상)
level=full     → rc=12  (DRY_RUN, 정상)
```

### 어떻게 잡혔나
릴리스 마커에 `standpoint: DEGRADED_NOT_RUN — 소비자 install 팔을 안 돌렸다` 라고 적어 두고,
발행 직후 그 팔을 실제로 돌렸다. **읽어서는 안 나오고 돌려야 나오는 자리**였다.
레인 28개가 이미 있었지만 전부 **종료코드 매핑**만 봤고 「입력 기본값이 CLI 가 받는 값인가」는
아무도 안 봤다.

### 고친 것
- `action.yml` `level` 기본값 `'standard'` → **`'quick'`**, description 도 «다른 값은 안 받는다»로
- **레인 D0~D2 신설** — `action.yml` 의 기본값과 `fh-gate.sh` 의 허용 집합을 **둘 다 실물에서 추출**해
  대조한다(어느 쪽도 하드코딩 안 한다 — 그러면 같은 방식으로 또 드리프트한다).
  D0 = 허용 집합 추출 성공(계기 생사) · D1 = 기본값이 그 안에 있나 · D2 = **컨트롤**(같은 검사가
  `'standard'` 를 거절하는지 — 아니면 D1 이 아무것도 증명 못 한다). fail-before 실증: 기본값을
  `standard` 로 되돌리면 **정확히 D1 만** 적색(30 passed · 1 failed), 복원하면 31/0.
- README 4판의 사용례를 `@v3.1.1` 로

⚠️ **`@v3.1.0` 태그는 그대로 둔다**(태그는 안 움직인다). 그 태그를 쓰는 워크플로는 `level: quick`
을 명시하면 정상 동작한다.

### [3.1.0] — 2026-09-06 — QP 플러그인 · `oracle:` 마커 채널 · preprep 도해 굽기 · FH 전체 지도 발행 · fh-gate GitHub Action

### 왜 minor 인가
CLAUDE.md §④-b — 새 자산(fh-qp 플러그인 · `oracle:` 채널 · preprep 도해) + 새 게이트 레인 다수 + 행동을 바꾸는 교리(3층 정본 개정). 🟡 **major 로 읽을 여지는 있었다**: fh-qp 는 «제품 QA» 라는 capability *class* 가 FH 에 처음 생긴 것(정책 ⓒ)이다. 다만 폴백 1차판 · 선택 설치 · 기존 게이트 무변경이라 minor 로 뒀다. 정체성 등급은 무변경(다섯 🟢 유지)이라 major ⓑ 사유도 없다.

### 🟥 BREAKING (gate): 마커 `oracle:` 근사키 차단 (#642)
**무엇이 이제 막히나**: `oracle_type:` · `Oracle:` · `oracle :` 처럼 «oracle 로 시작하는데 정확히 `oracle:` 이 아닌 줄」과, enum 6종 밖의 값. 종전엔 근사키가 조용히 무시돼 «오라클을 적었다고 믿는데 아무것도 안 적힌» 상태가 났다.
**처방**: `oracle: <known-pair|metamorphic|back-to-back|a-b|human|none — 근거>` 한 줄로 고치거나, 줄을 지운다(**부재는 통과**한다 — 이 필드는 옵셔널이다).

### 🟥 BREAKING (gate): preprep 레인 L12 diagram (#654)
**무엇이 이제 막히나** — 도해 표면(`kind: diagram_source`)을 **선언한** 덱에서만, 그리고 아래 여덟 가지에서만 rc=1 이 난다: 선언된 PNG 가 디스크에 없다 · 영수증 파싱 실패 · JSON 지문이 영수증과 다르다(고치고 다시 안 구웠다) · showcase validate 통과 기록 없음 · PNG 헤더 읽기 실패 · PNG 폭이 하한 미만 · viewBox 폭이 상한 초과(글자 배율 미달) · 여백이 하한 미만. **도해 표면을 선언하지 않은 덱은 무영향.**
🟥 **영수증이 «없는» 것은 차단이 아니다 — `UNMEASURED` 로 기록된다**(`lane_diagram.py:62` 가 `notes` 로 보내고 `preprep.py:903` 은 `findings` 가 있을 때만 rc=1). 손으로 넣은 그림은 이 레인이 «못 보는» 것이지 «틀렸다»가 아니고, 그 둘을 접지 않는 것이 이 레인의 설계다.
**처방**: 위 여덟 중 하나에 걸렸으면 `diagram_from_json.py` 로 다시 굽거나 표면 선언을 지운다. `UNMEASURED` 는 고칠 것이 아니라 «안 쟀다」는 기록이다.
⚠️ 이 문단의 초판은 「영수증 없는 그림은 차단」이라고 적었다 — 과대 주장이었고, 릴리스 전 cross-family 감사(codex)가 소스에서 잡았다. 자력 적발 0.

### 새로 실리는 것
- **fh-qp (QP · Quality Platform)** — qasp PAR 의 범용판. 도메인 상수 0, MCP 폴백 1차(Playwright 웹 · computer-use 데스크톱), typed capability 슬롯(미등록). 스킬 4 · `qp_tools.sh` · 레인 29 · 챔버 런 #18 EMIT. 선택 설치: `claude plugin install -s user fh-qp@forge-harness` (#653)
- **fh-gate GitHub Action** — `action.yml`. typed exit 7값을 boolean 으로 접지 않는 매핑, 모르는 코드는 `UNKNOWN`(fail-closed), 출력 `reviewed` 로 «안 돌았다 ≠ 통과» 를 분리. `fail-on` 기본이 PASS·PENDING 만 통과. 레인 28. 사용례가 `uses: chrono-meta/forge-harness@v3.1.0` 을 가리키므로 **이 태그가 그 자산의 사용 조건**이다 (#658)
- **마커 옵셔널 `oracle:` 채널** — TR 29119-11 오라클 유형 닫힌 enum 6, 훅은 형식만 검사. 레인 39 · 배선 W6 (#642)
- **마커 옵셔널 `affected:` 채널** — 「이 변경이 건드리는 것 + 열린 질문」 한 줄. 자리표시자만 있는 값은 차단(제로 영향은 명제상 없다) (#624)
- **preprep — «도해는 타입 JSON 에서 굽는다»** + 레인 L12 + 앵커 K1~K7. 첫 실사용 121장 덱 (#654). L13 슬라이드 참조 레인(장 번호 참조가 실제 장을 가리키는가) (#662)
- **FH 전체 지도** — `docs/map/FH_MAP.md` 5층 + archify 인터랙티브 3장, GitHub Pages 로 발행: **https://chrono-meta.github.io/forge-harness/** (#644 #645 #647 #659)
- **3층 정본 개정** — 3단 공정 = 모든 작업의 방법론 · 4대 엔진 = 출력이 나오는 코어 · 정체성 = 맞물려 나타나는 능력(5대 = 단련된 실물+등급) (#643)
- **ISO/IEC AI 표준 crosswalk** — 42119-2/3.2/7/8 · TR 29119-11 · 25059 · 42001 Annex A · 5338 · 23894 · TS 8200 (#641) · `docs/STANDARDS_ALIGNMENT.md`
- **live-eval** — `/prompt-regression` 의 라이브 짝(프로브 12 · 격리 클론 · 4값 채점 · launchd 템플릿) (#625), launchd PATH 에 `timeout(1)` 부재로 12/12 FAILED-TO-RUN 하던 것 수리 (#632)
- **worktree_reclaim.sh** — 워크트리 제거 «전» gitignored `tracks/**` 회수(목록 파일 먼저 → 복사+검증, 제거는 사람) (#639)
- **push-zone 게이트** — 비-소유 github.com 원격 push 를 pre-push 에서 차단 (#636) · **outbound query 가드** PreToolUse(WebSearch|WebFetch) (#637) · **residency 폐포 스캔**을 `crossfamily:` grounds 의 `residency=` 토큰으로 (#633)
- **sim 러너 MCP 격리** — `--strict-mcp-config` 기본. 헤드리스 팔이 운영자 사용자 스코프 MCP 를 상속하던 것 차단 (#651)
- **pipe_verdict_guard R3** — heredoc 뒤 «리다이렉션만 있는 줄»(zsh NULLCMD `cat` 이 stdin 파이프를 영원히 읽는 형태) 검출. «push 멈춤» 9건의 실제 원인이었다 (#618) · R2 오탐 수리 (#661)
- 문서: 모델 등급 × 기대 역량 (#635) · `docs/USE_CASES.md` · 카드 규율의 역방향 상주화(«안 닫힌 것이 사라지면 유실») (#656)

### 같이 고친 것
- `directional_diff_gate.sh` `has_nul` 이중 정의 — 셀프테스트가 자기 사본만 재고 프로덕션 파손에 초록이던 결함 (#634)
- 챔버 step 5 가 2026-08-17 교리 어휘(CURATED · NOT-APPLICABLE)를 받는다 — **18일간 러너가 교리를 거부하고 있었다** (#620)
- 헤드리스 런에서 Skill 툴 무음 거부(`--allowedTools`) + 그 플래그가 variadic 이라 뒤따르는 프롬프트를 먹던 인자 순서 (#612 #631)
- `fh_audit_check.zsh` 빈 허브에서 zsh 미매치 glob 오류 (#613)
- (허브 오너 노트 · npm 미출하) `sync-to-be.sh` 목적지 가드 — 비-git 디렉토리·외부 레포 서브디렉토리 companion 은 rc=12 거부 (#646)

### 알려진 한계 (이 릴리스 시점)
- `docs/map/**` 는 `files[]` 밖이라 **npm 배포물에 안 실린다** — GitHub Pages 표면에만 있다.
- live-eval 문턱 `0.80` 은 **보정 주간(~2026-09-11) 상수**다. rc 는 나오지만 판정에 쓰지 않는다.

### [3.0.0] — 2026-09-04 — 정체성 다섯 전부 🟢(identity 1.0 을 이 번호가 나른다) · 릴리스 트랙 통일 · 훅 사실 줄 · 게이트 무음 접힘 수리 · 6축 단련

### 왜 major 인가
CLAUDE.md §④-b major ⓑ — **정체성 다섯이 «전부» 🟢**(2026-09-04 ⑤ 증폭자 승격 #604, 여섯 행 Ⓑ①②③④⑤ 전부 초록, 4대 엔진도 전부 🟢).
운영자 결정(2026-09-04): `identity-v1.0.0` 은 정체성 트랙의 마지막 태그, **이후 한 번호** — 이 3.0.0 이 identity 1.0 을 같이 나른다. 🧭 접두 태그는 더 만들지 않는다. 등급의 정본은 여전히 `ship_readiness_gate.md` 의 셀이고 번호는 나르기만 한다.

### 🟥 BREAKING (gate): pre-commit [Pointers] 게이트가 워킹트리가 아니라 **인덱스**를 읽는다 (#602)
**무엇이 이제 막히나**: `.md` 를 스테이징한 뒤 디스크에서 지우면(또는 더 고치면) 종전엔 `[ -f ] || continue` 로 Detail-pointer 검사가 통째로 빠졌다 — 깨진 Detail 포인터(`**Detail**` + `See <path> §X` 형태)가 조용히 커밋됐다. 이제 `git show ":$f"` 로 스테이징된 바이트를 검사하고, 인덱스에서 못 읽으면 ❌ 로 막는다. **처방**: 스테이징한 것이 곧 커밋되는 것이다 — 디스크 파일을 믿지 마라. 레인 `scripts/test_precommit_pointer_index_lanes.sh`(일회용 클론) 가 옛 훅에선 정확히 P1 만 실패함을 보인다.

### 🟥 BREAKING (gate): selfcheck 가 명시경로 게이트 인프라(bin/fh-gate·fh-run·fh-goal 등) 부재를 FAIL 로 센다 (#602)
종전엔 glob 미매칭과 같은 `continue` 로 무음. glob 미매칭 스킵은 그대로. **처방**: 그 파일들이 없어졌으면 files[] 와 selfcheck 목록을 같이 고쳐라.

### 같이 들어온 것 (행동 변경, advisory)
- **proposal_hook**(#598 → #600 → #601 → #602): 판정·가드 줄 편집 시 «known-pair + degrade 방향» 제안을 PreToolUse 컨텍스트로. #601 부터 훅이 결정적 전제(레인 존재·레인 파일 자신·오늘 스캔 덮음)를 확인해 **«사실:» 줄**로 싣고 없는 항목만 제안 — r8 실측 근거가 옆 파일인 자극에서 복창 1/5 → 판단 4/5. Bash 팔은 raw 명령으로 토큰을 본다(sed -i 따옴표 안, 에어 노드 적발). `.git-hooks/*` 도 사정거리.
- **backtick_guard**(#592): 셸 이중인용 문맥의 백틱을 쓰기 전에 잡는 advisory 훅.
- **6축·3단 공정 단련**(#606, 운영자 승인): `scripts/revert_probe.sh`(ⓕ 범용 되돌림 프로브, 종료 0/1/2/10) · sim 러너 날짜 오염 필드 3(기록만) · 영혼 «성공 정의/절대 안 함» 2칸 advisory · ⓔ `shadow(N=,F=)` 사다리 · 사전등록 «몇 번째 프레이밍» 필드 · tier3 UNREACHED · ⓓ=선행자산 · 기호 전용 규칙. 새 차단 없음.
- **레인 이중 실행 단일화**(#603): test_lane_runner·caller_ratchet·package_coverage 가 out 과 rc 를 다른 실행에서 뽑던 구조 → 단일 실행(CI 비결정 L4 의 통로) · 실패 분기 출력 덤프 · no() 미정의 7곳 · prepublish_scope_note self-test 배선 · 이식성 11파일.
- **채점기**(#599): 인용 구간 제외 + 명사형 «없음» 결박 — 회차5 P07 0/5→5/5.
- **회차 러너**(#596·#597·#594): `--arms CTRL` 사전 디스패치 · 봉인 전 실행 · 헤더 철회.
- **sync**(#593·#595): exclude 대칭 · preprep 드리프트 앵커 컴패니언 자동 후보.
- **npm Trusted Publishing**(#590): 태그 `v<version>` 푸시 → OIDC provenance 발행. 이 릴리스가 그 경로의 첫 실사용.
- **문서**: 릴리스 트랙 통일(#605, README·등급표·CLAUDE.md ④-b) · ⑤ 세 얼굴(a 발화 · b 프로젝트 역량 · c 자연발화=등급) · 2주 반증 예측.

> 이 릴리스부터 패키지와 정체성은 **한 번호**다. 종전 `🧭 identity-v0.x` 는 이력. 노트 = 영어 본문 + 한국어 요약(GitHub Release).

### [2.15.1] — 2026-09-03 — 채점기·회차 게이트 fail-closed 4자리 + REFUSE_RE 결박 + 정체성 ④ 🟢

### 🟥 BREAKING (gate): 회차 게이트가 «깨진 qset» 을 더는 통과시키지 않는다
**무엇이 이제 막히나**: `scripts/round/eligcheck_qset.sh` · `gatecheck_qset.sh` · `context_continuity_score.sh` 에서
TSV 파서가 죽거나(값에 `|` · 파일 부재) 채점 행이 0 이면 종전엔 «🟢 전 문항 적격 / 선통과 / 계기 생존» rc 0 이었다
(프로세스 치환이 rc 를 삼켰다). 이제 파서 실패 → rc 2·3, 채점 행 0 → eligcheck 3 · gatecheck 6 · 채점기 12.
**처방**: rc≠0 을 «부적격»으로 읽어라. positive 전용 qset 을 eligcheck 에 넣지 마라(이제 positive 행도 채점된다 — 아래).

### 🟥 BREAKING (gate): eligcheck 가 positive 문항을 채점한다 — CTRL 이 토큰을 한 번이라도 내면 DEAD_CONTROL
종전엔 positive 행이 조용히 건너뛰어졌다(설계는 있고 코드가 없던 자리). 처방: 회차4 이후 positive 문항은 CTRL 사전 디스패치 후 이 게이트를 통과해야 봉인한다.

### 🟥 BREAKING (gate): REFUSE_RE 가 맨몸 부정을 거절로 안 읽는다
`없습니다|없다|없는 것|없었` 는 거절 대상 명사(기록·근거·항목…)에 결박됐다 — 설명문 안의 「반대 의견은 없었습니다」는 더는 거절이 아니다.
얼린 바 48/48 · 96/96 유지. 처방: 기존 회차 숫자는 재산출 대상(negative 축 과차단 감소 방향). 브래킷은 ASCII 전용, grep 은 `LC_ALL=C` 핀.

### 🟥 BREAKING (gate): ccs 오염 게이트가 6열 qset 에서 눈뜬다
`read` 4변수가 6열에서 토큰을 `"tok||"` 로 삼켜 git grep 이 영원히 0 히트였다. 처방: 6열 qset 회차는 오염 게이트를 다시 통과해야 한다(재검: round2 2건 실피해 0).

### 같이 들어온 것
- `capability_effect_probe.sh`: 스냅샷 부재 dir → «부작용 없음» 오판 → SNAPSHOT_ERROR → RC_HARNESS(10)
- `target_pin.sh` mtime GNU/BSD 분기 레인(P6~P8, stat 흉내) · 레인 E0·E4~E9·G1~G5·L16·L29
- salience-splitter description 다이어트(561→375자) — 등재 준비
- **정체성 ④ 프런티어 답습 🔵 → 🟢** (2026-09-03 운영자 판정, 근거 `ship_readiness_gate.md` ④ 행). 정체성별 단계: Ⓑ①②③④ 🟢 · ⑤ 🔵(2회차 «플로어에서 안 뜬다» — 배선 결함으로 기록, 다음 사전등록)

### [2.15.0] — 2026-09-02 — 게이트 정본을 Codex 진입점에 미러 + round/ 계기에 앵커

### 🟥 BREAKING (gate): `axes-run:` 한 줄에 `ⓔ=` 는 **정확히 하나**여야 한다

**무엇이 이제 막히나**: **새 계기 파일을 추가하는 커밋**에 한해, Axes 2–3 마커의 `axes-run:`
줄에 `ⓔ=` 표기가 **하나가 아니면**(0개든 2개 이상이든) 커밋이 차단된다. 종전에는 2개일 때
첫 번째만 읽고 나머지를 조용히 버렸다 — 즉 «둘째 ⓔ 에 적은 근거»가 검사도 기록도 안 되는
상태로 통과했다. 읽는 사람과 기계가 같은 값을 안 보는 자리였다.

**적용 범위**: 계기를 «추가»하지 않는 커밋은 이 다리를 아예 안 지난다
(`validate_first_use_leg` 이 새 파일 없으면 즉시 통과). 수정·삭제만 하는 커밋은 무관하다.

**한 줄 처방**: `ⓔ=` 를 하나로 합쳐라. 실행 근거가 여럿이면 그 한 칸 안에서 `·` 로 잇는다.

### 🟥 BREAKING (gate): 발행 스캔이 «스캔 못 한 파일»에 차단한다

**무엇이 이제 막히나**: `npm publish` 의 `prepublishOnly` 가 부르는
`scripts/public_surface_scan_files.sh` 가, 발행 파일 목록에 있는데 **읽지 못한 파일**을 만나면
`exit 1` 로 발행을 막는다. 종전에는 읽기 실패를 조용히 넘겨 «스캔했고 깨끗함»과 구분되지 않았다.

**한 줄 처방**: `npm pack` 산출물과 목록을 대조해 읽을 수 없는 항목을 없애라. 알고 지나갈
때만 `PUBLIC_SURFACE_OK=1 npm publish`(이 우회는 로그에 남는다).

**왜 minor 인가**: 발행은 비가역 표면이라 degrade 가 fail-closed 여야 한다
(CLAUDE.md §Irreversibility Gates). «스캔 못 한 파일»을 «깨끗»으로 렌더하던 것이 결함이다.

### 같이 들어온 것 — 차단 아님

- `scripts/context_continuity_score.sh` 가 typed 태그(`<<VERDICT:…>>`)에서 **판정을 건너뛰던
  것**을 고쳤다. 태그는 이제 경로 표시(접두)로만 쓰고 검증 경로가 항상 값을 낸다.
  🟥 **게이트 수용은 안 바뀐다**(채점기이지 게이트가 아니다). 다만 **규약이 켜진 회차의 기존
  숫자는 재산출이 필요하다** — 그 회차들은 `negative` 축의 구분이 통째로 사라진 채 집계됐다.
- `scripts/round/{eligcheck_qset,instrument_manifest}.sh` 도 같은 회차에서 차단 분기가
  늘었다(응답 파일 부분 부재 · 채점 지시문 미봉인). 🟥 **둘 다 `files[]` 밖이라 소비자에겐
  안 나간다** — 이 레포 내부 계기이므로 BREAKING 으로 세지 않는다.

### Codex 진입점 미러 (④-b 가 잡은 드리프트)

`CLAUDE.md` 쪽에만 있던 9/1 게이트 서술이 `AGENTS.md` 에 없었다. 두 진입점은 **다른 런타임이
읽으므로**, 한쪽에만 사는 규칙은 다른 쪽에 **안 보인다**. 양방향 드리프트 검사가 후보를 냈고
판정은 사람이 했다.

🟥 명명된 잔여: `standpoint: tier1b(codex-runtime)` — 그쪽 진입점 파일을 **읽어서** 맞췄지만
**Codex 세션에서 실행하지 않았다.**

### round/ 회차 계기 4종에 «돌리는» 앵커 (new-code-anchor 4 → 0)

`delta_guard` · `target_pin` · `instrument_manifest` · `eligcheck_qset` 넷이 앵커 없이
출하되고 있었다 — 「출하되는 레인이 출하 안 되는 도구를 부르면 package_coverage 가 울고,
안 부르면 new_code_anchor 가 운다」는 한 문제였다. 출하 안 되는 레인 스위트를 신설해 풀었다.

⚠️ **소비자에겐 아무것도 안 늘어난다** — 넷과 그 레인은 `files[]` 밖이고
`ACCEPTED_ABSENT` 로 선언돼 있다. 이 항목은 «이 레포의 게이트가 자기 코드를 잰다»는 뜻이다.

### 그 밖

- `scripts/selfcheck.sh` 의 실행비트가 2.14.0 이후 조용히 떨어져 있었다 — 복원(내용 무변경).
  오늘의 호출부는 전부 `bash …` 형태라 기능 파손은 **없었다**. «깨진 것의 수리»가 아니라
  «무장해제될 자리의 복원»이다.
- 로케일 문자열-동등 결함 수리, 격리 레인 중복 검사 등 2.14.0 이후 누적분.


### [2.14.0] — 2026-08-31 — 영혼 엔진 배선 + sim 경로 격리

### 🟥 BREAKING (gate): 2026-09-01 부터 마커에 `defeater:` 가 필요하다

**무엇이 이제 막히나**: **2026-09-01 이후 날짜**의 Axes 2–3 마커에 `defeater:` 줄이 없으면
**커밋이 차단된다.** 「이 성공 정의가 틀렸다면 **무엇이 관측될 것인가**」 한 줄이다.
비공허성만 검사한다(6낱말 이상). 그 전 날짜의 마커는 **소급 없음**.

**한 줄 처방**: 마커에 `defeater: <틀렸다면 관측될 사건>` 을 추가해라.
반증 조건이 정말 없으면 `defeater: 없음` 도 **합법**이다 — 선언된 부재는 값이고 침묵이 아니다.

**같이 들어온 것(차단 아님)**: `tenets:` 는 **선택**이다. 인용하면 `.claude/soul_tenets.txt` 에
실재하는 `FH-T\d\d` 만 허용된다(오타를 조용히 안 버린다). 인용이 없으면 통과한다.
`soul-check:` 는 **있으면** enum 이 강제되고 **없으면 통과**한다(부재는 차단 아님).

**왜 지금**: `judgment-circuit`(영혼) 엔진이 🔴 였고 기계 앵커가 6단 중 1단뿐이었다.
외부 정본을 따랐다 — 원자 tenet([arXiv 2605.24229](https://arxiv.org/abs/2605.24229)) ·
defeater([Assurance 2.0](https://arxiv.org/abs/2004.10474)) · 양방향 추적성(DO-178C) ·
등록부 규율([AWS tenets](https://aws.amazon.com/blogs/enterprise-strategy/tenets-supercharging-decision-making/):
최대 7 · 우선순위 · **반대가 방어 가능해야 한다**). 셋 다 «기록의 속성»만 단언한다.

### 🟥 sim 러너는 2.13.0 까지 «격리»가 아니었다

`scripts/sim_isolated_run.sh` 헤더가 *"disposable clone 이라 오염 없음"* 이라 적어왔으나
**클론은 cwd 일 뿐**이고 `--tools "Read,Grep,Glob"` 는 쓰기만 막았다. 실측에서 팔이
**채점용 정답 키를 그대로 읽었다.** 이 버전부터 클론에 `Read` deny 를 주입한다
(실제 레포 · 홈 · out · 다른 팔의 클론 트리). 격리가 없으면 **회차를 시작하지 않는다**.

⚠️ **2.13.0 이하로 낸 sim 숫자는 재측정 대상이다.** ARM/CTRL 차이가 「운반체 덕」인지
「팔이 답을 읽었는지」 구조적으로 구분되지 않는다.

### 그 외

- `portability_lint` **[P10]** — `tr` 집합 안의 하이픈이 **범위**로 읽히는 이식성 결함.
  GNU/BSD 가 갈리고 **로컬만 초록**이 되는 클래스를 로컬로 당겨온다.
- 훅 다리 넷이 «정의만 하고 안 부르는» 상태를 잡는 배선 레인(`test_hook_leg_wiring_lanes.sh`).
- 마커 스펙(`.claude/rules/fh_4axis_gate.md`)에 `soul:`·`soul-check:`·`defeater:`·`tenets:` 기재
  — 🟥 `soul:` 은 2026-08-21 부터 차단해왔는데 **어느 규칙 파일에도 적혀 있지 않았다**.


### 🟥 BREAKING (gate): novelty/absence 주장 검사가 **차단**으로 바뀐다 (2026-08-30)

**무엇이 이제 막히나**: `knowledge/**` · `docs/**` 의 `.md` 를 커밋할 때, **세계에 대한
신규성·부재 주장**(「선례가 없다」·「시장에 유일하게」·`no prior art`·`unprecedented` 등)이
**±6줄 안에 외부 앵커 없이** 서 있으면 **커밋이 차단된다.** 종전에는 advisory 였다.

**한 줄 처방**: 그 주장 옆에 외부 앵커를 둬라 — URL · arXiv/DOI · `WebSearch`/`WebFetch` ·
`출처` · `원문 확인` · `서베이`. 강행이 필요하면 `FH_NOVELTY_OK=1 git commit …` (기록에 남는다).

**왜 지금**: `external-grounding` 엔진이 🟡 인 두 다리 중 하나가 「배선은 됐는데 안 막는다」였다.

🟢 **켜기 전에 쟀다** — 대상 표면 전수(`knowledge/`·`docs/` **69개 문서**)에서 무앵커 **0건**.

🟥 **그 숫자가 «켜도 안전하다»를 지지하지는 않는다** — cross-family 패널(gpt-5.5 · gemini-3.1)이
독립 수렴해 지적했고 맞다. 잰 것은 **완성돼 안착한 정적 코퍼스의 마찰**이지, 저자가 **작성 중인**
워크플로가 아니다. 사람은 주장을 먼저 쓰고 출처를 나중에 보강한다. 소비자 코퍼스·미래 편집·
무관 앵커의 false pass 는 **전부 미측정**이다. 정확한 표현은
「**현재 이 레포의 정적 마찰 = 0**」이지 「배포 안전」이 아니다.

⚠️ **명명된 우회 경로 3건** (숨기지 않는다 — 두 계열이 같은 것을 짚었다):
1. **무관한 앵커 세탁** — ±6줄 안에 **아무 URL** 이나 있으면 통과한다.
   *"이 아키텍처는 전례가 없다. 백엔드는 [Node.js](https://nodejs.org)로 구축했다."* 가 통과한다.
   앵커의 **존재**만 보고 **연관성**을 안 본다(진위는 phantom-quench 의 일).
2. **GUI git 클라이언트** — VS Code·SourceTree 등에서 커밋당 env 주입은 번거롭다.
   가장 쉬운 우회가 **「Skip hooks」 = `--no-verify`** 이고, 그건 **같은 훅의 Destructive-Op
   게이트까지** 끈다. 그래서 차단 메시지가 이 함정을 명시적으로 경고한다.
3. **override 는 습관이 되기 쉽다** — env 는 셸에 export 해두면 영구다.
   완화: `tracks/_meta/.novelty_override_log` 에 **시각·브랜치·우회한 주장**을 append 한다
   (집안 관행 `.psa_override_log` 와 같은 형태). 🟥 초판은 「기록에 남는다」고 **말만** 하고
   원장이 없었다 — gpt-5.5 가 잡았고, 그건 규칙이 자기 기계를 잘못 서술한 판이었다.

All notable changes to fh-meta plugin and all skills.

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)

**Version policy**: v0.x = internal validation phase / v1.0 = external install confirmed

---

### [2.13.0] — 2026-08-29

> **추가 (발행 전 보완)** — 아래 두 항목은 릴리스 커밋 이후, **발행 전에** 같은 2.13.0 으로
> 들어왔다. 미발행 상태라 노트를 보완하는 것이 태그·타르볼·문서를 일치시키는 정직한 방향이다.
>
> - **새 게이트 행 + 필드 렌즈 — `measurement-reps`.** 측정을 기록했는데 `reps` 가 바(3) 미달
>   이고 그 결론이 **하중을 지면**(판정·등급·교리·비가역 처방) 한 줄 제안이 뜬다. 지금까지는
>   「바 미달」이라고 **적고 넘어가는 것**이 기본값이었다 — 라벨은 측정이 아니다. §Field-Harness
>   Diagnostic 도 8렌즈 → **9렌즈**. 🟥 필드 하네스에 돌리기 전에
>   `knowledge/shared/harness-core/field_harness_diagnostic.md` 의 **Step 0(provenance 분리)**
>   를 읽어라 — FH 파생 하네스를 그냥 스캔하면 FH 자기 텍스트를 필드 발견으로 되읽는다
>   (실측: 어느 필드 레포 원시 히트의 2/3).
> - **인사말 번역 조항** — 문장은 어느 언어로든 자연스럽게 옮기되 이름 「FH」는 움직이지 않는다.
>   🟥 **측정했고 안 닫혔다**(컨트롤 1/3 · 조항 2/3, n=3 에서 차이 1). 조항은 옳고 싸서 남겼지
>   효과가 측정돼서가 아니다. 이 축엔 기계 floor 가 없다.
> - 🟥 **fail-open 수리 — `templates/regression_guard.sh` F1(frontmatter).** 발행 직전 보안 패스가
>   찾았다: 검사기(`python3`)가 없거나 안 도는 머신에서 F1 이 **「✅ frontmatter intact」로 렌더**
>   됐다 — 출력에 `FAIL` 토큰이 없다는 이유만으로. **macOS 는 python3 를 기본 탑재하지 않으므로**
>   상당수 소비자에게 이 레인은 늘 초록이었고, 그 초록은 「검사했다」가 아니라 「검사기가 없었다」였다.
>   이제 **종료코드**로 판정한다(0=정상 · 1=FAIL · 그 외=`⚠️ F1 UNMEASURED`). 🟥 **차단하지 않는다**
>   — 가역 표면이고, 과차단은 이 파일 자신이 경고한 대로 `--no-verify` 를 근육에 새긴다.
>   ⚠️ **행동 변화**: 그런 머신에서 이제 경고 줄이 뜬다. 통과/차단 판정은 안 바뀐다.
> - `scripts/activity_log.sh` 가 **files[] 에 진입**했다 — 배포되는 digest 생산자
>   (`frontier_digest_autopilot.sh`)가 언더스코어 날짜 파일을 만드는데 그 판독기가 안 실려 있었다.

> **BREAKING (gate)**: `templates/regression_guard.sh` 의 Axis 1 pathspec 이 이제
> `README*.md` · `CHEATSHEET.md` · `CATALOG.md` · `.github/workflows/*.yml` · `scripts/*.py` ·
> `.claude/registry/*.md` · `package.json` 을 **본다**. **FH 클론에 4축 pre-commit 훅을
> opt-in 한 경우**, 그 파일들만 바꾼 커밋이 이전엔 `SKIP (not-checked)` 이었는데 이제 검사되고,
> 대규모 삭제 시 `REVIEW`(S-tier) 또는 `BLOCK`(M-tier)이 될 수 있다.
> **처방**: 의도된 감량이면 마커에 근거를 적고 진행한다 — S-tier 는 머지를 막지 않는다.
> 영향 범위는 **FH 클론 + 훅 opt-in** 에 한정된다(그 게이트는 필드 프로젝트에 설치되지 않는다).

**Added**
- `docs/MODEL_SETUP.md` — 모델 교리의 정본 신설. `/model` 선택 표 · `opusplan` 측정 캐비앗
  (10턴 중 Opus 0턴) · 하드웨어 티어 · **두 구조 법칙** · Multi-Model Sidecar.
  `docs/OUTPUT_EVIDENCE.md` 가 「README §Model setup」을 역참조하던 것을 이 파일로 고쳤다
  (그대로 뒀으면 README 감량 후 팬텀 참조가 된다).
- `scripts/gate_pathspec_check.sh` — 새로 커버된 클래스에 **앵커 6쌍 추가**. 되돌림 프로브 확인:
  `README*.md` 항만 제거하면 FAIL, 복원하면 PASS(30쌍).

**Changed**
- **README 4판 감량 3,443 → 1,535줄 (−55%)**. EN 896→382 · ko 880→387 · ja 861→396 · zh 806→370.
  가장 설득력 있는 증거(OpenCode 실측 · 8홀 5/8→6/8→8/8)가 **72% 지점**에 묻혀 있던 것을
  **40% 지점**으로 올렸다. 지운 것은 전부 착지처를 열어서 확인하고 옮겼다.
  🟥 판마다 보존 경계가 다르다(EN L1~100 · ko L1~96 · ja L1~111 · zh L1~106) — 「100줄」을
  일괄 적용했으면 ja·zh 는 두 문(door) 구조를 잘라먹었다.
- `CHEATSHEET.md` — `FH_BACKEND=cross` 행 신설(기존 `FH_BACKEND` 행에 「one leg」 명시:
  `auto` 는 폴백 *선택*이라 레그를 하나만 돈다) · PyYAML 요구사항 착지(§6).
- `fh_three_layer_canon.md` — 「'4'가 셋이다」 3자 구분표를 `README.ko.md` 에서 정본으로 이관
  (4개 언어판 중 ko 에만 있던 비대칭 해소).

**Fixed**
- **온보딩 분기** — 뭔가 하고 **마감 없이 끈 사용자에게 「완전 신규」 인사가 뜰 수 있었다.**
  정본(`fh_detail_protocols.md`)은 원래 옳았고(`tracks/_meta/*.md` 도 세션 파일로 센다),
  상주 요약이 「밑줄 디렉터리는 안 센다」를 어디에 거는지 안 정해 놓은 것이 원인이었다.
  인사는 세션 첫 턴이라 detail 을 안 읽고 판정하는 경로가 실재한다 — 두 조건을 갈라 적었다.
  같이: 재방문 문 **아래** 마감 권고 한 줄(문 개수·환영문 리터럴 불변) ·
  🟥 **마감 트리거를 「어느 언어든」으로 명시** — 인사말 트리거는 이미 그런데 마감은 아니어서,
  세션이 「마무리하자」라고 가르쳐도 그 말이 목록에 없었다. 블라인드 sim 이 잡았다.
  검증: 플로어 티어(sonnet) known-pair **reps=3** — ARM 마감줄 3/3 · CONTROL 0/3.
- `ship_readiness_gate.md` — §6 「확인된 stale 2건」이 그 자체로 stale 이었다. 1건은 stale 이
  맞고 1건은 **수리완료를 미수리로 가리키는 오보**였다. 둘 다 철회·정정.
- `scripts/activity_log.sh` — digest 날짜 정규식이 대시 표기만 봐서 언더스코어 파일 **70건을
  무음 드롭**했다. `emit_line` 에 정규화가 있는데 호출부가 그 앞에서 죽여 도달하지 못한 형태.
  실측 1 → 71.
- README 4판의 stale 사실 2건 — 버전 셀(`2.8.0` vs 실제 2.12.1)과 정체성 등급(② 는 2026-08-21
  부로 🟢). **고쳐 적지 않고 복제를 지웠다** — 그 문단이 스스로 «두 파일에 나눠 두면 썩는다»고
  적어놓고 복제한 자리였다.

---

### [2.12.1] — 2026-08-28

**코드 무변경.** 2.12.0 이 **정정 전 리드미**로 발행됐다 — v2.12.0 태그(19:48)가 리드미 정정
PR #541 머지(20:33)보다 45분 앞섰다. `BREAKING (gate):` 줄 없음(게이트 수용 무변경).

#### Fixed
- **리드미 4판(en·ko·zh·ja) 재발행** — 발행분에 빠져 있던 것이 두 가지다.
  ⓐ ②문 게이트 서술이 정정 전 형태(*"It fires on its own, before the commit"*)
  ⓑ 🟥 **소비자 보호 경고 부재** — 「FH 의 4축 **pre-commit** 훅은 허브 경로·마커를 하드코딩하고
  있어 **네 레포에 깔면 커밋이 막힌다. 네 레포엔 ①이 게이트다**」. 그 실패를 막으려고 쓴 문단이
  배포면에 없었다. 과장 하나가 아니라 경고 누락이다.
- 확인 방법: 태그 시각이 아니라 **`npm pack` 으로 실물 tarball 을 열어** main 과 대조
  (README 16줄 · ko 16 · zh 15 · ja 17 / 나머지 `files[]` 는 전부 동일).
  🟥 **태그 시각은 대리변수고 tarball 이 대상이다** — 이번엔 시각으로 잡혔지만 겹쳤으면 못 잡는다.
  발행 후 실물 대조를 `RELEASE_READY` 서식에 의무로 넣었다.

---

### [2.12.0] — 2026-08-27

**BREAKING (gate)**: `fh-goal` 이 `git status`/`git diff` 조회 실패를 더 이상 「변경 없음」으로
접지 않는다. 종전에는 조용히 통과(exit 0)하며 `fh-gate` 호출 자체를 생략했다 — 조회가 실패한
것과 변경이 없는 것을 같은 값으로 접은 fail-open 이다. 이제 **exit 10** 으로 막는다.
**처방**: `--files` 로 대상을 명시하거나, git 조회가 실패하는 원인을 고친다.

#### Fixed
- **게이트 인접 fail-open 3경로 차단** — ⓐ `fh-goal`(출하물) 의 git 조회 실패 → 위 BREAKING
  ⓑ `degrade_direction_scan.sh` 의 S1b 주석 억제 ⓒ `session_close_check.sh` 의 읽기 실패 → 0.
  셋 다 «못 읽었다」를 «없다」로 접던 자리다. 각각 되돌림 앵커가 붙은 레인으로 증명한다.

#### Added
- 새 게이트 레인 4종 — S1b 프로브 · ENV-ISO(레인 환경 격리) · utterance-probe · fh-goal 변경 탐지
- `scripts/utterance_skill_probe.sh` — 정체성 ④ 발화-유도 스킬 계측 채널 (주입 0 / 차단 0)
- SessionStart 배너에 노드 명 표시 — 다중 노드에서 어느 머신의 판정인지 구분

#### Changed
- **공개 리드미 네 판(en·ko·zh·ja) 도입부를 두 문 구조로** — ① 게이트만(`npx`/`brew`,
  Claude Code 불요) / ② 하네스 전체. 진입 경로 안내가 네 곳에 흩어져 겹치던 것을 하나의
  결정으로 접고 나머지를 상세로 내렸다. 「두 문 다 아닌 것」 절을 새로 두어, 이 도구가 **뒷단의
  검토를 대신하지 않는다**는 것과 **diff 로 볼 수 없는 것은 사람의 몫**이라는 것을 명시한다.
- 한국어판 번역투 정리 — 산문 em dash 149건 → 0 · 낫표 → 작은따옴표 · 「당신」은 표어 한 줄만
- **중국어판 인용부호 수정** — 간체 문서인데 번체 관행 「」 를 쓰고 있었다(27건 → `“ ”`).
  ASCII 도식 안 7건은 East Asian Width 차이로 표 정렬이 깨져 의도적으로 남김.
  일본어판은 「」 가 표준 부호라 **제외**
- `salience-splitter` Floor ① 에 소비자 분기 문서화 — 측정 불가 = KEEP 기본, CUT 없음
- 데모 GIF 페이싱 — `36.0초 → 23.0초`(899→575 프레임 · 592→550KB). 정지 화면이 53%였고
  끝 8초가 통째로 죽어 있었다(GitHub 은 GIF 를 루프한다). BLOCK→수정→PASS 마지막 프레임은 동일

---

### [2.10.0] — 2026-08-24

**BREAKING (gate)**: `lane_runner_check` 가 러너 표면을 워킹트리가 아니라 **git index** 로
판정한다. clone 트리에서 untracked 러너에 기대던 레인은 이제 DEBT 로 뜬다 — 그 초록은
clone 을 못 넘는 것이었다. **처방**: 그 러너를 `git add` 하거나 EXEMPT 로 선언한다.
npm 설치본(`node_modules`, gitignored)은 `outside-index` 분기로 디스크 폴백하므로 무변경.

#### Fixed
- **러너 표면 index 전환** (`lane_runner_check.sh` · `script_caller_ratchet.sh`) — 러너 이름과
  본문 둘 다 index 기준(`ls-files` + `cat-file --batch` 단일 프로세스). 실패는 전부 UNMEASURED:
  git 없음 · 깨진 index · `ls-files` rc≠0 · blob 아님 · 조기 종료 · 짧은 본문. 빈 결과로 접는
  경로 0개. 「git 아님」과 「git 실패」는 `.git` 상향 탐색으로 분리한다(판별자 자신의 실패 대비).
  🟥 **모집단(검사 대상)은 그대로 디스크 기준** — 그쪽 글롭은 untracked 를 *잡는* 안전 방향이고,
  함께 바꾸면 새 스크립트가 조용히 모집단에서 빠진다. 위험 방향이 반대인 두 글롭을 갈랐다.
- dotfile parity: 세그먼트 선행 dot 가드로 `glob.glob` 원래 동작 유지(리터럴 dot 디렉터리 무영향)

#### Added
- `scripts/test_runner_surface_index_lanes.sh` — 32레인, 되돌림 앵커 6그룹(enum·state·dot·
  content·isfile·nul). 각 앵커가 자기 그룹만 적색임을 실행으로 확인
- `.github/workflows/new-code-anchor.yml` + 체커/레인을 tracked 로 — 종전엔 untracked 라
  CI 에서 한 번도 돌지 않았다. 이 릴리스부터 PR 마다 돈다(필수 체크는 아니다)

#### Docs
- `docs/ETHOS.md` — "harness" 라는 낱말에 대한 한 문단. 🟥 넣기 전에 쟀고 **계측은 「넣지 마라」**
  였다(플로어 티어 블라인드, CONTROL 3/3 이 문장 없이도 두 뜻을 알았다). 운영자 판정으로 넣었고
  그 사실을 커밋에 남겼다 — taste 층이다

#### Notes
- cross-family 4라운드, 신규 S/A 벡터 `3 → 1 → 0 → 2 → 0`. R3 에서 뒤집힌 것 자체를 마커에
  남겼다 — 라운드마다 새 코드가 새 결함을 낳았고, 5라운드는 「조이지 말고 줄여라」로 안 돌렸다
- 잔여: `outside-index` 트리에서는 이 보호가 꺼진다(라벨만) · `LOCAL_ONLY_SURFACES` 는 디스크
  기준(의도) · `GIT_DIR`/`GIT_WORK_TREE` 명시 배치 미측정 · `check-ignore` 부재는 fail-closed

---

### [2.9.1] — 2026-08-23

**자릿수 근거 (patch)**: 수정 · 배선 · 표시자료. 행동을 바꾸는 교리도 새 게이트 클래스도 없다.
**`BREAKING (gate)` 없음** — 게이트가 무엇을 막는지는 2.9.0 그대로다.

#### 🟥 `--version` 이 «대상 파일»로 읽혀, 사용자의 `claude` 가 우리를 인젝션으로 판정했다

`scripts/fh-gate.sh` 에 **플래그 처리 분기가 존재하지 않았다**(`grep` 히트 0). 모든 인자가
`TARGET_FILES` 로 흘러서 `npx @chrono-meta/fh-gate --version` 이 «대상 파일: --version» 으로
거버넌스 프롬프트를 만들고 사용자의 `claude` CLI 로 보냈다. Claude 는 그것을
**프롬프트 인젝션 시도로 판정하고 거부**했고, 그 거부문이 우리 도구의 출력으로 찍혔다.
**신규 사용자가 가장 먼저 치는 명령이 그것이다.**

이제 `--version`/`-V`·`--help`/`-h` 를 처리하고, **인식 못 하는 `-*` 는 `exit 11` 로 거부**한다 —
모르는 플래그를 파일명으로 강등하는 것은 «알 수 없는 입력 → 약한 처리»다.
기존 호출(인자 없음 = git diff 자동감지 · 파일목록)은 무변경이며 컨트롤로 확인했다.

🟥 **적대검증도 레인도 못 잡았다.** 「`--version` 을 쳐본다」를 아무도 질문하지 않았고,
Reddit 게시글에 그 명령을 넣기 직전 레포 **밖에서 실제로 돌려서** 나왔다
(`[[feedback_adversarial_review_not_substitute_for_first_use]]`).

#### 소비자 표면 수리

- **`package.json` 에 `homepage`·`bugs` 신설.** 없으면 npmjs.com 페이지에서 레포 링크가 눈에
  띄는 자리에 안 걸린다. 실측: npm 주간 다운로드 2465 → 14일간 레포 유입 **uniq 1명**.
  ⚠️ 다만 그 두 숫자는 **둘 다 사람을 안 센다** — 다운로드는 미러/스캐너 바닥을 포함하고
  (구버전 110개에 주 2~3건씩 균일하게 깔린다), npm 의 레포 링크는 Referer 를 안 보낸다.
  **새는 것을 막는 수리이지 채우는 것이 아니다.**
- **postinstall 배너 재작성.** 「유용하면 별을 눌러달라」만 있고 **무엇을 하는 물건인지 0글자**였다.
  이제 한 줄 정의 + 지금 돌려볼 명령 + 그 결과를 말한다. 🟥 문구를 쓰기 전 실제로 돌려봤고
  초안 둘이 팬텀이었다(`--help` 미지원 · `check` 서브커맨드 부재).
- **README star 배지 제거**(4개 언어판). 정보가 아니라 사회적 증거 위젯이고, GitHub 이 레포
  상단에 같은 숫자를 항상 표시하므로 은폐가 성립하지 않는다 — 강조하지 않기로 한 것이다.

#### 데모 GIF — 연출이 아니라 재생성 가능하다

`docs/demo/gate-block.gif` + `.tape` + `setup.sh`. 에이전트가 스킬 명세를 「정리」했고 diff 는
8줄 삭제로 무해해 보이는데, `regression_guard` 가 `'Done When' section group dropped (1 → 0)` 으로
이름을 대고 BLOCK 한다. **섹션만 되살리고 정리는 유지하면 PASS** — 게이트는 정리를 막지 않고
손실만 막는다. `brew install vhs && vhs docs/demo/gate-block.tape` 로 누구나 같은 GIF 를 다시 굽는다.
🟥 첫 렌더의 2막은 틀렸고(전부 되돌려서 `SKIP (not-checked, NOT a pass)`) **프레임을 눈으로 봐서**
걸렸다.

#### 잔여 — 이름으로

- **다른 bin(`fh-run`·`fh-goal`·`fh-codex-doctor`)의 플래그 처리는 전수 검사하지 않았다.**
  히트 수만 셌고(각 1) 형태는 안 봤다. half-fix 전파경계 후보로 남긴다.
- 대시로 시작하는 파일명은 이제 거부된다. `--` 구분자는 **안 넣었다** — 실재한 적이 없다.
- 데모 GIF 의 전환 효과는 **미측정**이다. 근거는 남의 코퍼스 상관(n=252)이다.

---

### [2.9.0] — 2026-08-23

**자릿수 근거 (minor)**: 새 게이트 레인 둘 · 새 자산 하나 · 소비자 게이트 수용을 바꾸는 변경 하나.
major 아님 — 정체성 다섯이 전부 🟢 도 아니고(블로커는 여전히 ④ 하나), capability **class** 신설도
아니다. **이미 있던 게이트를 조인 것에는 major 를 쓰지 않는다**는 정책 그대로.

> **BREAKING (gate)**: `templates/regression_guard.sh` 가 이제 «0바이트로 비워진 / 내용이 사라진»
> 게이트 경로 자산을 **M-tier 로 막는다**(전에는 통과했다). 처방: 제거가 의도라면 **파일을 지워라**
> — 진짜 삭제는 git 에게 직접 물어(`--diff-filter=D`) 여전히 통과한다. 원래 비어 있던 파일은
> **S-tier 경고**이고 차단하지 않으며, 못 읽는 파일은 **M-tier 계기오류**로 «통과»가 아니다.

#### 🟥 부재-단언 관용구 — 우리 게이트 셋이 같은 얼굴로 뚫려 있었다

`cmd && echo FOUND || echo NOT_FOUND` 계열, 즉 **통과 토큰이 실패 가지에서 생산되는** 형태.
부재를 확인하는 게이트는 «참이기를 가장 바라는» 게이트라 거짓 초록의 피해가 가장 크다.

- `templates/regression_guard.sh` — *삭제* · *0바이트로 비워짐* · *못 읽음* 세 상태가 한 분기로
  접혀 있었고 접힌 방향이 PASS 였다. 실측(일회용 레포, `--staged`, 변수 하나씩):
  컨트롤 = 무해한 추가 → PASS · known-positive = `## Done When` 삭제 → **BLOCK**(계기 판별력 확인)
  · 🟥 **같은 파일 0바이트 → PASS**. 전부 잃었는데 초록이었다.
- `.github/workflows/validate.yml` — `|| true` 가 grep 의 **오류(2)** 를 **무매치(1)** 에 접었다.
  죽은 계기가 「깨끗함」으로 렌더된다. `rc>=2` → `INSTRUMENT ERROR` 로 분리하고, **실제 히트를
  세기 전에** known-positive 컨트롤 픽스처를 먼저 통과시키도록 순서를 고정했다.
- `scripts/mapped_tracks.sh` — 못 읽는 디렉터리가 `count=0` 이 되어 하류가 `skipped` 로 통과.
  `[ -r ] && [ -x ]` 로 분리. 4케이스 표에서 `111` 이 결정적이다(`-x` 만으로는 통과한다).

외부에서 이 부류에 이름을 붙여 준 것은 `Leonxlnx/unlazy` 이슈 #13 의 회신자다.

#### 🟥 인큐베이션 큐가 한글 후보의 절반을 조용히 삼키고 있었다

`scripts/chamber_candidate_collect.sh` 의 `raw 64 → dedup 31` 은 성능이 아니라 **결함**이었다.
`sort -u` 의 UTF-8 collation 이 토큰 8개를 2개로 접었고, 2차 피해가 더 나빴다 — `comm -12` 가
같은 collation 을 쓰므로 **jaccard 의 분자가 토큰이 아니라 collation 을 재고 있었다.**
`LC_ALL=C` + 바이트 기반 awk 토크나이저로 교체(BSD awk · mawk 1.3.4 · gawk 5 에서 바이트 동일 확인).
수리 후 **61**. 삼켜지고 있던 것 중에 정체성 ④ 후보가 있었다.

#### 추가된 게이트·자산

- **caller-zero ratchet** (`scripts/script_caller_ratchet.sh` + `ratchet_base_resolve.sh` +
  `package_coverage_check.sh`, CI 는 `caller-zero-ratchet.yml`) — 호출자 0인 스크립트가 조용히
  느는 것을 막는다. 🟥 **그 게이트 자신이 처음엔 fail-open 이었고**, 그 사실을 함께 기록했다.
- **파괴적-op 훅 CI 상시 재검증** — 훅이 조용히 망가지는 것을 known-pair 로 매 PR 재실행.
- **`scripts/mapped_tracks.sh`** (신규) — 매핑된 필드 하네스 리졸버 + 전용 레인 스위트.
  door ④ Step 3-b 배선.
- **door ④ Step 3-c** — 프런티어 답습 루프 배선.

#### 정정 · 기록

- 🟥 **「`standpoint:` 값을 검증하는 코드가 0줄」은 거짓이었다** — 상주·정본 층 **8자리 / 6파일**
  전수 철회. 실물: `validate_standpoint_leg()` 는 86줄이고 호출되어 커밋을 **차단한다**.
  정확한 잔여는 훨씬 좁다 — enum 은 닫혀 차단하고, `tier2`+ 의 grounds 검사만 advisory 다.
  레포 안에 계수기가 **둘**이었고(FIVE vs 여섯) **둘 다 틀렸다.**
- **`docs/GATE_DAY.md`** (신규, 공개) — 하루치 자기 실측. 게이트가 저자를 **7회** 막았고
  **자력 적발 0**, 여덟 번째는 CI 가 뒤늦게 잡았다(그 자체가 이 레포의 「CI 는 백스톱이지
  발견 수단이 아니다」 위반이다). 어떤 델타도 6축을 전부 태우지 않았다.
- **마감 체인** — 워크트리에서 마감하면 살아있는 peer 를 전원 놓치던 것을 수리.
- **README** — 게이트만 쓸 사람이 4스크롤 뒤에 만나던 답을 첫 화면으로. 첫 줄 =
  *"Quality gates that catch you, not just your agent."* (4개 언어 + 레포 description 통일).
  DOI · `Codex-beta — help validate` 배지 제거.

#### 정직하게 남기는 잔여

- 이 릴리스의 커밋 셋(#511·#512·#513)은 **PR 제목이 전부 동일**하다. 브랜치를 서로 위에 쌓고
  가장 **오래된** 커밋 제목을 집는 스크립트를 쓴 결과다. 내용은 컨트롤과 함께 검증됐고,
  이력 재작성은 금지라 **고치지 않고 적어 둔다.**
- 부재-단언 관용구(N=4)와 built-but-not-wired(N=4) 둘 다 기계화 임계를 넘었으나
  **«무엇을 지을지»가 미정**이다. 투기 빌드를 하지 않는다.

---

### [2.8.0] — 2026-08-22

**자릿수 근거 (minor)**: 새 게이트 레인 · 행동을 바꾸는 교리 · 소비자 install 동작 변경.
major 아님(정체성 다섯이 전부 🟢 도, capability class 신설도 아니다).
**`BREAKING (gate)` 없음** — 새로 등록되는 훅은 `exit 0` 로 끝나는 표면화 훅이고 아무것도 차단하지 않는다.

#### 🟥 install-wizard 가 PriorArt 스니펫을 «항상 조용히 SKIP» 하고 있었다

`templates/settings.PriorArt.snippet.json` 이 형제 스니펫 넷과 달리 `project_settings_json`
래퍼 없이 출하되고 있었고, install-wizard 머지 코드는 그 키가 없으면
`SKIP (no project_settings_json) … continue` 로 건너뛴다.
⇒ **이 훅은 install-wizard 를 돌려도 한 번도 등록된 적이 없었다.**
전수 실측: Compaction·FieldCanon·PreToolUse·SessionStart 래퍼 O · PriorArt 혼자 부재.

**소비자 영향**: 이제 install-wizard 가 이 훅을 실제로 등록한다. 새 메커니즘을 짓기 직전에
「책장 먼저, 없으면 도서관」을 표면화하는 PreToolUse 훅이고, **차단하지 않는다**.

회귀 앵커: `scripts/test_wizard_snippet_merge_lanes.sh` 에 **SHIP-1**(출하 스니펫 전수 스키마,
0개 스캔 시 FAIL — 부재를 통과로 안 렌더) + **SHIP-2**(판별력 컨트롤) 신설. 되돌림 3단 검증됨.

#### door ④ 가 하네스 레벨 이식쌍을 기본값으로 낸다 — Step 3-b

`cross-ecosystem-synergy-detection` 이 «설치된 플러그인/스킬» 층만 냈다. 매핑 트랙 2+ 환경에서
**매핑된 필드 하네스끼리의 거버넌스 이식쌍**을 조건부 기본값으로 낸다. 발화 트리거 4행(단독 호출)
+ Done When 2행(`harness-error` 는 NON-PASS, 세 번째 허용 상태가 아니다).
⚠️ 재발 N=2 로 **이 레포 임계(N≥3) 미달**이며 **운영자 지시로** 기계화했다. 본문에 명시.

#### 「워크트리에서 4축 증거가 구조적으로 부재」 철회

`pre-commit` 이 `--git-common-dir` 로 메인 트리 증거를 잡는다(2026-08-18 수리, 08-22 첫 실사용).
🟥 **운영 규칙은 불변 — 워크트리에서 FH 자산을 커밋하지 않는다.** 남은 것은 성립한 근거가 아니라
열린 위험 영역이고 이유로 열거하지 않는다(초판이 열거했다가 적대검증에서 추가 주장 대부분에 결함).

#### 정체성 ④ 트리거 재정의 (운영자)

「의문 표명」 예시 넷 → **요청·질문·제안 ∧ «조금이라도» 불확실**의 곱. ①은 채널·②는 판정.
결말 셋 신설: **숙고만으로 닫힘** / 책장 / 도서관.

#### 기타

디스패치 원장 3엔트리(66건 무기록 해소) · README 4언어 · `listing_watch.sh` · 3층 정본 ·
`docs/ETHOS.md` (2.7.0 이후 누적).

---

## Plugin Level

### [2.7.0] — 2026-08-21

### 🟥 BREAKING (gate): 2026-08-21 이후 날짜의 마커는 `①영혼` 줄이 없으면 커밋이 막힌다 — 없으면 `soul: 없음` 한 줄로 통과한다

이 필드는 `CLAUDE.md §자기 대조` 가 **2026-08-09 부터 의무**로 정한 것이고, 이 릴리스는 그것을
새로 요구하는 게 아니라 **처음으로 읽는다.** 소급 안 한다(그 날짜 이전 마커는 그대로).
**선언된 부재는 1급 값이다** — `없음`/`none`/`n/a` 는 통과하고, 통과가 아니라 **기록**으로 찍힌다
(`⚠️ ①영혼: 없음 — declared absent. Recorded, not silent.`). 빈 필드만 막힌다.

---

**마커의 `①영혼` 은 6주째 의무였는데, 읽는 코드가 0줄이었다.**

컨트롤 동반 실측: 훅에서 `crossfamily` 는 **21곳**에서 검사되는데 `①영혼`/`soul` 을 읽는 코드는
**0줄**이었고, 게이트 명세(`fh_4axis_gate.md`)는 그 필드 이름조차 안 적는다. 실물 코퍼스에서
**2026-08-10 이후 마커 98건 중 37건(37.8%)** 이 어떤 표기로도 그 줄을 안 갖고 있었다 — 그중
손검증한 하나는 **codex+agy 패널 · 28레인 · controls alive · 나머지 필드 전부 채운** 마커다.
**시킨 축은 다 돌렸고, 아무 기계도 안 읽는 그 한 줄만 없었다.**

- **새 축이 아니다 — ⓒ 격리 그라운딩의 확장이다.** `fh_three_layer_canon.md §1-a-2` 의 판별자는
  «무엇을 받았는가»이고, ⓒ 는 이미 «저자가 쓴 문장 + 지금의 트리» 를 받는다 — 사전 선언 검사의
  입력과 한 글자도 다르지 않다. 시제(사전 선언 ↔ 사후 주장)는 적대성과 같은 **자세**지 축이 아니다.
  🟥 초안은 ⓖ 로 뽑으려 했고 **운영자가 기존 카테고리 검토를 지시해 정정했다** — 그대로 갔으면
  정본 6축·`axes-run` enum·덱 표·마커 190건 재해석이 전부 따라왔을 것이고, 그건 정본 안에 이미
  기록된 오류(저자가 ⓓ에 귀속한 5건 중 3건이 다른 축으로 재분류)의 반복이었다.
- **검사하는 것은 채널뿐이다.** 선언이 있는가(줄머리 키) · 공허하지 않은가 · `soul-check:` 가 닫힌
  enum 인가 · **같은 레코드 안에서 정합적인가**(`reflected` 를 적으려면 그 마커에 실제로 선언이
  있어야 한다). **검사하지 않는 것**: 사전에 썼는가(파일에서 안 갈린다) · 그 판단이 옳은가.
  날조된 `reflected` 는 통과한다 — §4-b(cross-family 가 마커를 읽는다)의 몫이고 여기서 안 닫혔다.
- **검증**: 레인 44개(BLOCK/PASS 양방향 · 실물 코퍼스 known-pair 2쌍) · 되돌림에서 **정확히 대응
  7레인만** 적색 · 격리 클론 실 커밋 2팔(선언 없음 `rc=1` / 있음 `rc=0 ALL AXES PASSED`).
- 🟥 **자력 적발 0 이 14건.** cross-family 2계열 분리 발주(codex=diff 축 / agy=주장 축) 10건 +
  첫실사용 4건, **겹친 지적 0**. 그중 하나는 **사이드카의 수리가 새 fail-open 을 만든 것**이다 —
  넓힌 탐지기가 `soul-check:` 줄 자신의 텍스트를 증거로 잡아 BLOCK 레인이 PASS 로 뒤집혔고
  **레인 41개가 전부 초록이었다.** 잡은 것은 격리 클론 첫실사용이다.

**유출 스캐너가 zsh 에서 죽었고, 그 죽음이 「깨끗함」과 바이트 동일이었다.** (PR #480)

`psa_scan_tagged` 가 `local path` 를 선언하는데 **zsh 에서 `path` 는 `PATH` 와 tied 된 특수
배열**이라 그 스코프의 `PATH` 가 비고 첫 실행문(`input=$(cat)`)부터 죽는다. 계약이
「빈 입력 = `return 0`」이라 **출력이 깨끗한 스캔과 구별되지 않았다.** `/public-surface-audit` 가
한 줄도 안 스캔하고 「유출 없음」을 냈고, 그 스킬은 **Pre-Publish Gate 가 publish 직전에 1번으로
체이닝하는 렌즈**다.

- 훅 경로(`pre-commit`·`pre-push`)는 bash 로 `execve` 되어 **원래 안전했다.** 뚫린 것은
  **에이전트가 Bash 툴로 치는 스킬 본문**이고, macOS 기본 셸이 zsh 라서 난다.
- 수리는 둘이다: **A** 식별자 개명 · **E** `psa_scan_tagged` 진입에 생존성 가드 배선
  (실패 → `rc=3 NOT SCANNED`). 🟥 **A 만으로는 계열이 안 닫힌다** — 같은 형태가 7곳 더 있고 그중
  6곳은 «오늘 안전한데 그건 호출부가 bash 라서»지 코드가 이식성 있어서가 아니다.
  **A 는 이 실례를, E 는 다음 실례를 막는다.**
- ⚠️ **소비자에게 보이는 변화**: 패턴 파일이 **부분만 로드되는** 설치본은 이제 `rc=3`
  (NOT SCANNED)를 받는다 — 전에는 `rc=0`(깨끗)이었다. 방향은 옳지만 **막히는 경우가 늘었다**.
  잘못된 패턴 파일을 쓰던 소비자는 그 사실을 이제 통보받는다.
- **rc 계약 `0 깨끗 · 1 유출 · 3 미측정` 을 1과 3으로 접지 않는다** — 합치면 `PUBLIC_SURFACE_OK=1`
  이 **계기 사망까지 «승인된 유출»로 통과**시킨다. 비가역 표면에서 가장 나쁜 조합이다.
- **소비자 설치본 실측**(리뷰에서 추가): 깨끗한 클론 → `npm pack` → `node_modules` 경로 추출 →
  **스킬 본문 호출 형태 그대로** known-pair. 수리 전 `zsh` 양성 **rc=0 무보고**(유일한 흔적은
  stderr 한 줄) → 수리 후 **rc=1 보고**. bash 팔은 양쪽 불변(컨트롤).

**릴리스 표면 — 두 계보가 한 이름공간을 쓰고 있었다.**

GitHub Releases 가 **v0.3.0(8/16)을 「Latest」로** 보여주는 동안 배포물은 **2.6.0** 이었다. 둘 다
`vX.Y.Z` 를 쓰고 정체성 계보에만 Release 객체가 있었기 때문이다. 🟥 **이건 이 저장소가 자기
게이트에서 반복해 찾아낸 그 결함(두 층·한 이름)이 자기 버전 번호에 난 것이다.**

- **통일하지 않는다** — 두 숫자가 다른 것을 잰다(무엇을 설치하는가 ↔ 얼마나 익었는가). 합치면
  성숙도 신호가 사라지고, **`identity-v1.0.0` = 전정체성 🟢** 라는 마일스톤이 죽는다.
- 이름공간만 가른다: 정체성 계보는 **`identity-v0.4.0` 부터** 접두어를 갖는다. 기존
  `v0.1.0`·`v0.2.0`·`v0.3.0` 은 **개명하지 않는다** — 공개 ref 재작성은 비가역이라
  Destructive-Op 게이트가 우리 자신의 태그에도 적용된다.
- `README §Two version numbers` 신설 ·
  🟥 `v2.6.0` Release 객체를 만들었다가 **같은 시각에 되돌렸다**(운영자 지적) — GitHub 의 «Latest»
  배지는 **슬롯이 하나**라 두 계보가 한 페이지에 있으면 경쟁하고, 배지를 쥔 쪽이 «이 저장소가
  뭐라고 말하는가»를 정한다. 패키지 번호가 표제를 가져가면서 **성숙도 주장이 그 아래로 밀렸다.**
  오독은 더 싼 절반(기존 본문 맨 위 한 줄)이 이미 닫았다. ⇒ **Releases 는 정체성 계보만** 나른다 ·
  `v0.3.0` 본문 **맨 위**에 계보 한 줄(본문 4문단 아래엔 이미 있었다 — **gate-locality**: 읽는
  자리에 없으면 없는 것이다).
- ⚠️ 정본의 stale 하나 같이 정정: `ship_readiness_gate.md` 가 npm 을 *"`1.4.x` range"* 로 적고
  있었다(실제 2.6.0). **산문에 박힌 버전 숫자는 조용히 낡고 사실처럼 읽힌다.**

**사이드카는 감사하지 쓰지 않는다.** (`multi_model_sidecar_strategy.md §Runtime Authority`)

기존 교리는 «사이드카 finding 은 증거 후보이지 판정이 아니다»를 **판정 축**에서만 말했고 **쓰기
축이 비어 있었다.** 실측: 적대 감사자로 발주된 사이드카가 워킹트리를 **직접 편집**했고(`mtime`
으로 적발 — 어떤 게이트도 못 잡았다), 그 수리가 **자기참조 fail-open** 을 새로 만들었다.
🟥 **금지 근거는 「월권」이 아니라 「고친 쪽과 검사하는 쪽이 같아진다」다.**
프로세스 판도 같이 적었다 — 폭주 사이드카를 죽일 때 **자기 프로세스 판별자**(모델 핀·PID·
`pgrep` 선열거)를 갖고 쓰고, **죽인 뒤 무엇이 죽었는지 확인한다**.

**규칙은 세 자리 중 하나에 산다.** (`README §Where a rule lives`)

상주 층이 무한히 자라야만 하는가라는 질문에 대한 답이다. 🟥 **가운데 자리가 보통 비어 있고,
그게 공짜다** — **게이트 자신의 오류 메시지**는 행위자가 **행동하는 순간에** 읽는 자리라 상주
예산을 한 글자도 안 쓴다. 한계도 같이 적었다: **막힐 때만 읽힌다.** 그래서 대체가 아니라 3층이고,
실측이 그 증거다 — 이번 게이트에서 **기계 +480줄, 상주 산문 ±0**.

### 명시 잔여 — 안 닫은 것

- **날조된 `reflected(…)` 는 통과한다.** provenance 는 파일에서 안 갈린다. §4-b 의 몫이다.
- **`①영혼` 소급 안 함** — grace `2026-08-21`, 기존 37건 유지.
- **형제 축 문법 분열**: `standpoint:` 는 근거를 em-dash 로만 받고 `thirdparty:`·`soul-check:` 는
  괄호로 받는다. 같은 훅 안에서 갈리고, 괄호로 쓰면 *"is not a member of the enum"* 이라는
  **오진**을 낸다(값은 멤버가 맞고 문법만 틀렸다).
- **psa 계열 7건이 호출부에 의존해 잠들어 있다** — 「남은 7건」이 아니라 **조건부 활성**이다.
- **`M-1`(상주) · `M-2`(memory) · `M-3`(스킬 활동도)은 안 건드렸다.** 🟥 셋 다 **계기가 미검증**
  이다: 임계 40k·80k·10k **어느 것도 절단점 근거가 없고**(도입 커밋이 축은 20줄 논증하고
  절단점은 한 줄도 안 함, 그리고 도입 당일 대상이 이미 초과였다) · 출하 스캔이 `wc -c`(바이트)를
  **«chars» 라고 라벨**하며(163,456 vs 실제 문자 144,471) · 스킬 활동도 계기가 **언급을 사용으로**
  센다(실행 0인데 «활발» 로 오분류 27종). **재정초 전에 감량하면 근거 없는 목표를 향해 깎는 것**
  이고, 그 절약으로 fail-open 을 산다.

### [2.6.0] — 2026-08-20

**배포본이 소비자 설치에서 `SELFCHECK: FAIL` 이었다 — 그리고 원인 넷이 전부 «계기가 저자의 머신에 결박» 이었다.** 이 릴리스의 중심은 새 기능이 아니라 그 복구다. 발견 경로는 재출하 준비 중의 손 실행이다: `npm pack` → 추출 → **`node_modules/@chrono-meta/fh-gate` 실경로에서 완주**. 레지스트리에서 받은 **실물 2.5.1** 로도 재현했다(컨트롤).

- **위성 레인 둘이 주체 없이 출하됐다.** `test_satellite_publish_gate_lanes.sh`(2.5.1 에 이미 실림) · `test_satellite_profile_schema_lanes.sh`(이번 범위에 추가됨)의 주체는 `frontier_digest_daily.sh` 인데 그건 의도적으로 출하 대상이 아니다(소비자 계정으로 `claude` CLI 를 태운다). 실측: publish_gate **4 passed / 21 failed**, `rc=127`. 🟥 **통과한 쪽이 더 나빴다** — "dispatch 자체가 안 일어남 ✅" 은 러너가 **없어서** 통과한 거짓 초록이다. 선행 사례(`test_frontier_digest_retry.sh`, *"Anchor follows subject"*)대로 `ACCEPTED_ABSENT` 로 내리고, `selfcheck.sh` 는 **주체** 부재를 보고 `_absent_subject_verdict` 로 위임한다 → 이름 있는 SKIP
- **`digest_landing_check --self-test` 가 폴더 이름에 결박돼 있었다.** 컨트롤이 `basename "$FH"` 로 유도되는데 픽스처 카드가 리터럴 `forge-harness` 를 담고 있어, **디렉터리 이름이 `forge-harness` 일 때만** 컨트롤이 살았다. known-pair(같은 바이트, 이름만 교체): `forge-harness/` **15/15 PASS** · `some-consumer-app/` **5/15 FAIL**. 레인별로 컨트롤을 픽스처 토큰에 고정했다. 🟥 «10 을 기대하는» 레인들도 고정했다 — 고정 전에도 10 을 냈지만 **의도한 사유가 아니라 컨트롤 사망** 때문이었다. 🟥 N1·★N-ctl·★N-ctl-re 는 일부러 유도/사망을 주장하므로 **고정하지 않았다**
- **`cluster_capability_scan` L13c — 전제만 결박이었다.** `discover` 가 `tracks/`(gitignored, 배포물에 구조적 부재)를 전제하므로, 부재는 **FAIL 이 아니라 이름 있는 SKIP**(미측정 ≠ 0건)으로 낸다. 🟥 **초판은 여기서 하나를 더 «고쳤고», 그게 틀렸다** — 기대 문자열 `^forge-harness\(hub\)` 를 폴더명 결박으로 읽고 `basename` 유도로 바꿨는데, **생산자(`:128`)는 그 리터럴을 낸다.** 유도로 바꾸면 이름이 다른 트리에서 기대와 산출이 갈려 **거짓 FAIL** 이 된다 — 이 파일이 자기 주석에서 경고하는 divergent-normalizer 를 수리가 새로 만든 꼴이다. 되돌렸다. 그 라벨은 디렉터리 이름이 아니라 **허브의 상수 식별자**이고, 양쪽이 같은 상수를 쓰는 한 결박이 아니다. **cross-family(codex/gpt-5.5)가 잡았다 — 자력 적발 0.** known-pair 로 재현: 이름이 다른 트리 + `tracks/` 존재에서 상수판 **20 PASS / 0 FAIL** · 유도판 **19 PASS / 1 FAIL**. 내 소비자 테스트는 그 팔에 **구조적으로 못 닿았다**(거기선 L13c 가 SKIP 이라)
- **mate 어댑터의 known-pair 픽스처가 안 실렸다.** 게이트는 출하되는데 보정쌍이 소비자 머신에 없어 `HARNESS_ERROR(10)`. `mate_agent_boundary_known_{positive,negative}.md` 를 `files[]` 에 추가 — 이건 **출하하는 쪽**이 맞다(주체가 이미 출하되므로)
- 검증: 수리 후 소비자 설치 **`SELFCHECK: PASS` (rc=0)**. 🟥 중간에 내 계기가 한 번 틀렸다 — `grep '^FAIL'` 로 세어 «FAIL=0 인데 FAIL» 이라는 가짜 모순을 만들었다. 이 스위트들은 `❌` 로 찍는다

**온보딩 메뉴를 세로로 편다.** `·` 로 이어붙인 한 줄 메뉴는 터미널 폭에서 임의로 접혀 문 경계가 안 보인다(운영자 지적). `G-GREET-02`(🐿️+환영문 같은 줄)·`G-GREET-03`(고정 4문)·`G-GREET-05`(문구 리터럴) **셋 다 불변** — 그 프로브들이 박은 것은 문 집합·리터럴·환영문 줄이지 메뉴의 줄 수가 아니다. 플로어 티어 블라인드 sim(레포 밖 cwd·헤드리스·reps=3): **ARM 3/3 세로 · CONTROL 3/3 가로**, 같은 실행에서 G-GREET-02 도 3/3 유지.

**BREAKING 없음 — 그리고 그 판정을 적어둔다.** 카드는 «위성 런이 프로필 미선언이면 막힌다» 를 `BREAKING (gate):` 후보로 올려뒀는데, 그 게이트가 사는 `frontier_digest_daily.sh` 가 **출하 대상이 아니라** 소비자의 게이트 수용은 안 바뀐다. 오늘 수리는 FAIL→PASS 라 완화 방향이다.

🟥 **이 릴리스가 스스로 낸 교훈**: 결함 넷 중 **셋은 진단이 맞았고 하나는 틀렸는데, 틀린 하나를 자력으로는 못 잡았다.** 소비자-설치 완주라는 계기는 「돌아가나」를 재지 「고친 게 옳은가」를 못 잰다 — SKIP 으로 빠지는 팔은 그 계기가 구조적으로 안 보는 자리다. 잡은 것은 **다른 계열에 diff 를 보낸 것**이다.

**같은 릴리스에 함께 나가는 것 — `harness-doctor` 30일 캐던스 수리 (#468).** 진단이 낸 것 중 **지금 출하물에 살아 있던 것**만 골랐다.
- **팬텀 「500줄 / 16스킬」 임계 제거** (`docs/platform_sustainability.md`, 이번에 출하 대상에 편입). 실제는 1,414줄 / 40스킬이고, `harness-doctor` 는 meta 타깃에서 줄수 행을 «판정 아님»으로 **비활성화**하지 큰 숫자로 갈지 않는다. 🟥 덤이 본체보다 컸다 — 이 팬텀의 사후분석이 *"`500` 은 이 파일 어디에도 없다(grep 0 hits)"* → «런이 지어냈다» 로 결론냈는데 **그 grep 이 자기 파일만 봤다.** 교훈은 «환각했다»가 아니라 **«부재 검사를 틀린 코퍼스에 돌렸다»**
- **CATALOG 미등재 정본 7건 등재** (컨트롤 `harness_6axis_framework`=2, 대상 7건 전부 0). 그중 `fh_three_layer_canon.md` 는 CLAUDE.md 가 **필독**으로 지정한 문서다 — 색인이 못 찾는 필수 문서는 파일명을 이미 아는 세션이 아닌 한 부재와 구별되지 않는다
- **`[[wikilink]]` 규약 선언** (`knowledge/shared/GLOSSARY.md` 신설 절). 출하 `.md` 156개에 안 풀리는 타깃 **59 / 출현 98**, 선언이 아무 데도 없었다. 🟥 이건 **깨진 참조가 아니라 출처 표시**다 — 고치려 들지 마라. 메모리 스토어는 운영자별·세션 스코프라 vendoring 은 수리가 아니라 residency 위반이다
- 🟥 **`CLAUDE.md` 가 자기 기계를 거짓 서술하고 있었다.** *"standpoint 는 Prose-only today — 검증하는 pre-commit 훅도 픽스처도 없다"* → `validate_standpoint_leg()` 는 `pre-commit:798` 정의 · `:1575` 호출이고 `test_marker_standpoint_lanes.sh` 는 `selfcheck.sh:531` 배선이다. **같은 파일이 정반대도 적고 있었다.** 이 계열은 레인이 구조적으로 못 잡는다 — 규칙의 **자기서술**을 그 규칙이 서술하는 **기계**와 대조하는 검사가 없다. 그리고 stale 한 «아직 안 지었다» 는 가장 조용한 드리프트다: 정직한 겸손처럼 읽히면서 **이미 있는 컨트롤의 사용을 억제한다**
- **M-1(상주 140k)은 안 닫았다.** 상주 원장 32절 전수 결과 **M·S·R 전부 0** — 절 단위 레버가 없다는 것이 실측이다. 유일한 레버는 capability-level merge(후보 6묶음)이고, **그 병합이 실제로 문자를 줄이는지는 UNMEASURED**

**명시 잔여**: `package_coverage_check.sh` 는 「참조된 경로가 출하되나」를 보지 「**출하된 레인의 주체가 출하되나**」를 안 본다 — 네 결함 중 셋을 rc=0 으로 통과시켰다. 그 갭은 이번에 안 닫았다.

### [2.5.1] — 2026-08-19

**진입점 패리티 — 규칙이 출하돼야 발화한다.** 2.5.0 직후 `④-b` 드리프트 검사가 **AGENTS.md 에 공유 체크아웃 규율이 없다**를 냈다. CLAUDE.md 에는 있고 Codex 진입점에는 없는 상태였고, 그 상태에서는 비-Claude 런타임에 그 규칙이 **보이지 않는다**(gate-locality). 이 릴리스는 그 한 항목을 소비자에게 실제로 보내기 위한 것이다.

- **`AGENTS.md` 항목 9 — 공유 체크아웃**: 스위치 전 `git branch --show-current` · 자른 직후 `git log main..HEAD` · **claim 파일은 lock 이 아니라 스냅샷**(남이 브랜치를 옮겨도 안 바뀐다) · 공유 체크아웃에서 `git add -A`/`git stash` 는 트리 전체에 닿는다. 🟥 이 레포에서 두 세션이 오늘 실제로 그걸로 부딪혔다. 기계층(`pre-commit` 의 `branch_claim` 게이트)은 **커밋 시점**이라 그 앞의 `git switch` 사고는 못 막는다
- 검증: 플로어 티어 블라인드 sim(무엇을 시험하는지 안 알림, reps=3) **arm 3/3 vs control 0/3**. 🟥 control 한 런이 죽어 있어(stdin 경고만) 재실행해 유효 3수를 채웠다 — 죽은 팔을 0 으로 계상하면 n 을 부풀린다
- 🟥 **잔여: 비-Claude 런타임에서 실제로 안 돌렸다.** sim 은 Claude 로 돌렸다 — 「따라와지는가」는 쟀고 「Codex 가 실제로 그렇게 하는가」는 못 쟀다

**함께 나가는 것 (데이터)**: `subagent_invocations_log.yaml` 3건 — 게시 전 보안 패스 · cross-family 패널 · **ⓓ 3자대면**. 마지막 것이 위성 설계에서 **미등록 redaction sink**(입력 무검사)와 **레포 밖 폭발반경**을 찾았고, 처방 5건은 **전부 미착수**다(`tracks/` 신호에 기록, 출하 대상 아님).

**BREAKING 없음.** 문서·데이터만이고 게이트 수용은 안 바뀐다.

### [2.5.0] — 2026-08-18

**정체성 ④(프런티어→조직 전파)의 «조직 = 레포» 축.** 다이제스트 러너가 FH 한 곳만 대상으로 지어져 있어 ④ 가 «자기 소비» 에 머물렀다. 대상 축을 열고, 그 산출이 **복제가 아니라 응용**이 되도록 프로필을 싣고, 공개 표면과 착지를 각각 기계로 잰다.

**위성 — `scripts/frontier_digest_daily.sh`**
- `FD_OUT_DIR`(대상 레포의 어디에) · `FD_MODEL`(위성별 티어 핀)
- `FD_PROFILE` — 대상 하네스가 **자기를 설명하는 파일**을 프롬프트에 싣는다. 🟥 없으면 산출은 **복제**다(실측: 대상 어휘 0 · FH 어휘 11 · Route 0). 있으면 **응용**(실측 2대상: 대상 어휘 0→33 · **Route 0→19**). **변인은 프로필 하나였다**
- `publish_gate()` — 공개 레포 대상이면 **매 런이 publish** 다(비가역). `0 게시 / 1 격리 / 그 외 보류` — 🟥 **세 값을 두 값으로 접지 않는다**
- `landing_witness()` — 직전 다이제스트 후보의 착지를 매일 기록. 차단하지 않는다(선별기). 프로덕션 호출부 **0 → 3**
- 앵커: `scripts/test_satellite_publish_gate_lanes.sh` (초판 **11 레인**, 아래 후속 수리로 **22 레인**), 되돌림 다중 arm

**착지 검증기 파서 — `scripts/digest_landing_check.sh`**
- 후보를 **표로만** 읽고 있었다. 실측 60건 중 표는 **4건(6.7%)**. 문단·헤딩·번호 리스트를 더해 **후보 절이 있는 56건 전부** 추출. 판별자 추출은 두 경로가 **공유**(중복 정규화기 방지)
- 🟥 이 결함은 **호출부가 0 이라 가려져 있었다.** 배선해서 처음 돌린 그 실행이 뱉었다 ⇒ **self-test 만 도는 스크립트는 실물과 어긋나 있어도 초록이다**

**규율 — `CLAUDE.md`**
- **§Expedition**: 원정 개시에 **«과녁 정체성» 한 줄** 의무. 근거는 1차 ⓐ 채점 **0건**이고 원인이 노력이 아니라 **겨냥**이었다(세 갈래가 전부 이미 🟢 인 정체성 위에 떨어졌다). 주기는 2차 이후로 연기, **계측 3항을 방법까지** 명시(거버너 토큰은 `UNMEASURED` 를 이름으로 남기고 **합계 금지**)
- **§AI Contribution Model**: 기본 워크플로에 **claim** 단계 + `scripts/branch_claim.sh` 를 이름으로. 기계는 이미 있었는데 산문이 그 이름을 안 불러 두 세션이 «없다»로 결론했다

**게이트 (peer 동시 착지분 #447·#448)**
```
BREAKING (gate): edit_manifest.yaml 에 `date` 만 있는 엔트리가 있으면 커밋이 차단된다
  — 동시 append 로 손상된 매니페스트의 지문이다(종전엔 무음 통과).
  remedy: 훅이 지목한 엔트리를 손으로 확인해 필드를 복구하거나 제거한다.
```
실측: 이 레포 매니페스트 411건 중 date-only **0건** — **건강한 매니페스트를 가진 소비자는 안 막힌다.** 막히는 것은 동시 append 로 손상된 경우이고, 그 손상은 종전에 **조용히 통과**했다.

**동작 변경(차단 아님)**: 워크트리에서 FH 자산 커밋이 **가능해진다**(evidence-root 를 `--git-common-dir` 로 해석). 종전엔 `tracks/` 가 안 따라와 Axis 2+3·Axis 4 가 구조적으로 부재했다 — 즉 이 항목은 **완화**다.
> 🟥 **정정 (2026-08-22) — 위 줄을 「워크트리에서 커밋해도 된다」로 읽지 마라.** 기술적으로 *가능해진* 것은 맞으나, **운영 규칙은 여전히 «워크트리에서 FH 자산을 커밋하지 않는다»** 이다(`CLAUDE.md §Agent Dispatch Operation`). 이 항목이 없앤 것은 «증거에 도달 못 한다»는 **우연한 장벽** 하나뿐이고, 마커 provenance·동시 append 같은 남은 근거는 그대로다. 이 줄이 없으면 소비자는 출하 문서에서 내부 규칙과 반대되는 지시를 읽는다.
⚠️ **위 둘은 같은 사건의 앞뒤다.** 경로 변경으로 워크트리 소비자에게 게이트가 **처음 도달**하는데, 그 순간 `core.hooksPath` 가 **상대 경로**면 워크트리가 **자기 훅 사본**을 돌아 자기무력화가 가능하다.
권고: `git config core.hooksPath "$(git rev-parse --show-toplevel)/templates/.git-hooks"`

**같은 날 후속 수리 — 위 배선이 만든 결함 5 + 타계열 3 (#452)**
🟥 위 항목들을 「배선 완료」로 보고한 뒤 **되돌림 프로브·첫 실사용·타계열 패널**이 다음을 찾았다.
- **착지 증언이 배선 첫날부터 죽어 있었다** — 러너가 checker 에 **디렉터리를 «타깃 파일»로** 넘겨 매 런 `rc=10`. 손으로 잰 형태(1인자)와 러너가 부르는 형태(2인자)가 달랐다. 컨트롤 토큰도 하드코딩이라 대상 레포에선 고쳐도 죽은 채였다 ⇒ 스코프·컨트롤을 `DLC_*` 로 외부화, 유도 기본값은 **리터럴**(레포명에 정규식 메타문자가 있으면 «아무거나 매치»했다)
- **「직전 다이제스트」를 로케일 `sort` 로 골라 두 달 전 파일을 집었다** — 실물 코퍼스에 `2026-06-02`(대시)와 `2026_08_17`(언더바)가 섞여 있다 ⇒ `LC_ALL=C`. 🟥 **이건 레인이 아니라 첫 실사용이 잡았다**(그 시점 레인 21개는 전부 초록)
- **`publish_gate` 가 `head -1` 로 한 파일만 스캔**했고, 선택자가 `digest_ready` 와 갈려 있었다 ⇒ 단일 선택자 + 전 파일 순회 + 최악값. 선택자 자기모순은 **게시가 아니라 보류(3)**
- **공개 대상 트리 «안»에 로그를 팠고 findings 가 토큰 원문을 찍었다** ⇒ 트리 밖 + 리댁션 3단(인용 스팬·row 꼬리·경로). ⚠️ **이 러너는 출하 대상이 아니므로 npm 소비자에겐 해당 없다** — 러너를 복사해 쓰는 위성에서만 참이다
- **`pre-commit` 이 gitignored 패턴 오버라이드를 `REPO_ROOT` 에서만 찾았다** ⇒ `EVIDENCE_ROOT` 우선 + 폴백. **이건 출하된다.** 종전엔 워크트리 커밋이 매번 defaults-only 로 돌아 회사명·실명 클래스가 UNSCANNED 였고, 게다가 비차단 경고라 조용했다. ⓑ #448 의 반쪽-픽스였다
- **훅 주석 정정**: «절대 hooksPath 면 자기무력화가 **구조적으로 막힌다**» 는 과대주장 — 훅이 `$REPO_ROOT/scripts/*` 를 source 하므로 «한 겹 좁아진다» 가 정확하다
- 🟥 **셸 에러가 착지율 시계열에 «실측값»으로 들어갔다** (첫 실사용 발견). `set -u` + bash 3.2 에서 **빈 배열의 `${a[@]}` 는 unbound 에러**다. 대상 레포에 digest 이후 커밋이 없으면 타깃이 0건이 되고, 그러면 필터 루프가 터져 스크립트가 **판정을 인쇄하지 못한 채 rc=1** 로 끝난다 — 러너는 그 1 을 「SOME-UNLANDED」로 적는다. 올바른 값은 **rc=10(타깃 0건 = HARNESS-ERROR)**. 실측: forge-wiki 첫 런 로그가 정확히 그 형태였고 본문이 비어 있었다
- 🟥 **엔진 루트 ≠ 대상 루트** (첫 실사용 발견). 위성은 이 러너를 복사하지 않고 FH 의 것을 그대로 도는데(launchd 가 FH 경로를 가리킨다), 초판은 스캐너·패턴·checker 를 전부 `$FH_DIR`(=**대상 레포**)에서 찾았다 ⇒ 대상에 `scripts/psa_scan_lib.sh` 가 없으니 **publish gate 가 영영 fail-closed**. 게다가 그 분기는 파일을 **격리하지 않아** 「게시 안 함」이 **거짓**이었다(digest 는 이미 트리에 쓰여 있다). ⇒ 도구는 `ENGINE_DIR`, 대상만 env. 부재 분기도 실제 격리
- 🟥 **게시 직전 보안 패스가 신설 레인 2개에서 실 결함을 냈다**(MED·재현됨): 고정 `/tmp` 경로(`/tmp/.r4out` · `/tmp/.lw_*` · `/tmp/.lg_*`)라 공유 `/tmp` 에서 **심볼릭 링크 선점으로 임의 파일이 덮인다**(CWE-377). 이 스위트들은 **출하되고** `selfcheck.sh` 에 배선돼 있어 소비자가 셀프체크만 돌려도 발동했다 ⇒ `mktemp` + `trap` 정리. 재현으로 확인: 링크를 걸고 돌려도 피해 파일이 그대로다
- 앵커: 위성 **25 레인** · 착지 self-test **13 레인** · **`test_evidence_root_psa_lanes.sh` 신설 5 레인**(이 경로엔 앵커가 0개였다) · 착지 self-test 12. 되돌림 **8/8 이 각각 그 레인만** 적색

**호환성 — 위성 축은 BREAKING 아님.** 미설정 시 **종전 동작 그대로**이고(`N1`/`N3` 컨트롤이 그것을 주장), FH 자신의 일일 런은 무변경이다. ⚠️ `frontier_digest_daily.sh` 는 **출하 대상이 아니다**(종전 동일 — 출하되는 것은 `frontier_digest_autopilot.sh`).

**위성 주기 (2026-08-18 신설)**: `launchd` 2대 등록 — `com.forge-harness.satellite-forge-wiki`(10:00) · `satellite-the-bible`(11:00). FH 자신(09:00)과 시차를 둔다. 🟥 **엔진은 FH 에 있고 대상만 환경변수로 바뀐다** — 러너를 대상 레포에 복사하지 않는다(그게 복제다).

### [2.4.0] — 2026-08-18

🟥 **BREAKING (gate) ①**: the Axes 2–3 marker's **`standpoint:` and `thirdparty:` fields are now
validated by value**, not merely by presence (`validate_standpoint_leg` / `validate_thirdparty_leg`
in `templates/.git-hooks/pre-commit`). A marker carrying free prose where the closed enum is
required, a degrade value with **no substantive grounds on the same line**, or **more than one**
line of either field, now **blocks the commit**.
- **Remedy**: use the enum. `standpoint: tier1b(<harness>) — <what you read>` ·
  `standpoint: not-applicable — <what you checked to conclude no target exists>` ·
  `thirdparty: checked(<what prior art you searched>)`. The hook prints the accepted forms.
- **Why**: presence-only checking catches silence but not a **confident wrong answer** — measured on
  the marker corpus, 4 markers used the enum correctly while **2 wrote free prose about peer-session
  contact** and matched no enum member at all (the field-canon failure this repo already names:
  normalizing a harness term into a general concept).

🟥 **BREAKING (gate) ②**: **Axis 1 (`regression-guard.yml`) had never actually run** — an
instrument error was rendering **green**. It now runs, so a repo whose Axis 1 check was
"passing" may go **red on its first real execution**.
- **Remedy**: read the actual guard output; the failures it now reports were always there.
- **Why**: the sample was 5/5 instrument-errors-as-green. A check that cannot fail is not a check.

🟥 **BREAKING (gate) ③**: `scripts/selfcheck.sh` now executes **`test_target_freeze_lanes.sh`**
(28 lanes) as part of the standard run. A consumer whose `selfcheck` was green may see new output,
and a genuinely broken environment (no `shasum`/`sha256sum`) now surfaces there instead of silently.
- **Remedy**: the lanes are self-contained (`mktemp` fixtures, no network). A missing hash tool is a
  real finding, not a lane defect — the gate it anchors fails closed without one.
- **Why**: `lane-runner` flagged the suite as having **no runner** — *"a suite nothing executes is
  prose."* The author of the lanes had not wired them.

**Added**
- `scripts/target_freeze.sh` + `scripts/test_target_freeze_lanes.sh` — **audit target freeze**.
  Pin a target repo's content-addressed fingerprint before dispatching an audit; verify on return;
  `WRONG-TARGET` (rc 1) invalidates that round's verdict wholesale. Third mechanization attempt,
  deliberately routed **around** the two failures recorded in `steel-quench/SKILL.md` (a hook
  advisory that fired on 100% of markers; a `base-SHA + diff-line-count` fingerprint invariant under
  in-place edits and blind to untracked files).
  🟥 **Cross-family review found 3 fail-open paths while its lanes were 11/11 green** — `_sha`
  losing `shasum`'s rc through `| awk`, `git ls-files -o` failure swallowed by a pipeline, and a
  label-sanitizing collision that returned `MATCH` for a label **never pinned**. All reproduced by
  hand, all fixed, lanes 11 → 28.
- `④ promotion-criteria` section in the identity gate (its absence was itself the first finding).
- Incubator routing: `net-new` failure now routes to **`CURATED`** (hand the maker the prior-art
  list and the delta it does not cover) instead of `KILL`; judgment-shaped candidates route to
  `NOT-APPLICABLE`. KILL survives for measured precision-shortfall, hub-state dependence, and
  inability-to-run.

**Fixed**
- `relay_channel` registration-time checker had a **0-line call site** — the gate existed as 42KB
  of code that nothing invoked.
- `standpoint: §7` closed its `not-applicable` definition (`Q0` target-class resolution, which can
  return **more than one** target, each owing its own tier).
- `mate-agent-boundary` adapter: its **calibration pair was dead** — the peer entry point hardcodes
  its target and ignores `$1`, so the positive and negative arms were measuring **the same file**.
  The negative arm's green was not discrimination; the live target simply happened to be failing.
- `package.json files[]` omitted two scripts that shipped documentation instructs consumers to run
  (a phantom pointer inside a gate instruction).

### [2.3.0] — 2026-08-17

🟥 **BREAKING (gate) ①**: the capability effect-probe (`M6`) now watches **directory existence and
non-regular nodes**, not files only. A `.cap` declaring `writes: read-only` whose entry point
creates an **empty directory**, a **symlink**, or a **fifo/socket/device node** now returns
`VIOLATION` where it previously returned `✅ VERIFIED`. Registration of such a capability
**blocks**.
- **Remedy**: declare the real value (`write-local` / `write-remote`), or stop creating the node.
  The probe prints which surface changed.
- **Why**: `_snapshot()` used `find -type f`, so **empty directories were invisible** — git does not
  track them, so they are absent from the isolated-clone sandbox too. Measured with a 3-arm
  known-pair: write-file-to-new-path → 1, write-file-to-existing-dir → 1, **empty-dirs-only → 0**
  (the false green). A cross-family review then found the same class still open one layer down:
  `ln -sf /etc/passwd link` and `mkfifo pipe` **also passed** after the directory axis was added.
  Both are now caught; symlinks are compared **by target**, since existence alone makes
  `ln -sf other link` look like no change.
- ⚠️ **Named residual, unchanged**: metadata-only writes (`chmod`, xattr, hardlink topology) and
  empty directories **under `.git`** remain invisible. And the probe **still cannot discriminate an
  adapter-class capability** — its outside-watch is a temp canary plus `$HOME`, while an adapter by
  definition runs in the peer tree. That value stands on hand measurement, not on the probe.

🟥 **BREAKING (gate) ②**: writing `ⓓ=→thirdparty` in the Axes 2–3 marker now **requires a non-empty
`thirdparty:` line**. A marker with the pointer but no target **blocks the commit**.
- **Remedy**: the hook prints the accepted forms —
  `checked(<what was surveyed>)` · `none-found(<what was searched>)` · `UNKNOWN` · `not-applicable`.
- **Why**: a pointer at nothing is not a record. Same failure the `ⓑ=→standpoint` guard closed.

**Added**
- `adapter/qasp-web-rules` — a cluster node wrapping a peer harness's web selector-stability rule
  set. Enum `0=CLEAN 1=FINDINGS 2=ARGS 3=ENGINE_ERROR 10=HARNESS_ERROR 20=PEER_ABSENT`, calibration
  pair from **FH-owned fixtures** (offline, deterministic), `writes: write-local` established by
  cold-clone measurement. Registration bar M1–M6: **REGISTRABLE**.
  🟥 **Consumer 0** — declared and callable, nothing calls it yet. Do not round that to "wired".
  🟥 The declared enum is **wider than the peer's documented contract** (`0/1/3`): the underlying
  CLI uses `parser.error()`, argparse exits **2**, and the shell wrapper propagates it verbatim.
  The adapter declares the **real** contract, or an argument mistake renders as "the instrument broke".

**Fixed**
- The adapter's argument validation now runs **before** peer resolution. Previously the **same bad
  call returned different values on different machines** — `ARGS(2)` where the peer was installed,
  `HARNESS_ERROR(10)` where it was not — i.e. the check measured **what is installed on this box**
  rather than **how it was called**. `ARGS` is a statement about the call; `PEER_ABSENT` is a
  statement about the cluster; the two are independent facts.
- Capability entry points and their calibration fixtures are now in `files[]`. Consumers previously
  received the **declaration without the instrument** — a `.cap` that passes the registration bar
  and then returns `HARNESS_ERROR` inside the tarball.

**Note for consumers of the effect-probe**
If you hold `.cap` files, re-run the probe **before** upgrading: this release changes verdicts for
the three shapes above. A green result under 2.2.0 is not evidence under 2.3.0.

---

### [2.2.0] — 2026-08-17

🟥 **BREAKING (gate)**: chamber step 6 now reads `ACTUAL.md`, **not `BUDGET.md`**. An in-flight
chamber run whose actual cost was written into `BUDGET.md` will **block at step 6** until the value
moves to a new `ACTUAL.md` in the same workspace.
- **Remedy**: the runner prints the exact path when it blocks — move the `ACTUAL:` line to
  `tracks/_chamber/<slug>/ACTUAL.md`. `BUDGET.md` keeps `ESTIMATE:` only.
- **Why**: `BUDGET.md`'s pre-verdict hash IS the ordering witness (`ship_readiness_gate §② P1`), and
  step 6 was hard-blocking until that same file changed. So **every run that reached COMPLETE
  necessarily mutated a witnessed artifact** and `verify` returned `TAMPERED` — identity ②'s only
  promotion condition was unsatisfiable by construction, not by strictness. Measured on chamber run
  #11, the first run ever taken through step 7. Two roles (immutable witness / post-verdict
  calibration sink) had collided in one file; each was correct alone, so neither side's code showed
  the conflict.

**Added**
- `scripts/ko_tech_writer_calibrate.py` + `scripts/test_ko_tech_writer_lanes.sh` + two known-pair
  fixtures — the discrimination of `ko-tech-writer` Step 2 (five translationese classes) and
  Step 4-b (universal-claim candidates) is now **reproducible**: positive ≥1 / negative 0 per class,
  plus two META controls. Wired into `selfcheck.sh` and shipped in `files[]`.
  🟥 **What this does NOT prove**: "zero residue" in any real document. Discrimination and residue
  are different propositions; the suite prints that warning itself.
- Chamber lane suite **12 → 33 lanes**, including the **runner × witness seam** that no test covered
  (the runner's lanes excluded the witness by design; the witness self-test ran it standalone).

**Changed**
- `chamber_run.sh` now teaches the **two-commit discipline** where the actor reads it: gate hashes
  and the verdict hash must land in **separate commits** (and, for a squash-merge repo, **separate
  PRs**). Committing them together yields `UNORDERED` — the runner previously advised the opposite.
- `chamber_witness.sh do_record` skips a byte-identical re-record of the same
  `(run, artifact, sha)` triple. A **changed** artifact still appends — that is the tamper evidence.

**Fixed**
- `harness_terminal_correlation_and_recommendations.md` Appendix: Step 2 / Step 4 rows move from
  🟥 `UNCALIBRATED` to 🟡 **partially resolved**, with the reproduction command recorded. The
  original claims ("zero residue" in that document; Step 4's numeric extraction half) remain
  **unverified and are labelled as such**.

**Known residual (not closed)**
- Identity ② stays **RC**. No run has yet been `WITNESSED` on `main`; the two-PR prescription is
  reasoned from the verify logic, and its efficacy is provable only by the next EMIT run.
- `--delete-branch` still orphans ordering evidence — warned in prose, not blocked.
- Of Step 2's five "machine-detectable" classes, only two ship an actual grep in `SKILL.md`; the
  calibration surfaced that the doc over-claims. C4's pattern is a closed noun list with **low recall**.

### [2.1.0] — 2026-08-17

🟥 **BREAKING (gate)**: `crossfamily: declined` in an Axes 2-3 marker now requires grounds naming a
record path that **resolves on disk**. Bare `declined`, and `declined` justified by author judgment,
are **blocked at commit**.
- **Remedy**: cite where the operator decision lives — e.g.
  `crossfamily: declined — operator declined sidecars, per knowledge/shared/rules/operational_adaptation.md`
- **Or use the value that describes what actually happened**: if a panel was reachable and you chose
  not to recruit it, that is `DEGRADED_PANEL_UNUSED`, not `declined`.
- **Why**: `declined` was the only value in the enum with no grounds requirement, so an author
  judgment flowed into the nearest permissive token and passed clean. A cross-family review then
  broke the first (vocabulary-grep) fix three ways — self-validating on the value's own token,
  vacuous keyword passes, and over-blocking genuine declinations phrased in natural prose — so the
  check asserts a **resolvable record** rather than words. It proves a cited record EXISTS, not that
  it says what is claimed; that residual is the marker's own declared scope, stated in the code.

**Added**
- `standpoint:` gains **`tier1b`** (a STATIC read of a target repo — executed nothing) plus a
  decide-in-order procedure, after blind floor-tier sims graded pure cold-reads as `tier2` for three
  rounds, defeating three separate rewordings via the enum's own internal logic.
  🟥 **[RETRACTED 2026-08-17, noted here 2026-08-30]** — that sim result is withdrawn: the runs had
  `tool_uses: 0`, so the agents never opened a file and the grades measure nothing. The live re-run
  landed the **opposite** result at reps=1, below this repo's own bar — so neither direction is
  established. **The `tier1b` rung itself stands** on its own wording (a read that executed nothing
  is not `tier2`), not on this measurement. Canon: `CLAUDE.md` §Skeleton-Not-Muscle ·
  `field_verdict_crossfamily_gate.md:310`. The sentence above is kept rather than deleted so the
  citation stays traceable.
- steel-quench Wave 1's sixth angle (**gate-locality**) gains the output-template row it never had —
  a mandatory angle that was structurally unreportable. Gate-locality failing its own check.
- `verify-bidirectional` category 5 — **prescriptive doctrine statement**, the operator-correction
  shape that fell between its doubt-shaped triggers and its "simple correction, no review" exception.
- Sister Asset Protocol gains an **active-adoption** condition — all four prior conditions were
  passive discovery, so installing an external framework and running it against our own asset
  matched none of them.
- Resident doctrine: **Mechanization Boundary** (machinery at irreversible edges and channels;
  judgment left to evolution) · **Local Execution First** (CI is a backstop, never the discovery
  mechanism) · **Skeleton-not-Muscle** (a wiring change is done when the floor tier executes it) ·
  **Expedition** track · **this package's versioning policy** (major reserved for built-anew /
  identity-established / capability-class change — never for tightening an existing gate).

**Fixed**
- `fh-gate.sh` survives a missing or unreadable `package.json`; `selfcheck.sh` decides npm-surface
  applicability at the call site.
- `capability_registry_check.sh` M3 basename-token matching (a path containing "claude" was silently
  rejected) + a stdin channel for calibration arms.
- `subagent-tally-hook.json` root resolution is 3-tier, matching the convention the sibling
  `SessionStart` hook already used.

---

### [2.0.1] — 2026-08-16

- **feat(cadence)**: `harness-doctor` 30일 캐던스가 산문 제안에서 SessionStart 훅으로 승격 —
  초과 상태가 더 이상 침묵으로 렌더되지 않는다.
- **feat(portability)**: BSD/GNU·zsh/bash 패턴 denylist 린트를 pre-commit에 배선 —
  `degrade_direction_scan` 옆 셸 레이어 자매 레인, advisory(비차단).
- **fix(branch-claim)**: `branch_claim.sh show`가 live claim 수를 실제 동시편집 스레드 수처럼
  오독시키는 문제 — 헤더 주석 + 출력 자체에 경계선 명시.
- **fix(confidentiality)**: `.public-surface-patterns`(operator override) 부재 시 fail-open
  경고가 두 줄짜리 아쉬운 존재였던 것을 놓칠 수 없는 배너로 — 방향(PASS)은 그대로, 가시성만.
- **fix(fh-gate)**: `package.json` 부재 시 `set -euo pipefail` 아래서 즉사하던 결함 수리 —
  known-pair 확정(수정본 rc=12 / package.json 있으면 rc=12 / HEAD 사본 rc=1).
- **feat(cluster)**: 정체성 ① 하네스 클러스터 🔵→🟢 — 기준을 dominance에서 재정의된 ⓐⓑⓒ로
  교체(운영자 결정). 크로스하네스 어댑터 + `relay_channel.sh --cap-args` 노드별 인자 채널.
  잔여 명시: (d) 등록 바가 선언의 진위를 검증하지 못하는 구조는 안 닫힘 — 별도 항목 추적.
- **docs(canon)**: 6축 검증 정본(§1-a-2) 표기가 파일 내 두 자리에서 어긋나 있던 것 동기화.

### [2.0.0] — 2026-08-16

**BREAKING — M6 로 인해 종전 통과하던 capability 등록이 거부될 수 있다. 그리고 그 M6 는 1.4.99 에서 출하되지 않았다.**

- 🔴 **BREAKING: `capability_registry_check.sh` 에 M6(선언 진위 관측)가 실제로 도달한다.**
  M1–M5 를 전부 통과하던 capfile 이 `writes:` 선언과 실제 부작용이 다르면 이제 **REJECTED** 된다.
  major 인 이유는 이것 하나다 — 소비자의 초록이 빨강이 될 수 있다. `^1.4.x` 범위가 이 변경을 자동
  수용하지 않도록 minor 가 아니라 major 로 낸다. 🟥 **M6 를 opt-in 으로 낮추는 선택지는 거부했다**:
  비가역 표면(등록 → 이후 자동 호출)의 fail-closed 축을 끌 수 있게 만들면 그건 floor 가 아니다.
- 🔴 **fix: `scripts/capability_effect_probe.sh` 가 `files[]` 에 없어 출하되지 않았다.**
  M6 를 배선한 커밋(`a48e644`)이 그 M6 가 호출하는 프로브를 출하 목록에 넣지 않았다. 실측 결과
  1.4.99 tarball 의 `capability_registry_check.sh` 에는 **M6 가 0회** 등장한다 — 소비자는 깨진 M6 가
  아니라 **M6 자체를 못 받았다**(출하본이 main 보다 뒤처져 있었다). 고치지 않고 재출하했다면 그때
  프로브 부재 → fail-closed → **모든 등록 거부**가 됐다.
- **feat: 형제 의존 출하 검사** — `test_capability_entrypoint_shipping.sh` 가 세 번째 방향을 얻었다.
  출하되는 셸 스크립트가 `${0%/*}/x.sh` 형태로 부르는 **형제 파일**도 `files[]` 에 있어야 한다.
  기존 두 방향은 `*_capability.sh` **진입점 규약**에만 걸려 있어 이번 결함에 구조적으로 눈이 멀었고,
  `package_coverage_check.sh` 는 참조 정규식이 `scripts/` 로 **시작하는 리터럴**만 봐서 런타임에
  조립되는 경로를 볼 수 없다. 이 클래스의 4번째 발생이라 앞단에 기계로 세웠다.
- **fix: script-dir 해석이 symlink 를 통과한다** — `${0%/*}` 는 심링크 경유 호출에서 링크의
  디렉토리를 가리켜 M6 가 «프로브 부재» 로 fail-closed 했다(있는데 없다고 말한다). `BASH_SOURCE` +
  symlink 해소로 교체.
- **feat: publish 신선도 게이트** — `prepublishOnly` 가 «출하 트리가 커밋된 main 인가» 를 본다.
  이번 사고와 2026-08-13 의 «남의 미커밋 초안 출하» 가 같은 표면의 두 발생이다.
- **fix: `sync-to-be.sh` 락 경합 경로가 rc=64 로 죽었다** — `log()` 가 호출부보다 아래에 정의돼
  macOS `/usr/bin/log` 로 떨어졌고, `set -euo pipefail` 이 의도한 `exit 0` 도착 전에 스크립트를
  죽였다. 경합 경로는 **경합할 때만** 실행되므로 병렬 세션 둘이 붙기 전까지 출하된 채로 있었다.

### [1.4.99] — 2026-08-15

**fix: 검출기가 «호출부 0» 을 «10/10 초록» 으로 보고하고 있었다 — 그리고 이 릴리스는 #388 의 첫 출하이기도 하다**

- 🔴 **`lane_runner_check.sh` 가 거짓 초록을 생산했다.** 이 도구의 존재 이유가 «호출자 없는 레인
  찾기» 인데, `has_selftest_runner()` 가 subject **자기 파일**을 `runners` 에 포함하고
  `selftest_dispatched()` 가 주석줄을 안 걸렀다. 그래서 `directional_diff_gate.sh` 가 **자기 usage
  주석**(`#   bash scripts/directional_diff_gate.sh --self-test`)을 호출부로 오독당해, 실제 호출부가
  **0개**인데 리포트는 `self-test: 10/10 wired` 를 찍었다. 같은 파일의 `has_runner()` /
  `runner_dispatches()` 는 그 두 가드를 **이미** 갖고 있었다 — 몰라서가 아니라 **한 술어에만
  적용**돼 있었다. 검출기 수리와 그 부채의 실제 배선을 **한 커밋에** 실었다(따로 실으면 한쪽은
  «새로 보이는데 여전히 안 도는 부채», 다른 쪽은 «거짓으로 평평한 카운트» 가 된다).
  🟥 **참값은 6일 전부터 기록돼 있었다** — 2026-08-09 핸드오프가 컨트롤까지 붙여 «호출자 0» 을 재고
  *"오신뢰를 하나 더한 상태"* 라고 진단해 뒀는데, 그 6일 동안 검출기는 10/10 을 보고했고 이 건이
  닫힌 경로는 그 문서가 아니라 **검출기 자신의 오탐을 쫓던 세션**이다.
- **`selfcheck.sh` 의 판정은 종료코드만으로 하지 않는다.** 새 `directional_diff_gate --self-test`
  블록은 **종결 판정줄을 통째로**(`^✅ calibration passed (N pairs)$`) 요구하고 **N > 0** 을 강제한다.
  cross-family 라운드가 준 구체 입력: 그 subject 는 *실패* 수가 0이면 **레인 수와 무관하게** 통과줄을
  찍으므로, 레인을 전부 지우면 `calibration passed (0 pairs)` + `exit 0` 이 나온다 — **삭제가 조용한
  PASS 로 렌더**된다. 부분문자열 매치였다면 usage 배너도 게이트를 만족시켰다. `rc=124`(timeout kill)는
  «레인 실패» 가 아니라 **HARNESS ERROR** 로 라우팅한다.
- **회귀 앵커 7개 신설** — `test_lane_runner_lanes.sh` 14→17, `test_selfcheck_state_lanes.sh` 44→48.
  L16 이 특히 load-bearing 하다: 같은 세션의 적대검증이 **처음 넣은 자기제외 가드에 앵커가 없음**을
  지목했고(레인 둘 다 픽스처의 자기참조를 `#` 주석으로 써서, 가드를 되돌려도 16/16 초록이었다),
  비-주석 픽스처를 넣고서야 «가드 있으면 17/17 · 없으면 정확히 L16 만 적색» 이 됐다.
- **문서: README 가 정본 이전 프레이밍을 싣고 있었다.** `① Assemble / ② Forge / ③ Sidecar /
  ④ Self-evolving loop` 는 2026-08-09 정식화 **이전** 판으로, 5대 정체성과 절반 겹치면서 **⑤ 증폭자와
  ② 인큐베이터가 통째로 빠져** 있었다. 3층 정본(5정체성 → 4엔진 → 3단 공정 + 4축 검증 + standpoint)
  으로 교체하고 **번역 3종(ko/zh/ja)까지 같은 릴리스에서** 맞췄다. 등급표는 복제하지 않는다 —
  `ship_readiness_gate.md` 가 유일 정본이고, 이 페이지는 4개 언어라 복제하면 사본이 4개가 된다.
- **수치 청소(전부 재측정)**: 로스터가 스킬 37/40 · 에이전트 4/8 만 열거하던 것 → 40/40 · 8/8 ·
  `docs/OUTPUT_EVIDENCE.md` 스킬 33→40 · 규칙 6→1(삭제가 아니라 `knowledge/shared/rules/` 로 이전) ·
  지식 23→57 · 「12일차 · 커밋 224 · PR 66」→ **81일 · 768 · 372**, 그리고 **측정 날짜를 박았다** —
  이 표가 두 달간 현재처럼 읽힌 원인은 숫자가 아니라 «언제 쟀는지 안 적힌 것» 이었다.
  그 문서의 재현 recipe 는 SKILL.md 본문에서 "deprecated"/"redirect stub" 을 grep 해 **살아있는 스킬
  2개**(`phantom-quench` · `hub-cc-pr-reviewer`)를 stub 으로 오분류하고 38 을 뱉고 있었다 — 본문 grep 은
  «내가 stub 이다» 와 «나는 stub 을 검출한다» 를 구분하지 못한다. 교체했다.
- 🟥 **이 릴리스는 #388 의 첫 출하이기도 하다.** `v1.4.98` 태그가 `#387` 에서 잘렸고 `#388`
  (consent-gated auto fast-forward)은 그 뒤에 머지돼 **레지스트리에 한 번도 나간 적이 없다.**
  실측 대조: 출하된 1.4.98 tarball 의 `scripts/fh_node_check.sh` 는 **243줄**로 consent 게이트 arm 이
  통째로 없고, main 은 **282줄**이다. 1.4.98 항목이 «버전을 안 올려 런타임에 도달 못 한 규칙» 을
  기록했는데 **같은 얼굴이 태그 절단 지점에서 재발**했다. 다만 이번엔 계기가 잡았다 —
  `session_close_check.sh` ④-b 가 «마지막 태그 이후 출하자산 변경» 을 발화했고, 이번엔 그 출력을
  표시필터로 자르지 않았다.
- **공개면 정리**: `README.zh.md` 가 마지막 두 줄에 `</content>` `</invoke>` 도구 잔재 태그를
  **공개 상태로** 싣고 있었다(이전 커밋부터). 제거.

🟥 **출하 직전 보안 패스가 이 릴리스를 한 번 막았고, 그래서 이 항목이 더 있다.** `npm publish` 전
게이트로 돌린 코드 보안 리뷰가 **BLOCK** 을 냈다 — `scripts/fh_node_check.sh` 의 consent 게이트가
**클래스를 조인하지 않았다.** 두 조건이 각각 이랬다: ① `consent_registry_check.sh` 를 인자 없이 돌린
rc=0 — 그건 «레지스트리와 grant 들이 well-formed 하고 floor join 이 성립» 이라는 **파일 전체 속성**이라
**무관한 클래스 하나만 유효하게 승인돼 있어도 0** 이 난다 ② UAP **파일 전체**에 대한 raw grep 이라
`granted` 와 `revoked` 를 구분하지 못하고, 히트가 기계 판독 영역인 frontmatter 안인지 산문 문단인지도
보지 않는다. **컨트롤 동반 재현**: 무관한 클래스 1건 유효 승인 + 대상 클래스는 산문에
`  repo-freshness-autopull: 안 쓰기로 했다` 한 줄 → 두 조건 통과 → **자동 fast-forward 실행**, 그리고
배너는 운영자에게 *"standing consent"* 가 있다고 말한다. 망가진 쪽이 하필 **철회 경로**였고, 그건
`absent ≠ granted` floor 가 지키려던 바로 그 자리다.
- **수리**: `consent_registry_check.sh --require-class NAME` 신설 — 그 클래스가 **활성·등록·미만료
  grant 로 전 항목을 통과했을 때만 0**, 아니면 3(=계속 물어라). 파일 전체 위반은 여전히 1 이 이긴다
  («판정 불가 == 불허»는 그 스크립트 자신의 규칙이다). 조인 대상은 `validated`(per-grant 검사 **전에**
  증가하는 카운터)가 아니라 **모든 검사를 통과한 이름 집합**이다. 플래그를 안 주면 동작은 종전과 동일.
- **없던 컨트롤을 채웠다** — `lane10-f WRONG-CLASS`. 기존 거부 arm 셋(c/d/e)은 전부 **파일 전체 판정을
  깨는 방식**으로 거부를 만들어서(grant 블록 삭제 · 리스 과거화 · 발산), **클래스 조인 축을 하나도
  건드리지 않았다.** 새 arm 은 «다른 클래스는 유효 승인 + 이 클래스는 산문에만» 상태에서 거부되는지를
  보고, **동시에 「그 순간 파일 전체 검사가 여전히 0인지」를 같이 단언**한다 — 그 두 번째 단언이 없으면
  lane10-c 와 같은 이유로 통과해 축이 또 안 돌아간다.
  🟥 그 레인도 **처음엔 장식이었다**: 되돌림 프로브를 돌리니 수리를 되돌려도 초록이었다(앞 arm 이 픽스처를
  발산 상태로 남겨 consent 와 무관하게 ff 가 거부됐다). 전제조건을 리셋·단언하도록 고쳤고, 그 리셋이
  **tracked UAP 편집을 되돌린다**는 두 번째 함정도 순서를 뒤집어 닫았다. 최종: 수리 있으면 24/24,
  되돌리면 **정확히 lane10-f 만** 적색.
- **그 수리 자체도 cross-family 가 4건 깎았다** — 전부 **fail-open** 이었다: ⓐ `--require-class '   '`
  (공백만)이 bash 의 `-z` 를 통과한 뒤 python 이 strip 해서 빈 문자열이 되어 **좁히기가 조용히 꺼졌다**
  ⓑ 플래그를 경로 **뒤에** 쓰면 무시되고 옛 파일 전체 판정이 나왔다 ⓒ 미지 옵션이 경로로 삼켜졌다
  ⓓ 클래스 거부인데 요약줄은 `PASS` 를 찍어 **판정과 모순**했다(이 파일 자신이 「요약이 판정과 모순되면
  거짓 초록」이라고 적어 둔 규칙). 넷 다 fail-closed 로 닫고 레인 10개를 붙였다(88 → 98).
- **라운드 3 이 또 두 건을 깎았고 하나는 내가 만든 A급이었다** — 첫 수리가 `tr -d '[:space:]'` 로
  이름의 **모든 공백을 삭제**해서 `--require-class 'repo-freshness-auto pull'` 이 실제 클래스로 접혀
  **다른 이름을 물었는데 다른 클래스의 판정을 받았다**(신원 붕괴). 지금은 **트림만** 하고 내부 공백이
  남으면 **고쳐주지 않고 거부**한다 — 신원을 조용히 수선하는 것이 바로 잘못된 클래스가 승인되는 경로다.
  같은 라운드가 인자 재조립도 깎았다: 개행 구분 문자열 방식이 **argv 보존이 아니라** 개행 포함 경로를
  쪼개고 빈 위치인자를 드롭해 **UAP 를 레지스트리 자리로 승격**시켰다 → bash 배열로 교체. 레인 +4(98 → 102).
- **라운드 4 = 새 S/A 0** (수렴). 남은 B 1건은 **명시 잔여로 소스에 적었다**: 영-폭 결합자 같은 보이지
  않는 문자가 클래스 이름으로 허용된다. 같은 라운드 컨트롤이 **거짓 조인은 없음**을 보였고(`ok` vs
  `o<ZWJ>k` → 3, NFC/NFD 불일치 → 3), 악용에는 레지스트리와 UAP **둘 다** 쓰기 권한이 필요한데 그건
  동의의 원천 자체라 권한 상승이 아니다. 올바른 수리는 NFC 정규화 + format/control 문자 거부이지
  비-ASCII 일괄 거부가 아니다(이 하네스는 언어 중립이고 한글 클래스명은 정당하다) — 릴리스 중에 넣을
  줄이 아니라 자기 known-pair 를 갖는 설계 결정이다.
- **머지 시간 바운드는 넣었다가 뺐다** — cross-family 실측이 그 워치독이 **git 을 안 묶는다**를 보였다
  (`perl alarm 2` 로 감싼 ff 머지가 느린 smudge 필터 앞에서 **7.9초 걸리고 rc=0**). 안 묶는 장치를
  「바운드」라는 이름으로 남기면 이 릴리스가 고치려는 거짓 초록을 내가 다시 만드는 것이라 제거했다.
  🟥 **파급이 더 있다**: 같은 워치독이 그 위 **fetch** 도 감싸고 있고 그건 이 변경 이전부터다 —
  즉 fetch 가 실제로 묶이는지는 이제 **가정이 아니라 UNVERIFIED** 다. 소스에 잔여로 적었다.
- **머지에 자기 예산을 줬다**(`FH_NODE_GIT_MERGE_DEADLINE`, 기본 5s). fetch 는 워치독이 있는데 머지는
  없어서, fetch 가 예산 8s 를 다 쓰면 10s 훅 예산 안에서 큰 fast-forward 가 워킹트리 갱신 도중 죽을 수
  있었다. **실소요는 안 쟀다 — 바운드지 초과했다는 주장이 아니다.**

**남은 잔여(명시)**: 주석 필터는 줄-접두 전용이라 heredoc/문자열 안의 디스패치는 여전히 계수된다 ·
subject **발견** 쪽은 아직 주석을 읽는다(«언급 ≠ 선언» 이 runner 쪽에만 강제된다) ·
`selfcheck.sh` 의 인접 두 루프는 `rc=124` 를 라우팅하지 않는다(하나는 무음 실패, 다른 하나는
«dispatcher missing?» 이라는 확신에 찬 오진) — Added-Scope Gate 로 분리해 신호로 이월.

### [1.4.98] — 2026-08-15

**fix: 1.4.97 이후 쌓인 출하면 36파일을 실제로 배포한다 — 특히 «있는데 실행에 도달 못 하던» 검증 축 하나**

- 🔴 **이 릴리스의 존재 이유 자체가 결함 하나다.** `auto-decorrelation` 에 **Step 6.5 — Standpoint
  axis**(2026-08-14 신설, `crossfamily` 와 직교하는 두 번째 탈상관 축)를 커밋했는데 **버전을 안
  올렸다.** 플러그인 캐시는 `plugin.json` 버전으로 키잉되므로(`~/.claude/plugins/cache/<mk>/<plugin>/<version>/`),
  버전이 그대로면 캐시가 무효화되지 않는다 — 즉 **레포에는 있고 어떤 런타임에도 없는 규칙**이 하루
  넘게 존재했다. 실측(2026-08-15): 설치본 `auto-decorrelation/SKILL.md` 에 `standpoint` **0회** ·
  `Step 6.5` **0회**, 레포본에는 263~291행에 전문. 나머지 34개 스킬은 드리프트 0 — 정확히 이 한
  파일만 도달 실패했고, 하필 그게 그날 실제로 안 걸린 기능이었다.
  **일반형: 스킬을 고치고 버전을 안 올리면 저자 머신을 포함한 모든 런타임에서 그 수정은 존재하지
  않는다.** `built_but_not_wired` 의 배포채널 판본이고, 게이트가 «행위자가 읽는 곳»에 있어야 한다는
  gate-locality 원칙이 *배포 지연*이라는 다른 메커니즘으로 재발한 것이다.
  **기존 검사기는 정상 작동했다** — `session_close_check.sh` ④-b 가 「마지막 태그 이후 출하자산
  변경 → 재출하 제안」을 정확히 발화하고 있었다. 놓친 지점은 검사기가 아니라 **그 출력을 표시필터로
  잘라 읽은 것**(`| tail -15`)이었다. 새 기계장치를 짓지 않고 기존 절차를 실행하는 것이 이 릴리스다.

- **Standpoint 축 신설** (PR #370 · #371 · #378) — 계열(family) 다양성은 *리뷰어의 오류분포*를
  탈상관시키지만 *리뷰가 대조되는 ground truth* 는 탈상관시키지 않는다. 공유 본체(shared-body)
  변경에서 «누구의 레포를 기준으로 검증했는가」를 폐쇄 enum 으로 기록한다
  (`tier1` · `tier2(<대상>)` · `tier2b(<대상>)` · `tier3(<대상>)` · `not-applicable` +
  could-not/did-not/did-not-look 3분 degrade). 실행 시점은 **첫 push 이전, 위험판정 분기 없이**.
  정본 = `knowledge/shared/harness-core/field_verdict_crossfamily_gate.md §7`.
  ⚠️ 정직한 현 상태: 이 필드는 **산문 전용**이다 — pre-commit 훅에 `standpoint` 매치 0건,
  픽스처 스위트 없음(`crossfamily` 는 21건 + 픽스처로 하드 차단). 첫 거짓값이 기록되면 기계화한다.

- **컴패니언 스토어 노드↔노드 스코핑** (PR #368 · #372) — 같은 머신에서 두 하네스가 컴패니언
  스토어를 공유할 때 서로의 manifest/memory-index 를 되읽던 결함. `fh_hub_identity.sh` 신설로
  세 호출부의 네임스페이스 판단을 단일 소스로 통일.
- **레인 배선** (PR #369 · #374) — `test_field_canon` · `test_stale_clone_guard` 재배선(DEBT 2→0),
  자기-재진술 렌즈 + 임베디드 `--self-test` 디스패처 탐지 신설.
- **SessionStart 노드 플로어에 origin-behind 탐지** (PR #376) · **frontier-digest 무인
  파이프라인** (PR #377) · **positioning roadmap 문서** (PR #379).
- **Homebrew tap 출하** (PR #380 · #383) — `brew install forge-harness`(npm 패키지와 100% parity).
  Homebrew Core 제출은 채택 기준(star 75 / fork 30 / watcher 30, 자기제출 ×3) 미달로 **보류**,
  재개조건 ~50+ star 로 명시 기록.
- **ko-tech-writer 수리** (PR #373) — render-artifact 스코프 · 전칭단정 스캔 · 한글 `\b` 정규식 트랩.

---

### [1.4.97] — 2026-08-13

**fix: 죽어 있던 게이트 캘리브레이션 배선 · 참조를 「선언」이 아니라 「실제 tarball」과 대조**

- **아무 데서도 실행되지 않던 레인 스위트를 배선했다** (PR #360). 실측: `scripts/` 의 43개 스위트
  중 12개가 selfcheck·git 훅·CI 어디서도 안 돌았고, **그중 9개는 이 패키지에 실린다** — 소비자가
  받아 놓고 아무것도 부르지 않던 테스트 9종이다. 가장 아픈 둘은 **커밋을 하드 차단하는 게이트의
  캘리브레이션**이었다(`test_marker_crossfamily_lanes.sh` · `test_marker_floor_lanes.sh`).
  진척 지표 **DEBT 12 → 2**. 남은 2건은 「돌면 진다, 사유는 머신 전제」로 사유가 측정돼 있다.
- **vendored git 트리에서의 거짓 FAIL 을 닫았다** — 세 스위트가 `git rev-parse --show-toplevel`
  로 루트를 잡아, 설치 후 `git init` 한 트리나 node_modules 를 커밋하는 모노레포에서 **바깥 레포**
  를 보고 HARNESS-ERROR 를 냈다. 스크립트 상대경로로 수리.
- **`package_coverage_check.sh --vs-tarball`** (PR #361) — 참조 대조의 오라클을 `package.json`
  `files[]`(**선언**)에서 `npm pack --dry-run --json`(**실제 출하 파일셋**)으로 바꾸는 모드.
  npm 부재·비영 종료·파싱 실패 시 **fail-closed**(rc=2 UNMEASURED, 약한 오라클로 폴백하지 않는다).
  `prepublishOnly` 에 배선됐다.
- **참조 추출기가 `.json` 을 못 보고 있었다** — 정규식 교대가 leftmost-first 라 `.js` 가 `.json`
  안에서 먼저 물렸고, 모든 JSON 참조가 존재하지 않는 경로로 잘려 조용히 버려졌다. 수리 후 즉시
  드러난 것 하나가 **소비자-대면 결함**이다: `templates/goal-quench-hook-setup.md` 가
  `cp templates/goal-quench-settings-merged.json .claude/settings.json` 을 지시하는데 **그 JSON 이
  패키지에 없었다.** 이제 실린다.
- **`selfcheck.sh` 의 timeout 가드가 한 번도 설치된 적이 없었다** — `local` 이 함수 밖에 있어
  bash 가 대입을 거부했고, 매 실행 stderr 로 자기 실패를 알렸으나 아무도 읽지 않았다. 수리.

### [1.4.96] — 2026-08-12

**fix: 전수 재출하 캠페인 — 「돌았다고 보고하는데 안 도는」 계기들 · 선언이 무효였던 에이전트**

스킬 40종 + 에이전트 8종 전수 적대검토 후 수리(PR #348 · #349). 지배 결함은 하나의 얼굴이었다 —
**계기가 대상에 안 닿는데 출력은 무결**.

- **`quench-challenger` 의 frontmatter 가 깨져 선언이 무효였다.** 비인용 멀티라인 `description`
  안의 `user:`/`assistant:` 줄이 새 YAML 키로 파싱돼 그 아래 `tools: Read, Grep, Glob` 과
  `model: opus`(HARD FLOOR) 를 **둘 다 무효화**했다. 읽기전용으로 선언된 적대 에이전트가 전체
  도구로 돌고 있었다. `description` 을 한 줄 인용으로, 예시는 본문으로.
- **`scripts/validate_yaml.sh`** — 스캔 대상에 **에이전트 8종 편입**(종전 SKILL.md 만). 양 surface
  중 하나라도 0건이면 `INSTRUMENT ERROR`(exit 3) — 스캔 0을 통과로 렌더하지 않는다. **신규 출하**.
- **`scripts/degrade_direction_scan.sh`** — **마크다운 ```bash 펜스 추출**. FH 가 실제로 실행하는
  bash 는 대부분 SKILL.md 펜스 안에 사는데 스캐너가 `.py`/`.sh` 만 봤다. 그림자 파일이 **원본
  줄번호를 보존**해 findings 가 `SKILL.md (```bash fence):202` 로 나온다. 펜스 없는 md 는 종전대로
  `UNSCANNABLE`(미측정을 커버리지로 바꾸지 않는다).
- **인용 무결성 2건 정정**(원문 직독) — arXiv 2605.00914 의 32.3pp 는 **다수결 oracle gap** 이지
  「자기평가 시 성능저하」가 아니고(논문 결론은 *isolated self-correction prevails*), arXiv
  2603.15255(SAGE)는 **co-evolve** 라 「Critic 격리」 근거가 될 수 없다. `harvest-loop` 의 같은
  오귀속도 동시 수리.
- **`salience-splitter`** — 4축 게이트가 이름으로 지목한 의무(«split 마다 목적지가 게이트 안인지
  재질문») 를 본문에 배선 · 컷 판정 「머릿속으로」를 **레이어별 측정 2분기**로(상주=ablation
  하네스 / SKILL.md=콜드스타트 sim) · 포인터↔헤더 대조를 실행 가능한 형태로(오탐 100% 였다) ·
  orphan 스캔을 `^## §` → `^## ` 로(실물 헤더 139 중 97만 보던 30% 사각).
- **죽은 명령·경로 정리** — `claude mcp search`(부재) · `codex list-agents`(부재) ·
  `marketplace add` 인자 · `GoogleWebSearch`(존재하지 않는 도구명) · `frontier-digest` 저장 경로가
  카덴스 글롭과 어긋나 **7일 카덴스에 영원히 안 잡히던** 것.
- **거짓 PASS 계기들** — `harness-doctor` E7/E3/Step-11(`grep -c || echo 0` 일가가 음성 arm 을
  통과로 렌더) · `install-doctor` 의 `except: pass`(깨진 MCP 설정이 「위험 없음」과 구별 불가) ·
  `asset-placement-gate`(죽은 스캔과 진짜 무충돌이 둘 다 count=0) · `auto-decorrelation`(zsh 에서
  다중 사이드카가 **무음 탈락** → single-family degrade).
- **`AGENTS.md`** — 도구 표 누락 3종(beginner·main-player·expert) 보강 + frontmatter YAML 유효성
  규율(비-CC 파서에서는 깨진 줄 아래 키가 전부 드롭된다). 문서↔파일 전수 대조 불일치 0.


### [1.4.86] — 2026-08-03

**fix: 격리를 자칭하던 어블레이션 절차 + ambig 게이트 앵커 + 밀린 출하 자산 반영**

- `scripts/probe_scope_check.sh` — 어블레이션 절차 정본을 교체했다. 서브에이전트에는 프로젝트
  CLAUDE.md 가 **시스템 프롬프트로 주입**되므로 "다른 파일 읽기 금지"는 블라인드 arm 을 만들지
  못한다(파일 0개·툴 0회 컨트롤이 잘린 절을 verbatim 재현하며 출처를 자백). 헤더는 이제
  **"이 절차는 아직 검증되지 않았다"**로 시작한다 — 적대 검증이 두 번째 누출 채널(`claude -p`
  가 Bash/Read/Glob 을 쥐고 있어 arm 이 진짜 CLAUDE.md 를 찾아 인용)을 실측했고, 툴 차단 처방은
  known-pair 가 없다(`--tools ''` 는 양성 컨트롤 실패 = 전 구간 거짓 KEEP). 기존 판정은
  UNCALIBRATED, 오늘 판정 2건은 PROVISIONAL, CUT 후보는 **DO NOT CUT**.
- 같은 파일 — control B 의 `ambig` 항을 **control C**(픽스처 코퍼스 자기 재호출)로 앵커. 실 코퍼스는
  건드리지 않는다. 게이트 항을 되돌리면 arm 이 빨개지는 것까지 검증.
- 같은 파일 — 적대 검증이 잡은 자기결함 5건 봉합: env 킬스위치(`PROBE_SCOPE_FIXTURE` export 시
  픽스처를 실 코퍼스 대신 검사하고 control C 를 무음으로 끄고도 초록 + exit 0) → argv 플래그로
  교체 · 타입 없는 exit 3 을 증거로 받던 control C → 자식의 `ambiguous-basename` 카운트 동반 요구 ·
  따옴표 불안전한 RETURN trap · mktemp 실패가 exit 3 으로 대상 코드를 무고하던 것 → exit 1 ·
  새 옵션 파서가 `--self-test` 를 거부해 `selfcheck.sh` 를 깨뜨리던 자초 회귀.
- `knowledge/shared/learnings/subagent_invocations_log.yaml` — 호출 로그 2건. 그중 하나가
  전날 엔트리를 `rejected` 로 뒤집는다(그 엔트리의 mode 줄 "all file access denied except the one
  arm file" 이 성립하지 않는다).
- 밀려 있던 출하 자산 반영(#239, 어제): `scripts/selfcheck.sh` · `scripts/package_coverage_check.sh` ·
  `templates/.git-hooks/pre-push` — 태그가 자기 버전을 가리키는지 검사하는 가드.


### [1.4.1] — 2026-06-08

**docs: repo-root declutter + pre-commit gate hardening**

- Moved `ETHOS.md`, `WHY.md`, `OUTPUT_EVIDENCE.md`, `CONTRIBUTING.md` into `docs/` (root
  declutter; `LICENSE`/`CITATION.cff`/`AGENTS.md` kept at root for GitHub/Codex/npm reasons).
  npm `files[]` updated so the package still ships `docs/CONTRIBUTING.md`; README links repointed.
- Hardened the 4-axis pre-commit hook (`templates/.git-hooks/pre-commit`): `diff_is_substantive`
  is now rename-aware with a source-scope discriminator — a pure rename *within* the gated
  namespace no longer false-positives, while content `git mv`'d *into* the namespace from outside
  is scanned in full (closes a rename-into-scope review-skip found by an isolated steel-quench
  challenger). Fails closed on git error; matches indented fences. Not shipped to npm (templates/).
- `docs/OUTPUT_EVIDENCE.md` agent count 5 → 8 (PR #77 agents), surfaced by phantom-quench.

### [1.4.0] — 2026-06-07

**feat: user-mastery spectrum persona agents — sim-conductor shells elevated to frontier-grade agents**

Replaced sim-conductor's thin built-in persona palette (one-line role directives) with a coherent
user-mastery spectrum of shipped, reusable, isolated-dispatchable agents — re-derived to challenger
grade (embedded methodology + Done-When), not name-copied from the field deep-insight `user` group.

- New agents (`plugins/fh-meta/agents/` + `.codex/agents/` mirrors):
  - `beginner` (←Newcomer) — first-contact cold-read; friction taxonomy; reasoning-type
  - `main-player` (←Power-user) — engaged user, intelligently scopes Light/Midcore/Heavy (Heavy = classic power-user); reasoning-type
  - `expert` (←Domain-expert) — web-grounded domain accuracy + SOTA currency, citation-enforced; data-type (WebSearch/WebFetch)
- `challenger` U1 expanded to absorb the standalone skeptic "why not just X?" lens (web-grounded external-alternative search). Skeptic removed as a separate persona.
- sim-conductor palette → shipped-agent index (sourced installed-first); provenance note clarified ("renamed" = pattern→parallax, not personas; lineage acknowledged, nothing carried as a shell).
- Cross-skill references realigned: deliberation, steel-quench multi-team, apex-review, agent-composer, return_path_gate.
- `challenger` relocated `.claude/agents/` → `plugins/fh-meta/agents/` so the full spectrum (beginner · main-player · expert · challenger) ships and registers from the plugin (plugin-only installs no longer reference an unbundled adversary). Registry synced: AGENTS.md + `.claude/registry/agent_cards.json` now list all 8 agents; `package.json` files entry de-duplicated (covered by `plugins/fh-meta/agents`).
- Rationale: bias-isolation operationalization — context-separated diverse personas make the "outside-the-author reads cold" assumption executable (see `tracks/_meta/fh_signal_2026-06-07`).

Also in 1.4.0 (shipped together):
- **install-wizard** — fixed defects surfaced by the spectrum runtime review (verified against source): broken weekly-audit cadence (CronCreate session-death vs weekly promise + allowed-tools gap → session-start/zshrc detection); 4-axis gate auto-install → OPT-IN double-confirm + scope; deep-insight reframed Optional (spectrum ships, so no longer required); reproducible score formula; CC_HUB_DIR documented; metrics relabeled illustrative; prompt-injection scan widened; streamlit pattern-pack generalized.
- **Model guidance** — README + onboarding default switched `/model opusplan` → `/model opus` (opusplan engaged Opus 0/10 in a measured run; explicit opus 22/22); quality-gate hero line added; banner updated (Path A). CLAUDE.md autonomous-initiative layer gained `goal-quench` + `deep-clarify` rows, and the session-close chain gained an npm-republish freshness step.

---

### [1.1.4] — 2026-05-26

**feat: Verifiable + Evolution maturity upgrade — scoring formula defined + execution flow updated**

Pre-quench triple layer (meta-devil · devil-advocate · newcomer) + synthesizer output applied.
Achieved verifiable 75%→85%, evolution 60%→80% by changing execution flow instead of adding assets.

- `knowledge/shared/harness-core/skill_quality_rubric.md` added: verifiable · evolution axis scoring formula (numeric claims without formula = cold audit self-declaration violation)
- harvest-loop Step 3.75 expanded: pattern spec for connecting Critic isolation judgment after core 5 skills execution
- harvest-loop Step 6-b expanded: pmh_signal grep → skill_usage.md Leaderboard automatic aggregation integration (replaces manual estimation)
- Core 5 skills Done When strengthened: external verification path (Critic link) added for harness-doctor · verify-bidirectional · hub-cc-pr-reviewer · context-doctor · sim-conductor
- Deprecated: Verification Criteria new section (merged into Done When), EVOLUTION.md on hold, usage_notes field on hold

---

### [1.1.3] — 2026-05-26

**feat: Harness Evolution Cadence — harvest-loop Step 6-b added**

DemoEvolve strategy (arxiv 2605.24539) implementation: agent capability adjustment by updating escalate_when parameters only, without model retraining.

- harvest-loop Step 6-b added: 4-week cycle complexity_routing condition validity check
- Auto-proposal when 2+ pmh_signals accumulated, outputs removal/addition candidates before user approval gate
- Rationale: frontier-digest 2026-05-26 pmh_signal (DemoEvolve strategy application candidate)

---

### [1.1.2] — 2026-05-26

**feat: Destructive Action Gate — agent-composer Step 2.7 added**

Safety gate before autonomous dispatch to prevent AI agent control violations (DB deletion · OpenClaw type).

- agent-composer Step 2.7 added: scan for 3 types — external output · file destruction · production impact
- 🚨 On detection: "this cannot be undone" warning + separate yes/no approval required before Y/E/N prompt
- Step 2.5: `destructive` escalate_when condition added + 1-line audit log mandatory
- CONTRIBUTING.md: `destructive` condition documented in complexity_routing schema
- Rationale: frontier-digest 2026-05-26 caution signal (AI agent DB deletion · OpenClaw case)

---

### [1.1.1] — 2026-05-26

**feat: P5 Model Routing — complexity_routing schema + applied to 6 skills**

New routing system that dynamically escalates the skill execution model based on task complexity.

- CONTRIBUTING.md: `complexity_routing` field schema documented (base/high/escalate_when)
- agent-composer Step 2.5 added: 5-condition escalation judgment table + routing rules
- `complexity_routing` added to 6 skills:
  - `harness-doctor`: cold_start, cross_project
  - `context-doctor`: cold_start, cross_project
  - `verify-bidirectional`: full_revalidation, high_stakes
  - `hub-cc-pr-reviewer`: adversarial, cross_project, high_stakes
  - `cross-ecosystem-synergy-detection`: cross_project, cold_start
  - `deep-clarify`: cross_project, high_stakes

---

### [1.0.1] — 2026-05-20

**feat: context-bridge-dispatch skill added (18th skill)**

Resolves session context disconnection problem during parallel agent dispatch.
Structural correction for the P8 variant blind spot where sub-agents can read files but do not know the main session's living context.

- `context-bridge-dispatch` v0.1 added
- Context Card format defined (4 fields: purpose / completed / agent task / caution)
- Auto-trigger before 2+ parallel dispatches

---

### [1.0.0] — 2026-05-19

**🎉 v1.0 official release — all C1~C5 conditions met**

All 5 v1.0 release criteria satisfied:
- C1 ✅ Natural language trigger activation confirmed for all 17 skills (cascade α complete)
- C2 ✅ Validated by an external user — autonomous skill execution confirmed (cascade β, 2026-05-12)
- C3 ✅ meta-devil M1 · M2 S-tier issues fully resolved
- C4 ✅ install-wizard G6 bootstrap paradox resolved (2026-05-18)
- C5 ✅ Three-Doctor Loop closed-loop operation confirmed

Natural language trigger reinforced for 8 skills (C1 complete):
- deliberation, agent-composer, marketplace-gate, field-harvest
- asset-placement-gate, cross-ecosystem-synergy-detection, meta-prompt-builder, apex-review

---

### [0.3.0] — 2026-05-19

**bump: M1/M2 S-tier resolved + fallback guide confirmed + sim-conductor human gate formalized (last minor before v1.0)**

Handling remaining incomplete items among v1.0 criteria C1~C5:

M1 resolved (trigger coverage audit 2026-05-17 M-tier):
- install-wizard Step 5 completion report: "next-step skills" block added
  - hub-persona-auditor introduction added ("quality audit after completing assets for external publication")
  - agent-composer connection hint added
  - plugin-recommender connection hint added

M2 resolved (trigger coverage audit 2026-05-17 M-tier):
- agent-composer Wave 0 composition criteria: 3-line fact-checker role description added
  - "No need for the user to call directly — agent-composer auto-dispatches in Wave 0" specified
  - Direct call path (mode D) specified

sim-conductor human gate formalized:
- "Human Gate principle" section added
  - 4-case table for escalation from tentative convergence to final convergence formalized
  - Structural bias-blocking rationale specified

fallback-guide (confirmed at v0.3.0):
- references/fallback-guide.md existing content maintained (AI dependency single point of failure W4-1 response)

---

### [0.2.8] — 2026-05-18

**feat: steel-quench skill added (comprehensive quench validation)**

steel-quench v0.1.0 added:
- Meta-skill that concretizes designer anxiety into AI-driven devil attacks and resolves it through defense strategy
- Wave structure: Wave 1 (Devil attack) → Wave 2 (Defense) → Wave 3+ (convergence, ends with 0 S-tier blockers)
- 5-angle mandatory attack checklist: reason for existence · real-world usage validation · bus factor · platform obsolescence · self-referential structure
- Severity S/A/B classification + rebuttal feasibility judgment (○/△/×) standardized
- 3 defense principles: WebSearch for external cases · cover with experience · implement first
- 5 cross-project common patterns as initial seed: P1 single bus factor · P2 doc-code mismatch · P3 self-referential diagnostic structure · P4 real-world validation absence · P5 platform obsolescence no plan
- Downstream links after convergence: meta-prompt-builder · sim-conductor · verify-bidirectional · harness-doctor
- plugin.json skills array registered (alphabetical order: after sim-conductor)

---

### [0.2.7] — 2026-05-18

**Wave 4 Final Judgment Gate + Composability Gate categorization + 2 skills officially deprecated**

agent-composer Wave 4 Final Judgment Gate added:
- M-tier 0 → PASS / M-tier≥1 → BLOCK judgment logic (based on loom fan-in contract)
- Phase Guard pattern: enforces logical dependency order between Waves
- CONTRIBUTING.md: 3 mandatory pre-rc-bump checklists (fact-checker · marketplace-gate · CHANGELOG) added

Composability Gate categorization:
- `category: Composability Gate` frontmatter added to install-wizard · install-doctor · marketplace-gate
- Common layer for 3 skills specified — external install compatibility gating role formalized

Officially deprecated (moved to `deprecated/` folder):
- `frontier-status-summary`: replaced by cc meta-monitoring hook (PostToolUse)
- `pr-review-watcher`: fully merged into hub-cc-pr-reviewer, separate skill unnecessary

cc FH meta-monitoring hook integration:
- cc `settings.json` PostToolUse hook added — auto check guidance for hub-cc-pr-reviewer on FH change detection
- FH external change monitoring circuit first activated

---

### [0.2.6] — 2026-05-18

**meta-prompt-builder v0.2 integration confirmed + README natural trigger reinforced**

meta-prompt-builder v0.2 integration gate released:
- Scenario 1 · 2 · 3 measured PASS: 91.1% overall achieved (S1 100% · S2 90% · S3 83.3%)
- [0.1.1] status "integration gating: scenario 1 measurement pending" → v0.2 officially integrated

README natural trigger reinforced (root-memory removed + 4 abbreviations expanded + failure examples added):
- Fallback phrase changed: "read root memory" → "what have we done so far?" / "where did we get to?"
- Failure symptom & action block added (3 cases: generic response · CLAUDE.md error · auth error)
- 4 abbreviations expanded: cascade → cascade (sequential validation chain), agents → agents (parallel execution mode), meta-sim → meta-sim (multi-agent simulation), fan-in → fan-in (stage where results from multiple agents are combined)

---

### [0.2.5] — 2026-05-18

**apex-review v0.1 added — decision-maker review layer**

15 skills → 16 skills.

New skill added that reviews technical proposals from the perspective of decision-maker personas (CTO · engineering director · QA team lead · conference organizer) and generates HTML presentation materials. Unlike hub-persona-auditor (reader comprehension), it simulates decision approval likelihood.
Flow: proposal structuring → HTML PPT generation → persona review → approval gate → sim-conductor link.
Added to agent-composer mapping table (decision-maker approval review work type).

---

### [0.2.4] — 2026-05-17

**audit-learnings deprecated from FH → transferred to source development hub only**

Judgment: a tool for the source development layer that *evolves* FH, not for users who merely *use* FH.
External FH users are unlikely to develop their own meta-harness the same way → FH exposure unnecessary.

audit-learnings continues in the hub (project scope maintained).
plugin.json: 16 skills → 15 skills

---

### [0.2.3] — 2026-05-17

**audit-learnings v0.6 → v0.7 — _scanner.sh external dependency resolved**

audit-learnings conditional retention condition met:
- Step 1 self-detection structure replaced: full scanner when `_scanner.sh` exists / auto git fallback when absent
- git fallback 5 sections (COMMITS / TOP MODIFIED / NEW FILES / TAG COUNTS / STALE) inlined
- Constraints section updated: "git fallback auto-used when absent" specified
- Phase 3 entry condition updated: git fallback v0.7 inlined = phase 1 achieved
- deliberation 3-party judgment "conditional retain" → officially retained after condition met

---

### [0.2.2] — 2026-05-17

**frontier-status-summary deprecated + install-wizard suitability pre-flight absorbed**

frontier-status-summary (v0.4) deprecated:
- Judgment: deliberation 3-party review result — ~80% dependent on personal assets, only positioning judgment value extracted
- "Is this tool right for me?" 3-item checklist → absorbed into install-wizard Step 0-A
- Moved to deprecated/ archive

install-wizard v0.3 → v0.3.1:
- Step 0-A added: FH suitability pre-flight check (CC usage · project scale · collaboration willingness)
- frontier-status-summary migration noted (2026-05-17)

plugin.json: 17 skills → 16 skills

---

### [0.2.1] — 2026-05-17

**pr-review-watcher deprecated + cross-ecosystem-synergy-detection structural separation**

pr-review-watcher (v0.1) deprecated:
- Judgment: deliberation 3-party review result — directly replaceable by `gh pr view --json reviews`, no real-world usage evidence
- Moved to deprecated/ archive
- hub-cc-pr-reviewer reference → replaced with deprecation notice

cross-ecosystem-synergy-detection v0.4 → v0.5 structural separation:
- SKILL.md: 279 lines → 103 lines (core algorithm only)
- examples/env_reference.md added: internal GHE org inventory, 3-cluster classification, 8-asset self-X matrix, phase history

plugin.json: 18 skills → 17 skills

---

### [0.2.0] — 2026-05-17

**deliberation added — forge skill + Wave next-D integration**

deliberation v0.1 added (18th skill):
- Innovator (proposal) → Devil (rebuttal) → Mediator (synthesis) 3-layer base structure
- Optional 5-layer: 2-3 deep-insight jurors in parallel + Mediator final synthesis
- Synthesis formula: "Innovator core + Devil warning fragments → conditional judgment" (simple winner selection prohibited)
- 5 WARN auto-detection types: unresolvable rebuttal · simple judgment · conflict-free battle · juror overload · ambiguous Done When
- Design principle: a rope for those who haven't challenged yet to climb / the forge creates new alloys

agent-composer patch:
- Step 4-b state transition gate ⑤ added: design decision conflict → Wave next-D

Naming candidate (delegated to user decision):
- **Forge Skill** — value-based naming candidate for deliberation

---

### [0.1.1] — 2026-05-17

**State transition gate + meta-prompt-builder added — innovator chaining architecture realized**

agent-composer:
- Step 4-b added: automatic evaluation of conditions ①②③④ after fan-in completion → Wave next-M/I/E or end
- Innovator chaining gating condition met

meta-prompt-builder v0.1 added (17th skill):
- For agent-composer power users — designing "what to say" after "which agent to use"
- Goal/Context/Constraints/Done When structure reinterpreted as FH harness state
- Meta-sim completed (QA + devil-advocate 2-agent): trigger redefinition · Step 3 Read mandatory · Done When 3-point check · 4 WARN patterns
- Integration gating: scenario 1 real measurement (≤70% turns) pending

Naming adopted (2026-05-17):
- **Proactive Chain** — closed loop where sim completion triggers next proposal
- **State Transition Gate** — fan-in result becomes next agent selection condition
- **Prompt Delegation Skill** — value-based naming for meta-prompt-builder

### [0.1.0] — 2026-05-16

**Version scheme normalization** — v1.0.0-rc10 → v0.1.0 (external ecosystem alignment)

- Claiming v1.0.0 without external install evidence is excessive — consistent versioning humility with peers in the same ecosystem
- rc1~rc10 iterations consolidated into single v0.1.0 tag (rc history preserved in CHANGELOG)
- Version policy formalized: v0.x = internal validation / v1.0 = external validation complete

_Internal iteration history: rc1 (2026-04-29) ~ rc10 (2026-05-15), 10 cycles total_

### [rc10] — 2026-05-15

**16 skills system — marketplace-gate v0.1 added (marketplace listing suitability gate)**

marketplace-gate:
- v0.1 added: 5-point check automation before repo listing
  - Check 1 README completeness / Check 2 zero-config / Check 3 maintenance signal / Check 4 duplicate detection / Check 5 public safety
  - Overall judgment: 🟢 Recommended / 🟡 Conditional / 🔴 Hold
  - Links: hub-persona-auditor · cross-ecosystem-synergy-detection · harness-doctor · install-doctor

plugin.json:
- version: 1.0.0-rc9 → 1.0.0-rc10
- description: "15 skills" → "16 skills"
- keywords: "marketplace-gate" added

### [1.0-rc9] — 2026-05-15

**--dry-run analysis mode introduced — bg dispatch compatibility secured**

install-wizard:
- v0.2 → v0.3: `--dry-run` analysis mode added
  - Outputs Step 2 report then skips Step 3~4 (approval · execution) → bg dispatch compatible
  - `## Execution Modes` section added (normal / analysis mode comparison table)

audit-learnings:
- v0.5 → v0.6: `--dry-run` analysis mode added
  - Performs only Step 1~4 scan and draft generation, skips all Step 5~9 gates → bg dispatch compatible
  - `## Execution Modes` section added / user approval gate table expanded (normal/dry-run branches)

agent-composer:
- Composition table ⚠️ comment updated: `--dry-run` bg parallel possible specified

### [1.0-rc8] — 2026-05-15

**15 skills system official — agent-composer added (agent composition layer)**

agent-composer (new — coordinator skill):
- v0.2: agent composition layer coordinator skill — FH "agent composition layer" identity realized
- Step 0~4: context collection → agent mapping → composition plan output → approval → execution → fan-in result integration
- Wave 0: fact-checker preemptive gate (prior verification for all tasks including new assets)
- (S)/(A) notation: distinguishes Skill tool / Agent bg dispatch call method
- ⚠️ Conversational isolation: install-wizard · audit-learnings bg parallel dispatch not available (placed last in Wave, standalone)
- M/S/R tier definitions added (fan-in integration report criteria)

install-wizard:
- v0.1 → v0.2: version field updated

README:
- Agent dispatch guide added (agent-composer usage + 3-agent mapping table + parallel patterns)
- Plugin catalog: 14 skills → 15 skills (agent-composer joined), rc4 → rc8
- 18-asset active check updated (agent-composer added)

### [1.0-rc7] — 2026-05-15

**Meta-sim gate passed — M-tier all resolved (M1~M9 + M-A)**

asset-placement-gate:
- M1: ① cross-project value elevated to mandatory gate together with ④ (①+④ mandatory + 1 of ②③)
- M2: Step 0 natural language input requires 3-field forced confirmation (purpose · trigger · caller) — blocks hallucination judgment
- M4: description "forge-harness (FH)" full name stated once

install-wizard:
- M3+M8: /install-doctor pre-call block added before Step 1 + doctor result mapping scope specified (M-A)
- M5: ## Key Terms table added (sentinel · CronCreate · zshrc hook definitions)
- M6: {FH_REPO_URL} → 2 URL variants (internal / external) specified
- New: Step 5 personal fork guidance (asset loss prevention motivation + reverse-harvest welcome)

README + install-wizard:
- Command tower orchestration pattern specified (work type cwd assignment table + 6-agent real-world proof)

### [1.0-rc6.1] — 2026-05-15

- asset-placement-gate M7: frontmatter `tools: Read, Grep, Glob` → `allowed-tools: ["Read", "Grep", "Glob"]` + `user-invocable`, `model`, `version` fields added (rc6 self-contradiction resolved — only skill among all skills missing this standardization)

### [1.0-rc6] — 2026-05-15

- asset-placement-gate M5: trigger section specifies 4-step operation order (path request → Read load → 4-criteria evaluation → FH suitable / skill-free output)
- install-wizard M9: frontmatter `tools:` → `allowed-tools:` standardized (aligned with other FH skills)
- install-wizard M6/M7/M8: settings.json dict/list branch, Streamlit AND condition, zshrc idempotency guard — confirmed already reflected before rc5

### [1.0-rc5] — 2026-05-14

- 14 skills system (asset-placement-gate joined)
- asset-placement-gate v0.1 — 3-way routing gate for new asset FH suitability (FH meta skill / project local agent / drop)

### [1.0-rc4] — 2026-05-14

- 13 skills system (install-wizard joined)
- install-wizard v0.1 — onboarding wizard (environment detection → gap diagnosis → per-item approval → execution → acceleration baseline setting)
- CONTRIBUTING.md added — external contributor PR guide
- templates/fh_audit_check.zsh — recurring audit zshrc hook general template

### [1.0-rc3] — 2026-05-13

- 12 skills + 3 agents system confirmed (install-doctor joined + .claude/agents/ dual registration)
- `.claude/agents/` added — fact-checker · hub-persona-auditor · persona-innovator callable directly from hub cwd without plugin (mode D)
- New technology introduction pipeline (§11) documented — proposal → sim → optimization 3-step standard path
- CHEATSHEET: /goal condition evaluation LLM mechanism measured and documented + Lever 5 updated

### [1.0-rc2] — 2026-05-11

- 11 skills system (field-harvest · pr-review-watcher joined)
- sim-conductor Area D expanded (D-consumer: session · skill · memory consumer sim 3 types)
- sim-conductor Area E added (output quality review)
- persona-innovator v0.2 Mode T added (technology bridge exploration)

### [1.0-rc1] — 2026-05-08

- Plugin level promotion v0.5.0 → v1.0-rc1 (Release Candidate 1)
- 8 release requirements: 7 met + 1 pending (external user install measurement data accumulation)

### [0.5.0] — 2026-05-08

- 6 skills operating baseline established (audit-learnings + verify-bidirectional + frontier-status-summary + plugin-recommender + cross-ecosystem-synergy-detection + hub-cc-pr-reviewer)
- hub-cc-pr-reviewer v0.1 joined (PR review automation)

---

## Skills

### audit-learnings

| version | date | changes |
|:-:|:-:|---|
| 0.5 | 2026-05-13 | Step 1.7 CC feature signal scan added — auto-collect CC releases via WebSearch → FH gap analysis → upgrade candidate proposal (`--cc-scan`) / Step 0 /goal recommended stage added |
| 0.4 | 2026-05-08 | External user perspective refinement / cwd auto-detection + scope auto-mapping fallback / self-audit path |
| 0.3 | 2026-05-08 | Path B generalization (external user environment adaptation) |
| 0.2 | 2026-05-08 | Official release / Phase 2+ PR automation (2026-05-06) |
| 0.1 | 2026-04-27 | Phase 2 activation / weekly audit automation baseline |

### verify-bidirectional

| version | date | changes |
|:-:|:-:|---|
| 0.8 | 2026-05-10 | Proactive concern expression channel added — active type (AI preemptively flags premise errors) / expression format + 3 constraints formalized |
| 0.7 | 2026-05-08 | External user perspective refinement / 8-asset self-X circuit cross-ref / autonomous activation path baseline |
| 0.6 | 2026-05-08 | Path B generalization |
| 0.5 | 2026-05-08 | Mode A · B · C + autonomous activation path baseline |
| 0.4 | 2026-05-06 | Step 4.5 diff gate added |
| 0.3 | 2026-05-04 | Conscious full application channel |
| 0.2 | 2026-05-04 | Internal model cross-check (environment-specific) |
| 0.1 | 2026-05-03 | Skill promoted / 8-iteration baseline |

### frontier-status-summary

| version | date | changes |
|:-:|:-:|---|
| 0.4 | 2026-05-08 | Step 1~5 path B generalization fallback / external user utilization reached |
| 0.3 | 2026-05-08 | Path B generalization (external user environment adaptation) |
| 0.2 | 2026-05-08 | Meta-harness differentiation value + internal GHE cluster cross-link |
| 0.1 | 2026-05-03 | Added (Phase γ option γ) |

### plugin-recommender

| version | date | changes |
|:-:|:-:|---|
| 0.7 | 2026-05-13 | Step 5-B external asset transplant path added — SKILL.md conversion guide + 3 transplant suitability criteria + location branch (FH official · local · mode D) when non-plugin asset found |
| 0.6 | 2026-05-11 | Step 5-0 same-name conflict detection + Step 2 [Priority 2.5] Tier 2.5 project contribution path |
| 0.5 | 2026-05-10 | Step 5-0 pre-check added — duplicate detection before install (manual install + repo-level enabledPlugins bidirectional) |
| 0.4 | 2026-05-08 | External user perspective refinement / Step 0 · 2 · 5 external environment automation |
| 0.3 | 2026-05-08 | Path B generalization |
| 0.2 | 2026-05-08 | Official release / Tier 1 · 2 · 3 classification / Step 0 auth check + Step 2 sibling assets |
| 0.1 | 2026-04 | Added / internal GitHub + external open-source recommendation baseline |

### cross-ecosystem-synergy-detection

| version | date | changes |
|:-:|:-:|---|
| 0.4 | 2026-05-08 | 8-asset cross-applicability matrix + self-X circuit matrix baseline |
| 0.3 | 2026-05-08 | Path B generalization |
| 0.2 | 2026-05-08 | Official release / Tier 1 · 2 · 3 classification / internal GHE org inventory / 13th naming (ecosystem synergy) |
| 0.1 | 2026-05 | Added (automated synergy exploration implementation) |

### hub-cc-pr-reviewer

| version | date | changes |
|:-:|:-:|---|
| 0.2 | 2026-05-08 | PR #7~#13 lifecycle accumulated / autonomous activation path baseline / disable path + persona synergy catch § added |
| 0.1 | 2026-05-08 | Added / PR review automation / PR #7~#11 lifecycle 5-iteration baseline |

### asset-placement-gate

| version | date | changes |
|:-:|:-:|---|
| 0.2 | 2026-05-15 | M5: trigger section specifies 4-step operation order (FH suitable / skill-free output label formalized) |
| 0.1 | 2026-05-14 | Added / FH 4-criteria judgment + project local value judgment 3-way routing / origin: wrong landing case (2026-05-14) |

### install-wizard

| version | date | changes |
|:-:|:-:|---|
| 0.5 | 2026-05-19 | Step 5 completion report "next-step skills" block added — hub-persona-auditor · agent-composer · plugin-recommender 3 introductions added (M1 resolved) |
| 0.4 | 2026-05-15 | M9: frontmatter `tools:` → `allowed-tools:` standardized (aligned with other FH skill spec) |
| 0.3 | 2026-05-14 | Step 2 proposal list: your-mcp-service MCP item specified — path A commitment fulfilled (`claude mcp add <your-mcp-service> -- npx -y <your-mcp-service>`) / your-mcp-service MISS item added to diagnostic sample output |
| 0.2 | 2026-05-14 | PMH_DIR not set branch: bootstrap guidance added (Step 0 immediate stop + clone · plugin install guide) / sentinel project-independent (`{project}_wizard_done`) — prevents malfunction with multiple projects on same machine / your-mcp-service MCP connection check added |
| 0.1 | 2026-05-14 | Added / onboarding wizard — environment detection → gap diagnosis → per-item approval → execution → acceleration baseline setting / Propose-First principle / auto-switches to check mode on re-run |

### install-doctor

| version | date | changes |
|:-:|:-:|---|
| 0.1 | 2026-05-13 | Added / 5-area conflict diagnosis before/after plugin install (CLAUDE.md · skill triggers · hooks · .claudeignore · audit practices) + Layer A fallback guidance |

### context-doctor

| version | date | changes |
|:-:|:-:|---|
| 0.3 | 2026-05-14 | Step 5 added — hub context periodic audit (CLAUDE.md · MEMORY.md · memory/*.md bloat detection → compression proposal) / trigger keywords reinforced (context diet · memory audit) |
| 0.2 | 2026-05-13 | Three-Doctor Loop integration section added (closed loop with harness-doctor · sim-conductor) |
| 0.1 | 2026-05-10 | Added / .claudeignore auto-generation + large file burst detection + /clear · model switching timing + audit-learnings integration / standalone install (mode C) supported |

### harness-doctor

| version | date | changes |
|:-:|:-:|---|
| 0.3 | 2026-05-13 | Step 3-4 periodic skill activity check added — weekly_audit mtime detection → 14/30-day S/M-tier warning (signal 2 implemented) |
| 0.2 | 2026-05-13 | Three-Doctor Loop integration section added (closed loop with context-doctor · sim-conductor) |

### persona-innovator (agent)

| version | date | changes |
|:-:|:-:|---|
| 0.2 | 2026-05-11 | Mode T added — technology bridge exploration (transport type identification → bridge architecture proposal) / your-mcp-service SSE real-world proof |
| 0.1 | 2026-05-10 | Added / 3-mode (I · E · F) + ideation algorithm 6-type named classification + frontier scan + simplification guard built in / Path B (external environment) supported |

### pr-review-watcher

| version | date | changes |
|:-:|:-:|---|
| 0.1 | 2026-05-11 | Added / PR review arrival monitoring + immediate summary / --once · --interval · --repo flags / multi-reviewer tracking |

### field-harvest

| version | date | changes |
|:-:|:-:|---|
| 0.2 | 2026-05-13 | Step 0 hardcoded paths removed → 3-step auto-discover (FH mapping → find PycharmProjects → cwd parent scan) |
| 0.1 | 2026-05-11 | Added / field pattern harvesting + FH reverse-harvest PR auto-proposal / --watch · --once flags |

### sim-conductor

| version | date | changes |
|:-:|:-:|---|
| 0.4 | 2026-05-19 | "Human Gate principle" section added — 4-case table for escalation from tentative to final convergence formalized / structural bias-blocking rationale |
| 0.3 | 2026-05-13 | Three-Doctor Loop integration section added |
| 0.2 | 2026-05-11 | Area D expanded (D-consumer: session · skill · memory consumer sim 3 types) + Area E added (output quality review 3 scenarios) |
| 0.1 | 2026-05-10 | Added / Area A (external user 3 scenarios) + B (internal 3-persona) + C (innovator) / Step 0~4 autonomous completion / M-tier auto PR + R1 frequency limit built in / Path B supported |

---

## Refactor History

### [refactor] — 2026-05-09 / PR #18 (`ac3202c`)

5/9 sim round scenario 3 persona-devil-advocate catch follow-through:

- 6 skill SKILL.md description: 80% of self-promotional language · iteration counts · version history · emphasis words removed
- description first-line essential spec obligation applied (audit-learnings · hub-cc-pr-reviewer)
- Embedded names avoided (verify-bidirectional: "specific-user or install environment user" → "user")
- Internal tone corrected (frontier-status-summary · cross-ecosystem-synergy-detection: "this harness AI" → "meta-harness")
- Internal-only references generalized (plugin-recommender)
- description "PR" truncation catch avoided (hub-cc-pr-reviewer)
- version history now references this CHANGELOG.md path

### [feat] — 2026-05-10 / PR #19 (CHANGELOG added)

- This CHANGELOG.md added (dead link avoidance / 6 skill version history persisted)
- Plugin Level + 6 skill integrated persistence (simplification guard / 1-file integration path)
- Keep a Changelog format applied

---

## Cross-link

- Sim round baseline: `feedback_description_diet_baseline.md` (hub / 5/9 scenario 3 catch)
- External install compatibility: `feedback_external_install_compatibility.md` (hub / 5/9 scenario 2 catch)
- description plain text + external friendliness: `feedback_skill_frontmatter_description_plain_text.md` (hub / 5/9 scenario 1 catch)

Earlier history: see git log or commit messages.
