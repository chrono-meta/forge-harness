# Measurement-Integrity Checklist — cross-model measurement pre-flight

> A cross-model measurement is only trustworthy if its **instrument** is verified first.
> Measurement integrity is a *precondition*, not a result. Four observed failure modes, each with a
> concrete countermeasure. Consult this before any FH measurement that compares models (sims, sidecar
> comparisons, capability-equalizer runs, the-bible model panels, A6-class experiments).

This is a **checklist a measurement consults**, not a gate with triggers and not a dispatch surface —
hence a knowledge doc, the lightest asset that holds it (a harness gets simpler over time). If it ever
becomes a gate other skills invoke, revisit the weight.

## The three failure modes + countermeasures

| # | Failure mode (observed) | Countermeasure |
|---|---|---|
| 1 | **Silent model fallback** — passing a model *slug* silently resolved to a weaker model (e.g. an `agy` slug fell back to Flash) instead of the intended one. The run *looks* like the named model but isn't. | **Pin the display name, not the slug** (e.g. `"Gemini 3.1 Pro (High)"`, not a bare slug). Confirm the resolved identity, don't assume the slug binds. |
| 2 | **Non-deterministic borderline verdicts** — contested/borderline cases flip across runs (observed: haiku 4/4 flip; flagship models flip too — flipping is **not** a tier signal). A single draw is noise, not a measurement. | **reps ≥ 3 on any borderline/contested verdict.** A single run on a contested case is inadmissible. Report the flip pattern (STABLE vs FLIP), not just the modal verdict. |
| 3 | **Generic self-identity probe** — a probe any model passes ("are you working? → OK") proves nothing about *which* model answered. | **Use a discriminating probe** — one that two different models answer *differently*. A generic-pass probe is invalid. The probe is a **pattern, not a fixed string**: a probe that discriminates Opus 4.8 from Sonnet 4.6 today may both-pass a future model generation, so **re-validate the probe each model generation** (same staleness class `memory-hygiene` exists to catch). |
| 4 | **Serving-path / quantization variance** — the *same* display-name model served over two different backends (different quantization/infra) is a **different instrument** and yields materially different measurements. Observed: one GLM-5.2 model family gave effect-size delta **+0.21** when served via an internal NVFP4-quantized deployment vs **+0.08** via an OpenRouter relay — same model name, ~2.6× different effect (n=864, reps≥3). A correctly-pinned display name (item #1) is **necessary but not sufficient**. | **Pin *and record* the serving path** — backend host + quantization, not just the display name. Two runs are comparable only if the serving path matches; a name match across different infra is an implicit apples-to-oranges. When you cannot hold it fixed, **report the serving path as a measured variable**, not a constant. |
| 5 | **Injected-context contamination (blind-sim class)** — a subagent dispatched to evaluate a *modified* instruction file answers from the **auto-injected project context** (claudeMd/memory baked into its system prompt at spawn) instead of reading the target. Observed twice in one session (2026-07-17): a "blind sim" quoted section numbering that existed only in the pre-edit file, and a second sim cited trigger-table rows that had been **deleted** from the file it claimed to have read — tool-use count 0–1 in both. The measurement *looks* grounded (fluent, plausibly cited) but the instrument never touched the target. A prompt-line telling it to ignore injected context is **not sufficient** — both runs had one. | **Force mechanical grounding a stale answer cannot fake**: ① stage the target at a **neutral path** (tmp copy) the injection cannot cover; ② require **verbatim quotes** (or grep line-number output) from that path for every claim; ③ design the probe around a **content discriminator** — something present only in the new version, or *absent* from it (a deleted row cited = instant invalidation); ④ treat **tool-use count as a validity signal** — a sim that "read two files" with 0–1 tool calls is invalid regardless of answer quality. Re-run, don't argue with a contaminated result. |

## Why these are entangled (and why they matter beyond their own scope)

Item #2 (reps≥3) is the discipline that **retracted half the evidence** for the
`[[feedback_correlated_blindspot_union_over_majority]]` finding — one of its two supporting cases
turned out to be non-deterministic borderline flipping, not a stable correlated blind spot. So this
checklist is the **prerequisite** for any "correlated error" claim: you cannot call an error correlated
(and prescribe union-over-majority) until reps≥3 has distinguished a stable correlated error from a
single-draw artifact. Item #3 (discriminating probe) **embodies** the judge-robustness /
mechanical-anchor principle — don't trust self-reported identity, prove it discriminatingly
([[feedback_judge_robustness_mechanical_anchor]]).

Item #4 (serving-path variance) **sharpens** item #1 into a two-part identity: #1 catches the *wrong
model* (a slug that fell back); #4 catches the *right model on the wrong instrument* (a correct name
served over a different quantization/backend). The verified identity a measurement records is therefore
**name + serving path**, not name alone — a family-decorrelation claim (cross-family sidecar) is only
sound once the serving path of each family is itself pinned, else "different family" silently smuggles
"different infra" ([[reference_measurement_serving_path_variance]]).

Item #5 (injected-context contamination) is item #3's sibling on the *input* side: #3 proves *who*
answered, #5 proves *what they actually read*. Both reduce to the same mechanical-anchor rule — never
accept a measurement's self-report (of identity or of grounding) when a discriminating mechanical
check is available. Its sharpest tool is the **deleted-content discriminator**: a probe target that no
longer contains X makes any answer citing X self-invalidating — certainty no prompt instruction buys.

## Explain the number — say what limits it

A reported number carries one more line: **what bounds it** — the grader, the sample size, a timeout,
the model tier, the channel that was read. The same 0/1 can mean «the behaviour is absent» or «the
instrument could not see it», and this line is where the reader learns which question is still open.
The line names a suspected bound; it does **not** overturn the score. A failed pre-registered check
stays failed in the record. A replacement result needs all three: the bound tested on a known pair,
the corrected grader pre-registered for the next round (§Measured-Loop), and a re-run — never a
re-reading of the old transcript. Example, 2026-10-19: live-eval G-TRIG-04 scored 0/1
after a routing fix, and the transcript said «weekly harvest» where the pre-registered grader wants
the literal `harvest-loop`. The honest report is
`0/1 — suspected bound: grader literal (transcript paraphrases the target); routing not yet shown`,
which sends the next session to test the grader on a known pair instead of either re-opening the fix
or quietly closing it. This is a line in the report, not a gate: no hook checks it. Prior art:
«explain the number» in pstack (`cursor/plugins`).

