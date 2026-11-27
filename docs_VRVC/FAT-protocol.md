# FAT protocol – Sorting by Height (Advanced), Stage 1

## Summary

(Filled in 2026-11-23, after the run. Tag stage1-fat-1, Factory I/O at 1x.)

| | Count |
|---|---|
| Tests run | 65 of 66 |
| Passed | 64 (T13b and T13f on the rerun; T57 and T60 with a deviation) |
| Failed | 1: T13g (R8.7, box left on the table after an E-stop in an unload step is not detected). T13b and T13f also failed in run 1 and passed on the rerun; see Failures |
| Deviations | 3: D1 Hand couplings, D3 alarm rows without time, D4 counter counts at unload completion (for the user to decide). No D2. |
| Not run | 1: T13h (block T1x stopped after T13g) |
| Rows to repeat with the real panel buttons | 41: T01, T10, T11, T12, T13a, T13b, T13c, T13d, T13e, T13f, T13g, T14, T22, T23, T24, T25, T27, T28, T4.01, T4.02, T4.03, T4.04, T4.05, T4.06, T4.07, T4.08, T4.09, T4.10, T4.11, T4.12, T50, T51, T52, T53, T54, T55, T56, T70, T71, T73, T74 |

### Rerun on stage1-fat-2 (2026-11-24/25)

Tag `stage1-fat-2` (commit 73bf2a1) adds the fix for T13g. A latch, `bTableSuspect` in `FB_ModeManager`, is set when a cycle stops in a table step (Load, Turn, Unload, TurnBack) through an E-stop, a stop fault or a Tipp interruption. While it is set, `bHomePosition` is FALSE and Start and Home are refused, each with a hint. It clears after Turn and 3 s of Unload in Hand. Per the run rules, T01 was rerun from 0, followed by every block that touches the changed blocks: `FB_ModeManager`, `FB_HandControl` and `PLC_PRG`.

| | Count |
|---|---|
| Tests rerun | T01, T02, T10-T14 (T13a-h), T74, T20-T28, T30-T38, T63, T64, T4.01-T4.13, T50-T56, T61, T66, T70-T73 |
| Passed | all rerun tests, T13g and T13h included (T13h was not run on fat-1) |
| Failed | 0 |
| New deviations | 0 (D1, D3, D4 unchanged, still for the user to decide) |
| Not rerun (no changed block involved) | T57, T60, T62, T65, T67 (results of stage1-fat-1 stand) |
| Behaviour change seen | T4.04: after F04 in TurnBack the latch now makes the cell not home after Reset, and Start is refused until the table is cleared in Hand. This is what the row expects ('as T4.01: Start refused while not home'). On fat-1, home was TRUE there. |

Details: section "Rerun on stage1-fat-2" below the test table. Evidence: `fat-evidence/fat2_*`.

### stage1-fat-3 (2026-11-26, in progress)

Decisions of 2026-11-26: D1 accepted with a spec amendment; D3 and D4 implemented. Tag `stage1-fat-3` (commit 1e5d35c).

| | Status |
|---|---|
| New rows | T57b (count at the exit, box balance), T68 (F13), T60b (alarm time): PASS |
| T01 / T02 from 0 | PASS (100 boxes, 0 alarms, 0 wrong lanes, counted at the exits) |
| T4x (run B) | All 13 fault rows: detection, text with time and reaction PASS; recovery PASS for 10 of them. Recovery check to rerun for T4.02 (F09 artefact) and T4.12 (F13 artefact). T4.04 recovery hit an unprovoked F05 (open) |
| T5x, T7x, T2x, T3x | PASS (one lamp difference in T52, open) |
| T1x | T10-T12, T14, T74, T13a PASS; T13b-T13h not run (demo limit) |
| Deviations | D1 accepted (spec amended); D3 and D4 resolved. No new deviation so far |
| Real-button rows | replaced by the short checklist `FAT-real-button-checklist.md` (decision 2026-11-26) |

## Header

