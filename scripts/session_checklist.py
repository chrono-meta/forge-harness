#!/usr/bin/env python3
"""session_checklist.py — request-checklist close-report instrument («영혼 다지기» — the close-side warranty).

Two subcommands:

  extract --transcript <jsonl> [--out <md>] [--utterances <jsonl>]
      Reads a Claude Code transcript JSONL and emits a checklist SKELETON in
      Markdown: one row per operator utterance, 상태 column EMPTY. Opens TWO
      channels — raw entries and compaction-summary "All user messages"
      sections — and prints how many of each it found (0 found still counts
      as OPENED, never as "not opened"). See fh_signal_2026-09-18 for the
      doctrine this mechanizes. A THIRD channel, the UserPromptSubmit hook record
      (tracks/_meta/utterances/<session_id>.jsonl, written by utterance_checklist_hook.py),
      is merged in: it also holds messages sent while a tool was running, which the
      transcript misses. Merge rule: a hook row is the same utterance as a transcript row
      when the normalized text is equal (a hook row flagged `truncated` matches by prefix)
      AND the timestamps are within HOOK_MATCH_WINDOW_S; each transcript row pairs with at
      most one hook row (nearest in time). Unpaired hook rows are added as `H<n>` rows;
      transcript rows keep `<n>`, summary rows `S<n>`. The header always states the hook
      channel's state: not read (file absent) is NOT zero rows; a malformed line or an
      unreadable file is a channel error (rc=2) and the transcript rows still print.

  check --file <md>
      Validates a FILLED checklist. FORM ONLY — this command never judges
      whether a status is TRUE, only whether the record is well-formed
      (closed-enum status; non-DONE/non-n/a rows carry 사유+제안; DONE rows
      carry 증거). Judging truth is left to the human reader, on purpose
      (§Mechanization Boundary: a channel check ages well, a truth check
      freezes today's judgment into tomorrow's ceiling).

rc contract (check):
  0   clean            — table found, every row well-formed
  1   violations        — table found, one or more rows malformed
  4   DEAD CONTROL      — a table with a 상태-column header was found but has
                          ZERO data rows ("nothing measured" must not read
                          as "clean")
  10  input error       — file missing, OR no markdown table whose header
                          contains 상태 was found

rc contract (extract): 0 on success, 2 if one or more JSONL lines could not be
parsed (the table is still written — an unparsable line may have been an
utterance, so the run is never reported clean), 10 if the transcript is missing.

What `check` does NOT do: it does not open evidence links, does not verify
a 증거 pointer actually closes the request, and does not second-guess
whether ✅ was the right call. Form only.

Form details (v2/v3, after cross-family rounds 1–2): every table with a 상태 column
is checked (a clean earlier table cannot mask a later one); tables inside code
fences or indented 4+ spaces (CommonMark code) are ignored; a row with fewer
cells than the header is a violation;
compact status spellings (`✅DONE`, `DONE ✅`) are accepted on purpose — the
enum is the SET of statuses, not a spacing rule; invisible spacing (zero-width
space, NBSP) around a status is stripped; `/`-combos are accepted only when
every part is in the enum; `n.a.` is NOT an alias of `n/a` (closed enum, loud
by design). The compaction heading is matched by an alias table (English and
Korean spellings), and a list item that opens with a quote but never closes
it is still one utterance.

Classification of transcript entries is METADATA FIRST (v11): Claude Code marks
entries with `origin.kind` (human · task-notification · peer), `isMeta`,
`isCompactSummary` and `promptSource` — a human-origin entry is never excluded
by its text (a pasted envelope literal is a request), flagged entries are
excluded or routed by the flag, and the text-shape validators (opening marker +
closing/companion mark) apply only to entries that carry no metadata at all;
there a byte-identical pasted envelope is indistinguishable by design.
"""
import argparse
import datetime
import json
import os
import re
import sys

# ---------------------------------------------------------------------------
# Shared status enum (closed)
# ---------------------------------------------------------------------------

STATUS_ENUM = {
    "DONE": "\u2705",          # ✅
    "PARTIAL": "\U0001F7E1",   # 🟡
    "IN-PROGRESS": "\u23F3",   # ⏳
    "NOT-DONE": "\u274C",      # ❌
    "HELD": "\u23F8",          # ⏸
    "UNVERIFIED": "\U0001F50E",  # 🔎
}

WORD_VARIANTS = {
    "DONE": {"DONE"},
    "PARTIAL": {"PARTIAL"},
    "IN-PROGRESS": {"IN-PROGRESS", "IN PROGRESS", "INPROGRESS"},
    "NOT-DONE": {"NOT-DONE", "NOT DONE", "NOTDONE"},
    "HELD": {"HELD"},
    "UNVERIFIED": {"UNVERIFIED"},
}

EMPTY_PLACEHOLDERS = {"", "-", "\u2014", "tbd", "?"}  # '' '-' '—' 'tbd' '?'

VARIATION_SELECTOR_RE = re.compile("[\uFE0E\uFE0F]")


def strip_variation_selectors(s):
    return VARIATION_SELECTOR_RE.sub("", s)


def is_empty_cell(cell):
    v = (cell or "").strip()
    return v == "" or v.lower() in EMPTY_PLACEHOLDERS or v in EMPTY_PLACEHOLDERS


def classify_single(part):
    """Classify one '/'-separated piece of a status cell. Returns a key in
    STATUS_ENUM, 'N/A', or None (invalid)."""
    # v4 (codex round 3): zero-width / non-breaking spacing around the emoji is invisible to the reader —
    # strip it before classifying. `n.a.` / `N.A.` are NOT aliases: the enum is closed on purpose (loud).
    p = INVISIBLE_RE.sub("", (part or "")).strip()
    if not p:
        return None
    if p.lower() == "n/a":
        return "N/A"
    p_clean = strip_variation_selectors(p)
    for key, emoji in STATUS_ENUM.items():
        if p_clean == emoji:
            return key
        if p_clean.startswith(emoji):
            rest = p_clean[len(emoji):].strip()
            if rest == "" or rest.upper() in WORD_VARIANTS[key]:
                return key
        if p_clean.endswith(emoji):
            rest = p_clean[: -len(emoji)].strip()
            if rest.upper() in WORD_VARIANTS[key]:
                return key
    p_upper = p_clean.upper()
    for key, variants in WORD_VARIANTS.items():
        if p_upper in variants:
            return key
    return None  # ENUM-MEMBERSHIP-FALLTHROUGH


def classify_status(status_cell):
    """Returns a set of matched keys (e.g. {'DONE'}, {'HELD','DONE'},
    {'N/A'}), or None if the cell is empty/invalid."""
    s = (status_cell or "").strip()
    if s == "":
        return None
    if s.lower() == "n/a":
        return {"N/A"}
    if "/" in s:
        keys = set()
        for part in s.split("/"):
            k = classify_single(part)
            if k is None:
                return None
            keys.add(k)
        return keys if keys else None
    k = classify_single(s)
    if k is None:
        return None
    return {k}


# ---------------------------------------------------------------------------
# extract
# ---------------------------------------------------------------------------

