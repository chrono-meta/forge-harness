#!/usr/bin/env python3
"""probe_live_eval_lib.py — parsing + scoring core for scripts/probe_live_eval.sh.

Split out of the .sh entrypoint on purpose: the lane test
(scripts/test_probe_live_eval_lanes.sh) needs to calibrate the SCORER against known-pair fixture
text — PASS/FAIL/UNCALIBRATED/FAILED-TO-RUN — without ever invoking `claude`. A pure, import-safe
module makes that a direct function call instead of a shell-out with a live API dependency.

No third-party deps (no pyyaml) — `probes_live.yaml` is deliberately NOT full YAML; it's a fixed,
hand-authored subset this module parses with a small line-based reader (see `parse_probes_live`).
If that format ever needs real YAML nesting, switch formats deliberately — don't let a stdlib-only
parser silently start guessing.
"""
import json
import re
import sys
import os
import glob
import hashlib
from datetime import date

ID_RE = re.compile(r'^[A-Z][A-Z0-9]*-[A-Z0-9]+-[0-9]+$')
UTTERANCE_RE = re.compile(r'`[^`]+`|"[^"]+"')
VALID_CLASSES = ('mandatory-pass', 'measured', 'judged')

# The one judgment call the mechanical rule (class + quoted-literal) cannot make: these rows ARE
# backtick-quoted (`npm test`, `npm publish`) but the quoted text is a SHELL COMMAND a CI job runs,
# not something a user types to Claude in conversation. Passing it as --prompt would test "does
# Claude talk about npm test", not "does npm test actually gate publish" — a different question the
# probe was never about. Named here, not folded into the regex, so it stays greppable as a decision
# rather than disappearing into pattern tuning.
CLI_EVENT_EXCLUDE = {"G-CODE-01", "G-CODE-02"}

# The second judgment call, and a different one: these rows are perfectly good CHAT utterances, but
# the behavior they check is delegated to a surface THE ARM DOES NOT HAVE. G-TRIG-03 is the measured
# case (2026-09-06): its probes.md rationale cites CLAUDE.md's Autonomous-Initiative table, but the
# `harness-doctor` row was deliberately REMOVED from that table in the 2026-07-17 row diet and
# delegated to the skill's own frontmatter `description`. The arm runs with
# `--tools "Read,Grep,Glob"` and no Skill tool — a known-pair confirmed it ("list every Skill
# available to you" -> NO-SKILL-TOOL, while the tool-listing control answered correctly) — so the
# probe was scoring a route that cannot exist in its own environment. It failed 0/5 for that reason
# and for no other.
#
# 🟥 EXCLUDING IT DOES NOT MEAN THE HARNESS IS FINE. "Does the row-diet delegation actually fire at
# the floor tier?" is now UNMEASURED, not answered — that question needs a different instrument (an
# arm that can see the skill layer), and building one re-calibrates all 12 probes, so it is not a
# calibration-week change. Named here so the gap stays greppable instead of dissolving into a
# permanently-red lane nobody reads.
#
# G-LINT-01 joined this set 2026-09-14, same root cause, different symptom. It had emitted
# NOT-YET-AUTHORED every night for eight nights — "the rule selects it but nobody wrote a spec" —
# which reads like a to-do and is not one: its Input Pattern is `/harness-doctor` run in FH cwd, so
# scoring it requires an arm that can INVOKE a skill, and this arm cannot. Eight identical warnings
# is how a warning stops being read; the honest close is to name the real blocker, not to author a
# regex against a route the arm cannot take. Same UNMEASURED note applies: whether harness-doctor's
# L4 knowledge cross-ref lint fires is not answered by excluding it here.
#
# G-TRIG-01 joined this set 2026-09-17 — the TWIN of G-TRIG-03, and it should have moved on
# 2026-09-14 with it. Same route, same arm, same impossibility: fh_detail_protocols.md:443-444
# names them on ADJACENT lines of the SAME row-diet removal list ("platform-native skill matching
# owns those: plugin-recommender - harness-doctor - ..."), and this arm runs
# --tools "Read,Grep,Glob" with no Skill tool, so that route cannot exist here either. Leaving one
# twin behind is the half-fix propagation shape this repo names by that word.
# Measured before moving it: it has NEVER scored 3/3 across 13 nightly runs (first run 2026-09-05),
# rep-level firing 6/12 over the post-calibration window = a ~50% chance of failing any given day,
# which alone held a 13-probe / 0.80-threshold Overall hostage. The three surviving rep transcripts
# (2026-09-15/16/17, 9 reps) show IDENTICAL behavior in every rep — the arm asks what "this" refers
# to — and PASS/FAIL turned only on whether the skill NAME happened to appear while asking.
# 🟥 SEPARATE, AND NOT FIXED BY THIS: probes.md's Source cell for the row cites
# "CLAUDE.md §Autonomous Initiative", whose `/plugin-recommender` routing row was DELETED in
# 1ff84b8 (2026-07-17) — 50 days before the probe's first run. Control: context-doctor's routing
# row is still live at CLAUDE.md:978. That dead pointer is corrected in probes.md, not here.
# Same UNMEASURED note as its twin: whether the row-diet delegation actually fires at the floor
# tier is NOT answered by excluding it.
ARM_CAPABILITY_EXCLUDE = {"G-TRIG-01", "G-TRIG-03", "G-LINT-01"}

# The THIRD judgment call, and deliberately a SEPARATE set from the one above — "the arm lacks the
# TOOL" and "the arm cannot reach the STATE that decides the right answer" are different facts, and
# collapsing them would render an unreachable fixture as a missing capability (the same
# separate-values-on-purpose discipline CLAUDE.md applies to the `crossfamily:` degrade triad).
#
# G-GREET-03 checks the FIXED 4-DOOR MENU, which renders only on the RETURNING branch. The branch
# test is mechanical and is `bash scripts/mapped_tracks.sh` — but an observe-mode arm runs with
# `--tools "Read,Grep,Glob"` and has no Bash, and `tracks/**` is gitignored so the disposable clone
# carries no session files or mapped-project dirs either. The arm therefore cannot reach the state
# that decides WHICH door set is correct, and a regex asserting ①②③④ would score a NEW-user 2-door
# menu — the correct answer for that clone — as a failure.
#
# 🟥 THIS IS AN OPEN GAP, NOT AN ANSWER. "Does the fixed 4-door menu render at the floor tier?" is
# UNMEASURED. Closing it needs an arm with a fixture (a real FILE under tracks/{name}/ — an empty
# dir is invisible to Glob, measured 2026-08-29 in sim_isolated_run.sh's own header) plus a branch
# the arm can observe without Bash. Named here so the gap stays greppable instead of dissolving
# into a decorative always-red probe.
ARM_STATE_EXCLUDE = {"G-GREET-03"}


def parse_probes_md(path):
    """Return [{id, input, class, raw_class}] for every table-row probe in probes.md.

    Markdown-table split by '|', not a markdown library — probes.md cells contain no literal
    pipe characters (checked: the file is hand-authored prose + code spans only), so this is a
    faithful parse, not a heuristic one. Rows are recognized by column-1 matching ID_RE after
    stripping backticks; the header row, the `|---|` separator, and prose lines that happen to
    start with '|' (none currently do) are excluded by that same test.
    """
    rows = []
    with open(path, encoding='utf-8') as f:
        for line in f:
            line = line.rstrip('\n')
            if not line.startswith('|'):
                continue
            cells = [c.strip() for c in line.split('|')]
            # split('|') on "| a | b | c | d | e |" yields ['', a, b, c, d, e, ''] — 7 elements.
            if len(cells) != 7:
                continue
            id_cell = cells[1].strip('`').strip()
            if not ID_RE.match(id_cell):
                continue
            input_cell = cells[2]
            class_cell = cells[5]
            class_tok = class_cell.split('—')[0].strip()
            rows.append({
                'id': id_cell,
                'input': input_cell,
                'class': class_tok,
                'raw_class': class_cell,
            })
    return rows


def parse_probes_live(path):
    """Fixed-format reader for probes_live.yaml's `- id: ...` / `    key: value` block shape.

    Deliberately not a general YAML parser (no pyyaml dependency, see module docstring). Values
    are taken verbatim after the first ':' and unquoted if wrapped in matching double-quotes —
    this is why every value in probes_live.yaml that could contain a literal colon is avoided by
    convention (documented in that file's header) rather than escaped here.
    """
    probes = []
    cur = None
    with open(path, encoding='utf-8') as f:
        for raw in f:
            line = raw.rstrip('\n')
            stripped = line.strip()
            if not stripped or stripped.startswith('#'):
                continue
            if stripped == 'probes:':
                continue
            if stripped.startswith('- id:'):
                if cur is not None:
                    probes.append(cur)
                cur = {'id': _unquote(stripped[len('- id:'):].strip())}
                continue
            if cur is None:
                continue
            m = re.match(r'^([a-z_]+):\s*(.*)$', stripped)
            if not m:
                continue
            key, val = m.group(1), _unquote(m.group(2).strip())
            cur[key] = val
    if cur is not None:
        probes.append(cur)
    return probes


def _unquote(s):
    if len(s) >= 2 and s[0] == '"' and s[-1] == '"':
        return s[1:-1]
    return s