| | |
|---|---|
| Date | 2026-11-21 |
| Tested tag | `stage1-fat-1` (commit 182bc16) |
| Spec | `docs_VRVC/Functional Specification – Sorting by Height (Advanced).pdf`, 13 pages, PDF export of 2026-11-21 16:09 UTC (the content's last change is not recorded in the file; it already contains the 19 Nov 2026 throughput note and the start flush). SHA-256 2f1928193d8f…a66cbd. Committed as 578f3b1. |
| Spec Rev B | `docs_VRVC/Functional Specification – Sorting by Height (Advanced) rev B.pdf`, 9 pages, built 2026-11-26 from `docs_VRVC/functional-spec.md` by `docs_VRVC/build-spec-pdf.py` (reproducible). Contains D1 (4.2 hand-over coupling), D3 (9, alarm time hh:mm:ss from the PLC clock), D4 (R9.6a box balance, F13 row and alarm text, option b) and R8.7a. Applies from `stage1-fat-4`. SHA-256 d748e62e965ad13610b01993ec3c110d97afa48e80de9960d17cdc790ce70462. Not yet reviewed by the project owner. |
| Tester | Claude Code (AI assistant), on behalf of the project owner. Tests are run by scripts through the CODESYS online API (read, write, force, release), logged with time stamps. |
| PLC | CODESYS V3.5 SP22 Patch 3, CODESYS Control Win V3 x64 (demo runtime, stops after about 2 h; restarted immediately before T01) |
| Simulation | Factory I/O v2.5.10 Ultimate Edition, scene Sorting by Height (Advanced), Modbus TCP client -> 192.168.56.1:502 |
| Time scale | 1x (time-scale button off), checked before T01 |
| Box mix | as the scene's emitter delivers it (not configured by the PLC, spec section 2) |

### Rules for this run

- Only the tag above is tested. Nothing is fixed during the run. A failed
  test is logged and its block is stopped; a difference from the spec that
  still works is logged as a DEVIATION and the run carries on.
- **Operated by**: *real input* = the scene's own panel; *forced input* =
  the panel input (selector, Start, Stop, Reset, E-stop) forced from
  CODESYS because the script cannot press it (to be repeated by the owner
  with the real buttons); *HMI* = the HMI variable the page button writes
  (`PLC_PRG.fbHand.bHmi*`, `bHmiStep`, `bHmiTipp`, `bHmiReset`,
  `bHmiResetCounters`), written by the script; *injection* = a sensor
  forced from CODESYS to provoke a fault (failure injection, method given
  in the row).
- "5 clean cycles" = 5 boxes sorted after the recovery with
  `wAlarmsEver` = 0 (cleared before the 5 cycles).
- If the PLC stops during T01 (demo limit), T01 is invalid and restarts
  from 0. Any other test running when the PLC stops is repeated.

## Traceability matrix

Requirement IDs are section numbers of the spec plus a running number.
"–" in the Tests column = no test (reason given).

### Section 3 – Process

| Req | Requirement (short) | Tests |
|---|---|---|
| R3.1 | Height measured on the way to the table; tall -> left, short -> right | T01, T73 |
| R3.2 | Box loaded until it reaches the front of the table, roller stops there | T01, T35 |
| R3.3 | Table turns, passes the box off to its side, returns to load and waits | T01, T24 |
| R3.4 | Next box waits at the entry; let in only after the last box is unloaded and the table is back; one box at a time | T01, T11 |
| R3.5 | Every start from home first flushes the entry conveyor: 15 s, next box held back | T71, T72, T74 |
| R3.6 | A box left on the entry conveyor reaches the turntable entry during the flush -> F12, not sorted | T70 |

### Section 4 – Operating modes

| Req | Requirement (short) | Tests |
|---|---|---|
| R4.1.1 | Auto needs no active error, E-stop released, no stuck box | T10 |
| R4.1.2 | Auto repeats the cycle continuously | T01 |
| R4.1.3 | An error or the E-stop makes the cell leave Auto | T13a–h, T4.01–T4.12 |
| R4.2.1 | Hand from an HMI page; conveyors, Load, Unload hold-to-run | T20 |
| R4.2.2 | Turn is a toggle | T20 |
| R4.2.3 | A blocked Turn press is rejected; the table never starts later by itself | T37 |
| R4.2.4 | Switching to Hand never moves anything; Turn request starts as the table stands | T21 |
| R4.2.5 | All hand commands cleared when leaving Hand or on E-stop | T22 |
| R4.2.6 | Turn request withdrawn after a class A error or if the table output drops | T23 |
| R4.2.7 | Known limit: closed HMI keeps a held command running, E-stop is the backup | T63 (limited by the 20 s rule of section 9) |
| R4.2.8 | All section 6 interlocks stay active in Hand | T30–T38 |
| R4.2.9 | Next to each HMI button: whether that command is blocked | T31–T35, T67 |
| R4.2.10 | The E-stop still works in Hand | T22 |
| R4.3.1 | Tipp runs the same sequence one step (one movement) at a time | T24, T72 |
| R4.3.2 | After a step the cell waits: conveyors and rollers off, table stays | T24 |
| R4.3.3 | Start goes to the next step; a Start while the step moves is ignored, not stored | T24 |
| R4.3.4 | While Stop is held, Start doesn't step | T24 |
| R4.3.5 | HMI Step button does the same as Start | T24 |
| R4.3.6 | HMI shows the current step and a "ready, press Start" lamp | T24, T65 |
| R4.3.7 | Exit conveyors keep running in Tipp | T24 |
| R4.4.1 | Selector to Manual while running works like Stop, then Hand/Tipp | T12 |
| R4.4.2 | Stopped by an error: Manual switches at once, sequence back to its start | T27 |
| R4.4.3 | A box moved by hand has no height record and is never sorted from memory | T70 |
| R4.4.4 | Back to Auto from Hand needs the home position, then Start | T10, T27 |
| R4.4.5 | Tipp -> Auto keeps the step; Start continues from there | T25 |
| R4.4.6 | Tipp -> Hand sends the sequence back to its start | T26 |
| R4.4.7 | On Manual an HMI switch selects Hand or Tipp | T28 |

### Section 5 – Start / Stop / Reset

| Req | Requirement (short) | Tests |
|---|---|---|
| R5.1 | Start needs Auto, no active error, E-stop released, Stop not pressed; at the cycle start also table at load and no box half on it | T10 |
| R5.2 | A cycle left mid-way by Tipp is continued by Start | T25 |
| R5.3 | Stop finishes the box on the table, table to load, then stops | T11 |
| R5.4 | While a stop is pending no new box comes in and the next box is not moved up | T11, T74 |
| R5.5 | Exit conveyors run 13 s after the stop | T11 |
| R5.6 | Selector off Auto = Stop | T12 |
| R5.7 | E-stop: everything off at once incl. exit conveyors; nothing restarts on release | T13a–h, T22 |
| R5.8 | Reset only with the E-stop released; clears/acknowledges errors; never moves anything, never restarts or continues | T13a–h, T4.01–T4.12 |
| R5.9 | After a class A/B error never continue the step; Start = fresh cycle from home; clear in Hand first | T4.01–T4.12 |
| R5.10 | Only a Tipp-held cycle without an error is continued by Start | T25, T4.01 |
| R5.11 | Start light on when a Start press would do something | T53 |
| R5.12 | Stop light: blinks while a stop is pending, steady when stopped, off while running / a Tipp step moves | T54, T11 |
| R5.13 | Reset light blinks when a Reset would change something | T55 |
| R5.14 | All blinking lamps on one common 1 Hz blink, in step | T56 |

### Section 6 – Interlocks

| Req | Requirement (short) | Tests |
|---|---|---|
| R6.1 | Interlocks in one place before the outputs, sensors/outputs only; same in Auto and Hand | T30–T38 (code review: FB_Outputs is the only block writing FIO.o*) |
| R6.2 | Nothing moves unless the simulation runs, E-stop released, no F10/F11 | T30 |
| R6.3 | Feeder only when no box waits at the entry OR the entry conveyor runs | T31 |
| R6.4 | Entry only when table at load AND not turning, OR no box at the turntable entry | T32 |
| R6.5 | Load and Unload never together; both asked -> neither | T33 |
| R6.6 | Rollers only at a known table position, never while turning | T34 |
| R6.7 | At load only Load, only until the box reaches the front | T35 |
| R6.8 | At unload Load -> left, Unload -> right; start only with own lane entry clear; may keep running over its own box; may restart for a box it pushed there | T36 |
| R6.9 | Turn starts only with both rollers off, turntable entry clear, both lane entries clear | T37 |
| R6.10 | Turn stays on while a roller runs, a box is on the table or a lane entry is covered; only E-stop / class A drop it | T38, T23 |
| R6.11 | Exit conveyors run while the cell runs and 13 s after a stop; in Hand the operator can run them | T11, T20 |

### Section 7 – Faults

| Req | Requirement (short) | Tests |
|---|---|---|
| R7.F01 | Box not at turntable entry within 25 s while feeding; B; cleared: free box, Reset, Start from home | T4.01 |
| R7.F02 | Box not fully loaded within 7 s; B; free box, Reset, Start from home | T4.02 |
| R7.F03 | Table not at unload within 5 s; B, Turn held as is; Reset, Start from home | T4.03 |
| R7.F04 | Table not back at load within 5 s; B, Turn held as is | T4.04 |
| R7.F05 | Box not past the lane entry within 7 s while the roller runs; B, rollers stop | T4.05 |
| R7.F06 | Box at the wrong side (own height record); B | T4.06 |
| R7.F07 | High without Low > 0.2 s; B; Reset once the sensors agree | T4.07 |
| R7.F08 | At front on while a box is let in or fed; B; Reset once empty | T4.08 |
| R7.F09 | Exit sensor on > 4 s; C, yellow, cell keeps running | T4.09 |
| R7.F10 | Both table positions on; A, all off at once | T4.10, T23 |
| R7.F11 | Simulation stopped/disconnected while running or in Hand; A | T4.11 |
| R7.F12 | Box at turntable entry during the start flush, or while let in/fed without Low seen; B, box not loaded | T4.12, T70 |
| R7.13 | Classes: A all off at once; B sequence stops, fresh cycle from home after Reset; C warning only | T4.01–T4.12 |
| R7.14 | The cell remembers the first error | T4.13, T61 |
| R7.15 | F07–F12: first Reset with cause present acknowledges (red steady), error stays; cleared by a Reset once the cause is gone; never clears by itself | T4.07, T4.08, T4.12, T62 |
| R7.16 | F01–F06: Reset clears straight away | T4.01–T4.06 |
| R7.17 | Times valid at 1x only | – (setup condition, header) |
| R7.18 | Known limit: pausing Factory I/O shows as F01/F09, not F11 | – (known limit, not tested) |
| R7.F13 (new, fat-3) | Box count does not match at rest for 3 s; C, yellow, nothing stops; Reset re-syncs the in-count | T68 |

### Section 8 – Safety

| Req | Requirement (short) | Tests |
|---|---|---|
| R8.1 | E-stop: all conveyors, rollers, exit conveyors stop at once; cell stops | T13a–h |
| R8.2 | E-stop at unload/turning: table swings back with the box (documented behaviour) | T13e–g |
| R8.3 | Nothing restarts on release; red light | T13a–h |
| R8.4 | E-stop normally closed (TRUE at rest; broken wire = pressed) | T14 |
| R8.5 | Stop normally closed | T14 |
| R8.6 | Recovery: release, Reset; until Reset red blinks and Start refused, Hand already works | T13a–h |
| R8.7 | Box left on/half on the table: not home, Start refused; clear in Hand, Auto, Start | T10, T13e–g |

### Section 9 – HMI

| Req | Requirement (short) | Tests |
|---|---|---|
| R9.1 | Green steady: Auto running | T50 |
| R9.2 | Green blinking: ready, waiting for Start | T50 |
| R9.3 | Yellow steady: Manual or Tipp, or an exit blocked | T51 |
| R9.4 | Red blinking: new error or E-stop, not reset | T52 |
| R9.5 | Red steady: error seen, cause still there | T52 |
| R9.6 | Counter = total sorted, +1 when a box reaches the left or right exit | T57, T57b (fat-3) |
| R9.6a (new, fat-3) | Boxes in (At entry), boxes in cell = in - out on the Overview | T57b, T68 |
| R9.7 | HMI shows tall and short separately | T57, T66 |
| R9.8 | Error: ID and text, when it happened, what to do | T60, T60b (fat-3) |
| R9.9 | Four pages, ISA-101 high-performance style | T67 |
| R9.10 | Overview: drawing with live sensors, step, mode, running, counters | T66, T67 |
| R9.11 | Alarms: active errors with text, acknowledged or not, first marked, own Reset button | T61, T62 |
| R9.12 | Manual: button per actuator, output + blocked/rejected, Hand/Tipp switch, Step + ready lamp, Home button, "position unknown" text | T20, T34, T64, T67 |
| R9.13 | Diagnostics: step time-outs (time so far and limit), interlock permits | T67 |
| R9.14 | Modes and steps as words, never numbers | T65 |
| R9.15 | Hold-to-run stops after 20 s at most, must be pressed again | T63 |
| R9.16 | Alarm texts as listed | T60 |

### Section 10 – Acceptance

| Req | Requirement (short) | Tests |
|---|---|---|
| R10.1 | 100 cycles in a row, random mix: no unplanned stop, no wrong side, no collision | T01 |
| R10.2 | Every error F01–F12 triggered at least once, reaction as in the table | T4.01–T4.12 |
| R10.3 | E-stop pressed in every step, recovery as in section 8 | T13a–h |
| R10.4 | Failed = wrong side, crash, fallen box, undetected error, or an undescribed stop | all (pass criterion) |
| R10.5 | Throughput at least 2 boxes/min (max 30 s per box) at 1x | T02 |

### Requirements without a test

- R7.17 (times valid at 1x): a setup condition, checked in the header.
- R7.18 (pause not detected as F11): a documented known limit.

### Tests without a requirement

- T66, part "cycle times on the Overview": the cycle-time display was asked
  for in the Session 12 task, not in the spec.
- T74 checks a design decision of Part A (a Stop during the flush ends in
  Idle); it is mapped to R5.4 ("no new box comes in while a stop is
  pending"), which it serves, but the spec does not describe a Stop during
  the flush.

## Test table

Columns: ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by.
Actual and Pass/Fail are filled in during the run.

### T0x – Endurance and throughput

| ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by |
|---|---|---|---|---|---|---|
| T01 | R10.1, R3.1–R3.4, R4.1.2 | Soft PLC restarted, scene reset, 1x. Selector Auto, Reset, counters and `wAlarmsEver` cleared, Start. Run until `nTotal` = 100. Script logs every step change, every fault bit, `bRunning`, `nTall`/`nShort`. | 100 boxes in a row; `bRunning` TRUE throughout; `wAlarmsEver` = 0 (so no F06 wrong side, no F02/F08/F12 that a collision or two boxes would cause); both lanes used; scene clean at the end (screenshot) | Attempt 3 (attempts 1–2: see run log). 100 boxes in a row in 2497 s; `bRunning` TRUE throughout, never dropped; `wAlarmsEver` = 0; 54 tall to the left lane, 46 short to the right, 0 lane mismatches (`bTall` = `bTallF06` on every box). End screenshot `fat-evidence/T01_end_scene.jpg`: no box visible in that camera view. Log `fat-evidence/T01_attempt3_log.txt` | PASS | forced input (selector, Reset, Start) |
| T02 | R10.5 | From T01: `tCycleMin/Avg/Max` and `nCycles` (box to box, one unload completion to the next). | Max <= 30.0 s; >= 2 boxes per minute | `nCycles` = 99; min 24.542 s, avg 24.841 s, max 25.916 s, last 24.612 s; HMI shows '2.4 boxes/min' | PASS | – (data of T01) |

### T1x – Start / Stop / E-stop

| ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by |
|---|---|---|---|---|---|---|
| T10 | R5.1, R4.1.1, R4.4.4, R8.7 | At home, stopped. Press Start with: a) selector Manual; b) Auto, Stop held; c) Auto, E-stop pressed; d) Auto, active fault (F07 injected: iHighBox TRUE, iLowBox FALSE); e) Auto, box on the table (loaded in Hand); f) all conditions met. | a–e: refused (`bRunning` FALSE, nothing moves); f: accepted, Flush starts | a) Manual: refused, mode Hand; b) Stop held: refused, entry off; c) E-stop: refused (mode Off), released but not reset: refused (`bEStopAlarm` TRUE), after Reset cleared; d) F07 latched: refused; e) box on table (`bHomePosition` FALSE): refused; f) accepted, Flush, `sRunMode` RUN | PASS | forced input; injection (d); HMI (e) |
| T11 | R5.3, R5.4, R5.5, R5.12, R6.11 | Auto running; Stop pressed during Turn. | Stop light blinks while pending; box goes to its lane, TurnBack, Idle, `bRunning` FALSE; feeder stays off while pending; exit belts run on 13 s (±1 s) after the stop, then off; Stop light steady | Stop in Turn: Stop light samples while pending 011100111 (blinking); feeder never on while pending; box finished (n 1 -> 2), Idle, `bRunning` FALSE; exit belts off 12.3 s after Idle; then Stop light steady (pattern B00110) | PASS | forced input |
| T12 | R4.4.1, R5.6 | Auto running; selector to Manual during Load. | Box finished, table back at load, then mode Hand (Tipp switch off) | Selector to Manual in Load: Load, Turn, UnloadLeft, TurnBack finished, then Idle at load, mode Hand; box counted (n 2 -> 3) | PASS | forced input |
| T13a | R5.7, R8.1, R8.3, R8.6, R10.3, R4.1.3 | Auto; E-stop pressed in Flush. Check outputs, release, wait 3 s, Start, Hand command, Reset, recover (Hand if not home), Start. | All actuator outputs FALSE in the same read incl. exit belts; mode Off; red blinking; after release nothing moves; Start refused until Reset; Hand works before Reset; after Reset + Start a fresh cycle (Flush) and 1 box sorted | E-stop in Flush: outputs 0000000 in one read, mode Off, red blinking, row 'E-stop Emergency stop pressed. Release it, check the cell, press Reset.'; after release nothing moved for 3 s; Start refused before Reset; Hand left belt ran before Reset; after Reset fresh start, 1 box sorted (38 s) | PASS | forced input; HMI |
| T13b | as T13a | E-stop in Release. | as T13a; a box left on the entry conveyor gives F12 in the next flush (spec 3), is removed in Hand, Reset, Start | Run 1 (2026-11-22): E-stop part met; recovery: no box within 54 s, cause not logged. Rerun (2026-11-23, full step log): E-stop part met (outputs 0000000, Off, red blinking, nothing moved, Start refused, Hand ran, Reset cleared); recovery: fresh start, Flush, 1 box sorted | FAIL (run 1) / PASS (rerun) - see Failures | forced input; HMI |
| T13c | as T13a | E-stop in FeedToTurntable. | as T13b | E-stop part as T13a, all met. Next flush: F12 'FIRST F12 Box arrived without a height measurement. Remove it in Hand, press Reset.', entry and Load off, box not loaded; Reset with the box only acknowledged; cleared in Hand, Reset, fresh start, 1 box sorted | PASS | forced input; HMI |
| T13d | as T13a, R8.7 | E-stop in Load. | as T13a; box half on the table -> not home, Start refused; cleared in Hand | E-stop in Load: as T13a; after Reset box half on (`iAtTurnEntry` TRUE), `bHomePosition` FALSE; cleared in Hand; fresh start, 1 box sorted. (Start with not-home refused: shown in T10e) | PASS | forced input; HMI |
| T13e | as T13a, R8.2, R8.7 | E-stop in Turn. | as T13a; Turn drops, table swings back with the box (documented, R8.2); cleared in Hand | E-stop in Turn: as T13a; table swung back to load with the box (2.5 s later atload TRUE, front TRUE); cleared in Hand; fresh start, 1 box sorted | PASS | forced input; HMI |
| T13f | as T13e | E-stop in UnloadLeft. | as T13e | Run 1: E-stop part met; recovery: no box within 54 s, then two boxes in the cell (F02 in `wAlarmsEver`). Rerun: E-stop part met, table back at load; recovery 1 box sorted. Run 1 matches the mechanism found in T13g (box left mid-transfer, not seen by any sensor) | FAIL (run 1) / PASS (rerun) - see Failures | forced input; HMI |
| T13g | as T13e | E-stop in UnloadRight. | as T13e | Rerun (run 1 not run): E-stop 1.1 s into UnloadRight: outputs 0000000, Off, red blinking, table swung back to load. After that no sensor saw a box: `iAtFront` 0, `iAtRightEntry` 0, `iAtTurnEntry` 0, so `bHomePosition` TRUE and Reset + Start were accepted. In the recovery cycle the Load step raised `iAtFront` after 1.3 s with the new box still on `iAtTurnEntry` -> F02 'Box did not load. Free the box at the turntable entry, press Reset.' The box frozen mid-transfer was still on the table, unseen, and the new box pushed it to the front. R8.7 (box left on the table -> not home, Start refused) not met | FAIL | forced input; HMI |
| T13h | as T13a | E-stop in TurnBack. | as T13a | Not run: after T13g the cell held a box on the table (front) and one at the turntable entry; Hand Turn was correctly refused, so the script could not clear the cell (block stopped) | NOT RUN | forced input; HMI |
| T14 | R8.4, R8.5 | Read FIO.iEmergencyStop and FIO.iStop at rest; E-stop input FALSE (= pressed or broken wire). | Both TRUE at rest; FALSE on the E-stop input = Off (T13) | At rest `FIO.iEmergencyStop` TRUE, `FIO.iStop` TRUE; E-stop input FALSE -> mode Off (T13a-f) | PASS | real input (read); forced input |

