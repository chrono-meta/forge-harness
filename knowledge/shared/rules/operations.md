---
description: Defines sub-agent operating rules, weekly improvement cycle Phase 1.5~2, and the 3-phase maturity roadmap (Phase I~III).
---

# Operations Reference

## Sub-agent Operations (optional)

Custom sub-agents can be defined in hub or project `.claude/agents/*.md` (Claude Code standard).

**Invocation rules:**
- Prompts must be **self-contained** — sub-agents do not see main conversation context
- Immediately after invocation, append to `knowledge/shared/learnings/subagent_invocations_log.yaml` (8 fields · outcome 4 categories: `accepted`/`partial`/`rejected`/`sustained`)
- `sustained` (decided not to invoke) also recorded — negative sample for preventing over-engineering

**Shared repository caution:** For personal agents in team shared repos, add `.claude/agents/` to `.git/info/exclude` to keep local-only. `.gitignore` is committed to the repo — do not use it.

**Promotion gate (after 2+ week pilot):**
- `accepted ≥ 60%` → maintain + strengthen description
- `rejected ≥ 40%` → redefine scope or deprecate

---

## Weekly Improvement Cycle

The hub audits and improves itself weekly.

**Phase 1.5 (manual):**
1. Gather window data by hand — `git log --since="{window}" --oneline` (+ count), `git tag --sort=-creatordate`, tail of `knowledge/shared/learnings/subagent_invocations_log.yaml` (your own log, if you keep one), stale-file spot checks. (No `_scanner.sh` exists — a prior reference here was a phantom, fixed 2026-06-11; the automation path is Phase 2 harvest-loop, a standalone scanner script is deliberately not built.)
2. `bash scripts/below_floor_scan.sh` — below-floor marker re-run queue (the standing consumer §Floor governance promises: exit 1 = pending floor-tier re-validations, treat as S-tier; resolve via `floor-rerun:` / `floor-writeoff:` appended to the marker)
2b. **Anchor revert sample (2026-10-28).** Pick 3 changes merged in the window whose Axes 2–3 marker names an
   `axis2-anchor:` lane. For each: a temp worktree at the merge commit (never the shared checkout) · run the anchor lane
   once and require green (the baseline) · reverse only the fix hunks with `git apply -R`, keeping the test (this disposable worktree is not the tree the builder no-overwrite line protects) · run the same lane · red means
   the anchor's own assertion failed because the fix is gone (not a timeout, a missing tool or an unrelated case) ·
   reclaim with `scripts/worktree_reclaim.sh <worktree> --apply` before removing it. A lane that stays green is a
   surviving mutation: record 🟥 «anchor does not exercise its fix — investigate» until a later equivalent fix, a
   skipped case or the wrong hunks are ruled out. First run (n=2 — the window had two qualifying changes, the rule asks for 3): 1 of 2 sampled anchors never exercised its fix
   (reverting kept it at PASS 7) → FH #967.
   Outside: of the harness changes a retro skill proposed and could be re-measured, 2 of 7 removed the behaviour
   they targeted, counting only cases where the unchanged arm met that behaviour (arXiv:2610.34938) — recording a fix
   and its anchor is not evidence that either works.
