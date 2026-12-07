# The handoff

Reserve the file with `handoff-number.sh <UNIT>` (it writes the title line). Sections, in this order:

```
# <chain>: handoff NN (<UNIT>)

Written <date time> by the <UNIT> session (<user it ran as>, <model>, lane <n>). Tip: `<commit>` on `<branch>`, <pushed or not>,
<working tree state>. The unit log, with the table written before the first change and every step, time and number, is
`<chain-dir>/logs/<UNIT>-log.txt`.

<Two or three sentences: the unit, its result (done / partial / failed / needs the user), the headline numbers, new defects.>

## Disambiguate, then hand off (carry forward verbatim)

Take one unit, restate it as concrete steps with pass criteria before
acting, do it, verify it, then write the handoff for the next agent (state,
measured results including every FAIL, the remaining units re-split one per
session, where evidence and tools live outside the session scratchpad, and
this rule) and launch the next session.

## <What was done> (a table: item | result | measured)

## Every FAIL on the way
<Numbered. Yours too (tooling slips, wrong assumptions, a check that matched itself), each with what fixed it.>

## Defects
<New ones with their reproducer files; old ones seen again.>

## Observations (not defects)

## What changed for <NEXT> and the later units
<What the next units must do differently or may now rely on; the resource's next holder; files of record with hashes.>

## Decided for the user
<Every choice the session made in their place, one line each, with how to undo it where it matters.>

## Tools and evidence
<Paths of tools, root scratch, evidence; what each is for.>

## End checks
<Each check of CHAIN.md with its result; what the sweep listed and whose it was.>

## State
<What is running (nothing of this unit), what other lanes are doing.>

## What is left
<Every unit after this one, in order, with its prompt and model; what a later unit or the user must still show.>
```

Write numbers, not adjectives: counts, times, return codes, hashes. A reader who never saw the session must be able to take the
next unit from this file and the chain folder alone.
