// ===== DECLARATION =====
FUNCTION_BLOCK FB_Faults
VAR_INPUT
    eState         : E_State;   // PLC_PRG.eState (previous scan: fbSeq runs after this block)
    bRunning       : BOOL;      // FB_ModeManager.bRunning
    bReset         : BOOL;      // FIO.iReset: TRUE = pressed
    bEStop         : BOOL;      // FIO.iEmergencyStop: NC, TRUE = released
    eMode          : E_Mode;    // FB_ModeManager.eMode (this scan)
    bStepActive    : BOOL;      // FB_Sequence.bStepActive (previous scan): F01..F05 time only while TRUE
    bClearEver     : BOOL;      // HMI/watch: TRUE clears wAlarmsEver and the max values (self-resets)
    bCycleCleared  : BOOL;      // FB_Sequence.bCycleCleared (previous scan): cycle data cleared (ClearCycle)
END_VAR
VAR_OUTPUT
    wAlarms        : WORD;      // latched, bit n-1 = Fn
    bFaultActive   : BOOL;      // class A or B, or E-stop alarm
    bStopFault     : BOOL;      // class A or B latched (E-stop alarm not included): ends the cycle
    bImmediateStop : BOOL;      // class A: all actuator outputs off
    bWarning       : BOOL;      // class C
    nFirstFault    : INT;       // number of the first fault that latched, 0 = none (E-stop not counted)
    wAck           : WORD;      // acknowledged, bit n-1 = Fn (only F07..F12 can be acknowledged)
    bEStopAlarm    : BOOL;      // E-stop alarm: set while pressed, cleared by Reset once released
    bRedBlink      : BOOL;      // class A/B fault not acknowledged, or E-stop alarm
    bRedSteady     : BOOL;      // class A/B faults present, all acknowledged
    bResetUseful   : BOOL;      // a Reset press would change something
    wCause         : WORD;      // cause present now, bits of F07..F12
    wAlarmsEver    : WORD;      // latched "ever tripped" copy of wAlarms (E-stop not included)
    aWdET          : ARRAY[1..5] OF TIME;   // F01..F05 elapsed time
    aWdPT          : ARRAY[1..5] OF TIME;   // F01..F05 limit
END_VAR
VAR
    // Diagnostics (watch window)
    // Longest time each watchdog ran without tripping
    tMaxF01, tMaxF02, tMaxF03, tMaxF04, tMaxF05 : TIME;
    tMaxF07        : TIME;      // longest iHighBox-without-iLowBox (= measured sensor skew)
    tMaxF09        : TIME;      // longest an exit sensor stayed TRUE
    tHighPulse     : TIME;      // length of the last iHighBox pulse
    tMinHighPulse  : TIME;      // shortest iHighBox pulse seen (cleared by bClearEver)

    bFrozen        : BOOL;      // bFaultActive from the previous scan
    rtReset        : R_TRIG;
    bResetOk       : BOOL;
    wNew           : WORD;
    wMask          : WORD;
    i              : INT;

    tonF01, tonF02, tonF03, tonF04, tonF05 : TON;
    tonF07         : TON;
    tonF09L, tonF09R : TON;
    tonHigh        : TON;       // measures the iHighBox pulse length
    ftHigh         : F_TRIG;

    bTallF06       : BOOL;      // F06: own height record (independent of fbSeq.bTall), cleared in Idle / ClearCycle
    rtLeftEntry    : R_TRIG;
    rtRightEntry   : R_TRIG;

    bLowSeen       : BOOL;      // F12: iLowBox seen since the sequence entered Release (cleared in Idle / ClearCycle)
    rtTurnEntry    : R_TRIG;

    // Present conditions (for "Reset only if condition FALSE now")
    bCondF07, bCondF08, bCondF09, bCondF10, bCondF11, bCondF12 : BOOL;