# v10 (codex round 9): every exclusion is an ENVELOPE VALIDATOR — the opening marker at line start AND the
# closing/companion mark the real Claude Code envelope always carries. A user utterance that merely starts
# with the same literal (a look-alike) has no closing mark and stays a row. (prefix, required companion)
# (prefix, companion, where): where="end" — the real envelope ENDS with the companion (nothing after the closing
# tag; `<command-name>deploy</command-name> is sample text…` has prose after it and is a row) · where="in" — the
# companion appears anywhere · where="" — the prefix sentence alone is the envelope.
EXCLUDE_ENVELOPES = (
    ("<system-reminder>", "</system-reminder>", "end"),
    ("[SYSTEM NOTIFICATION", "</task-notification>", "end"),
    ("<task-notification>", "</task-notification>", "end"),
    ("<local-command-stdout>", "</local-command-stdout>", "end"),
    ("<local-command-caveat>", "</local-command-caveat>", "end"),
    ("<command-name>", "<command-message>", "in"),
    ("Caveat: The messages below were generated by the user while running local commands", "", ""),  # v6: the synthetic caveat sentence itself
    # v12 (2026-11-08 harvest H1): the desktop app's side-session event, measured 70× in one governor transcript
    # behind leading reminder blocks (origin absent · promptSource=sdk) — only reachable after the leading strip below
    ("<side-sessions-event>", "</side-sessions-event>", "end"),
)

# v12 (2026-11-08 harvest H1): the desktop app PREPENDS complete `<system-reminder>…</system-reminder>` blocks (up to 9
# measured, stacked) to the operator's own words in the same entry. Strip only LEADING, COMPLETE blocks — the opening
# tag may carry attributes (no `<` inside them: an unclosed opener must not swallow a later block — codex R2); a block whose body holds another opening tag is not complete (an unclosed look-alike
# before a real block is kept); a mid-text tag is never touched. If nothing but blocks remains, the text is returned
# unchanged, so L39 (a human entry that is only an envelope stays a row) and the full-envelope exclusion still hold.
LEADING_REMINDER_RE = re.compile(
    r"\A\s*<system-reminder(?:\s[^<>]*)?>(?:(?!<system-reminder(?:\s|>)).)*?</system-reminder>", re.S)


def _leading_reminder_split(text):
    rest, n = text, 0
    while True:
        m = LEADING_REMINDER_RE.match(rest)
        if not m:
            return n, rest
        rest, n = rest[m.end():], n + 1


def only_reminder_blocks(text):
    n, rest = _leading_reminder_split(text or "")
    return n > 0 and not rest.strip()


def strip_leading_reminders(text):
    if not text:
        return text
    n, rest = _leading_reminder_split(text)
    if n and rest.strip():
        return rest.lstrip()
    return text

COMPACTION_PREFIX = "This session is being continued from a previous conversation"

# v4 (codex round 3): the compaction heading is localized in Korean sessions — an alias table, not one spelling.
USER_MESSAGES_HEADING_RE = re.compile(r"user messages|user utterances|사용자 메시지|사용자 발화|유저 메시지", re.IGNORECASE)
# v6 (codex round 5): the heading must be a HEADING LINE (numbered / hashed / bold, ending in a colon) — the phrase
# «user messages» anywhere in an ordinary utterance is not a compaction summary
USER_MESSAGES_HEADING_LINE_RE = re.compile(r"^\s*(?:\d+[.)]\s*)?(?:#+\s*)?(?:\*\*|__)?\s*(?:all\s+)?(?:user messages|user utterances|모든 사용자 메시지|사용자 메시지|사용자 발화|유저 메시지)[^\"\u201c\n]{0,60}$", re.IGNORECASE)
TRUNCATION_RE = re.compile(r"(?:\u2026|\.\.\.)\s*$")
INVISIBLE_RE = re.compile("[​‌‍⁠﻿ ]")
# v8 (codex round 7): the section ends at the NEXT HEADING — a flush-left numbered line WITHOUT a quote
# (`7. Pending Tasks:` / `7) …`). A flush-left numbered item that carries a quote (`1. "…"`) is an item.
TOPLEVEL_NUMBERED_RE = re.compile(r"^\d+[.)]\s+(?!['\"\u201c])[^'\"\u201c\n]*$")
# v2 (codex round 1): a quoted span may cross a line break (summaries hard-wrap long quotes) and may
# contain escaped inner quotes (`\"quoted\"`); the v1 regex stopped at the first newline / inner quote,
# which silently dropped the utterance or split it in two. Items are joined first (bullet + its
# continuation lines), then quotes are pulled from each item.
QUOTE_RE = re.compile(r'"((?:[^"\\]|\\.){1,}?)"|\u201c((?:[^\u201d\\]|\\.){1,}?)\u201d', re.S)
ITEM_START_RE = re.compile(r"^\s*(?:[-*\u2022]\s+|\d+[.)]\s+)")
FENCE_RE = re.compile(r"^\s{0,3}(`{3,}|~{3,})")


def get_text_and_kind(entry):
    """Returns (text, has_text_block). has_text_block is False for a
    tool_result-only / non-text user entry."""
    msg = entry.get("message") or {}
    content = msg.get("content")
    if isinstance(content, str):
        return content, True
    if isinstance(content, list):
        texts = []
        has_text_block = False
        for b in content:
            if isinstance(b, dict) and b.get("type") == "text":
                has_text_block = True
                t = b.get("text")
                if t:
                    texts.append(t)
        if has_text_block:
            return "\n".join(texts), True
        return None, False
    return None, False


def origin_kind(entry):
    o = entry.get("origin")
    return (o.get("kind") or "") if isinstance(o, dict) else ""


def has_metadata(entry):
    """Claude Code marks entries: `origin.kind` (human · task-notification · peer), `isMeta`, `isCompactSummary`,
    `promptSource`. Measured 2026-09-18 on a real transcript: 48/48 typed utterances carry origin.kind=human."""
    return bool(entry.get("origin")) or "isMeta" in entry or "isCompactSummary" in entry or "promptSource" in entry


def is_excluded(text, entry):
    # v11 (codex round 10): METADATA FIRST. A human-origin entry is never excluded by its text shape — a user who
    # pastes an envelope literal, even a byte-identical one, is still a user. Text validators below apply only to
    # entries that carry no metadata at all (older transcripts, hand-made fixtures).
    if origin_kind(entry) == "human" or entry.get("promptSource") in ("typed", "queued"):
        return False
    if entry.get("isMeta") or origin_kind(entry) in ("task-notification", "peer", "system"):
        return True
    if has_metadata(entry) and origin_kind(entry) == "":
        pass  # metadata present but no origin — fall through to the text validators
    if only_reminder_blocks(text):
        return True  # v12 (codex R1): an envelope-only entry whose opener carries attributes, or several stacked blocks
    stripped = text.lstrip()
    for p, companion, where in EXCLUDE_ENVELOPES:
        if not stripped.startswith(p):
            continue
        if where == "" or (where == "in" and companion in text) or (where == "end" and text.rstrip().endswith(companion)):
            return True
    # v9 (codex round 8): exclusions are ENVELOPE-shaped, never substring matches — an operator utterance that
    # merely contains a marker literal (`<task-notification>` · `[Subagent hand-back]` · the peer-message sentence)
    # is a request. The real envelopes: a task notification STARTS with its tag (or with the SYSTEM NOTIFICATION
    # banner, handled above); a peer/subagent message STARTS with the sentence AND carries an `<agent-message` tag.
    if stripped.startswith("Another Claude session sent a message:") and "<agent-message" in text:
        return True
    return False


def collapse(text):
    return re.sub(r"\s+", " ", (text or "")).strip()


