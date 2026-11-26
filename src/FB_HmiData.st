// ===== DECLARATION =====
FUNCTION_BLOCK FB_HmiData
VAR_INPUT
    eMode        : E_Mode;
    sRunMode     : STRING(10);   // FB_Sequence
    bRunning     : BOOL;
    bStopRequest : BOOL;
    bStartAllowed : BOOL;
    bTippReady   : BOOL;
    bStepActive  : BOOL;
    bHoldMid     : BOOL;         // Auto held mid-cycle (FB_Sequence run mode HOLD)
    wAlarms      : WORD;
    wAck         : WORD;
    bEStopAlarm  : BOOL;
    nFirstFault  : INT;
    aWdET        : ARRAY[1..5] OF TIME;
    aWdPT        : ARRAY[1..5] OF TIME;
    bBlink       : BOOL;         // FB_Outputs.bBlink (the one blink generator)
    bRedBlink    : BOOL;         // FB_Faults
    bRedSteady   : BOOL;         // FB_Faults
    bWarning     : BOOL;         // FB_Faults (F09, F13)
    wAlarmsEver  : WORD;         // FB_Faults
    bRecoveryNeeded : BOOL;      // FB_ModeManager
    tCycleLast   : TIME;         // FB_Sequence: box-to-box cycle time
    tCycleMin    : TIME;
    tCycleAvg    : TIME;
    tCycleMax    : TIME;
    nCycles      : UDINT;
    aTime        : ARRAY[0..13] OF STRING(8);   // FB_Faults: time each alarm came in (0 = E-stop)
    nIn          : UINT;         // FB_Sequence: boxes in (At entry)
    nOut         : UINT;         // FB_Sequence: boxes out (exits) = nTotal
    nInCell      : INT;          // FB_Sequence: nIn - nOut
END_VAR
VAR_OUTPUT
    sMode        : STRING(10);   // Off / Hand / Auto / Tipp
    sCellState   : STRING(60);   // running / stopped / held ... in words
    sTable       : STRING(40);   // table position in words
    sReady       : STRING(30);   // 'READY - press Start' or ''
    // Alarm list: active alarms only, compacted, E-stop first, then F01..F12
    aRow         : ARRAY[1..13] OF STRING(160);
    aRowUnacked  : ARRAY[1..13] OF BOOL;   // row is an active, not acknowledged alarm
    aRowAcked    : ARRAY[1..13] OF BOOL;   // row is an active, acknowledged alarm
    nRows        : INT;
    sAlarmSummary : STRING(40);
    aWd          : ARRAY[1..5] OF STRING(80);   // watchdog lines for the diagnostics page
    aRowRed      : ARRAY[1..13] OF BOOL;   // row red: acknowledged steady, not acknowledged blinking
    aRowYellow   : ARRAY[1..13] OF BOOL;   // row is F09 or F13 (warning)
    bBannerRed   : BOOL;         // header: class A/B fault or E-stop (blinking when not acknowledged)
    bBannerYellow : BOOL;        // header: warnings (F09, F13) only
    sEverList    : STRING(80);   // faults in wAlarmsEver as text, e.g. 'F01 F09'
    sRecovery    : STRING(60);   // 'recovery needed: ...' while bRecoveryNeeded, else ''
    sCycle1      : STRING(40);   // 'Last 24.8 s   Min 24.6 s'
    sCycle2      : STRING(40);   // 'Avg 24.8 s   Max 25.1 s'
    sCycle3      : STRING(40);   // '2.4 boxes/min   n = 10'
    sBoxBalance  : STRING(40);   // 'In cell 1   (in 12 / out 11)'
    sWarning     : STRING(40);   // 'Warning: exit lane' / 'Warning: box count' / both
END_VAR
VAR
    i, n         : INT;
    wMask        : WORD;
    sPre, sPost  : STRING(20);
    nPerMin10    : UDINT;        // boxes per minute x 10, from the average