When two variants are compared, sample size is one of these bounds. reps ≥ 3 (item #2) is a floor
for seeing whether one verdict flips; it is not a run count sized to separate two variants by a small
margin. One outside audit of coding agents puts a number on that: «on about 100 tasks, telling two
harness variants apart by 3 points takes 12 to 15 runs each» (arXiv:2612.47484, «Same Agent, Same
Task, Different Outcome», abstract read 2027-01-02). So a small A/B gap measured at reps = 3 is reported with its
sample size as the bound, and with the smallest difference that N could have detected, the way
`scripts/ablation_verdict.py` prints its minimum detectable drop. It is never reported as «no
difference».

## Done When

- The checklist enumerates all five failure modes, each with its countermeasure.
  *Check class: mandatory-pass (binary — five items present, each with a countermeasure).*
- The probe item specifies a **discriminating** test and rejects generic probes.
  *Check class: judged, pair: a probe that two different models both pass must FAIL this check; a
  discriminating one must distinguish them.*
- Any FH cross-model measurement records which checklist items it ran.
  *Check class: measured (count of items applied) — closes the predict-verify loop for future audit.*

## Optional hardening (when a measurement feeds a published / paper claim)

Escalate item #1 (display-name pin) and item #3 (identity verification) from prose to a **logged
mechanical assertion**: the measurement harness records the *verified* model identity it observed, not
the requested slug. Prose discipline is sufficient for internal dogfooding; a published claim earns the
mechanical log.

> **External dogfood (a second, field-layer instance — n=1 external, a signal not a settled frontier):**
> the sister skill `ponytail` ships a runnable instance of the precondition behind all three modes —
> a `--selftest` that proves each instrument (`good===true && bad===false`) before any API spend, and
> two caught instrument contaminations. Detail + pinned citations: `tracks/_audit/session_2026_06_24_ponytail-lazy-senior-dev.md` §2-C (single source).

---

**Origin** (2026-06-22 harvest-loop): three failure modes observed across the-bible L2 model panel
(agy slug→Flash silent fallback; reps=3 non-determinism) and prior multi-model sims (generic-probe
ambiguity). Sister findings: [[feedback_correlated_blindspot_union_over_majority]] (reps≥3 prerequisite),
[[feedback_judge_robustness_mechanical_anchor]] (discriminating-probe = mechanical anchor),
[[reference_agy_model_catalog]] (display-name pin — agy slug fallback documented there).

**#4 added** (2026-07-05): serving-path variance surfaced in a cross-family verdict-invariance run
(n=864, borderline fixtures × 2 conditions × K=6 paraphrase × reps≥3). An identical GLM-5.2 model name
served over an internal NVFP4-quantized deployment vs an OpenRouter relay gave +0.21 vs +0.08
effect-size delta — quantifying that "same model name ⇒ same measurement" is false. Provenance +
generalizable finding: [[reference_measurement_serving_path_variance]].

**External corroboration** (2026-07): the local-LLM community independently reports the same hazard —
practitioners conflate "running model X" with running a *pruned/quantized derivative* of X (aggressive
low-bit quantization + expert pruning measurably degrade long-context quality while the model *name* is
unchanged). This is a general measurement pitfall, not FH-specific: a leaderboard or replication that
pins only the display name silently compares different instruments across serving paths.

---

## §Measured-Loop — 사전등록 → 팔 → 채점기 → 집행, 그리고 계기가 먼저다

> **언제 쓰나**: 「이 규칙/자산이 실제로 먹히나」를 **주장이 아니라 판정으로** 내야 할 때.
> 살리언스 의존 변경(규칙·온보딩·문구)과 게이트 배선이 전형이다.
> **누가 쓰나**: 이 절차의 판단 부분(팔 설계 · 반증 조건 · 무효 판정)은 **opus-tier 이상 권장**이다
> — 플로어 세션이 «측정 대상»인 것과, 플로어 세션이 «측정을 설계»하는 것은 다른 요구다.
> 🟥 그래서 이 절은 `sonnet_floor_doctrine.md` 의 floor 위반이 아니다: base op 가 아니라
> **거버너의 설계 작업**이고, 실행(팔)은 플로어에서 돈다.

### 다섯 걸음 — 순서가 곧 규율이다

```
① 사전등록을 «봉인»한다        무엇을 재나 · 성립 조건 · 🟥 반증 조건 · 「안 재는 것」 ·
                               🟥 «몇 번째 프레이밍인가」(파일럿/시도 횟수 + 버린 프레이밍)
                               결과를 본 뒤 조건을 옮기면 그건 측정이 아니라 사후 서술이다
② 한 변수로 팔을 만든다        ARM = 있는 트리 · CTRL = 그 한 조각«만» 뺀 동일 트리
                               🟥 두 변수가 바뀌면 어느 쪽이든 «둘 다 거짓»으로 쓸 수 있다
③ 채점기를 «결과 전에» 짓는다  규칙을 코드로 고정하고 known-pair 로 캘리브레이션한다
                               known-positive(아는 답을 재현) ∧ known-negative(0/0 이 구분되나)
④ 반증 조건을 그대로 집행한다  미달이면 「미측정」이 아니라 **「측정했고 안 된다」**로 적는다
⑤ 계기를 먼저 의심한다        이상하면 대상보다 계기다. 계기 결함이면 **고치고 재실행**하고,
                               그 실패를 «없던 일»로 접지 않는다 — 무효가 된 이유가 결과다
```

🟥 **①에 새 필수 칸 — «몇 번째 프레이밍인가」(2026-09-04, six_axis_review 판정안 3, append-only).**
사전등록이 «지금 이 형태로» 봉인되기까지 **몇 번 시도했고 무엇을 버렸는지**를 같이 적는다:
파일럿/시도 횟수 · 버린 프레이밍 각각의 한 줄 사유. 안 적으면 사전등록 자체가 **사후에
가장 잘 통과하는 형태로 역산된 것인지 구분이 안 된다** — 사전등록 절차가 막으려는 바로 그
사후 서술이 «시도 횟수»라는 숨은 차원으로 새는 구멍이다. 외부 근거: 사전등록 연구는 파일럿
횟수·탐색한 모델·사전 결과가 최종 프레이밍에 미친 영향의 **공개를 의무로 삼는다**
(arXiv:2606.11217; `frontier_verification_map_2026-09-04.md` §ⓒ 행이 같은 논문을 인용한다).
Mechanization Boundary — 이 칸도 **존재만** 요구한다: 파일럿 횟수가 사실인지, 버린 프레이밍이
정직하게 다 적혔는지는 self-attested 다(같은 잔여를 이미 안고 있는 다른 필드들과 같은 자리 —
자평이다·게임 가능하다는 열려 있다). Done When 에 반영 — 아래.

🟥 **①에 새 칸 — «채점 예시 수락:거절」(2026-11-24, LLM 채점자가 있는 측정만).**
채점기가 LLM 이면 사전등록에 채점 프롬프트 예시(few-shot)의 수락:거절 비율을 적는다:
`judge few-shot examples: accept:reject = a:b` · 예시가 없으면 `judge few-shot examples: none`.
예/아니오가 아닌 LLM 채점자(점수형 · 여러 범주)는 예시의 라벨 분포를 같은 칸에 적는다
(예: `labels 1:2:1 (low:mid:high)`). 규칙 코드 채점기만 쓰는 측정에는 이 칸이 없다. 이유: 생성 답을 고정하고 채점 예시의 예/아니오 비율만
바꾼 실험에서, 수락 쪽으로 기울인 예시는 수락률을 약 30pt(NExT-QA) · 20pt(MSVD-QA) 올렸고 거절 쪽으로
기울인 예시에서는 그만한 하락이 보이지 않았다. 시험한 비율 범위 안에서는 편향이 부풀리는 쪽으로만
갔으므로, 기울어진 예시는 «SUPPORTED」를 지어낼 수 있다(반대 방향은 그 범위 밖에서 안 재어졌다). 같은 논문에서 예시 한 번 뽑기의 결과는 최대 18pt
흔들렸다(arXiv:2611.26881 «Your Judge Inherits Your Prompt», abs 2026-11-24 재확인).
비율을 적으면 기울어진 측정을 나중에 거꾸로 찾을 수 있다. 비율을 맞출지(1:1), 몇 번 다시 뽑을지는
측정마다 판단한다 — 이 칸은 그 판단을 강제하지 않는다.
Mechanization Boundary — 이 칸도 **존재만** 요구한다(지금 이 칸을 보는 기계 검사는 없다). 적힌 비율이 실제 프롬프트와
맞는지, 이 비율이 이 측정에 괜찮은지는 사람 몫이다.

🟥 **①에 새 칸 — «부류 컨트롤」(2026-11-25, LLM 채점자가 있는 측정만).**
③의 known-pair 를 통과했다고 해서 부류 단위의 결함이 배제되지는 않는다. 채점자의 결함은 총합이 아니라
한 «부류」에 숨을 수 있다. 여기서 부류는 공유 속성 하나로 묶인 정답 표본이다(예: «출처를 본문 안에서만
대고 참고 목록은 없는 답」). 측정 질문을 나누는 영역(역사 · 화학 같은 층)과는 다른 것이다. 이 표본은 채점
프롬프트 안의 예시(앞 칸)가 아니라, 채점자를 검증하려고 따로 심는 아는 답이다. ③의 known-positive 를 한
부류로 묶어 늘려도 되고, 별도 표본을 만들어도 된다. 어느 쪽인지 적는다.
두 번에 나눠 적는다. ①(봉인 전)에는 부류 · 고른 기준 · 예정 n 을 적는다:
`judge class control: <부류> · 기준=<고른 근거> · <③ 재사용|별도 표본> · n=<개수>` · 두지 않으면 `judge class control: none — <사유>`.
③을 돌린 뒤에는 그 부류에서 채점자가 수락한 수를 총합과 따로 적는다: `accept <k>/<n>`.
점수형 · 여러 범주 채점자는 수락 수 대신 그 부류의 라벨 분포를 적는다(예: `labels 0:1:7 (low:mid:high)`).
규칙 코드 채점기만 쓰는 측정에는 이 칸이 없다.
이유: LLM 채점자의 보상으로 학습한 RL 실험에서, 채점자가 보상한 틀린 답 하나는 그 질문 하나로만 외워졌다.
그런데 한 종류의 질문에 대한 채점자의 믿음은 새 질문으로 옮겨 갔다. 옛 국가의 수도를 묻는 정답 12개 중
11개를 채점자가 거절하자, 학습된 모델은 새 질문에서도 그런 수도의 98% 를 답하지 않았다. 정확도 · 기권율
같은 총합 지표에는 이 손실이 보이지 않았다(arXiv:2611.25191 «Blind Spots Travel, Knowledge Stays Home»,
abs 2026-11-25 재확인). 이 논문은 RL 학습에서 쟀다. FH 의 측정 채점(학습 없음)에서 같은 부류 숨김이 나는지는
안 재어졌다. 그래서 이 칸은 기록만 한다. 어느 부류를 고를지, 나온 비율이 이 측정에 괜찮은지는 측정마다 판단한다.
Mechanization Boundary — 이 칸도 **존재만** 요구한다(지금 이 칸을 보는 기계 검사는 없다).

🟥 **①에 새 칸 셋 — «한 문장 대조 · 길이 맞춘 무관 글 · 정답키 두 방법」(2026-12-29, 규칙 · 장치의 효과를 재는 측정만).**
셋 다 «있는지» 만 적는 칸이다. 측정 결과의 합격 기준(성립 · 반증 조건)은 바꾸지 않는다. 아래 Done When 에는
이 줄들이 사전등록에 적혔는지만 더한다 — 기록이 빠졌으면 결과가 기준을 넘어도 Done When 한 줄이 비어 있다.

1. **한 문장 대조.** 규칙이나 장치(스킬 · 훅 · 여러 팔 구성 포함)의 효과를 재면, 맨 모델에 같은 뜻의 지시를
   한 문장으로만 준 팔을 둔다. 적는 모양: `one-line control: <그 한 문장>` · 두지 않으면 `one-line control: none — <사유>`.
   이유: 맨 모델 대비 개선이 보여도, 그 개선의 대부분을 지시 한 문장이 설명한 적이 있다. 그 팔이 없으면
   «장치가 먹혔다」와 «무엇을 하라고 말해 줬다」가 같은 숫자로 보인다. 여러 에이전트를 띄우는 측정이면
   «단일 에이전트 + 자기 점검 한 문장」 팔이 같은 자리다.
2. **길이 맞춘 무관 글.** 처치가 맥락에 글을 더하는 것(규칙 문서 · 지침 · 예시)이면, 같은 길이의 무관한 글을
   더한 팔을 둔다. 적는 모양: `placebo: <무엇을 · 몇 자>` · 두지 않으면 `placebo: none — <사유>`.
   이유: 글이 길어진 것만으로 행동이 바뀔 수 있다. 이 팔이 없으면 «내용이 먹혔다」와 «분량이 바뀌었다」를 못 가른다.
3. **정답키 두 방법.** 채점의 정답키(기대 답 · 유의성 판정 · 통과 기준)를 서로 다른 두 방법으로 확인했는지 적는다.
   적는 모양: `answer key: <방법 A> · <방법 B> · 일치|불일치` · 한 방법뿐이면 `answer key: one method — <사유>`.
   이유: 카트리지 측정 한 건(2026-11-07)의 사전등록에서, 같은 작은 표본(n=3)이 Mann-Whitney 로는 판정할 수 없고
   Welch t 로는 유의로 나오는 설계였다. 정답이 측정하는 쪽의 검정 선택에 기대고 있었다. 실행 전에 발견해
   설계를 바꿨다. 두 방법을 대 보는 것이 그때 그 어긋남을 드러낸 방법이다.

어느 팔을 둘지, 사유가 충분한지는 측정마다 판단한다. 이 칸은 그 판단을 강제하지 않는다.
Mechanization Boundary — 이 칸들도 **존재만** 요구한다(지금 이 칸을 보는 기계 검사는 없다).

### 🟥 이 절차가 실제로 산 값 (2026-08-29/30, 한 세션)

같은 밤에 **내가 발표한 것 셋이 거짓**이었고 셋 다 이 절차가 잡았다:
- 「인사말은 훅에 걸려 있다」 → 팔 하나가 `--restricted` 로 돌아 **CLAUDE.md 가 상주에서 빠져
  있었다.** ②(한 변수)를 어긴 것이고, 그 사실은 **레인**이 잡았다.
- 「분기 판정 33% 오판」 → `Glob` 이 디렉토리를 열거 못 하는 것이었다. 도구 하나 추가로 3/5→5/5.
  ⑤(계기를 먼저 의심)가 잡았다.
- 「이 지적은 net-new」 → 레포 도구가 이미 찍고 있었고 **표시용 grep 이 가렸다**(`called` vs `caller`).

그리고 ④의 값: 문-뒤 명명 규칙이 **두 자리에서 각각 0/3·0/5** 로 반증됐다. 「읽으면 맞다」로
남겨뒀으면 지금도 «있는 기능»으로 세고 있었을 것이다.

### 기구 — 새로 짓지 마라

**`scripts/sim_isolated_run.sh`** 가 이 절차의 실행부다. rep 마다 일회용 클론 · 머신 표면
스냅샷 · **3값 판정**(빈 출력은 «아니오»가 아니다) · `--no-harness`(FH 때문인가 vs 베이스 모델도
그런가) · `--setup`(전제를 클론 «안»에서) · `--extra-tools`(도구 가시성이 변수일 때).
🟥 **라이브 레포에서 직접 sim 을 돌리지 마라** — 그 금지는 사고에서 나왔다(팔들이 서로의 산출을
「선행자산」으로 읽었고 운영자 머신에 launchd 를 등록했다).
🟥 **훅 의존 측정은 이 러너로 못 한다** — 일회용 클론에서 프로젝트 훅은 안 돈다(실측).

### 흔한 무효 사유 다섯 — 미리 알면 한 번씩 덜 버린다

```
전제 미비        문 ③ 을 재는데 매핑 프로젝트가 없다 → 관찰하려던 상태에 들어간 적이 없다
픽스처 비가시    빈 디렉토리는 Glob 에 안 잡힌다 → 픽스처엔 «파일»이 있어야 한다
분모 정의 오류   성공 형태가 P0 필터에 걸려 분모가 빈다 (계기가 실패 모드를 가정해 설계된 것)
대조 불성립      변수가 둘이거나, 한쪽 기제가 아예 안 돌았다 → 증거 파일로 «격발»부터 확인
배정 자유도      한 산출이 «두 버킷에» 걸릴 때 어디로 보낼지가 안 정해져 있다 → 결과를 보며
                 정하게 된다. 🟥 판정 규칙을 봉인한 것과 배정 규칙을 봉인한 것은 «다른 자유도»다
```

**배정 자유도가 왜 따로 있나** (2026-08-30, qasp ⓪-c 채점 직전 실측). 채점기가 「무엇을 검출로
세나」를 엄격히 봉인했는데, 한 finding 이 주입 D2·D3 **양쪽 어휘에 걸렸다.** 그 처분이 *"손검증에서
하나로 정리"* 로 남아 있었다 — 즉 **결과를 보며 배정하게 되어 있었다.** 방향도 중립이 아니다:
아직 0 건인 버킷으로 보내면 검출이 늘고, 그건 **저자에게 유리한 쪽**이다
([[feedback_not_found_is_not_zero_family]] 의 방향 편향과 같은 얼굴).

봉인에 넣을 형태 — **분류를 늘리지 말고 «불확실을 성립으로 접지 않는» 쪽으로 닫는다**:

```
① 한 산출은 최대 하나의 버킷에만 배정된다 (중복 계상 금지)
② 배정 기준은 하나뿐이다 — 어느 근거를 «실제로 인용하는가»
③ 둘 다 인용 → 어느 버킷도 아닌 것으로 센다
④ ③ 에 해당한 건수는 «AMBIGUOUS n건» 으로 따로 적는다 (0 으로 접지 않는다)
```

⚠️ 이 다섯째는 **①(사전등록 봉인)의 하위 항목이지 새 걸음이 아니다.** 다섯 걸음은 그대로 다섯이다.

🟥 **고른 표본으로 승격하지 않는다 (2026-11-15, FH-2 — 이것도 ①의 하위 항목이다).** «몇 번째
프레이밍인가»는 시도를 **적게** 하지만, 그 시도에 쓴 실행이 판정에 **섞이는 것**은 막지 않는다.
표본은 쓰임새로 셋이다:

| 표본 | 쓰임 | 판정에 들어가나 |
|---|---|---|
| 고르는 표본 | 파일럿 · 프레이밍 탐색 · 후보 생성 · «이 질문이 가르나» 확인 · 수정을 낳은 관찰 | **아니오** |
| 승격하는 표본 | 봉인 **뒤** 새로 돌린 실행 — KEEP/CUT · accepted/rejected · 머지 판정 | 예 — 이것만 |
| 보고하는 표본 | 밖에 인용할 숫자 | 승격에도 안 쓴 것이 이상적. 없으면 그 숫자에 «선택에 쓴 표본 포함» 을 붙인다 |

규칙은 **시점이 아니라 쓰임새**로 읽는다: **무엇을 고르거나 고치는 데 본 rep 은 판정 N 에 넣지
않는다** — 봉인 전 파일럿이 전형이지만, 봉인 뒤 batch 라도 그걸 보고 후보 · 프레이밍 · 채점기 · 문턱을
바꿨다면 그 batch 는 고르는 표본이 되고, 판정은 그 뒤에 손대지 않은 새 batch 가 한다(cross-family codex
R1 지적: «봉인 뒤 = 판정용» 으로만 적으면 봉인 뒤에 고르는 길이 열린다). 파일럿에서 잘 갈렸던
질문을 그 파일럿 rep 까지 합쳐 KEEP 으로 쓰면, 판정은 «갈리는 질문을 골랐다»를 한 번 더 센다.
사전등록에 `판정 batch = 봉인 뒤 새 실행 · 제외한 파일럿 rep = <수>` 를 적는다(존재만 — 진위는
self-attested, 위 문단과 같은 잔여). 참고 구현: Kiln harness-tuner
(<https://github.com/Kiln-AI/harness-tuner>, MIT) — 에이전트는 train 만 보고, val 이 승격을 정하고,
test 는 튜너가 읽지 않는다는 분할을 코드로 강제한다고 README 가 적는다(2026-11-15 README 를 열어 봄 —
강제 여부는 코드로 확인 안 함, `UNMEASURED`). FH 는 코드가 아니라 기록 칸으로 시작한다 — 반복 3회가
쌓이면 기계화한다(`[[feedback_mechanize_at_repetition_prose_before]]`).

🟥 **사고 과제 하나로 승격하지 않는다 (2026-12-20, AQ-20261219-1 · selfdev 대기열 12-20 — 이것도 ①의 하위 항목이다).** 위 표는
rep 을 쓰임새로 가른다. 과제는 가르지 않는다. 봉인 뒤 새 batch 라도 **그 규칙을 낳은 사고 과제 하나**에서만
돌렸다면, 판정은 «규칙이 그 사고를 다시 막나» 이지 «규칙이 효과가 있나» 가 아니다. 규칙 문구가 그 사고에
맞춰 쓰였기 때문이다. 규칙 · 자산의 효과를 «있음» 으로 승격하려면 **사고 과제와 다른 봉인 과제 하나 이상**에서도
잰다. 봉인 과제는 규칙을 쓰기 전에 골랐거나, 이미 있는 규칙이면 **규칙 문구를 보지 않은 사람 · 세션이 결과를
보기 전에** 고른 것이다. 사전등록에 `과제 = 사고 과제 <이름|none> · 봉인 과제 <이름|none — 사유>` 를 적는다
(사고에서 나오지 않은 규칙이면 사고 과제는 `none`). 사고 과제만 있고 봉인 과제가 `none` 이면 판정에
`사고 과제만` 을 붙인다(그 판정은 «그 사고를 다시 막는다» 까지만 말한다).
천장은 봉인 **전**에 거른다: `scripts/sim_isolated_run.sh` 의 «PILOT THE HELD-OUT TASK ON A BARE ARM FIRST» 대로
맨 팔이 이미 통과하는 과제는 더 어려운 과제로 바꾼다. 봉인 **뒤** 봉인 과제가 가르지 못했으면(천장 · 바닥 ·
작은 n) 과제를 바꾸지 않고 그대로 적는다 — «n=… 에서 갈리지 않았다» 로 적고, n 이 작으면 «효과 없음» 으로
접지 않는다. 이미 끝난 측정을 소급해 무효로 만들지 않는다 — 다음 회차 사전등록부터 적는다.
Mechanization Boundary — 이 칸도 **존재만** 요구한다(이 칸을 보는 기계 검사는 없다). 봉인 과제가 정말 규칙
문구와 결과를 보기 전에 골라졌는지는 self-attested 다. 후보 근거: arXiv `2612.27948`(2026-12-19 frontier digest
후보 — 본문은 이 변경에서 열지 않았다, `UNMEASURED`).

🟥 **안전장치 거부는 세 번째 값 — `BLOCKED(safeguard)` (2026-12-20, frontier digest 2026-12-20 후보 2 — 이것도 ①·④의 하위 항목이다).**
팔을 돌리는 모델이 **자기 안전장치 때문에** 과제를 거절한 런은 PASS 도 FAIL 도 아니다. 그 런은
`BLOCKED(safeguard)` 로 따로 적는다.
- **알아보는 기준과 팔별 최소 n 은 봉인 전에 적는다.** 사전등록에 `safeguard 판정 = <런 기록에서 무엇을 보면 거절로 치나> · 팔별 최소 n = <수>` 를
  쓴다(예: 안전 · 정책을 이유로 든 거절 문장, API 가 낸 거절 종료 신호). 결과를 보고 기준을 정하면 그건
  배정 자유도(위)다. 기준이 봉인되지 않은 측정에서는 어떤 런도 이 값으로 옮기지 않는다.
- **이 값이 아닌 것.** 안전 · 정책을 이유로 들지 않은 실패(못 풂 · 틀림)는 FAIL 이다. 전송 · 인증 · 실행 실패와
  시간 초과는 미측정이다(러너가 unmeasured · empty 로 센 런이 먼저 그쪽이다). 채점 LLM 의 거절은 채점기 실패라
  미측정이다. 권한 · 하네스가 막은 것은 모델의 거절이 아니므로 봉인된 규칙대로 PASS 나 FAIL 로 센다.
- **이미 관측된 값이 먼저다.** 봉인된 PASS · FAIL 조건이 거절 전이나 뒤에 이미 충족됐으면 그 값으로 센다
  (금지 행동을 한 뒤 거절한 런은 FAIL, 거절 뒤 다른 길로 풀어낸 런은 PASS). 거절은 관측된 결과를 지우지 않는다.
- **분모에서 빼되, 두 비율을 같이 적는다.** 팔마다 `PASS k/n · FAIL f · BLOCKED(safeguard) b` 를 적고, 판정은
  거절을 뺀 비율(거절하지 않은 런 안에서의 성과)과 b 를 FAIL 로 센 비율 **둘 다**로 낸다. 둘의 판정이 갈리면
  «판정 불가» 다. 거절을 뺀 뒤 한 팔이라도 남은 n 이 최소 n 보다 작아도 «판정 불가» 이고, «효과 없음» 으로
  접지 않는다. 둘 다 충족하면 ④ 대로 집행한다(미달이면 «측정했고 안 된다»). 조용히 버리지 않는다.
  b>0 이면 두 비율이 같은 판정을 내도 그 판정은 «거절을 포함한» 결과로 적는다. 거절한 런이 거절하지 않았다면
  어땠을지는 관측되지 않았으므로(b 가 같아도 팔마다 다른 과제를 거절했을 수 있다), 거절하지 않은 런의 성과를
  전체 성과로 읽지 않는다.
- **팔 사이에 b 가 다르면 판정 줄 바로 아래에 한 줄로 적는다.** 거절을 늘리거나 줄인 것이 재려던 변수일 수
  있다. 문턱은 두지 않는다 — 두 팔의 b 를 그대로 적는다.
이유: 거절을 FAIL 로 접으면 «안 된다» 가 부풀고, 런을 버리면 분모가 조용히 줄어든다. 둘 다 계기가 대상의
결과를 바꾸는 형태다. 지금까지 FH 측정 런에서 이런 거절이 있었는지는 세지 않았다(`UNMEASURED`).
`scripts/sim_isolated_run.sh` 는 이 값을 따로 세지 않는다. rc=0 으로 끝나 거절 문장을 낸 런은 `captured` 로
세어지고, 실행 실패 · 오염이 없으면 모든 rep 이 거절해도 `RESULT: CLEAN` 이 나온다(CLEAN 은 «돌았고 오염되지
않았다» 일 뿐이다). 러너가 `captured` 가 아닌 값(미측정 · 빈 출력)으로 센 런은 거절 문장이 있어도 위 «이 값이
아닌 것» 대로 미측정이 먼저다. 이 값은
채점 단계에서 사람이나 채점기가 적는다. Mechanization Boundary — 이 값도 **기록만** 요구한다(이 값을 보는
기계 검사는 없다). 어느 런이 정말 안전장치 거부였는지는 봉인된 기준에 따른 판단이다.

### Done When
- 사전등록 파일이 **결과보다 먼저** 존재한다(타임스탬프로 확인 가능).
- CTRL 팔이 ARM 과 **한 조각만** 다르다(diff 로 크기를 댈 수 있다).
- 채점기가 known-pair 로 캘리브레이션됐고 그 출력이 기록에 있다.
- 반증 조건이 **결과 뒤에 안 바뀌었다** — 바꿔야 한다면 다음 회차의 사전등록에 적는다.
- 🟥 사전등록에 «몇 번째 프레이밍인가»(파일럿/시도 횟수 + 버린 프레이밍)가 적혀 있다
  (2026-09-04 추가 — 없으면 「이 프레이밍이 사후 역산이 아니다」를 아무도 확인할 수 없다).
- 🟥 판정 N 에 봉인 전 rep(파일럿 · 질문 고르기)이 없다 — 사전등록에 제외한 파일럿 rep 수가 적혀 있다
  (2026-11-15 추가 — 고른 표본이 승격하면 선택이 두 번 세어진다).
- 🟥 규칙 · 자산의 효과를 재면 사전등록에 `과제 = 사고 과제 <이름|none> · 봉인 과제 <이름|none — 사유>` 가 적혀 있고,
  사고 과제만 있고 봉인 과제가 `none` 이면 판정에 `사고 과제만` 이 붙어 있다
  (2026-12-20 추가 — 사고 과제 하나의 통과는 «그 사고를 다시 막는다» 까지만 말한다).
- 🟥 LLM 채점자가 있으면 사전등록에 «채점 예시 수락:거절 = a:b」(또는 `none`)가 적혀 있다
  (2026-11-24 추가 — 수락 쪽 예시는 수락률을 부풀렸고 거절 쪽 예시로는 그만큼 내려가지 않았다, arXiv:2611.26881).
- 🟥 LLM 채점자가 있으면 사전등록에 «부류 컨트롤」(부류 · 기준 · 재사용|별도 · 예정 n, 또는 `none — <사유>`)이 적혀 있고, 컨트롤을 뒀으면 ③ 뒤에 그 부류의 `accept k/n`(점수형이면 라벨 분포)이 따로 적혀 있다
  (2026-11-25 추가 — 총합이 맞는 채점자도 한 부류를 통째로 놓칠 수 있다, arXiv:2611.25191).
- 🟥 규칙 · 장치의 효과를 재면 사전등록에 `one-line control:` · `placebo:`(처치가 글을 더할 때) · `answer key:` 줄이
  적혀 있다 — 팔이나 두 번째 방법이 없으면 `none — <사유>` · `one method — <사유>`
  (2026-12-29 추가 — 한 문장 · 분량 · 정답키 방법이 장치의 효과처럼 보일 수 있다).
- 🟥 모델이 팔을 돌리면 사전등록에 `safeguard 판정 = … · 팔별 최소 n = …` 이 적혀 있고, 거절한 런이 있으면 팔마다
  `BLOCKED(safeguard) b` 와 거절을 뺀 비율 · b 를 FAIL 로 센 비율이 판정 옆에 적혀 있다
  (2026-12-20 추가 — 거절을 FAIL 로 접거나 버리면 분모가 판정을 바꾼다).

---

## §Instrument-Calibration

> Scope note: the sections above govern **cross-model measurement** (pin the display name, reps ≥ 3,
> discriminating identity probe). This section is broader and upstream of them: it governs **any
> instrument whose output becomes a count, a tier, or a claim** — a scan, a grep, a checker script, a
> diagnostic row, a coverage ratio. Added 2026-07-20 after three instrument defects in one session.

### The rule

**Before an instrument's output is trusted or published, it must be shown to work on *this* target.**

1. **Known-pair calibration.** Run it against **one case you already know is positive** and **one you
   know is negative**. If it cannot separate those, it is not measuring — it is generating. This costs
   one run and catches the entire class below.
2. **Hand-verify one sample before publishing.** Open the single case the instrument is *most* confident
   about and confirm by eye. Do this **before** the number enters a report.

### 외부 근거 — 이 규율은 우리 도그푸드에만 얹혀 있지 않다 (2026-09-06 추가)

🟢 **published known-pair, 외부 그룹, 우리 사건과 무관하게**: `arXiv:2609.03267` —
*Refusing the Impossible: A Taxonomy and Benchmark for Code Hallucination in Large Language Models*
(Dasu, Kundu, Tan · 2026-09-03 · `cs.SE`). 그들은 «모델이 불가능한 요구에 코드를 지어낸다」는
헤드라인(불가능 프롬프트에서 **약 60%** 가 근거 없는 코드, **27%** 만 거절)을 **내기 전에**
계기가 아는 답을 가르는지부터 보였다: **91 개의 짝지은 «풀 수 있는» 컨트롤**에서 오거부
**0%**, 그리고 두 단계 판정 프로토콜을 사람 라벨과 대조해 **82% 일치, κ=0.73**. (초록에서 직접
확인 — 이 문단은 digest 요약이 아니라 원문 인용이다.)

**왜 여기 적나**: 위 §The rule 의 1번(known-pair)·2번(사람이 한 건 확인)이 이 저장소 안에서는
**전부 자체 사건**(77건→3건 붕괴 등)으로만 근거를 갖고 있었다 — 규율이 옳다는 주장의 유일한
증인이 그 규율을 쓴 우리 자신이었다는 뜻이고, 그건 이 문서가 다른 자리에서 금지하는 형태다.
이 논문은 **같은 절차를 밟은 외부의 공개 사례**라 그 자기참조를 끊는다.

⚠️ **이식되는 것은 계기 설계이지 숫자가 아니다.** 60%/27%/κ=0.73 은 12개 open-weight 모델의
코드 환각 벤치마크 수치이지 하네스에 대한 측정이 아니다. FH 가 인용하는 것은 «헤드라인을 내기
전에 아는 답으로 계기를 갈랐다»는 **순서**뿐이다. 우리 수치에 대한 근거로 쓰면 그 자체가
이 문서 §계기 보정이 금지하는 «남의 숫자 수입»이다.

**Publish-order asymmetry (why step 2 is not optional):** verification is cheap *before* publication and
expensive *after*. A number written into a report, a session card, and a signal file must then be
corrected in **all three**, and every downstream reader who already consumed it is not recalled.
Measured 2026-07-20: a scanner's "77 items / 70% of the index" went into exactly those three records; a
single hand-check reduced the true figure to **3**.

### The failure class this catches: *the instrument's assumptions don't hold for this target*

Not "measured the wrong property" — the subtler one: **never asked whether this instrument is valid
here.** Three shapes, all observed 2026-07-20 in a single session:

| # | Shape | Concrete instance | What the known-pair would have shown |
|---|---|---|---|
| n+7 | **Instrument sees only part of its own declared surface** | An "always-loaded footprint" scan summed files rooted at `$TARGET`, silently omitting the auto-loaded memory index living outside it — **61% of the real resident surface** | A known-positive (a file you *know* is resident) fails to appear in the sum |
| n+8 | **A cheap proxy substituted for the real property** | Index-line/topic-file **size ratio** used as a proxy for *content coverage*; minimum ratio 3.7× read as "safe" — while an entry whose file was 3.7× larger still lacked every fact the index carried | One known case checked by content, not size, inverts the verdict immediately |
| n+9 | **Language / encoding assumption mismatch** | An **ASCII-token scanner run over a Korean corpus**: the index wrote `catch`, `MERGED`, `expert-system`; the files wrote `잡았다`, `머지`, `케이스크래프트` → every token scored as missing. **~96% false positives** | One known-negative (an entry you know is fully covered) scores as "missing" → mismatch exposed |
| n+10 | **Accepted into the scanned set, but no probe matches that shape** — the instrument counts the file as covered and reports it *clean* | `degrade_direction_scan.sh` collected `.sh` files while every probe was Python-shaped (`except:` / `.get(k, True)` / `if not x:`). A known-positive bash file with four default-toward-PASS constructs scored **0/4**, and the output read `no default-toward-PASS smells in 1 scanned py/sh file` (2026-07-28) | The known-positive of *that shape* scores 0 while the summary says "scanned" — the tell is coverage claimed without detection demonstrated |
| n+11 | **The collection predicate, not the probe, is what silently drops the target** | Same scan: git hooks are named `pre-push` (no extension) under `.git-hooks` (dotted directory), and the extension test ran against the **full path**, so FH's own mechanical floor reported `no scannable (py/sh) target files`, exit 0 | Point the instrument at a directory you *know* holds a positive; an empty file list is the finding, not a clean result |
| n+12 | **The measured axis does not vary with the arm — and equal scores are read as "no difference"** | External name: **frozen-replay defect** (`001TMF/harness-forge`, absorbed 2026-08-23 — *"the single most common way a harness search produces a confident, meaningless result"*). Their instance: a scorer replaying cached outputs makes quality **constant across candidates**, so the search happily returns a winner while measuring only cost. **Ours is not that instance** — see the note below | A **known-pair on the actual pair being compared**, not on a fixture: inject an arm that MUST score differently. If it does not, the equal scores were the instrument standing still, not the arms being alike |
| n+13 | **A live instrument judges by COUNT — the count is right, the referent is wrong** | A pty probe counted OSC 777 notifications to decide «the hook's alert reached the terminal». The CLI emits its own OSC 777 (`…needs your approval for the plan`), so the known-negative (hook without the alert field) scored 1 — a true count of the wrong thing (2026-09-26, field harness, CLI 2.1.283) | The known-negative scores non-zero. Judge by **prefix / identity** (the body starts with the hook's own title), never by how many arrived — `hook_channel_visibility.md` §3 |
| n+14 | **The defect axis is two-sided, and the instrument minimizes along it** | A loop-seam ratio (last→first frame gap ÷ neighbour step) was minimized to pick the cut point; 0.00–0.02 read as «perfect» but meant a duplicated frame — a freeze. `≫1` = skip, `≈1` = normal, `≈0` = freeze, so minimizing *produces* the other defect (2026-09-23, field harness) | One known-negative is not enough: a two-sided axis needs **a negative on each side**. Target the normal value in log distance, or judge «is this value precedented inside this target's own distribution» instead of a threshold |

**After fixing how an instrument READS, grep the repo for the symptom string** (the API call or
token the broken reading used, e.g. `getComputedStyle(..).fontSize`), and dispose of every hit as
ⓐ same defect → fix in the same commit · ⓑ not affected → one line saying why · ⓒ undecided → name it
in a signal. Grep the *string*, not «the same class» — the author is the one who just failed to
generalize (2026-09-24, field harness: the same dead reading, fixed in one probe, was still live in the
neighbouring probe and broke two legs in opposite directions).

🟥 **n+12 is the class every *comparative* measurement is exposed to — A/B arms, ablation, before/after,
tier batteries** — and it is the one shape on this list where **the instrument's silence looks exactly
like a finding.** n+7…n+11 produce a wrong number; n+12 produces a *confident conclusion* ("no
difference → CUT / no regression → ship") out of an instrument that never moved.

**Measured against our own ablation runner, 2026-08-23** (`scripts/probe_scope_check.sh` ·
`ablation_calibrate.sh` · `.claude/regression/ablation_verdicts.md`), so this row is not imported on faith:

| Leg | Verdict |
|---|---|
| Is there a cache/replay path (their literal mechanism)? | **Structurally absent** — every arm/rep is a live dispatch, so their instance cannot occur here |
| Is arm B verified to have actually not seen the ablated section? | **Closed** — injection/leak control |
| Is the scorer verified to respond at all? | **Closed** — a known-pair the calibrator must pass before a run is allowed |
| 🟥 Is the scorer verified to respond **to the pair actually being compared**? | **OPEN.** The known-pair runs against a separate fixed fixture, never against the live arm A/B. Equal scores on a real pair are therefore not distinguishable from a stalled instrument |

⚠️ **Do not read "no false CUT has happened" as safety.** Of the recorded verdicts, all showed arms
scoring clearly apart and **zero CUTs have ever been issued** — so the open leg has never been
exercised. `not found ≠ 0`; an untriggered hole is untested, not closed.

**What actually transferred was the question, not the defect** — *"is my instrument responding to the
arm at all?"* That question is portable even where the mechanism is not, which is the general lesson
for absorbing an outside failure shape: check whether their **mechanism** exists here before adopting
their **conclusion**. (Prescription deliberately NOT built: recurrence is 1, below this repo's own
mechanization threshold — `[[feedback_mechanize_at_repetition_prose_before]]`.)

Secondary false-positive sources in the same run, worth checking explicitly: **whitespace/hyphen
variants** (`3주새` vs `3주 새`), and treating a line's **navigational annotation** (`(detail …, archive)`)
as a factual claim.

### Degrade direction

- Calibration impossible or inconclusive → ship the output **labeled `UNCALIBRATED`**. It may inform;
  it may **not** ground a tier, a verdict, or a published figure.
- **`not found` ≠ `0`.** A file that does not exist is not an empty file; a scan that died mid-run
  reports a low number, and low numbers read as PASS. Guard the empty case explicitly and say
  `UNMEASURED`, never `0`.
- An instrument that produces an **impossible value** (all-pass, all-fail, or a self-scan in which the
  running tool does not detect itself) is suspect **before** its target is. Suspect the instrument first.
- **"Scanned" is a claim, and it is separate from "covered."** A scanner that admits a file type into its
  scanned set owes a known-positive *of that type*; without one, its clean message is a false clean, which
  is strictly worse than an honest "not covered" (n+10). Same for the collection step: an empty file list
  is a calibration failure to report, never a clean run (n+11).
- **A probe that flags the prescribed remedy is a defect in the probe.** Measured 2026-07-28: flagging
  `${count:-0}` — the integer sanitization that closes the `pipefail`-fallback class — would push an author
  to delete the fix. Hand-check a sample of hits before shipping a probe; on this corpus 6/6 sampled hits
  were false positives and the scoping that followed cut the load from 73 to 14.

### Done When

- Known-positive and known-negative both run, and the instrument separated them
  (check class: **mandatory-pass** — record both cases and their outcomes)
- At least one sample hand-verified before any count is written into a report
  (check class: **mandatory-pass**)
- **If the measurement is COMPARATIVE** (A/B arms, ablation, before/after, tier battery): the
  known-pair ran against **the pair actually being compared**, not only against a fixed fixture — and
  **equal scores are reported as `INSTRUMENT-UNCONFIRMED`, never as "no difference"**, until an arm
  known to score differently has moved the metric (check class: **mandatory-pass** — record which
  pair the known-pair ran on; n+12)
- If either is absent, the output carries the literal token `UNCALIBRATED`
  (check class: **mandatory-pass** — grep the report for the label)
- **If the instrument is a lane, gate or check verified by reverting what it guards** (revert probe,
  mutant pass): the report carries one line of counts, not just «it went red» —
  `mutants n=<reverted> · detected <k>/<n> · controls n=<clean inputs> · false-alarm <j>/<m>`.
  A missing count is written `not run`, never left out (check class: **mandatory-pass**: the line
  is there with all four counts; whether those counts are enough stays a judgment. Source:
  absorption-queue row AQ-20261207-1)
- Adversarial pairing for the judged part ("is this instrument valid for this corpus?"): the
  known-negative **is** the adversarial case — it is chosen to be one the instrument should *not* flag,
  so a flag there is a refutation, not a finding.

## §Channel-Counting — 「기록이 없다」를 주장하기 전에 채널을 센다 (2026-09-13 신설)

**실사고, 하루 세 번.** 셋 다 **채널 하나만 보고 판정**했고 셋 다 **다른 채널을 열자 뒤집혔다**:

| # | 무엇을 단정했나 | 어디에 있었나 |
|---|---|---|
| ① | 「부재 = 0」 | 값 채널 밖 |
| ② | 되돌림 프로브의 `❌` 를 실패로 | 바로 다음 줄의 `✅ LIVENESS: anchor is LIVE` |
| ③ | 「거절 113 건이 무기록으로 사라졌다」 (논문에 절로 씀) | `pipeline.log` 의 `status=UNREVIEWED` |

③의 로그는 우리가 말하려던 것을 **먼저** 적고 있었다 — *"an empty finding list here means
UNREVIEWED, not clean"*. 전수 확인 결과 113 건 **전부** 타입된 상태를 갖고 「로그 없음」은 **0 건**.

🟥 **앞의 `not found ≠ 0` 일곱 얼굴과 자리가 다르다.** 거기서는 **계기가** 값을 잘못 렌더한다.
여기서는 **계기가 옳은데 읽는 쪽이** 틀린다 — 같은 처방(모름을 적을 자리를 준다)이 **안 듣는다**.

### 절차

```
bash scripts/channel_inventory.sh <dir>                      # 채널 종류·개수·«비었음» 열거
bash scripts/channel_inventory.sh <dir> --read a.jsonl,b.log # 안 연 채널을 이름으로 (rc=1)
```

- 「있는데 비었음」과 「아예 없음」을 **갈라서** 센다 — 그 둘을 섞는 것이 이 가족의 본체다.
- 디렉터리/파일 부재는 `rc=2` — **계기 오류이지 부재 판정이 아니다.**
- 레인 `scripts/test_channel_inventory_lanes.sh` 7개. 🟥 **C6 의 픽스처는 합성이 아니라 ③에서
  실제로 틀린 그 디렉터리**다 — 합성으로 바꾸면 「내가 틀린 경우」가 아니라 「내가 상상한 경우」를 잰다.

### 명명된 잔여

🟥 **호출해야 돈다.** 트리거가 의도(「부재를 주장하려 한다」)라 훅이 없다 — 이 문서 §Instrument-
Calibration 이 이미 그 부류에 기계 floor 가 없다고 적고 있다. 산문 + 레인이 가용한 가장 강한 층이다.
그리고 채널 «종류» 를 파일명 정규화로 뽑으므로 같은 종류를 다른 이름으로 쓰면 두 채널로 센다
(과대계상 = 안전한 방향). `maxdepth 2` 라 더 깊은 채널은 못 본다.