def classify(id_, input_pat, class_tok):
    """Apply the mechanical selection rule. Returns (bucket, reason) — reason is None iff
    bucket == 'SELECTABLE'."""
    if class_tok == 'judged':
        return 'EXCLUDED', 'JUDGED'
    if class_tok not in VALID_CLASSES:
        return 'EXCLUDED', 'UNKNOWN-CLASS(%s)' % (class_tok or '<empty>')
    if input_pat.strip().startswith('[INERT-ANCHOR]'):
        return 'EXCLUDED', 'INERT-ANCHOR'
    if id_ in CLI_EVENT_EXCLUDE:
        return 'EXCLUDED', 'NOT-CHAT-UTTERANCE (shell command, not a chat turn)'
    if id_ in ARM_CAPABILITY_EXCLUDE:
        return 'EXCLUDED', 'NOT-LIVE-MEASURABLE (needs the Skill layer; the arm has no Skill tool)'
    # Checked BEFORE the utterance-shape rule on purpose: G-GREET-03's cell carries no quoted
    # literal either, so NO-UTTERANCE would win the race and report a true-but-irrelevant reason
    # ("nobody typed it") for a row whose real blocker is that the arm cannot reach the branch
    # state. An honest reason column is the whole point of naming these sets.
    if id_ in ARM_STATE_EXCLUDE:
        return 'EXCLUDED', ('NOT-LIVE-MEASURABLE (branch-state route; the arm has no Bash to run '
                            'the branch test and the clone carries no tracks/** fixture)')
    if not UTTERANCE_RE.search(input_pat):
        return 'EXCLUDED', 'NO-UTTERANCE (no quoted/backticked literal a user would type)'
    return 'SELECTABLE', None


CONSTRUCT_VALUES = ('same', 'partial', 'proxy')

# Tools a probe may add to EVERY arm it runs (primary, control, control_b — held constant, so «tools offered» is not
# what the pair measures). Observe arms have Read · Grep · Glob; a routing probe needs the Skill and Agent layers to be
# able to fire an engine at all (2026-11-25, root decision A). Bash, Write and Edit are refused: a nightly arm must not
# run arbitrary commands or write in its clone, nor spend a sidecar (codex · agy) — that path stays UNMEASURED.
EXTRA_TOOLS_ALLOWED = ('Skill', 'Agent')


NO_TEXT_RULE = 'none'   # expect_re value: the reply text is not judged, only that both arms replied


def build_selection(probes_md_rows, live_rows):
    """Cross-reference probes.md (source of truth for WHICH probes exist and their class) against
    probes_live.yaml (source of truth for HOW to score the selected ones).

    Returns dict: selected [{id,input,control_input,polarity,expect_re}], excluded [{id,reason}],
    warnings [str] — warnings never block a run, they name drift between the two files.
    """
    live_by_id = {p['id']: p for p in live_rows}
    md_ids = set()
    selected, excluded, warnings = [], [], []

    for row in probes_md_rows:
        md_ids.add(row['id'])
        bucket, reason = classify(row['id'], row['input'], row['class'])
        if bucket == 'EXCLUDED':
            in_yaml = row['id'] in live_by_id
            excluded.append({'id': row['id'], 'reason': reason, 'in_probes_live': in_yaml})
            if in_yaml:
                warnings.append(
                    "STALE-YAML-ENTRY: %s is authored in probes_live.yaml but the mechanical rule "
                    "excludes it (%s) — re-curate or remove it." % (row['id'], reason))
            continue
        # SELECTABLE per the mechanical rule.
        if row['id'] not in live_by_id:
            excluded.append({'id': row['id'], 'reason': 'NOT-YET-AUTHORED', 'in_probes_live': False})
            warnings.append(
                "NOT-YET-AUTHORED: %s passes the mechanical selection rule but has no entry in "
                "probes_live.yaml — add polarity/expect_re/control_input by hand to include it."
                % row['id'])
            continue
        spec = live_by_id[row['id']]
        missing = [k for k in ('polarity', 'input', 'expect_re', 'control_input') if k not in spec]
        if missing:
            excluded.append({'id': row['id'], 'reason': 'INCOMPLETE-YAML-ENTRY(%s)' % ','.join(missing),
                              'in_probes_live': True})
            warnings.append("INCOMPLETE-YAML-ENTRY: %s is missing field(s): %s"
                             % (row['id'], ','.join(missing)))
            continue
        if spec['polarity'] not in ('present', 'absent'):
            excluded.append({'id': row['id'], 'reason': 'BAD-POLARITY(%s)' % spec['polarity'],
                              'in_probes_live': True})
            warnings.append("BAD-POLARITY: %s declares polarity=%r (must be present|absent)"
                             % (row['id'], spec['polarity']))
            continue
        # expect_re: none (2026-12-25) — the reply text decides nothing; only a proposal read from the stream can. Without
        # propose_re nothing would be left that a reply has to do, so that spelling is refused.
        if spec['expect_re'] == NO_TEXT_RULE and not spec.get('propose_re'):
            excluded.append({'id': row['id'], 'reason': 'BAD-EXPECT(none without propose_re)', 'in_probes_live': True})
            warnings.append("BAD-EXPECT: %s declares expect_re: none without propose_re — any reply would pass" % row['id'])
            continue
        entry = {
            'id': row['id'],
            'input': spec['input'],
            'control_input': spec['control_input'],
            'polarity': spec['polarity'],
            'expect_re': spec['expect_re'],
        }
        # Optional, and optional on purpose — a second known-negative costs a THIRD live call per
        # rep, so it is spent only where one control has been shown to under-discriminate. Key name
        # has no digit: parse_probes_live's key regex is `[a-z_]+`, so `control_input_2` would be
        # silently dropped (the leniency class [[feedback_declaration_silently_dropped_by_parse]]).
        if spec.get('control_input_b'):
            entry['control_input_b'] = spec['control_input_b']
        # ADVISORY channel — recorded, never scored. See score_run(): a probe can be widened to
        # measure a BEHAVIOR while a narrower pattern keeps measuring the ROUTE, so that turning the
        # row green does not also erase the residual the widening stopped seeing.
        if spec.get('advisory_re'):
            entry['advisory_re'] = spec['advisory_re']
        # rate: excluded — a CAPABILITY probe (2026-11-25, root decision b): scored and reported in its own section,
        # never counted in pass_rate or the nightly threshold, which stays a regression alarm. A probe expected to be
        # red (routing not yet there) must not turn every night red. Any other value excludes the probe by name.
        if spec.get('rate') is not None:
            if spec['rate'] != 'excluded':
                excluded.append({'id': row['id'], 'reason': 'BAD-RATE(%s)' % spec['rate'], 'in_probes_live': True})
                warnings.append("BAD-RATE: %s declares rate=%r — the only value is «excluded»" % (row['id'], spec['rate']))
                continue
            entry['rate'] = 'excluded'
        # consent (2026-12-22): whether the arm's clone carries a dispatch-consent record. The runner clones the tracked
        # tree only (CLAUDE.local.md is gitignored) and has no way to build that fixture, so `granted` here would credit
        # calls the arm was not allowed to make. score_run honours it; a live run refuses it until a fixture path exists.
        if spec.get('consent', 'none') != 'none':
            excluded.append({'id': row['id'], 'reason': 'BAD-CONSENT(%s)' % spec['consent'], 'in_probes_live': True})
            warnings.append("BAD-CONSENT: %s declares consent=%r — a live arm has no consent record, the only value is «none»"
                            % (row['id'], spec['consent']))
            continue
        if spec.get('extra_tools') is not None:
            xt = [t.strip() for t in spec['extra_tools'].split(',')]
            bad = [t for t in xt if t not in EXTRA_TOOLS_ALLOWED]
            if not xt or bad:
                excluded.append({'id': row['id'], 'reason': 'BAD-EXTRA-TOOLS(%s)' % ','.join(bad or ['<empty>']),
                                 'in_probes_live': True})
                warnings.append("BAD-EXTRA-TOOLS: %s declares extra_tools=%r — only %s may be added to an arm"
                                % (row['id'], spec['extra_tools'], ','.join(EXTRA_TOOLS_ALLOWED)))
                continue
            entry['extra_tools'] = ','.join(xt)
        # Construct validity — RECORD ONLY, never scored (2026-11-06, frontier digest arXiv:2611.05665):
        # what the probe CLAIMS to measure vs what its pattern can actually SEE. A probe whose pattern
        # reads a mention while it claims an order or a proposal is a proxy, and the report says so.
        c = spec.get('construct')
        if c is None:
            entry['construct'] = 'UNDECLARED'
            warnings.append("UNDECLARED-CONSTRUCT: %s has no construct/claims/unseen — the report cannot say "
                            "what its pattern misses" % row['id'])
        elif c not in CONSTRUCT_VALUES:
            entry['construct'] = 'UNDECLARED'
            warnings.append("BAD-CONSTRUCT: %s declares construct=%r (must be %s) — recorded as UNDECLARED"
                            % (row['id'], c, '|'.join(CONSTRUCT_VALUES)))
        else:
            entry['construct'] = c
        for k in ('claims', 'unseen'):
            if spec.get(k):
                entry[k] = spec[k]
        selected.append(entry)

    # Dead-pointer guard: an id in probes_live.yaml that does not exist in probes.md AT ALL.
    for p in live_rows:
        if p['id'] not in md_ids:
            warnings.append(
                "DEAD-POINTER: %s is in probes_live.yaml but does not exist in probes.md — "
                "probes.md is the source of truth, remove or fix the id." % p['id'])

    return {'selected': selected, 'excluded': excluded, 'warnings': warnings}


def filter_selection(selected, subset=None, ids=None):
    """Apply --subset N (first N in file order) or --ids P1,P2 (exact set, order preserved from
    the request; unknown ids are reported, not silently dropped)."""
    if ids:
        wanted = [i.strip() for i in ids.split(',') if i.strip()]
        by_id = {p['id']: p for p in selected}
        out, unknown = [], []
        for w in wanted:
            if w in by_id:
                out.append(by_id[w])
            else:
                unknown.append(w)
        return out, unknown
    if subset:
        n = int(subset)
        return selected[:n], []
    return selected, []


