#!/usr/bin/env python3
"""A/B runner for the ko-tech-writer Step 1-p measurement (see PREREG.md in this folder).

Usage: python3 run_ab.py <outdir> <n_per_arm> [phase]
  phase = all (default) | arms | judge | controls   (controls = judge the known pairs only)
Each model call is a fresh `claude -p --model sonnet --restricted --tools ""` in an empty temp
directory, with CLAUDE_CODE_ENTRYPOINT removed from the environment. Nothing is written into the repo.
Every call result is written to <outdir> as it finishes. A failed call is FAILED_TO_RUN, never a score.
"""
import json, os, random, re, statistics, subprocess, sys, tempfile, pathlib, concurrent.futures as cf

HERE = pathlib.Path(__file__).resolve().parent
SKILL = HERE.parent.parent / "SKILL.md"
ANCHOR = "## Step 2 — 문체 규율"
REPS = 3
CONTROLS = {"KP": "kp_draft.md", "KP2": "kp2_draft.md", "KN": "kn_draft.md", "KN2": "kn2_draft.md"}
SC = {"MATCH": 1.0, "PARTIAL": 0.5, "MISS": 0.0}
BULLET = re.compile(r"^\s*[-*•]\s*(.*)$")


def call(prompt: str) -> dict:
    env = dict(os.environ)
    env.pop("CLAUDE_CODE_ENTRYPOINT", None)
    for attempt in (1, 2):
        try:
            with tempfile.TemporaryDirectory() as d:
                p = subprocess.run(
                    ["claude", "-p", "--model", "sonnet", "--restricted", "--tools", "",
                     "--output-format", "json"],
                    input=prompt, capture_output=True, text=True, cwd=d, env=env, timeout=1800)
            j = json.loads(p.stdout)
            if not j.get("is_error") and j.get("result"):
                return {"ok": True, "text": j["result"], "attempt": attempt,
                        "models": sorted((j.get("modelUsage") or {}).keys())}
        except Exception:  # timeout, bad JSON: retry once, then FAILED_TO_RUN
            pass
    return {"ok": False, "text": "", "attempt": 2, "models": []}


BASE_REV = os.environ.get("KTW_AB_BASE_REV", "80bfb8e6")  # arm A = SKILL.md at the sealed baseline


def skills():
    # Read the baseline from git, not the live file: once Step 1-p ships, the live SKILL.md already
    # contains it and a re-run would compare B against B. (Added after the sealed run; the sealed run
    # read the live file while it was still identical to 80bfb8e6, sha256 b13a1126...)
    rel = SKILL.relative_to(pathlib.Path(subprocess.run(
        ["git", "rev-parse", "--show-toplevel"], cwd=HERE, capture_output=True, text=True).stdout.strip()))
    a = subprocess.run(["git", "show", f"{BASE_REV}:{rel}"], cwd=HERE, capture_output=True,
                       text=True, check=True).stdout
    assert a.count(ANCHOR) == 1, "anchor not unique"
    assert "@@" not in a, "template marker inside SKILL.md"
    step = (HERE / "step_1p.md").read_text().rstrip() + "\n\n"
    return {"A": a, "B": a.replace(ANCHOR, step + ANCHOR)}


ADHERENCE = {  # mechanical: does the work log show the Step 1-p artifacts?
    "card": re.compile(r"논지\s*카드|읽은\s*뒤\s*행동"),
    "skeptic": re.compile(r"반론"),
    "outlines": re.compile(r"개요\s*(?:후보\s*)?[1-4①②③④A-D]|개요\s*비교"),
}


def arms(out: pathlib.Path, n: int):
    sk = skills()
    notes = (HERE / "notes.md").read_text()
    tmpl = (HERE / "prompt_arm.txt").read_text()
    jobs = [(arm, i) for i in range(1, n + 1) for arm in ("A", "B")]

    def run(job):
        arm, i = job
        r = call(tmpl.replace("@@NOTES@@", notes).replace("@@SKILL@@", sk[arm]))
        m = re.findall(r"<draft>(.*?)</draft>", r["text"], re.S)
        draft = m[0].strip() if len(m) == 1 else ""
        work = re.sub(r"<draft>.*?</draft>", "", r["text"], flags=re.S)
        r.update(n_draft_blocks=len(m), chars=len(draft),
                 adherence={k: bool(p.search(work)) for k, p in ADHERENCE.items()})
        (out / f"arm_{arm}{i}.json").write_text(json.dumps(r, ensure_ascii=False, indent=1))
        (out / f"draft_{arm}{i}.md").write_text(draft)
        return arm, i, r["ok"], len(m), len(draft), r["adherence"], r["models"]

    with cf.ThreadPoolExecutor(4) as ex:
        for res in ex.map(run, jobs):
            print("arm", res, flush=True)


