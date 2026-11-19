// ===== DECLARATION =====
PROGRAM PLC_PRG
VAR
    fbModes       : FB_ModeManager;
    fbFaults      : FB_Faults;
    fbSeq         : FB_Sequence;
    fbOut         : FB_Outputs;
    fbHand        : FB_HandControl;  // HMI buttons: VIS_Hand writes fbHand.bHmi* directly
    eMode         : E_Mode;
    eState        : E_State;
    cmdSeq        : ST_Commands;   // from fbSeq (Auto)
    cmdHand       : ST_Commands;   // from fbHand (Hand)
    cmd           : ST_Commands;   // what fbOut receives
    wAlarms       : WORD;
    bFault        : BOOL;   // FB_Faults.bFaultActive (class A or B)
    bImmediateStop : BOOL;  // FB_Faults class A
    bWarning      : BOOL;   // FB_Faults class C
    nFirstFault   : INT;    // FB_Faults: first fault number, 0 = none
    bRunning      : BOOL;   // from fbModes (Start/Stop logic) - do not force
    bStopRequest  : BOOL;   // from fbModes
    bHomePosition : BOOL;   // from fbModes
    bHmiTipp      : BOOL;   // HMI: on Manual, FALSE = Hand, TRUE = Tipp
    bHmiStep      : BOOL;   // HMI Step button: same as the panel Start in Tipp
    bTippStep     : BOOL;   // from fbModes: Start/Step pressed in Tipp (one scan)
END_VAR

// ===== IMPLEMENTATION =====
fbModes(
    bStart        := FIO.iStart,
    bStop         := FIO.iStop,           // NC: TRUE = not pressed
    bAuto         := FIO.iAuto,
    bEStop        := FIO.iEmergencyStop,  // NC: TRUE = released
    bReset        := FIO.iReset,
    bFaultActive  := bFault,
    bAtLoad       := FIO.iAtLoad,
    bAtFront      := FIO.iAtFront,
    bAtTurnEntry  := FIO.iAtTurnEntry,
    eStatePrev    := eState,              // previous scan's state
    bHmiTipp      := bHmiTipp,
    bHmiStep      := bHmiStep,
    eMode         => eMode,
    bRunning      => bRunning,
    bStopRequest  => bStopRequest,
    bHomePosition => bHomePosition,
    bTippStep     => bTippStep);

fbFaults(
    eState         := eState,               // previous scan's state
    bRunning       := bRunning,
    bReset         := FIO.iReset,           // TRUE = pressed
    bEStop         := FIO.iEmergencyStop,   // NC: TRUE = released
    eMode          := eMode,
    bStepActive    := fbSeq.bStepActive,    // previous scan (fbSeq runs later)
    wAlarms        => wAlarms,
    bFaultActive   => bFault,
    bImmediateStop => bImmediateStop,
    bWarning       => bWarning,
    nFirstFault    => nFirstFault);

fbSeq(
    eMode         := eMode,                 // run mode: RUN / TIPP / HOLD / RESET (see FB_Sequence)
    bFreeze       := bFault,                // a fault freezes the sequence in its step
    bTippStep     := bTippStep,
    bRunning      := bRunning,
    bHomePosition := bHomePosition,
    bStopRequest  := bStopRequest,
    eState        => eState,
    cmd           => cmdSeq);

fbHand(
    eMode          := eMode,
    bEStop         := FIO.iEmergencyStop,   // NC: TRUE = released
    bImmediateStop := bImmediateStop,
    bPermitTurnStart := fbOut.bPermitTurnStart,  // previous scan
    bFaultActive   := bFault,               // hint only
    bRunning       := bRunning,             // hint only
    bStopRequest   := bStopRequest,         // hint only
    bBlkLoad       := fbOut.bBlkLoad,       // hint only, previous scan
    bBlkUnload     := fbOut.bBlkUnload,
    bBlkTurn       := fbOut.bBlkTurn,
    bBlkEntry      := fbOut.bBlkEntry,
    bBlkFeeder     := fbOut.bBlkFeeder,
    bTurnHeld      := fbOut.bTurnHeld,
    eState         := eState,               // hint only
    bTippReady     := fbSeq.bTippReady,
    bStepActive    := fbSeq.bStepActive,
    cmdHand        => cmdHand);

// Command source: Hand -> HMI, otherwise the sequence (Auto, Tipp; all FALSE when idle).
// Both go through the same interlocks in fbOut.
IF eMode = E_Mode.Hand THEN
    cmd := cmdHand;
ELSE
    cmd := cmdSeq;
END_IF

fbOut(
    eMode        := eMode,
    cmd          := cmd,
    bFaultActive := bFault,
    wAlarms      := wAlarms,
    bRunning     := bRunning,
    bEStop       := FIO.iEmergencyStop,   // NC: TRUE = released
    bImmediateStop := bImmediateStop,
    bWarning     := bWarning);