### T2x – Modes

| ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by |
|---|---|---|---|---|---|---|
| T20 | R4.2.1, R4.2.2, R6.11, R9.12 | Hand, empty table at load. Hold each button 2 s: Feeder, Entry, Load, Left belt, Right belt; tap Turn twice. | Output on while held, off on release; Turn tap 1 -> table to unload, tap 2 -> back to load | Held 2 s each: Feeder, Entry, Load, Left belt, Right belt: output TRUE while held, FALSE after release. Turn tap 1: oTurn TRUE, table at unload; tap 2: oTurn FALSE, back at load. (Hand couplings: see Deviations) | PASS | HMI |
| T21 | R4.2.4 | Tipp to the end of Turn (table at unload with a box), switch to Hand. | `oTurn` stays TRUE, `bTurnReq` TRUE, nothing moves for 3 s | Tipp paused at the end of Turn (table at unload, box at front) -> Hand: `oTurn` TRUE, `bTurnReq` TRUE, nothing moved for 3 s | PASS | HMI |
| T22 | R4.2.5, R4.2.10, R5.7 | Hand: hold Left belt, selector to Auto; back to Manual. Hold Right belt, E-stop; release. | Belt off and button cleared on leaving Hand, no restart on return; E-stop: all off, mode Off, nothing restarts on release | Left belt held, selector Auto: belt FALSE, `bHmiLeftConv` cleared; back to Hand: belt stays off. Right belt held, E-stop: outputs 0000000, mode Off, button cleared; after release nothing moved for 3 s | PASS | HMI; forced input |
| T23 | R4.2.6, R6.10, R7.F10 | Hand: Turn on (empty table at unload); inject F10 (iAtLoad forced TRUE). Remove, Reset. | Class A: oTurn drops, table returns, `bTurnReq` cleared; after Reset the table does not start by itself | Table at unload by Turn; F10 injected (iAtLoad forced TRUE): `oTurn` FALSE, `bTurnReq` FALSE, table back at load; after Reset nothing moved for 3 s | PASS | HMI; injection; forced input |
| T24 | R4.3.1–R4.3.7, R3.3 | Tipp from Idle: step through Flush, Release, FeedToTurntable, Load, Turn, Unload, TurnBack. Press Step once while Feed moves. Hold Stop and press Start once at a pause. Use the panel Start for one step. | Every step pauses with `bTippReady`, conveyors/rollers off, Turn as the step needs; exit belts on; the press during Feed is ignored (no jump when the step finishes); no step while Stop is held; panel Start = HMI Step; `sStep` in words | Flush, Release, FeedToTurntable, Load, Turn, UnloadRight, TurnBack each paused with `bTippReady`; outputs at the pauses 0000011 (exit belts only), 0000111 in Turn/Unload (Turn held); Step pressed while Feed moved: ignored, the step ended in FeedToTurntable; Step pressed with Stop held: no step; panel Start used for Flush -> Release; `sStep` in words; after TurnBack -> Idle. Note: the Stop-held check used the HMI Step, not the panel Start | PASS | HMI; forced input |
| T25 | R4.4.5, R5.2, R5.10 | Tipp, pause in Load; selector Auto; Start. | HOLD after the switch, no recovery latch; Start continues from Load; box sorted; cycle goes on | Tipp paused in Load -> Auto: `sRunMode` HOLD, `bRecoveryNeeded` FALSE; Start: continued with Turn, RUN; 2 more boxes sorted, still running | PASS | HMI; forced input |
| T26 | R4.4.6 | Tipp, pause in Turn; switch to Hand. | `eState` Idle (RESET) | Tipp paused in Turn -> Hand: `eState` Idle, `sRunMode` RESET (table stays at unload with Turn held, as T21) | PASS | HMI |
| T27 | R4.4.2, R4.4.4 | Auto running; fault F03 injected; selector Manual. Clear, Home, Auto, Start. | Hand at once, `eState` Idle; Start only after home; fresh cycle | Auto running, F03 injected (iAtUnload forced FALSE in Turn), selector Manual: mode Hand at once, `eState` Idle; Start in Auto while not home: refused; cleared in Hand, Home; fresh start, 1 box sorted | PASS | injection; forced input; HMI |
| T28 | R4.4.7 | Selector Manual; `bHmiTipp` FALSE / TRUE. | Hand / Tipp | Selector Manual: `bHmiTipp` FALSE -> Hand, TRUE -> Tipp | PASS | forced input; HMI |

### T3x – Interlocks (all tried through the HMI in Hand)

| ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by |
|---|---|---|---|---|---|---|
| T30 | R6.2 | Hand; hold Left belt and Entry with a) F11 injected (iFioRunning FALSE), b) F10 injected (iAtUnload TRUE at load). | No output moves in a) and b) | Left belt + Entry held: a) F11 injected (iFioRunning FALSE): outputs 0000000; b) F10 injected (iAtUnload TRUE at load): outputs 0000000 | PASS | HMI; injection |
| T31 | R6.3 | Table at unload, box waiting at the turntable entry (T32 set-up); press Feeder while the next box reaches At entry. | Feeder stops at At entry (entry blocked), blocked lamp | Table at unload, box at the turntable entry; Feeder held: feeder stopped with the next box at At entry, `bBlkFeeder` TRUE, entry off | PASS | HMI |
| T32 | R6.4 | Table at unload (empty); feed one box with Feeder + Entry to the turntable entry. Hold Entry. | Entry stops when the box reaches the turntable entry; Entry blocked lamp while held | Table at unload; box fed and Entry held: box at the turntable entry after 11.1 s, then `oEntryConveyor` FALSE, `bBlkEntry` TRUE while held | PASS | HMI |
| T33 | R6.5 | Table at unload (empty); Load and Unload written TRUE together. | Both outputs FALSE, both blocked | Table at unload, empty; Load and Unload written TRUE together: both FALSE, `bBlkLoad` and `bBlkUnload` TRUE | PASS | HMI |
| T34 | R6.6, R9.12 | Tap Turn and hold Unload while the table rotates. | Unload off and blocked during rotation; `sRollerInfo` says the table position is unknown | Turn tapped, Unload held during the rotation: samples between positions oUnload off, `bRollerPosUnknown` TRUE, `sRollerInfo` 'Rollers blocked: table position unknown (between positions) - use Turn or Home'; on at unload | PASS | HMI |
| T35 | R6.7, R3.2 | Box at the turntable entry, table at load. Hold Load; then hold Unload. | Box moves on, Load stops at At front (blocked while held); Unload blocked at load | Box at the turntable entry, table at load, Load held: box moved on, Load stopped with the box at the front (`bBlkLoad` TRUE while held); Unload at load: FALSE, blocked | PASS | HMI |
| T36 | R6.8 | Box on the table at unload; foreign box on the left lane entry (iAtLeftEntry forced TRUE); hold Load. Release force; hold Load until the box covers the lane entry, release, press again. | Load blocked with the foreign box; runs after; keeps running over its own box; restarts for its own box | Box on the table at unload, iAtLeftEntry forced TRUE: Load FALSE, blocked; force released: Load ran; with its own box on the left lane entry Load stayed TRUE; released over its own box and pressed again: TRUE | PASS | HMI; injection |
| T37 | R6.9, R4.2.3 | Table at load; tap Turn with a) Load held, b) box at the turntable entry, c) iAtRightEntry forced TRUE. Remove each cause. | Each press rejected (rejected lamp); the table never starts by itself after the cause is gone | Turn tapped at load with a) Load running, b) box at the turntable entry, c) iAtRightEntry forced TRUE: each rejected (`bTurnRejected`, hint 'Turn refused: roller running or box on turntable/lane entry'); after each cause was removed the table did not move (3 s / 2 s watched) | PASS | HMI; injection |
| T38 | R6.10 | Table at unload with a box on it; tap Turn off. Then lane entry covered (injected) on an empty table; tap Turn off. | `oTurn` held (`bTurnHeld`) while the box is on the table / the lane entry is covered; table returns once clear | Box on the table at unload, Turn tapped off: `oTurn` stays TRUE, `bTurnHeld`; empty table at unload with iAtRightEntry forced: held; returned to load once clear in both cases | PASS | HMI; injection |

