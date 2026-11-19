// ===== DECLARATION =====
FUNCTION_BLOCK FB_ModeManager
VAR_INPUT
    bStart        : BOOL;      // NO:  TRUE = pressed
    bStop         : BOOL;      // NC:  TRUE = at rest, FALSE = pressed
    bAuto         : BOOL;      // TRUE = selector on Auto, FALSE = Manual
    bEStop        : BOOL;      // NC:  TRUE = released, FALSE = pressed
    bReset        : BOOL;      // not used yet (Reset handling out of scope)
    bFaultActive  : BOOL;
    bAtLoad       : BOOL;
    bAtFront      : BOOL;
    bAtTurnEntry  : BOOL;
    eStatePrev    : E_State;   // PLC_PRG.eState from the previous scan
    bHmiTipp      : BOOL;      // HMI switch on Manual: FALSE = Hand, TRUE = Tipp
    bHmiStep      : BOOL;      // HMI Step button: same as the panel Start, Tipp only
END_VAR
VAR_OUTPUT
    eMode         : E_Mode;
    bRunning      : BOOL;
    bStopRequest  : BOOL;      // Stop requested: finish current box, then stop in Idle
    bHomePosition : BOOL;      // the ONLY place the home-position rule is computed
    bTippStep     : BOOL;      // one-scan pulse: Start or HMI Step pressed in Tipp
    bStartAllowed : BOOL;      // Auto, not running, a Start press would be accepted (lamps / HMI)
END_VAR
VAR
    rtStart       : R_TRIG;
    rtStep        : R_TRIG;
END_VAR

// ===== IMPLEMENTATION =====
// a) Home position: table at load, empty, transfer zone clear, no fault, E-stop released
bHomePosition := bAtLoad AND NOT bAtFront AND NOT bAtTurnEntry
                 AND NOT bFaultActive AND bEStop;

// b) Start (rising edge), only on Auto, Stop not pressed:
//    - sequence in Idle: the cell must be at home (as before)
//    - sequence held mid-cycle (left by Tipp, bRunning FALSE): resume without the
//      home check, but still no fault and E-stop released
//    In Tipp, Start never sets bRunning (see g).
bStartAllowed := bAuto AND bStop AND bEStop AND NOT bFaultActive AND NOT bRunning
                 AND (bHomePosition OR eStatePrev <> E_State.Idle);
rtStart(CLK := bStart);
IF rtStart.Q AND bAuto AND bStop AND bEStop AND NOT bFaultActive
   AND (bHomePosition OR (NOT bRunning AND eStatePrev <> E_State.Idle)) THEN
    bRunning     := TRUE;
    bStopRequest := FALSE;
END_IF

// c) Stop (pressed = bStop FALSE) or selector off Auto: finish the cycle first
IF bRunning AND (NOT bStop OR NOT bAuto) THEN
    bStopRequest := TRUE;
END_IF
IF bStopRequest AND eStatePrev = E_State.Idle THEN
    bRunning     := FALSE;
    bStopRequest := FALSE;
END_IF

// d) Exception: selector on Manual while the sequence is frozen by a fault.
//    The frozen box cannot finish, so give up the cycle at once: the sequence
//    goes to Idle (bEnable FALSE) and Hand becomes active immediately.
IF NOT bAuto AND bFaultActive AND bRunning THEN
    bRunning     := FALSE;
    bStopRequest := FALSE;
END_IF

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
rtStep(CLK := bStart OR bHmiStep);
bTippStep := rtStep.Q AND eMode = E_Mode.Tipp AND bStop;
