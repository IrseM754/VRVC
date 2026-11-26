# Real-button check – stage1 FAT (about 15 minutes)

During the FAT, the script could not press the buttons on the Factory I/O
panel. It forced those inputs from CODESYS instead. This sheet repeats the
key cases with the **real panel buttons** in Factory I/O: the selector, Start,
Stop, Reset and E-stop. The other forced-input rows stay accepted on the script
evidence (decision 2026-11-26, "Short checklist").

How to work:
- Factory I/O at 1x, scene running, driver connected.
- CODESYS logged in with the boot application of the tag under test.
- Watch the Overview page (or the panel lamps) for the result.
- Tick each box, or write what you saw instead.
- Lamps are written as G Y R = green, yellow, red. Start, Stop and Reset are
  the lamps in those buttons.

Tested tag: ____________ Date: ____________ Tested by: ____________

## 1. At rest (T14, T50)

- [ ] Selector on Auto, E-stop released, nothing pressed. HMI shows mode Auto. No E-stop alarm; if one is shown, press Reset first.
- [ ] Green blinks (Auto, stopped at home). The Start lamp is on.

## 2. Start refused (T10 a–c)

- [ ] a) Selector Manual, press Start: nothing moves, mode Hand.
- [ ] b) Selector Auto, hold Stop and press Start: nothing moves.
- [ ] c) Press E-stop, press Start: nothing moves; mode Off; red blinks.
      Release the E-stop, press Start: still refused, Reset lamp blinks. Press Reset: red off, green blinks.

## 3. Normal start and Stop (T10 f, T11, T74, T54)

- [ ] Press Start: green steady, the entry conveyor flushes for about 15 s, then the first box is released.
- [ ] While the flush is running, press Stop (T74): the cell goes to Idle at once and no box is let in.
- [ ] Press Start again. When the table is turning, press Stop (T11): the Stop lamp blinks. The box still goes to its lane, the table returns, Idle. The exit belts run on for about 13 s, then stop. The Stop lamp stays on steady.

## 4. Selector during a cycle (T12)

- [ ] Start. While a box is being loaded onto the table, turn the selector to Manual: the box is finished (lane, table back), then mode Hand.

## 5. E-stop during a cycle (T13a, T13g, R8.7)

- [ ] Selector Auto, Start. During the flush, press E-stop: everything stops at once (all belts, rollers and the table), red blinks, mode Off.
      Release: nothing moves. Press Start: refused. Press Reset: cleared. Press Start: a new cycle begins.
- [ ] Press E-stop while a box is leaving the table onto a lane (unload step).
      Release and press Reset. The HMI shows "Start refused: table may hold a box". Pressing Start does nothing.
      In Hand: tap Turn, hold Unload for about 3 s, then press Home. Back in Auto, Start is accepted.

## 6. Hand and E-stop (T22)

- [ ] Selector Manual (Hand). Hold the Left belt button on the HMI, turn the selector to Auto: the belt stops. Back to Manual: it stays off.
- [ ] In Hand, hold the Right belt button and press E-stop: everything off. Release: nothing restarts. Press Reset.

## 7. Reset button and lamps (T52, T55, new F13 and alarm time)

- [ ] Press E-stop, then release it: red blinks, the Reset lamp blinks. Press Reset: both go off.
- [ ] The alarm page row for the E-stop shows the time it happened (hh:mm:ss, matching the PC clock within a few seconds). Check this before pressing Reset.
- [ ] Optional F13 check: in Auto, stopped at rest, open the Factory I/O scene and delete a box that is sitting on a lane, or let the script inject it. Within about 3 s, yellow comes on and the row reads 'F13 ... Box count'. Reset clears it.

## Result

- [ ] All boxes ticked: the forced-input rows are confirmed with the real buttons.
- Differences seen: ______________________________________________
