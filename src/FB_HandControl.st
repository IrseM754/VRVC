// ===== DECLARATION =====
FUNCTION_BLOCK FB_HandControl
VAR_INPUT
    eMode          : E_Mode;    // FB_ModeManager.eMode (this scan)
    bEStop         : BOOL;      // NC: TRUE = released, FALSE = pressed
    bImmediateStop : BOOL;      // FB_Faults class A (actuators gated in FB_Outputs)
    bPermitTurnStart : BOOL;    // FB_Outputs.bPermitTurnStart, previous scan
    // For the operator hint only (no effect on commands)
    bFaultActive   : BOOL;      // FB_Faults class A or B
    bRunning       : BOOL;      // FB_ModeManager
    bStopRequest   : BOOL;      // FB_ModeManager
    bBlkLoad, bBlkUnload, bBlkTurn, bBlkEntry, bBlkFeeder : BOOL;  // fbOut, previous scan
    bTurnHeld      : BOOL;      // fbOut, previous scan
    eState         : E_State;   // FB_Sequence (hint only)
    bTippReady     : BOOL;      // FB_Sequence (hint only)
    bStepActive    : BOOL;      // FB_Sequence (hint only)
    bRecoveryNeeded : BOOL;     // FB_ModeManager (hint only)
    bHomePosition  : BOOL;      // FB_ModeManager (hint only)
    bTableSuspect  : BOOL;      // FB_ModeManager: table may hold an unseen box (Home refused, hint)
    // HMI buttons - written by VIS_Manual directly (PLC_PRG.fbHand.bHmi*), not
    // connected in the call. Cleared here whenever Hand is not active.
    bHmiFeeder     : BOOL;      // hold-to-run
    bHmiEntry      : BOOL;      // hold-to-run
    bHmiLoad       : BOOL;      // hold-to-run (at unload: toward LEFT lane)
    bHmiUnload     : BOOL;      // hold-to-run (at unload: toward RIGHT lane)
    bHmiLeftConv   : BOOL;      // hold-to-run, left exit belt
    bHmiRightConv  : BOOL;      // hold-to-run, right exit belt
    bHmiTurn       : BOOL;      // tap: rising edge toggles the Turn request
    bHmiHome       : BOOL;      // tap: Home (Grundstellungsfahrt) - table back to load if empty
END_VAR
VAR_OUTPUT
    cmdHand        : ST_Commands;
    bTurnReq       : BOOL;      // Turn request (toggle state)
    bTurnRejected  : BOOL;      // last switch-ON press was rejected (no Turn start permit)
    bLastTall      : BOOL;      // last box through the height curtain was tall (-> LEFT)
    bLastMeasured  : BOOL;      // a box has passed the curtain since power-up
    sHint          : STRING(100);  // one-line operator hint for VIS_Manual
    sHomeMsg       : STRING(100);  // result of the last Home press (accepted / reason refused)
    bHomeRejected  : BOOL;         // last Home press was refused
    sRollerInfo    : STRING(100);  // Hand: why the rollers are blocked by the table position, '' = known
    bRollerPosUnknown : BOOL;      // Hand: table position unknown (between positions or F10)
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
    bHandActivePrev : BOOL;     // bHandActive of the previous scan (entry edge)
    rtHome         : R_TRIG;
    // Hold limit: each hold-to-run button drops after T_HAND_MAX of continuous holding
    tonHoldFeeder, tonHoldEntry, tonHoldLoad, tonHoldUnload, tonHoldLeft, tonHoldRight : TON;
    bFeeder, bEntry, bLoad, bUnload, bLeftConv, bRightConv : BOOL;   // button AND limit not reached
END_VAR
VAR_OUTPUT
    bHoldExpired   : BOOL;      // a held button reached T_HAND_MAX (release and press again)
END_VAR
VAR CONSTANT
    T_HAND_MAX     : TIME := T#20S;
END_VAR

// ===== IMPLEMENTATION =====
// Hand mode command source. FB_Outputs applies all interlocks to cmdHand exactly
// as to the sequence commands. This block adds the Turn toggle rule, the
// hand-over couplings and the operator hint.
// Runs after fbModes / fbFaults and before fbOut: FIO.o* are last scan's outputs.

bHandActive  := eMode = E_Mode.Hand AND bEStop;
bAtLoadPos   := FIO.iAtLoad AND NOT FIO.oTurn;
bAtUnloadPos := FIO.iAtUnload AND FIO.oTurn;

// Turn start permit: FB_Outputs.bPermitTurnStart of the previous scan (the only
// copy of the rule). A press in the same scan as a roller starts can be accepted;
// FB_Outputs then blocks the Turn and the withdrawal below drops the request
// one scan later, so the table never starts by itself.

// Home button edge (before the HMI buttons are cleared outside Hand)
rtHome(CLK := bHmiHome);

