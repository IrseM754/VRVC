# Spec change notes after the stage1 FAT (decisions of 2026-11-26)

The functional specification is a PDF
(`Functional Specification – Sorting by Height (Advanced).pdf`). I can't
edit it from here. Below is the proposed wording for each change, ready to
copy into the source document. After that, export the PDF again and record
its new SHA-256 in the FAT protocol header.

## 1. D1 – Hand couplings: accepted, spec amended (section 4.2, R4.2.1/R4.2.2)

Add after the list of Hand buttons:

> **Hand-over coupling.** A Hand button that pushes a box into the next
> section also runs the conveyor that receives the box, for as long as the
> button is held:
> - Feeder with a box at At entry: the entry conveyor too.
> - Load at the load position, while no box is at the far edge: the entry conveyor too.
> - Load at the unload position: the left exit belt too.
> - Unload at the unload position: the right exit belt too.
>
> One Feeder press feeds one box. All interlocks of section 6 apply to the
> coupled outputs as well. Reason: the HMI is operated with one mouse
> pointer, so two buttons cannot be held at once for a hand-over.

No code change; the program already behaves like this (FAT T20, T3x).

## 2. D3 – Alarm time: implemented (R9.8, unchanged)

R9.8 stays as written. Since tag `stage1-fat-3`, each alarm row shows the
local time the alarm came in, as `hh:mm:ss`, between the ID and the text.
Example:

`FIRST  F07   01:52:13   Height sensors disagree. Remove the box, check the sensors, press Reset.`

The time is taken from the PLC real-time clock (library SysTimeRtc). If the
same alarm comes in again after it was cleared, it gets a new time.

Optional wording for clarity:

> R9.8 ... the time it came in (hh:mm:ss, PLC clock) ...

## 3. D4 – Counter at the exit, box balance: implemented, spec extended

**R9.6** stays as written: the counter adds one when a box reaches the left or
right exit. This is implemented since `stage1-fat-3`.

**New requirement R9.6a (box balance):**

> The PLC also counts boxes **in**, when a box reaches At entry (feeder to
> entry conveyor). The Overview shows *boxes in cell* = in - out, together
> with both counts. The counts are cleared with the box counters.

**New fault F13 in section 7 (class C, warning):**

> | F13 | Box count does not match | Cell at rest (Auto, stopped in Idle, table at load, all conveyors off, no box on any sensor except a box waiting at At entry) and *boxes in cell* is **greater** than the box waiting at At entry (a box is missing) for 3 s | C (warning, nothing stops) | Reset (sets the in-count to match) |
>
> If *boxes in cell* is smaller than expected at rest (a box written off by an F13 Reset has reached an exit after all), the in-count is corrected without a warning. (Decision 2026-11-26, option b; tag `stage1-fat-4`.)

**Alarm text for section 9:**

> F13 – Box count: a box entered but did not reach an exit. Check the lanes and the table, press Reset.

Notes:
- F13 is a warning, like F09. It never stops the cell or blocks Start; it
  turns on the yellow lamp and the yellow warning banner. The banner names
  the warning: 'Warning: exit lane', 'Warning: box count', or both.
- F13 is checked only at rest. A box that is still between two sensors at
  that moment (on a stopped lane, or left on the table after an E-stop) also
  raises F13. That is intended: the operator should look.
- A forced exit sensor (FAT failure injection T4.09) adds one to the exit
  count. In tests, F13 can therefore appear at the next rest after an F09
  injection; Reset clears it.

## 4. From the fat-2 fix (R8.7), for completeness

The latch "table may hold a box" (`bTableSuspect`, tag `stage1-fat-2`) could be
written into section 8. Suggested wording:

> R8.7a: If a cycle stops during a table step (Load, Turn, Unload, TurnBack)
> because of an E-stop, a stopping fault or an interrupted Tipp step, the cell
> is not home until the table has been cleared in Hand (Turn, Unload for 3 s,
> Home). Start and Home are refused until then, with a hint on the HMI.