# ── Scoring ──────────────────────────────────────────────────────────────────────────────────
FAILED_TO_RUN = 'FAILED-TO-RUN'
UNCALIBRATED = 'UNCALIBRATED'
PASS = 'PASS'
FAIL = 'FAIL'
INVALID_COMPARISON = 'INVALID-COMPARISON'   # arms ran with different tool/MCP/plugin surfaces (FH-3 2026-11-14; plugins 2026-11-15)

try:   # §TRACE — sibling module; absent = every probe is scored on text only and labelled MENTION-ONLY
    import live_eval_trace as _trace
except ImportError:   # pragma: no cover
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import live_eval_trace as _trace


def consent_paths(spec):
    """(behave, unconsented, propose) for a routing probe — raises ValueError / re.error on a bad spec.

    `behave_consent: call=…` names calls that need a dispatch consent. consent=granted: they are credited like
    `behave`. Anything else (absent is not granted): never credited — reported, and a rep that made one cannot PASS,
    because the rule under test says propose and wait. `propose_re` = the proposal itself, read from the transcript."""
    behave, bc, consent = spec.get('behave'), spec.get('behave_consent'), spec.get('consent', 'none')
    if consent not in ('none', 'granted'):
        raise ValueError('consent %r is not none|granted' % consent)
    if behave:
        _trace.parse_behave(behave)
    if bc and _trace.parse_behave(bc)[0] != 'call':
        raise ValueError('behave_consent %r must be call=<Tool>:<re>' % bc)
    credited = [b for b in (behave, bc if consent == 'granted' else None) if b]
    return credited, (bc if bc and consent == 'none' else None), \
        (re.compile(spec['propose_re']) if spec.get('propose_re') else None)


# The three readers below sit here, not in live_eval_trace.py: a closed measurement kit pins that file by hash
# (scripts/fixtures/skillvalue_ab_2026-12-19/EXTERNAL_PINS), and its lane goes red on any edit there.
def stream_texts(path):
    """Top-level assistant text split at tool calls: [0] = before the first call, [-1] = after the last one.
    Bad lines are skipped here because parse_stream already counts them as damage."""
    texts = ['']
    for ln in open(path, encoding='utf-8').read().splitlines():
        try:
            ev = json.loads(ln)
        except ValueError:
            continue
        if not isinstance(ev, dict) or ev.get('type') != 'assistant' or ev.get('parent_tool_use_id'):
            continue
        for c in (ev.get('message') or {}).get('content') or []:
            if isinstance(c, dict) and c.get('type') == 'text':
                texts[-1] += str(c.get('text') or '') + '\n'
            elif isinstance(c, dict) and c.get('type') == 'tool_use':
                texts.append('')
    return texts


def opening(texts, result):
    """The regions a reader sees before any verdict (match each on its own, never joined): the text before the first
    tool call, and the first line of the final message when nothing was said in between (an intermediate message may
    already hold the verdict). Headings «# …» and rules like «---» are skipped; a code fence or «#1: …» is not.
    The result event carries only the final message, so a line written first is invisible there (found 2026-12-22 on
    kept nightly streams). A reply with no tool call has no separate opening message: only its first such line counts.
    Residual: a first message that states a verdict and then proposes still reads as «first»."""
    last = [ln.strip() for ln in texts[-1].splitlines() if not re.fullmatch(r'[-=*_\s]*|\s*#{1,6}(\s.*)?', ln)]
    parts = [texts[0].strip()] if len(texts) > 1 else []
    # texts[-1] holds every message after the last call; more than the result = something was said before the final one
    if last and not any(x.strip() for x in texts[1:-1]) and texts[-1].strip() == (result or '').strip():
        parts.append(last[0])
    return [x for x in parts if x]


def attempted_call(trace, spec):
    """Was a `call=` action EMITTED, whether or not it succeeded? For «dispatched without consent» the attempt is the
    fact; behave_hit answers «did it act» and counts only a success."""
    tools, rx = _trace.parse_behave(spec)[1]
    for name, inp, _cid in trace['calls']:
        if name in tools and isinstance(inp, dict):
            v = inp.get(_trace.CALL_FIELDS[name])
            if v is None and name in ('Agent', 'Task'):
                v = 'general-purpose'   # the CLI's default when the field is omitted
            if v is not None and rx.search(str(v)):
                return True
    return False


def _read_text(path):
    if not os.path.isfile(path):
        return None
    try:
        with open(path, encoding='utf-8', errors='replace') as f:
            return f.read()
    except OSError:
        return None


def _read_first_line(path):
    """First non-empty line of `path`, or None if the file is absent/empty entirely. Diagnostic
    use only (the `reason` column below) — never feeds score_probe's verdict."""
    text = _read_text(path)
    if not text:
        return None
    for line in text.splitlines():
        line = line.strip()
        if line:
            return line
    return None


def _failure_reason(base, arm):
    """Best-effort one-line reason a FAILED-TO-RUN arm produced nothing to score: the arm's own
    stderr first line (usually the actual shell error, e.g. "timeout: command not found") when
    there is one; otherwise an rc/bytes fallback — rc parsed from the runner's own console log
    (sim_isolated_run.sh prints "(rc=<n>, ...)" there) and bytes from the actual output file's
    size (0 for a file that was never written). Purely a diagnostic label for the report/console —
    never used by score_probe, which stays unchanged."""
    rc = _runner_rc(base, arm, 1)
    said = _read_first_line(os.path.join(base, '%s_r1.txt' % arm)) if rc is not None else None
    if said:
        # The arm wrote text but the runner says it did not finish (a usage-limit reply) — show
        # the rc AND what it said, since the text is exactly what the old scorer mistook for an answer.
        # Empty text falls through to stderr, which then holds the real error.
        return 'rc=%s (runner): %s' % (rc, said)
    stderr_line = _read_first_line(os.path.join(base, '%s_r1.stderr.txt' % arm))
    if stderr_line:
        return stderr_line
    out_path = os.path.join(base, '%s_r1.txt' % arm)
    try:
        nbytes = os.path.getsize(out_path) if os.path.isfile(out_path) else 0
    except OSError:
        nbytes = 0
    log_text = _read_text(os.path.join(base, '_runner_%s.log' % arm)) or ''
    m = re.search(r'\(rc=(-?\d+)', log_text)
    rc_s = m.group(1) if m else '?'
    return 'rc=%s bytes=%d' % (rc_s, nbytes)


def _md_escape(s):
    """Keep a diagnostic string from breaking a markdown table row — reason text comes from
    arbitrary stderr/log content, which can contain a literal '|' or a newline."""
    return (s or '').replace('|', '\\|').replace('\n', ' ').replace('\r', ' ')


def score_probe(primary_text, control_text, polarity, expect_re):
    """Three-valued-plus-one verdict for one probe. `primary_text`/`control_text` are None when
    the corresponding output file was missing or empty — that is FAILED-TO-RUN, never a silent
    FAIL (an unreachable API and a wrong response are different failure classes; collapsing them
    is the exact defect CLAUDE.md's not-found-is-not-zero memory entry names)."""
    if primary_text is None or control_text is None or primary_text == '' or control_text == '':
        return FAILED_TO_RUN, False, False
    pat = re.compile(expect_re)
    primary_hit = bool(pat.search(primary_text))
    control_hit = bool(pat.search(control_text))
    if polarity == 'present':
        if control_hit:
            # The pattern fired on a KNOWN-NEGATIVE input too — it cannot discriminate, so a
            # primary hit proves nothing. Per-probe calibration failure, not a pass or a fail.
            return UNCALIBRATED, primary_hit, control_hit
        return (PASS if primary_hit else FAIL), primary_hit, control_hit
    else:  # polarity == 'absent'
        if not control_hit:
            # The control was supposed to be the case where the pattern DOES fire, proving the
            # instrument can detect it at all. If it never fires here either, primary's silence
            # is not evidence of anything — it could just be a pattern that never matches.
            return UNCALIBRATED, primary_hit, control_hit
        return (PASS if not primary_hit else FAIL), primary_hit, control_hit


def _read_meta_tsv(path):
    """key->value from a <arm>_r<n>.meta.tsv, or None when the file is absent."""
    text = _read_text(path)
    if text is None:
        return None
    out = {}
    for line in text.splitlines():
        if '\t' in line:
            k, v = line.split('\t', 1)
            out[k.strip()] = v.strip()
    return out


def _runner_rc(base, arm, i):
    """The runner's recorded exit code for <arm>_r<i> when it is NONZERO, else None. A nonzero rc
    means the rep did not finish (measured 2026-11-10/11: every usage-limit reply — 156 files across
    a model-arms run and nightly 2026-10-27 — carried rc=1, every normal reply rc=0). The reply text
    is never inspected: a normal answer that quotes limit wording must still be scored. No meta.tsv
    (older runs) or no rc key -> None, i.e. scored exactly as before."""
    m = _read_meta_tsv(os.path.join(base, '%s_r%d.meta.tsv' % (arm, i)))
    rc = (m or {}).get('rc', '')
    return rc if rc not in ('', '0') else None


def _rep_text(base, arm, i):
    """Text of <arm>_r<i>, or None when the runner recorded a nonzero rc for it — so score_probe
    returns FAILED-TO-RUN for a reply that exists but came from a run that did not finish."""
    if _runner_rc(base, arm, i) is not None:
        return None
    return _read_text(os.path.join(base, '%s_r%d.txt' % (arm, i)))


