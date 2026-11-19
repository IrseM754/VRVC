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
    nTotal      : UINT;      // boxes sorted (counted when an unload step completes)
    nTall       : UINT;      // ... to the left lane
    nShort      : UINT;      // ... to the right lane
    bCycleCleared : BOOL;    // TRUE in the scan ClearCycle ran (FB_Faults clears its own cycle records)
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
END_VAR
VAR CONSTANT
    T_ENGAGE  : TIME := T#1S;   // tuned in the scene: long enough to grip, short enough that the next box stays on the feeder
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
// eState := Idle, ClearCycle, then the normal Idle -> Release transition.
// ClearCycle is the ONE place that clears cycle data; it runs on every path into
// Idle (normal end of cycle, fresh start, RESET in Hand / Off).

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
            bTransReady := bHomePosition;
            eNext       := E_State.Release;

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
        // Count a box when an unload step completes (-> TurnBack)
        IF eState = E_State.UnloadLeft THEN
            nTall  := nTall + 1;
            nTotal := nTotal + 1;
        ELSIF eState = E_State.UnloadRight THEN
            nShort := nShort + 1;
            nTotal := nTotal + 1;
        END_IF
        eState     := eNext;
        // Step-local data reset on every state change
        bLaneSeen  := FALSE;
        bEngaged   := FALSE;
        tonEngage(IN := FALSE);
        bReadyPrev := FALSE;
        IF eState = E_State.Idle THEN
            ClearCycle();      // normal end of cycle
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

IF bResetCounters THEN
    nTotal := 0;
    nTall  := 0;
    nShort := 0;
END_IF

CASE eState OF
    E_State.Idle:            sStep := 'Idle';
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
bTransReady   := FALSE;
bStepActive   := FALSE;
bTippReady    := FALSE;
bReadyPrev    := FALSE;
eNext         := E_State.Idle;
bCycleCleared := TRUE;
