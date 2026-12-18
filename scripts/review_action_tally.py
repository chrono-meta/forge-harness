#!/usr/bin/env python3
"""Read-only tally of what happened to cross-family review findings in PR bodies.

Question (arXiv 2612.24188 measured 32.8-52.2% of agent review comments get
actioned): of the findings that merged PR bodies report, how many were fixed,
named as an accepted residual, or rejected?  Nothing here writes anywhere.

Usage:
  review_action_tally.py [--repo OWNER/REPO] [--limit N]   # reads via `gh pr list`
  review_action_tally.py --from-json PATH                   # offline fixture/dump
  add --json for machine output.

Input JSON = list of {number, body, mergedAt}.

Vocabulary actually seen in the last 60 merged chrono-meta/forge-harness PR
bodies (2026-12-17), derived by reading them, not from memory:
  finding line   "- codex R1 · <what> · fixed@<sha>"        -> fixed
                 "- codex R1 · <what> · fixed"              -> fixed
                 "- codex R1 · <what> · named-residual [— why]" -> named_residual
                 "- codex R2 · <what> · rejected — <why>"   -> rejected
                 reviewer tokens seen: codex, agy, gemini, opus, quench-challenger, gpt-oss, root, ci
                 "R<n>" may be absent ("- opus · <what> · named-residual").
  header line    "findings: N" (cross-check against the finding lines)
                 "findings: 0 — ..." / "findings: none — ..." (zero findings)
  zero review    "codex R1 ... 0 findings", "R1 no findings", "codex R3, R5: no findings",
                 "0 defects", "R1 0 correctness findings"
  declared none  "DEGRADED_SINGLE_FAMILY", "DEGRADED_PANEL_UNUSED",
                 "Cross-family review: not available", "no review ran"
  not parsed     summaries only ("R1 4B+2C all fixed", "S 10 · A 1, all fixed")
                 are NOT counted per finding; they never become numbers.
Anything not matching goes to `unclassified` (finding-shaped line, status
unknown) or to PR state UNPARSED (review mentioned, nothing countable).

PR states (never merged into each other, never rendered as 0):
  MEASURED     >=1 finding line
  ZERO         reviewer reported zero findings, no finding line
  DECLARED_NO  body says no cross-family review ran
  UNPARSED     review/finding text present but nothing countable
  NO_RECORD    no review line of any kind (UNMEASURED, not 0)
Check citation (arXiv 2612.25697: 0 of 22 «fixed» replies cited a test): a fixed
line counts as `fixed_cites_check` only when its OWN disposition segment (the text
from «fixed» onward) names a check — a lane, a test file/name, --self-test, --rerun,
selfcheck, pytest — and not negated («fixed (no test added)» is 0). «lane»/«test» in the finding's description (the problem text
before the disposition) is NOT a citation. Known pair: #1230 «fixed@69c31c37 (lane
A24b named in the soul line)» counts; #1212 bare «fixed@99af516» does not. Not read:
a lane named elsewhere in the PR body (e.g. a «lanes ran» section) — so a 0 here
means «the disposition names no check», not «no check ran».
Calibration: scripts/test_review_action_tally.sh (known pair + revert check).
"""
import argparse, json, re, subprocess, sys

REVIEWERS = r"(?:codex|agy|gemini|opus|sonnet|haiku|quench-challenger|challenger|opencode|qwen|gpt-oss|root|ci)"
CROSS = {"codex", "agy", "gemini", "opencode", "qwen", "gpt-oss"}
FINDING_RE = re.compile(r"^\s*[-*]\s*(" + REVIEWERS + r")\s+(R\d+\s*)?·\s*(.+?)\s*$", re.I)
HEADER_RE = re.compile(r"^\s*findings:\s*(\d+|none)\b", re.I)
ZERO_RES = [re.compile(p, re.I | re.M) for p in (
    r"\b(?:codex|agy|gemini)\b[^\n]*\b(?:no findings|0 findings|0 defects|0 correctness findings)",
    r"\bR\d+\s*:?\s*(?:no findings|0 findings)",
    r"\bR\d+(?:\s*,\s*R\d+)*\s*:\s*no findings",
    r"\bR\d+\b[^\n]*?\b(?:0|no) (?:[a-z]+ )?(?:findings|defects)\b",   # «R1 0 correctness findings»
    r"^\s*findings:\s*(?:0|none)\b(?![^\n]*no review ran)",
)]
DECLARED_RES = [re.compile(p, re.I) for p in (
    r"DEGRADED_SINGLE_FAMILY", r"DEGRADED_PANEL_UNUSED",
    r"cross-family review:\s*not available", r"no review ran",
)]
CHECK_RE = re.compile(r"\blanes?\b|\btest_[\w.-]+|\btests?\b|--self-test|--rerun|\bselfcheck\b|\bpytest\b", re.I)
NEG_CHECK_RE = re.compile(r"\b(?:no|not|without|never|missing)\b[^.;,)]{0,24}?(?:\blanes?\b|\btests?\b)", re.I)  # «(no test added)» is not a citation
MENTION_RE = re.compile(r"\b(?:codex|agy|gemini|quench-challenger)\b[^\n]*\b(?:R\d+|rounds?|findings?|fixed|review)\b"
                        r"|^\s*findings:\s*[1-9]"
                        r"|\bR\d+\b[^\n]*\b(?:fixed|findings?|defects?)\b"   # prose round summary «R1 4B+2C all fixed»
                        r"|cross-family review:", re.I | re.M)

