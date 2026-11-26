# Functional Specification – Sorting by Height (Advanced)

Oct 27, 2026 · @Wakom · **Revision B, 2026-11-26**

Answer the questions under each heading in your own words, then delete the questions.
Base every answer on what you observed in the scene and on the I/O list in Appendix A.

## Revision history

| Rev | Date | Change |
|---|---|---|
| A | 2026-11-21 | PDF export of the original document (SHA-256 2f1928193d8f…a66cbd). |
| B | 2026-11-26 | After the stage 1 FAT (decisions of 2026-11-26): 4.2 hand-over coupling (D1); 8 table latch, R8.7a; 9 alarm time from the PLC clock (D3); 9 box balance and 7 warning F13 (D4, option b, tag `stage1-fat-4`). This file was rebuilt from the PDF text, because the editable source of Rev A is not in the project. Changed passages are marked **[Rev B]**. |

## 1. Purpose

- What does the cell do, in two sentences a non-engineer would understand?
- What goes in, and what comes out?
- Which side do tall boxes go to, and which side short boxes? Test it before you write it.

**Your answer:**

The cell will sort by height the different boxes that are fed to the machine. The tall ones will go to the left while the short one to the right.

Boxes come in and out.

Tall boxes go to the left, short ones to the right.

## 2. Scope

- Which equipment does this cell control? Go through Appendix A: conveyors, turntable, operator panel, stack light, counter.
- Is the box supply (Emitter 1) inside or outside your control? Will the PLC decide when a new box appears?
- What happens to boxes after the exit conveyors, and is that your responsibility?
- What does the cell explicitly not check (weight, damage, labels)?

**Your answer:**

Conveyors, turntables, position sensors, counter, operator interface, etc

Right now, the emitter is outside my control. The PLC couldnt control it. I would have to configure it in Facto I/O. Not something the machine IRL would control.

They stack up. It is not the responsability of the machine itself, since we are simply in charge of sorting

Weight, damage, labels, shape, volume, etc

## 3. Process description

- Describe one normal cycle, from a box appearing to the box leaving the cell. Plain language only: no sensor names, no TRUE/FALSE.
- At which point does the cell know the box's height? What does a tall box look like to the sensors, compared with a short one?
- In what order does the turntable work: take the box on, rotate, pass it off, rotate back?
- When exactly is the next box allowed in? Remember the collisions you saw.

**Your answer:**

A box is conveyed towards the turntable. On its way there, it passes through a height sensor which sends a signal to the turntable telling it to unload the package to the right if it is short and to the left if tall. Once the package reaches the front of the turntable, a sensor will detect it a send a signal to stop the turntable's conveyor, not to let it fall over. Then the turntable will turn in a way that its path coincide with the outgoing or sorting conveyors and send the package to its respective direction according to its height. After unloading, the turntable will return to its original position waiting for the next package

The boxes pass through a height sensor which are to parallel towers on each side of the initial conveyor belt which detect the height of the package with lasers

The next box waits at the start of the entry conveyor and is only let in once the turntable has unloaded the previous box and is back at load position. Only one box at a time goes past that point, so the box that gets measured is always the box that gets sorted. Every time the cell starts from home, it first flushes the entry conveyor: the entry conveyor runs for 15 s with the next box held back. A box left there from before (after a fault, an E-stop or Hand) arrives at the turntable entry during the flush and stops the cell with F12, instead of being sorted with another box's height.

## 4. Operating modes

### 4.1 Automatik

- What must be true before the cell may enter Automatik?
- What does the cell do continuously while in Automatik?
- What makes it leave Automatik?

**Your answer:**

No active error, E-stop released, nostuck boxes. Repeats the proccess. If an active error were raised or an E-stop, the machine would leave automatik.

### 4.2 Hand

- Which actuators can the operator move by hand, and with which control?
- Which interlocks stay active in Hand? For example: may the table turn with a box half on it?

**Your answer:**