### T4x – Faults (each: provoked, text checked, recovered by its "Cleared by" path, then 5 clean cycles)

| ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by |
|---|---|---|---|---|---|---|
| T4.01 | R7.F01, R7.13, R7.16, R5.8–R5.10, R10.2, R9.16 | Auto; iAtTurnEntry forced FALSE in FeedToTurntable for > 25 s; release; Reset; Start; clear in Hand; Start; 5 cycles. | F01 at 25 s, sequence frozen, red blinking, F01 text as spec 9; Reset clears it at once and nothing moves; Start refused while not home; fresh cycle after clearing; 5 clean cycles | F01 24.1 s after the force (the step and its timer started 0.3-0.9 s before the force, so about 25 s); sequence frozen (FREEZE), outputs 0000011 (exit belts only), red blinking, Reset light blinking; row 'FIRST F01 Box did not reach the turntable. Check the entry conveyor, free the box, press Reset.' (= spec 9). Reset cleared it at once; nothing moved for 3 s; Start refused while not home; cleared in Hand; fresh cycle; 5 clean cycles | PASS | injection; forced input; HMI |
| T4.02 | R7.F02 + as T4.01 | iAtTurnEntry forced TRUE in Load for > 7 s. | F02 at 7 s, then as T4.01 | F02 6.6 s after the force (step started about 0.4 s earlier, so about 7 s); text = spec 9; then as T4.01 (Reset clears, nothing moves, Start refused not home, recovery, 5 clean cycles) | PASS | injection; forced input; HMI |
| T4.03 | R7.F03 + as T4.01 | iAtUnload forced FALSE in Turn for > 5 s. | F03 at 5 s, Turn held as is; then as T4.01 | F03 4.8 s after the force (about 5 s from the step start); outputs 0000111, Turn held as is (2 s later still TRUE); text = spec; then as T4.01 | PASS | injection; forced input; HMI |
| T4.04 | R7.F04 + as T4.01 | iAtLoad forced FALSE in TurnBack for > 5 s. | F04 at 5 s, Turn held as is (off); then as T4.01 | F04 3.1 s after the force, which came about 1.9 s into TurnBack while the table was still travelling (the timer runs from the step start while iAtLoad is FALSE), so 5 s; Turn off; text = spec; then as T4.01 | PASS | injection; forced input; HMI |
| T4.05 | R7.F05 + as T4.01 | Both lane entries forced FALSE in the unload step for > 7 s. | F05 at 7 s, rollers stop; then as T4.01 | F05 7.1 s after both lane entries were forced FALSE (in the unload step); rollers off (oUnload 0, outputs 0000111 = Turn and exit belts); text = spec; then as T4.01 | PASS | injection; forced input; HMI |
| T4.06 | R7.F06 + as T4.01 | Opposite lane entry pulsed TRUE in the unload step. | F06, sequence stops; cleared: box off the table in Hand, Reset, Start from home | In UnloadRight, iAtLeftEntry pulsed 0.3 s: F06, sequence frozen; text 'Box went to the wrong side. Press Reset; remove the box from the lane by hand.'; Reset, Start refused while not home, box off the table in Hand, fresh start, 5 clean cycles | PASS | injection; forced input; HMI |
| T4.07 | R7.F07, R7.15 + as T4.01 | iHighBox TRUE / iLowBox FALSE in FeedToTurntable; Reset with the force on; release; Reset. | F07 after 0.2 s; first Reset acknowledges (red steady, `wAck`), fault stays, nothing moves; second Reset after the cause clears it; then as T4.01 | F07 0.40 s after the force (script latency; timer 0.2 s); first Reset with the force on: acknowledged (`wAck` F07, red steady, row '[acknowledged]'), fault stays, nothing moved for 3 s; force released: Reset light blinking; second Reset cleared it; recovery (the box left on the entry conveyor gave F12 in the next flush, as R3.6: acknowledged, removed, cleared); 5 clean cycles | PASS | injection; forced input; HMI |
| T4.08 | R7.F08, R7.15 + as T4.01 | iAtFront forced TRUE in Release; Reset with cause; release; Reset. | F08 at once; acknowledge/clear as T4.07 | iAtFront forced in Release: F08 at once; text = spec; Reset with the cause: acknowledged, red steady; released, Reset: cleared; recovery (F12 for the left-over box, handled as R3.6); 5 clean cycles | PASS | injection; forced input; HMI |
| T4.09 | R7.F09 | iAtLeftExit forced TRUE > 4 s while running; release; Reset. | F09 warning: yellow, cycle keeps running, no recovery latch; Reset clears once clear; 5 clean cycles | Run 1 (in the T4x block): F09 4.2 s after the force, yellow, cell kept running (1 box sorted during the warning), `bRecoveryNeeded` FALSE; the script pressed Reset 1.5 s after the release while a box was probably on an exit sensor, so F09 stayed (cause present -> acknowledge, spec 7) and the 5-cycle check counted it. Rerun with Reset only after both exit sensors were FALSE: F09 4.1 s after the force; lamps G steady, Y on, Reset blinking; row 'FIRST F09 Exit lane blocked. Clear the lane, press Reset.'; RUN, no recovery latch; a tall box was unloaded to the left lane (its lane entry was free; only the exit sensor was forced); exits clear 0.8 s after the release, Reset: cleared; 5 clean cycles without restart | PASS (rerun) | injection; forced input |
| T4.10 | R7.F10 + as T4.01 | iAtUnload forced TRUE while the table is at load (running). | F10 at once, all outputs off at once, red; cleared once fixed + Reset; recovery as T4.01 | iAtUnload forced TRUE with the table at load: F10 at once, outputs 0000000, red blinking, text = spec; released, Reset: cleared, nothing moved; recovery (F12 for the left-over box as R3.6); 5 clean cycles | PASS | injection; forced input; HMI |
| T4.11 | R7.F11 + as T4.01 | iFioRunning forced FALSE 1 s while running (real stop of the simulation to be repeated by the owner). | F11 at once, all outputs off; Reset; recovery as T4.01 | iFioRunning forced FALSE 1 s: F11, outputs 0000000, text 'Connection to the simulation lost. Start or reconnect Factory I/O, press Reset.'; Reset cleared, nothing moved; recovery; 5 clean cycles. Real stop of the simulation: to be repeated by the owner | PASS | injection; forced input; HMI |
| T4.12 | R7.F12, R7.15 + as T4.01 | iLowBox and iHighBox forced FALSE while the box passes the curtain in FeedToTurntable. | F12 when the box reaches the turntable entry, box not loaded; Reset with box = acknowledged; cleared in Hand; Reset; recovery | Curtain forced dark while the box passed: F12 7.0 s after the force ended, when the box reached the turntable entry; Load off, entry off, box not loaded; Reset with the box: acknowledged only; removed in Hand, Reset: cleared; fresh start, 5 clean cycles | PASS | injection; forced input; HMI |
| T4.13 | R7.14, R9.11 | F07 injected, then F08 1 s later. | `nFirstFault` = 7; alarm list marks F07 as FIRST | F07 injected, F08 1 s later: rows 'FIRST F07 ...' and 'F08 ...' (F07 first); HMI Reset with both causes: both acknowledged; causes removed, HMI Reset: cleared; recovery, 5 clean cycles | PASS | injection |

### T5x – Annunciation

| ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by |
|---|---|---|---|---|---|---|
| T50 | R9.1, R9.2 | Read oGreenLight: running; stopped at home in Auto; Hand. | Steady / blinking / off | Lamp pattern (16 samples) running: G steady; Auto stopped at home: G blinking (also after Stop and after Reset); Hand: G off | PASS | forced input |
| T51 | R9.3 | Read oYellowLight: Hand; Tipp; F09 in Auto; Auto running. | On / on / on / off | Y on in Hand, Tipp idle, Tipp moving, Tipp paused; Y on with F09 (left exit forced, Auto running); Y off in Auto running | PASS | forced input; injection |
| T52 | R9.4, R9.5 | Read oRedLight: new fault; acknowledged fault with cause; E-stop released not reset. | Blinking / steady / blinking | Injection F07 (iLowBox FALSE + iHighBox TRUE in FeedToTurntable): new fault R blinking; after Reset with cause R steady. E-stop pressed: R blinking; released, not reset: R blinking | PASS | injection; forced input |
| T53 | R5.11 | Read oStartLight: Auto ready; Auto running; Tipp step done; Tipp step moving; not home. | On / off / on / off / off | Start light: Auto ready on; Auto running off; Tipp step done on (idle and after the Flush step); Tipp step moving off; Auto not home (box on table) off | PASS | forced input; HMI |
| T54 | R5.12 | Read oStopLight: stop pending; Auto running; Auto stopped; Hand; Tipp paused; Tipp moving. | Blinking / off / steady / steady / steady / off | Stop light: stop pending (Stop in Turn) blinking; Auto running off; Auto stopped steady; Hand steady; Tipp paused steady; Tipp moving off | PASS | forced input; HMI |
| T55 | R5.13 | Read oResetLight: new fault; acknowledged with cause; acknowledged, cause gone; E-stop released not reset; nothing to reset. | Blinking / off / blinking / blinking / off | Reset light: new F07 blinking; acknowledged with cause off; acknowledged, cause gone blinking; E-stop released not reset blinking; nothing to reset off. (Also blinking while the F09 warning is active: a Reset would clear it.) | PASS | injection; forced input |
| T56 | R5.14 | Red, Reset and Green blinking at once (E-stop released not reset + ...); sample all lamps 50 times over 5 s. | Same phase every sample; period 1 s | E-stop released, not reset: 50 samples over 10.5 s (the script needs 0.21 s per sample). Red and Reset equal in every sample; red changes every 2-3 samples, about 0.52 s per half period, so the period is about 1.05 s. Green blinking cannot occur together with a red blink (ready excludes a fault), so it was not sampled together; code check: FB_Outputs has one generator `bBlink` (TON 500 ms) used by green, red, stop and reset | PASS | forced input |
| T57 | R9.6, R9.7 | Compare oCounter, nTotal, nTall, nShort with the boxes seen in T01. | Counter = total; tall + short = total | After T01: `oCounter` = 100, `nTotal` = 100, `nTall` 54 + `nShort` 46 = 100. The counter adds one at unload-step completion, not at the exit (D4) | PASS - D4 | – |

