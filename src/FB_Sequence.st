// ===== DECLARATION =====
FUNCTION_BLOCK FB_Sequence
VAR_INPUT
    eMode         : E_Mode;  // FB_ModeManager.eMode
    bRunning      : BOOL;    // FB_ModeManager.bRunning
    bHomePosition : BOOL;    // FB_ModeManager.bHomePosition
    bStopRequest  : BOOL;    // FB_ModeManager.bStopRequest: no staging while a stop is pending
    bFreeze       : BOOL;    // FB_Faults.bFaultActive: commands off, state and data kept
    bTippStep     : BOOL;    // FB_ModeManager: one-scan pulse, Start/Step pressed in Tipp
    bResetCounters : BOOL;   // HMI: clear nTotal / nTall / nShort
    bRecoveryNeeded : BOOL;  // FB_ModeManager: a stopping fault ended the cycle -> HOLD, no Tipp actions
    bFreshStart   : BOOL;    // FB_ModeManager: one-scan pulse, reset to Idle (ClearCycle) and start fresh
    bCountResync  : BOOL;    // FB_Faults: Reset of F13 -> the in-count is set to match what left (one scan)
END_VAR
VAR_OUTPUT
    eState      : E_State;
    cmd         : ST_Commands;
    bTall       : BOOL;      // height of the ONE box between At entry and the table (diagnostics)
    bTransReady : BOOL;      // transition condition of the current step
    bStepActive : BOOL;      // the step's actions are really running (RUN, or TIPP before the pause)
    bTippReady  : BOOL;      // Tipp: step finished, paused, waiting for Start/Step
    sStep       : STRING(20);  // step name for the HMI
    sRunMode    : STRING(10);  // RUN / TIPP / HOLD / IDLE / RESET / FREEZE
    nTotal      : UINT;      // boxes sorted: +1 when a box reaches the left or right exit (spec R9.6)
    nTall       : UINT;      // ... at the left exit (tall lane)
    nShort      : UINT;      // ... at the right exit (short lane)
    nIn         : UINT;      // boxes in: +1 when a box reaches At entry (feeder -> entry conveyor)
    nInCell     : INT;       // nIn - nTotal: boxes between At entry and the exits
    bCountMismatch : BOOL;   // cell at rest and nInCell > boxes visible at At entry: a box is missing (-> F13 in FB_Faults)
    bCycleCleared : BOOL;    // TRUE in the scan ClearCycle ran (FB_Faults clears its own cycle records)
    // Cycle time, box to box: from one unload completion to the next, in an
    // uninterrupted Auto run (a stop, a flush or Tipp starts a new measurement)
    tCycleLast  : TIME;
    tCycleMin   : TIME;
    tCycleMax   : TIME;
    tCycleAvg   : TIME;
    nCycles     : UDINT;     // number of box-to-box times measured
    tFlushET    : TIME;      // Flush: time so far (diagnostics / HMI)
END_VAR
VAR
    eNext       : E_State;   // target of the current step's transition
    bLaneSeen   : BOOL;      // unload: lane entry sensor seen TRUE (kept until the step changes)
    tonEngage   : TON;       // Release: feeder over-run after At entry so the entry belt grips the box
    bEngaged    : BOOL;      // Release: tonEngage.Q latched (kept until the step changes)
    bModeRun    : BOOL;      // Auto AND bRunning
    bModeTipp   : BOOL;      // Tipp, no recovery pending
    bModeHold   : BOOL;      // left mid-cycle: Auto not running, or recovery pending (Auto / Tipp)
    bPause      : BOOL;      // conveyors/rollers off, Turn kept
    bReadyPrev  : BOOL;      // bTippReady of the previous scan in this step
    bJump       : BOOL;
    bTurnKeep   : BOOL;
    tonFlush    : TON;       // Flush: entry conveyor run time
    bFlushed    : BOOL;      // Flush: tonFlush.Q latched (kept until the step changes)
    bChain      : BOOL;      // the last cycle ended in RUN and the cell kept running: next cycle without flush
    tNow        : TIME;
    tLastUnload : TIME;      // time stamp of the last unload completion
    bRefValid   : BOOL;      // tLastUnload belongs to the current uninterrupted Auto run
    tSum        : TIME;      // sum of the measured cycle times (for the average; 49 days max)
    rtAtEntry   : R_TRIG;    // box counting edges (all modes)
    rtLeftExit  : R_TRIG;
    rtRightExit : R_TRIG;
    nExpect     : INT;       // boxes the cell should hold at rest: the box staged at At entry
    bAtRest     : BOOL;      // Auto, stopped in Idle at load, all conveyors off, no box on any sensor but At entry
