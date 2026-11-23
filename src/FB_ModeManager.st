// ===== DECLARATION =====
FUNCTION_BLOCK FB_ModeManager
VAR_INPUT
    bStart        : BOOL;      // NO:  TRUE = pressed
    bStop         : BOOL;      // NC:  TRUE = at rest, FALSE = pressed
    bAuto         : BOOL;      // TRUE = selector on Auto, FALSE = Manual
    bEStop        : BOOL;      // NC:  TRUE = released, FALSE = pressed
    bFaultActive  : BOOL;
    bAtLoad       : BOOL;
    bAtFront      : BOOL;
    bAtTurnEntry  : BOOL;
    eStatePrev    : E_State;   // PLC_PRG.eState from the previous scan
    bHmiTipp      : BOOL;      // HMI switch on Manual: FALSE = Hand, TRUE = Tipp
    bHmiStep      : BOOL;      // HMI Step button: same as the panel Start, Tipp only
    bStopFault    : BOOL;      // FB_Faults.bStopFault (previous scan): class A or B latched
    bAtUnload     : BOOL;      // FIO.iAtUnload
    bTurnOut      : BOOL;      // FIO.oTurn (previous scan's output)
    bRollerOut    : BOOL;      // FIO.oLoad OR FIO.oUnload (previous scan's outputs)
    bStepDone     : BOOL;      // FB_Sequence.bTippReady (previous scan): Tipp step finished
END_VAR
VAR_OUTPUT
    eMode         : E_Mode;
    bRunning      : BOOL;
    bStopRequest  : BOOL;      // Stop requested: finish current box, then stop in Idle
    bHomePosition : BOOL;      // the ONLY place the home-position rule is computed
    bTippStep     : BOOL;      // one-scan pulse: Start or HMI Step pressed in Tipp
    bStartAllowed : BOOL;      // Auto, not running, a Start press would be accepted (lamps / HMI)
    bRecoveryNeeded : BOOL;    // a stopping fault ended the cycle: next start only fresh from home
    bFreshStart   : BOOL;      // one-scan pulse: FB_Sequence resets to Idle and starts a fresh cycle
    bTableSuspect : BOOL;      // table may hold a box no sensor sees (cycle ended mid-transfer), see i)
END_VAR
VAR
    rtStart       : R_TRIG;
    rtStep        : R_TRIG;
    tonClear      : TON;       // Hand: roller run at unload that clears bTableSuspect
    bTableStep    : BOOL;      // previous scan's step moves a box on or off the table
END_VAR
VAR CONSTANT
    T_CLEAR       : TIME := T#3S;   // longest unload step 3.64 s from the table centre; a box stopped mid-transfer needs less
END_VAR

// ===== IMPLEMENTATION =====
// a) Home position: table at load, empty, transfer zone clear, no fault, E-stop released,
//    and no box suspected on the table (i, previous scan)
bHomePosition := bAtLoad AND NOT bAtFront AND NOT bAtTurnEntry
                 AND NOT bFaultActive AND bEStop AND NOT bTableSuspect;

// a2) Stopping fault (class A or B): the cycle ends at once, nothing continues.
//     bRecoveryNeeded latches; Reset only clears/acknowledges alarms, the
//     sequence stays in its step in HOLD (FB_Sequence) until a fresh start.
bFreshStart := FALSE;
IF bStopFault THEN
    bRunning        := FALSE;
    bStopRequest    := FALSE;
    bRecoveryNeeded := TRUE;
END_IF

// b) Start (rising edge), only on Auto, Stop not pressed, no fault, E-stop released:
//    - bRecoveryNeeded: only at home; the sequence is reset to Idle (bFreshStart)
//      and a fresh cycle starts. Not at home: refused.
//    - otherwise, sequence in Idle: the cell must be at home (as before)
//    - otherwise, sequence held mid-cycle (left by Tipp, bRunning FALSE): resume
//      without the home check (Session 9 rule)
//    In Tipp, Start never sets bRunning (see g).
IF bRecoveryNeeded THEN
    bStartAllowed := bAuto AND bStop AND bEStop AND NOT bFaultActive AND NOT bRunning
                     AND bHomePosition;