END_VAR
VAR CONSTANT
    ALARM_CODE : ARRAY[0..13] OF STRING(8) := [
        'E-stop', 'F01', 'F02', 'F03', 'F04', 'F05', 'F06', 'F07', 'F08', 'F09', 'F10', 'F11', 'F12', 'F13'];
    ALARM_TEXT : ARRAY[0..13] OF STRING(110) := [
        'Emergency stop pressed. Release it, check the cell, press Reset.',
        'Box did not reach the turntable. Check the entry conveyor, free the box, press Reset.',
        'Box did not load. Free the box at the turntable entry, press Reset.',
        'Table did not reach the unload position. Check the table, press Reset.',
        'Table did not return to load position. Check the table, press Reset.',
        'Box did not leave the table. Check the lane, free the box, press Reset.',
        'Box went to the wrong side. Press Reset; remove the box from the lane by hand.',
        'Height sensors disagree. Remove the box, check the sensors, press Reset.',
        'Table not empty while a box comes in. Clear the table in Hand, press Reset.',
        'Exit lane blocked. Clear the lane, press Reset.',
        'Table reports both positions. Check the position sensors, press Reset.',
        'Connection to the simulation lost. Start or reconnect Factory I/O, press Reset.',
        'Box arrived without a height measurement. Remove it in Hand, press Reset.',
        'Box count: a box entered but did not reach an exit. Check the lanes and the table, press Reset.'];
    WD_NAME : ARRAY[1..5] OF STRING(30) := [
        'F01 box to turntable', 'F02 load', 'F03 turn to unload', 'F04 return to load', 'F05 unload'];
END_VAR

// ===== IMPLEMENTATION =====
// Display data only: words for the HMI pages. No influence on the control.

CASE eMode OF
    E_Mode.Off:  sMode := 'Off';
    E_Mode.Hand: sMode := 'Hand';
    E_Mode.Auto: sMode := 'Auto';
    E_Mode.Tipp: sMode := 'Tipp';
END_CASE

IF eMode = E_Mode.Off THEN
    sCellState := 'Stopped - E-stop';
ELSIF eMode = E_Mode.Auto AND bRunning AND bStopRequest THEN
    sCellState := 'Stopping - finishing the box';
ELSIF eMode = E_Mode.Auto AND bRunning THEN
    sCellState := 'Running';
ELSIF eMode = E_Mode.Auto AND bRecoveryNeeded THEN
    sCellState := 'Stopped - recovery needed';
ELSIF eMode = E_Mode.Auto AND bHoldMid THEN
    sCellState := 'Held mid-cycle - Start continues';
ELSIF eMode = E_Mode.Auto AND bStartAllowed THEN
    sCellState := 'Stopped - ready, press Start';
ELSIF eMode = E_Mode.Auto THEN
    sCellState := 'Stopped - not ready';
ELSIF eMode = E_Mode.Tipp AND bRecoveryNeeded THEN
    sCellState := 'Tipp - recovery needed';
ELSIF eMode = E_Mode.Tipp AND bTippReady THEN
    sCellState := 'Tipp - step done, press Start';
ELSIF eMode = E_Mode.Tipp AND bStepActive THEN
    sCellState := 'Tipp - step running';
ELSIF eMode = E_Mode.Tipp THEN
    sCellState := 'Tipp - stopped';
ELSE
    sCellState := 'Hand';
END_IF

IF (eMode = E_Mode.Auto AND bStartAllowed) OR (eMode = E_Mode.Tipp AND bTippReady) THEN
    sReady := 'READY - press Start';
ELSE
    sReady := '';
END_IF

IF FIO.iAtLoad AND FIO.iAtUnload THEN
    sTable := 'Table: both positions (!)';
ELSIF FIO.iAtLoad AND NOT FIO.oTurn THEN
    sTable := 'Table: at load';
ELSIF FIO.iAtUnload THEN
    sTable := 'Table: at unload';
ELSIF FIO.oTurn THEN
    sTable := 'Table: turning to unload';
ELSE
    sTable := 'Table: returning to load';
END_IF
IF FIO.iAtFront THEN
    sTable := CONCAT(sTable, ', box on table');
END_IF

IF bRecoveryNeeded THEN
    sRecovery := 'recovery needed: clear the cell, then Start from home';
ELSE
    sRecovery := '';
END_IF

// Alarm list
FOR i := 1 TO 13 DO
    aRow[i]        := '';
    aRowUnacked[i] := FALSE;
    aRowAcked[i]   := FALSE;
    aRowYellow[i]  := FALSE;
END_FOR
n := 0;
IF bEStopAlarm THEN
    n := n + 1;
    aRow[n] := CONCAT(CONCAT(CONCAT('       ', ALARM_CODE[0]), CONCAT('   ', aTime[0])), CONCAT('   ', ALARM_TEXT[0]));
    aRowUnacked[n] := TRUE;