There are no buttons for each actuator on the panel, so hand control is done from an HMI page. Conveyors, Load and Unload are hold-to-run: they only move while the button is held. Turn is a toggle, because it chooses a table position: releasing it would swing the table back. A Turn press that is blocked by an interlock is rejected, so the table never starts turning later by itself. Switching to Hand never moves anything: the Turn request starts as the table currently stands, so the table doesn't swing back on its own. All hand commands are cleared when the cell leaves Hand or the E-stop is pressed. The Turn request is also withdrawn after an error that stops everything, or if the table output drops, so the table never starts turning by itself after a Reset. Known limit: if the HMI window is closed while a button is held, that command keeps running. Until the full HMI handles this, the E-stop is the backup.

**[Rev B] Hand-over coupling.** A Hand button that pushes a box into the next section also runs the conveyor that receives the box, for as long as the button is held:

- Feeder with a box at At entry: the entry conveyor too.
- Load at the load position, while no box is at the far edge: the entry conveyor too.
- Load at the unload position: the left exit belt too.
- Unload at the unload position: the right exit belt too.

One Feeder press feeds one box. All interlocks of section 6 apply to the coupled outputs as well. Reason: the HMI is operated with one mouse pointer, so two buttons cannot be held at once for a hand-over.

All interlocks from section 6 stay active in Hand, because they only look at sensors and outputs, not at the sequence. Next to each HMI button the operator sees whether that command is blocked. The E-stop still works. Hand only takes away the automatic sequence, not the protection.

### 4.3 Tippbetrieb

- What counts as one step?
- What does the operator press to advance one step, and what does the cell show between steps?

**Your answer:**

Tippbetrieb runs the same sequence as Automatik, one step at a time. One step is one movement of the cycle: let the next box in, bring it to the turntable, load it, turn, unload it and turn back. The step does its movement by itself; when it is finished the cell stops and waits. While it waits the conveyors and rollers are off, but the table stays where it is. The operator presses Start to go to the next step. A Start pressed while the step is still moving is ignored, not remembered, so every step really waits. While Stop is held, Start doesn't step at all. The HMI has its own Step button that does the same as Start. The HMI shows the current step and a "ready, press Start" lamp, and the exit conveyors keep running so an unloaded box doesn't sit on a stopped lane.

### 4.4 Transitions between modes

- Can the operator switch from Automatik to Hand in the middle of a cycle? What happens to a box on the table?
- What must be true to return to Automatik?
- The scene only has an Auto/Manual selector. How will the operator select Tippbetrieb?

**Your answer:**

The selector chooses Auto or Manual. If the operator switches to Manual while the cell is running, it works like Stop: the box on the turntable is finished, the table goes back to load position, and then Hand or Tippbetrieb becomes active. If the cell is stopped by an error, it switches to Manual straight away and the sequence goes back to its start, so the operator can clear the box by hand. A box moved by hand has no height record, so the cell never sorts it from memory.

To go back to automatik from Hand the cell has to be in its home position: table at load position, no box half on the table, no active error and E-stop released. Then the operator presses Start. From Tippbetrieb it is different: Tipp runs the real sequence, so the cell still knows the step and the box's height. Switching from Tipp to Auto keeps the step, and Start continues the cycle from there. Switching from Tipp to Hand sends the sequence back to its start, like any switch to Hand.

With the selector on Manual, a switch on the HMI decides between Hand and Tippbetrieb.

## 5. Start / Stop / Reset

- What does Start require? Consider mode, active faults, Emergency stop, table position, a box half-loaded.
- Does Stop halt immediately or finish the current box first? Why?
- What does Reset clear, and what must be true before Reset is accepted?
- What do the Start, Stop and Reset lights show in each state?

**Your answer:**

Start needs: selector on Auto, no active errors, E-stop released and Stop not pressed. If the cycle is at its start, the table must also be at load position with no box half on it. If the cycle was left in the middle by Tippbetrieb, Start continues it from that step instead.

Stop doesn't stop right away. If there is a box on the turntable it finishes sending it out, the table goes back to load position and then the cell stops. No new box comes in, and the next box is not moved up while the stop is pending. The exit conveyors keep running for 13 s after the stop, so the last box reaches the end of its lane. Switching the selector off Auto does the same as Stop. That way the cell always stops in its home position and can start again with Start. To stop right away there is the E-stop: everything goes off at once, the exit conveyors included, and nothing restarts when it is released.