3. **Carry-over re-check before copying.** Every carried-over / unresolved item from the previous audit is re-confirmed against a primary source (`gh pr view` · `git log -S` · a grep of the file it names) *before* it is copied forward, and the command used is written next to it together with what it returned for the current state (a `git log -S` hit shows history, not current status). Cannot confirm → mark `UNVERIFIED`; never promote it to "awaiting operator decision". (2026-10-11: a Haiku arm copied the 09-24 carry-over list without checking current state and re-reported an already-closed awesome-list PR and a nested-repo gitlink as pending; the governor corrected both.)
3b. **Child-session raw audit (2026-11-07, AQ-20261107-9).** The top governor stays thin and the work runs in
   child sessions, so the 400-character reports it relays are summaries the child wrote about itself. Read the
   window's raw record instead: ① `python3 scripts/correction_moments.py --since <window start> --all` — every
   operator correction cue in the utterance ledgers, root and child sessions alike (cue-word recall only;
   the ledgers can hold in-house context, so the output never goes to another model) ② for each child session
   that ran in the window, open its transcript (`mcp__ccd_session_mgmt__search_session_transcripts` with the
   hit's words, or the CLI transcript under `~/.claude/projects/<hub>/`) and its merged diff, and read the
   moment around each hit: a retry, a correction the child absorbed without recording, a judgment it folded
   toward passing ③ each finding that names a harness gap → one absorption-queue row (`scripts/absorption_queue.py`)
   with the transcript as its source. Write both counts in the audit — hits found, rows landed — because «0 rows»
   with no hit count cannot be told apart from «not run». First run 2026-11-07 (window 10-31..11-07): 19 cue hits ·
   1 recurring pair (word overlap only, judged not one rule) · 0 new rows — the one state-claim miss
   («fh가 물어본것에 회신을 한건데 왜 확인을 안하는거지», 11-02) is the class AQ-20261107-12 already closes;
   the rest were product requests or UI observations. Step ② was only probed in that run: the transcript search
   returns one snippet per session (a locator, not a reader), so the moment-level read needs the CLI transcript
   JSONL — named, not done. Record: `tracks/_meta/g1_child_audit_run_2026-11-07.md`.
3b. **Catch tally** (2026-11-08 operator: count what the methods caught in hard real work, at each close, instead of planting easy defects): run `python3 scripts/catch_tally.py --days 7` and paste its lines into the audit — catches by method, by who missed it, and the days with no «잡은 것» section. 🟥 A day with no section is unrecorded, not zero; report it as such.
4. Write `tracks/_audit/weekly_audit_YYYY-MM-DD.md` mirroring the previous audit file's format (frontmatter + activity table + 🟥🟧🟩 + pattern table — no separate template file exists)
5. Propose 3-tier improvements (🟥mandatory/🟧strong/🟩recommended)

**Recurrence escalation** (N=3 threshold): Scanner output shows the same defect class in 3+ distinct commits or sessions within the audit window → S-tier signal; propose instrumenting as a CI probe (`npm test` extension or pre-commit hook) rather than adding a new habit rule. Three recurrences indicate the defect class is structural — habits don't hold.

**Phase 2 (skill-ized):** `/harvest-loop` (lightweight mode) automates the above procedure (manual ~10 min → auto ~3 min target). Scanner invocation, prediction vs measurement comparison, repetitive pattern detection, promotion/deprecation candidate proposal automated.

**Session start auto-detection (L1):** When Claude Code session starts in hub cwd, check mtime of recent `weekly_audit_*.md` file → propose audit if 7+ days elapsed.

**Phase 2~4 roadmap:** See `knowledge/shared/harness-core/hub_compounding_loop.md`.

---

## Flaky-lane triage — re-running erases the evidence you need

**Before you re-run a red CI job, pull the failing lane name out of its log.** A re-run overwrites the
run's `conclusion`, and GitHub's summary then shows the whole history as green — including the run
that failed. The failure is not hidden behind a filter; it no longer exists as a queryable state.

Measured 2026-08-03: a `sync_from_be_lanes.sh` flake was recorded and, when someone went looking the
next day, **all 14 runs that day reported `success`**. The re-runs had rewritten the conclusions and
the failing job's lane name had never been captured anywhere. There was nothing left to diagnose, so
nothing was diagnosed — a guessed diagnosis was correctly refused rather than written down.

Order, on the next occurrence:

```bash
gh run list --workflow <wf> --limit 30 --json databaseId,conclusion,headSha   # find the red run FIRST
gh run view <id> --log-failed | grep -E '❌|FAIL|not ok' | head -20           # capture the lane NAME
# only now consider re-running
```

Record the lane name in the session log even if the re-run goes green — **a flake that cannot be named
cannot be fixed**, and the second occurrence is the one that gets fixed only if the first was named.

**Before calling it flaky, check the classifier's state axis.** An intermittent failure can be a
classification defect that only *looks* random: the verdict depends on state keyed per PID or per
session (a process that started a moment earlier, a session id reused across runs), and the timing
of the sample decides which state it sees. Measured 2026-09-26 on a field harness: an «intermittent»
misclassification reproduced **30/30** once sampled at a 0.01 s interval — it was deterministic in
the state axis, not flaky. Name the key the classifier reads its state by before re-running.

This is prose on purpose. N=1: one flake, one lost diagnosis. The mechanization threshold in this repo
is N≥3 or the same class recurring on another surface; a scheduled log-capture job built on a single
occurrence would be the speculative build the evidence-threshold rule forbids.

## 3-Phase Maturity Roadmap

The hub's long-term evolution path is managed as a 3-stage model: **Phase I (entering maturity) → Phase II (frontier following) → Phase III (frontier leading)**. Phase transition gates have the simplification principle ("A good harness gets simpler over time") as a common condition.

**Detailed frame:** See `knowledge/shared/harness-core/hub_maturity_roadmap.md` (Phase I 5-criteria gate · Phase II (b) cadence · Phase III 6 indicators + operating guide for writing).