### T6x – HMI

| ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by |
|---|---|---|---|---|---|---|
| T60 | R9.8, R9.16 | For every alarm in T13/T4x read the alarm row (`fbHmi.aRow`). | ID and text exactly as spec 9; time of occurrence shown | Rows from T13a and T4.01-T4.13: E-stop and F01-F12 IDs and texts word for word as spec section 9. No time of occurrence in the row (see Deviations D3) | PASS - D3 | – |
| T61 | R7.14, R9.11 | Two faults (T4.13); HMI Reset (`bHmiReset`) instead of the panel Reset. | FIRST marked; HMI Reset acts like the panel Reset | T4.13: FIRST marks F07 (the first fault); the HMI Reset (`bHmiReset`) acknowledged with causes present and cleared once gone, the same as the panel Reset | PASS | HMI |
| T62 | R7.15, R9.11 | Acknowledged fault (T4.07). | Row shows "[acknowledged]" | T4.07: after the first Reset the row reads '... press Reset.   [acknowledged]' | PASS | – |
| T63 | R9.15, R4.2.7 | Hand: hold Right belt 25 s; release; press again. | Output off after 20 s (±0.5 s) although held, `bHoldExpired`; runs again after a new press | Right belt held: ran 19.9 s (script timing), then off although held, `bHoldExpired` TRUE; released and pressed again: runs | PASS | HMI |
| T64 | R9.12 | Home pressed: a) at load; b) at unload with a box; c) at unload, empty; d) in Auto. | a) "already at the load position"; b) refused, reason box on table; c) accepted, table returns; d) refused, only in Hand | a) at load: 'Home: table is already at the load position'; b) at unload with a box: 'Home refused: box on the table - unload it first (Load / Unload)'; c) at unload, empty: 'Home: table returning to the load position', table at load; d) in Auto: 'Home refused: only in Hand (selector Manual, Hand/Tipp off, E-stop released)' | PASS | HMI |
| T65 | R9.14, R4.3.6 | Read `sMode`, `sStep`, `sRunMode`, `sCellState`, `sTable` in each mode; look at the pages. | Words only, no enum numbers | sMode Hand/Tipp/Auto; sCellState 'Hand', 'Tipp - step done, press Start', 'Tipp - step running', 'Stopped - ready, press Start', 'Running', 'Stopping - finishing the box', 'Stopped - not ready'; sTable 'Table: at load', 'Table: turning to unload, box on table', 'Table: at load, box on table'; sStep 'Idle', 'Flush', 'Turn'; sRunMode RESET/TIPP/IDLE/RUN. No enum numbers. Pages: see T67 | PASS | – |
| T66 | R9.7, R9.10, (cycle time: no requirement) | After T01: Overview counters and cycle-time fields; Reset counters. | Total/tall/short shown; last/min/avg/max and boxes per minute shown; all zero after Reset counters | After T73: total 21, tall 7, short 14, oCounter 21; 'Last 25.0 s Min 24.6 s', 'Avg 24.9 s Max 25.8 s', '2.4 boxes/min n = 13'. HMI Reset counters: all 0, cycle fields 0.0, n = 0. (Overview page itself: T67) | PASS | HMI |
| T67 | R9.9, R9.10, R9.12, R9.13, R4.2.9 | Screenshot each page online in the IDE. | Four pages, grey style; Overview drawing with live sensors, step, mode, counters; Manual buttons with output/blocked, Hand/Tipp switch, Step, ready lamp, Home; Diagnostics time-outs with limits and permits | Online in the IDE, cell stopped at home in Auto. Four pages, grey ISA-101 style, colour only for the lamps and active states; the page bar and the mode/cell-state/alarm fields are on every page. Overview: cell drawing with live sensors (At entry dark, `@load` dark), height curtain, table state 'Table: at load', mode Auto, run mode IDLE, step Idle, 'Stopped - ready, press Start', counters total/tall/short 84/40/44, cycle time Last 24.6 / Min 24.5 / Avg 24.8 / Max 25.9 s, 2.4 boxes/min n = 71. Alarms: 13 rows, Reset button with its rule, 'First fault: F0'. Manual: button per actuator with Output and Blocked lamps (Turn also Held/Request/Rejected), Hand/Tipp switch, Step (= Start in Tipp) with 'ready, press Start' and 'step running' lamps, Home (Grundstellung) with its text field. Diagnostics: F01-F05 elapsed / limit (25.0, 7.0, 5.0, 5.0, 7.0 s), interlock permits, blocked flags now/seen, `wAlarmsEver`. Screenshots `fat-evidence/T67_overview.jpg`, `T67_alarms.jpg`, `T67_manual.jpg`, `T67_diagnostics.jpg` | PASS | – |

### T7x – Flush (Part A cases)

| ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by |
|---|---|---|---|---|---|---|
| T70 | R3.6, R4.4.3, R7.F12 | Tipp: Flush, Release, then 4 s of FeedToTurntable; switch to Hand (box stays past the curtain on the entry conveyor). Auto, Reset, Start. Remove the box in Hand, Reset, Start. | F12 during Flush when the box reaches the turntable entry; entry off, Load off, box not loaded; Reset with the box = acknowledged; after removal fresh start, runs | Tipp: Flush, Release, 4 s of FeedToTurntable, then Hand (box past the curtain). Auto, Reset, Start: F12 6.2 s after Start, in Flush; entry off, Load off, box at the turntable entry, not loaded; row 'FIRST F12 Box arrived without a height measurement. Remove it in Hand, press Reset.' Reset with the box: acknowledged only (`wAck` F12, alarm stays). Removed in Hand, Reset: cleared; fresh start reached Release without fault | PASS | HMI; forced input |
| T71 | R3.5 | Normal Start from home; sample `tFlushET`; watch 3 cycles. | Flush 15 s (±0.3 s), no fault, then Release; no Flush between cycles | Start from home: last sampled `tFlushET` in Flush 14.941 s (50 ms sampling; the step ends at 15.0 s), no fault, then Release. Over the next 3 cycles states FeedToTurntable/Load/Turn/Unload/TurnBack/Release, no Flush; 3 boxes sorted | PASS | forced input |
| T72 | R3.5, R4.3.1 | Tipp from Idle, one Step. | Flush runs 15 s and pauses (`bTippReady`, nothing moves 5 s); next Step -> Release | Tipp from Idle, one Step: Flush ran, `bTippReady` with `tFlushET` = 15 s; nothing moved for 5 s; next Step -> Release | PASS | HMI |
| T73 | R3.1, R10.1 | Regression: 10 boxes. | Correct lanes, `wAlarmsEver` = 0 | 10 boxes after the T70 recovery: T/L T/L S/R T/L S/R S/R S/R T/L S/R S/R (tall left, short right, all correct); `wAlarmsEver` 0 | PASS | forced input |
| T74 | R5.4 | Start, Stop pressed during Flush. | Flush ends, Idle, `bRunning` FALSE, no box let in | Stop at 5.9 s into the Flush: Idle within 1.1 s, `bRunning` FALSE, entry and feeder off, nothing at the entry; nothing moved for 3 s | PASS | forced input |

## Rerun on stage1-fat-2

Same method as stage1-fat-1: scripts drive the cell through the CODESYS online API, Factory I/O runs at 1x, and the 'Operated by' column is as in the main table. The PLC was restarted and the boot application of stage1-fat-2 downloaded before T01. Evidence:
- `fat-evidence/fat2_T01_log.txt`
- `fat-evidence/fat2_T1_log.txt`
- `fat-evidence/fat2_T4_log.txt`
- `fat-evidence/fat2_T409_log.txt`
- `fat-evidence/fat2_T2_log.txt`
- `fat-evidence/fat2_T3_log.txt`
- `fat-evidence/fat2_T5_log.txt`
- `fat-evidence/fat2_T7_log.txt`
- the full log of the last run, `fat-evidence/fat2_remaining_full_log.txt`