def extract_quotes_from_summary(text):
    """Find the 'All user messages' section (bounded by the next top-level
    numbered heading, or end of text) and pull every quoted span out of it,
    in order. Returns a list of raw (uncollapsed) quote strings."""
    lines = text.split("\n")
    heading_idx = None
    for i, ln in enumerate(lines):
        if USER_MESSAGES_HEADING_LINE_RE.match(ln):
            heading_idx = i
            break
    if heading_idx is None:
        return []
    end_idx = len(lines)
    for j in range(heading_idx + 1, len(lines)):
        ln = lines[j]
        if TOPLEVEL_NUMBERED_RE.match(ln) and not ln[:1].isspace():
            end_idx = j
            break
    # join each list item with its continuation lines, then pull the quotes out of each item
    items = []
    for ln in lines[heading_idx + 1: end_idx]:
        if not ln.strip():
            continue
        if ITEM_START_RE.match(ln) or not items:
            items.append(ln.strip())
        else:
            items[-1] = items[-1] + " " + ln.strip()
    quotes = []
    for it in items:
        body = ITEM_START_RE.sub("", it, count=1).strip()
        # v2: an item that IS one quote (opens and closes with a quote char) is taken whole — an inner
        # unescaped quote (`"… the "quoted" word …"`) must not split it into two utterances
        if len(body) >= 3 and body[0] in '"“' and body[-1] in '"”':
            quotes.append(body[1:-1].replace('\\"', '"'))
            continue
        # v3 (codex round 2): an item that OPENS with a quote is one utterance — only its leading quote
        # counts; a quote inside a trailing annotation (`"…" (already "summarized")`) is not a message.
        # An item that does not open with a quote is a prose list of several quotes: take them all.
        matches = list(QUOTE_RE.finditer(it))
        if body[:1] in '"“':
            if not matches:
                # v4 (codex round 3): an item that opens with a quote whose closing quote is missing is still
                # one utterance — capture through the item boundary instead of dropping it silently
                quotes.append(body[1:].rstrip().replace('\\"', '"'))
                continue
            matches = matches[:1]
        for m in matches:
            q = m.group(1) if m.group(1) is not None else m.group(2)
            quotes.append(q.replace('\\"', '"'))
    return quotes


def normalize_utterance(text):
    """Collapse whitespace and drop a trailing ellipsis so a truncated summary quote and its raw
    original compare equal."""
    return collapse(text).rstrip("…. ").strip()


def is_duplicate(summary_text, raw_norms):
    """v2 (codex round 1): the v1 rule compared only the first 40 chars, so two DISTINCT requests
    sharing an opening phrase collapsed into one. Now: equal after normalisation, or one is a prefix
    of the other and the shorter side is at least 40 chars (a truncated quote of the same utterance)."""
    q = normalize_utterance(summary_text)
    if not q:
        return True
    q_trunc = bool(TRUNCATION_RE.search(collapse(summary_text)))
    for r in raw_norms:
        if q == r:
            return True
        # v6 (codex round 5): a prefix relation alone is not a duplicate — a distinct follow-up may share a long
        # opening. Only a quote that visibly ends in a truncation marker («…» / «...») is folded into the longer text.
        if q_trunc and len(q) >= 20 and r.startswith(q):
            return True
    return False


def format_ts(ts):
    if not ts:
        return "\u2014"  # —
    # "2026-09-17T05:56:11.019Z" -> "09-17 05:56"
    m = re.match(r"^\d{4}-(\d{2})-(\d{2})T(\d{2}):(\d{2})", ts)
    if not m:
        return "\u2014"
    mm, dd, hh, mi = m.groups()
    return "%s-%s %s:%s" % (mm, dd, hh, mi)


def md_escape(text):
    return (text or "").replace("|", "\\|")


HOOK_MATCH_WINDOW_S = 1800  # a queued message can reach the transcript long after the hook saw it; further apart = a repeat, not the same message


def parse_ts(ts):
    """transcript timestamps are UTC («…Z»); hook timestamps are local naive («YYYY-MM-DDTHH:MM:SS»). -> aware UTC datetime or None."""
    c = parse_ts_candidates(ts)
    return c[0] if c else None


TS_SHAPE_RE = re.compile(r"^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d+)?Z?$")


def parse_ts_candidates(ts):
    """-> [aware UTC datetimes]. A local naive time inside a DST fall-back hour names TWO instants (fold 0 and 1);
    both are returned so the matcher can use the nearer one (codex 2026-10-19: picking one created a duplicate row)."""
    if not isinstance(ts, str) or not TS_SHAPE_RE.match(ts):
        return []     # exact shape only — `ts[:19]` alone accepted trailing garbage as a valid time (codex R2)
    try:
        dt = datetime.datetime.strptime(ts[:19], "%Y-%m-%dT%H:%M:%S")
    except ValueError:
        return []
    if ts.endswith("Z"):
        return [dt.replace(tzinfo=datetime.timezone.utc)]
    out = []
    for fold in (0, 1):
        u = dt.replace(fold=fold).astimezone(datetime.timezone.utc)
        if u not in out:
            out.append(u)
    return out


def default_hook_path(transcript_path):
    sid = os.path.splitext(os.path.basename(transcript_path))[0]
    hub = os.environ.get("FH_HUB") or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    return os.path.join(hub, "tracks", "_meta", "utterances", sid + ".jsonl")


def read_hook_channel(path):
    """-> (state, rows, bad_lines, detail). state: «read» · «absent» · «error». rows: [{ts, text, truncated}]."""
    if not os.path.lexists(path):
        return "absent", [], 0, ""
    if not os.path.isfile(path):
        return "error", [], 0, "not a regular file"
    rows, bad = [], 0
    try:
        with open(path, "rb") as f:
            for raw in f:
                try:
                    line = raw.decode("utf-8").strip()   # strict: a replaced byte would make a different text and a spurious H row
                    if not line:
                        continue
                    d = json.loads(line)
                except Exception:
                    bad += 1
                    continue
                if not isinstance(d, dict) or not isinstance(d.get("text"), str) or not d["text"].strip():
                    bad += 1
                    continue
                if not parse_ts_candidates(d.get("ts")):
                    bad += 1    # the hook always writes ts; without it the time window cannot apply, so the row is not trusted
                    continue
                rows.append({"ts": d.get("ts"), "text": strip_leading_reminders(d["text"]), "truncated": d.get("truncated") is True})  # v12: same text as the transcript row it pairs with
    except OSError as e:
        return "error", [], 0, e.strerror or "unreadable"
    return "read", rows, bad, ""


# v13 (2026-11-23): a message from another Claude session reaches UserPromptSubmit too, so the hook record keeps it as
# bare text. The transcript marks the same turn origin.kind=peer and drops it; the hook channel did not, and it came back
# as an H row (390 in one governor's record). Envelope-shaped like EXCLUDE_ENVELOPES: it must START with the tag and
# END with its closing tag. The whole text must be one or more complete envelopes with only whitespace between them
# (the app batches messages that arrive together into one turn) — an operator turn that mentions the tag mid-text, or
# that writes its own words after an envelope, is still a request (codex R1). A message longer than the hook keeps is
# stored truncated, without its closing tag: then the opening tag must carry the sender attribute the app writes.
PEER_ONE_RE = r"<cross-session-message(?:\s[^>]*)?>(?:(?!</cross-session-message>).)*</cross-session-message>"
PEER_ENVELOPES_RE = re.compile(r"\s*(?:" + PEER_ONE_RE + r"\s*)+", re.S)
PEER_OPEN_WITH_SENDER = '<cross-session-message from="'


def peer_envelope_count(row):
    """-> how many peer messages this hook row is (0 = an operator turn)."""
    t = row.get("text") or ""
    if row.get("truncated"):
        return 1 if t.strip().startswith(PEER_OPEN_WITH_SENDER) else 0
    if not PEER_ENVELOPES_RE.fullmatch(t):
        return 0
    return len(re.findall(PEER_ONE_RE, t, re.S))


