// ===== DECLARATION =====
FUNCTION_BLOCK FB_ModeManager
VAR_INPUT
    bStart        : BOOL;      // NO:  TRUE = pressed
    bStop         : BOOL;      // NC:  TRUE = at rest, FALSE = pressed
    bAuto         : BOOL;      // TRUE = selector on Auto, FALSE = Manual
    bEStop        : BOOL;      // NC:  TRUE = released, FALSE = pressed
    bReset        : BOOL;      // not used (Reset is handled in FB_Faults only)
    bFaultActive  : BOOL;
    bAtLoad       : BOOL;
    bAtFront      : BOOL;
    bAtTurnEntry  : BOOL;
    eStatePrev    : E_State;   // PLC_PRG.eState from the previous scan
    bHmiTipp      : BOOL;      // HMI switch on Manual: FALSE = Hand, TRUE = Tipp
    bHmiStep      : BOOL;      // HMI Step button: same as the panel Start, Tipp only
    bStopFault    : BOOL;      // FB_Faults.bStopFault (previous scan): class A or B latched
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
END_VAR
VAR
    rtStart       : R_TRIG;
    rtStep        : R_TRIG;
END_VAR

// ===== IMPLEMENTATION =====
// a) Home position: table at load, empty, transfer zone clear, no fault, E-stop released
bHomePosition := bAtLoad AND NOT bAtFront AND NOT bAtTurnEntry
                 AND NOT bFaultActive AND bEStop;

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

// h) Hand or Off: the sequence is reset to Idle there, so nothing is left to recover
IF eMode = E_Mode.Hand OR eMode = E_Mode.Off THEN
    bRecoveryNeeded := FALSE;
END_IF