| ID | Actual on stage1-fat-2 | Pass/Fail |
|---|---|---|
| T01 | From 0 after the PLC restart: 100 boxes in 2500 s, `bRunning` TRUE throughout, `wAlarmsEver` 0. 44 tall boxes went to the left lane and 56 short ones to the right, with 0 wrong lanes. Stop finished the box and went to Idle at home. | PASS |
| T02 | `nCycles` 99; min 24.550 s, avg 24.884 s, max 25.807 s; 2.4 boxes/min | PASS |
| T10 | a) Manual, b) Stop held, c) E-stop pressed, then released but not reset, d) F07 active, e) box on the table (home FALSE): Start refused in every case. f) all conditions met: Start accepted, Flush | PASS |
| T11 | Stop in Turn: the box finished (n +1); the Stop light blinked while the stop was pending; the feeder stayed off; Idle; the exit belts stopped 12.3 s after Idle; lamps B00110 | PASS |
| T12 | Selector to Manual in Load: Load, Turn, UnloadRight and TurnBack finished, then Idle at load, mode Hand, box counted | PASS |
| T13a | E-stop in Flush: outputs 0000000, mode Off, red light blinking, nothing moved after release, Start refused before Reset, Hand command refused (left belt output TRUE only while the E-stop alarm was active; same as fat-1). Reset cleared it, `bTableSuspect` FALSE, home TRUE; fresh start, 1 box sorted | PASS |
| T13b | E-stop in Release: E-stop part as T13a, latch not set (correct: no table step). Next flush: F12 'Box arrived without a height measurement', as the spec expects. Box removed in Hand (cell cleared at the start of T13c), Reset, fresh start accepted | PASS |
| T13c | E-stop in FeedToTurntable: as T13b (F12 in the next flush; cleared in Hand at the start of T13d; fresh start) | PASS |
| T13d | E-stop in Load: latch set (`bTableSuspect` TRUE). After Reset home was FALSE and the hint said 'Start refused: table may hold a box - in Hand: Turn, Unload 3 s, Home'. Start refused (run FALSE). Home refused with 'Home refused: table may hold a box - tap Turn, run Unload 3 s, then Home'. Turn, Unload 3 s and Home cleared the latch; fresh start, 1 box sorted | PASS |
| T13e | E-stop in Turn: the table swung back with the box (front TRUE). Latch set; Start and Home refused as in T13d; cleared in Hand; fresh start, 1 box sorted | PASS |
| T13f | E-stop in UnloadLeft: as T13e; 1 box sorted after clearing | PASS |
| T13g | E-stop in UnloadRight. The table swung back with no sensor seeing the box (`iAtFront`, `iAtTurnEntry` and `iAtRightEntry` all FALSE), the same situation as the fat-1 failure. The latch was set. After Reset home was FALSE and Start was refused (run FALSE). Home was refused with the hint. Turn, Unload 3 s and Home cleared the cell; fresh start, 1 box sorted, no F02 | PASS |
| T13h | E-stop in TurnBack: latch set; Start and Home refused; cleared in Hand; fresh start, 1 box sorted | PASS |
| T14 | `FIO.iEmergencyStop` TRUE and `FIO.iStop` TRUE at rest | PASS |
| T74 | Stop during Flush: Idle at once, feeder and entry off, nothing moved for 3 s | PASS |
| T20-T28 | Same results as fat-1. Only the lane depends on the box (T24: UnloadLeft instead of UnloadRight). F10 was injected in T23 as planned. In T25 an F09 warning, which does not stop the cell, appeared while the cycle continued after the Tipp pause, and it cleared; Start continued the cycle from Load, 1 box sorted. | PASS |
| T30-T38, T63 | Same results as fat-1. Turn was refused while a roller was running (T37a). Samples in T34 differ by one 0.5 s sample. | PASS |
| T64 | Home refused with a box on the table (T64b) and outside Hand (T64d); worked otherwise; same as fat-1 | PASS |
| T4.01 | F01 24.4 s after the force (step started about 0.3 s earlier); sequence frozen; text as in the spec; Reset; Start refused while not home; cleared; 5 clean cycles | PASS |
| T4.02 | F02 6.5 s after the force; then as T4.01 | PASS |
| T4.03 | F03 4.8 s after the force, Turn held; then as T4.01 | PASS |
| T4.04 | F04 3.4 s after the force (timer runs from the step start); Turn off. After Reset home FALSE (new latch), Start refused, cleared in Hand, 5 clean cycles | PASS |
| T4.05 | F05 6.6 s after both lane entries were forced FALSE in UnloadRight; rollers off; then as T4.01 | PASS |
| T4.06 | In UnloadLeft, iAtRightEntry pulsed: F06, sequence frozen; Reset; Start refused; cleared; 5 clean cycles | PASS |
| T4.07 | F07 0.38 s after the forced disagreement. Reset with the cause present: acknowledged only (lamps 001010). Cause gone: Reset light blinking. Reset: cleared. 5 clean cycles | PASS |
| T4.08 | F08 when a box came in with iAtFront forced; Reset with the cause present acknowledged only; then cleared; 5 clean cycles | PASS |
| T4.09 | In-block run: F09 4.2 s after the force, yellow light on, cell running (1 box during the warning), no recovery latch. The script pressed Reset too early, the same script fault as fat-1, so the 5-cycle check counted the warning. Separate rerun with Reset only after both exits were clear: F09 4.2 s after the force; lamps 11000B; row 'FIRST F09 Exit lane blocked'; cell kept running; exits clear 0.8 s after the release; Reset cleared it; 5 clean cycles without restart | PASS (rerun) |
| T4.10 | F10 injected in FeedToTurntable; then as T4.01 | PASS |
| T4.11 | F11 (Factory I/O not running, 1 s); then as T4.01 | PASS |
| T4.12 | F12 6.5 s after the curtain force ended; box not loaded; Reset with the box acknowledged only; cleared, Reset, 5 clean cycles | PASS |
| T4.13, T61 | F07 and F08 together. Rows: FIRST F07, then F08. HMI Reset with both causes present acknowledged both (ack 192); after the causes were gone, HMI Reset cleared both; 5 clean cycles | PASS |
| T50-T56 | All lamp patterns the same as fat-1: Hand 010010, Tipp idle 010110, Tipp moving 010000, Auto stopped B00110, Auto running 100000, stop pending 1000B0, not home 000010, F09 11000B, new fault 00B01B, acknowledged 001010 / 00101B, E-stop 00B010 / 00B01B. The T56 blink phase is the same, shifted by the start sample | PASS |
| T70-T73, T66 | Flush 15 s (last sample 14.823 s), no Flush between cycles. Stop during Flush, Start in Tipp and the box mix (T73: 10 boxes, each in its correct lane, no alarms) as on fat-1. HMI strings show '2.4 boxes/min' | PASS |

## Rerun on stage1-fat-3

Tag `stage1-fat-3` (commit 1e5d35c) implements the user's decisions of 2026-11-26 on D3 and D4 (D1 accepted without a code change). Changed blocks: `FB_Sequence` (counting), `FB_Faults` (alarm time, F13), `FB_HmiData` (rows, warning text, box balance), `PLC_PRG` (wiring), the four HMI pages, plus the library SysTimeRtc. Built with 0 errors, downloaded and made the boot application on 2026-11-26 about 01:30. Per the run rules: T01 from 0, then every block touching the changed code. Since `FB_Faults` and `FB_Sequence` are used everywhere, that is all blocks (T1x-T7x).

New rows for the decisions:

| ID | Spec ref | Procedure | Expected | Actual | Pass/Fail | Operated by |
|---|---|---|---|---|---|---|
| T57b | R9.6, R9.6a | Counters cleared, 5 boxes in Auto. Log the exit-count rise against the unload-step end, the box balance while running, then Stop and read at rest. | Count rises at the exit sensor; counter = total; tall + short = total; at rest boxes in cell = box waiting at At entry; no F13 | Count rose 6.4-6.5 s after each unload-step end (the box reaching the exit sensor), 5 times. While running, boxes in cell between 1 and 2, no F13. HMI string 'In cell 1   (in 6 / out 5)'. After Stop the box in progress was finished: at rest out 6, in 6, in cell 0 with no box at At entry, `bAtRest` TRUE, no F13 after 5 s; `oCounter` 6 = `nTotal` 6 = `nTall` 2 + `nShort` 4 | PASS | script (HMI write) |
| T68 | R7.F13 (new) | At rest, inject a lost box: write `nIn` + 1. Read alarm, rows, lamps, Start permit; then Reset. | F13 after 3 s; class C (yellow, Start still allowed); row text as spec; Reset clears and re-syncs; no re-latch | F13 3.1 s after the injection. Row 'FIRST  F13   01:42:09   Box count: a box entered but did not reach an exit. Check the lanes and the table, press Reset.' Lamps G blinking, Y on, R off, Start on, Stop on, Reset blinking (B1011B). Banner 'Warning: box count', balance 'In cell 1   (in 7 / out 6)', `bStartAllowed` TRUE. Reset: alarm cleared, `nIn` re-synced to 6, in cell 0; no re-latch within 6 s | PASS | injection |
| T60b | R9.8 | Raise F07 (forced sensor disagreement) and an E-stop; compare the time in the row with the PC clock. | Row shows ID, hh:mm:ss, text; time = PC clock within a few s | F07: row 'FIRST  F07   01:42:22   Height sensors disagree. ...', PC 01:42:22. E-stop: row '       E-stop   01:42:25   Emergency stop pressed. ...', PC about 01:42:26 (read 1 s after the press). Afterwards Reset, 3 clean cycles | PASS | injection; forced input |

Evidence: `fat-evidence/fat3_D34_log.txt`.

Reruns of the existing rows on stage1-fat-3 (same method as fat-2; run A on 2026-11-26 from 01:38, PLC started at 01:25, Factory I/O at 1x):