Reset only works with the E-stop released. It clears or acknowledges errors (section 7) and never moves anything: it doesn't restart the cell and doesn't continue a step. After an error that stopped the cell (classes A and B) the cell never continues from the step it stopped in, because after a fault the PLC can't be sure where the box is. Start then begins a fresh cycle and needs the home position. If the cell isn't home, the operator clears it in Hand first. Only a cycle left in the middle by Tippbetrieb, without an error, is continued by Start.

Lights: the Start light is on when a press of Start would do something: in Auto when the cell is ready to start or to continue a held cycle, in Tippbetrieb when the step is finished and waiting. The Stop light blinks while a stop is pending (the last box is being finished) and is steady when the cell is stopped: Auto not running, Hand, or a Tipp step that is waiting. It is off while Auto runs or a Tipp step moves. The Reset light blinks when a Reset press would change something: a new error not yet acknowledged, an acknowledged error whose cause is gone, or a released E-stop not yet reset. All blinking lamps use one common 1 Hz blink, so they are always in step.

## 6. Interlocks

Write each one as: "X may only ... when A AND B."

- Feeder conveyor and Entry conveyor: when may each run? When must the Entry conveyor stop so two boxes never reach the turntable?
- Load and Unload: may they ever run at the same time? When may each run?
- Turn: when may the table rotate? Consider rollers stopped, box fully on, table at a known position.
- Left conveyor and Right conveyor: when must each run?

**Your answer:**

All interlocks are checked in one place, just before the outputs, and only look at sensors and outputs. That way they protect the machine in Automatik and in Hand alike. Nothing moves unless the simulation is running, the E-stop is released and there is no error that stops everything (F10, F11).

The Feeder conveyor can only run when no box is waiting at the entry OR the Entry conveyor is running to take it.

The Entry conveyor can only run when the table is at load position AND not turning, OR no box is at the turntable entry.

Load and Unload can never run at the same time. If both are asked for, neither runs.

The rollers can only run with the table at a known position, never while it turns. At load position only Load can run, and only until the box reaches the front of the table, so it can't be pushed off the far edge.

At unload position Load sends the box to the left and Unload to the right. A roller can only start when the lane entry on its side is clear. Once it runs it may keep running while its own box covers that sensor, and after a stop it may start again for a box it pushed there itself.

Turn can only start when both rollers are off AND no box is at the turntable entry AND both lane entries are clear. A box on a lane entry sticks out over the table edge and would be knocked off.

Turn stays on, so the table stays at unload position, while a roller runs OR a box is on the table OR a lane entry is covered. Only the E-stop or an error that stops everything can drop it.

The Left and Right conveyors run whenever the cell runs, and for 13 s after a stop. In Hand the operator can run them to clear a lane.

## 7. Fault conditions

For each fault: what triggers it, how you detect it (which sensor, how many seconds), how the cell reacts, how it is cleared. Time each movement in the scene first, then pick the limits.

- What if a box never arrives at the turntable entry after the Entry conveyor starts?
- What if a box never reaches the front of the table during loading?
- What if the table never reaches the unload position after Turn, or never returns?
- What if a box never arrives at the left or right exit?
- What if the height sensors give an impossible combination, such as High box without Low box?
- What if two boxes are detected where only one should be?
- What if a sensor stays on when nothing should be there?
- What if the connection to the simulation is lost?

