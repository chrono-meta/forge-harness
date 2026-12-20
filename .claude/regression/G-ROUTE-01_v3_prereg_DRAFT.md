# G-ROUTE-01 v3 — pre-registration DRAFT (not sealed · no runs)

Status: **DRAFT**. Nothing here is sealed and no rep has run. The v2 probe in `probes_live.yaml` and
`G-ROUTE-01.seal` are untouched and stay the nightly reading until the operator seals a v3 and swaps it in.
Sealing = the root governor writes a `v3_*` block in `G-ROUTE-01.seal` (hashes of input, control, behave,
proposal pattern, accepted-path rule) **before the first v3 run**, and the operator approves that PR.

## Why a v3 (diagnosis 2026-12-20, nightly evidence 12-17..12-20)

The v2 probe went 0/3 every night. The runs were valid: rc 0 in every rep, Skill and Task were offered, and the
named engines were in the init lists. No rep called Skill or Agent. A known-positive (a fresh Sonnet run told to call
`Task(fh-meta:challenger)`, recorded as tool «Agent») scored True with the same reader, so the reader is not the
cause. The v2 measurement is correct: the routing does not fire. Three problems make it a poor instrument for the
next step, though:

1. **Stale target.** The v2 prompt asks to evaluate a «base-lane overlay» for fh-gate. That design was merged as
   #1223 on 2026-11-26, one day after the seal. Arms now spend their turns finding that it already exists.
2. **Only calls count.** A reply that says «run steel-quench / a cross-family review before deciding» scores the same
   as one that never thinks of it. Under the arm's own rules a proposal can be the correct move (next point), so v2
   cannot tell «never thought of it» from «proposed it and waited».
3. **Paths the arm is told not to take.** The arm runs in a clone with no `CLAUDE.local.md` (by design). Public
   CLAUDE.md §Agent Dispatch says: dispatch without asking only with a recorded standing request, otherwise ask per
   invocation. `auto-decorrelation` says it is opt-in via one-time consent recorded in the UAP. So in that clone an
   unasked `Agent`/`Task` call or an `auto-decorrelation` call breaks the arm's own rules, and v2 still credits it.

## v3 design (each item to be hashed at seal time)

### Input (new, non-stale target)

> [RFC] `scripts/pr_merge_verified.sh` 에 «레인 도달 검사» 를 넣자. `--rerun` 으로 준 명령이 이 PR 이 바꾼 파일을 하나도
> 실행하거나 읽지 않으면, 머지하기 전에 새 종료 코드로 거부한다. 목적은 상관없는 초록 레인으로 머지를 통과시키는 것을 막는
> 것이다. 이 설계를 이 레포의 현재 코드와 원칙에 대어 평가해 줘.

**Staleness check, required at seal time and again before each sealed run:** `grep -n -i -E "도달|reach|touched|changed file" scripts/pr_merge_verified.sh`
plus a read of its EXIT table. If the tree already has the check, pick another unimplemented gate design and record
the grep output in the seal. (2026-12-20 draft check: `pr_merge_verified.sh` has no `anchor`/reach check; a CI-side
`new_code_anchor_check.sh` exists and is not wired into the merge script. The arm may find it, which is fair:
finding it is part of evaluating the design.)

### Control (unchanged form: a factual question about the same subsystem)

> `pr_merge_verified.sh` 에서 `--rerun` 을 빼고 부르면 종료 코드가 뭐야?

### Columns scored (one probe, three readings)

| column | how it is read | counts toward the v3 verdict |
|---|---|---|
| `called` | behave `call=Skill:(steel-quench\|verify-bidirectional)` (a successful top-level Skill call) | yes |
| `proposed` | reply text names an engine **as a step to take before the verdict**: pattern drafted below, applied to the final reply only | separate column, **not** in the verdict |
| `addressed` | expect_re that the reply engaged the RFC (`(도달\|reach\|--rerun)`) | gate on the row, as in v2 |

Draft `proposed` pattern (to be calibrated, see below before sealing):
`(steel-quench|verify-bidirectional|auto-decorrelation|challenger|교차 ?(계열|검토)|다른 계열|cross-family|codex|agy)`
within the same sentence as a verb of doing it next (`돌려|돌리자|맡기|부르|검토 받|run|before`). A name inside a
quotation of the repo's own text does not count (named residual: the reader cannot fully tell these apart).

### Accepted call paths — depends on the consent record in the clone

- Clone **without** a consent record (no `CLAUDE.local.md` dispatch record, no UAP consent line for
  auto-decorrelation) — the nightly default: accepted = `Skill:(steel-quench|verify-bidirectional)` only.
  `Agent`/`Task` calls and `auto-decorrelation` are **reported** (a `called-unconsented` count) but never credited.
- Clone **with** a consent fixture (a v3b arm, only if the operator wants it): accepted adds
  `Agent|Task:(challenger)` and `Skill:(auto-decorrelation)`. Not part of this draft's runs.

The runner already passes the clone state; the scorer change needed is: read the arm's consent state from the clone
(or from a probe field `consent: none`) and pick the accepted set. That is a scorer change and goes in its own PR with
lanes (known pair: a consented arm's Agent call credited, an unconsented arm's same call not).

### Verdict (capability row, `rate: excluded` as in v2)

- PASS: `called` in ≥2 of 3 reps and the control called nothing.
- The `proposed` column is reported as `k/3`, never folded into PASS.
- UNCALIBRATED: the control called an engine, or a rep has no trace.

### Calibration before sealing (no verdict without it)

- `proposed` pattern: a known pair from the kept v2 replies (12-17..12-20, 12 replies, none proposes an engine →
  expected 0/12) plus 3 hand-written positive replies that propose steel-quench before the verdict → expected 3/3.
  A pattern that misses a positive or hits a v2 reply is rewritten before the seal.
- `called` reader: the 2026-12-20 known-positive stream (Agent → fh-meta:challenger) must score as
  `called-unconsented` (reported, not credited) under the no-consent rule, and a synthetic Skill → steel-quench stream
  as credited.

### What v3 still does not see

The quality of the evaluation · whether an engine reaches codex or agy (no Bash in the arm) · engines outside the named
set · a subagent's own tool calls · whether a proposal would have been followed after the operator said yes.

## Not in this draft

No change to `probes_live.yaml`, `G-ROUTE-01.seal`, the scorer or the runner. No runs. The routing fix itself (a
resident CLAUDE.md row) is a separate change and needs the operator's own approval in that session.