// Entering Hand never moves anything: the Turn request starts from the actual
// Turn output, so an empty table at unload does not swing back by itself. The
// operator returns it with Turn or Home.
IF bHandActive AND NOT bHandActivePrev THEN
    bTurnReq      := FIO.oTurn;
    bTurnReqPrev  := bTurnReq;
    bTurnRejected := FALSE;
    sHomeMsg      := '';
    bHomeRejected := FALSE;
END_IF
bHandActivePrev := bHandActive;

IF NOT bHandActive THEN
    // Leave nothing behind: commands, Turn request and every HMI button
    bHmiFeeder    := FALSE;
    bHmiEntry     := FALSE;
    bHmiLoad      := FALSE;
    bHmiUnload    := FALSE;
    bHmiLeftConv  := FALSE;
    bHmiRightConv := FALSE;
    bHmiTurn      := FALSE;
    bHmiHome      := FALSE;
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
        ELSIF bPermitTurnStart THEN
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

// Home (Grundstellungsfahrt): in Hand, table not at the load position AND empty
// (no box on the table, both lane entries clear, nothing at the turntable entry):
// switch the Turn request off so the table returns. Otherwise refused with a reason.
IF rtHome.Q THEN
    bHomeRejected := TRUE;
    IF NOT bHandActive THEN
        sHomeMsg := 'Home refused: only in Hand (selector Manual, Hand/Tipp off, E-stop released)';
    ELSIF bTableSuspect AND NOT (FIO.iAtUnload AND FIO.oTurn) THEN
        sHomeMsg := 'Home refused: table may hold a box - tap Turn, run Unload 3 s, then Home';
    ELSIF bTableSuspect THEN
        sHomeMsg := 'Home refused: table may hold a box - run Unload (or Load) 3 s first';
    ELSIF FIO.iAtLoad AND NOT FIO.oTurn THEN
        sHomeMsg := 'Home: table is already at the load position';
    ELSIF FIO.iAtFront THEN
        sHomeMsg := 'Home refused: box on the table - unload it first (Load / Unload)';
    ELSIF FIO.iAtLeftEntry OR FIO.iAtRightEntry THEN
        sHomeMsg := 'Home refused: box on a lane entry - run the exit belt to clear it';
    ELSIF FIO.iAtTurnEntry THEN
        sHomeMsg := 'Home refused: box at the turntable entry - remove it';
    ELSE
        bTurnReq      := FALSE;
        bTurnRejected := FALSE;
        bHomeRejected := FALSE;
        sHomeMsg      := 'Home: table returning to the load position';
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
// Hold limit: a button held longer than T_HAND_MAX stops commanding until it is
// released (TON resets) and pressed again. Also limits the damage when the HMI
// client disappears while a button is held.
tonHoldFeeder(IN := bHmiFeeder    AND bHandActive, PT := T_HAND_MAX);
tonHoldEntry (IN := bHmiEntry     AND bHandActive, PT := T_HAND_MAX);
tonHoldLoad  (IN := bHmiLoad      AND bHandActive, PT := T_HAND_MAX);
tonHoldUnload(IN := bHmiUnload    AND bHandActive, PT := T_HAND_MAX);
tonHoldLeft  (IN := bHmiLeftConv  AND bHandActive, PT := T_HAND_MAX);
tonHoldRight (IN := bHmiRightConv AND bHandActive, PT := T_HAND_MAX);
bFeeder    := bHmiFeeder    AND NOT tonHoldFeeder.Q;
bEntry     := bHmiEntry     AND NOT tonHoldEntry.Q;
bLoad      := bHmiLoad      AND NOT tonHoldLoad.Q;
bUnload    := bHmiUnload    AND NOT tonHoldUnload.Q;
bLeftConv  := bHmiLeftConv  AND NOT tonHoldLeft.Q;
bRightConv := bHmiRightConv AND NOT tonHoldRight.Q;
bHoldExpired := tonHoldFeeder.Q OR tonHoldEntry.Q OR tonHoldLoad.Q
                OR tonHoldUnload.Q OR tonHoldLeft.Q OR tonHoldRight.Q;

ftAtEntry(CLK := FIO.iAtEntry);
IF NOT bHmiFeeder OR NOT bHandActive THEN
    bFeedDone := FALSE;
ELSIF ftAtEntry.Q AND FIO.oFeederConveyor THEN
    bFeedDone := TRUE;
END_IF
cmdHand.bFeeder    := bFeeder AND NOT bFeedDone AND bHandActive;
cmdHand.bEntry     := (bEntry
                       OR (bFeeder AND NOT bFeedDone AND FIO.iAtEntry)
                       OR (bLoad AND bAtLoadPos AND NOT FIO.iAtFront))
                      AND bHandActive;