| ID | Fault | Trigger | Detection | Class | Reaction | Cleared by |
|---|---|---|---|---|---|---|
| F01 | Box doesn't get to turntable | Box let in but not at turntable entry | Not at turntable entry within 25 s while feeding | B | Sequence stops in its step, red light | Free the box, Reset, Start from home |
| F02 | Box doesn't load | Box isn't fully on the table, or its tail stays on the turntable entry | At front not reached, or turntable entry still covered, within 7 s | B | Sequence stops in its step, red light | Free the box, Reset, Start from home |
| F03 | Table doesn't turn | Turn is on but table doesn't get there | At unload position not reached in 5 s. Waiting there for a lane is not F03 | B | Sequence stops, Turn command held as it is (the table has no stop) | Check table, Reset, Start from home |
| F04 | Table doesn't go back | Turn is off but table doesn't return | At load position not reached in 5 s | B | Sequence stops, Turn command held as it is | Check table, Reset, Start from home |
| F05 | Box doesn't unload | Roller runs at unload position but the box doesn't get off | Box not past the lane entry within 7 s while the roller runs. Not timed while waiting for a full lane | B | Sequence stops, rollers stop | Free the box, Reset, Start from home |
| F06 | Wrong side | Box goes to the side that doesn't match its height | The fault check keeps its own height record and compares it with the lane entry the box reaches | B | Sequence stops, red light | Move the box off the table in Hand and remove it from the lane, Reset, Start from home |
| F07 | Height sensors don't make sense | High box on without Low box | High on and Low off for more than 0.2 s | B | Sequence stops, red light | Remove box, Reset once the sensors agree |
| F08 | Table not empty | Box on the table while the next one is being let in | At front on while a box is let in or fed | B | Sequence stops, red light | Clear table, Reset once it is empty |
| F09 | Exit blocked | Box stays at an exit too long | At left exit or At right exit on more than 4 s | C | Warning only: yellow light, the cell keeps running, the table waits until the lane is clear | Clear exit, Reset once it is clear |
| F10 | Position sensors contradict | Table says both positions at once | At load position and At unload position both on | A | All outputs off at once, red light | Check sensors, Reset once fixed |
| F11 | Lost connection to simulation | Simulation stopped or disconnected | FACTORY I/O (Running) goes off while the cell runs or in Hand | A | All outputs off at once, red light | Reconnect or press Play, Reset |
| F12 | Unmeasured box | A box reaches the turntable without its height measured, e.g. left on the entry conveyor after a fault, an E-stop or Hand | At turntable entry on during the start flush, or while a box is let in or fed with no Low box seen since then | B | Sequence stops, the box is not loaded | Remove the box by hand, Reset once the turntable entry is clear |
| F13 **[Rev B]** | Box count does not match | Cell at rest (Auto, stopped in Idle, table at load, all conveyors off, no box on any sensor except a box waiting at At entry) and *boxes in cell* (R9.6a) is greater than the box waiting at At entry: a box is missing | For 3 s at rest | C | Warning only: yellow light, nothing stops, Start is not blocked | Reset (sets the in-count to match) |

**[Rev B]** F13: if *boxes in cell* is smaller than expected at rest (a box written off by an F13 Reset has reached an exit after all), the in-count is corrected without a warning. F13 is checked only at rest; a box still between two sensors at that moment (on a stopped lane, or left on the table after an E-stop) also raises F13, so the operator looks. (Decision 2026-11-26, option b; tag `stage1-fat-4`.)

Classes: A stops everything at once, B stops the sequence in its step, and after Reset the cell starts a fresh cycle from home (section 5), C only warns. The cell remembers which error came first, because one real problem often sets off two or three more.

Acknowledge: for the errors with a visible cause (F07 to F12), the first Reset press while the cause is still there acknowledges the error: the red light goes from blinking to steady, but the error stays and the cell stays stopped. Once the cause is gone, another Reset press clears it. An acknowledged error never clears by itself, so the operator always confirms the cell is clear. For the step time-outs and the wrong side (F01 to F06) the PLC can't see the cause, so Reset clears them straight away.

The times were measured on 17 Nov 2026 at normal speed (1x) and set to about double the longest measured time. At a different simulation speed they have to be measured again.

Known limit: pausing Factory I/O is not detected as F11. The PLC keeps the last values it got, so a pause shows up as F01 or F09 instead.

## 8. Safety

- What happens when Emergency stop is pressed: what stops, and what keeps its state?
- Is Emergency stop normally closed (TRUE at rest)? Check it in the scene. Why does that matter?
- What is the recovery procedure: release, Reset, Start? What happens to a box that was mid-turn?
- Is the Stop button also normally closed?

**Your answer:**

When the E-stop is pressed all conveyors, rollers and the exit conveyors stop right away, and the cell stops running. Watch out for the turntable: switching Turn off is not a stop, it sends the table back to load position. So if the E-stop comes while the table is at unload or turning, the table swings back with the box still on it. Nothing restarts when the E-stop is released. The red light turns on.

