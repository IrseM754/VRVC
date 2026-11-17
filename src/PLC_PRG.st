// ===== DECLARATION =====
PROGRAM PLC_PRG
VAR
    fbModes       : FB_ModeManager;
    fbFaults      : FB_Faults;
    fbSeq         : FB_Sequence;
    fbOut         : FB_Outputs;
    eMode         : E_Mode;
    eState        : E_State;
    cmd           : ST_Commands;
    wAlarms       : WORD;
    bFault        : BOOL;   // FB_Faults.bFaultActive (class A or B)
    bImmediateStop : BOOL;  // FB_Faults class A
    bWarning      : BOOL;   // FB_Faults class C
    nFirstFault   : INT;    // FB_Faults: first fault number, 0 = none
    bRunning      : BOOL;   // from fbModes (Start/Stop logic) - do not force
    bStopRequest  : BOOL;   // from fbModes
    bHomePosition : BOOL;   // from fbModes
    // TEST HOOK: manual commands for interlock tests. Used only when bManual
    // AND NOT bRunning. Becomes the Hand mode entry point in a later session.
    bManual       : BOOL;
    cmdManual     : ST_Commands;
    cmdOut        : ST_Commands;   // what fbOut actually receives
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
    eMode         => eMode,
    bRunning      => bRunning,
    bStopRequest  => bStopRequest,
    bHomePosition => bHomePosition);

fbFaults(
    eState         := eState,               // previous scan's state
    bRunning       := bRunning,
    bReset         := FIO.iReset,           // TRUE = pressed
    bEStop         := FIO.iEmergencyStop,   // NC: TRUE = released
    wAlarms        => wAlarms,
    bFaultActive   => bFault,
    bImmediateStop => bImmediateStop,
    bWarning       => bWarning,
    nFirstFault    => nFirstFault);

fbSeq(
    bEnable       := bRunning,              // a fault no longer resets to Idle ...
    bFreeze       := bFault,                // ... it freezes the sequence in its step
    bRunning      := bRunning,
    bHomePosition := bHomePosition,
    bStopRequest  := bStopRequest,
    eState        => eState,
    cmd           => cmd);

// Test hook (later: Hand mode): manual commands replace the sequence only
// when the automatic cycle is not running.
IF bManual AND NOT bRunning THEN
    cmdOut := cmdManual;
ELSE
    cmdOut := cmd;
END_IF

fbOut(
    eMode        := eMode,
    cmd          := cmdOut,
    bFaultActive := bFault,
    wAlarms      := wAlarms,
    bRunning     := bRunning,
    bEStop       := FIO.iEmergencyStop,   // NC: TRUE = released
    bImmediateStop := bImmediateStop,
    bWarning     := bWarning);