def classify_status(seg):
    s = seg.strip().lower()
    if s.startswith("fixed"): return "fixed"
    if s.startswith("rejected"): return "rejected"
    if re.match(r"named[- ]residual", s): return "named_residual"
    return None

def tally_body(body):
    body = body or ""
    c = {"fixed": 0, "named_residual": 0, "rejected": 0, "unclassified": 0}
    cross = dict(c)
    header = None
    cited = 0
    for line in body.splitlines():
        h = HEADER_RE.match(line)
        if h: header = 0 if h.group(1).lower() == "none" else int(h.group(1))
        m = FINDING_RE.match(line)
        if not m: continue
        reviewer, rn, rest = m.group(1).lower(), m.group(2), m.group(3)
        parts = rest.split(" · ")
        st = classify_status(parts[-1]) if len(parts) >= 2 else None
        if st is None and not rn:
            continue  # no round tag and no status: not a finding line
        k = st or "unclassified"
        c[k] += 1
        if reviewer in CROSS: cross[k] += 1
        if st == "fixed" and CHECK_RE.search(parts[-1]) and not NEG_CHECK_RE.search(parts[-1]): cited += 1
    n = sum(c.values())
    if n:
        state = "MEASURED"
    elif any(r.search(body) for r in DECLARED_RES) and not any(r.search(body) for r in ZERO_RES[:3]):
        state = "DECLARED_NO"
    elif any(r.search(body) for r in ZERO_RES):
        state = "ZERO"
    elif any(r.search(body) for r in DECLARED_RES):
        state = "DECLARED_NO"
    elif MENTION_RE.search(body):
        state = "UNPARSED"
    else:
        state = "NO_RECORD"
    measured = state == "MEASURED"
    # Only MEASURED PRs carry counts; every other state is not a zero, so its counts are None.
    return {"state": state, "counts": c if measured else None, "cross_counts": cross if measured else None,
            "fixed_cites_check": cited if measured else None,
            "header_findings": header, "header_mismatch": header is not None and header != n}

def load(args):
    if args.from_json:
        return json.load(open(args.from_json))
    out = subprocess.run(["gh", "pr", "list", "--repo", args.repo, "--state", "merged",
                          "--limit", str(args.limit), "--json", "number,body,mergedAt"],
                         capture_output=True, text=True)
    if out.returncode != 0:
        sys.exit("gh failed: " + out.stderr.strip())
    return json.loads(out.stdout)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default="chrono-meta/forge-harness")
    ap.add_argument("--limit", type=int, default=60)
    ap.add_argument("--from-json")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    prs = load(a)
    rows = [(p["number"], tally_body(p.get("body"))) for p in prs]
    tot = {"fixed": 0, "named_residual": 0, "rejected": 0, "unclassified": 0}
    ctot = dict(tot); states = {}; cited = 0
    for _, r in rows:
        states[r["state"]] = states.get(r["state"], 0) + 1
        if r["counts"] is None: continue
        for k in tot: tot[k] += r["counts"][k]; ctot[k] += r["cross_counts"][k]
        cited += r["fixed_cites_check"]
    if a.json:
        print(json.dumps({"prs": [dict(number=n, **r) for n, r in rows], "totals": tot, "totals_cover_measured_prs": sum(1 for _, r in rows if r["counts"] is not None),
                          "cross_family_totals": ctot, "fixed_cites_check_total": cited, "pr_states": states}, ensure_ascii=False, indent=1))
        return
    print("PR      state        fixed  residual  rejected  unclassified")
    for n, r in sorted(rows, reverse=True):
        c = r["counts"]
        if r["state"] == "MEASURED":
            flag = "  !header=%s" % r["header_findings"] if r["header_mismatch"] else ""
            print("#%-6s %-12s %5d  %8d  %8d  %12d%s" % (n, r["state"], c["fixed"], c["named_residual"], c["rejected"], c["unclassified"], flag))
        else:
            flag = "  !header=%s" % r["header_findings"] if r["header_mismatch"] else ""
            print("#%-6s %-12s %5s  %8s  %8s  %12s%s" % (n, r["state"], "-", "-", "-", "-", flag))
    allf = sum(tot.values()); call = sum(ctot.values())
    nm = states.get("MEASURED", 0)
    print("\nTotals cover the %d MEASURED PRs only (of %d)." % (nm, len(rows)))
    print("TOTAL findings (all reviewers): %d  fixed=%d named_residual=%d rejected=%d unclassified=%d" % ((allf,) + tuple(tot[k] for k in ("fixed", "named_residual", "rejected", "unclassified"))))
    print("TOTAL cross-family (codex/agy/gemini/...): %d  fixed=%d named_residual=%d rejected=%d unclassified=%d" % ((call,) + tuple(ctot[k] for k in ("fixed", "named_residual", "rejected", "unclassified"))))
    print("Fixed lines whose own disposition names a check (lane/test/--rerun): %d of %d (a lane named elsewhere in the body is not read)" % (cited, tot["fixed"]))
    print("PR states (of %d): " % len(rows) + "  ".join("%s=%d" % (k, states.get(k, 0)) for k in ("MEASURED", "ZERO", "DECLARED_NO", "UNPARSED", "NO_RECORD")))
    print("NO_RECORD and UNPARSED PRs are UNMEASURED, not zero findings.")

if __name__ == "__main__":
    main()