END_VAR
VAR CONSTANT
    T_ENGAGE  : TIME := T#1S;   // tuned in the scene: long enough to grip, short enough that the next box stays on the feeder
    T_FLUSH   : TIME := T#15S;  // start flush: longest measured feed At entry -> turntable entry 12.22 s (19.11.2026)
END_VAR

// ===== IMPLEMENTATION =====
// Sensor layout (observed in the scene, flow order):
//   Emitter -> feeder conveyor -> At entry (feeder/entry joint = staging stop point)
//   -> Low box / High box curtain -> entry conveyor -> At turntable entry -> table
//   (At front = far edge of the table).
// Singulation: between cycles the feeder only stages the next box at At entry.
// In Release the feeder runs on for T_ENGAGE after At entry, then stops; the
// entry conveyor pulls the box away and the next box stays on the stopped
// feeder, so only one box is ever between the height curtain and the table.
// bTall therefore always belongs to the box being sorted (no FIFO needed).
//
// Structure: each CASE branch sets the step's commands, bTransReady and eNext.
// ONE block after the CASE decides whether to jump, depending on the run mode:
//   RUN    Auto AND bRunning: jump as soon as bTransReady.
//   TIPP   Tipp: actions run until bTransReady, then PAUSE; jump only on a
//          bTippStep while already paused (a press while not ready is ignored).
//   HOLD   eState <> Idle and either Auto not running (left mid-cycle by Tipp) or
//          bRecoveryNeeded (a stopping fault ended the cycle; after Reset the
//          sequence waits here): PAUSE, no jumps.
//   IDLE   Auto, not running, in Idle: nothing to do.
//   RESET  Hand or Off: eState := Idle, ClearCycle.
//   FREEZE bFreeze (class A/B fault active): PAUSE, no jumps.
// PAUSE = all conveyors and rollers off, cmd.bTurn as the step commands it (the
// table never moves because of a fault, a Reset or a mode change).
// Fresh start (bFreshStart, Auto Start or Tipp Step with bRecoveryNeeded at home):
// eState := Idle, ClearCycle, then the normal Idle -> Flush transition.
// ClearCycle is the ONE place that clears cycle data; it runs on every path into
// Idle (normal end of cycle, fresh start, RESET in Hand / Off).
// Start flush (spec section 3): a cycle started by a Start press (normal start,
// fresh start, any Tipp step out of Idle) goes Idle -> Flush -> Release: entry
// conveyor alone for T_FLUSH, next box held back. A box left on the entry conveyor
// reaches the turntable entry during the flush -> F12 (FB_Faults), not loaded.
// Between cycles of one Auto run (TurnBack -> Idle -> next box, bChain) there is
// no flush. A Stop during the flush ends it in Idle (no box is in the cell).
// No watchdog times the flush.

// Clear all commands every scan so nothing latches across state changes
cmd.bFeeder    := FALSE;
cmd.bEntry     := FALSE;
cmd.bLoad      := FALSE;
cmd.bTurn      := FALSE;
cmd.bUnload    := FALSE;
cmd.bLeftConv  := FALSE;
cmd.bRightConv := FALSE;

bCycleCleared := FALSE;
bModeRun  := eMode = E_Mode.Auto AND bRunning;
bModeTipp := eMode = E_Mode.Tipp AND NOT bRecoveryNeeded;
bModeHold := eState <> E_State.Idle
             AND ((eMode = E_Mode.Auto AND NOT bRunning)
                  OR (eMode = E_Mode.Tipp AND bRecoveryNeeded));
tNow := TIME();
IF NOT bModeRun THEN
    bChain    := FALSE;    // the run was interrupted: the next start flushes
    bRefValid := FALSE;    // ... and the next box-to-box time starts fresh
END_IF

IF eMode = E_Mode.Hand OR eMode = E_Mode.Off THEN
    // ---- RESET -------------------------------------------------------------
    eState   := E_State.Idle;
    ClearCycle();
    sRunMode := 'RESET';

