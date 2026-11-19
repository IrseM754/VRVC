// ===== DECLARATION =====
FUNCTION_BLOCK FB_Outputs
VAR_INPUT
    eMode        : E_Mode;
    cmd          : ST_Commands;   // PLC_PRG.cmd: cmdHand in Hand, else cmdSeq
    bFaultActive : BOOL;
    wAlarms      : WORD;
    bRunning     : BOOL;
    bEStop       : BOOL;          // NC: TRUE = released, FALSE = pressed
    bImmediateStop : BOOL;        // FB_Faults class A: gates all actuators like the E-stop
    bWarning     : BOOL;          // FB_Faults class C (F09)
    // Lamps (section g only)
    bStartAllowed : BOOL;         // FB_ModeManager: Auto, a Start would be accepted
    bTippReady   : BOOL;          // FB_Sequence: Tipp step done, waiting for Start/Step
    bStepActive  : BOOL;          // FB_Sequence: step actions running
    bStopRequest : BOOL;          // FB_ModeManager
    bRedBlink    : BOOL;          // FB_Faults
    bRedSteady   : BOOL;          // FB_Faults
    bResetUseful : BOOL;          // FB_Faults
    nCounter     : UINT;          // FB_Sequence.nTotal -> Factory I/O counter
    bClearDiag   : BOOL;          // HMI/watch: TRUE clears the *Seen flags (self-resets)
END_VAR
VAR_OUTPUT
    // Diagnostics: command requested this scan but output not on
    bBlkLoad, bBlkUnload, bBlkTurn, bBlkEntry, bBlkFeeder : BOOL;
    bTurnHeld     : BOOL;         // oTurn kept on without a command
    // Latched copies ("seen since last clear")
    bBlkLoadSeen, bBlkUnloadSeen, bBlkTurnSeen, bBlkEntrySeen, bBlkFeederSeen : BOOL;
    bTurnHeldSeen : BOOL;
    // Turn permit for FB_HandControl (read there one scan later): a Turn command
    // would be honoured now = bPermitTurn (start rule, or table already turned) AND global
    bPermitTurnStart : BOOL;
    // Permits (outputs for the diagnostics page; written only here)
    bPermitGlobal : BOOL;
    bPermitLoad, bPermitUnload, bPermitTurn, bPermitEntry, bPermitFeeder : BOOL;
    bBlink        : BOOL;         // 1 Hz blink, the only blink generator (lamps and HMI)
    bLampTest     : BOOL;         // TRUE for 2 s after PLC start
END_VAR
VAR

    // Exit belts (unchanged behaviour)
    tofExit       : TOF;
    bRunOnAllowed : BOOL;
    bExitBelts    : BOOL;
    bBeltDemand   : BOOL;         // automatic cycle running, or Tipp

    // Previous-scan outputs ("already on")
    bPrevLoad, bPrevUnload, bPrevTurn : BOOL;

    // Permits
    bAtLoadPos    : BOOL;
    bAtUnloadPos  : BOOL;
    bLeftOwned    : BOOL;         // box on iAtLeftEntry was pushed there by our own oLoad (unload left)
    bRightOwned   : BOOL;         // box on iAtRightEntry was pushed there by our own oUnload
    bOutLoad, bOutUnload, bOutTurn, bOutEntry : BOOL;

    // Lamps
    tonBlink      : TON;
    tonLampTest   : TON;
    bGreen, bYellow, bRed, bStartL, bStopL, bResetL : BOOL;
END_VAR
VAR CONSTANT
    // Measured: lane entry sensor -> lane exit cleared = 10.5..10.7 s (both lanes), + ~20 %
    T_EXIT_RUNON  : TIME := T#13S;
END_VAR

// ===== IMPLEMENTATION =====
// The ONLY place in the project where FIO.o* tags are assigned.
// Permits use sensors and actual outputs only - no eState / sequence variables.
// Evaluation order: global -> rollers -> Turn -> entry -> feeder -> exit belts.

bPrevLoad   := FIO.oLoad;      // values written last scan
bPrevUnload := FIO.oUnload;
bPrevTurn   := FIO.oTurn;