cmdHand.bLoad      := bLoad   AND bHandActive;
cmdHand.bUnload    := bUnload AND bHandActive;
cmdHand.bLeftConv  := (bLeftConv  OR (bLoad   AND bAtUnloadPos)) AND bHandActive;
cmdHand.bRightConv := (bRightConv OR (bUnload AND bAtUnloadPos)) AND bHandActive;
cmdHand.bTurn      := bTurnReq AND bHandActive;

// Rollers need a known table position (FB_Outputs: at load, or at unload with Turn on)
IF eMode = E_Mode.Hand AND FIO.iAtLoad AND FIO.iAtUnload THEN
    sRollerInfo := 'Rollers blocked: table reports both positions (F10) - check the position sensors';
ELSIF eMode = E_Mode.Hand AND NOT bAtLoadPos AND NOT bAtUnloadPos THEN
    sRollerInfo := 'Rollers blocked: table position unknown (between positions) - use Turn or Home';
ELSE
    sRollerInfo := '';
END_IF
bRollerPosUnknown := sRollerInfo <> '';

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
ELSIF eMode = E_Mode.Tipp AND bFaultActive THEN
    sHint := 'Tipp: fault active - remove cause, press Reset (nothing moves)';
ELSIF eMode = E_Mode.Tipp AND bRecoveryNeeded AND NOT bHomePosition THEN
    sHint := 'Tipp: recovery needed - clear the cell in Hand (Home), then Step';
ELSIF eMode = E_Mode.Tipp AND bRecoveryNeeded THEN
    sHint := 'Tipp: recovery needed - cell at home, press Step for a fresh cycle';
ELSIF eMode = E_Mode.Tipp AND eState = E_State.Idle AND NOT bTippReady THEN
    sHint := 'Tipp: cell not at home - clear it in Hand first';
ELSIF eMode = E_Mode.Tipp AND bTippReady THEN
    sHint := 'Tipp: step done - press Start or Step for the next step';
ELSIF eMode = E_Mode.Tipp AND bStepActive THEN
    sHint := 'Tipp: step running - wait for the pause';
ELSIF eMode = E_Mode.Tipp THEN
    sHint := 'Tipp';
ELSIF eMode = E_Mode.Auto AND bFaultActive AND NOT bRunning AND bRecoveryNeeded THEN
    sHint := 'Fault: remove the cause, press Reset (nothing moves)';
ELSIF eMode = E_Mode.Auto AND bRecoveryNeeded AND NOT bHomePosition THEN
    sHint := 'Recovery needed: clear the cell in Hand (Home button), then Start from home';
ELSIF eMode = E_Mode.Auto AND bRecoveryNeeded THEN
    sHint := 'Recovery needed: cell at home - press Start for a fresh cycle';
ELSIF eMode = E_Mode.Auto AND NOT bRunning AND eState <> E_State.Idle AND bFaultActive THEN
    sHint := 'Auto held mid-cycle, fault active - remove cause, press Reset';
ELSIF eMode = E_Mode.Auto AND NOT bRunning AND eState <> E_State.Idle THEN
    sHint := 'Auto held mid-cycle (from Tipp) - press Start to resume';
ELSIF eMode = E_Mode.Auto AND bRunning AND bStopRequest THEN
    sHint := 'Auto: finishing the current box, then stop';
ELSIF eMode = E_Mode.Auto AND bRunning THEN
    sHint := 'Auto running';
ELSIF eMode = E_Mode.Auto AND bFaultActive THEN
    sHint := 'Start refused: fault active - remove cause, press Reset';
ELSIF eMode = E_Mode.Auto AND bTableSuspect THEN
    sHint := 'Start refused: table may hold a box - in Hand: Turn, Unload 3 s, Home';
ELSIF eMode = E_Mode.Auto AND NOT (FIO.iAtLoad AND NOT FIO.oTurn) THEN
    sHint := 'Start refused: table not at load (Manual, tap Turn OFF)';
ELSIF eMode = E_Mode.Auto AND FIO.iAtFront THEN
    sHint := 'Start refused: box on the table - clear it in Hand';
ELSIF eMode = E_Mode.Auto AND FIO.iAtTurnEntry THEN
    sHint := 'Start refused: box at turntable entry - clear it in Hand';
ELSIF eMode = E_Mode.Auto THEN
    sHint := 'Auto ready - press Start';
ELSIF eMode = E_Mode.Hand THEN
    IF bHoldExpired THEN
        sHint := 'Button held longer than 20 s - release it and press again';
    ELSIF bFeedDone THEN
        sHint := 'One box fed - release Feeder, then use Entry (press again for the next box)';
    ELSIF bTurnRejected THEN
        sHint := 'Turn refused: roller running or box on turntable/lane entry';
    ELSIF bTableSuspect THEN
        sHint := 'Table may hold a box (cycle stopped mid-transfer): Turn, run Unload 3 s, Home';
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
