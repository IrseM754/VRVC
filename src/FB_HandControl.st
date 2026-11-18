// ===== DECLARATION =====
FUNCTION_BLOCK FB_HandControl
VAR_INPUT
    eMode          : E_Mode;    // FB_ModeManager.eMode (this scan)
    bEStop         : BOOL;      // NC: TRUE = released, FALSE = pressed
    bImmediateStop : BOOL;      // FB_Faults class A (actuators gated in FB_Outputs)
    // For the operator hint only (no effect on commands)
    bFaultActive   : BOOL;      // FB_Faults class A or B
    bRunning       : BOOL;      // FB_ModeManager
    bStopRequest   : BOOL;      // FB_ModeManager
    bBlkLoad, bBlkUnload, bBlkTurn, bBlkEntry, bBlkFeeder : BOOL;  // fbOut, previous scan
    bTurnHeld      : BOOL;      // fbOut, previous scan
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
    bLastTall      : BOOL;      // last box through the height curtain was tall (-> LEFT)
    bLastMeasured  : BOOL;      // a box has passed the curtain since power-up
    sHint          : STRING(100);  // one-line operator hint for VIS_Hand
END_VAR
VAR
    rtTurn         : R_TRIG;
    rtLow          : R_TRIG;
    bTurnReqPrev   : BOOL;      // bTurnReq of the previous scan
    bHandActive    : BOOL;
    bAtLoadPos     : BOOL;      // table at load, not turning (previous-scan oTurn)
    bAtUnloadPos   : BOOL;      // table turned and at unload
    ftAtEntry      : F_TRIG;
    bFeedDone      : BOOL;      // one box handed over in this Feeder press
END_VAR

// ===== IMPLEMENTATION =====
// Hand mode command source. FB_Outputs applies all interlocks to cmdHand exactly
// as to the sequence commands. This block adds the Turn toggle rule, the
// hand-over couplings and the operator hint.
// Runs after fbModes / fbFaults and before fbOut: FIO.o* are last scan's outputs.

bHandActive  := eMode = E_Mode.Hand AND bEStop;
bAtLoadPos   := FIO.iAtLoad AND NOT FIO.oTurn;
bAtUnloadPos := FIO.iAtUnload AND FIO.oTurn;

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

// Hold-to-run with hand-over couplings. A button that pushes a box into the next
// section also runs the belt that receives it, while the button is held (a mouse
// HMI can hold only one button; in Auto these belts always run together):
//   Feeder with a box at At entry           -> entry belt too
//   Load at the load position, box not yet
//     at the far edge (iAtFront)            -> entry belt too
//   Load at the unload position             -> left exit belt too
//   Unload at the unload position           -> right exit belt too
// All interlocks stay in FB_Outputs (a blocked roller still blocks).
// Singulation: one box per Feeder press. When a box has left At entry while the
// feeder ran, the feeder stays off until the button is released and pressed
// again, so the following box waits on the feeder (Auto does this with T_ENGAGE).
ftAtEntry(CLK := FIO.iAtEntry);
IF NOT bHmiFeeder OR NOT bHandActive THEN
    bFeedDone := FALSE;
ELSIF ftAtEntry.Q AND FIO.oFeederConveyor THEN
    bFeedDone := TRUE;
END_IF
cmdHand.bFeeder    := bHmiFeeder AND NOT bFeedDone AND bHandActive;
cmdHand.bEntry     := (bHmiEntry
                       OR (bHmiFeeder AND NOT bFeedDone AND FIO.iAtEntry)
                       OR (bHmiLoad AND bAtLoadPos AND NOT FIO.iAtFront))
                      AND bHandActive;
cmdHand.bLoad      := bHmiLoad   AND bHandActive;
cmdHand.bUnload    := bHmiUnload AND bHandActive;
cmdHand.bLeftConv  := (bHmiLeftConv  OR (bHmiLoad   AND bAtUnloadPos)) AND bHandActive;
cmdHand.bRightConv := (bHmiRightConv OR (bHmiUnload AND bAtUnloadPos)) AND bHandActive;
cmdHand.bTurn      := bTurnReq AND bHandActive;

// Height of the last box through the curtain (display / hint only; Hand does
// not enforce the sorting side). Low and High switch together (skew 0 ms).
rtLow(CLK := FIO.iLowBox);
IF rtLow.Q THEN
    bLastTall     := FALSE;
    bLastMeasured := TRUE;
END_IF
IF FIO.iLowBox AND FIO.iHighBox THEN
    bLastTall := TRUE;
END_IF

// Operator hint: first matching line wins
IF NOT bEStop THEN
    sHint := 'E-stop pressed - release it (nothing restarts by itself)';
ELSIF bImmediateStop THEN
    sHint := 'Class A fault (see nFirstFault) - remove cause, press Reset';
ELSIF eMode = E_Mode.Tipp THEN
    sHint := 'Tipp selected: nothing moves. Switch Hand/Tipp to Hand';
ELSIF eMode = E_Mode.Auto AND bRunning AND bStopRequest THEN
    sHint := 'Auto: finishing the current box, then stop';
ELSIF eMode = E_Mode.Auto AND bRunning THEN
    sHint := 'Auto running';
ELSIF eMode = E_Mode.Auto AND bFaultActive THEN
    sHint := 'Start refused: fault active - remove cause, press Reset';
ELSIF eMode = E_Mode.Auto AND NOT (FIO.iAtLoad AND NOT FIO.oTurn) THEN
    sHint := 'Start refused: table not at load (Manual, tap Turn OFF)';
ELSIF eMode = E_Mode.Auto AND FIO.iAtFront THEN
    sHint := 'Start refused: box on the table - clear it in Hand';
ELSIF eMode = E_Mode.Auto AND FIO.iAtTurnEntry THEN
    sHint := 'Start refused: box at turntable entry - clear it in Hand';
ELSIF eMode = E_Mode.Auto THEN
    sHint := 'Auto ready - press Start';
ELSIF eMode = E_Mode.Hand THEN
    IF bFeedDone THEN
        sHint := 'One box fed - release Feeder, then use Entry (press again for the next box)';
    ELSIF bTurnRejected THEN
        sHint := 'Turn refused: roller running or box on turntable/lane entry';
    ELSIF bAtUnloadPos AND bHmiUnload AND bLastTall THEN
        sHint := 'Note: last measured box was TALL - sorting rule says LEFT (Load)';
    ELSIF bAtUnloadPos AND bHmiLoad AND bLastMeasured AND NOT bLastTall THEN
        sHint := 'Note: last measured box was LOW - sorting rule says RIGHT (Unload)';
    ELSIF bBlkLoad AND bAtLoadPos AND FIO.iAtFront THEN
        sHint := 'Load stopped: box fully on the table - tap Turn';
    ELSIF bBlkLoad OR bBlkUnload THEN
        sHint := 'Roller blocked: table not in position, or lane entry occupied';
    ELSIF bBlkTurn THEN
        sHint := 'Turn blocked: roller running or box at turntable/lane entry';
    ELSIF bBlkEntry THEN
        sHint := 'Entry blocked: box at turntable entry, table not ready to load';
    ELSIF bBlkFeeder THEN
        sHint := 'Feeder blocked: box at At entry and entry belt blocked';
    ELSIF bTurnHeld THEN
        sHint := 'Table held at unload: box on table or on a lane entry';
    ELSIF bTurnReq AND FIO.iAtUnload THEN
        sHint := 'Table at unload - tap Turn again to return it';
    ELSE
        sHint := 'Hand ready';
    END_IF
ELSE
    sHint := '';
END_IF
