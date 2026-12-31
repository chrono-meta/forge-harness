<p align="center">
  <img src="https://raw.githubusercontent.com/chrono-meta/forge-harness/main/docs/banner.png" alt="forge-harness — Forge your projects, pass them through, faster. Quality is the lever — speed is the result." width="680">
</p>

<p align="center">
  <a href="https://arxiv.org/abs/2609.04218"><img src="https://img.shields.io/badge/arXiv-2609.04218-b31b1b.svg?logo=arxiv" alt="arXiv:2609.04218 — the FH governance paper"></a>
  <a href="https://github.com/walkinglabs/awesome-harness-engineering#coding-agent-harnesses"><img src="https://awesome.re/mentioned-badge.svg" alt="Mentioned in Awesome Harness Engineering"></a>
  <a href="https://github.com/VoltAgent/awesome-agent-skills#community-skills"><img src="https://img.shields.io/badge/listed_in-awesome--agent--skills-0ea5e9.svg?logo=awesomelists" alt="Listed in awesome-agent-skills"></a>
  <a href="https://github.com/marketplace/actions/fh-gate-typed-ai-code-review-verdict"><img src="https://img.shields.io/badge/GitHub_Action-marketplace-2088FF.svg?logo=githubactions" alt="GitHub Actions Marketplace — fh-gate"></a>
  <a href="https://www.npmjs.com/package/@chrono-meta/fh-gate"><img src="https://img.shields.io/npm/v/@chrono-meta/fh-gate.svg?color=cb3837&logo=npm" alt="npm"></a>
  <a href="https://www.npmjs.com/package/@chrono-meta/fh-gate"><img src="https://img.shields.io/npm/dt/@chrono-meta/fh-gate.svg?color=3fb950&logo=npm&label=downloads" alt="npm total downloads"></a>
</p>

<p align="center">
  <b>English</b> · <a href="README.ko.md">한국어</a> · <a href="README.zh.md">中文</a> · <a href="README.ja.md">日本語</a>
</p>

# forge-harness (FH)

