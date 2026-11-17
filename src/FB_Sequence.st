// ===== DECLARATION =====
FUNCTION_BLOCK FB_Sequence
VAR_INPUT
    bEnable       : BOOL;
    bRunning      : BOOL;   // FB_ModeManager.bRunning
    bHomePosition : BOOL;   // FB_ModeManager.bHomePosition
    bStopRequest  : BOOL;   // FB_ModeManager.bStopRequest: no staging while a stop is pending
    bFreeze       : BOOL;   // FB_Faults.bFaultActive: commands off, state and data kept
END_VAR
VAR_OUTPUT
    eState  : E_State;
    cmd     : ST_Commands;
    bTall   : BOOL;         // height of the ONE box between At entry and the table (read-only, diagnostics)
END_VAR
VAR
    bLaneSeen : BOOL;   // lane entry sensor seen TRUE during unload
    tonEngage : TON;    // feeder over-run after At entry so the entry belt can grip the box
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
// feeder, so there is always a gap and
// only one box is ever between the height curtain and the table. bTall therefore
// always belongs to the box being sorted (no FIFO needed).

// Clear all commands every scan so nothing latches across state changes
cmd.bFeeder    := FALSE;
cmd.bEntry     := FALSE;
cmd.bLoad      := FALSE;
cmd.bTurn      := FALSE;
cmd.bUnload    := FALSE;
cmd.bLeftConv  := FALSE;
cmd.bRightConv := FALSE;

IF NOT bEnable THEN
    eState := E_State.Idle;
    RETURN;
END_IF

// Fault (class A or B): freeze in the current step. Commands stay cleared, no
// transitions, bTall and bLaneSeen kept. The engage timer is reset so that a box
// frozen in Release gets a full T_ENGAGE again on resume (not left half engaged).
IF bFreeze THEN
    tonEngage(IN := FALSE);
    RETURN;
END_IF

CASE eState OF
    E_State.Idle:
        bTall     := FALSE;
        bLaneSeen := FALSE;
        tonEngage(IN := FALSE);   // reset the engage timer for the next release
        // Home-position rule lives only in FB_ModeManager
        IF bRunning AND bHomePosition THEN
            eState := E_State.Release;
        END_IF

    E_State.Release:
        // Release exactly one box: feeder + entry run; once the box is at At entry
        // the feeder runs on for T_ENGAGE so the entry belt grips it, then stops.
        // The following box (touching it) is still on the feeder and stays there.
        // (At entry alone is too early: the box stalls with only its nose on the
        //  entry belt. Low box is too late: the next box is already dragged along.)
        tonEngage(IN := FIO.iAtEntry, PT := T_ENGAGE);
        cmd.bFeeder := NOT tonEngage.Q;
        cmd.bEntry  := TRUE;
        IF FIO.iHighBox THEN
            bTall := TRUE;
        END_IF
        IF tonEngage.Q THEN
            eState := E_State.FeedToTurntable;   // feeder stops: following box is held back
        END_IF

    E_State.FeedToTurntable:
        // Entry conveyor only: pulls the released box off the stopped feeder
        cmd.bEntry := TRUE;
        IF FIO.iHighBox THEN
            bTall := TRUE;   // latches until Idle; only this box can pass the curtain
        END_IF
        IF FIO.iAtTurnEntry THEN
            eState := E_State.Load;
        END_IF

    E_State.Load:
        cmd.bEntry := TRUE;
        cmd.bLoad  := NOT FIO.iAtFront;   // stop rollers at the far edge (box would fall off)
        // R1: never start turning while anything is in the transfer zone
        IF FIO.iAtFront AND NOT FIO.iAtTurnEntry THEN
            eState := E_State.Turn;
        END_IF

    E_State.Turn:
        cmd.bTurn   := TRUE;
        cmd.bFeeder := NOT FIO.iAtEntry AND NOT bStopRequest;   // stage next box at the stop point (entry conveyor is off)
        IF FIO.iAtUnload AND bTall AND NOT FIO.iAtLeftEntry THEN
            eState := E_State.UnloadLeft;
        ELSIF FIO.iAtUnload AND NOT bTall AND NOT FIO.iAtRightEntry THEN
            eState := E_State.UnloadRight;
        END_IF

    E_State.UnloadLeft:
        cmd.bTurn   := TRUE;
        cmd.bLoad   := TRUE;     // Load = toward left exit
        cmd.bFeeder := NOT FIO.iAtEntry AND NOT bStopRequest;
        IF FIO.iAtLeftEntry THEN
            bLaneSeen := TRUE;               // front edge reached the lane
        END_IF
        IF bLaneSeen AND NOT FIO.iAtLeftEntry THEN
            bLaneSeen := FALSE;              // rear edge passed: box fully off the table
            eState := E_State.TurnBack;
        END_IF

    E_State.UnloadRight:
        cmd.bTurn   := TRUE;
        cmd.bUnload := TRUE;     // Unload = toward right exit
        cmd.bFeeder := NOT FIO.iAtEntry AND NOT bStopRequest;
        IF FIO.iAtRightEntry THEN
            bLaneSeen := TRUE;
        END_IF
        IF bLaneSeen AND NOT FIO.iAtRightEntry THEN
            bLaneSeen := FALSE;
            eState := E_State.TurnBack;
        END_IF

    E_State.TurnBack:
        // Turn released, table returns; keep staging the next box
        cmd.bFeeder := NOT FIO.iAtEntry AND NOT bStopRequest;
        IF FIO.iAtLoad THEN
            eState := E_State.Idle;
        END_IF
END_CASE
