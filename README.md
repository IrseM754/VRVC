# VRVC – Virtual commissioning of a sorting cell

A PLC control program for a box-sorting cell, developed and tested entirely against a simulated plant. The cell measures each box's height, turns it on a turntable and sends tall boxes to the left exit and short boxes to the right.

This is stage 1 of a personal project on virtual commissioning: writing the specification, the control software and the acceptance test for a machine before any hardware exists.

![HMI overview page](docs_VRVC/fat-evidence/T67_overview.jpg)

## At a glance

| | |
|---|---|
| Plant | Factory I/O scene "Sorting by Height (Advanced)": 17 sensors, 13 actuators, 1 counter |
| Controller | CODESYS V3.5 soft PLC (Control Win V3) |
| Link | Modbus TCP between Factory I/O and the PLC |
| Program | About 1,900 lines of Structured Text in 11 units |
| HMI | 4 pages: Overview, Manual, Alarms, Diagnostics |
| Specification | 10 sections with numbered requirements, Revision B |
| Acceptance test | 66 test rows, each traced to a requirement, with logged evidence |
| Status | Stage 1 acceptance test closed on tag `stage1-fat-4` |

## What the cell does

1. A box travels along the entry conveyor and passes a height sensor.
2. The box is loaded onto the turntable. Only one box is allowed past the entry at a time, so the box that was measured is always the box that gets sorted.
3. The turntable turns and unloads the box to the left exit (tall) or the right exit (short), then turns back.
4. The next box is let in.

The program supports three operating modes:

- **Automatik:** the cell runs the cycle continuously.
- **Hand:** the operator moves each actuator from the HMI. All interlocks stay active.
- **Tippbetrieb:** the same sequence as Automatik, one step per press of Start.

It detects 13 faults (F01 to F13), for example a box that does not reach the turntable, a table that does not turn, a box sent to the wrong side, contradicting position sensors and a lost connection to the simulation. Each fault has a defined reaction and a defined way to clear it.

## How the parts relate

```
Functional specification  ->  Structured Text program  ->  Acceptance test (FAT)
docs_VRVC/functional-spec.md   src/*.st                     docs_VRVC/FAT-protocol.md
numbered requirements          function blocks              test rows traced to requirements
```

- The **specification** says what the cell must do. Requirement IDs are the section number plus a running number (for example R8.7).
- The **program** implements it.
- The **FAT protocol** contains a traceability matrix from every requirement to its tests, the test table, and the result of every run. Failures and deviations from the specification are listed separately, with the decision taken on each.

## Repository layout

| Path | Content |
|---|---|
| `src/` | Structured Text source and the four HMI page exports |
| `src/PLC_PRG.st` | Main program |
| `src/FB_Sequence.st` | The sorting sequence |
| `src/FB_ModeManager.st` | Operating modes, Start, Stop and Reset |
| `src/FB_HandControl.st` | Manual control from the HMI |
| `src/FB_Faults.st` | Fault detection and reactions |
| `src/FB_Outputs.st` | Output logic and interlocks |
| `src/FB_HmiData.st` | Data shown on the HMI |
| `docs_VRVC/functional-spec.md` | Functional specification, Revision B (PDF builds from this file) |
| `docs_VRVC/spec-change-notes.md` | What changed between revisions and why |
| `docs_VRVC/FAT-protocol.md` | Acceptance test protocol and results |
| `docs_VRVC/fat-evidence/` | Time-stamped logs and screenshots for each test run |
| `docs_VRVC/lab-notebook.md` | Session notes, including dead ends |
| `fat-tools/` | Python scripts that run the tests through the CODESYS scripting API |
| `VRVC.project` | The CODESYS project |

## Test results

The acceptance test was run on four tagged versions of the program.

| Tag | Result |
|---|---|
| `stage1-fat-1` | 65 of 66 tests run, 64 passed. One failure: a box left on the table after an emergency stop was not detected (requirement R8.7). Three deviations logged. |
| `stage1-fat-2` | Fix for the failure added (a latch that blocks Start until the table is cleared by hand). All rerun tests passed. |
| `stage1-fat-3` | Decisions on the three deviations implemented, specification raised to Revision B. |
| `stage1-fat-4` | Remaining rows rerun and passed. Stage 1 closed. |

The endurance test sorted 100 boxes with no alarms and no box in the wrong lane.

![Scene at the end of the endurance test](docs_VRVC/fat-evidence/T01_end_scene.jpg)

Tests are run by scripts that read, write and force PLC variables and log every step with a time stamp. Inputs the scripts cannot press, such as the physical panel buttons, are forced from CODESYS and listed in a short checklist to repeat by hand (`docs_VRVC/FAT-real-button-checklist.md`).

## How this project was built

I observed the simulated cell, wrote the functional specification and decided how the cell should behave in each mode and fault case.

The Structured Text program and the test scripts were written with an AI coding assistant (Claude Code) working from that specification. The assistant also ran the acceptance tests and wrote the protocol. I reviewed the results, decided on every reported deviation and approved each specification change. The FAT protocol records this openly: it names the AI assistant as tester and marks the decisions that were mine.

I see this as a realistic picture of AI-assisted engineering: the specification, the acceptance criteria and the decisions stay with the engineer, and the tool does the implementation and the repetitive testing.

## Running it

Requirements: CODESYS V3.5 SP22 with the Control Win V3 soft PLC, and Factory I/O 2.5 (Ultimate Edition, for the Modbus TCP driver).

1. Open `VRVC.project` in CODESYS, build, download and start the PLC.
2. In Factory I/O, open the scene "Sorting by Height (Advanced)" and connect the Modbus TCP client driver to the PLC.
3. Start the simulation, set the selector to Auto and press Start.

The CODESYS demo runtime stops about two hours after each start. Notes on the test scripts are in `fat-tools/README.md`.

## Limits and next steps

- The plant is a simulation. Timing, sensor noise and mechanical faults of a real cell are not covered.
- The HMI is a CODESYS visualisation, operated with a mouse.
- The planned stage 2 is to move the program to an industrial platform (TIA Portal) and towards a digital twin of a real cell.