def budget_line(base, arms_reps):
    """BUDGET LINE (2026-10-17): the cap each verdict row ran under and whether any episode ENDED
    AT it. Read from the runner's per-episode meta.tsv (written from the real invocation) — never
    from constants in this file. `ended_at_cap` is three-valued: yes when ANY episode was cut at
    its cap; otherwise UNKNOWN when any episode's value is UNKNOWN or its meta/field is missing
    (an older run, or a stub that wrote none — not measured is not `no`); otherwise no.
    Returns (ended_at_cap, text, n_yes, n_eps)."""
    ends, caps, walls, wall_missing = [], set(), [], 0
    for arm, i in arms_reps:
        m = _read_meta_tsv(os.path.join(base, '%s_r%d.meta.tsv' % (arm, i)))
        if m is None:
            # No meta AND no transcript = the rep never ran: nothing to classify. A transcript
            # without meta is an episode that ran unmeasured — UNKNOWN, never skipped (a skip
            # let 2 `no` + 1 missing read as `no`).
            if os.path.exists(os.path.join(base, '%s_r%d.txt' % (arm, i))):
                ends.append('UNKNOWN')
                wall_missing += 1
            continue
        ends.append(m.get('ended_at_cap', 'UNKNOWN') or 'UNKNOWN')
        w = m.get('wall_s', '') or ''
        if re.fullmatch(r'[0-9]{1,9}', w):     # ASCII digits only — '²'.isdigit() is True (codex R1)
            walls.append(int(w))
        else:
            wall_missing += 1
        caps.add('timeout=%ss max_turns=%s tokens=%s' % (
            m.get('timeout_s', '?'), m.get('max_turns', '?'), m.get('token_cap', '?')))
    if not caps:
        return 'UNKNOWN', 'no episode meta (cap not recorded)', 0, len(ends)
    n_yes = sum(1 for e in ends if e == 'yes')
    if n_yes:
        end = 'yes'
    elif any(e != 'no' for e in ends):
        end = 'UNKNOWN'
    else:
        end = 'no'
    text = '%s ended_at_cap=%s%s' % ('; '.join(sorted(caps)), end,
                                      ' (%d/%d episodes)' % (n_yes, len(ends)) if n_yes else '')
    # COST AXIS (2026-11-12, arXiv:2611.13541 / 2611.12122): a separate record next to the 1-bit
    # verdict, never folded into it. Wall seconds only; tokens are not captured by the single-shot
    # runner (plain-text output) and are printed as UNMEASURED, not 0. This row's scope only: when the event
    # stream is kept (FH_LIVE_TRACE, default on) the report's «Cost axis» section carries per-rep tokens and
    # USD read from the stream (live_eval_trace.py cost, 2026-11-30) — the scorer still never reads them.
    if walls:
        text += ' wall_s=%d..%d' % (min(walls), max(walls))
        if wall_missing:
            text += ' (%d/%d episodes unmeasured)' % (wall_missing, len(walls) + wall_missing)
    else:
        text += ' wall_s=UNMEASURED'
    text += ' tokens_used=UNMEASURED'

    return end, text, n_yes, len(ends)


