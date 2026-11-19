// ===== DECLARATION =====
VAR_GLOBAL
    // Sensors (Factory I/O -> PLC), Coils 0-16
    iAtEntry        : BOOL;  // 0
    iLowBox         : BOOL;  // 1
    iHighBox        : BOOL;  // 2
    iAtTurnEntry    : BOOL;  // 3
    iAtLoad         : BOOL;  // 4
    iAtUnload       : BOOL;  // 5
    iAtFront        : BOOL;  // 6
    iAtRightEntry   : BOOL;  // 7
    iAtLeftEntry    : BOOL;  // 8
    iAtRightExit    : BOOL;  // 9
    iAtLeftExit     : BOOL;  // 10
    iStart          : BOOL;  // 11
    iReset          : BOOL;  // 12
    iStop           : BOOL;  // 13  NC: TRUE at rest
    iEmergencyStop  : BOOL;  // 14  NC: TRUE at rest
    iAuto           : BOOL;  // 15
    iFioRunning     : BOOL;  // 16

    // Actuators (PLC -> Factory I/O), Discrete Inputs 0-13
    oFeederConveyor : BOOL;  // 0
    oEntryConveyor  : BOOL;  // 1
    oLoad           : BOOL;  // 2
    oUnload         : BOOL;  // 3
    oTurn           : BOOL;  // 4
    oLeftConveyor   : BOOL;  // 5
    oRightConveyor  : BOOL;  // 6
    oGreenLight     : BOOL;  // 7
    oYellowLight    : BOOL;  // 8
    oRedLight       : BOOL;  // 9
    oStartLight     : BOOL;  // 10
    oResetLight     : BOOL;  // 11
    oStopLight      : BOOL;  // 12
    oEmitter        : BOOL;  // 13  spare, not assigned yet

    // Register (PLC -> Factory I/O), Input Register 0
    oCounter        : WORD;  // Input register 0 (WORD = register type, no conversion warning)
END_VAR