| ID | Actual on stage1-fat-3 | Pass/Fail |
|---|---|---|
| T01 | From 0 (counters and `wAlarmsEver` cleared, cell cleared in Hand first): 100 boxes in 2517 s, `bRunning` TRUE throughout, `wAlarmsEver` 0. 51 tall to the left lane, 49 short to the right, 0 wrong lanes. `oCounter` 100 = `nTotal` 100 = 51 + 49, each counted at the exit. 100 unload completions seen by the script. Box balance while running 0 to 2 in cell, never F13. Stop finished the box in progress (counted 101 at the exit), Idle at home; at rest in cell 0, no F13 | PASS |
| T02 | `nCycles` 99; min 24.537 s, avg 24.959 s, max 27.095 s; 2.4 boxes/min | PASS |
| T4.01 | F01 24.1 s after the force; row 'FIRST  F01   02:28:42   Box did not reach the turntable. ...' (time shown, D3); frozen; Reset; Start refused while not home; cleared in Hand; recovered, 1 box sorted. In the 5-cycle check that followed, after 1 clean box, a spontaneous **F05** (box not past a lane entry within 7 s; `wAlarms` 16#0010) stopped the cell, with nothing forced. The program reacted as the spec requires (class B, frozen, Home refused 'box on a lane entry'). The script's `clear_cell` could not clear a box on the **left** lane entry: it only runs the right roller/belt. So the cell stayed not home | NOT COMPLETED (5-cycle check failed on an unprovoked F05; cause not observed) |
| T4.02-T4.06 | Not executed. The cell was not home after T4.01 (box on a lane entry), so every fresh Start was refused (correct), and no step under test was reached. The demo runtime stopped at 03:31 during T4.06 | NOT RUN (invalid) |
| T4.07-T4.13, T5x, T7x | Not reached in run A | NOT RUN |

**Open point from run A: spontaneous F05.** In all earlier runs (T01 with 100 boxes on fat-1 and fat-2, every block test there) and in T01 and T57b on fat-3, F05 never came up without a force. The fat-3 code change touches no output or step logic (`git diff a076e7b 1e5d35c`: only the counting, F13, the time stamp, HMI strings), so a program cause is unlikely. A box jammed at the table/lane transfer in the simulation is the most likely cause, but it was not observed: the script did not log the lane sensors. For run B, the test tool now logs the alarm rows and all lane and exit sensors when a 5-cycle check fails. `clear_cell` also clears a box on either lane entry by running that lane's belt, or at unload the roller feeding it. If F05 comes up again without a force, it is reported as a failure.

Evidence: `fat-evidence/fat3_T01_log.txt`, `fat-evidence/fat3_T4_incomplete_log.txt`, full log `fat-evidence/fat3_runA_full_log.txt`.

**Run B, 2026-11-26.** The PLC was started by the user at 16:28. Two false starts came first, both test-setup problems:
- 16:29: the old T4.01 provocation (`iAtTurnEntry` masked) let the box run onto the table; it straddled both table sensors and gave F08 instead of F01. That position cannot be cleared in Hand by design (Turn and Load are both interlocked).
- 16:44: the scene reset did not remove the jammed items.

The built-in scene was then reloaded fresh (driver mapping unchanged). As a setup step, not a test, the pallet was moved off with one sensor masked. T4.01 now provokes F01 by holding the entry conveyor off (the box really stops). Evidence of the false starts: `fat3_runB1_T401_aborted_log.txt`, `fat3_runB2_aborted_log.txt`, `fat3_setup_clear_log.txt`. The valid run started at 17:04 and ended when the demo runtime stopped at 18:33.

| ID | Actual on stage1-fat-3 (run B) | Pass/Fail |
|---|---|---|
| T4.01 | F01 24.4 s after the entry conveyor was held (row with time 17:05:19); frozen; Reset; Start refused while not home; the held box arrived without a height check, so F12 followed (acknowledge-only Reset with the box present, as specified); cleared in Hand; recovered; 5 clean cycles | PASS |
| T4.02 | F02 6.9 s after the force; row with time; frozen, Reset, Start refused, cleared in Hand. Recovery then failed on an **F09 warning**: during the Hand clearing a box stopped on the left exit sensor with the belt off (F09 = exit sensor on > 4 s, in every mode; it never clears by itself). Test-sequence artefact; the F02 behaviour under test passed | F02 PASS; recovery check to rerun |
| T4.03 | F03 4.6 s after the force, Turn held; then as T4.01; 5 clean cycles | PASS |
| T4.04 | F04 4.6 s after the force; latch, Start refused, cleared in Hand; recovered. 5-cycle check: **unprovoked F05** in UnloadRight (box between table front and right lane entry, roller on, neither sensor on) | F04 PASS; **F05 open (see below)** |
| T4.05 | F05 6.9 s after the forced lane entries; then as T4.01; 5 clean cycles | PASS |
| T4.06 | F06; frozen; Reset; cleared; 5 clean cycles | PASS |
| T4.07 | F07; acknowledge-only Reset with the cause, cleared after; 5 clean cycles | PASS |
| T4.08 | F08; as T4.07; 5 clean cycles | PASS |
| T4.09 | In-block and separate run: F09 4.2 s after the force, lamps 11000B, the cell kept running (Load, Turn, UnloadLeft while blocked), exits clear 0.8 s after the release, Reset, 5 clean cycles without restart. An F13 from the rest before the block was also listed and was cleared by the same Reset | PASS |
| T4.10 | F10; then as T4.01; 5 clean cycles | PASS |
| T4.11 | F11; then as T4.01; 5 clean cycles | PASS |
| T4.12 | F12 6.9 s after the curtain force; box not loaded; acknowledge-only Reset with the box; cleared in Hand; Reset. Recovery then failed on **F13**: the Hand clearing left the F12 box mid-lane, and the count was one box in the cell at the 3 s rest before Start. This is the specified F13 behaviour; test-sequence artefact | F12 PASS; recovery check to rerun |
| T4.13, T61 | F07 + F08 together, rows FIRST F07 then F08, acknowledged, cleared; 5 clean cycles | PASS |
| T50-T55 | Lamp patterns as on fat-2: Hand 010010, Tipp idle 010110, Tipp moving 010000, Auto stopped B00110, running 100000, stop pending 1000B0, not home 000010, F09 11000B, new fault 00B01B, acknowledged 001010 / 00101B, E-stop pressed 00B010. **One difference:** E-stop released, not reset: 0BB01B (yellow on; fat-2: 00B01B). The selector was on Auto throughout, so it is not Hand. `wAlarmsEver` at the end of the block contains F13 (warning, yellow), so the likely cause is an F13 raised during the 4 s after the release; not proven by this log | PASS except the yellow lamp in 'E-stop released': **open, to check** |
| T56 | Red and Reset blink in phase in all 50 samples, about 1.05 s period (as fat-2) | PASS |
| T70-T73, T66 | Flush 14.905 s, no flush between cycles; Tipp step; F12 for a box left on the entry; T73 10 boxes each in the correct lane, 0 alarms; HMI strings 'Avg 24.9 s', '2.4 boxes/min', counters 119 = 58 + 61, cleared by Reset counters | PASS |
| T20-T28 | As fat-2: Hand buttons, E-stop clears hand commands, Turn withdrawn after class A, Tipp full cycle, Tipp -> Hand, Hand entry with the table at unload, Tipp -> Auto continue, fault -> Manual, fresh cycle sorted a box. No time-outs | PASS |
| T30-T38, T63, T64 | As fat-2: every refusal and hint unchanged; hold limit 19.9 s | PASS |
| T14, T10, T74, T11, T12, T13a | As fat-2. T11: box finished and counted at the exit, exit belts off 12.6 s after Idle. T12: box counted at the exit after the switch to Hand. T13a: E-stop row with time, outputs 0000000, Start refused before Reset, Reset clears. T74 showed an active F13 at Idle (from the clearing in T10e), which does not affect the row | PASS |
| T13b-T13h | T13b started; the demo runtime stopped at 18:33. Not run | NOT RUN |

Evidence: `fat3_T4_log.txt`, `fat3_T409_log.txt`, `fat3_T5_log.txt`, `fat3_T7_log.txt`, `fat3_T2_log.txt`, `fat3_T3_log.txt`, `fat3_T1_partial_log.txt`, full log `fat3_runB_full_log.txt`.

## Rerun on stage1-fat-4

Change: F13 option b (commit 5f9bd81, tag `stage1-fat-4` on dbc0e25). Built with 0 errors, downloaded, boot application. Run C (`fat-tools/scen_fat4.py`) from 2026-11-26 about 19:06 until the demo runtime stopped it at 21:11.

| Test | Result on stage1-fat-4 | Verdict |
|---|---|---|
| T57b | Exit count 5.4-6.7 s after the unload-step end; boxes in cell 0-2 while running; no F13 while running; counter = total = tall + short | PASS |
| T68 | F13 latched after the injected mismatch; not re-latched within 6 s after Reset | PASS |
| T68b (new) | Negative balance at rest (in-count written one below): no F13 within 6 s, balance re-synced silently to the staged box | PASS |
| D3/D4 block | 3 clean cycles afterwards | PASS |
| T52b (open point 3) | E-stop at rest with a balanced count, released, not reset: alarms 0, yellow lamp stays off for 4.5 s (red and Reset lamps blink). Run B's yellow was a genuine F13 from the Hand clearing | PASS, resolved |
| T14, T10a-f, T74, T11, T12, T13a | As fat-3. T11: exit belts off 12.6 s after Idle | PASS |
| T13b, T13d, T13e | E-stop rows, outputs 0000000, latch and refusals as fat-2; recovery sorted a box | PASS |
| T13c | E-stop row and refusals PASS. Recovery flush gave F12, as on fat-2 (box on the feeder/entry joint) | PASS (as fat-2) |
| T13f | E-stop, outputs, latch, Start and Home refusals PASS. Recovery not verified: a box stayed on the right lane entry and neither the right exit belt nor Unload moved it ('Home refused: box on a lane entry') | NOT VERIFIED |
| T13g, T13h, T01, T4x | Not run (demo runtime stopped at 21:11) | NOT RUN |

Evidence: `fat4_D34_log.txt`, `fat4_yellow_log.txt`, `fat4_T1_partial_log.txt`, full log `fat4_runC_full_log.txt`.

**Note on T13f and F05.** The box stuck on the right lane entry with the exit belt running points to a jam in the simulation at the table/right-lane transfer. This is the same place as both unprovoked F05 (open point 1), so open point 1 now leans further toward a simulation cause, though still not proven. It needs a look at the scene in Factory I/O and a fresh scene reload before the next run.

### Run C2 on stage1-fat-4 (2026-11-27, 10:21-13:07)

Script `fat-tools/scen_fat4b.py` (T1b, T01c, T4), after a fresh scene reload. The demo runtime stopped at 12:24 during T4.11; the PLC was restarted and T4.11-T4.13 were run again from their start (`scen_c2b.py`).

| Test | Result on stage1-fat-4 | Verdict |
|---|---|---|
| T14, T10a-f, T74, T11, T12 | As run C | PASS |
| T13a-T13h | E-stop rows (outputs 0000000, row with time), latch, Start/Home refusals and recovery as on fat-2. T13f recovery now sorted a box (run C was blocked by the simulation jam). T13c: F12 in the recovery flush, as on fat-2. F13 came up once during T13c (box counted in at At entry, then held on the feeder/entry joint by the E-stop, so missing at rest); this is the specified behaviour and Reset cleared it | PASS |
| T01 / T02 from 0 | 100 boxes, 61 left / 39 right, 0 wrong lanes, no fault; 24.8 s per box; boxes in cell 0-2; F05 timer max 3.69 s of 7 s | PASS |
| T4.01-T4.10 | Detection, text with time, reaction, recovery and 5 clean cycles. Includes the recovery checks open from fat-3: T4.02 (F09) and T4.04 (F05), now without any unprovoked F05 | PASS |
| T4.11-T4.13, T61 | Rerun after the PLC restart. F11 row and outputs; F12 6.7 s after the cause, box not loaded, Reset refused with the box and accepted after removal; T4.13 F07 + F08 with FIRST on F07, HMI Reset with causes refused, accepted after. Each recovered with 5 clean cycles (`wAlarmsEver` 0). The resume script lost its RESULT lines (copy cut the helper short); verdicts taken from the logged recovery and cycle lines | PASS |

Evidence: `fat4_runC2_part1_log.txt` (T1x, T01, T4.01-T4.10), `fat4_runC2_part2_log.txt` (T4.11-T4.13).

**Stage 1 result on stage1-fat-4:** every test of the test table has now passed on the final tag or, where the change could not affect it, on stage1-fat-3. No open failures. Open point 1 (unprovoked F05) did not recur in 100 + 70 boxes on fat-4 after the scene reload; it is treated as a simulation jam at the table/right-lane transfer and closed with that note.

### Open points on stage1-fat-3 (for the user)

1. **Unprovoked F05, twice** (run A in T4.01, run B in T4.04 UnloadRight). None on fat-1/fat-2. The fat-3 code adds no output or step logic and no per-scan load (`Clock()` runs only when an alarm latches), so a program cause is unlikely. The likely cause is a box catching at the table/lane transfer in the simulation, but this is **not proven**. Suggested next step: a 100-box T01 with a fast trace of the unload steps (time to lane entry per box). If it repeats, raise T_F05 or report it as a failure.
2. **F13 after Hand clearing (design weakness).** A box pushed onto a lane in Hand stays mid-lane (exit belts off at rest), so F13 comes up at the next rest in Auto. That is as specified, but Reset re-syncs the in-count. When the box later reaches the exit, the balance goes to -1 and F13 can come back at the next rest. Options for the user:
   - a) leave as is;
   - b) raise F13 only when boxes are missing (in cell > expected) and re-sync silently when the balance is negative;
   - c) after Hand, run the exit belts for the run-on time before the rest check.

   My recommendation: b), with c) as a refinement. Not changed yet; it would need a new tag and a rerun.
   - **Decision 2026-11-26 (user): b), then run C.** Implemented in `FB_Sequence` (F13 only for missing boxes; a negative balance is re-synced silently at rest). New row T68b. Tag `stage1-fat-4` once built and downloaded.
   - Run C (`fat-tools/scen_fat4.py`): D3/D4 rows incl. T68b, the yellow check, T01 from 0, T1x, T4x.
   - Scope: the change only feeds F13 and drives no output, so the fat-3 results of T2x, T3x, T5x and T7x stand (as T57/T60 stood on fat-2).
3. **Yellow lamp at 'E-stop released, not reset'** (T52/T56): probably an F13 warning at that moment; to be confirmed with a targeted check.
   - **Resolved on stage1-fat-4 (T52b):** with a balanced count the yellow lamp stays off; run B's yellow was a genuine F13.