// ---- a) Global ---------------------------------------------------------
// Class A fault (bImmediateStop) gates every actuator like the E-stop. Lights are not gated.
bPermitGlobal := FIO.iFioRunning AND bEStop AND NOT bImmediateStop;

// ---- b) Rollers --------------------------------------------------------
bAtLoadPos   := FIO.iAtLoad AND NOT bPrevTurn;
bAtUnloadPos := FIO.iAtUnload AND bPrevTurn;

// Lane entry "owned" by the box this roller is unloading: set when the lane entry
// sensor is on while the roller runs, cleared when the sensor goes off or the table
// leaves the unload position. Lets the roller restart after a freeze / E-stop with
// its own box still covering the sensor (F06 retry); a foreign box already on the
// lane when the table arrives never sets it, so the roller stays blocked.
IF NOT bAtUnloadPos OR NOT FIO.iAtLeftEntry THEN
    bLeftOwned := FALSE;
ELSIF bPrevLoad THEN
    bLeftOwned := TRUE;
END_IF
IF NOT bAtUnloadPos OR NOT FIO.iAtRightEntry THEN
    bRightOwned := FALSE;
ELSIF bPrevUnload THEN
    bRightOwned := TRUE;
END_IF

// At the load position Load only while the box has not reached the far edge
// (iAtFront): a box fully on the table must not be pushed off.
bPermitLoad := NOT (cmd.bLoad AND cmd.bUnload)
               AND ((bAtLoadPos AND NOT FIO.iAtFront)
                    OR (bAtUnloadPos AND (bPrevLoad OR bLeftOwned OR NOT FIO.iAtLeftEntry)));
bPermitUnload := NOT (cmd.bLoad AND cmd.bUnload)
               AND bAtUnloadPos AND (bPrevUnload OR bRightOwned OR NOT FIO.iAtRightEntry);

bOutLoad   := cmd.bLoad   AND bPermitLoad   AND bPermitGlobal;
bOutUnload := cmd.bUnload AND bPermitUnload AND bPermitGlobal;

// ---- c) Turn -----------------------------------------------------------
// Start: both rollers off (this scan), transfer zone clear and both lane entries clear
//        (a box on a lane entry sensor sticks out over the table edge).
// Hold:  once on, may stay on while rollers run.
// Release hold: stays on without a command while a roller runs, a box is on the table,
//   or a box is on either lane entry sensor.
//   "Box on table" = FIO.iAtFront. Observed in the scene: iAtFront stays TRUE with a
//   box on the table at the load position, during rotation and at the unload position,
//   and drops when the box has left to a lane. A box removed by hand also releases it.
bPermitTurn := (NOT bOutLoad AND NOT bOutUnload AND NOT FIO.iAtTurnEntry
                AND NOT FIO.iAtLeftEntry AND NOT FIO.iAtRightEntry)
               OR bPrevTurn;
bPermitTurnStart := bPermitTurn AND bPermitGlobal;
bOutTurn := ((cmd.bTurn AND bPermitTurn)
             OR (bPrevTurn AND (bOutLoad OR bOutUnload OR FIO.iAtFront
                                OR FIO.iAtLeftEntry OR FIO.iAtRightEntry)))
            AND bPermitGlobal;

// ---- d) Entry conveyor -------------------------------------------------
bPermitEntry := (FIO.iAtLoad AND NOT bOutTurn) OR NOT FIO.iAtTurnEntry;
bOutEntry    := cmd.bEntry AND bPermitEntry AND bPermitGlobal;

// ---- e) Feeder ---------------------------------------------------------
bPermitFeeder := NOT FIO.iAtEntry OR bOutEntry;

// ---- f) Exit belts: run while the cycle runs or in Tipp; run-on after either
//         ends; E-stop kills it ---------------------------------------------
bBeltDemand := bRunning OR eMode = E_Mode.Tipp;
IF bBeltDemand THEN
    bRunOnAllowed := TRUE;
END_IF
IF NOT bEStop THEN
    bRunOnAllowed := FALSE;
END_IF
tofExit(IN := bBeltDemand, PT := T_EXIT_RUNON);
bExitBelts := tofExit.Q AND bRunOnAllowed AND bEStop;