ELSE
    // ---- Fresh start after a stopping fault ---------------------------------
    IF bFreshStart THEN
        eState := E_State.Idle;
        ClearCycle();
        // Tipp: the same Step press takes the first step (Idle -> Release)
        bReadyPrev := bModeTipp;
    END_IF

    // ---- Step actions, transition condition and target ---------------------
    bTransReady := FALSE;
    eNext       := eState;

    CASE eState OF
        E_State.Idle:
            // Cycle data was cleared on the way into Idle (ClearCycle).
            // Home-position rule lives only in FB_ModeManager.
            // RUN adds bRunning, TIPP adds a bTippStep (see jump block).
            // Started by a Start press -> Flush; next box of the same run -> Release.
            bTransReady := bHomePosition;
            IF bChain THEN
                eNext := E_State.Release;
            ELSE
                eNext := E_State.Flush;
            END_IF

        E_State.Flush:
            // Entry conveyor alone, feeder and Load off: empties the entry conveyor.
            // The timer runs only while the step is really running (not in HOLD / FREEZE).
            tonFlush(IN := (bModeRun OR bModeTipp) AND NOT bFreeze, PT := T_FLUSH);
            IF tonFlush.Q THEN
                bFlushed := TRUE;   // latched: survives the Tipp pause
            END_IF
            tFlushET   := tonFlush.ET;
            cmd.bEntry := NOT FIO.iAtTurnEntry;   // a box arrived: entry off (F12 in FB_Faults)
            IF bStopRequest THEN
                bTransReady := TRUE;               // Stop: no box in the cell, end in Idle
                eNext       := E_State.Idle;
            ELSE
                bTransReady := bFlushed AND NOT FIO.iAtTurnEntry;
                eNext       := E_State.Release;
            END_IF

        E_State.Release:
            // Release exactly one box: feeder + entry run; once the box is at At
            // entry the feeder runs on for T_ENGAGE so the entry belt grips it.
            // The timer runs only while the step is really running (not in HOLD),
            // so a held box is not counted as engaged while nothing moves.
            tonEngage(IN := FIO.iAtEntry AND (bModeRun OR bModeTipp) AND NOT bFreeze, PT := T_ENGAGE);
            IF tonEngage.Q THEN
                bEngaged := TRUE;   // latched: survives the Tipp pause
            END_IF
            cmd.bFeeder := NOT bEngaged;
            cmd.bEntry  := TRUE;
            IF FIO.iHighBox THEN
                bTall := TRUE;
            END_IF
            bTransReady := bEngaged;
            eNext       := E_State.FeedToTurntable;

        E_State.FeedToTurntable:
            // Entry conveyor only: pulls the released box off the stopped feeder
            cmd.bEntry := TRUE;
            IF FIO.iHighBox THEN
                bTall := TRUE;   // latches until Idle; only this box can pass the curtain
            END_IF
            bTransReady := FIO.iAtTurnEntry;
            eNext       := E_State.Load;

        E_State.Load:
            cmd.bEntry := TRUE;
            cmd.bLoad  := NOT FIO.iAtFront;   // stop rollers at the far edge (box would fall off)
            // R1: never start turning while anything is in the transfer zone
            bTransReady := FIO.iAtFront AND NOT FIO.iAtTurnEntry;
            eNext       := E_State.Turn;

        E_State.Turn:
            cmd.bTurn   := TRUE;
            cmd.bFeeder := NOT FIO.iAtEntry AND NOT bStopRequest;   // stage next box at the stop point
            IF bTall THEN
                eNext       := E_State.UnloadLeft;
                bTransReady := FIO.iAtUnload AND NOT FIO.iAtLeftEntry;
            ELSE
                eNext       := E_State.UnloadRight;
                bTransReady := FIO.iAtUnload AND NOT FIO.iAtRightEntry;
            END_IF

        E_State.UnloadLeft:
            cmd.bTurn   := TRUE;
            cmd.bLoad   := TRUE;     // Load = toward left exit
            cmd.bFeeder := NOT FIO.iAtEntry AND NOT bStopRequest;
            IF FIO.iAtLeftEntry THEN
                bLaneSeen := TRUE;   // front edge reached the lane (kept until the step changes)
            END_IF
            bTransReady := bLaneSeen AND NOT FIO.iAtLeftEntry;   // rear edge passed: box off the table
            eNext       := E_State.TurnBack;

        E_State.UnloadRight:
            cmd.bTurn   := TRUE;
            cmd.bUnload := TRUE;     // Unload = toward right exit
            cmd.bFeeder := NOT FIO.iAtEntry AND NOT bStopRequest;
            IF FIO.iAtRightEntry THEN
                bLaneSeen := TRUE;
            END_IF
            bTransReady := bLaneSeen AND NOT FIO.iAtRightEntry;
            eNext       := E_State.TurnBack;

        E_State.TurnBack:
            // Turn released, table returns; keep staging the next box
            cmd.bFeeder := NOT FIO.iAtEntry AND NOT bStopRequest;
            bTransReady := FIO.iAtLoad;
            eNext       := E_State.Idle;
    END_CASE

    // ---- Run mode: pause or jump -------------------------------------------
    bTippReady := bModeTipp AND bTransReady AND NOT bFreeze;
    bPause     := bTippReady OR bModeHold OR bFreeze OR NOT (bModeRun OR bModeTipp);
    IF bPause THEN
        bTurnKeep      := cmd.bTurn;   // the table stays where the step keeps it
        cmd.bFeeder    := FALSE;
        cmd.bEntry     := FALSE;
        cmd.bLoad      := FALSE;
        cmd.bUnload    := FALSE;
        cmd.bLeftConv  := FALSE;
        cmd.bRightConv := FALSE;
        cmd.bTurn      := bTurnKeep;
    END_IF
    bStepActive := NOT bPause AND eState <> E_State.Idle;

    // Tipp: the press counts only if the cell was already paused in this step
    // in the previous scan, so a press while the step is still moving is ignored.
    bJump := NOT bFreeze
             AND ((bModeRun AND bTransReady)
                  OR (bModeTipp AND bTransReady AND bReadyPrev AND bTippStep));

    IF bJump THEN
        // (Boxes are counted at the exits, see "Box counting" below.)
        // Box-to-box time: from one unload completion to the next (Auto run only)
        IF (eState = E_State.UnloadLeft OR eState = E_State.UnloadRight) AND bModeRun THEN
            IF bRefValid THEN
                tCycleLast := tNow - tLastUnload;
                nCycles    := nCycles + 1;
                tSum       := tSum + tCycleLast;
                tCycleAvg  := UDINT_TO_TIME(TIME_TO_UDINT(tSum) / nCycles);
                IF nCycles = 1 OR tCycleLast < tCycleMin THEN
                    tCycleMin := tCycleLast;
                END_IF
                IF tCycleLast > tCycleMax THEN
                    tCycleMax := tCycleLast;
                END_IF
            END_IF
            tLastUnload := tNow;
            bRefValid   := TRUE;
        END_IF
        IF eState = E_State.Flush THEN
            bRefValid := FALSE;    // a flush lies between: not a box-to-box time
        END_IF
        eState     := eNext;
        // Step-local data reset on every state change
        bLaneSeen  := FALSE;
        bEngaged   := FALSE;
        tonEngage(IN := FALSE);
        bFlushed   := FALSE;
        tonFlush(IN := FALSE);
        tFlushET   := T#0S;
        bReadyPrev := FALSE;
        IF eState = E_State.Idle THEN
            ClearCycle();      // normal end of cycle (or a Stop during the flush)
            bChain := bModeRun AND NOT bStopRequest;   // the run goes on: next box without flush
        END_IF
    ELSE
        bReadyPrev := bTippReady;
    END_IF

    IF bFreeze THEN
        sRunMode := 'FREEZE';
    ELSIF bModeRun THEN
        sRunMode := 'RUN';
    ELSIF bModeTipp THEN
        sRunMode := 'TIPP';
    ELSIF bModeHold THEN
        sRunMode := 'HOLD';
    ELSE
        sRunMode := 'IDLE';
    END_IF