END_IF
FOR i := 1 TO 13 DO
    wMask := SHL(WORD#1, i - 1);
    IF (wAlarms AND wMask) <> 0 AND n < 13 THEN
        n := n + 1;
        IF i = nFirstFault THEN
            sPre := 'FIRST  ';
        ELSE
            sPre := '       ';
        END_IF
        IF (wAck AND wMask) <> 0 THEN
            sPost := '   [acknowledged]';
            aRowAcked[n] := TRUE;
        ELSE
            sPost := '';
            aRowUnacked[n] := TRUE;
        END_IF
        aRow[n] := CONCAT(CONCAT(CONCAT(CONCAT(CONCAT(CONCAT(sPre, ALARM_CODE[i]), '   '), aTime[i]), '   '), ALARM_TEXT[i]), sPost);
        aRowYellow[n] := i = 9 OR i = 13;
    END_IF
END_FOR
FOR i := 1 TO 13 DO
    aRowRed[i] := NOT aRowYellow[i] AND (aRowAcked[i] OR (aRowUnacked[i] AND bBlink));
    IF aRowYellow[i] AND aRowUnacked[i] AND NOT bBlink THEN
        aRowYellow[i] := FALSE;    // F09 not acknowledged: yellow blinking
    END_IF
END_FOR
bBannerRed    := bRedSteady OR (bRedBlink AND bBlink);
bBannerYellow := bWarning AND NOT bRedBlink AND NOT bRedSteady;
sEverList := '';
FOR i := 1 TO 13 DO
    IF (wAlarmsEver AND SHL(WORD#1, i - 1)) <> 0 THEN
        sEverList := CONCAT(CONCAT(sEverList, ALARM_CODE[i]), ' ');
    END_IF
END_FOR
IF sEverList = '' THEN
    sEverList := 'none';
END_IF
nRows := n;
IF n = 0 THEN
    sAlarmSummary := 'No active alarms';
ELSE
    sAlarmSummary := CONCAT(INT_TO_STRING(n), ' active alarm(s)');
END_IF

// Warning banner text (class C: F09, F13)
IF wAlarms.8 AND wAlarms.12 THEN
    sWarning := 'Warning: exit lane, box count';
ELSIF wAlarms.12 THEN
    sWarning := 'Warning: box count';
ELSE
    sWarning := 'Warning: exit lane';
END_IF

// Box balance (decision D4): in at At entry, out at the exits
sBoxBalance := CONCAT(CONCAT(CONCAT('In cell ', INT_TO_STRING(nInCell)), CONCAT('   (in ', UINT_TO_STRING(nIn))),
                      CONCAT(CONCAT(' / out ', UINT_TO_STRING(nOut)), ')'));

// Watchdog lines: name, elapsed / limit in 0.1 s
FOR i := 1 TO 5 DO
    aWd[i] := CONCAT(CONCAT(CONCAT(CONCAT(WD_NAME[i], ':  '),
              REAL_TO_STRING(TIME_TO_REAL(aWdET[i]) / 1000.0)), ' s  of  '),
              CONCAT(REAL_TO_STRING(TIME_TO_REAL(aWdPT[i]) / 1000.0), ' s'));
END_FOR

// Cycle time, box to box (FB_Sequence), 0.1 s resolution
sCycle1 := CONCAT(CONCAT('Last ', TimeStr(tCycleLast)), CONCAT('   Min ', TimeStr(tCycleMin)));
sCycle2 := CONCAT(CONCAT('Avg ', TimeStr(tCycleAvg)), CONCAT('   Max ', TimeStr(tCycleMax)));
IF tCycleAvg > T#0S THEN
    nPerMin10 := 600000 / TIME_TO_UDINT(tCycleAvg);
ELSE
    nPerMin10 := 0;
END_IF
sCycle3 := CONCAT(CONCAT(CONCAT(UDINT_TO_STRING(nPerMin10 / 10), '.'), UDINT_TO_STRING(nPerMin10 MOD 10)),
                  CONCAT(' boxes/min   n = ', UDINT_TO_STRING(nCycles)));

// ===== METHOD TimeStr =====
METHOD TimeStr : STRING(12)
VAR_INPUT
    t : TIME;
END_VAR
VAR
    nTenths : UDINT;
END_VAR
// ===== METHOD IMPLEMENTATION =====
// TIME -> '24.8 s' (rounded to 0.1 s)
nTenths := (TIME_TO_UDINT(t) + 50) / 100;
TimeStr := CONCAT(CONCAT(CONCAT(UDINT_TO_STRING(nTenths / 10), '.'), UDINT_TO_STRING(nTenths MOD 10)), ' s');