// ---- Write outputs -----------------------------------------------------
FIO.oLoad           := bOutLoad;
FIO.oUnload         := bOutUnload;
FIO.oTurn           := bOutTurn;
FIO.oEntryConveyor  := bOutEntry;
FIO.oFeederConveyor := cmd.bFeeder AND bPermitFeeder AND bPermitGlobal;
FIO.oLeftConveyor   := (bExitBelts OR cmd.bLeftConv)  AND bPermitGlobal;
FIO.oRightConveyor  := (bExitBelts OR cmd.bRightConv) AND bPermitGlobal;

// ---- g) Lamps and counter (indication only, no interlocks) ---------------
// One 1 Hz blink generator; all blinking lamps use bBlink and are in phase.
tonBlink(IN := TRUE, PT := T#500MS);
IF tonBlink.Q THEN
    bBlink := NOT bBlink;
    tonBlink(IN := FALSE);
END_IF
tonLampTest(IN := TRUE, PT := T#2S);
bLampTest := NOT tonLampTest.Q;

// Green: steady = Auto running; blinking = Auto, not running, Start would be accepted
bGreen  := bRunning OR (bStartAllowed AND bBlink);
// Yellow steady: Hand or Tipp active, or F09
bYellow := eMode = E_Mode.Hand OR eMode = E_Mode.Tipp OR bWarning;
// Red: blinking = class A/B not acknowledged or E-stop alarm; steady = all acknowledged
bRed    := bRedSteady OR (bRedBlink AND bBlink);
// Start light: a Start press would do something
bStartL := bStartAllowed OR (eMode = E_Mode.Tipp AND bTippReady);
// Stop light: blinking while a stop is pending; off while Auto runs or a Tipp step
// moves; steady when stopped (Auto not running, Hand, Tipp paused, Off)
IF bStopRequest THEN
    bStopL := bBlink;
ELSIF (eMode = E_Mode.Auto AND bRunning) OR (eMode = E_Mode.Tipp AND bStepActive) THEN
    bStopL := FALSE;
ELSE
    bStopL := TRUE;
END_IF
// Reset light: blinking when a Reset press would change something
bResetL := bResetUseful AND bBlink;

FIO.oGreenLight     := bGreen  OR bLampTest;
FIO.oYellowLight    := bYellow OR bLampTest;
FIO.oRedLight       := bRed    OR bLampTest;
FIO.oStartLight     := bStartL OR bLampTest;
FIO.oStopLight      := bStopL  OR bLampTest;
FIO.oResetLight     := bResetL OR bLampTest;
FIO.oCounter        := UINT_TO_WORD(nCounter);

// ---- Diagnostics -------------------------------------------------------
bBlkLoad   := cmd.bLoad   AND NOT FIO.oLoad;
bBlkUnload := cmd.bUnload AND NOT FIO.oUnload;
bBlkTurn   := cmd.bTurn   AND NOT FIO.oTurn;
bBlkEntry  := cmd.bEntry  AND NOT FIO.oEntryConveyor;
bBlkFeeder := cmd.bFeeder AND NOT FIO.oFeederConveyor;
bTurnHeld  := FIO.oTurn AND NOT cmd.bTurn;

IF bClearDiag THEN
    bBlkLoadSeen   := FALSE;
    bBlkUnloadSeen := FALSE;
    bBlkTurnSeen   := FALSE;
    bBlkEntrySeen  := FALSE;
    bBlkFeederSeen := FALSE;
    bTurnHeldSeen  := FALSE;
    bClearDiag     := FALSE;
END_IF
bBlkLoadSeen   := bBlkLoadSeen   OR bBlkLoad;
bBlkUnloadSeen := bBlkUnloadSeen OR bBlkUnload;
bBlkTurnSeen   := bBlkTurnSeen   OR bBlkTurn;
bBlkEntrySeen  := bBlkEntrySeen  OR bBlkEntry;
bBlkFeederSeen := bBlkFeederSeen OR bBlkFeeder;
bTurnHeldSeen  := bTurnHeldSeen  OR bTurnHeld;