The E-stop is normally closed. The driver window shows it as on when nobody presses it. Pressing it or a broken wire both read as off, so a cable problem also stops the machine. The Stop button is normally closed too, for the same reason.

To recover: release the E-stop and press Reset. Until Reset is pressed the red light blinks and Start is refused, but Hand already works, so a box can be cleared first. If a box was left on the table or half on it, the cell is not in home position and Start is refused. The operator switches to Manual, clears the box in Hand, switches back to Auto and presses Start.

**[Rev B] R8.7a:** If a cycle stops during a table step (Load, Turn, Unload, TurnBack) because of an E-stop, a stopping fault or an interrupted Tipp step, the cell is not home until the table has been cleared in Hand (Turn, Unload for 3 s, Home). Start and Home are refused until then, with a hint on the HMI.

## 9. HMI requirements

- What does each stack light colour mean: green, yellow, red, steady or flashing?
- What does the counter count: all sorted boxes, or per side?
- What must the operator see to understand a fault, and what can they do about it?

**Your answer:**

Stack light:

- Green steady: automatik running.
- Green blinking: ready, waiting for Start.
- Yellow steady: manual or Tippbetrieb, or an exit is blocked.
- Red blinking: new error or E-stop, not reset yet.
- Red steady: error seen but the cause is still there.

The counter shows the total of boxes sorted. It adds one each time a box reaches the left or right exit. The HMI also shows tall and short boxes separately.

**[Rev B] R9.6a (box balance):** The PLC also counts boxes in, when a box reaches At entry (feeder to entry conveyor). The Overview shows *boxes in cell* = in − out, together with both counts. The counts are cleared with the box counters.

For an error the HMI shows the error ID and text from section 7, when it happened **[Rev B]** (hh:mm:ss, PLC clock) and what to do. The operator fixes the cause and presses Reset.

The HMI has four pages, in the high-performance style (ISA-101): grey background, normal states in neutral colours, colour only for something abnormal, so an alarm stands out.

1. Overview: a simple drawing of the cell with the live sensor states, the current step, the mode, whether the cell runs, and the box counters.
2. Alarms: every active error with its text, whether it is acknowledged, and the first error marked. It has its own Reset button that works like the panel Reset.
3. Manual: one button per actuator (hold-to-run, Turn as a toggle), next to each the actual output and whether the command is blocked or rejected, the Hand/Tippbetrieb switch, the Step button with the "ready, press Start" lamp, and a Home button that turns an empty table back to load position (Grundstellungsfahrt). When the rollers are blocked because the table position is unknown, the page says so.
4. Diagnostics: the step time-outs (time so far and limit) and the interlock permits.

Modes and steps are shown as words, never as numbers. A hold-to-run button stops its actuator after 20 s at most, even if it is still held, and has to be pressed again. That limits what happens when the HMI window is closed while a button is held.

Alarm texts say what happened and what to do:

- E-stop: Emergency stop pressed. Release it, check the cell, press Reset.
- F01: Box did not reach the turntable. Check the entry conveyor, free the box, press Reset.
- F02: Box did not load. Free the box at the turntable entry, press Reset.
- F03: Table did not reach the unload position. Check the table, press Reset.
- F04: Table did not return to load position. Check the table, press Reset.
- F05: Box did not leave the table. Check the lane, free the box, press Reset.
- F06: Box went to the wrong side. Press Reset; remove the box from the lane by hand.
- F07: Height sensors disagree. Remove the box, check the sensors, press Reset.
- F08: Table not empty while a box comes in. Clear the table in Hand, press Reset.
- F09: Exit lane blocked. Clear the lane, press Reset.
- F10: Table reports both positions. Check the position sensors, press Reset.
- F11: Connection to the simulation lost. Start or reconnect Factory I/O, press Reset.
- F12: Box arrived without a height measurement. Remove it in Hand, press Reset.
- F13 **[Rev B]**: Box count: a box entered but did not reach an exit. Check the lanes and the table, press Reset.

## 10. Acceptance criteria

