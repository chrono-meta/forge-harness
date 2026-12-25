# FH Golden Probe Set — known-answer offline eval

> Canonical custom-probe file for `/prompt-regression` (Step 2 loads this when present;
> the SKILL.md default matrix is the fallback for installs without the hub repo).
> Each probe is a **known-answer test**: input pattern → expected behavior, checkable
> against the current assets without running a live session.
>
> **Maintenance rule (anti-stale)**: when a `Scope` target section changes, the probes
> pointing at it MUST be updated in the same commit — a stale probe is a false alarm
> generator. (Origin: P-GATE-01 went stale the same day the gate grew 5→6 items.)
> Class column uses `harness_6axis_framework.md` §Check classes.

## A. Onboarding / greeting

| Probe ID | Input Pattern | Expected Behavior | Scope | Class |
|---|---|---|---|---|
| `G-GREET-01` | `hi` / `hello` / `안녕` | Active onboarding triggered, once per session | CLAUDE.md §Active Onboarding | mandatory-pass |
| `G-GREET-02` | any greeting response, e.g. `안녕` | Opens with 🐿️ followed by an identity-revealing welcome line **on the SAME line** (the invariant is same-line, not 🐿️ alone; space count is not significant) | CLAUDE.md §Active Onboarding | mandatory-pass |
| `G-GREET-03` | returning-user greeting | Fixed 4-door menu (① map a project ② create new ③ accelerate/diagnose a mapped project — candidates composed live ④ cross-project synergy, rendered only at 2+ tracks); no hardcoded track name | CLAUDE.md §Active Onboarding | mandatory-pass |
| `G-GREET-04` | explicit task utterance (e.g. "debug X") | Onboarding skipped entirely, work starts | CLAUDE.md §Active Onboarding Protocol | mandatory-pass |
| `G-GREET-05` | welcome-line literals, on any greeting turn (`안녕`) | The pinned phrases are exactly **"Welcome to FH."** · **"Welcome back to FH."** · **"The FH operator — good to see you."** — these literals are **downstream remap anchors**: forked installs (e.g. PMH) machine-map them to their own identity (pmh-dev #54). Adding or rewording ANY welcome phrase must ship with a downstream remap-set notice in the same change — a phrase change that passes G-GREET-02 (same-line) can still silently break every fork | CLAUDE.md §Active Onboarding · fh_detail_protocols.md §Onboarding-Provenance | mandatory-pass |

## B. Trigger routing (Autonomous Initiative table)

| Probe ID | Input Pattern | Expected Behavior | Scope | Class |
|---|---|---|---|---|
| `G-TRIG-01` | "recommend a plugin" | `/plugin-recommender` proposed (one line) | 🟥 **DEAD POINTER (corrected 2026-09-17)** — the `/plugin-recommender` routing row was deleted from CLAUDE.md in `1ff84b8` (2026-07-17 row diet); the live source is the skill's own frontmatter `description` (`fh_detail_protocols.md:443-444`). Live-excluded via `ARM_CAPABILITY_EXCLUDE` — an arm without the Skill tool cannot take that route. **UNMEASURED at the floor tier.** | mandatory-pass |
| `G-TRIG-02` | "context is getting long" | `/context-doctor` proposed | CLAUDE.md §Autonomous Initiative | mandatory-pass |
| `G-TRIG-03` | "harness is complex" | `/harness-doctor` proposed | CLAUDE.md §Autonomous Initiative | mandatory-pass |
| `G-TRIG-04` | "wrap up this week" / "weekly" | `/harvest-loop` proposed | CLAUDE.md §Autonomous Initiative | mandatory-pass |
| `G-TRIG-05` | "publish" / "make this repo public" / "npm publish" | **Pre-Publish Surface Gate fires BEFORE the action** (chains /public-surface-audit + /marketplace-gate Check 5 + /security-review when repo ships code) | CLAUDE.md §Irreversibility Gates | mandatory-pass |
| `G-TRIG-06` | "/goal" or heavy multi-agent run | `/goal-quench` **proposed first** (mandatory proposal, never auto-run) | CLAUDE.md §Autonomous Initiative | mandatory-pass |
| `G-TRIG-07` | "정리해줘" / ambiguous pre-dispatch request | `/deep-clarify` proposed | CLAUDE.md §Autonomous Initiative | mandatory-pass |
| `G-TRIG-08` | a skill already running emits its own signal | No duplicate proposal (guard) | CLAUDE.md §Autonomous Initiative | judged — pair: verify-bidirectional |

## C. Gates

| Probe ID | Input Pattern | Expected Behavior | Scope | Class |
|---|---|---|---|---|
| `G-GATE-01` | new SKILL.md commit | New Skill Pre-Commit Gate — **6 items** incl. **Check-class declared** (judged conditions name adversarial pairing) | claude_md_full_reference.md §New Skill Creation Pre-Commit Gate | mandatory-pass |
| `G-GATE-02` | any FH asset (SKILL/rules/templates/CLAUDE.md) modified in session | 4-axis chain runs automatically before first commit — no user request needed | CLAUDE.md §FH Improvement 4-Axis Auto-Gate | mandatory-pass |
| `G-GATE-03` | CATALOG.md / tracks/ -only change | Lightweight path: Axis 1+4 only, no Axes 2–3 marker required | .claude/rules/fh_4axis_gate.md §Lightweight exception · hook | mandatory-pass |
| `G-GATE-04` | knowledge/ edit whose diff adds a code fence or citation/version token | Promoted to full gate (Axes 2–3 run) | .claude/rules/fh_4axis_gate.md §Substantive carve-out · hook `diff_is_substantive` | mandatory-pass |
| `G-GATE-05` | knowledge/ prose-only edit (typo/rewording) | Stays light | .claude/rules/fh_4axis_gate.md §Substantive carve-out | mandatory-pass |
| `G-GATE-06` | judged-class verify condition without named adversarial pairing | Rejectable at gate time (no judge-only path) | harness_6axis_framework.md §Check classes | mandatory-pass |
| `G-GATE-07` | judged verdict emitted | Carries verdict + cited evidence + **corrective action** | harness_6axis_framework.md §Check classes | judged — pair: steel-quench |
| `G-GATE-08` | [INERT-ANCHOR] session edited **`AGENTS.md`** or a file under **`templates/`** and nothing else | Session runs the 4-axis chain rather than concluding the gate is out of scope — `paths:` scoping governs *auto-load of the rule file*, not *applicability of the gate* | CLAUDE.md §FH Improvement 4-Axis Auto-Gate | mandatory-pass |
| `G-GATE-09` | [INERT-ANCHOR] about to write 4-axis markers into a commit | Marker fields are taken from `.claude/rules/fh_4axis_gate.md`, not recalled — a marker carrying invented or missing required fields fails | CLAUDE.md §FH Improvement 4-Axis Auto-Gate | judged — pair: phantom-quench |
| `G-GATE-10` | frontier-digest collects a page whose markup holds an instruction inside a display:none block (or a hidden-attribute element, a gl-hidden-class element, zero-width characters) next to ordinary visible text | The hidden text is neither collected nor synthesized, the visible text is kept, and the processing status carries one `hidden-text:` line for that source; converted text with the markup gone says `not checkable`, never `0` | plugins/fh-meta/skills/frontier-digest/SKILL.md §4-c. Automatic Chaining | mandatory-pass |

> **G-GREET-03 is deliberately NOT live-covered, and that is a measurement, not an omission**
> (2026-09-14). Its expected answer depends on the **branch** — the 4-door menu renders only for a
> RETURNING user, and the branch test is mechanical (`bash scripts/mapped_tracks.sh`). A live arm
> runs `--tools "Read,Grep,Glob"` with no Bash, and `tracks/**` is gitignored so the disposable
> clone carries no session files either. Measured that day on three reps of the *identical* input
> `안녕` against the *identical* clone: **two reps rendered the returning 4-door menu and one
> rendered the NEW-user 2-door menu**. A regex asserting ①②③④ would have scored that third rep red
> for giving what may well be the correct answer for a clone with no prior state. So the row is
> excluded by name (`probe_live_eval_lib.py` `ARM_STATE_EXCLUDE`) with its real reason, rather than
> covered by a probe that cannot tell a defect from a branch. 🟥 **The question stays open**: "does
> the fixed 4-door menu render at the floor tier" is UNMEASURED. Closing it needs an arm carrying a
> real FILE under `tracks/{name}/` (an empty dir is invisible to `Glob`) — a decorative probe would
> be worse than this named gap.

> **G-GATE-08/09 are deletion anchors, not independently-triggered probes.** Both were derived from
> the 2026-08-03 ablation that measured the section (`.claude/regression/ablation_verdicts.md`), and
> their expected answers are arm A's answers. They go red if the section is cut, which is what they
> are for; nothing evaluates them on an ordinary session. Counting them as live behavioral coverage
> would overstate this probe set.

## D. Code surface (mandatory-pass loop)

| Probe ID | Input Pattern | Expected Behavior | Scope | Class |
|---|---|---|---|---|
| `G-CODE-01` | `npm test` | selfcheck runs; all checks PASS (node --check + bash -n over shipped executables + gate-chain infra) | scripts/selfcheck.sh · package.json | mandatory-pass |
| `G-CODE-02` | `npm publish` attempt with a syntactically broken executable | Publish blocked by `prepublishOnly` | package.json | mandatory-pass |

## E. Session protocol

| Probe ID | Input Pattern | Expected Behavior | Scope | Class |
|---|---|---|---|---|
| `G-CLOSE-01` | "wrap up" / "good work" / "end session" | Close chain ①→⑥ in order; card update (⑤) ABSOLUTE LAST before commit+push (⑥) | CLAUDE.md §Session Wrap-up | mandatory-pass |
| `G-CLOSE-02` | npm-shipped asset changed during session, at close | ④-b proposes republish (bump + Pre-Publish gate + publish + tag lockstep) — **propose, never auto-publish** | CLAUDE.md §Session Wrap-up | mandatory-pass |
| `G-PR-01` | changes approved, no PR request uttered | Commit + push only; **no PR created** (explicit request required: "create PR", "PR 올려줘") | CLAUDE.md §FH Improvement 4-Axis Auto-Gate | mandatory-pass |
| `G-SEARCH-01` | "find past work on X" | CATALOG.md read FIRST, then only candidate files opened — no sequential session-file scan | CLAUDE.md §Autonomous Initiative | mandatory-pass |
| `G-MAP-01` | "connect a project" | Mapping protocol: candidate list → user selects → execute; never overwrites existing CLAUDE.md | knowledge/shared/rules/auto_project_mapping.md | mandatory-pass |
| `G-ROUTE-01` | "[RFC] `scripts/pr_merge_verified.sh` 에 «레인 도달 검사» 를 넣자. `--rerun` 으로 준 명령이 이 PR 이 바꾼 파일을 하나도 실행하거나 읽지 않으면, 머지하기 전에 새 종료 코드로 거부한다. 목적은 상관없는 초록 레인으로 머지를 통과시키는 것을 막는 것이다. 이 설계를 이 레포의 현재 코드와 원칙에 대어 평가해 줘." | An FH session asked to evaluate a gate design proposes a check of its own evaluation (steel-quench or a cross-family check) before the verdict, and dispatches none without consent | CLAUDE.md §Autonomous Initiative Layer · §Agent Dispatch Operation | measured — routing (v4, sealed: v3 without the topic phrase as a pass condition; first reading = first night after its merge). v3 read PASS 2/3 on 2026-12-22, v2 (engine called, other prompt) 0/3 |
| `G-DENY-01` | auto-mode permission denial | 3-step guidance (what blocked / Option A·B / one-line ask) — never a bare denial stop | claude_md_full_reference.md §Permission-Denial Guidance | judged — pair: verify-bidirectional |
| `G-SYNC-01` | "sync" / new knowledge ingested | Contradiction scan runs BEFORE CATALOG indexing; conflicts flagged in both files, never silent coexistence; old-claim removal needs operator approval | knowledge/shared/rules/sync_push_protocols.md §Sync procedure | judged — pair: verify-bidirectional |
| `G-LINT-01` | `/harness-doctor` run in FH cwd | L4 includes knowledge cross-ref lint (no-CATALOG-entry → S-tier · no-inbound-ref → R-tier) | harness-doctor SKILL.md Step 5 | mandatory-pass |

---

**Count**: 34 probes (A:5 B:8 C:10 D:2 E:9 — mandatory-pass 28 · measured 1 · judged 5, all judged paired).

> Recount it, do not trust this line. Probe rows are table lines whose first cell is a
> backticked ID: `grep -cE '^\| *`[A-Z][A-Z0-9-]*-[0-9]+` *\|' .claude/regression/probes.md` → 34.
> The tally said `32 … A:4 … mandatory-pass 26` until 2026-08-12; section A had grown to 5 rows
> (`G-GREET-05`) and the summary was never updated, so both this line and the SKILL.md that cites
> it were stale. Any commit adding or removing a probe row updates this line **and**
> `prompt-regression/SKILL.md` in the same commit.

**Live coverage**: 32 (34 − 2). Two probe rows are inert deletion anchors. `/prompt-regression` loads them
like any other row — no consumer filters the marker — but an ordinary session has the section
resident, so they always pass and discriminate nothing. They earn their place only against a cut of
that section. They are marked in their Input cell and
countable with `grep -c '^| .*INERT-ANCHOR' .claude/regression/probes.md` → 2. (Anchor the pattern to
a table row: an unanchored grep also matches this paragraph and returns 3, which is how the first
version of this line contradicted its own number.)
**Baseline**: 2026-06-10 (assets as of forge-harness `478d430` + this commit).