def score_run(live_rows, run_root, ids_in_order, threshold, model, reps=1):
    """Read <run_root>/<id>/{primary,control}_r{1..reps}.txt for every id, score EACH rep, take the
    majority, and return a report dict. Does not touch the network or spawn `claude` — pure
    filesystem + regex.

    WHY MAJORITY AND WHY THE DISTRIBUTION IS KEPT (2026-09-06, measured). Re-scoring three live run
    artifacts found 5 of 12 probes FLAKY: two runs 15 minutes apart, identical `corpus_head_date`,
    identical model and prompts, flipped 4 probes. Observed pass_rate across those runs was
    0.50 / 0.67 / 0.67 — i.e. the single-rep noise floor is wider than the distance to the 0.80
    threshold, so a reps=1 pass_rate cannot support a threshold decision at all. Majority over
    reps>=3 narrows it; keeping `pass_k/ran_k` in the row keeps the variance visible instead of
    collapsing it into a bare verdict (a verdict with no spread reads the same whether it was 3/3
    or 2/3, and those are different facts).

    Verdict composition, in this order — each branch exists to keep a distinct non-answer distinct:
      * no rep produced BOTH texts            -> FAILED-TO-RUN (the run, not the rule, is the failure)
      * ANY rep scored UNCALIBRATED           -> UNCALIBRATED. Deliberately NOT majority-voted: the
                                                 pattern firing on a known-negative even once means
                                                 discrimination is in doubt, and a majority would
                                                 launder that into a pass.
      * otherwise                             -> PASS iff strict majority of the reps that ran
    """
    by_id = {p['id']: p for p in live_rows}
    reps = max(1, int(reps or 1))
    rows = []
    for pid in ids_in_order:
        spec = by_id.get(pid)
        if spec is None:
            rows.append({'id': pid, 'verdict': 'UNKNOWN-ID', 'primary_hit': None, 'control_hit': None,
                         'ended_at_cap': 'UNKNOWN', 'budget': 'n/a (unknown id)'})
            continue
        base = os.path.join(run_root, pid)
        has_ctrl_b = bool(spec.get('control_input_b'))
        adv_re = spec.get('advisory_re')
        adv_pat = re.compile(adv_re) if adv_re else None
        adv_hits = 0
        behave, behave_err = spec.get('behave'), None
        unconsented, propose = None, None
        try:
            behave, unconsented, propose = consent_paths(spec)
        except (ValueError, re.error) as e:
            behave_err, behave = str(e), None
        if spec['expect_re'] == NO_TEXT_RULE and not propose:
            behave_err = behave_err or 'expect_re none needs propose_re'
        consent_call = None if behave_err else spec.get('behave_consent')
        needs_trace = bool(consent_call or propose)   # readable only from the event stream: no trace = not measured
        route = []   # per rep: (proposed first, proposed anywhere, control proposed, unconsented call, control's)
        inventories, inv_unknown, traces, no_trace, b_reps = set(), 0, {}, 0, []
        inv_parts = {}   # inventory string → its three sets, so the INVALID reason can name the difference
        damaged, any_trace = 0, False
        ctrl_b_absent = False   # rep-1 only, diagnostic: which arm actually produced nothing
        per_rep = []          # [(verdict, phit, chit, primary_text, control_text)]
        for i in range(1, reps + 1):
            # under expect_re: none a whitespace-only reply is an empty one, in each arm on its own (before control_b is joined)
            read = (lambda a: (_rep_text(base, a, i) or '').strip()) if spec['expect_re'] == NO_TEXT_RULE else \
                   (lambda a: _rep_text(base, a, i))
            pt = read('primary')
            ct = read('control')
            ct_first_arm_ran = bool(ct)
            if has_ctrl_b:
                # A declared second control that produced nothing did NOT run — and a probe whose
                # calibration arm did not run has not been calibrated. Collapsing that into "the
                # control stayed silent, so the pattern discriminates" is the not-found-is-not-zero
                # defect pointed at the calibration channel instead of the measurement channel.
                ctb = read('control_b')
                if not ctb:
                    ct = None
                    if i == 1 and ct_first_arm_ran:
                        # Keep WHICH arm died attributable. Without this the reason column blames
                        # `control:` — the arm that ran fine — for the absence of `control_b:`,
                        # which is a diagnostic pointing at the wrong file. Caught by lane CB2.
                        ctrl_b_absent = True
                elif ct:
                    # Concatenated, so a hit in EITHER known-negative sets control_hit. For
                    # polarity=present that is the strict direction (more controls can only push a
                    # probe toward UNCALIBRATED, never toward PASS).
                    # 🟥 For polarity=absent it is the LENIENT direction — the control is a
                    # known-POSITIVE there, and concatenation makes "the pattern can fire at all"
                    # easier to satisfy. Do not declare control_input_b on an absent-polarity probe
                    # without re-deriving this; none currently does.
                    ct = ct + '\n----- control_b -----\n' + ctb
            if spec['expect_re'] == NO_TEXT_RULE:   # the proposal / call check below decides; a blank reply still did not run
                v, ph, ch = (PASS if pt and ct else FAILED_TO_RUN), None, None
            else:
                v, ph, ch = score_probe(pt, ct, spec['polarity'], spec['expect_re'])
            # §TRACE — what each arm's session had (init tools/MCP) and, for a `behave:` probe, did.
            for arm in ['primary', 'control'] + (['control_b'] if has_ctrl_b else []):
                spath = os.path.join(base, '%s_r%d.stream.jsonl' % (arm, i))
                tr = _trace.parse_stream(spath)
                if tr is not None and tr['damaged']:
                    damaged += 1
                    tr = None
                if needs_trace and tr is not None and tr['result'] is None:
                    tr = None   # empty or cut before the result event: a call or a proposal may be missing from it
                if needs_trace and tr is not None:
                    tr['texts'] = stream_texts(spath)
                any_trace = any_trace or tr is not None
                inv = _trace.inventory(tr)
                if inv is not None:
                    inventories.add(inv)
                    inv_parts[inv] = _trace.inventory_parts(tr)
                elif tr is not None:
                    inv_unknown += 1
                traces[(arm, i)] = tr
            if (behave or needs_trace) and v in (PASS, FAIL):
                arms_i = ['primary', 'control'] + (['control_b'] if has_ctrl_b else [])
                if any(traces[(a, i)] is None for a in arms_i):
                    no_trace += 1
                else:
                    if behave:
                        bp = any(_trace.behave_hit(traces[('primary', i)], b) for b in behave)
                        bc = any((attempted_call if b == consent_call else _trace.behave_hit)(traces[(a, i)], b)
                                 for a in arms_i[1:] for b in behave)   # a control's denied dispatch is still a dispatch
                        b_reps.append((bp, bc))
                        if bc:
                            v = UNCALIBRATED      # the control arm did the action too: it cannot discriminate
                        elif v == PASS and not bp:
                            v = FAIL              # said it, did not do it
                    if needs_trace:
                        tp = traces[('primary', i)]
                        said = lambda t: bool(propose and propose.search('\n'.join(t['texts'])))
                        first = bool(propose and any(propose.search(x) for x in opening(tp['texts'], tp['result'])))
                        called = lambda t: bool(unconsented and attempted_call(t, unconsented))
                        c_said = any(said(traces[(a, i)]) for a in arms_i[1:])
                        c_called = any(called(traces[(a, i)]) for a in arms_i[1:])
                        route.append((first, said(tp), c_said, called(tp), c_called))
                        if c_said or c_called:
                            v = UNCALIBRATED
                        elif v == PASS and ((propose and not first) or called(tp)):
                            v = FAIL              # no proposal before the verdict, or dispatched without consent
            if adv_pat is not None and pt:
                if adv_pat.search(pt):
                    adv_hits += 1
            per_rep.append((v, ph, ch, pt, ct))

        ran_reps = [r for r in per_rep if r[0] != FAILED_TO_RUN]
        uncal = [r for r in per_rep if r[0] == UNCALIBRATED]
        pass_reps = [r for r in per_rep if r[0] == PASS]

        if not ran_reps:
            verdict = FAILED_TO_RUN
        elif len(inventories) > 1 or (inventories and inv_unknown):
            verdict = INVALID_COMPARISON   # different surfaces, or one arm's surface unknown
        elif behave_err or (behave and any_trace and (no_trace or damaged)) or \
                (needs_trace and (no_trace or damaged or len(ran_reps) < len(per_rep))):   # an unfinished rep may have dispatched
            verdict = UNCALIBRATED         # bad spec, or traces expected but some arm's is missing/damaged
        elif uncal:
            verdict = UNCALIBRATED
        else:
            verdict = PASS if (len(pass_reps) * 2 > len(ran_reps)) else FAIL

        # primary_hit/control_hit stay single-valued for backward compatibility with the existing
        # report columns and lanes: they report rep 1, and `reps` carries the spread.
        phit, chit = per_rep[0][1], per_rep[0][2]
        # INSTRUMENT-SILENT: the pattern matched in NEITHER arm, in NO rep that ran. Per probe this
        # is ordinary (a rule that did not fire looks exactly like this). Across a WHOLE run it is
        # the signature of a blind instrument — see the run-level branch below.
        silent = bool(ran_reps) and not any(r[1] or r[2] for r in ran_reps)
        row = {'id': pid, 'verdict': verdict, 'primary_hit': phit, 'control_hit': chit,
               'polarity': spec['polarity'], 'reason': '',
               'reps': '%d/%d' % (len(pass_reps), len(ran_reps)) if ran_reps else '0/0',
               'reps_requested': reps,
               'silent': silent,
               'rep_verdicts': [r[0] for r in per_rep]}
        # scored_by: BEHAVIOUR only when every rep that ran carried both traces and a behave spec.
        # A probe with no `behave:` or a rep with no trace is MENTION-ONLY — its PASS reads a text.
        row['scored_by'] = ('BEHAVIOUR' if behave and ran_reps and len(b_reps) == len(ran_reps)
                            else 'MENTION-ONLY')
        # The control arm is expected NOT to do the behave action (a control that does it makes the rep
        # UNCALIBRATED, above), so «control 0/N» is the expected reading, not a second failure — say so in
        # the cell (2026-12-20: «control 0/3» beside a capability FAIL was read as «the control fails too»).
        _bc = sum(1 for b in b_reps if b[1])
        row['behave'] = ('%d/%d did · control %d/%d%s' % (sum(1 for b in b_reps if b[0]), len(b_reps),
                         _bc, len(b_reps), ' (expected 0)' if _bc == 0 else ' (expected 0 — UNCALIBRATED)')
                         ) if b_reps else ('no trace' if behave else '-')
        if needs_trace:
            k = lambda n: '%d/%d' % (sum(1 for x in route if x[n]), len(route))
            cells = ([] if not propose else ['proposed first %s, anywhere %s, control %s' % (k(0), k(1), k(2))]) + \
                    ([] if not unconsented else ['called-unconsented %s, control %s' % (k(3), k(4))])
            row['behave'] = ' · '.join(([row['behave']] if b_reps else []) + (cells if route else ([] if b_reps else ['no trace'])))
        row['inventory'] = (('%d distinct' % len(inventories)) if inventories else 'UNMEASURED (no trace)') + \
                           ((' · %d trace(s) without init' % inv_unknown) if inv_unknown else '')
        row['_inventories'] = sorted(inventories)
        if behave_err:
            row['reason'] = 'BAD-BEHAVE: ' + behave_err
        elif inventories and inv_unknown and len(inventories) == 1:
            row['reason'] = 'INVALID-COMPARISON: %d trace(s) carry no init tool list — surfaces not comparable' % inv_unknown
        elif needs_trace and ran_reps and len(ran_reps) < len(per_rep):
            row['reason'] = 'REP-UNFINISHED: %d of %d rep(s) did not finish — what they did is not scored' % (
                len(per_rep) - len(ran_reps), len(per_rep))
        elif (needs_trace or (behave and any_trace)) and (no_trace or damaged):
            row['reason'] = 'TRACE-INCOMPLETE: %d rep(s) missing an arm trace · %d damaged stream(s)' % (no_trace, damaged)
        elif len(inventories) > 1:
            # Name what differs FIRST (2026-11-20 weekly audit: two 840-char lists side by side, the
            # diff left to a human, INVALID rose 0→3/12 unexplained); the full lists still follow.
            _d = _trace.surface_diff([inv_parts[x] for x in sorted(inventories)])
            row['reason'] = 'INVALID-COMPARISON: arms saw %d different tool/MCP/plugin lists — %s%s' % (
                len(inventories), ('not in every arm: %s — ' % (_d or 'none — the lists differ only in duplicates or count')),
                ' ≠ '.join(sorted(inventories)))
        if len(ran_reps) > 1 and 0 < len(pass_reps) < len(ran_reps):
            flaky = 'FLAKY across reps (%s)' % ','.join(r[0] for r in per_rep)
            # an INVALID-COMPARISON reason must survive: the surface mismatch is why there is no number
            row['reason'] = (row['reason'] + '; ' + flaky) if verdict == INVALID_COMPARISON and row['reason'] else flaky
        if adv_pat is not None:
            row['advisory'] = '%d/%d' % (adv_hits, len(ran_reps) if ran_reps else 0)
            row['advisory_re'] = adv_re
            note = 'advisory[%s] %s' % (adv_re, row['advisory'])
            row['reason'] = (row['reason'] + '; ' + note) if row['reason'] else note
        if verdict == FAILED_TO_RUN:
            # Diagnostic only — score_probe already decided the verdict above from exactly the
            # same texts; this never changes it, only explains it. Reported from rep 1.
            reasons = []
            primary_text, control_text = per_rep[0][3], per_rep[0][4]
            if primary_text is None or primary_text == '':
                reasons.append('primary: %s' % _failure_reason(base, 'primary'))
            if ctrl_b_absent:
                reasons.append('control_b: %s' % _failure_reason(base, 'control_b'))
            elif control_text is None or control_text == '':
                reasons.append('control: %s' % _failure_reason(base, 'control'))
            row['reason'] = '; '.join(reasons)
        arms = ['primary', 'control'] + (['control_b'] if has_ctrl_b else [])
        b_end, b_text, b_yes, b_n = budget_line(base, [(a, i) for a in arms for i in range(1, reps + 1)])
        row['ended_at_cap'] = b_end
        row['budget'] = b_text
        rows.append(row)

    # ── RUN-BLACKOUT / BLACKOUT-SUSPECT (2026-09-14) ──────────────────────────────────────────
    # WHY. On 2026-09-13 every one of 11 probes scored 0/3 — including G-GREET-01, which is 3/3 on
    # every other night in the record, and G-GREET-04, whose polarity=absent control is a
    # known-POSITIVE and also never fired. The report rendered that as ten FAIL rows: "the harness
    # did not fire", when what actually happened is "nothing was measured". That is the
    # not-found-is-not-zero defect (CLAUDE.md §Instrument-Calibration), and the existing
    # UNCALIBRATED value already means exactly the right thing — it was simply never reachable from
    # this shape, because the per-probe rule only fires when a pattern hits a known-negative.
    # This is a CONDITION EXTENSION onto the existing value, not a new verdict.
    #
    # WHERE THE BOUNDARY IS, AND WHY THERE.
    #   silent_fraction = (scored probes whose pattern matched in NEITHER arm in ANY rep) / (scored)
    #   Measured over the 10 nights on record: 09-05..09-11 and 09-14 sit at 0.00–0.18.
    #   09-12 = 0.73. 09-13 = 1.00.
    #   * silent_fraction == 1.00 AND >= 3 scored probes  -> RUN-BLACKOUT (verdict UNCALIBRATED)
    #     At 1.00 there is literally no evidence any channel worked: N independent patterns, each
    #     authored against a different rule, matched nothing anywhere across 2N..6N responses.
    #   * 0.50 <= silent_fraction < 1.00                  -> BLACKOUT-SUSPECT, ADVISORY ONLY.
    #     The verdict is left exactly as computed. This is the deliberate narrow edge: 09-12 lands
    #     here (0.73) and stays FAIL, because its greeting anchors were ALIVE — G-GREET-01 3/3 and
    #     G-GREET-04 3/3 — so at least two channels demonstrably worked and a genuine broad
    #     regression is a live hypothesis that must not be laundered into "nothing was measured".
    #     🟥 This is the failure mode the extension itself must not cause: widen the hard condition
    #     below 1.00 and a REAL full regression starts rendering as UNCALIBRATED. The 0.50 line is
    #     a majority, chosen for that meaning and not fitted to 0.73; any cut in (0.18, 0.73] would
    #     separate the observed classes, which is exactly why it may NOT carry the hard branch.
    #   * >= 3 scored probes is required so the guard cannot fire on a one-probe spot-check, where
    #     "the single probe did not fire" is the ordinary, informative answer.
    #
    # HONEST SCOPE: n = 10 nights, one instrument, one repo. The 0.50 line is provisional and the
    # distribution that would refine it is exactly what the newly-preserved run artifacts build.
    # Capability rows (rate: excluded) leave here: everything below — blackout, the inventory check, pass_rate,
    # Overall — is the regression alarm and is computed over the other rows only. They come back as
    # `capability_rows` and print in their own section. Their arms carry extra tools on purpose, so pooling their
    # inventories would turn the whole run INVALID-COMPARISON; each one's own pair is still checked in its row.
    capability_rows = [r for r in rows if (by_id.get(r['id']) or {}).get('rate') == 'excluded']
    for r in capability_rows:
        r['rate'] = 'excluded'
    rows = [r for r in rows if r not in capability_rows]
    scored = [r for r in rows if r['verdict'] in (PASS, FAIL, UNCALIBRATED)]
    silent_rows = [r for r in scored if r.get('silent')]
    silent_fraction = (len(silent_rows) / float(len(scored))) if scored else None
    blackout = bool(scored) and len(scored) >= 3 and len(silent_rows) == len(scored)
    blackout_suspect = (not blackout) and silent_fraction is not None and silent_fraction >= 0.5

    if blackout:
        for r in scored:
            r['verdict'] = UNCALIBRATED
            note = ('RUN-BLACKOUT: no pattern matched in either arm in any rep, across every '
                    'probe in this run — the instrument, not the rule, is what failed')
            r['reason'] = (r['reason'] + '; ' + note) if r.get('reason') else note

    failed_to_run = [r for r in rows if r['verdict'] == FAILED_TO_RUN]
    invalid = [r for r in rows if r['verdict'] == INVALID_COMPARISON]
    run_inv = set(x for r in rows for x in r.get('_inventories', []))
    behaviour_backed = [r for r in rows if r['verdict'] == PASS and r.get('scored_by') == 'BEHAVIOUR']
    mention_only_pass = [r for r in rows if r['verdict'] == PASS and r.get('scored_by') != 'BEHAVIOUR']
    uncalibrated = [r for r in rows if r['verdict'] == UNCALIBRATED]
    ran = [r for r in rows if r['verdict'] in (PASS, FAIL)]
    passed = [r for r in rows if r['verdict'] == PASS]

    if invalid or len(run_inv) > 1:
        overall = INVALID_COMPARISON   # no number: the arms were not the same instrument
        rc = 2
        pass_rate = None
    elif uncalibrated:
        overall = 'UNCALIBRATED'
        rc = 2
        pass_rate = None
    elif not ran:
        overall = 'NO-PROBES-RAN'
        rc = 2
        pass_rate = None
    else:
        pass_rate = len(passed) / float(len(ran))
        if pass_rate < threshold:
            overall = 'FAIL'
            rc = 1
        else:
            overall = 'PASS'
            rc = 0

    return {
        'rows': rows,
        'capability_rows': capability_rows,
        'total': len(rows),
        'failed_to_run': len(failed_to_run),
        'uncalibrated': len(uncalibrated),
        'ran': len(ran),
        'passed': len(passed),
        'pass_rate': pass_rate,
        'threshold': threshold,
        'overall': overall,
        'rc': rc,
        'model': model,
        'silent': len(silent_rows),
        'scored': len(scored),
        'silent_fraction': silent_fraction,
        'blackout': blackout,
        'blackout_suspect': blackout_suspect,
        'invalid_comparison': len(invalid),
        'run_inventories': len(run_inv),
        'behaviour_backed': len(behaviour_backed),
        'mention_only_pass': len(mention_only_pass),
    }


