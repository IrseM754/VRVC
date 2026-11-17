// ===== DECLARATION =====
FUNCTION_BLOCK FB_HandControl
VAR_INPUT
    eMode          : E_Mode;    // FB_ModeManager.eMode (this scan)
    bEStop         : BOOL;      // NC: TRUE = released, FALSE = pressed
    bImmediateStop : BOOL;      // FB_Faults class A (actuators gated in FB_Outputs)
    // HMI buttons - written by VIS_Hand directly (PLC_PRG.fbHand.bHmi*), not
    // connected in the call. Cleared here whenever Hand is not active.
    bHmiFeeder     : BOOL;      // hold-to-run
    bHmiEntry      : BOOL;      // hold-to-run
    bHmiLoad       : BOOL;      // hold-to-run (at unload: toward LEFT lane)
    bHmiUnload     : BOOL;      // hold-to-run (at unload: toward RIGHT lane)
    bHmiLeftConv   : BOOL;      // hold-to-run, left exit belt
    bHmiRightConv  : BOOL;      // hold-to-run, right exit belt
    bHmiTurn       : BOOL;      // tap: rising edge toggles the Turn request
END_VAR
VAR_OUTPUT
    cmdHand        : ST_Commands;
    bTurnReq       : BOOL;      // Turn request (toggle state)
    bTurnRejected  : BOOL;      // last switch-ON press was rejected (no Turn start permit)
    bTurnStartOk   : BOOL;      // Turn start permit as seen by this block
END_VAR
VAR
    rtTurn         : R_TRIG;
    bTurnReqPrev   : BOOL;      // bTurnReq of the previous scan
    bHandActive    : BOOL;
END_VAR

// ===== IMPLEMENTATION =====
// Hand mode command source. FB_Outputs applies all interlocks to cmdHand exactly
// as to the sequence commands; this block adds only the Turn toggle rule.
// Runs after fbModes / fbFaults and before fbOut: FIO.o* are last scan's outputs.

bHandActive := eMode = E_Mode.Hand AND bEStop;

// Turn start permit, same rule as FB_Outputs.bPermitTurn: no roller running,
// transfer zone and both lane entries clear - or the table is already turned
// (oTurn on, e.g. held at unload) - plus the global permit.
// (Slightly stricter than FB_Outputs: a held roller button counts even if the
// roller itself is blocked.)
bTurnStartOk := ((NOT bHmiLoad AND NOT bHmiUnload
                  AND NOT FIO.oLoad AND NOT FIO.oUnload
                  AND NOT FIO.iAtTurnEntry
                  AND NOT FIO.iAtLeftEntry AND NOT FIO.iAtRightEntry)
                 OR FIO.oTurn)
                AND FIO.iFioRunning AND bEStop AND NOT bImmediateStop;

IF NOT bHandActive THEN
    // Leave nothing behind: commands, Turn request and every HMI button
    bHmiFeeder    := FALSE;
    bHmiEntry     := FALSE;
    bHmiLoad      := FALSE;
    bHmiUnload    := FALSE;
    bHmiLeftConv  := FALSE;
    bHmiRightConv := FALSE;
    bHmiTurn      := FALSE;
    bTurnReq      := FALSE;
    bTurnRejected := FALSE;
    rtTurn(CLK := FALSE);
ELSE
    // Turn toggle: switch-ON accepted only with the start permit at that moment;
    // a rejected press leaves the request OFF. Switch-OFF is always accepted
    // (FB_Outputs' hold keeps the table at unload while a box is on it).
    rtTurn(CLK := bHmiTurn);
    IF rtTurn.Q THEN
        IF bTurnReq THEN
            bTurnReq      := FALSE;
            bTurnRejected := FALSE;
        ELSIF bTurnStartOk THEN
            bTurnReq      := TRUE;
            bTurnRejected := FALSE;
        ELSE
            bTurnRejected := TRUE;
        END_IF
    END_IF
    // Never start later by itself: a request that was already on but whose output
    // is off (dropped by a class A fault / lost permit) is withdrawn.
    IF bImmediateStop OR (bTurnReqPrev AND bTurnReq AND NOT FIO.oTurn) THEN
        bTurnReq := FALSE;
    END_IF
END_IF
bTurnReqPrev := bTurnReq;

// Hold-to-run: command = button AND Hand
cmdHand.bFeeder    := bHmiFeeder    AND bHandActive;
cmdHand.bEntry     := bHmiEntry     AND bHandActive;
cmdHand.bLoad      := bHmiLoad      AND bHandActive;
cmdHand.bUnload    := bHmiUnload    AND bHandActive;
cmdHand.bLeftConv  := bHmiLeftConv  AND bHandActive;
cmdHand.bRightConv := bHmiRightConv AND bHandActive;
cmdHand.bTurn      := bTurnReq      AND bHandActive;