def judge_one(text: str) -> dict:
    rt = (HERE / "prompt_reader.txt").read_text()
    gt = (HERE / "prompt_grader.txt").read_text()
    r = call(rt.replace("@@DRAFT@@", text))
    t = r["text"]
    th = re.search(r"^\**주장\**:\s*(.*)$", t, re.M)
    ac = re.search(r"^\**할 일\**:\s*(.*)$", t, re.M)
    lb = re.search(r"길을 잃은 곳\**:\s*\n(.*?)(?:\n\s*\**건너뛸 문단|\Z)", t, re.S)
    if not (r["ok"] and th and ac and lb):
        return {"status": "FAILED_TO_RUN", "reader": t}
    lost = [m.group(1) for l in lb.group(1).splitlines() if (m := BULLET.match(l))]
    lost = [x for x in lost if x.strip() not in ("없음", "")]
    g = call(gt.replace("@@THESIS@@", th.group(1)).replace("@@ACTION@@", ac.group(1)))
    gT = re.search(r"THESIS=(MATCH|PARTIAL|MISS)", g["text"])
    gA = re.search(r"ACTION=(MATCH|PARTIAL|MISS)", g["text"])
    if not (g["ok"] and gT and gA):
        return {"status": "FAILED_TO_RUN", "reader": t, "grader": g["text"]}
    return {"status": "OK", "thesis": gT.group(1), "action": gA.group(1), "lost": len(lost),
            "reader": t, "grader": g["text"], "models": sorted(set(r["models"]) | set(g["models"]))}


def judge(out: pathlib.Path, controls_only=False):
    items = [] if controls_only else [(p.stem.replace("draft_", ""), p.read_text())
                                      for p in sorted(out.glob("draft_*.md"))]
    items += [(k, (HERE / f).read_text()) for k, f in CONTROLS.items()]
    ids = list(range(100, 100 + len(items)))
    random.Random(20261211).shuffle(ids)
    key = {f"X{ids[k]}": items[k][0] for k in range(len(items))}
    (out / "blind_key.json").write_text(json.dumps(key, indent=1))
    jobs = [(f"X{ids[k]}", items[k][1], rep) for k in range(len(items)) for rep in range(1, REPS + 1)]
    jdir = out / "judge"; jdir.mkdir(exist_ok=True)

    def run(job):
        bid, text, rep = job
        f = jdir / f"{bid}_r{rep}.json"
        if f.exists():
            return bid, rep, json.loads(f.read_text())
        v = {"status": "EMPTY_DRAFT"} if not text.strip() else judge_one(text)
        f.write_text(json.dumps(v, ensure_ascii=False, indent=1))
        return bid, rep, v

    with cf.ThreadPoolExecutor(6) as ex:
        for bid, rep, v in ex.map(run, jobs):
            print("judge", bid, rep, v.get("status"), v.get("thesis"), v.get("action"), v.get("lost"), flush=True)
    tally(out)


def tally(out: pathlib.Path):
    key = json.loads((out / "blind_key.json").read_text())
    per = {}
    for f in sorted((out / "judge").glob("X*_r*.json")):
        bid = f.stem.split("_")[0]
        per.setdefault(key[bid], []).append(json.loads(f.read_text()))
    rows, agg, models = [], {}, set()
    for label, reps in sorted(per.items()):
        ok = [v for v in reps if v["status"] == "OK"]
        bad = len(reps) - len(ok)
        for v in ok:
            models |= set(v.get("models") or [])
        if not ok:
            row = (label, None, None, None, bad)
        else:
            row = (label, statistics.median(SC[v["thesis"]] for v in ok),
                   statistics.median(SC[v["action"]] for v in ok),
                   statistics.median(v["lost"] for v in ok), bad)
        rows.append(row)
        arm = label[0] if re.fullmatch(r"[AB]\d+", label) else label
        a = agg.setdefault(arm, {"T": 0.0, "Ac": 0.0, "L": [], "scored": 0, "failed": 0})
        if row[1] is None:
            a["failed"] += 1
        else:
            a["T"] += row[1]; a["Ac"] += row[2]; a["L"].append(row[3]); a["scored"] += 1
    lines = ["label | thesis(median) | action(median) | lost(median) | failed reps"]
    lines += [" | ".join(str(x) for x in r) for r in rows]
    for arm, a in sorted(agg.items()):
        L = sum(a["L"]) / len(a["L"]) if a["L"] else None
        lines.append(f"{arm}: scored={a['scored']} failed={a['failed']} T={a['T']} Ac={a['Ac']} L_mean={L}")
    lines.append(f"models seen: {sorted(models)}")
    txt = "\n".join(lines)
    (out / "tally.txt").write_text(txt + "\n")
    print(txt)


if __name__ == "__main__":
    out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    n = int(sys.argv[2]); phase = sys.argv[3] if len(sys.argv) > 3 else "all"
    if phase in ("all", "arms"):
        arms(out, n)
    if phase in ("all", "judge"):
        judge(out)
    if phase == "controls":
        judge(out, controls_only=True)