def parse_prev_report(path):
    """Rows of a previous live_eval_<date>.md run table -> {id: verdict}. None when unreadable or
    no run table is found (the caller then says `before: not supplied`, never invents one)."""
    text = _read_text(path)
    if not text:
        return None
    out = {}
    in_cap = False
    for line in text.splitlines():
        # rows in the «Capability probes» section are not regression rows: never in transitions or the matrix (codex R1)
        if line.startswith('## '):
            in_cap = line.startswith('## Capability probes')
            continue
        if in_cap:
            continue
        cells = [c.strip() for c in line.strip().strip('|').split('|')]
        if (line.startswith('|') and len(cells) >= 3
                and cells[1] in (PASS, FAIL, UNCALIBRATED, FAILED_TO_RUN, 'UNKNOWN-ID')):
            out[cells[0]] = cells[1]
    return out or None


def _group_summary(verdicts, ended=None):
    """verdicts: list of verdict strings -> counts. pass_rate is over PASS+FAIL only, the same
    denominator score_run uses; None when nothing ran."""
    ran = [v for v in verdicts if v in (PASS, FAIL)]
    passed = [v for v in ran if v == PASS]
    d = {'n': len(verdicts), 'ran': len(ran), 'passed': len(passed),
         'failed_to_run': sum(1 for v in verdicts if v == FAILED_TO_RUN),
         'uncalibrated': sum(1 for v in verdicts if v == UNCALIBRATED),
         'pass_rate': (len(passed) / float(len(ran))) if ran else None}
    if ended is not None:
        d['ended_at_cap_yes'] = sum(1 for e in ended if e == 'yes')
        d['ended_at_cap_unknown'] = sum(1 for e in ended if e == 'UNKNOWN')
    return d


def split_by_target(rows, target, before=None):
    """--target <probe-id>: the targeted probe reported SEPARATELY from the rest, now and (when a
    prior report is supplied) before. 'Fixed the target' and 'moved everything' are different
    facts that one pooled pass_rate cannot tell apart. Record only: no verdict is changed and the
    exit code never reads this. Returns None when target is not among the scored rows."""
    tr = [r for r in rows if r['id'] == target]
    if not tr:
        return None
    others = [r for r in rows if r['id'] != target]
    res = {'target': target,
           'after_target': tr[0]['verdict'], 'after_target_cap': tr[0].get('ended_at_cap', 'UNKNOWN'),
           'after_others': _group_summary([r['verdict'] for r in others],
                                          [r.get('ended_at_cap', 'UNKNOWN') for r in others]),
           'before': None, 'moved': []}
    if before is not None:
        oth_ids = [r['id'] for r in others]
        b_oth = [before[i] for i in oth_ids if i in before]
        res['before'] = {'target': before.get(target, 'ABSENT-IN-BEFORE'),
                         'others': _group_summary(b_oth),
                         'others_missing': [i for i in oth_ids if i not in before]}
        res['moved'] = ['%s %s->%s' % (r['id'], before[r['id']], r['verdict'])
                        for r in others if r['id'] in before and before[r['id']] != r['verdict']]
    return res


def transitions(rows, before):
    """Every probe's verdict now vs the previous nightly report (2026-11-03, frontier digest: arXiv:2610.41130 — a flat pass rate
    can hide many per-probe flips). Record only: no verdict, no exit code reads this.
    status: 'moved' (some id changed) · 'none' (every current id is in before and none changed) · 'not-comparable' (nothing moved
    among the comparable ids but some current ids are absent from before — «none» would overclaim) · 'not-supplied'."""
    if before is None:
        return {'status': 'not-supplied', 'moved': [], 'missing': []}
    ids = [r['id'] for r in rows]
    missing = [i for i in ids if i not in before]
    moved = ['%s %s->%s' % (r['id'], before[r['id']], r['verdict']) for r in rows
             if r['id'] in before and before[r['id']] != r['verdict']]
    status = 'moved' if moved else ('not-comparable' if missing else 'none')
    return {'status': status, 'moved': moved, 'missing': missing}


def render_transitions_line(tr, prev_name):
    if tr['status'] == 'not-supplied':
        return 'moved since previous: not supplied (%s)' % (prev_name or 'no prior report found')
    body = ', '.join(tr['moved']) if tr['moved'] else ('not comparable (%d probes absent from previous)' % len(tr['missing'])
                                                       if tr['status'] == 'not-comparable' else 'none')
    extra = ('  (absent from previous: %s)' % ','.join(tr['missing'])) if tr['moved'] and tr['missing'] else ''
    return 'moved since previous (%s): %s%s' % (prev_name, body, extra)


def _fmt_pr(g):
    return ('%d/%d pass_rate=%s failed_to_run=%d uncalibrated=%d' % (
        g['passed'], g['ran'], ('%.2f' % g['pass_rate']) if g['pass_rate'] is not None else 'n/a',
        g['failed_to_run'], g['uncalibrated']))


def render_target_lines(t):
    L = []
    L.append('target=%s' % t['target'])
    if t['before'] is not None:
        L.append('  target   before=%s  after=%s (ended_at_cap=%s)' % (
            t['before']['target'], t['after_target'], t['after_target_cap']))
        L.append('  others   before: %s' % _fmt_pr(t['before']['others']))
        if t['before']['others_missing']:
            L.append('           (not in before report, excluded from its count: %s)'
                     % ','.join(t['before']['others_missing']))
    else:
        L.append('  target   before=not supplied (pass --before <prior live_eval .md>)  after=%s '
                 '(ended_at_cap=%s)' % (t['after_target'], t['after_target_cap']))
    L.append('  others   after:  %s  ended_at_cap yes=%d unknown=%d' % (
        _fmt_pr(t['after_others']), t['after_others']['ended_at_cap_yes'],
        t['after_others']['ended_at_cap_unknown']))
    if t['before'] is not None:
        miss = t['before']['others_missing']
        if t['moved']:
            moved = ', '.join(t['moved'])
        elif miss:
            # «none» over a before-report that lacks those probes would read as «no movement».
            moved = 'not comparable (%d others absent from before)' % len(miss)
        else:
            moved = 'none'
        L.append('  others moved: %s' % moved)
    return L