END_VAR
VAR CONSTANT
    // ---- All timeouts in one place --------------------------------------
    // Measured 16.11.2026, 11 boxes at 1x (max without tripping) -> ~2x
    T_F01          : TIME := T#25S;    // box doesn't reach the turntable   (max 12.28 s)
    T_F02          : TIME := T#7S;     // box doesn't load                  (max 3.38 s)
    T_F03          : TIME := T#5S;     // table doesn't turn                (max 2.38 s)
    T_F04          : TIME := T#5S;     // table doesn't return              (max 2.38 s)
    T_F05          : TIME := T#7S;     // box doesn't unload, whole step roller on (max 3.62 s, 17.11.2026)
    T_F07          : TIME := T#200MS;  // height sensors implausible (skew 0 ms, High pulse >= 0.775 s)
    T_F09          : TIME := T#4S;     // exit blocked                      (max 1.96 s)
    T_MEAS         : TIME := T#1H;     // PT for pure measuring timers

    // ---- Class masks (bit n-1 = Fn) -------------------------------------
    MASK_A         : WORD := 16#0600;  // F10, F11: immediate stop
    MASK_B         : WORD := 16#08FF;  // F01..F08, F12: sequence frozen
    MASK_C         : WORD := 16#0100;  // F09: warning
    MASK_RETRY     : WORD := 16#003F;  // F01..F06: Reset always clears (the cycle does not continue)
    MASK_ACK       : WORD := 16#0FC0;  // F07..F12: acknowledge / clear when the cause is gone
END_VAR

// ===== IMPLEMENTATION =====
// Classes:  A immediate (F10, F11) -> bImmediateStop -> FB_Outputs gates all actuators
//           B sequence stop (F01..F08, F12) -> fbSeq.bFreeze (state kept, commands off)
//           C warning (F09) -> nothing stops
// Every fault latches. Each scan: reset first, set second.
// Reset press (rising edge, E-stop released) only clears or acknowledges alarms;
// it never moves anything (Session 11: no retry, the sequence stays in HOLD and
// needs a fresh start from home, see FB_ModeManager bRecoveryNeeded):
//   F01..F06  cleared
//   F07..F12  cause gone -> cleared (acknowledged or not); cause present and not
//             acknowledged -> acknowledged (wAck), the fault stays and still stops.
//             An acknowledged fault whose cause disappears later needs another press.
//   E-stop alarm cleared (it is set again at once while the E-stop is pressed).
// Watchdogs (F01..F05) run only while the sequence step is really active (bStepActive):
// not while frozen, paused in Tipp or held in Auto.
// FIO.o* are read here as the values FB_Outputs wrote in the previous scan.

bFrozen := bFaultActive;

// ---- Present conditions ----------------------------------------------------
bCondF07 := FIO.iHighBox AND NOT FIO.iLowBox;
bCondF08 := FIO.iAtFront AND (eState = E_State.Release OR eState = E_State.FeedToTurntable);
bCondF09 := FIO.iAtLeftExit OR FIO.iAtRightExit;
bCondF10 := FIO.iAtLoad AND FIO.iAtUnload;
bCondF11 := NOT FIO.iFioRunning AND (bRunning OR eMode = E_Mode.Hand OR eMode = E_Mode.Tipp);
bCondF12 := FIO.iAtTurnEntry;    // F12 may be reset only when the box has been removed
wCause := 0;
wCause.6  := bCondF07;
wCause.7  := bCondF08;
wCause.8  := bCondF09;
wCause.9  := bCondF10;
wCause.10 := bCondF11;
wCause.11 := bCondF12;

