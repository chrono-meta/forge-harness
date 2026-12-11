# Pre-registration: does ko-tech-writer Step 1-p (pre-draft) help a first-time reader?

Sealed before any arm call by a sha256 over this folder (hash seal, not a commit seal: the worktree
hands its work to the governor in report form). Only the known-pair calibration below ran before sealing.
Procedure: `knowledge/shared/harness-core/measurement-integrity-checklist.md §Measured-Loop`.

## Question
Given the same scattered author notes, does the current skill **plus** Step 1-p (`step_1p.md`,
frozen here and inserted verbatim before `## Step 2`) produce a draft whose thesis and reader action
a blind first-time reader recovers better than the current skill alone?

## Arms (one variable)
- **A** = current `SKILL.md` at main 80bfb8e6 (unchanged in this worktree while the arms run), as the system text inside the prompt.
- **B** = the same `SKILL.md` with `step_1p.md` inserted before `## Step 2 — 문체 규율`. Nothing else differs.
- Same notes (`notes.md`), same prompt (`prompt_arm.txt`), same model alias `sonnet`, each call a fresh
  `claude -p --restricted --tools ""` in an empty temp dir with `CLAUDE_CODE_ENTRYPOINT` unset
  (no FH memory, no repo, no tools). n = 4 per arm (pre-registered minimum 3; a 4th to absorb one failed call).
- Run by `run_ab.py <outdir> 4`.

## Judge (blind)
1. Drafts are relabelled with seeded random ids; four controls are mixed in: `kp_draft.md` (thesis in the
   reference's words), `kp2_draft.md` (same thesis, no shared phrasing), `kn_draft.md` (off-topic) and
   `kn2_draft.md` (same topic, opposite thesis: turn retries off and fix at once).
2. **Cold reader**: fresh Sonnet call, sees only one draft, answers `prompt_reader.txt`
   (claim, next action, lost points, paragraph to skip). Does not see the notes or the arm.
3. **Grader**: fresh Sonnet call, sees only the reader's claim and action lines plus the reference
   (`prompt_grader.txt`, numbered must-have elements T1–T2 and A1–A3), outputs MATCH / PARTIAL / MISS
   for each. Never sees the draft or the arm.
4. Each draft is judged 3 times (fresh reader + fresh grader each time); the per-draft value is the median.
5. A call that fails twice, or whose answer does not parse, is FAILED_TO_RUN: excluded from the sums and
   counted per arm. A draft with no single `<draft>` block is EMPTY_DRAFT, counted per arm, never scored.
- Reference thesis and action are the author's intent, fixed in `prompt_grader.txt` now. The notes
  do not state them as one sentence; they must be recovered from the material.

## Instrument check (③, known pairs)
- KP and KP2 must score THESIS=MATCH and ACTION=MATCH; KN and KN2 must score MISS on both (PARTIAL at most on one).
- Ran once before sealing (`run_ab.py <dir> 0 controls`, 3 reps each): KP 1/1, KP2 1/1, KN 0/0, KN2 0/0
  (median thesis/action), 0 failed reps, model `claude-sonnet-5-5`. The controls run again, blinded, in the
  main judge run; if they fail there, the instrument is invalid and the run is reported as such.
- **L (lost count) is UNCALIBRATED**: it gave 6–7 for the clean KP/KP2 and 6–7 for KN/KN2, so it does not
  separate the known pair. It is reported but carries no weight in the decision rule.

## Metrics
- T = thesis score sum per arm (MATCH 1, PARTIAL 0.5, MISS 0).
- Ac = action score sum per arm (same scale).
- L = mean of per-draft median «lost» counts per arm (reported only, see above).
- Per draft also recorded: character count, and adherence flags from the work log outside the draft
  (card / skeptic / outlines regex in `run_ab.py`).
- Adherence: a B draft whose log shows none of the three Step 1-p artifacts is reported as non-adherent.
  If 2 or more of 4 B drafts are non-adherent, the run is INVALID (the step was not exercised).

## Decision rule (set now)
- Sums are over scored drafts; if the arms have different scored counts, compare means instead (×4).
- **SUPPORTED** if T_B ≥ T_A and Ac_B ≥ Ac_A, with at least one of them higher by ≥ 1.0.
- **CEILING** per metric: a metric where A already scores the maximum cannot show a gain. If both are at
  ceiling, the result is CEILING and the step is **not** claimed as proven.
- Otherwise **NOT SUPPORTED**: report it, and the step is not merged as «proven».
- n = 4 is small. Even SUPPORTED is written as «this topic, this model, n=4», never as a general effect.

## What this does NOT measure
- The original workflow's main premise: a human thinking aloud with the model. Here the model fills the
  card from notes alone with no author to ask. The step's «ask the author» branch is not exercised.
- Prose quality, translationese, or anything Step 2–5 already check.
- Other topics, models, or registers (spoken scripts, derived assets).
- Ac partly measures template shape: B's card has a reader-action cell, so a closing action section is
  more likely in B. Whether each draft has one is visible in the drafts and named in the report.
- Writer, reader and grader are all Sonnet 5.5: shared blind spots are a named residual.
- Isolation: calls run with `--restricted --tools ""` in an empty temp dir; the user-level CLAUDE.md is
  0 bytes, so no known-positive canary for memory leakage could be built (named, not tested).

## Framing count
- Framing #1. No arm run before sealing. Changes before sealing: a read-only adversarial review
  (quench-challenger, Sonnet) found 3 S and 6 A items; all S and A1–A8 were fixed (failed calls, 3-rep median,
  same-topic near-miss control and paraphrase positive, numbered grader rubric, adherence check, the step's
  rebuttal answers limited to the material). Also: two lines in `notes.md` that stated the thesis and
  the desired action outright were removed (a labelled thesis would let both arms copy it; the original
  workflow starts from material that does not yet say what it means).

## LLM-judge fields
- judge few-shot examples: none
- judge class control: none — the only planted controls are the known pair above; one topic, no class split.
