// ===== DECLARATION =====
PROGRAM PLC_PRG
VAR
    fbModes       : FB_ModeManager;
    fbFaults      : FB_Faults;
    fbSeq         : FB_Sequence;
    fbOut         : FB_Outputs;
    fbHand        : FB_HandControl;  // HMI buttons: VIS_Manual writes fbHand.bHmi* directly
    fbHmi         : FB_HmiData;      // display data (words) for the HMI pages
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
    bHmiResetCounters : BOOL;   // HMI button: clear the box counters
    bHmiReset     : BOOL;   // HMI Reset button (alarm page): same as the panel Reset
    bResetIn      : BOOL;   // panel Reset OR HMI Reset
    bRecoveryNeeded : BOOL; // from fbModes: a stopping fault ended the cycle, fresh start from home only
    bFreshStart   : BOOL;   // from fbModes: one-scan pulse, sequence restarts from Idle
END_VAR

// ===== IMPLEMENTATION =====
bResetIn := FIO.iReset OR bHmiReset;

fbModes(
    bStart        := FIO.iStart,
    bStop         := FIO.iStop,           // NC: TRUE = not pressed
    bAuto         := FIO.iAuto,
    bEStop        := FIO.iEmergencyStop,  // NC: TRUE = released
    bFaultActive  := bFault,
    bAtLoad       := FIO.iAtLoad,
    bAtFront      := FIO.iAtFront,
    bAtTurnEntry  := FIO.iAtTurnEntry,
    eStatePrev    := eState,              // previous scan's state
    bHmiTipp      := bHmiTipp,
    bHmiStep      := bHmiStep,
    bStopFault    := fbFaults.bStopFault,  // previous scan (fbFaults runs later)
    bAtUnload     := FIO.iAtUnload,
    bTurnOut      := FIO.oTurn,           // previous scan's outputs
    bRollerOut    := FIO.oLoad OR FIO.oUnload,
    bStepDone     := fbSeq.bTippReady,    // previous scan (fbSeq runs later)
    eMode         => eMode,
    bRunning      => bRunning,
    bStopRequest  => bStopRequest,
    bHomePosition => bHomePosition,
    bTippStep     => bTippStep,
    bRecoveryNeeded => bRecoveryNeeded,
    bFreshStart   => bFreshStart);

fbFaults(
    eState         := eState,               // previous scan's state
    bRunning       := bRunning,
    bReset         := bResetIn,             // panel or HMI Reset, TRUE = pressed
    bEStop         := FIO.iEmergencyStop,   // NC: TRUE = released
    eMode          := eMode,
    bStepActive    := fbSeq.bStepActive,    // previous scan (fbSeq runs later)
    bCycleCleared  := fbSeq.bCycleCleared,  // previous scan
    bCountMismatch := fbSeq.bCountMismatch, // previous scan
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
    bResetCounters := bHmiResetCounters,
    bRecoveryNeeded := bRecoveryNeeded,
    bFreshStart   := bFreshStart,
    bCountResync  := fbFaults.bCountResync, // this scan (fbFaults ran before)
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
    bRecoveryNeeded := bRecoveryNeeded,     // hint only
    bHomePosition  := bHomePosition,        // hint only
    bTableSuspect  := fbModes.bTableSuspect, // hint and Home refusal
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
    bWarning     := bWarning,
    bStartAllowed := fbModes.bStartAllowed,
    bTippReady   := fbSeq.bTippReady,
    bStepActive  := fbSeq.bStepActive,
    bStopRequest := bStopRequest,
    bRedBlink    := fbFaults.bRedBlink,
    bRedSteady   := fbFaults.bRedSteady,
    bResetUseful := fbFaults.bResetUseful,
    nCounter     := fbSeq.nTotal);

// Display data for the HMI (words, alarm list, watchdog lines)
fbHmi(
    eMode         := eMode,
    sRunMode      := fbSeq.sRunMode,
    bRunning      := bRunning,
    bStopRequest  := bStopRequest,
    bStartAllowed := fbModes.bStartAllowed,
    bTippReady    := fbSeq.bTippReady,
    bStepActive   := fbSeq.bStepActive,
    bHoldMid      := fbSeq.sRunMode = 'HOLD',
    wAlarms       := wAlarms,
    wAck          := fbFaults.wAck,
    bEStopAlarm   := fbFaults.bEStopAlarm,
    nFirstFault   := nFirstFault,
    aWdET         := fbFaults.aWdET,
    aWdPT         := fbFaults.aWdPT,
    bBlink        := fbOut.bBlink,
    bRedBlink     := fbFaults.bRedBlink,
    bRedSteady    := fbFaults.bRedSteady,
    bWarning      := bWarning,
    wAlarmsEver   := fbFaults.wAlarmsEver,
    bRecoveryNeeded := bRecoveryNeeded,
    tCycleLast    := fbSeq.tCycleLast,
    tCycleMin     := fbSeq.tCycleMin,
    tCycleAvg     := fbSeq.tCycleAvg,
    tCycleMax     := fbSeq.tCycleMax,
    nCycles       := fbSeq.nCycles,
    aTime         := fbFaults.aTime,
    nIn           := fbSeq.nIn,
    nOut          := fbSeq.nTotal,
    nInCell       := fbSeq.nInCell);