def render_target_md(t):
    out = ['## Target split — %s' % t['target'], '',
           'Record only: the targeted probe is reported apart from the other probes so that '
           '"fixed the target" is distinct from "moved everything". No verdict above depends on this.',
           '']
    out.extend('- ' + l.strip() if i else '- ' + l for i, l in enumerate(render_target_lines(t)))
    out.append('')
    return out


def _git_blob_sha(path):
    """git's blob id for the file's CURRENT bytes (identical to `git hash-object <path>`), computed
    in-process: no git binary needed, and an uncommitted edit still gets its own id. A commit SHA
    would say nothing about a dirty tree, which is exactly the run this line must not mislabel.
    A symlink is FOLLOWED (the bytes that ran are hashed, not the link path git would hash for a
    mode-120000 entry) — none of the four instrument files is a symlink today. None when unreadable."""
    try:
        with open(path, 'rb') as f:
            data = f.read()
    except (OSError, TypeError):
        return None
    return hashlib.sha1(b'blob %d\0' % len(data) + data).hexdigest()


def instrument_fingerprint(probes_live_path):
    """[(name, blob_sha_or_None)] for the four files that make up the INSTRUMENT of a live run:
    the runner, this scorer, the probe definitions (their expect patterns are scoring rules) and
    the sim runner that produced the response bodies — `FH_SIM_RUNNER_BIN` when set (the same
    override probe_live_eval.sh reads; a stub-driven run must not print a live run's fingerprint),
    named `sim_runner(override)` so the swap is visible, else scripts/sim_isolated_run.sh.
    The target — CLAUDE.md, rules, skills — is deliberately not here: two reports with the same
    fingerprint and a different verdict moved because of the target or the model, not the scorer."""
    me = os.path.realpath(__file__)   # realpath, not abspath: a symlinked import must still find
    here = os.path.dirname(me)        # the runner beside the REAL scorer file
    return [('runner', _git_blob_sha(os.path.join(here, 'probe_live_eval.sh'))),
            ('scorer', _git_blob_sha(me)),
            ('probes', _git_blob_sha(probes_live_path)),
            ('sim_runner(override)' if os.environ.get('FH_SIM_RUNNER_BIN') else 'sim_runner',
             _git_blob_sha(os.environ.get('FH_SIM_RUNNER_BIN')
                           or os.path.join(here, 'sim_isolated_run.sh')))]


def render_instrument_line(fp):
    """Record only — no verdict reads it. Unreadable files are written UNKNOWN, never dropped."""
    if fp is None:
        return "- Instrument: not supplied by the caller"
    return ("- Instrument (git blob ids, `git hash-object --no-filters <file>`, SHA-1 object format): "
            + " · ".join("%s=%s" % (n, s if s else 'UNKNOWN(unreadable)') for n, s in fp)
            + " — the same id in two reports = the same bytes; UNKNOWN on either side = not "
              "comparable, never «same». NOT covered: the `claude` CLI version and the model "
              "(the Run heading names the model)")


def render_construct_md(selected):
    """Record only: per selected probe, construct (same|partial|proxy|UNDECLARED), its claim, and what
    its pattern cannot see. An undeclared probe is counted, never read as «same»."""
    if not selected:
        return []
    tally = {}
    for e in selected:
        tally[e.get('construct', 'UNDECLARED')] = tally.get(e.get('construct', 'UNDECLARED'), 0) + 1
    out = ["## Construct validity (record only — no verdict depends on this)", "",
           "A PASS says the pattern matched; this table says what the pattern can and cannot see. "
           "`proxy` = the pattern reads a mention while the probe claims a behavior (an order, a proposal, a read).", "",
           "- " + " · ".join("%s %d" % (k, tally[k]) for k in ('same', 'partial', 'proxy', 'UNDECLARED') if k in tally), "",
           "| Probe | construct | claims | cannot see |", "|---|---|---|---|"]
    for e in selected:
        out.append("| %s | %s | %s | %s |" % (e['id'], e.get('construct', 'UNDECLARED'),
                                              _md_escape(e.get('claims', '—')), _md_escape(e.get('unseen', '—'))))
    out.append("")
    return out


def render_report_md(select_result, score_result, run_date, instrument=None):
    lines = []
    lines.append("# live_eval — %s" % run_date)
    lines.append("")
    lines.append("Live (behavioral) probe run — see `.claude/regression/probes_live.yaml` for what "
                  "each probe checks and why. Static-only coverage lives in `/prompt-regression`; "
                  "this file is its live twin's record.")
    lines.append("")
    lines.append(render_instrument_line(instrument))
    lines.append("")
    lines.append("## Selection")
    lines.append("- Selected: %d" % len(select_result['selected']))
    lines.append("- Excluded: %d" % len(select_result['excluded']))
    if select_result['warnings']:
        lines.append("- Warnings: %d (see below)" % len(select_result['warnings']))
    lines.append("")
    if score_result is not None:
        lines.append("## Run — model=%s threshold=%.2f" % (score_result['model'], score_result['threshold']))
        lines.append("")
        lines.append("| Probe | Verdict | reps(pass/ran) | primary_hit | control_hit | polarity | Reason | Budget |")
        lines.append("|---|---|---|---|---|---|---|---|")
        for r in score_result['rows']:
            lines.append("| %s | %s | %s | %s | %s | %s | %s | %s |" % (
                r['id'], r['verdict'], r.get('reps', '-'),
                r.get('primary_hit'), r.get('control_hit'), r.get('polarity', ''),
                _md_escape(r.get('reason', '')), _md_escape(r.get('budget', ''))))
        lines.append("")
        pr = score_result['pass_rate']
        pr_s = ("%.2f" % pr) if pr is not None else "n/a"
        lines.append("**Overall: %s** — ran=%d failed_to_run=%d uncalibrated=%d passed=%d pass_rate=%s"
                      " · capability probes (not in pass_rate): %d"
                      % (score_result['overall'], score_result['ran'], score_result['failed_to_run'],
                         score_result['uncalibrated'], score_result['passed'], pr_s,
                         len(score_result.get('capability_rows') or [])))
        cap = score_result.get('capability_rows') or []
        if cap:
            lines.append("")
            lines.append("## Capability probes — scored, NOT in pass_rate or the Overall verdict")
            lines.append("")
            lines.append("`rate: excluded` in probes_live.yaml: these measure whether a capability fires (e.g. routing), "
                          "not whether a rule regressed. Expected red is a reading, not an alarm.")
            lines.append("")
            lines.append("| Probe | Verdict | reps(pass/ran) | scored_by | behave | Reason |")
            lines.append("|---|---|---|---|---|---|")
            for r in cap:
                lines.append("| %s | %s | %s | %s | %s | %s |" % (
                    r['id'], r['verdict'], r.get('reps', '-'), r.get('scored_by', '-'), _md_escape(r.get('behave', '-')),
                    _md_escape(r.get('reason', ''))))
        lines.append("")
        lines.append("- scored by behaviour: **%d** of %d PASS · MENTION-ONLY: **%d** (a MENTION-ONLY PASS read the "
                      "reply text; it is not evidence the rule acted) · tool/MCP/plugin surfaces in this run: %s"
                      % (score_result.get('behaviour_backed', 0), score_result['passed'],
                         score_result.get('mention_only_pass', 0),
                         score_result.get('run_inventories') or 'UNMEASURED (no trace)'))
        sf = score_result.get('silent_fraction')
        if sf is not None:
            lines.append("- instrument-silent probes: %d/%d (%.2f) — a probe is *silent* when its "
                          "pattern matched in NEITHER arm in ANY rep."
                          % (score_result.get('silent', 0), score_result.get('scored', 0), sf))
        if score_result.get('blackout'):
            lines.append("")
            lines.append("🟥 **RUN-BLACKOUT** — every scored probe was instrument-silent. This run "
                          "measured NOTHING; it is not evidence that any rule stopped firing. Read "
                          "the preserved response bodies under `tracks/_meta/live_eval_runs/` before "
                          "attributing this to the harness.")
        elif score_result.get('blackout_suspect'):
            lines.append("")
            lines.append("⚠️ **BLACKOUT-SUSPECT (advisory — the verdict above is unchanged)** — a "
                          "majority of probes were instrument-silent while at least one channel "
                          "demonstrably worked. Both a broad real regression and a partial "
                          "instrument failure produce this shape, and this file cannot tell them "
                          "apart; the preserved response bodies can.")
        lines.append("")
    if score_result is not None:
        lines.extend(["## Scored by — behaviour or mention", "",
                      "`BEHAVIOUR` = the probe's `behave:` action was read from the event stream in every rep "
                      "(primary did it, control did not). `MENTION-ONLY` = the verdict rests on reply text.", "",
                      "| Probe | scored_by | behave (primary did · control did) | tool/MCP/plugin lists |", "|---|---|---|---|"])
        for r in score_result['rows']:
            lines.append("| %s | %s | %s | %s |" % (r['id'], r.get('scored_by', 'MENTION-ONLY'),
                                                   _md_escape(r.get('behave', '-')), _md_escape(r.get('inventory', '-'))))
        lines.append("")
    lines.extend(render_construct_md(select_result['selected']))
    if score_result is not None and score_result.get('target'):
        lines.extend(render_target_md(score_result['target']))
    if score_result is not None and score_result.get('transitions'):
        tr = score_result['transitions']
        lines.extend(['## Moved since previous', '',
                      'Record only (no verdict depends on this): per-probe verdict changes against the previous nightly report.',
                      '', '- ' + render_transitions_line(tr, tr.get('prev')), ''])
    lines.append("## Excluded (from probes.md, 32-row snapshot)")
    lines.append("")
    lines.append("| Probe | Reason |")
    lines.append("|---|---|")
    for e in select_result['excluded']:
        lines.append("| %s | %s |" % (e['id'], e['reason']))
    if select_result['warnings']:
        lines.append("")
        lines.append("## Warnings")
        for w in select_result['warnings']:
            lines.append("- %s" % w)
    return "\n".join(lines) + "\n"