def merge_hook_rows(raw_rows, hook_rows):
    """-> (hook_only, matched_count). Both channels record the same conversation in the same order, so pairing is
    ORDER-PRESERVING, not nearest-first: hook rows in time order each take the EARLIEST unpaired transcript row of equal
    normalized text inside HOOK_MATCH_WINDOW_S. Exact-text pairs (any row) are made first and truncated-prefix pairs
    second, so a truncated hook row cannot take the row another hook row matches exactly. Still greedy, not an optimal
    assignment — a named residual. (codex 2026-10-19: nearest-first greedy turned two
    repeated «yes» pairs into three rows.) A transcript row with no usable time pairs on text alone."""
    raw_norms = [normalize_utterance(r["text"]) for r in raw_rows]
    raw_dts = [parse_ts(r["ts"]) for r in raw_rows]
    order = sorted(range(len(hook_rows)), key=lambda k: (min(parse_ts_candidates(hook_rows[k]["ts"]) or [datetime.datetime.max.replace(tzinfo=datetime.timezone.utc)]), k))
    used, paired = set(), set()

    def within(hdts, i):
        if raw_dts[i] is None or not hdts:
            return True
        return min(abs((h - raw_dts[i]).total_seconds()) for h in hdts) <= HOOK_MATCH_WINDOW_S

    for prefix_pass in (False, True):
        for k in order:
            h = hook_rows[k]
            if k in paired or (prefix_pass and not h["truncated"]):
                continue     # pass 1 = exact text for every row (a truncated row whose text is exact counts); pass 2 = prefixes
            hn = normalize_utterance(h["text"])
            hdts = parse_ts_candidates(h["ts"])
            cands = [i for i, rn in enumerate(raw_norms)
                     if i not in used and (rn == hn or (prefix_pass and hn and rn.startswith(hn))) and within(hdts, i)]
            if cands:
                best = min(cands, key=lambda i: (raw_dts[i] is None, raw_dts[i] or 0, i))
                used.add(best); paired.add(k)
    hook_only = []
    for k in order:
        if k in paired:
            continue
        hdts = parse_ts_candidates(hook_rows[k]["ts"])
        hook_only.append({"ts": hdts[0].strftime("%Y-%m-%dT%H:%M:%SZ") if hdts else None, "text": hook_rows[k]["text"]})
    return hook_only, len(paired)


