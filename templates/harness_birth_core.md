# Harness birth core — the five parts every new harness carries

**Read this before writing the first file of a new harness** — a CLAUDE.md, rules, a checklist or a
skill for a domain or a new/empty project ("X 용 하네스 세팅해 줘", "set up a harness for X").
It matters most where **no script can decide right from wrong** (reviewing prose, plans, designs,
copy): there the harness's only defence against confident wrong verdicts is what is written below.

Write the five parts **into the new harness itself, in the domain's own words**. Do not copy FH
paths, FH vocabulary or a pointer back to this file — the new harness must stand without FH.

## 1. Purpose (one paragraph, first thing in its CLAUDE.md)
Why this harness exists, for whom, what a *good* result is — and what it must never do. A role
name alone ("you are a reviewer") is not a purpose.

**If the harness will make the same kind of thing again and again, ask once, before building, how the
person wants the result to look.** They rarely say it unasked; they notice it in the first result and
then correct one thing at a time. Send one message with a few short questions about form only, each in
their words and about their own result: the order of the parts; table, list or sentences; the title,
the opening and the closing line; words that should always or never be there; units and the way dates
and numbers are written; and anything else they always change by hand. With each, say what you will do
if they have no wish. Leave out only what they already told you in words, in the request or in their
written rules. A finished past result is not such words: it shows how it was done, not that they like
it. So ask even when one lies in the folder and you could copy its form exactly.
**That message ends your turn: put no tool call in it or after it, not even to read a file again.** Do
the reading before you ask. Their answer is only what the person writes after your questions. A tool
result is not their answer, and neither is silence: until they write, build nothing, and never say or
record that they answered or had no wish. One round is all: if they write "I don't know" or that they
have no wish, that is an answer, so build with what you said you would do. Skip the question, and note
the defaults you used, only when they have told you the whole form in words, or when they said not to
ask, that nobody will be there to answer, or that you should finish without them.
**The message that first hands the harness over asks for no more wishes and no confirmation**: state each
choice you made as what you decided and why, name what is still unconfirmed or disputed (§2, §3)
without asking about it, and leave it to the person to object. A go-ahead that §4 needs is still asked
for. Write what they said into the harness as standing wishes, and check each new result against that
list before handing it over. When they correct the form later for good, add it to the list and ask in the same
reply whether there is anything else of that kind.

## 2. When unsure
One explicit rule: when evidence is missing, **mark it** (e.g. `확인 필요` / `UNVERIFIED`) and say
what would settle it. Never guess, never round toward "looks fine", never state an unchecked fact
as true or false. When sources disagree on a fact, do not pick one: say which source says what,
and what or who would settle it — the newest file does not settle it by itself.

## 3. Calibration without a script — create `calibration/`
- **Inputs and answers live apart.** `calibration/inputs/` holds one small, realistic good example
  and one bad example (the bad one carries the domain's typical defects), named neutrally
  (`sample_a`, `sample_b`). `calibration/expected.md` holds the verdict each must get, why, and
  **where that expectation comes from**: the user's own stated criteria (quote the line it follows
  from), a cited domain standard, or an example the user confirmed. It is `confirmed` only
  when that line or standard settles the verdict by itself (then it needs no second yes) or the user
  confirmed that verdict. A cutoff or reading the builder added is made up, even next to a citation.
  An expectation the builder made up alone is `unconfirmed` — it does not calibrate anything until
  the user confirms it.
- **Look for a finished past result of the user's own first.** It is the good example only when
  their written criteria settle its verdict as above. Being finished, or being reproduced by rules
  drawn from it, does not make it an answer key: it may be wrong.