**FH is a meta-harness for [Claude Code](https://github.com/anthropics/claude-code): it helps you build harnesses and skills — the rules, gates and memory a project needs — and checks them before they ship.**

A *harness* is what you wrap around an AI agent in one project so it stops needing the same instructions
every session: rules it follows, checks that block bad changes, and a record of what it learned. A
*meta*-harness is the one that builds and verifies those, project after project.

> Stop re-explaining your rules to your agent. Put them in the project.

<!-- The line above was chosen, not drafted. Its companion — «quality gates that catch you, not just your
     agent» — sat below it as a centered line until 2026-11-07 and now lives as one sentence with its evidence in
     «Who it is for». Before rewriting either, read docs/ETHOS.md §"Who this line is for". -->
## Who it is for, and what you get

For people who use Claude Code (or another coding agent) on real projects and are tired of repeating
themselves or of finding out too late that a change was wrong. You get three things:

| You get | In practice | Evidence |
|---|---|---|
| **A gate before merge** | A diff is judged *before* it lands, and the verdict names what the change lost. The verdict is a typed value (`PASS · PENDING · BLOCKED · ESCALATE`), not text you grep. It works on your own code, not only an agent's. | Demo GIF below · a run on code someone else wrote and a planted-hole test, with sample sizes: [Evidence](#evidence) · method and controlled ablation: [arXiv:2609.04218](https://arxiv.org/abs/2609.04218) |
| **Memory that carries over** | `tracks/` keeps what each session learned, so session 2 starts where session 1 stopped. | At session end the card in `tracks/_meta/` is updated, and the next session starts from it ([`CLAUDE.md`](CLAUDE.md) §Session Wrap-up). |
| **Someone who picks the check for you** | Say "diagnose this project" or "accelerate this project" and you get a ranked list of what to fix or install. Nothing is changed until you approve each item. | The procedure is in [field_harness_diagnostic.md](knowledge/shared/harness-core/field_harness_diagnostic.md). Each item lands only after you approve it |

The gates catch you, not only your agent: on 2026-08-22 they blocked the author of FH seven times, and the author caught none of those first ([one day of gate blocks](docs/GATE_DAY.md)).

How this differs from the usual idea of a harness — what FH adds, and what it costs: [How FH differs](docs/HOW_FH_DIFFERS.en.md).

<p align="center">
  <img src="https://raw.githubusercontent.com/chrono-meta/forge-harness/main/docs/demo/gate-block.gif" alt="regression guard blocking a change that dropped a Done When section, then passing once it is restored" width="820">
</p>
<p align="center">
  <sub>Recorded from a real run of the guard (not a mock-up; the script that regenerates it is linked below): an agent “tidied up” a skill spec (<code>SKILL.md</code>) and dropped its Done When section. The guard BLOCKs and names the missing section; put it back and it returns PASS and the cleanup ships unchanged.<br>Regenerate: <code>brew install vhs &amp;&amp; vhs docs/demo/gate-block.tape</code></sub>
</p>

## Quick start

Pick one door. They install differently and give you different things.

Door ① — just the gate. No clone, no plugin, no Claude Code session.

```bash
cd your-repo && npx --package @chrono-meta/fh-gate fh-gate     # reviews the git diff of the current repo
```

It finds your changed files from git (commits ahead of `main` and staged files; with no commits ahead, unstaged and new files too), sends them to a review backend, and prints a verdict
(`FH_GATE_VERDICT: PASS | PENDING | BLOCKED | ESCALATE`) plus an exit code. A PASS counts only if the review actually ran: a backend that never answered, a dry run, or an unknown exit code is not a PASS, and the GitHub Actions step fails on it by default. Needs Node ≥ 16 and one backend
CLI installed and logged in: `claude` (default) or `codex` (`FH_BACKEND=codex`). Use it in CI, a pre-commit
hook, or beside another agent. A GitHub Actions step exists too — see [Run the gate](docs/REFERENCE.md#run-it-outside-claude-code--the-fh-gate-cli).

**What a run costs and does.** Each run sends the changed files to the backend CLI you are logged in to and makes
one review call there, billed or counted against that account like any other call (`FH_BACKEND=cross` makes up to two, and the
opt-in layers add more). `FH_DRY_RUN=1` prints the prompt and calls nothing (exit 12). The gate's execution layer, which runs
your repository's own scripts in a copy (not a sandbox: never on untrusted changes), is off unless you set `FH_GATE_EXEC=on`. The default review call itself can only read:
on `claude` it gets Read, Glob and Grep and nothing else (no shell, no writes, no MCP server, no skill or command);
on `codex` it runs with `-s read-only`. On `claude`, the project settings, hooks, `CLAUDE.md` and `.claude/rules` of
the checkout under review are not loaded for that call (it runs with `--setting-sources user`). On `codex`, the
checkout's `AGENTS.md` is not sent (`-c project_doc_max_bytes=0`), and your codex `config.toml` is not loaded
(`--ignore-user-config`). Measured on codex 0.164.0: a checkout your codex config trusts then did not start the MCP
servers its `.codex/config.toml` declares (its project hooks and `.rules` were not measured). Nothing else in your
`config.toml` applies to the review call either, including its MCP servers, login-storage, analytics and telemetry
settings. So that the review is not silently sent somewhere else, fh-gate first reads that file as text. If it mentions
where requests go (`model_provider` other than `openai`, `model_providers`, `openai_base_url` or `chatgpt_base_url`),
it does not send the review: it exits 10 and names the key. Any mention counts, even in a trailing comment, and so
does an escaped key (`\u`, `\U`, `\x`). It also exits 10 if the file cannot be read. The opt-in `FH_REVIEWER=code-review` call is not read-only
(it keeps git's read commands); use it for trusted changes only. It also does not work yet: headless `/code-review`
does not return the structured object fh-gate needs (measured 0/11 on claude 2.1.330: 0/5 through fh-gate, 0/6
direct), so `FH_REVIEWER=code-review` currently always exits 10.

**Which exit codes fail a CI step.** Run as a plain step (`npx … fh-gate`), every non-zero exit fails it — including
1 PENDING (B-grade findings: proceed with care), as well as 2 BLOCKED, 3 ESCALATE, 10 harness error, 11 argument error (also a lone `--help` or `--version` under CI; for a deliberate call use `CI= fh-gate --version`)
and 12 dry run. The GitHub Action maps them instead: by default it fails on BLOCKED, ESCALATE, HARNESS_ERROR,
ARG_ERROR, DRY_RUN and an unknown code, and lets PENDING pass (its `fail-on` input).

Door ② — the whole harness, inside Claude Code.

```bash
claude plugin marketplace add https://github.com/chrono-meta/forge-harness.git
claude plugin install -s user fh-meta@forge-harness
git clone https://github.com/chrono-meta/forge-harness.git ~/projects/forge-harness
cd ~/projects/forge-harness && claude          # then type: hi   (or 안녕 · こんにちは · 你好)
```

1. Open the cloned folder in Claude Code (the `cd … && claude` line).
2. Say hello. In a fresh clone FH reads the checkout, sees no session files, and opens a short
   menu for new users: *create your first project · map an existing project · read the guide*. It also
   tells you if the install wizard has not run yet.

   <img src="https://raw.githubusercontent.com/chrono-meta/forge-harness/main/docs/demo/door2-menu.gif" alt="typing hi in a fresh forge-harness clone; FH reads the checkout, opens the new-user menu, and warns that the install wizard has not run yet" width="760">

3. Take one win in the same session. Say «Connect a project» (FH scans `../` for git repos and
   creates `tracks/{project}/`), then «accelerate this project» (ranked, approval-gated plan) or
   «run /context-doctor» (token-waste scan). For full setup, run `/install-wizard`: items are
   approved one by one (the hooks are one yes/no for the whole list) and a decline is recorded.

**Taking it off again.** From the FH clone, `python3 scripts/fh_detach.py --project <the project you ran the
wizard in>` prints what the wizard wrote for that project; add `--apply` to undo it. Other projects keep FH. Add
`--machine` to also remove what every project shares: the `~/.zshrc` block and the FH clone's own hooks and
`core.hooksPath` (without it they are listed as kept). Another project you ran the wizard in needs its own `--project` — detach those
first and run `--machine` last. Changed in 3.32.0: before that, `--apply` removed the shared setup too. If `--project`
is the FH clone itself, its own hooks count as that project's and go without `--machine`. `--plugin` also runs
`claude plugin uninstall fh-meta@forge-harness` and removes the `forge-harness` marketplace entry. A hook counts
as FH's only when every field equals a shipped snippet entry (or the wizard's companion-store hook form) — so one you wrote yourself survives unless it is
identical to FH's — and anything FH-like that does not match is listed for you to look at (exit 1). Installed
the plugin only, with no clone? Run `claude plugin uninstall fh-meta@forge-harness`. Door ① leaves only its verdict records,
files named `governance_log_<date>.yaml`, in `~/.fh/logs/`, or in your repo's `tracks/_meta/` if it has one (delete those files when you no longer want them) and npm's own `npx` cache.

Requirements. Door ② needs the Claude Code CLI (`claude --version`). Door ① needs Node and a `claude` or
`codex` CLI, not a Claude Code session. One of FH's own gates (the test suite in a clone) additionally
needs Python + PyYAML (`python3 -m pip install --user pyyaml`) and fails closed without it.
Not sure which door? Start with ①: one command and no global install. Door ② is a larger install that
also ships the `fh-gate` CLI ([`CHEATSHEET.md`](CHEATSHEET.md)); nothing you learn in ① is wasted.

Plugin-only (no clone) works but is partial: you get skills and agents, not the `CLAUDE.md` governance
or the `tracks/` memory. First-time walkthrough in Korean: [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md).

## How it works, in one picture

This is the intended flow. Which steps are enforced by code and which by rules the AI is told to follow is
in the "What FH does, and how far it goes" table below and in [`docs/map/FH_MAP.md`](docs/map/FH_MAP.md).

```mermaid
flowchart TD
    A["You say what you want<br/>(plain language)"] --> B["FH reads the intent"] --> C["Forges it into one of two forms"]
    C --> R1["Rules an AI follows<br/>(CLAUDE.md, skills)"]
    C --> R2["Code that needs no AI<br/>(hooks, gates, scripts)"]
    R1 --> S1
    R2 --> S1
    subgraph G["Every change to the harness passes through"]
        direction TB
        S1["1. Write down what counts as success and what it never does, *before* designing"] --> S2["2. Try it from several independent angles<br/>(another model family, another repo's view)"] --> S3["3. Attack it until what is left is sound, then ship"]
    end
```

If the diagram does not render: you say what you want → FH reads the intent → forges it into rules an AI follows or code that needs no AI → (every change) 1. write down success and what it never does first → 2. try it from independent angles → 3. attack it until what is left is sound, then ship.

- Irreversible steps (publish · delete · rewrite history) stop and ask a human
- What a check could not measure is reported as "not measured", never as 0
- What each session learned is written to `tracks/`, and the next session starts there

The hub (this repo) holds shared `knowledge/` and per-project `tracks/`; each project you connect points
back to it. Full map, every node a real path: [`docs/map/FH_MAP.md`](docs/map/FH_MAP.md) (interactive:
[chrono-meta.github.io/forge-harness](https://chrono-meta.github.io/forge-harness/)).

## Three beliefs

1. Quality is the lever; speed is the result. Work that has survived one cold pass needs less rework afterwards. FH is built on that hypothesis.
2. The author is the worst reviewer. After building with an AI you are its advocate, so the check that
   counts is one by a reviewer who never saw your reasoning — [`docs/WHY.md`](docs/WHY.md).
3. Machines at irreversible edges; judgment left open. Block where undoing is impossible, and
   admit what you did not measure — [`docs/ETHOS.md`](docs/ETHOS.md).

## What FH does, and how far it goes

| What it does | How far it goes |
|---|---|
| Judge a diff before merge and name what it lost | A front stage that makes what reaches a human smaller and sharper. Anything that only shows up when the thing runs on a real screen with real state is checked by a person |
| Block commits and pushes through git hooks (rules, scripts, deletes, force-push) | Blocks commits and pushes in any checkout where the hooks are wired. Client-side hooks can be stepped over on purpose with `--no-verify`, so the last line of defence is server-side ("main is PR-only" plus required CI checks). The pre-commit hook is for developing FH itself; in your own repo, use door ① |
| Carry a project's lessons into the next session | Through the session card and records. Parts that run as written rules, such as matching your language in the greeting, vary by model, and are being tuned against measurements |
| Run a review through another model family (Codex, Gemini, local) to catch what one family misses | Outside Claude Code, the git-hook gate and `AGENTS.md` onboarding work (measured on Antigravity 2026-10-12, 3/3), and `fh-gate` also runs on a Codex backend. Hook-driven session automation is still Claude Code only ([`docs/codex-compat.md`](docs/codex-compat.md)) |
| Build a harness for a project from a short request | The incubator has emitted one tool through its formal flow, and that tool was wired into its target harness and ran on real data (2026-08-21). Emitting whole harnesses is the next step |

## Evidence

- A real third-party diff (2026-05-31). `fh-gate` on OpenCode's AI-written `permission/arity.ts`
  (163 lines, CI green): verdict BLOCKED on two A-grade findings CI had missed.
- Another runtime (2026-10-12). In Antigravity CLI (Gemini) sessions, greeting onboarding and the git-hook gate each worked 3/3.
- A formal incubator emit (2026-08-21). Chamber run #15 emitted a tool through the formal flow (order-witnessed), which then ran on real data in its target harness (one formal emit so far).
- Planted holes, model held fixed (2026-07-14). Eight fail-open holes written by two other models.
  Plain review 5/8 (2 of those the wrong bug) · + FH's degrade-direction lens 6/8 · + a second model
  family 8/8, 0 false alarms (single draw). Both single-model runs
  missed the *same* two holes, and the second family caught both. Method in [`ship_readiness_gate.md`](knowledge/shared/harness-core/ship_readiness_gate.md); more runs in [`docs/OUTPUT_EVIDENCE.md`](docs/OUTPUT_EVIDENCE.md).
- Maturity is graded, not claimed. Each of the five identities named below carries a dated grade, with its grounds, in
  [`ship_readiness_gate.md`](knowledge/shared/harness-core/ship_readiness_gate.md).
- Counts on this page are the skill folders and agent files under `plugins/`, counted 2026-11-30: 55 skills · 14 agents
  from this repository (`fh-meta`, `fh-commons`, `fh-qp`, `fh-preprep`, and 6 skills in the opt-in
  [cartridges](docs/cartridges/README.md) `cart-*`), 49 skills · 14 agents in the npm package, which leaves the
  cartridges out. Phrasebook: [`CHEATSHEET.md` §12](CHEATSHEET.md#12-skills--agents--what-each-does-and-what-to-say).

## Words you will meet once you use it

You do not need these to start. They name how FH is built, so you can look them up when the greeting or a
gate uses one. Definitions here are one-liners; the canon is [`fh_three_layer_canon.md`](knowledge/shared/harness-core/fh_three_layer_canon.md).

| Term | One line | Read more |
|---|---|---|
| **Three-stage process** | The order FH work runs in: define success first → parallel, decorrelated attempts → burn it on six axes. Speed comes out the end. | [`ETHOS.md`](docs/ETHOS.md#the-forge) |
| **Four engines** | The cores output comes from: `judgment-circuit` · `ship-gate` · `context-continuity` · `external-grounding`. | canon above |
| **Five identities** | The shapes the skills clump into: harness cluster · project incubator · governance gate · frontier absorption · amplifier. Graded per identity. | [`docs/IDENTITIES.md`](docs/IDENTITIES.md) · [`ship_readiness_gate.md`](knowledge/shared/harness-core/ship_readiness_gate.md) |
| **Six-axis verification** | Six ways to review, split by *what the reviewer was given*: other model family · target's own canon · isolated grounding · third-party repo · first real use · revert-and-observe. You pick, not run all six. | canon above |
| **Decorrelation** | Making two checks fail *differently*, so what one is blind to another sees. | [`docs/REFERENCE.md`](docs/REFERENCE.md) |

Other terms: [`GLOSSARY.md`](knowledge/shared/GLOSSARY.md).

## Read next

| If you want… | Go to |
|---|---|
| A first session, step by step (Korean) | [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md) |
| Commands and trigger phrases | [`CHEATSHEET.md`](CHEATSHEET.md) |
| The whole old README (engines, model setup, `fh-gate` flags, skills list, papers) | [`docs/REFERENCE.md`](docs/REFERENCE.md) |
| Use cases and model-tier expectations (Korean) | [`docs/USE_CASES.md`](docs/USE_CASES.md) · [`docs/model_tier_expectations.md`](docs/model_tier_expectations.md) |
| Why it exists / what it believes / the evidence | [`docs/WHY.md`](docs/WHY.md) · [`docs/ETHOS.md`](docs/ETHOS.md) · [`docs/OUTPUT_EVIDENCE.md`](docs/OUTPUT_EVIDENCE.md) |
| Contribute | [`docs/CONTRIBUTING.md`](docs/CONTRIBUTING.md) |
| AI operating rules / runtime entry | [`CLAUDE.md`](CLAUDE.md) · [`AGENTS.md`](AGENTS.md) |

> This document is for humans. If this is useful, a star helps others find it.