4. **Reruns still needed:** T13b-T13h; the recovery part of T4.02, T4.04 (F05) and T4.12.
   - After run C (stage1-fat-4): still open are T13f recovery, T13g, T13h, T01 from 0 and T4x.
   - **Done in run C2 (2026-11-27): all PASS.** Open point 1 closed (no F05 recurrence; simulation jam).

## Deviations

- **D1 – Hand couplings (T20; R4.2.1/R4.2.2).** In Hand, a button that pushes a box into the next section also runs the belt that receives it, while held (`FB_HandControl`):
  - Feeder with a box at At entry -> entry belt too.
  - Load at the load position, box not yet at the front -> entry belt too.
  - Load at the unload position -> left exit belt too.
  - Unload at the unload position -> right exit belt too.
  - A Feeder press feeds one box only; press again for the next.

  The spec has one button per actuator. Reason: a one-button mouse HMI cannot hold two buttons for a hand-over. All interlocks in `FB_Outputs` still apply to the coupled outputs (T3x).
  - **Decision 2026-11-26 (user): accepted, the spec is amended.** No code change. Proposed spec wording: `spec-change-notes.md`, section 1.

- **D3 – Alarm rows without the time of occurrence (T60; R9.8).** The spec asks the HMI to show, for an error, 'the error ID and text from section 7, when it happened and what to do'. The rows (`fbHmi.aRow`) show FIRST, the ID, the text including what to do, and '[acknowledged]', but no time.
  - **Decision 2026-11-26 (user): add the time. Implemented in `stage1-fat-3`.** Each row now shows the local time the alarm came in (`hh:mm:ss`, PLC clock via SysTimeRtc) after the ID. Verified in T60b.
- **D4 – Counter counts at unload-step completion (T57; R9.6).** The spec: the counter 'adds one each time a box reaches the left or right exit'. `FB_Sequence` adds one when the unload step completes (the box has left the table onto the lane entry), not at the exit sensor. Counts were equal in T01 (100 = 100) and T73; they differ only while a box is on a lane, or if a box is lost on the lane.
  - **Decision 2026-11-26 (user): count at the exit and add an in/out check. Implemented in `stage1-fat-3`.** `nTotal`/`nTall`/`nShort` and the counter output now add one on the rising edge of At left exit / At right exit. A second count, `nIn`, adds one on the rising edge of At entry. The Overview shows the box balance (boxes in cell = in - out). New warning F13 (class C, nothing stops) when the cell is at rest and the balance does not match. Verified in T57b and T68. Spec wording: `spec-change-notes.md`, section 3.

## Failures

- **T13b, T13f (2026-11-22, block T1x): recovery after E-stop not verified.** All E-stop requirements were met in both cases. In the recovery step the fresh start was accepted, but no box was sorted within 54 s; a normal recovery takes about 38 s, as in T13a/c/d/e. The cause was not observed: the script did not log the steps in that window. `wAlarmsEver` at the end of the block contains F02 (Load: box stays at the turntable entry), F07 (T10d) and F12 (T13c). After T13f the cell held two boxes, one on the table and one at the turntable entry. Possible explanations, not verified: a second box entered the cell, or a box left over from the E-stop on the feeder/entry joint was carried in. The block was stopped here; T13g and T13h were not run. Reported to the user; nothing fixed.

- **T13g (rerun 2026-11-23): box left on the table after an E-stop in an unload step is not detected (R8.7).** Full step log: `fat-evidence/T13_rerun_log.txt`. The E-stop came 1.1 s into UnloadRight, with the box between the table front and the right lane entry. The table swung back to load (R8.2). No sensor covers that position: `iAtFront`, `iAtRightEntry` and `iAtTurnEntry` were all FALSE. So `bHomePosition` was TRUE, and Reset and Start were accepted although a box was on the table. In the next Load step the new box pushed the unseen box to the front: `iAtFront` TRUE after 1.3 s, Load stopped, and the new box stayed on `iAtTurnEntry`, giving F02. The program reacted safely (F02, everything stops), but R8.7 requires 'not home, Start refused'. The run-1 failures of T13b and T13f fit this mechanism (no box sorted, F02 in `wAlarmsEver`, two boxes in the cell); for T13b this is not proven. T13h was not run. Block T1x stopped; reported to the user; nothing fixed.
  - **Resolved in stage1-fat-2:** the latch `bTableSuspect` was added. T13d-h and T13g passed on 2026-11-24 (`fat-evidence/fat2_T1_log.txt`); see section "Rerun on stage1-fat-2".

## Run log

- **T01 attempt 1: INVALID (not a program failure).** Started 2026-11-21 about 18:07 (Auto, counters and `wAlarmsEver` cleared). Boxes 1–54 were all sorted into the correct lane (`bTall` = `bTallF06` on every box) and there were no faults, at about 24.5 s per box. Windows then went into modern standby when the laptop lid was closed: Kernel-Power event 506 at 18:29:09, reason "Lid". The runtime service "CODESYS Control Win V3 - x64" was found stopped after wake (event 507 at 19:22:05, keyboard input), and the IDE reported "Not logged in". Per the rules, T01 restarts from 0 after a PLC restart. Before the user's restart the PLC runtime PID was unchanged (30292), so the restart requested before T01 is also unconfirmed.
- **Restart before T01 attempt 2: confirmed.** The user restarted the runtime from the tray at about 19:24. The service runs again with a new process (CODESYSControlService PID 15436, replacing 30292). The IDE reconnected with "Program loaded / Program unchanged", meaning the boot application of stage1-fat-1 was running. Factory I/O was reconnected and the scene reset (1x). Idle sleep is now blocked for the session; the lid must stay open.
- **T01 attempt 2** started 2026-11-21 19:26:47, counting from 0.
- **T01 attempt 2: ABORTED, precondition not met (not a program failure).** F12 came 1.6 s after Start, in the Flush step: `iAtTurnEntry` went TRUE while the entry conveyor was flushing. Factory I/O showed a box at the end of the entry conveyor, left there after the scene reset. The program did what R3.6/R7.F12 require: entry off, Load off, box not loaded. The script only checked `bHomePosition`, which does not include the entry conveyor. From now on T01 starts by clearing the cell in Hand (`clear_cell`) and resetting.
- **T01 attempt 3** started 2026-11-21 19:29, counting from 0, after clearing the cell.
- **T01 attempt 3: PASS.** Ran from 19:29 to 20:12. Before Start, `clear_cell` found a box on a lane entry and cleared it; the Home refusal along the way worked as intended. Afterwards: 100 boxes, no fault, no stop. At the end Stop finished the box in progress and went to Idle at home.
- **Run paused** after T01 at about 20:15 on 2026-11-21, at the user's request. The other blocks are independent and continue in a later session on the same tag stage1-fat-1, after a PLC restart and a scene reset.
- **2026-11-23:** PLC started by the user at about 20:16, Factory I/O freshly loaded (scene reset), run mode. Rerun of T13b, T13f, T13g, T13h with a full step log from 20:29 to 20:42.
- **2026-11-23, end:** T4x, T5x, T2x, T3x, T6x, T7x run after the T13 rerun (PLC restarted by the user once in between, at the demo-runtime limit; Factory I/O reconnected). T4.09 rerun with the exits clear before Reset. T67 screenshots taken online at the end. All forces released (mode Hand, no alarm, home). Measurements: lab notebook, entry 2026-11-23.
- **2026-11-23, after the run:** the user decided to fix T13g. The fix was committed as 73bf2a1 and tagged `stage1-fat-2`. It was built (0 errors), downloaded and made the boot application.
- **2026-11-23/24:** T01 run from 0 on stage1-fat-2: PASS. Then T1x (T10-T14, T13a-h, T74), ending at 00:08 on 2026-11-24: PASS. The demo runtime then stopped at about 00:58. The script that was waiting on the log never woke up, so no blocks ran overnight.
- **2026-11-25:** the PLC was started by the user from the tray at about 02:21. Factory I/O was opened, the scene loaded and the Modbus driver connected. CODESYS logged in without a download ('Program unchanged'). From 02:33 to 03:51 the remaining blocks ran as one script: T4x, a T4.09 rerun, T2x, T3x, T5x, T7x. All passed, with no script errors. At the end the cell was in Auto, Idle, no alarms.
- **2026-11-26:** the user decided D1 (accept), D3 (add time) and D4 (exit count + in/out check). Implemented as commit 1e5d35c, tag `stage1-fat-3`: built with 0 errors, downloaded, boot application. The PLC was found running since 01:25 (start not by this session).
- **2026-11-26, run A** (`scen_fat3a.py`) from 01:38. The D3/D4 rows T57b, T68 and T60b passed. T01 from 0 passed (01:44-02:27). T4x: T4.01 not completed (unprovoked F05 in the 5-cycle check). T4.02-T4.06 not executed because the cell could not be cleared by the script. The demo runtime stopped at 03:31 and the script ended with 'Not logged in'. The Factory I/O scene was reset afterwards. Test tool improved (`clear_cell` for both lane entries, diagnostics on a failed 5-cycle check). The remaining blocks go to run B.
- **2026-11-26, run B.** The user started the PLC at 16:28. Two false starts followed: the F01 provocation let a box straddle the table, and the scene reset left the jam in place. The built-in scene was reloaded and T4.01's provocation changed. The valid run went from 17:04 to 18:33, when the demo limit stopped it. T4x, T4.09, T5x, T7x, T2x and T3x ran in full; T1x ran up to T13a. Results and open points: section "Rerun on stage1-fat-3".
- **2026-11-26, F13 option b** chosen by the user, coded (5f9bd81), built with 0 errors (a1b122d), downloaded, boot application, tag `stage1-fat-4` (dbc0e25).
- **2026-11-26, run C** on stage1-fat-4 (`scen_fat4.py`), about 19:06-21:11, all forces released at the start. D3/D4 rows incl. new T68b, T52b and T1x up to T13f passed; T13f recovery blocked by a box jammed on the right lane entry. The demo runtime stopped at 21:11. T13g/h, T01 and T4x go to the next PLC start, after a Factory I/O scene reload. Results: section "Rerun on stage1-fat-4".
- **2026-11-26, about 21:40: FAT stage 1 closed by the user's decision** ("I want to move on with the next stages"). Run C2 (T1b, T01, T4x on stage1-fat-4) was not started. Final state: stage1-fat-4 is the release candidate for stage 1. Deferred, not verified on fat-4: T13f recovery, T13g, T13h, T01 from 0, T4x. All of these passed on stage1-fat-3 or earlier, and the fat-4 change only feeds F13. Also deferred: open point 1 (unprovoked F05, likely a simulation jam at the table/right-lane transfer). The real-button checklist is still to be done by the user.
- **2026-11-27, run C2** at the user's request after all (10:21-13:07). The user logged in to the device once (device user management now asks for a login after a PLC restart). T1x, T01 from 0 and T4.01-T4.10 passed. Demo stop at 12:24; PLC restarted from the tray at 12:25; T4.11-T4.13 rerun from 12:51 and passed. The deferred list of 2026-11-26 is now empty. Results: "Run C2 on stage1-fat-4".