END_IF

// ---- Box counting (all modes; decision on FAT deviation D4, 2026-11-26) -------
// Sorted count: +1 when a box reaches an exit sensor (spec R9.6). In-count: +1
// when a box reaches At entry. nInCell = boxes between At entry and the exits.
// At rest (Auto, stopped in Idle, table at load, all conveyors off, no box on any
// sensor except a box staged at At entry) nInCell must equal that staged box;
// otherwise bCountMismatch -> F13 warning in FB_Faults (a box entered but did not
// reach an exit: lost, removed by hand, or still lying between two sensors).
// Reset of F13 (bCountResync) sets the in-count to match.
// stage1-fat-4 (user decision 2026-11-26, option b): only MISSING boxes raise F13
// (nInCell > expected). A negative balance means a box that was written off by an
// F13 Reset has reached an exit after all; it is re-synced silently at rest.
rtAtEntry(CLK := FIO.iAtEntry);
rtLeftExit(CLK := FIO.iAtLeftExit);
rtRightExit(CLK := FIO.iAtRightExit);
IF rtAtEntry.Q THEN
    nIn := nIn + 1;
END_IF
IF rtLeftExit.Q THEN
    nTall  := nTall + 1;
    nTotal := nTotal + 1;
END_IF
IF rtRightExit.Q THEN
    nShort := nShort + 1;
    nTotal := nTotal + 1;