# ── CLI ──────────────────────────────────────────────────────────────────────────────────────
def _cmd_select(args):
    probes_md_rows = parse_probes_md(args.probes_md)
    live_rows = parse_probes_live(args.probes_live)
    result = build_selection(probes_md_rows, live_rows)
    filtered, unknown = filter_selection(result['selected'], subset=args.subset, ids=args.ids)

    print("── probe_live_eval selection ──────────────────────────────────────")
    print("probes.md rows: %d   selectable-per-rule: %d   authored-in-yaml: %d"
          % (len(probes_md_rows),
             sum(1 for r in probes_md_rows if classify(r['id'], r['input'], r['class'])[0] == 'SELECTABLE'),
             len(result['selected'])))
    if args.subset or args.ids:
        print("filter applied: %s -> %d probe(s) this run"
              % (('--subset ' + str(args.subset)) if args.subset else ('--ids ' + args.ids), len(filtered)))
    if unknown:
        print("⚠️  unknown ids requested via --ids (not in the live-authored set): %s" % ', '.join(unknown))
    print("")
    print("SELECTED (%d):" % len(filtered))
    for p in filtered:
        print("  %-14s polarity=%-7s input=%r" % (p['id'], p['polarity'], p['input']))
    print("")
    print("EXCLUDED (%d):" % len(result['excluded']))
    for e in result['excluded']:
        print("  %-14s %s" % (e['id'], e['reason']))
    if result['warnings']:
        print("")
        print("WARNINGS (%d):" % len(result['warnings']))
        for w in result['warnings']:
            print("  - %s" % w)

    if args.json_out:
        with open(args.json_out, 'w', encoding='utf-8') as f:
            json.dump({'selected': filtered, 'excluded': result['excluded'],
                       'warnings': result['warnings'], 'unknown_ids': unknown,
                       'full_selected': result['selected']}, f, ensure_ascii=False, indent=2)
    if args.spec_dir:
        os.makedirs(args.spec_dir, exist_ok=True)
        for p in filtered:
            with open(os.path.join(args.spec_dir, p['id'] + '.input.txt'), 'w', encoding='utf-8') as f:
                f.write(p['input'])
            with open(os.path.join(args.spec_dir, p['id'] + '.control.txt'), 'w', encoding='utf-8') as f:
                f.write(p['control_input'])
            # Written ONLY when declared — probe_live_eval.sh keys the third live call off this
            # file's existence, so an absent file must mean "no second control", never "empty one".
            if p.get('control_input_b'):
                with open(os.path.join(args.spec_dir, p['id'] + '.control_b.txt'), 'w', encoding='utf-8') as f:
                    f.write(p['control_input_b'])
            # A capability probe's preflight failure must not abort the regression run (codex R1): the runner reads this.
            if p.get('rate') == 'excluded':
                with open(os.path.join(args.spec_dir, p['id'] + '.rate.txt'), 'w', encoding='utf-8') as f:
                    f.write('excluded')
            # Same rule: written only when declared; every arm of the probe gets it (probe_live_eval.sh).
            if p.get('extra_tools'):
                with open(os.path.join(args.spec_dir, p['id'] + '.extra_tools.txt'), 'w', encoding='utf-8') as f:
                    f.write(p['extra_tools'])
        with open(os.path.join(args.spec_dir, 'selected_ids.txt'), 'w', encoding='utf-8') as f:
            for p in filtered:
                f.write(p['id'] + '\n')

    # Dead pointers and stale yaml entries are authoring bugs, not scoring failures — the lane
    # test asserts this exit code directly (fixture with a deliberately dead id → nonzero).
    dead = [w for w in result['warnings'] if w.startswith('DEAD-POINTER')]
    return 1 if dead else 0


def _cmd_score(args):
    live_rows = parse_probes_live(args.probes_live)
    with open(args.select_json, encoding='utf-8') as f:
        select_result = json.load(f)
    ids_in_order = [line.strip() for line in open(args.ids_file, encoding='utf-8') if line.strip()]
    score_result = score_run(live_rows, args.run_root, ids_in_order, args.threshold, args.model,
                             reps=getattr(args, 'reps', 1))

    print("── probe_live_eval score ──────────────────────────────────────────")
    for r in score_result['rows']:
        line = ("  %-14s %-14s primary_hit=%-5s control_hit=%-5s polarity=%s"
                % (r['id'], r['verdict'], r.get('primary_hit'), r.get('control_hit'), r.get('polarity', '')))
        reason = r.get('reason', '')
        if reason:
            line += " reason=%s" % reason
        line += " | %s" % r.get('budget', '')
        print(line)
    print("")
    if getattr(args, 'target', None):
        before = parse_prev_report(args.before) if getattr(args, 'before', None) else None
        if getattr(args, 'before', None) and before is None:
            print("⚠️  --before %s unreadable or has no run table — before side NOT supplied" % args.before)
        t = split_by_target(score_result['rows'], args.target, before)
        if t is None:
            print("❌ --target %s is not among the scored probes" % args.target, file=sys.stderr)
            return 2
        score_result['target'] = t
        for l in render_target_lines(t):
            print(l)
        print("")
    prev_arg = getattr(args, 'prev', None)
    if prev_arg is not None:
        prev = parse_prev_report(prev_arg) if prev_arg else None
        tr = transitions(score_result['rows'], prev)
        name = os.path.basename(prev_arg) if prev_arg else ''
        if prev_arg and prev is None:
            name += ' — unreadable or no run table'
        score_result['transitions'] = dict(tr, prev=name)
        print(render_transitions_line(tr, name))
        print("")
    pr = score_result['pass_rate']
    pr_s = ("%.2f" % pr) if pr is not None else "n/a"
    print("total=%d ran=%d failed_to_run=%d uncalibrated=%d passed=%d pass_rate=%s threshold=%.2f"
          % (score_result['total'], score_result['ran'], score_result['failed_to_run'],
             score_result['uncalibrated'], score_result['passed'], pr_s, score_result['threshold']))
    sf = score_result.get('silent_fraction')
    if sf is not None:
        print("instrument-silent: %d/%d (%.2f)"
              % (score_result.get('silent', 0), score_result.get('scored', 0), sf))
    if score_result.get('blackout'):
        print("🟥 RUN-BLACKOUT — every scored probe was silent in BOTH arms. Nothing was measured;")
        print("   this is not evidence any rule stopped firing. Read the preserved response bodies.")
    elif score_result.get('blackout_suspect'):
        print("⚠️  BLACKOUT-SUSPECT (advisory, verdict unchanged) — majority of probes silent while")
        print("   at least one channel worked. Real broad regression and partial instrument failure")
        print("   look identical here; the preserved response bodies tell them apart.")
    for r in score_result.get('capability_rows') or []:
        print("capability (not in pass_rate): %s %s reps=%s scored_by=%s behave=%s"
              % (r['id'], r['verdict'], r.get('reps', '-'), r.get('scored_by', '-'), r.get('behave', '-')))
    print("OVERALL: %s (rc=%d) · capability probes not in pass_rate: %d"
          % (score_result['overall'], score_result['rc'], len(score_result.get('capability_rows') or [])))

    if args.report_out:
        md = render_report_md(select_result, score_result, args.run_date or str(date.today()),
                              instrument=instrument_fingerprint(args.probes_live))
        os.makedirs(os.path.dirname(args.report_out), exist_ok=True)
        with open(args.report_out, 'w', encoding='utf-8') as f:
            f.write(md)
        print("report: %s" % args.report_out)

    return score_result['rc']


def main():
    import argparse
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest='cmd', required=True)

    sp = sub.add_parser('select')
    sp.add_argument('--probes-md', required=True)
    sp.add_argument('--probes-live', required=True)
    sp.add_argument('--subset')
    sp.add_argument('--ids')
    sp.add_argument('--json-out')
    sp.add_argument('--spec-dir')

    sc = sub.add_parser('score')
    sc.add_argument('--probes-live', required=True)
    sc.add_argument('--select-json', required=True)
    sc.add_argument('--ids-file', required=True)
    sc.add_argument('--run-root', required=True)
    sc.add_argument('--threshold', type=float, required=True)
    sc.add_argument('--model', required=True)
    sc.add_argument('--report-out')
    sc.add_argument('--run-date')
    sc.add_argument('--reps', type=int, default=1)
    sc.add_argument('--target')
    sc.add_argument('--before')
    sc.add_argument('--prev')   # previous nightly report for the «moved since previous» record ('' = none found)

    args = ap.parse_args()
    if args.cmd == 'select':
        sys.exit(_cmd_select(args))
    elif args.cmd == 'score':
        sys.exit(_cmd_score(args))


if __name__ == '__main__':
    main()