// ---- 1) Reset ---------------------------------------------------------------
rtReset(CLK := bReset);
bResetOk := rtReset.Q AND bEStop;
IF bResetOk THEN
    wAlarms := wAlarms AND NOT MASK_RETRY;                    // F01..F06: retry
    wAck    := wAck    AND NOT MASK_RETRY;
    FOR i := 6 TO 11 DO                                       // F07..F12
        wMask := SHL(WORD#1, i);
        IF (wAlarms AND wMask) <> 0 THEN
            IF (wCause AND wMask) = 0 THEN
                wAlarms := wAlarms AND NOT wMask;             // cause gone: clear
                wAck    := wAck    AND NOT wMask;
            ELSIF (wAck AND wMask) = 0 THEN
                wAck    := wAck OR wMask;                     // cause present: acknowledge
            END_IF
        END_IF
    END_FOR
    bEStopAlarm := FALSE;                                     // bResetOk implies E-stop released
END_IF
// E-stop alarm: set while pressed
IF NOT bEStop THEN
    bEStopAlarm := TRUE;
END_IF

// ---- 2) Detection -----------------------------------------------------------
wNew := 0;

// F01 box doesn't reach the turntable (waiting in Release is not timed)
tonF01(IN := eState = E_State.FeedToTurntable AND NOT FIO.iAtTurnEntry AND NOT bFrozen AND bStepActive,
       PT := T_F01);
IF tonF01.Q THEN wNew.0 := TRUE; ELSIF tonF01.IN THEN tMaxF01 := MAX(tMaxF01, tonF01.ET); END_IF

// F02 box doesn't load (also a pallet tail left on iAtTurnEntry)
tonF02(IN := eState = E_State.Load AND NOT (FIO.iAtFront AND NOT FIO.iAtTurnEntry) AND NOT bFrozen AND bStepActive,
       PT := T_F02);
IF tonF02.Q THEN wNew.1 := TRUE; ELSIF tonF02.IN THEN tMaxF02 := MAX(tMaxF02, tonF02.ET); END_IF

// F03 table doesn't turn (waiting at unload for a lane to clear is not timed)
tonF03(IN := eState = E_State.Turn AND FIO.oTurn AND NOT FIO.iAtUnload AND NOT bFrozen AND bStepActive,
       PT := T_F03);
IF tonF03.Q THEN wNew.2 := TRUE; ELSIF tonF03.IN THEN tMaxF03 := MAX(tMaxF03, tonF03.ET); END_IF

// F04 table doesn't return
tonF04(IN := eState = E_State.TurnBack AND NOT FIO.oTurn AND NOT FIO.iAtLoad AND NOT bFrozen AND bStepActive,
       PT := T_F04);
IF tonF04.Q THEN wNew.3 := TRUE; ELSIF tonF04.IN THEN tMaxF04 := MAX(tMaxF04, tonF04.ET); END_IF

// F05 box doesn't unload: the whole unload step while the matching roller is ON
// (also catches a box stuck on the lane entry). Never timed while the roller is off:
// waiting for a blocked lane is not F05.
tonF05(IN := ((eState = E_State.UnloadLeft  AND FIO.oLoad)
           OR (eState = E_State.UnloadRight AND FIO.oUnload))
           AND NOT bFrozen AND bStepActive,
       PT := T_F05);
IF tonF05.Q THEN wNew.4 := TRUE; ELSIF tonF05.IN THEN tMaxF05 := MAX(tMaxF05, tonF05.ET); END_IF

// F06 wrong side: own height record, compared on the lane entry rising edge
IF eState = E_State.Idle OR bCycleCleared THEN
    bTallF06 := FALSE;
ELSIF (eState = E_State.Release OR eState = E_State.FeedToTurntable) AND FIO.iHighBox THEN
    bTallF06 := TRUE;
END_IF
rtLeftEntry(CLK := FIO.iAtLeftEntry);
rtRightEntry(CLK := FIO.iAtRightEntry);
IF (eState = E_State.UnloadLeft OR eState = E_State.UnloadRight)
   AND ((rtLeftEntry.Q AND NOT bTallF06) OR (rtRightEntry.Q AND bTallF06)) THEN
    wNew.5 := TRUE;
END_IF

// F07 height sensors implausible (High without Low longer than the switching skew)
tonF07(IN := bCondF07, PT := T_F07);
IF tonF07.Q THEN wNew.6 := TRUE; ELSIF tonF07.IN THEN tMaxF07 := MAX(tMaxF07, tonF07.ET); END_IF
// Diagnostic: iHighBox pulse length
tonHigh(IN := FIO.iHighBox, PT := T_MEAS);
ftHigh(CLK := FIO.iHighBox);
IF tonHigh.Q OR tonHigh.IN THEN
    tHighPulse := tonHigh.ET;
END_IF
IF ftHigh.Q AND (tMinHighPulse = T#0S OR tHighPulse < tMinHighPulse) THEN
    tMinHighPulse := tHighPulse;
END_IF

// F08 table not empty while a new box is released
IF bCondF08 THEN wNew.7 := TRUE; END_IF

// F09 exit blocked (one timer per lane, so two boxes in a row do not add up)
tonF09L(IN := FIO.iAtLeftExit,  PT := T_F09);
tonF09R(IN := FIO.iAtRightExit, PT := T_F09);
IF tonF09L.Q OR tonF09R.Q THEN
    wNew.8 := TRUE;
ELSE
    IF tonF09L.IN THEN tMaxF09 := MAX(tMaxF09, tonF09L.ET); END_IF
    IF tonF09R.IN THEN tMaxF09 := MAX(tMaxF09, tonF09R.ET); END_IF
END_IF

// F10 position conflict (always checked)
IF bCondF10 THEN wNew.9 := TRUE; END_IF

// F11 simulation lost (automatic cycle running, or Hand mode)
IF bCondF11 THEN wNew.10 := TRUE; END_IF

// F12 unmeasured box: a box arrives at the turntable entry during Release /
// FeedToTurntable although no box has passed the height curtain in this cycle
// (e.g. a box left on the entry conveyor in Hand), or during Flush. Its height
// is unknown.
IF eState = E_State.Idle OR bCycleCleared THEN
    bLowSeen := FALSE;
ELSIF (eState = E_State.Release OR eState = E_State.FeedToTurntable) AND FIO.iLowBox THEN
    bLowSeen := TRUE;
END_IF
rtTurnEntry(CLK := FIO.iAtTurnEntry);
IF rtTurnEntry.Q AND (eState = E_State.Release OR eState = E_State.FeedToTurntable)
   AND NOT bLowSeen THEN
    wNew.11 := TRUE;
END_IF
// ... and any box at the turntable entry during the start flush (spec section 3):
// a box left on the entry conveyor (after a fault, an E-stop or Hand) arrives there
// while the next box is still held back, so its height is not known.
IF eState = E_State.Flush AND FIO.iAtTurnEntry THEN
    wNew.11 := TRUE;
END_IF

// ---- 3) Set -----------------------------------------------------------------
IF wAlarms = 0 THEN
    nFirstFault := 0;
END_IF
IF nFirstFault = 0 AND (wNew AND NOT wAlarms) <> 0 THEN
    FOR i := 0 TO 15 DO
        IF ((SHR(wNew AND NOT wAlarms, i)) AND 1) <> 0 THEN
            nFirstFault := i + 1;    // lowest number if several in one scan
            EXIT;
        END_IF
    END_FOR
END_IF
wAck    := wAck AND NOT (wNew AND NOT wAlarms);   // a newly latched fault is not acknowledged
wAlarms := wAlarms OR wNew;
wAck    := wAck AND wAlarms;

// ---- 4) Class outputs -------------------------------------------------------
bImmediateStop := (wAlarms AND MASK_A) <> 0;
bStopFault     := (wAlarms AND (MASK_A OR MASK_B)) <> 0;
bFaultActive   := bStopFault OR bEStopAlarm;   // E-stop alarm: Start refused until Reset
bWarning       := (wAlarms AND MASK_C) <> 0;
bRedBlink      := (wAlarms AND (MASK_A OR MASK_B) AND NOT wAck) <> 0 OR bEStopAlarm;
bRedSteady     := NOT bRedBlink AND (wAlarms AND (MASK_A OR MASK_B)) <> 0;
bResetUseful   := bEStop AND ((wAlarms AND NOT wAck) <> 0
                              OR (wAlarms AND wAck AND NOT wCause) <> 0
                              OR bEStopAlarm);
aWdET[1] := tonF01.ET;  aWdPT[1] := T_F01;
aWdET[2] := tonF02.ET;  aWdPT[2] := T_F02;
aWdET[3] := tonF03.ET;  aWdPT[3] := T_F03;
aWdET[4] := tonF04.ET;  aWdPT[4] := T_F04;
aWdET[5] := tonF05.ET;  aWdPT[5] := T_F05;

// ---- 5) Diagnostics ---------------------------------------------------------
IF bClearEver THEN
    wAlarmsEver   := 0;
    tMaxF01 := T#0S; tMaxF02 := T#0S; tMaxF03 := T#0S; tMaxF04 := T#0S; tMaxF05 := T#0S;
    tMaxF07 := T#0S; tMaxF09 := T#0S; tMinHighPulse := T#0S;
    bClearEver    := FALSE;
END_IF
wAlarmsEver := wAlarmsEver OR wAlarms;