def do_extract(transcript_path, out_path, utterances_path=None):
    if not os.path.isfile(transcript_path):
        sys.stderr.write("error: transcript not found: %s\n" % transcript_path)
        return 10

    raw_rows = []          # [{ts, text}]
    summary_texts = []      # raw compaction-entry text, in order
    line_count = 0
    parse_errors = 0

    with open(transcript_path, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            line_count += 1
            line = line.strip()
            if not line:
                continue
            try:
                entry = json.loads(line)
            except Exception:
                parse_errors += 1
                continue
            if entry.get("type") != "user":
                continue
            text, has_text = get_text_and_kind(entry)
            if not has_text or text is None or text.strip() == "":
                continue
            text = text.lstrip("\ufeff")  # v5: a BOM before the compaction prefix hid the summary channel
            text = strip_leading_reminders(text)  # v12: the operator's words, not the prepended reminder blocks
            if entry.get("isCompactSummary") is True:
                # v11: the flag Claude Code sets on compaction entries — primary signal; the text shape is the fallback
                summary_texts.append(text)
                continue
            if origin_kind(entry) == "human" or entry.get("promptSource") in ("typed", "queued"):
                raw_rows.append({"ts": entry.get("timestamp"), "text": text})
                continue
            # v5 (codex round 4): the compaction prefix alone is not proof — an ordinary utterance can start with
            # it. A compaction entry also carries a «user messages» section; without one it is a raw utterance.
            if text.lstrip().startswith(COMPACTION_PREFIX) and any(USER_MESSAGES_HEADING_LINE_RE.match(l) for l in text.split("\n")) \
                    and extract_quotes_from_summary(text):
                # v7 (codex round 6): boilerplate + heading is still not proof — a user drafting a compaction
                # TEMPLATE has both and no quoted items. Only a section that yields ≥1 quote is a summary.
                summary_texts.append(text)
                continue
            if is_excluded(text, entry):
                continue
            raw_rows.append({"ts": entry.get("timestamp"), "text": text})

    hook_path = utterances_path or default_hook_path(transcript_path)
    hook_state, hook_rows, hook_bad, hook_detail = read_hook_channel(hook_path)
    hook_peer = sum(peer_envelope_count(h) for h in hook_rows)
    hook_rows = [h for h in hook_rows if not peer_envelope_count(h)]   # counted below, never silently
    hook_only, hook_matched = merge_hook_rows(raw_rows, hook_rows)

    # summary quotes are compared against the transcript rows only, as before: matching them against hook-only rows
    # too dropped a distinct request that happened to repeat a short quote (codex 2026-10-19). A duplicate row is the
    # safe direction; a missing one is not.
    raw_norms = [normalize_utterance(r["text"]) for r in raw_rows]

    summary_found_total = 0
    summary_rows = []  # [{text}]
    seen_summary = []   # summary-vs-summary duplicates (the same quote restated by a later summary)
    for stext in summary_texts:
        quotes = extract_quotes_from_summary(stext)
        summary_found_total += len(quotes)
        for q in quotes:
            if is_duplicate(q, raw_norms) or is_duplicate(q, seen_summary):
                continue
            seen_summary.append(normalize_utterance(q))
            summary_rows.append({"text": q})

    n_raw = len(raw_rows)
    n_summary_found = summary_found_total
    n_summary_added = len(summary_rows)
    rc = 2 if (parse_errors or hook_bad or hook_state == "error") else 0  # v5: an unparsable line may have been an utterance — loud, never rc=0

    lines_out = []
    title = "# 세션 요청 체크리스트 (스켈레톤) — %s" % os.path.basename(transcript_path)
    lines_out.append(title)
    lines_out.append("")
    lines_out.append(
        "\ucc44\ub110 2/2 \uc5f4\uc74c \u2014 raw %d\uac74 \u00b7 \uc555\ucd95 \uc694\uc57d %d\uac74(\uc911\ubcf5 \uc81c\uac70 \ud6c4 %d\uac74 \ucd94\uac00)"
        % (n_raw, n_summary_found, n_summary_added)
    )
    lines_out.append(chr(0x1F4CE) + " " + "원장 = %s (%d lines)" % (transcript_path, line_count))
    if parse_errors:
        lines_out.append("🟥 JSONL 파싱 실패 %d줄 — 그 줄의 발화는 이 표에 없다 (rc=2)" % parse_errors)
    if hook_state == "read":
        lines_out.append("🪝 훅 기록 채널 읽음 — %d건 · 전사와 일치 %d건 · 훅 전용 %d건 (행 번호 H = 훅 전용, S = 요약, 숫자 = 전사)"
                         % (len(hook_rows), hook_matched, len(hook_only)))
    elif hook_state == "absent":
        lines_out.append("🟨 훅 기록 채널 안 읽음 — 파일 없음: %s (0건이 아니라 미열람; 훅이 안 걸렸거나 다른 허브일 수 있다)" % hook_path)
    else:
        lines_out.append("🟥 훅 기록 채널 오류 — %s: %s (rc=2; 전사 행은 그대로 아래에 있다)" % (hook_path, hook_detail))
    if hook_peer:
        lines_out.append("🪝 훅 기록 중 다른 세션 메시지 %d건은 운영자 발화가 아니라 표에서 뺐다" % hook_peer)
    if hook_bad:
        lines_out.append("🟥 훅 기록 %d줄 해석 실패 — 그 줄의 발화는 이 표에 없을 수 있다 (rc=2)" % hook_bad)
    lines_out.append("")
    lines_out.append(
        "| # | \uc2dc\uac01 | \ubc1c\ud654(\uc694\uc9c0) | \uc0c1\ud0dc | \uc99d\uac70 | \uc0ac\uc720 / \ub0a8\uc740 \uac83 | \uc81c\uc548(\uc774\ubc88 \uc138\uc158 vs \uc774\uc6d4) |"
    )
    lines_out.append("|---|---|---|---|---|---|---|")

    n = 0
    for r in raw_rows:
        n += 1
        blurb = collapse(r["text"])
        if len(blurb) > 160:
            blurb = blurb[:160] + "\u2026"
        lines_out.append(
            "| %d | %s | %s |  |  |  |  |" % (n, format_ts(r["ts"]), md_escape(blurb))
        )

    h = 0
    for r in hook_only:
        h += 1
        blurb = collapse(r["text"])
        if len(blurb) > 160:
            blurb = blurb[:160] + "\u2026"
        lines_out.append(
            "| H%d | %s | %s |  |  |  |  |" % (h, format_ts(r["ts"]), md_escape(blurb))
        )

    s = 0
    for r in summary_rows:
        s += 1
        blurb = collapse(r["text"])
        if len(blurb) > 160:
            blurb = blurb[:160] + "\u2026"
        lines_out.append(
            "| S%d | (요약) | %s |  |  |  |  |" % (s, md_escape(blurb))
        )

    # Re-running extract on a sheet that is already filled must not wipe it (2026-10-18: the mid-session nudge
    # tells the session to re-extract into the SAME file; a plain overwrite erased 259 filled rows' 상태/증거).
    # Carry the four judgement cells forward by (시각, 발화) — both are generated deterministically — and keep
    # any filled row that no longer matches in a section at the end: dropped judgements are named, never lost.
    # A session that crosses midnight gets a NEW dated file (the hook and session_close_check name it by today's date), so
    # carry_forward also reads the same session's earlier-dated sheets — before 2026-12-01 it read only this file, and a
    # session running 11-14 → 12-01 came back with 92 of 2081 rows judged (11-28 had 1815).
    if out_path:
        lines_out = carry_forward(lines_out, out_path)

    content = "\n".join(lines_out) + "\n"
    sys.stdout.write(content)

    if out_path:
        with open(out_path, "w", encoding="utf-8") as f:
            f.write(content)

    return rc


def _cells(line):
    """split a markdown table row on unescaped «|» (md_escape writes «\\|»); None if not a 7-cell data row."""
    if not line.startswith("| "):
        return None
    parts, cur, i = [], "", 0
    while i < len(line):
        ch = line[i]
        if ch == "\\" and i + 1 < len(line) and line[i + 1] == "|":
            cur += "\\|"; i += 2; continue
        if ch == "|":
            parts.append(cur); cur = ""
        else:
            cur += ch
        i += 1
    parts.append(cur)
    cells = [c.strip() for c in parts[1:-1]]
    return cells if len(cells) == 7 else None


CARRY_HEADING = "## 이전 결과서에서 이어받지 못한 판정"
KEEP_HEADING = "## 이전 결과서의 표 밖 내용 (extract 가 다시 만들지 않는 줄 — 원래 순서)"
# Lines do_extract writes itself, matched by their WHOLE shape (a stale copy, whose counts changed between runs, is not
# the operator's content). Whole-line, not prefix: a note the person starts with «🟥 훅 기록 …» or appends to a status
# line is theirs and must survive (independent review 2026-11-15 reproduced prefix matching dropping both).
_GENERATED_LINE_RES = tuple(re.compile(p) for p in (
    r"^# 세션 요청 체크리스트 \(스켈레톤\) — [^\n]+$",
    r"^채널 2/2 열음 — raw \d+건 · 압축 요약 \d+건\(중복 제거 후 \d+건 추가\)$",
    "^" + chr(0x1F4CE) + r" 원장 = .* \(\d+ lines\)$",
    r"^🟥 JSONL 파싱 실패 \d+줄 — 그 줄의 발화는 이 표에 없다 \(rc=2\)$",
    r"^🪝 훅 기록 채널 읽음 — \d+건 · 전사와 일치 \d+건 · 훅 전용 \d+건 \(행 번호 H = 훅 전용, S = 요약, 숫자 = 전사\)$",
    r"^🟨 훅 기록 채널 안 읽음 — 파일 없음: .* \(0건이 아니라 미열람; 훅이 안 걸렸거나 다른 허브일 수 있다\)$",
    r"^🟥 훅 기록 채널 오류 — .*: .* \(rc=2; 전사 행은 그대로 아래에 있다\)$",
    r"^🟥 훅 기록 \d+줄 해석 실패 — 그 줄의 발화는 이 표에 없을 수 있다 \(rc=2\)$",
    r"^🪝 훅 기록 중 다른 세션 메시지 \d+건은 운영자 발화가 아니라 표에서 뺐다$",
    r"^↩️ 이전 결과서에서 판정 \d+줄 이어받음 · 못 맞춘 판정 \d+줄은 맨 아래 «이전 결과서에서 이어받지 못한 판정»에 보존"
    r"( · 표 밖 줄 \d+줄은 맨 아래 «이전 결과서의 표 밖 내용»에 보존)?$",
    r"^↩️ 같은 세션 앞 날짜 결과서 \d+개를 읽음 · 판정이 그 결과서와 같은 줄 \d+줄 \(같은 시각 · 같은 발화 · 같은 순번, 새 날짜 결과서가 우선\)$",
))
# the dated name the hook and session_close_check give a sheet: session_checklist_<YYYY-MM-DD>_<session id, 8 chars>.md
_SHEET_NAME_RE = re.compile(r"^session_checklist_(\d{4}-\d{2}-\d{2})_([0-9A-Za-z]{8})\.md$")
_GENERATED_ROW_ID_RE = re.compile(r"^(\d+|H\d+|S\d+)$")   # the «#» ids do_extract writes: 7 · H2 · S1
_GENERATED_HEADER = "| # | 시각 | 발화(요지) | 상태 | 증거 | 사유 / 남은 것 | 제안(이번 세션 vs 이월) |"
_GENERATED_SEPARATOR = "|---|---|---|---|---|---|---|"


def _carry_skip(c):
    """rows carry_forward never reads as a checklist row: a header («#» · empty first cell) or a separator in any
    markdown spelling. ONE definition for both passes — when carry_forward skipped a row and _unconsumed assumed
    carry_forward had it, the row vanished (review R3: «| --- | … |», «| :--- | … |», a person's «| # | … |» header)."""
    if c[0] in ("#", "") or all(re.fullmatch(r":?-+:?", x) for x in c):
        return True
    return c[0] != "-" and set(c[0]) <= set("-")      # «-» alone is an orphan row, not a separator


def _is_generated(line):
    return line in (CARRY_HEADING, KEEP_HEADING) or any(r.match(line) for r in _GENERATED_LINE_RES)


def _fenced(old):
    """indices of lines inside a CLOSED fenced code block, markers included — a person's code is kept verbatim, never
    read as table rows or separators (review 2026-11-15). Same opener rule as load_tables (FENCE_RE: same character,
    closer at least as long). An unclosed fence is ignored here, and so is an opener whose closer lies beyond extract's
    own table header: either way the live table was swallowed and every judgment below it detached (review R2)."""
    idx, opened = set(), None   # opened = (index, char, length)
    for i, l in enumerate(old):
        if l == _GENERATED_HEADER and opened is not None:
            opened = None   # a fence never spans extract's own table: an opener above it is unclosed (review R2 repro)
            continue
        m = FENCE_RE.match(l)
        if not m:
            continue
        tick = m.group(1)
        if opened is None:
            opened = (i, tick[0], len(tick))
        elif tick[0] == opened[1] and len(tick) >= opened[2] and l.strip() == tick:
            idx.update(range(opened[0], i + 1)); opened = None
    return idx


def _unconsumed(old, lines_out):
    """lines of the previous sheet that the table parser does not consume and extract does not regenerate —
    a result-sheet section written below the table, a preface above it, prose between (2026-11-14 harvest H3: 13 such
    lines vanished on one re-extract), closed fenced code verbatim, a person's own 7-column separator, and a hand-added
    row with empty judgment cells whose «#» is not an id extract writes. Kept in their original order; outside fences blank runs collapse and edges are
    trimmed, so a re-run over its own output yields the same block (idempotent)."""
    regenerated = set(lines_out)
    fenced = _fenced(old)
    kept = []
    for i, l in enumerate(old):
        if i in fenced:
            kept.append(l); continue
        if not l.strip():
            if kept and kept[-1] != "":
                kept.append("")
            continue
        if l == _GENERATED_SEPARATOR:
            # regenerated only where extract writes it — right under its own header; a person's 7-column table keeps it
            if i > 0 and old[i - 1] == _GENERATED_HEADER:
                continue
            kept.append(l); continue
        if l in regenerated or _is_generated(l):
            continue
        c = _cells(l)
        if c is not None:
            # a row carry_forward reads (not _carry_skip, has a judgment) is carried or orphaned there; an empty row
            # with an id extract writes (7 · H2 · S1) is a skeleton row from some run — never the person's content,
            # even when this run no longer writes it (review R2). Everything else — a person's own header, separator
            # or empty labelled row — is kept here (the generated header was already dropped as `regenerated`).
            if not _carry_skip(c) and any(c[3:]):
                continue                               # carry_forward carries or orphans it
            if not _carry_skip(c) and _GENERATED_ROW_ID_RE.match(c[0]):
                continue                               # an empty skeleton row from some run
        kept.append(l)
    while kept and kept[-1] == "":
        kept.pop()
    return kept


def _read_sheet(path):
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        text = f.read()
    return (text[1:] if text.startswith("\ufeff") else text).split("\n")   # a BOM (Notepad) broke every ^-anchored match


def _earlier_sheets(out_path):
    """the same session's sheets dated BEFORE out_path's date, newest first. Only the dated name counts: a later date,
    another session id, or a name that does not have the dated shape is never read (and out_path without that shape
    reads no other sheet at all)."""
    m = _SHEET_NAME_RE.match(os.path.basename(out_path))
    if not m:
        return []
    d = os.path.dirname(out_path) or "."
    try:
        names = os.listdir(d)
    except OSError:
        return []
    found = []
    for n in names:
        k = _SHEET_NAME_RE.match(n)
        if k and k.group(2) == m.group(2) and k.group(1) < m.group(1):
            found.append((k.group(1), os.path.join(d, n)))
    return [p for _, p in sorted(found, reverse=True)]


def _earlier_judgments(out_path):
    """(시각, 발화) → list by occurrence: element i is the judgment cells of the i-th row with that key, taken from the
    newest earlier sheet that judges THAT occurrence (None when no earlier sheet does). Position matters because the
    same minute and the same words can repeat; a list per key let a newer sheet's partial list hide an older sheet's
    judgment of a later occurrence, and let a filled first occurrence shift the next one (codex R1, 2026-12-01).
    Only the main table's generated rows count (ids 7 · H2 · S1, outside fences, above the carry/kept sections);
    a sheet that cannot be read is skipped."""
    best = {}
    for p in _earlier_sheets(out_path):
        try:
            old = _read_sheet(p)
        except OSError:
            continue
        fenced, mine = _fenced(old), {}
        for i, l in enumerate(old):
            if l.startswith(CARRY_HEADING) or l.startswith(KEEP_HEADING):
                break
            if i in fenced:
                continue
            c = _cells(l)
            if not c or _carry_skip(c) or not _GENERATED_ROW_ID_RE.match(c[0]):
                continue
            mine.setdefault((c[1], c[2]), []).append(c[3:] if any(c[3:]) else None)
        for k, v in mine.items():                      # newest first: a newer sheet's judgment of an occurrence wins
            cur = best.setdefault(k, [])
            for n, cells in enumerate(v):
                if n >= len(cur):
                    cur.append(cells)
                elif cur[n] is None:
                    cur[n] = cells
    return best


def carry_forward(lines_out, out_path):
    try:
        old = _read_sheet(out_path)
    except OSError:
        old = []                                       # a new day's sheet: only the earlier sheets can carry
    prev, pos, orphans_prev = {}, {}, []
    in_orphans = in_table = past_table = False
    fenced = _fenced(old)
    for i, l in enumerate(old):
        if i in fenced:
            continue                                   # a person's code block: kept verbatim by _unconsumed
        if l.startswith(CARRY_HEADING):
            in_orphans = True; in_table = False; past_table = True; continue
        if l.startswith(KEEP_HEADING):
            in_table = False; past_table = True; continue
        if l == _GENERATED_HEADER and not past_table:
            in_table = True
        c = _cells(l)
        # «-» alone is how an orphan row is written (below) — not a separator. Reading it as one dropped every orphan
        # judgment on the SECOND re-extract (found 2026-11-15 by the idempotency lane L55; origin/main reproduces it).
        if not c or _carry_skip(c):
            continue
        if in_table and _GENERATED_ROW_ID_RE.match(c[0]):
            # extract's own row: remember its judgment BY OCCURRENCE (None when empty), so a repeated key (same minute,
            # same words) whose first occurrence is empty does not hand the second's judgment to the first (codex R2,
            # 2026-12-01 — with the cross-day pass that shift also duplicated the judgment).
            pos.setdefault((c[1], c[2]), []).append(c[3:] if any(c[3:]) else None)
            continue
        if not any(c[3:]):
            continue                                   # an empty row has nothing to carry
        if in_orphans:
            orphans_prev.append(l); continue           # earlier orphans stay orphans unless they match below
        prev.setdefault((c[1], c[2]), []).append(c[3:])   # other judged rows: a queue per key, in order
    used, out, seen = 0, [], {}
    for l in lines_out:
        c = _cells(l)
        key = (c[1], c[2]) if c else None
        if c and not _carry_skip(c) and _GENERATED_ROW_ID_RE.match(c[0]) and not any(c[3:]):
            n = seen.get(key, 0); seen[key] = n + 1
            mine = pos.get(key, [])
            if n < len(mine) and mine[n] is not None:
                out.append("| %s | %s | %s | %s | %s | %s | %s |" % tuple(c[:3] + mine[n]))
                mine[n] = None; used += 1; continue
            if prev.get(key):
                out.append("| %s | %s | %s | %s | %s | %s | %s |" % tuple(c[:3] + prev[key].pop(0)))
                used += 1; continue
        out.append(l)
    for k, mine in pos.items():                        # a judged occurrence this run no longer writes stays visible
        for v in mine:
            if v is not None:
                prev.setdefault(k, []).append(v)
    # Rows still empty: fill from the same session's earlier-dated sheets, occurrence by occurrence. They only fill a
    # matching row — an earlier sheet's unmatched rows are not orphaned here (they stay in that day's file).
    earlier, from_earlier, same_as_earlier = _earlier_judgments(out_path), 0, 0
    if earlier:
        filled, seen = [], {}
        for l in out:
            c = _cells(l)
            if not c or _carry_skip(c) or not _GENERATED_ROW_ID_RE.match(c[0]):
                filled.append(l); continue
            key = (c[1], c[2]); n = seen.get(key, 0); seen[key] = n + 1
            cand = earlier.get(key, [])
            cells = cand[n] if n < len(cand) else None
            if cells is not None and not any(c[3:]):
                filled.append("| %s | %s | %s | %s | %s | %s | %s |" % tuple(c[:3] + cells))
                from_earlier += 1; same_as_earlier += 1; continue
            if cells is not None and c[3:] == cells:
                same_as_earlier += 1
            filled.append(l)
        out = filled
    used += from_earlier                               # an earlier day's sheet is a previous result sheet too
    orphans = ["| %s | %s | %s | %s | %s | %s | %s |" % ((("-",) + k + tuple(v))) for k, vs in prev.items() for v in vs]
    orphans += orphans_prev
    kept = _unconsumed(old, lines_out)
    if used or orphans or kept:
        msg = "↩️ 이전 결과서에서 판정 %d줄 이어받음 · 못 맞춘 판정 %d줄은 맨 아래 «이전 결과서에서 이어받지 못한 판정»에 보존" % (used, len(orphans))
        if kept:
            msg += " · 표 밖 줄 %d줄은 맨 아래 «이전 결과서의 표 밖 내용»에 보존" % sum(1 for l in kept if l)
        out.insert(4, msg)
    if same_as_earlier:
        # a STATE count (rows whose judgment equals the earlier sheets'), not an action count, so the first run and an
        # unchanged re-run print the same line (codex R1: the action count made them differ)
        out.insert(4, "↩️ 같은 세션 앞 날짜 결과서 %d개를 읽음 · 판정이 그 결과서와 같은 줄 %d줄 (같은 시각 · 같은 발화 · 같은 순번, 새 날짜 결과서가 우선)"
                   % (len(_earlier_sheets(out_path)), same_as_earlier))
    if orphans:
        out += ["", CARRY_HEADING, "", "| # | 시각 | 발화(요지) | 상태 | 증거 | 사유 / 남은 것 | 제안(이번 세션 vs 이월) |",
                "|---|---|---|---|---|---|---|"] + orphans
    if kept:
        out += ["", KEEP_HEADING, ""] + kept
    return out


# ---------------------------------------------------------------------------
# check
# ---------------------------------------------------------------------------

SPLIT_PIPE_RE = re.compile(r"(?<!\\)\|")


def split_row(line):
    r"""v5 (codex round 4): `\|` is a literal pipe inside a cell (the utterance column carries them), not a
    column boundary — a naive split shifted every later column and the checker read the wrong 상태 cell."""
    s = line.strip()
    if s.startswith("|"):
        s = s[1:]
    if s.endswith("|") and not s.endswith("\\|"):
        s = s[:-1]
    return [c.strip().replace("\\|", "|") for c in SPLIT_PIPE_RE.split(s)]


def is_separator_line(line):
    """v7 (codex round 6): the delimiter row may omit the outer pipes too (`---|---|---`)."""
    s = line.strip()
    if "|" not in s and "-" not in s:
        return False
    inner = s.strip("|")
    if inner == "":
        return False
    cells = SPLIT_PIPE_RE.split(inner)
    return len(cells) >= 2 and all(re.fullmatch(r"[\s:\-]*", c) for c in cells) and any("-" in c for c in cells)


def find_header_index(header_cells, needle):
    """v5 (codex round 4): an EXACT header cell wins; a contains-match is the fallback only when exactly one
    cell contains the needle (`이전 상태 메모` next to `상태` used to steal the status column)."""
    exact = [i for i, c in enumerate(header_cells) if c.strip() == needle]
    if len(exact) == 1:
        return exact[0]
    if len(exact) > 1:
        return -1  # ambiguous
    loose = [i for i, c in enumerate(header_cells) if needle in c]
    if len(loose) == 1:
        return loose[0]
    return -1 if len(loose) > 1 else None


def load_tables(file_path):
    """Locate every markdown table with a 상태 column. SINGLE SOURCE for both `check` and `unblocked`.

    🟥 Extracted 2026-09-19 rather than copied. This repo has a named failure for the alternative
    («관대함 갈린 중복 정규화» — two preprocessors that disagree let an input pass one and be dropped
    silently by the other). Every hardening below (v2–v7, cross-family rounds 1–6) is therefore shared:
    code fences, 4-space indented blocks, outer-pipe-less rows, and the ambiguous-header guard.

    Returns (tables, rc) where rc is None on success and an int rc when the caller must return it:
      10  file missing / no 상태-header table found
       4  DEAD CONTROL — a 상태 table exists but has ZERO data rows ("nothing measured" != "clean")
    """
    if not os.path.isfile(file_path):
        sys.stderr.write("error: file not found: %s\n" % file_path)
        return None, 10
    with open(file_path, "r", encoding="utf-8", errors="replace") as f:
        raw = f.read()
    if raw.startswith("\ufeff"):
        raw = raw[1:]
    lines = raw.splitlines()

    in_fence = [False] * len(lines)
    fence_open = None
    for i, ln in enumerate(lines):
        m = FENCE_RE.match(ln)
        if m:
            tick = m.group(1)
            if fence_open is None:
                fence_open = (tick[0], len(tick))
                in_fence[i] = True
                continue
            if tick[0] == fence_open[0] and len(tick) >= fence_open[1] and ln.strip() == tick:
                fence_open = None
                in_fence[i] = True
                continue
        in_fence[i] = fence_open is not None

    def is_code_indented(ln):
        return ln.startswith("    ") or ln.startswith("\t")

    header_idxs = []
    for i, ln in enumerate(lines):
        if in_fence[i] or is_code_indented(ln):
            continue
        s2 = ln.strip()
        if not SPLIT_PIPE_RE.search(s2) or "상태" not in s2 or i + 1 >= len(lines):
            continue
        if is_code_indented(lines[i + 1]) or not is_separator_line(lines[i + 1]):
            continue
        header_idxs.append(i)

    if not header_idxs:
        sys.stderr.write("error: no markdown table with a 상태-column header found in %s\n" % file_path)
        return None, 10

    tables = []
    for header_idx in header_idxs:
        header_cells = split_row(lines[header_idx])
        rows = []
        j = header_idx + 2
        while (j < len(lines) and lines[j].strip() != "" and SPLIT_PIPE_RE.search(lines[j])
               and not in_fence[j] and not is_code_indented(lines[j])):
            rows.append(split_row(lines[j]))
            j += 1
        tables.append((header_cells, rows))

    if sum(len(r) for _, r in tables) == 0:
        return tables, 4
    return tables, None


def do_check(file_path):
    tables, rc = load_tables(file_path)
    if rc == 10:
        print("checklist: rows=0 ok=0 violations=0 rc=10")
        return 10
    if rc == 4:
        print("checklist: rows=0 ok=0 violations=0 rc=4")
        return 4

    def cell(cells, idx):
        if idx is None or idx >= len(cells):
            return ""
        return cells[idx]

    violations = []
    ok_count = 0
    n_rows = 0

    for t_no, (header_cells, rows) in enumerate(tables, start=1):
        idx_status = find_header_index(header_cells, "상태")
        idx_evidence = find_header_index(header_cells, "증거")
        idx_reason = find_header_index(header_cells, "사유")
        idx_proposal = find_header_index(header_cells, "제안")
        # v5 (codex round 4): the canonical columns must all be present and unambiguous — a table with only
        # `#` and 상태 is not a checklist (its rows could never carry evidence / reason / proposal)
        missing = [n for n, ix in (("상태", idx_status), ("증거", idx_evidence), ("사유", idx_reason), ("제안", idx_proposal)) if ix is None]
        ambiguous = [n for n, ix in (("상태", idx_status), ("증거", idx_evidence), ("사유", idx_reason), ("제안", idx_proposal)) if ix == -1]
        if missing or ambiguous:
            sys.stderr.write("error: checklist schema — missing columns %s, ambiguous columns %s (table %d)\n" % (missing, ambiguous, t_no))
            print("checklist: rows=0 ok=0 violations=0 rc=10")
            return 10
        idx_num = None
        for i, c in enumerate(header_cells):
            if c.strip() == "#":
                idx_num = i
                break
        if idx_num is None:
            idx_num = 0
        tprefix = "" if len(tables) == 1 else "table %d " % t_no

        for pos, cells in enumerate(rows, start=1):
            n_rows += 1
            num_val = cell(cells, idx_num).strip()
            label = tprefix + (num_val if num_val else str(pos))

            # v2: a row shorter than the header is malformed — a truncated `| 1 | … | n/a |` used to pass
            if len(cells) < len(header_cells):
                violations.append("row %s short (%d cells < header %d)" % (label, len(cells), len(header_cells)))
                continue

            status_cell = cell(cells, idx_status)
            if status_cell.strip() == "":
                violations.append("row %s missing 상태" % label)
                continue
            keys = classify_status(status_cell)
            if keys is None:
                violations.append("row %s invalid 상태 (got '%s')" % (label, status_cell.strip()))
                continue

            is_na = keys == {"N/A"}
            contains_done = "DONE" in keys
            purely_done = keys == {"DONE"}
            row_ok = True

            if contains_done and is_empty_cell(cell(cells, idx_evidence)):
                violations.append("row %s DONE missing 증거" % label)
                row_ok = False

            if not is_na and not purely_done:
                if is_empty_cell(cell(cells, idx_reason)):
                    violations.append("row %s missing 사유" % label)
                    row_ok = False
                if is_empty_cell(cell(cells, idx_proposal)):
                    violations.append("row %s missing 제안" % label)
                    row_ok = False

            if row_ok:
                ok_count += 1

    for v in violations:
        print(v)

    rc = 1 if violations else 0
    extra = "" if len(tables) == 1 else " tables=%d" % len(tables)
    print("checklist: rows=%d ok=%d violations=%d rc=%d%s" % (n_rows, ok_count, len(violations), rc, extra))
    return rc


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------

RC_CONTRACT_TEXT = """rc contract (check):
  rc=0   clean        - table found, every row well-formed
  rc=1   violations   - table found, one or more rows malformed
  rc=4   DEAD CONTROL - a table with a status(\uc0c1\ud0dc) header was found but has
                        ZERO data rows (nothing measured must not read as clean)
  rc=10  input error  - file missing, or no table with a \uc0c1\ud0dc column found

check never judges whether a status is TRUE -- form only.
"""


def build_parser():
    parser = argparse.ArgumentParser(
        prog="session_checklist.py",
        description="Request-checklist close-report instrument (extract / check).",
        epilog=RC_CONTRACT_TEXT,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    sub = parser.add_subparsers(dest="cmd")

    p_extract = sub.add_parser("extract", help="extract a checklist skeleton from a transcript JSONL")
    p_extract.add_argument("--transcript", required=True)
    p_extract.add_argument("--out", default=None)
    p_extract.add_argument("--utterances", default=None,
                           help="hook record jsonl (default: <hub>/tracks/_meta/utterances/<session id>.jsonl)")

    p_unblocked = sub.add_parser(
        "unblocked",
        help="surface rows whose blocker is DONE but which are still open")
    p_unblocked.add_argument("--file", required=True)

    p_check = sub.add_parser(
        "check",
        help="validate a filled checklist",
        epilog=RC_CONTRACT_TEXT,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    p_check.add_argument("--file", required=True)

    return parser


DEP_RE = re.compile(r"\b([A-Z]{1,3}\d{1,3})\s*(?:선행|착지\s*후|이후|완료\s*후|after)\b")


def do_unblocked(file_path):
    """Surface rows whose declared BLOCKER is now DONE but which are themselves still not DONE.

    WHY THIS EXISTS (2026-09-19, measured on this repo's own checklist). Three operator requests
    degraded mid-session. They were NOT missing from the checklist — they were ON it, marked
    blocked on row A13, and A13 later landed DONE. Nothing re-read the checklist at that moment,
    so A6/A8/A9 sat unblocked and idle until the operator asked again. The operator's prescription
    was literal: "체크리스트를 쓰고 그걸 네가 테스트 한차례 끝날때마다 들여다봐야할것같아."

    🟥 This is a CHANNEL check, not a judgment (§Mechanization Boundary). It asserts a property of
    the RECORD — this row names a blocker, that blocker reads DONE, this row does not — and never
    asserts that the row *should* now be worked. A truth check would freeze today's judgment; a
    channel check ages well.

    rc contract:
      0   nothing is unblocked-and-idle, AND at least one dependency edge was found
      1   one or more rows are unblocked but still idle  (the finding)
      4   DEAD CONTROL — rows exist but ZERO dependency edges were parsed. "0 findings" from an
          instrument that found nothing to look at is not a clean bill; it is an unread channel.
      10  input error (file missing / no 상태 table), inherited from load_tables
    """
    tables, rc = load_tables(file_path)
    if rc == 10:
        print("unblocked: rows=0 edges=0 findings=0 rc=10")
        return 10
    if rc == 4:
        print("unblocked: rows=0 edges=0 findings=0 rc=4")
        return 4

    status_by_id = {}
    rows_flat = []
    for header_cells, rows in tables:
        idx_status = find_header_index(header_cells, "상태")
        if idx_status is None or idx_status == -1:
            continue
        idx_num = None
        for i, c in enumerate(header_cells):
            if c.strip() == "#":
                idx_num = i
                break
        if idx_num is None:
            idx_num = 0
        for cells in rows:
            if idx_num >= len(cells):
                continue
            rid = re.sub(r"[^A-Za-z0-9]", "", cells[idx_num]).upper()
            if not rid:
                continue
            # an empty/invalid status cell classifies to None — that row is open (idle), never a crash
            keys = classify_status(cells[idx_status] if idx_status < len(cells) else "") or set()
            status_by_id[rid] = keys
            rows_flat.append((rid, keys, cells))

    edges = 0
    findings = []
    for rid, keys, cells in rows_flat:
        # 🟥 EDGES ARE COUNTED FOR EVERY ROW, findings only for open ones. Counting edges only on
        # open rows collapsed two different nothings into the same rc=4: "every dependency was
        # resolved and closed" and "nobody ever wrote a dependency". The first is a clean run; the
        # second is an unread channel. («not found» is not «0» — the named family in this repo.)
        idle = not ("DONE" in keys or "N/A" in keys)   # classify_status returns the key "N/A", never "n/a"
        joined = " | ".join(cells)
        for m in DEP_RE.finditer(joined):
            dep = m.group(1).upper()
            if dep == rid or dep not in status_by_id:
                continue      # a pointer to a row that does not exist is a different defect (phantom)
            edges += 1
            if idle and "DONE" in status_by_id[dep]:
                findings.append((rid, dep, m.group(0)))

    # dedupe: one finding per (row, blocker)
    seen = set()
    uniq = []
    for f in findings:
        k = (f[0], f[1])
        if k not in seen:
            seen.add(k)
            uniq.append(f)

    for rid, dep, phrase in uniq:
        print("  ⚠️  %s is still open, but its blocker %s reads DONE  («%s»)" % (rid, dep, phrase))

    if edges == 0:
        print("unblocked: rows=%d edges=0 findings=0 rc=4  — DEAD CONTROL: no dependency edge parsed"
              % len(rows_flat))
        return 4
    print("unblocked: rows=%d edges=%d findings=%d rc=%d" % (len(rows_flat), edges, len(uniq), 1 if uniq else 0))
    return 1 if uniq else 0


def main(argv=None):
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.cmd == "extract":
        return do_extract(args.transcript, args.out, args.utterances)
    if args.cmd == "check":
        return do_check(args.file)
    if args.cmd == "unblocked":
        return do_unblocked(args.file)

    parser.print_help()
    return 10


if __name__ == "__main__":
    sys.exit(main())