ELSE
    bStartAllowed := bAuto AND bStop AND bEStop AND NOT bFaultActive AND NOT bRunning
                     AND (bHomePosition OR eStatePrev <> E_State.Idle);
END_IF
rtStart(CLK := bStart);
IF rtStart.Q AND bAuto AND bStop AND bEStop AND NOT bFaultActive THEN
    IF bRecoveryNeeded THEN
        IF bHomePosition AND NOT bRunning THEN
            bRunning        := TRUE;
            bStopRequest    := FALSE;
            bFreshStart     := TRUE;
            bRecoveryNeeded := FALSE;
        END_IF
    ELSIF bHomePosition OR (NOT bRunning AND eStatePrev <> E_State.Idle) THEN
        bRunning     := TRUE;
        bStopRequest := FALSE;
    END_IF
END_IF

// c) Stop (pressed = bStop FALSE) or selector off Auto: finish the cycle first
IF bRunning AND (NOT bStop OR NOT bAuto) THEN
    bStopRequest := TRUE;
END_IF
IF bStopRequest AND eStatePrev = E_State.Idle THEN
    bRunning     := FALSE;
    bStopRequest := FALSE;
END_IF

// d) (Session 7 exception "selector on Manual while frozen" removed: a stopping
//    fault now clears bRunning at once, see a2.)

// e) E-stop (pressed = bEStop FALSE): immediate, no finishing the cycle
IF NOT bEStop THEN
    bRunning     := FALSE;
    bStopRequest := FALSE;
END_IF

// f) Mode (after a..e, so it uses this scan's bRunning)
//    E-stop -> Off. A running cycle stays Auto even after the selector left Auto
//    (the box is finished first). Otherwise the selector decides.
IF NOT bEStop THEN
    eMode := E_Mode.Off;
ELSIF bRunning OR bAuto THEN
    eMode := E_Mode.Auto;
ELSIF bHmiTipp THEN
    eMode := E_Mode.Tipp;
ELSE
    eMode := E_Mode.Hand;
END_IF

// g) Tipp step: rising edge of the panel Start or the HMI Step button, only in
//    Tipp and with Stop released. FB_Sequence ignores it unless the current step
//    is finished and paused (never stored).
//    With bRecoveryNeeded a Step press starts fresh from Idle at home (the same
//    press then takes the first step) and is refused when not at home.
rtStep(CLK := bStart OR bHmiStep);
bTippStep := rtStep.Q AND eMode = E_Mode.Tipp AND bStop;
IF bTippStep AND bRecoveryNeeded THEN
    IF bHomePosition THEN
        bFreshStart     := TRUE;
        bRecoveryNeeded := FALSE;
    ELSE
        bTippStep := FALSE;    // refused
    END_IF
END_IF

// i) Table possibly occupied (R8.7, FAT T13g). A cycle that ends during Load,
//    Turn, UnloadLeft/Right or TurnBack (E-stop, stopping fault, or leaving Tipp
//    for Hand in the middle of a step) can leave a box on the table where no
//    sensor sees it, e.g. between the table front and a lane entry: the table
//    swings back and the home rule would see an empty table. Latch it; the cell
//    is not at home until the table has been unloaded in Hand: table at unload
//    and the Unload (or Load) roller run for T_CLEAR with iAtFront clear.
bTableStep := eStatePrev = E_State.Load OR eStatePrev = E_State.Turn
              OR eStatePrev = E_State.UnloadLeft OR eStatePrev = E_State.UnloadRight
              OR eStatePrev = E_State.TurnBack;
IF bTableStep AND (NOT bEStop OR bStopFault OR (eMode = E_Mode.Hand AND NOT bStepDone)) THEN
    bTableSuspect := TRUE;
END_IF
tonClear(IN := eMode = E_Mode.Hand AND bAtUnload AND bTurnOut AND bRollerOut AND NOT bAtFront,
         PT := T_CLEAR);
IF tonClear.Q THEN
    bTableSuspect := FALSE;
END_IF

// h) Hand or Off: the sequence is reset to Idle there, so nothing is left to recover
IF eMode = E_Mode.Hand OR eMode = E_Mode.Off THEN
    bRecoveryNeeded := FALSE;
END_IF