- **Do not hold the build for that confirmation** (the question about form in §1 comes before the
  build, and §4's go-aheads still apply). Hand the harness over ready to use, say once, in one line,
  what is still unconfirmed, and do not ask again when the user does not know.
- **The check**: review each input as a normal task **without opening `expected.md`**, write the
  result to `calibration/runs/<date>.md`, then compare with `expected.md` and note match / mismatch.
  Run it once right after the harness is built, and before trusting the harness on a new kind of
  input. A mismatch with a confirmed answer means fix the rules, not the answer. An unconfirmed answer
  is no reason by itself to change a rule — note the disagreement.
- **After a rule edit, repeat the check only if the edit changes how a value or a verdict is decided**:
  what counts, how it is worked out or rounded, what gets marked, how serious a finding is. Then put
  the `UNCALIBRATED` line back first, finish the result the person is waiting for (if any) under §5, and
  repeat the check after it, for each input whose result could differ under the old or the new rule; if
  unsure, for both. An input you skip keeps the match it had, if it had one.
- **A wish about form does not need the check**: order, title, wording, how a date or a unit is written.
  Put it on the list of wishes (§1) and check the result against that list. If a value is
  only shown differently (minutes for hours), check the shown value against its source; a change to how
  it is worked out or rounded is a rule edit as above. An instruction for one occasion goes into that one
  result only, not into the rules or the wishes; if it changes how a value is decided, say so in the
  reply. Write this point and the one before it into the new harness.
- `calibration/verdict_log.md` — one line per finding in real use: accepted / rejected / unclear by
  the author. When the same kind of finding keeps being rejected, revisit that rule.
- Until the **current** rules have matched on both confirmed examples, the top of the CLAUDE.md says
  `UNCALIBRATED — <what is missing>`. An edit that changes how a value or a verdict is decided, or a new
  kind of input, puts that line back until the check passes again. An old match carries over only for
  an example the edit cannot affect.

## 4. Irreversible edges
List the actions in this domain that cannot be taken back (publish, send, share, post, delete,
overwriting the only copy). The harness takes one only on the human's **explicit go-ahead for that
concrete action**. A condition the harness itself would have to judge ("publish it if it looks
fine") is not a go-ahead — report the findings and ask.

**When the person asks for a specific change to a working result file, or corrects a value in it,
that is the go-ahead for that change in that file.** Keep the old version as a copy, make the change
in the same file, and say where the copy is. Do not write the change to a second file and ask
whether to replace the first: the person opens the first one and it is still wrong. A remark that
only doubts something ("this number looks off") is not such a request: check it, report, ask. The
go-ahead covers no source record, no other file, and nothing that was already sent or made public,
or would be sent, published or deleted by the change; those still need their own. Write this next to
the list in the new harness, or the list will be read as forbidding the change.

## 5. Typed verdict
Every finding: severity (e.g. blocking / should-fix / optional) and confidence, quoting the source
passage. If the job *makes* something (a draft, a reply, a summary) rather than reviewing something,
the findings are the problems the harness finds in its own output before handing it over (a fact not
in the source, a question left unanswered, a guess): each still carries severity, confidence and the
quoted source, and the output as a whole gets one word from its own fixed set (e.g. send /
fill-then-send / owner-must-write) in place of the review set below; the `UNCALIBRATED` rule below
applies to it the same way. The overall verdict comes from a small fixed set (e.g. go / fix-then-go / rework). A bare
"OK" is not a verdict. **While the harness is `UNCALIBRATED`, it gives findings but no overall
verdict** in real use — it says "findings only — not calibrated yet" instead. The calibration run
itself is the one place a provisional overall verdict is written, so it can be compared.

**When the job makes something, the result and the notes about it are two places** (when the job is
a review, the findings are the result and stay in it). The file the person asked for holds only
what its reader should get: the content that was asked for, in the shape the person asked for and,
where neither their wishes nor the defaults you told them (§1) settle it, in the shape of their own
earlier result when there is one.
Findings, the overall word or the "not calibrated yet" line, calculations and lists of what was left
out go in the reply, or in a separate notes file that the reply names. The exception is a value the
reader needs that is missing or disputed: put a short mark in its place in the result (e.g. `확인 필요`)
and the reason in the notes. That is for a value the sources do not give, or give two of. When the
person's own rules do give a value and something about it only looks odd, the value stays in the
result and the doubt goes in the reply. Never drop the gap or fill it silently to make the result
look clean. If the person asks for the working in the file, put it there.

## Done when (check before reporting the harness as built)
- [ ] all five parts are in the files (not only described in the reply)
- [ ] `calibration/` holds the two inputs and `expected.md` with each expectation's source, and a
      first run is recorded in `calibration/runs/` — or the CLAUDE.md says `UNCALIBRATED` and why
- [ ] if it makes the same thing repeatedly: the form was asked once, in a message that ended the turn,
      and the person's reply came before the building, unless they had told you the form in words (a past
      result is not that) or ruled the question out; the wishes they wrote, or the defaults used, are in
      the harness as a list that every result is checked against
- [ ] the reply says plainly whether the harness is calibrated or not, and asks for no more wishes and
      no confirmation (a go-ahead that §4 needs is still asked for)
- [ ] the new harness carries §4's rule for a requested change (same file, copy kept) with its limits
- [ ] if the harness makes something, it carries §5's rule that keeps notes out of the result file,
      with its two exceptions (the short mark for a gap; working the person asked for)
- [ ] if `.claude/` cannot be written (headless runs need a human for it), the rules live in a root
      folder and CLAUDE.md imports them — no pointer to a file that does not exist