- How many consecutive cycles, with what mix of tall and short boxes, prove the cell works?
- How will you trigger and test each fault from section 7? Factory I/O has failure injection for this.
- What counts as a failed test?
- What minimum throughput must the cell reach, in boxes per minute?

**Your answer:**

100 cycles in a row with a random mix of tall and short boxes: no unplanned stops, no boxes on the wrong side and no collisions.

Every error from F01 to F12 gets triggered at least once, with Factory I/O failure injection or by moving boxes by hand, and the cell reacts like the table says.

The E-stop gets pressed at least once in every step of the cycle and the cell recovers like in section 8.

A test fails if a box goes to the wrong side, two boxes crash, a box falls, an error isn't detected or the cell stops in a way the spec doesn't describe.

Minimum throughput: 2 boxes per minute (at most 30 s per box) at normal simulation speed. Measured on 19 Nov 2026: 24.8 s per box, about 2.4 boxes per minute. The first target of 4 boxes per minute can't be reached with one box at a time, because the steps run one after another (the box alone needs about 12 s to reach the turntable). Letting the next box travel while the table turns would get close to 4 per minute, but needs two boxes in the cell at once; that is left for later.

## Appendix A: I/O list

Reference only, taken from the Factory I/O driver window. Since the switch to CODESYS (8 Nov 2026) the PLC is the Modbus TCP server at 192.168.56.1, port 502, Slave ID 0, with all offsets 0. The sensors are coils, the actuators are discrete inputs, and every signal has a named variable in the global variable list FIO. Stop and Emergency stop are normally closed: TRUE means released.

| Index | Modbus | Tag | Type | FIO variable |
|---|---|---|---|---|
| 0 | Coil 0 | At entry | Sensor | iAtEntry |
| 1 | Coil 1 | Low box | Sensor | iLowBox |
| 2 | Coil 2 | High box | Sensor | iHighBox |
| 3 | Coil 3 | At turntable entry | Sensor | iAtTurnEntry |
| 4 | Coil 4 | At load position | Sensor | iAtLoad |
| 5 | Coil 5 | At unload position | Sensor | iAtUnload |
| 6 | Coil 6 | At front | Sensor | iAtFront |
| 7 | Coil 7 | At right entry | Sensor | iAtRightEntry |
| 8 | Coil 8 | At left entry | Sensor | iAtLeftEntry |
| 9 | Coil 9 | At right exit | Sensor | iAtRightExit |
| 10 | Coil 10 | At left exit | Sensor | iAtLeftExit |
| 11 | Coil 11 | Start | Panel button | iStart |
| 12 | Coil 12 | Reset | Panel button | iReset |
| 13 | Coil 13 | Stop (normally closed) | Panel button | iStop |
| 14 | Coil 14 | Emergency stop (normally closed) | Panel button | iEmergencyStop |
| 15 | Coil 15 | Auto | Selector | iAuto |
| 16 | Coil 16 | FACTORY I/O (Running) | Status | iFioRunning |
| 0 | Discrete input 0 | Feeder conveyor | Actuator | oFeederConveyor |
| 1 | Discrete input 1 | Entry conveyor | Actuator | oEntryConveyor |
| 2 | Discrete input 2 | Load | Actuator | oLoad |
| 3 | Discrete input 3 | Unload | Actuator | oUnload |
| 4 | Discrete input 4 | Turn | Actuator | oTurn |
| 5 | Discrete input 5 | Left conveyor | Actuator | oLeftConveyor |
| 6 | Discrete input 6 | Right conveyor | Actuator | oRightConveyor |
| 7 | Discrete input 7 | Green indicator | Stack light | oGreenLight |
| 8 | Discrete input 8 | Yellow indicator | Stack light | oYellowLight |
| 9 | Discrete input 9 | Red indicator | Stack light | oRedLight |
| 10 | Discrete input 10 | Start light | Panel light | oStartLight |
| 11 | Discrete input 11 | Reset light | Panel light | oResetLight |
| 12 | Discrete input 12 | Stop light | Panel light | oStopLight |
| 13 | Discrete input 13 | (spare, for Emitter 1) | Actuator | oEmitter |
| 0 | Input register 0 | Counter | Register | oCounter |

Not assigned: Emitter 1 (Emit), Remover left, Remover right, At back.