END_IF
nExpect := BOOL_TO_INT(FIO.iAtEntry);
IF bCountResync THEN
    nIn := INT_TO_UINT(UINT_TO_INT(nTotal) + nExpect);
END_IF
nInCell := UINT_TO_INT(nIn) - UINT_TO_INT(nTotal);
bAtRest := eMode = E_Mode.Auto AND NOT bRunning AND eState = E_State.Idle AND FIO.iAtLoad
           AND NOT (FIO.oFeederConveyor OR FIO.oEntryConveyor OR FIO.oLeftConveyor OR FIO.oRightConveyor
                    OR FIO.oLoad OR FIO.oUnload OR FIO.oTurn)
           AND NOT (FIO.iLowBox OR FIO.iHighBox OR FIO.iAtTurnEntry OR FIO.iAtFront
                    OR FIO.iAtLeftEntry OR FIO.iAtRightEntry OR FIO.iAtLeftExit OR FIO.iAtRightExit);
IF bAtRest AND nInCell < nExpect THEN
    nIn     := INT_TO_UINT(UINT_TO_INT(nTotal) + nExpect);   // silent re-sync (fat-4)
    nInCell := nExpect;
END_IF
bCountMismatch := bAtRest AND nInCell > nExpect;

IF bResetCounters THEN
    nTotal     := 0;
    nTall      := 0;
    nShort     := 0;
    nIn        := BOOL_TO_UINT(FIO.iAtEntry);   // a staged box is already in
    tCycleLast := T#0S;
    tCycleMin  := T#0S;
    tCycleMax  := T#0S;
    tCycleAvg  := T#0S;
    nCycles    := 0;
    tSum       := T#0S;
    bRefValid  := FALSE;
END_IF

CASE eState OF
    E_State.Idle:            sStep := 'Idle';
    E_State.Flush:           sStep := 'Flush';
    E_State.Release:         sStep := 'Release';
    E_State.FeedToTurntable: sStep := 'FeedToTurntable';
    E_State.Load:            sStep := 'Load';
    E_State.Turn:            sStep := 'Turn';
    E_State.UnloadLeft:      sStep := 'UnloadLeft';
    E_State.UnloadRight:     sStep := 'UnloadRight';
    E_State.TurnBack:        sStep := 'TurnBack';
END_CASE

// ===== METHOD ClearCycle =====
METHOD ClearCycle
// ===== METHOD IMPLEMENTATION =====
// The ONE place that clears the cycle data of FB_Sequence. Called on every path
// into Idle: normal end of cycle (TurnBack -> Idle), fresh start after a stopping
// fault (bFreshStart), RESET (Hand, Off = E-stop). FB_Faults clears its own cycle
// records (F06 height, F12 low-seen) from bCycleCleared or eState = Idle.
bTall         := FALSE;
bLaneSeen     := FALSE;
bEngaged      := FALSE;
tonEngage(IN := FALSE);
bFlushed      := FALSE;
tonFlush(IN := FALSE);
tFlushET      := T#0S;
bChain        := FALSE;   // a normal end of cycle sets it again right after this call
bTransReady   := FALSE;
bStepActive   := FALSE;
bTippReady    := FALSE;
bReadyPrev    := FALSE;
eNext         := E_State.Idle;
bCycleCleared := TRUE;
