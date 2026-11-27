# Lab notebook – VR Virtual Commissioning, Stage 1

## ~2026-10-28  Session 1 – toolchain (TwinCAT 3 + Factory I/O)
- TwinCAT 3.1 Build 4024 XAE, TF6250 Modbus TCP as standalone installer
  (4024 has no Package Manager). TC1200 + TF6250 on renewable 7-day trials.
- Run mode blocked by Hyper-V / Memory Integrity; fixed by turning off
  Core isolation and hypervisorlaunchtype.
- Factory I/O would not connect: TF6250 maps the GVL arrays at Modbus
  address 32768 (0x8000), not 0. Found by reading the exported server
  config XML. Fix: all Factory I/O offsets 32768.
- Milestone: a coil set in TwinCAT moved the conveyor in Factory I/O.

## ~2026-10-30  Session 2 – observation and functional specification
- Scene: Sorting by Height (Advanced). 17 sensors, 13 actuators, 1 counter.
- Stop and E-stop are normally closed (TRUE at rest).
- Unassigned emitter emits continuously -> boxes collide.
- Functional spec sections 1-10 and I/O list with fail-safe states written.

## 2026-11-08  Switch from TwinCAT to CODESYS
- Why: no Factory I/O or TIA licences available at HSRW (Mechatronics lab
  in Kleve has TIA only, logistics none); laptop NIC is Realtek, so no
  EtherCAT real time with TwinCAT; CODESYS Structured Text is closer to
  TIA Portal, the likely Stage 2 platform.
- CODESYS V3.5 SP22 Patch 3, soft-PLC Control Win V3 x64 (demo mode,
  stops after about 2 h).
- Network: VirtualBox host-only adapter 192.168.56.1 (fixed address,
  works offline, unaffected by the VPN).
- ModbusTCP Server Device (SP22 says server/client, not slave/master):
  17 coils = sensors, 14 discrete inputs = actuators, 1 input register;
  offsets 0, Slave ID 0. "Always update variables": Enabled 1.
- Manual test: at the unload position Turn + Load sends a box LEFT,
  Turn + Unload sends it RIGHT. Design decision: tall left, short right.
- After the 30-day trial, Factory I/O needs a paid licence.

## ~2026-11-12  Sessions 3-4 – architecture and first sequence
- Four FBs called in fixed order: FB_ModeManager, FB_Faults, FB_Sequence,
  FB_Outputs. FB_Outputs is the only block writing FIO.o*.
- SFC drawn before code. Review findings: bTall needs set AND reset;
  "table empty" must be a real signal (NOT iAtFront); exit belts belong
  outside the chain; the Turn interlock must limit STARTING a rotation,
  not holding it.
- First run: table turned back with a box half on it. Fix: an unload step
  ends only when the lane entry sensor has gone TRUE and then FALSE.
- Jams and random sorting: no singulation. Fix: new Release step, next
  box held at At entry, feeder runs on T_ENGAGE = 1 s (time-based, no
  sensor between At entry and the height curtain), Load stops at
  iAtFront, Turn starts only when iAtTurnEntry is clear. The height
  curtain is downstream of the hold point, so bTall belongs to the
  released box. SFC Rev. 4.

## 2026-11-14  Session 5 – Start / Stop
- bHomePosition computed once, in FB_ModeManager.
- Start edge-detected (Auto, Stop released, home). Stop sets
  bStopRequest; the box finishes, bRunning clears only in Idle.
  E-stop clears immediately. 7/7 tests passed.
- Follow-ups: exit belts run on 13 s after a stop (E-stop cuts them and
  they do not restart); no staging while a stop is pending. 6/6 passed.
- Finding: an E-stop mid-turn drops oTurn and the table swings back with
  the box on it. No recovery yet. SFC Rev. 6.

## 2026-11-15  Session 6 – interlocks
- All interlocks in FB_Outputs, built from sensors and outputs only,
  never from eState. Blocked flag per actuator plus bTurnHeld.
- Manual command path (bManual / cmdManual) through the same interlocks;
  future Hand mode entry point.
- iAtFront confirmed as "box on table" at every table position.
- Load at the load position stops at iAtFront.
- Finding: a box on a lane entry sensor overhangs the table edge and gets
  knocked off when the table turns -> Turn may not start or release while
  a lane entry is covered.

## 2026-11-17  Session 7 – fault detection
- FB_Faults: F01-F11, latching, classes A (all off: F10, F11),
  B (sequence frozen: F01-F08), C (warning: F09). nFirstFault recorded.
- A fault freezes the sequence in its step instead of resetting it.
- Reset retries F01-F06; F07-F11 clear only when the cause is gone.
- Measured at 1x, timeout about 2 x max:
    F01 FeedToTurntable 13.32 s -> 25 s
    F02 Load             3.38 s ->  7 s
    F03 Turn             2.38 s ->  5 s
    F04 TurnBack         2.38 s ->  5 s
    F05 whole unload     3.62 s ->  7 s
    F09 exit occupied    1.96 s ->  4 s
  F07: Low/High skew 0 ms; High pulse 0.73-1.8 s (not 0.2 s); T_F07 200 ms.
- F06 retry deadlock fixed (lane "owned" latch); a box stopped
  mid-transfer jams skewed and needs clearing by hand.
- F05 now covers the whole unload, so a box stuck on a lane entry is caught.
- Limit: pausing Factory I/O does not drop "Running"; shows as F01/F09.
- Project moved to Documents\VRVC\, git repository created.

## Open issues
- Spec sections 6 and 7 still need this round's corrections.
- No recovery after E-stop or a jammed box: needs Hand mode.
- After a resume, the sequence can believe the table is somewhere it is
  not: recovery must check the position before resuming.
- T_ENGAGE and all timeouts are valid only at time scale 1x.

## 2026-11-17/18  Session 8 – Hand mode
Built
- FB_HandControl (new): HMI buttons bHmiFeeder/Entry/Load/Unload/LeftConv/
  RightConv (hold-to-run) and bHmiTurn (tap = toggle request) -> cmdHand.
  The HMI writes PLC_PRG.fbHand.bHmi* directly; the block clears them.
- PLC_PRG: Session 6 test hook (bManual, cmdManual, cmdOut) removed.
  cmdSeq (from fbSeq), cmdHand (from fbHand); cmd := cmdHand in Hand,
  else cmdSeq; fbOut unchanged (only a comment line). Exit belts take
  cmd.bLeftConv / bRightConv in Hand - confirmed in the scene.
- FB_ModeManager: input bHmiTipp (PLC_PRG.bHmiTipp); mode computed after
  Start/Stop/E-stop so it uses this scan's bRunning.
- FB_Faults: F11 extended to Hand, new F12, input eMode.
- VIS_Hand + Visualization Manager (TargetVisu, WebVisu, start visu
  VIS_Hand, VISU_TASK). Lamps: output, blocked flag; Turn row also
  bTurnHeld, Turn request, Turn rejected. Hand/Tipp toggle, eMode,
  eState, nFirstFault, bFaultActive, legend for the enum numbers.
  Generated from a hand-placed template (native export) by script;
  src\VIS_Hand.export holds the page.

Mode rules
- E-stop -> Off. bRunning -> Auto (also while finishing a box after the
  selector left Auto; Session 5 stop request unchanged).
- Not running: selector Auto -> Auto; Manual -> Hand, or Tipp if bHmiTipp.
- Selector Manual while frozen by a fault (bFaultActive AND bRunning):
  bRunning and bStopRequest cleared at once -> sequence Idle, Hand now.
- Tipp: mode only, cmd = cmdSeq (all FALSE when not running): nothing moves.
- Return to Auto unchanged (Auto, Stop released, home, no fault).

Turn toggle rule
- Rising edge of bHmiTurn: request ON -> OFF always accepted; OFF -> ON
  only if the Turn start permit is TRUE at that moment, else the request
  stays OFF and bTurnRejected lights (until the next press).
- Start permit in FB_HandControl = same rule as FB_Outputs.bPermitTurn
  (no roller, iAtTurnEntry and both lane entries clear, or table already
  turned; plus iFioRunning, E-stop released, no class A). Slightly
  stricter: a held Load/Unload button counts even if that roller is blocked.
- Mode <> Hand or E-stop: all cmdHand, the request and all bHmi* cleared.
- Added beyond the spec: a class A fault, or a request whose oTurn has
  dropped, withdraws the request, so the table can never start later
  by itself after a Reset.

Faults
- F11 now trips on iFioRunning FALSE while bRunning OR eMode = Hand.
  Consequence: a Factory I/O scene reset/stop in Hand trips F11 (Reset).
- F12 "unmeasured box", class B, bit 11 (MASK_B 16#08FF): bLowSeen set by
  iLowBox in Release/FeedToTurntable, cleared in Idle; trip on the rising
  edge of iAtTurnEntry in Release/FeedToTurntable without bLowSeen.
  Reset only when iAtTurnEntry is FALSE. nFirstFault and wAlarmsEver
  pick it up through the existing generic code.

Tests (Factory I/O, 1x)
- Tools: IDE online visualization (TargetVisu window not available to
  the assistant). It holds one button at a time, so the second hand of a
  two-button move (Feeder+Entry hand-over, Load while Entry) was written
  from the watch list. Selector: turned to Auto once by the user, then
  FIO.iAuto forced TRUE/FALSE from CODESYS (force released at the end).
   1 PASS  Box 1 (tall bin): Feeder stops at At entry (blocked), Entry,
           Load stops at iAtFront (blocked), Turn, Load -> left lane,
           left belt. Box 2 (low) -> right lane. Table returned by itself.
   2 PASS  Load+Unload: both off, both blocked. Turn while Load runs:
           press rejected (Rejected lamp; bBlkTurn cannot rise because the
           request is never set). Unload during rotation: off, blocked.
           Turn OFF at unload with box on table / box on lane entry:
           oTurn held, bTurnHeld lit.
      NOT RUN  Unload into an occupied lane: cannot be set up - the Turn
           start permit refuses to turn while a lane entry is covered,
           boxes cannot be dragged over the cell fence, pallets cannot be
           picked up.
   3 PASS  Turn pressed with pallet on iAtTurnEntry -> rejected; cause
           removed -> table did not start; next press accepted.
   4 PASS  Manual during UnloadLeft: eMode stayed Auto, 5 -> 7 -> 0, then
           Hand. Auto + Start runs.
   5 PASS  F01 injected by forcing iAtTurnEntry FALSE for 25 s (a pallet
           cannot be held back by hand). Manual -> Hand at once, eState 0.
           Start refused before clearing. Box loaded onto the table in
           Hand, Reset accepted, Auto + Start runs (after a scene reset,
           see jam below). Same behaviour seen with F12.
   6 PASS  Box left past the curtain in Hand, Auto, Start: F12 after ~1 s,
           frozen in Release, oLoad off, iAtFront FALSE. Reset refused while
           the pallet was on iAtTurnEntry, accepted after clearing.
   7 PASS  Left belt held (bHmiLeftConv TRUE), selector to Auto: belt off,
           button cleared. Back to Manual: no restart.
   8 PASS  E-stop with Turn ON + left belt held: all off, eMode Off, request
           cleared. Released: nothing restarts. (Empty table swung back -
           known E-stop behaviour.)
   9 LIMIT Right belt held, VIS_Hand editor closed (Ctrl+F4): oRightConveyor
           stayed TRUE until logout. Known limit for the spec.
  10 PASS  >= 10 boxes, both lanes, no jam, wAlarmsEver 0. Stop mid-cycle:
           box finished, Idle, exit-belt run-on. E-stop mid-cycle: all off
           incl. exit belts, Idle. *Seen flags read in an extra ~5-box Auto
           run + Stop: all FALSE, wAlarmsEver 0.

Other observations
- CODESYS demo runtime stopped after ~2 h and restarted from the boot
  application; re-downloaded (boot application now updated).
- WebVisu not checked: port 8080 answered 404 (process ApplicationWebServer).

## Open issues (after Session 8)
- Hand unload of a pallet jammed it skewed across the table edge / lane
  entry twice (Unload + exit belt did not free it; scene reset needed).
  Not seen in Auto. Needs a look at how long Unload must run in Hand.
- Unload-into-occupied-lane interlock (foreign box on lane entry while
  the table waits at unload) still untested in the scene.
- Hold-to-run survives closing the visualization (test 9): needs a
  watchdog/heartbeat from the HMI before Hand is used for real.
- IDE online visu holds one button only: test TargetVisu/WebVisu with
  multi-touch, or keep two-button moves out of the spec.
- Spec sections 6 and 7, position check before resume, timeouts valid
  only at 1x: still open from Session 7.

## 2026-11-18  Session 8b – Hand mode practicality
Problem: in Auto adjacent belts always run together at a hand-over; in Hand
each button drove one actuator, so every hand-over needed two buttons held
at once - impossible with a mouse HMI. Also holding Feeder fed box after box.

Changes (FB_HandControl only; FB_Outputs interlocks unchanged)
- Hand-over couplings, active only while the button is held:
    Feeder with a box at At entry        -> also entry belt
    Load at the load position, NOT iAtFront -> also entry belt
    Load at the unload position          -> also left exit belt
    Unload at the unload position        -> also right exit belt
- Singulation: one box per Feeder press. When a box leaves At entry while
  the feeder runs, the feeder stays off until the button is released
  (bFeedDone). No blocked lamp in that case.
- bLastTall / bLastMeasured: height of the last box through the curtain
  (display only; Hand does not enforce the sorting side).
- sHint: one-line operator hint (first match wins): E-stop, class A fault,
  Tipp selected, Auto running / finishing, why Start is refused (fault,
  table not at load, box on table, box at turntable entry), Auto ready,
  Hand: one box fed, Turn refused, wrong-side note (TALL->LEFT,
  LOW->RIGHT), Load stopped at far edge, roller/Turn/Entry/Feeder blocked,
  table held, table at unload.
- PLC_PRG: fbHand gets bFaultActive, bRunning, bStopRequest and fbOut's
  blocked flags / bTurnHeld (hint only, previous scan).
- VIS_Hand: hint text field, "last box TALL" lamp, note on the couplings.

Tests (Factory I/O 1x, mouse only, no watch-list writes this time)
- PASS  Feeder held 12 s: feeder+entry ran together, box passed At entry,
        feeder stopped by itself, next box stayed on the feeder.
        (Before the singulation fix, the same hold fed two boxes and the
        second one ended up on the turntable entry behind the first.)
- PASS  Entry to turntable entry, then Load alone: entry+Load ran, box
        fully on the table, iAtTurnEntry clear, Load stopped at iAtFront.
- PASS  Low box: Turn, Unload alone -> right belt ran too, pallet fully on
        the right lane, no jam. Turn OFF -> table returned.
- PASS  Tall bin: TALL lamp on; brief Unload press showed the TALL->LEFT
        note; Load alone -> left belt ran too, bin fully on the left lane.
- PASS  Auto regression (~5 boxes): wAlarmsEver 0, all *Seen flags FALSE,
        Stop finishes the box. iAuto was forced for this run, released after.
- The skewed-pallet jam from Session 8 did not occur with the couplings;
  it was caused by running roller and exit belt one after the other.

Open issues (update)
- Closed: Hand unload jam; two-button hand-overs.
- Still open: hold-to-run survives closing the HMI; unload-into-occupied-
  lane untested in the scene; Session 7 items.

## 2026-11-18  Session 9 – Tippbetrieb (step mode)
Built
- FB_Outputs: new output bPermitTurnStart (= bPermitTurn AND bPermitGlobal,
  the existing rule). Exit belts run while bRunning OR eMode = Tipp, with
  the existing 13 s run-on and E-stop override.
- FB_HandControl: own copy of the Turn permit removed; reads
  fbOut.bPermitTurnStart (previous scan). The stricter "held Load/Unload
  counts as a roller" part was dropped (FB_Outputs' rule does not contain
  it). Difference: a Turn press in the same scan a roller starts can be
  accepted; FB_Outputs blocks the Turn and the existing withdrawal clears
  the request one scan later, so the table never starts by itself.
  bTurnRejected and the class A / table-dropped withdrawal kept. Hints
  extended for Tipp and the held Auto state.
- FB_Sequence refactored: each step sets commands, bTransReady and eNext;
  one jump block after the CASE. Step-local data (bLaneSeen, bEngaged,
  tonEngage) reset on every state change. New inputs eMode, bTippStep;
  new outputs bTransReady, bStepActive, bTippReady, sStep, sRunMode.
  bEnable removed (run modes replace it).
- FB_ModeManager: Start in Auto with the sequence held mid-cycle
  (NOT bRunning, eState <> Idle) sets bRunning without the home check
  (still no fault, E-stop and Stop released). New output bTippStep =
  rising edge of panel Start OR HMI Step (PLC_PRG.bHmiStep), only in Tipp
  with Stop released; never sets bRunning.
- FB_Faults: F01-F05 time only while fbSeq.bStepActive (previous scan).
  F11 also trips in Tipp.
- VIS_Hand: Tipp block - Step button, "ready, press Start/Step" lamp
  (bTippReady), "step active" lamp, step name, run mode.

Run modes (FB_Sequence)
  RUN    Auto AND bRunning: jump as soon as bTransReady.
  TIPP   Tipp: actions until bTransReady, then PAUSE; jump only on
         bTippStep while it was already paused in the previous scan
         (a press during the step is ignored, never stored).
  HOLD   Auto, NOT bRunning, eState <> Idle: PAUSE, no jumps, until Start.
  IDLE   Auto, not running, in Idle.
  RESET  Hand or Off: eState := Idle, step data cleared.
  FREEZE fault: unchanged (commands off, data kept).
  PAUSE  feeder, entry, rollers, exit commands off; cmd.bTurn as the step
         commands it. Exit belts still run in Tipp (FB_Outputs rule).
  Idle -> Release: bHomePosition (+ bRunning in RUN, + bTippStep in TIPP).

Transition conditions while paused (conveyors/rollers off)
  Step             Condition                         Stays TRUE paused?
  Idle             bHomePosition                     yes (sensors static)
  Release          tonEngage.Q (1 s after At entry)  NO: TON drops when IN
                                                     drops (HOLD gates it) ->
                                                     latched as bEngaged;
                                                     timer also gated to
                                                     RUN/TIPP so a held box
                                                     is not counted engaged
  FeedToTurntable  iAtTurnEntry                      yes - box stops on the
                                                     sensor (30 s verified)
  Load             iAtFront AND NOT iAtTurnEntry     yes - box rests on table
  Turn             iAtUnload AND lane entry clear    yes - oTurn kept by PAUSE
  UnloadLeft/Right bLaneSeen AND NOT lane entry      yes - bLaneSeen is a
                                                     step-local latch; exit
                                                     belt clears the entry
  TurnBack         iAtLoad                           yes - table rests at load

Tests (Factory I/O 1x). Selector, Start, Stop, Reset and E-stop were
operated by forcing FIO.iAuto/iStart/iStop/iReset/iEmergencyStop from the
watch list (panel buttons too small to hit reliably); Tipp steps by the
HMI Step button; the panel Start was clicked directly in test 5.
   1 PASS  Low box stepped Idle..Release..Feed..Load..Turn..UnloadRight..
           TurnBack..Idle in Tipp; tall box (bTall TRUE) went UnloadLeft.
           No F06.
   2 PASS  Step pressed 0.8 s into Turn and 1 s into FeedToTurntable:
           ignored, the pause still came.
   3 PASS  30 s at the pauses of Release, Load, Turn, UnloadRight, TurnBack
           (and 30 s HOLD in Feed, test 6): no fault, nothing moved, next
           box held behind At entry, table stayed. Not separately waited:
           Idle and the Tipp pause of FeedToTurntable.
   4 PART  UnloadRight advanced on a press after 30 s. UnloadLeft late
           press not done in Tipp (that box finished in Auto, test 6).
   5 PASS  Tipp -> Auto paused in Turn: HOLD 30 s, panel Start resumed,
           UnloadRight, TurnBack, next cycle ran normally.
   6 PASS  Tipp -> Auto 1 s into FeedToTurntable: HOLD 30 s, no F01;
           Start resumed, tall box to the left lane.
   7 PASS  Tipp -> Hand with the box on the table: eState Idle (RESET);
           Auto + Start refused until the box was cleared in Hand.
   8 PASS  E-stop in Tipp mid-Feed: eMode Off, all off incl. exit belts,
           Idle; after release nothing moved (back to Tipp, Idle, ready).
   9 PASS  Table at unload with bin on it, iAtLeftEntry forced TRUE, Load
           held: oLoad off, bBlkLoad up. Force removed, Load then unloaded.
  10 PASS  Turn pressed with iAtLeftEntry forced: rejected (Rejected lamp);
           force removed: table did not start; next press accepted.
  11 PASS  ~175 s Auto (~13 boxes), wAlarmsEver 0 (no F06 wrong side, no
           timeouts), all *Seen flags FALSE. Stop: box finished, Idle,
           belt run-on. E-stop mid-cycle: all off, Idle, nothing restarts.
  All forces released at the end ("Program loaded", no F).
- Build: 0 errors, 1 old warning (C0373 Modbus device). Downloaded with
  boot application update.
- Soft PLC demo stopped again (~2 h); service start needs admin rights.

Open issues (after Session 9)
- Test 4 UnloadLeft late press in Tipp, 30 s wait at the Tipp pause of
  FeedToTurntable and at Idle: not run separately.
- Panel buttons in the scene are hard to hit from the shared screen;
  tests used forces. Repeat 5-8 with the real panel when convenient.
- Hold-to-run survives closing the HMI; Session 7 items still open.

## 2026-11-19  Session 10 – acknowledge, lamps, counters, ISA-101 HMI

Built
- FB_Faults: acknowledge word wAck. Reset (rising edge, E-stop released):
  F01-F06 cleared (retry); F07-F12 with cause present and not yet
  acknowledged -> acknowledged (stays, still stops the cell); cause gone ->
  fault and its wAck bit cleared. An acknowledged fault whose cause goes
  away needs one more Reset. F09 same rules, drives yellow only.
  New outputs bRedBlink, bRedSteady, bResetUseful, wCause; wAlarmsEver is
  now an output, bClearEver an input. Watchdog ET/PT arrays for the HMI.
- E-stop latch alarm bEStopAlarm: set while FIO.iEmergencyStop is FALSE,
  cleared by Reset after release. In bFaultActive (Start refused), on the
  alarm page, not in nFirstFault. Hand works after release, before Reset.
- FB_Outputs section g "Lamps" (no interlocks), one 1 Hz generator:
  green steady = running, blink = Auto ready (bStartAllowed);
  yellow = Hand or Tipp or F09; red blink = unacknowledged A/B or E-stop
  alarm, steady = A/B all acknowledged; Start light = Auto ready or
  bTippReady; Stop light blink = stop request, steady = stopped, off while
  running or a Tipp step moves; Reset light blink = Reset would change
  something; lamp test 2 s after PLC start.
- FB_ModeManager.bStartAllowed (the one "Start would be accepted" rule).
- FB_Sequence counters nTotal/nTall/nShort (count when an unload step
  completes), HMI reset button; nTotal -> FIO.oCounter. oCounter is now
  WORD (FIO.st added to src) -> warning C0373 gone.
- FB_HandControl: T_HAND_MAX 20 s per hold-to-run press, then a new press
  is needed; hint "Button held longer than 20 s - release it and press
  again"; bHoldExpired.
- FB_HmiData (new): words for the pages (mode, cell state, table, alarm
  rows with FIRST marker and [acknowledged], watchdog lines, ever list).
- HMI: VIS_Overview (start page, TargetVisu + WebVisu), VIS_Alarms,
  VIS_Manual, VIS_Diagnostics with a navigation bar, status fields and an
  alarm banner. Grey ISA-101 style, colour only for abnormal states, no
  green. VIS_Hand removed. HMI Reset button on the alarm page
  (PLC_PRG.bHmiReset, ORed with FIO.iReset).

Tests (panel inputs forced from the watch list as before)
   1 PASS  Lamp rules in Auto ready, running, Tipp ready, Tipp step,
           Hand with alarms, stop request (Stop blinking).
   2 PASS  F07: red+Reset blink; Reset with cause -> red steady,
           [acknowledged], cell frozen; cause removed -> nothing clears,
           Reset light blinks; Reset clears, cycle resumes.
   3 PASS  F01 (iAtTurnEntry forced FALSE): one Reset cleared, step
           retried. Afterwards an F05 in UnloadRight (box disturbed by the
           forced sensor); recovered with scene reset, Hand, Reset.
   4 PASS  E-stop: Off, all off, alarm row blinks; after release Start
           refused, Hand belt worked; Reset cleared, Start accepted.
   5 PASS  F09 while running: green and yellow on, red off; acknowledge
           and second-Reset rule as for F07.
   6 PASS  Green/Reset and Stop/Reset sampled together: always same state
           (one generator). Watch refresh too slow for a clean 10 s trace.
   7 PASS  Alarm page: exact texts, E-stop first, FIRST on the first fault.
   8 PASS  Right exit belt dropped at ~20 s with hint; new press ran it.
   9 PASS  Total = Tall + Short; FIO.oCounter = nTotal. Factory I/O
           display itself not read (too small on screen).
  10 PASS  wAlarmsEver cleared, 12 boxes in Auto (7 tall, 5 short),
           wAlarmsEver 0 at box 11; Stop finished the box, Idle; E-stop needs
           Reset before Start (test 4).
  All forces released at the end ("Program loaded").
- Build 0 errors, 0 warnings. Downloaded, boot application created.

Open issues (after Session 10)
- Lost visualization client detection not implemented: no reliable,
  testable signal found in this setup; the 20 s hold limit is the
  safeguard for a hold-to-run button left pressed.
- Cycle time now ~23 s per box (was ~13 s in Session 9). Not analysed.
- Lamp test at PLC start not watched (would need a PLC restart).
- Visu colours had to be written in the editor's explicit-colour format;
  named style colours were ignored on import.

## 2026-11-19  Session 10 follow-up – cycle time (Part A)

Question: a box takes ~23-25 s; Session 9 noted "~13 s". Regression?
- Factory I/O time scale: button off = 1x (checked after the scene restart;
  the state during Sessions 9/10 can no longer be seen).
- Measured with a CODESYS script sampling the online values (eState only,
  ~0.2 s resolution), 10 boxes in Auto at 1x, bClearEver before the run:

    step / value            this run          Session 7
    tMaxF01 FeedToTurntable 12.22 s           13.32 s
    tMaxF02 Load             3.32 s            3.38 s
    tMaxF03 Turn             2.33 s            2.38 s
    tMaxF04 TurnBack         2.33 s            2.38 s
    tMaxF05 unload           3.57 s            3.62 s
    Idle per box            <0.2 s (1 scan; seen in 2 of 10 samples)
    Release per box          1.0 s  (= T_ENGAGE, next box already staged)
    FeedToTurntable mean    12.1 s
    box-to-box cycle        24.6-25.1 s, mean 24.8 s
  wAlarmsEver 0, lanes correct (9 tall / 6 short in the first 15-box run).
- Feeder staging works in RUN: iAtEntry TRUE during Turn / Unload /
  TurnBack in every cycle, Release only runs the 1 s over-run, it never
  waits for a box.
- git diff 78ebc60..HEAD (FB_Sequence, FB_Outputs, FB_ModeManager), changes
  that touch RUN: step logic moved into "CASE sets bTransReady/eNext, one
  jump block" (same conditions as before); tonEngage gated with
  RUN/TIPP (always TRUE in RUN); bStartAllowed and the Start condition gained
  "NOT bFaultActive AND bEStop" and the mid-cycle resume; exit belts run in
  Tipp too; lamps and counter (indication only). None changes a step time
  or a transition in RUN.
Cause: no regression. The cycle is strictly serial and its length is the
sum of the step times, which are the same as in Session 7 (sum of the
Session 7 maxima is already ~25 s, FeedToTurntable alone ~12 s). The
"~13 s" in the Session 9 notes ("~175 s, ~13 boxes") was an estimate and
cannot be reached at 1x with this sequence (it would fit a 2x time scale).
No code changed; timeouts and interlocks untouched.

## 2026-11-19  Session 11 – reset and recovery

Part A (cycle time) is in the entry above: no regression, 24.8 s/box at 1x,
committed separately (44f15b4).

Recovery rules (B1)
- A class A or B fault (FB_Faults.bStopFault) clears bRunning at once and
  latches FB_ModeManager.bRecoveryNeeded. The E-stop alarm and F09 do not.
- Reset only clears / acknowledges alarms (F01-F06 cleared, F07-F12 by the
  Session 10 acknowledge rule). It never continues a step: the sequence
  stays in its step in HOLD (conveyors and rollers off, Turn as the step
  commands it). The Session 7 rule "Reset retries F01-F06" is gone.
- While frozen (fault active) the sequence also keeps Turn as the step
  commands it (before: all commands off, so a table at unload swung back
  as soon as the box was taken away).
- Start in Auto with bRecoveryNeeded: at home -> bFreshStart: sequence to
  Idle, ClearCycle, fresh cycle; not at home -> refused. Without
  bRecoveryNeeded the old rules stay (fresh from Idle at home, or continue a
  cycle held after Tipp).
- Tipp: a Step press with bRecoveryNeeded does the same (home -> fresh from
  Idle, the same press takes the first step; not home -> refused). With
  bRecoveryNeeded the Tipp step actions do not run (HOLD).
- Hand and Off (E-stop) reset the sequence to Idle and clear bRecoveryNeeded.
- FB_ModeManager d) (selector to Manual while frozen) removed: obsolete.

Hand (B2, B4)
- Entering Hand: bTurnReq := FIO.oTurn (edge of bHandActive), so a table at
  unload stays there; the operator returns it with Turn or Home.
- Home button (Grundstellungsfahrt, fbHand.bHmiHome): in Hand, table not at
  load AND no box on the table, both lane entries clear, nothing at the
  turntable entry -> Turn request off, table returns. Otherwise refused;
  the reason is shown (sHomeMsg): not in Hand / already at load / box on
  table / box on a lane entry / box at turntable entry.
- Manual page: sRollerInfo shows "Rollers blocked: table position unknown
  (between positions)" or "... both positions (F10)" in Hand.
- Overview: "recovery needed: clear the cell, then Start from home" while
  bRecoveryNeeded (yellow field). Cell state text and hints name the
  recovery too.

Latch inventory (B3) - from the code. Paths into Idle: N = normal end
(TurnBack -> Idle), F = fresh start after a fault, H = entering Hand
(also Tipp -> Hand), E = E-stop (mode Off).

  variable              block            set                         cleared                          N F H E
  bTall                 FB_Sequence      iHighBox in Release/Feed    ClearCycle                       y y y y
  bLaneSeen             FB_Sequence      lane entry in Unload        every jump + ClearCycle          y y y y
  bEngaged, tonEngage   FB_Sequence      Release, At entry + 1 s     every jump + ClearCycle          y y y y
  bReadyPrev, bTippReady,
  bTransReady, bStepActive FB_Sequence   each scan                   ClearCycle                       y y y y
  bTallF06 (F06 height) FB_Faults        iHighBox in Release/Feed    eState=Idle OR bCycleCleared     y y* y y
  bLowSeen (F12)        FB_Faults        iLowBox in Release/Feed     eState=Idle OR bCycleCleared     y y* y y
  bLeftOwned/RightOwned FB_Outputs       roller on + lane sensor     table leaves unload / sensor off  - (always FALSE at home)
  bTurnReq              FB_HandControl   Turn tap / Hand entry=oTurn  outside Hand, Turn tap, Home     n/a (Hand only)
  tonHold* (20 s)       FB_HandControl   button held                 button released / not Hand       n/a
  bFeedDone             FB_HandControl   box left At entry           Feeder released / not Hand       n/a
  bLastTall/Measured    FB_HandControl   curtain                     never (display only)             -
  wAlarms, wAck         FB_Faults        detection / Reset           Reset rules                      not cycle data
  nFirstFault           FB_Faults        first new alarm             wAlarms = 0                      not cycle data
  bEStopAlarm           FB_Faults        E-stop pressed              Reset after release              not cycle data
  bStopRequest          FB_ModeManager   Stop / selector off Auto    Idle, fault, E-stop, Start       y y y y
  bRunning              FB_ModeManager   Start                       Idle+stop, fault, E-stop         -
  bRecoveryNeeded       FB_ModeManager   class A/B fault             fresh start, Hand, Off           -
  bRunOnAllowed, tofExit FB_Outputs      cycle running / Tipp        E-stop (run-on is intended)      not cycle data
  nTotal/nTall/nShort   FB_Sequence      unload step completes       HMI Reset counters only          by design
  wAlarmsEver, tMax*    FB_Faults        diagnostics                 bClearEver                       by design
  *Seen (blocked)       FB_Outputs       diagnostics                 bClearDiag                       by design
  (*) fixed in this session: a fresh start goes Idle -> Release in the same
  scan, so FB_Faults never saw eState = Idle and kept the old F06 height and
  F12 "low seen" -> new output FB_Sequence.bCycleCleared clears them.
- ClearCycle (new METHOD of FB_Sequence) is the one place that clears the
  cycle data; called on normal end, fresh start and RESET (Hand/Off).
- Other survivors found and fixed: Hand Turn request reset to FALSE on
  entering Hand (table swung back, B2); FREEZE dropped Turn (table swung
  back when the box was removed); FREEZE kept bEngaged across a freeze
  (harmless with retry, now cleared by ClearCycle on the fresh start).

Tests (B5) - run by CODESYS scripts (force / unforce / write / read through
the online API, logged with timestamps); Hand clearing through the HMI
variables (hold-to-run buttons written TRUE/FALSE). After each recovery 5
clean cycles with wAlarmsEver = 0, no PLC restart, no scene reload except
where noted. Panel buttons forced as before.
   1 PASS  F01-F12, each provoked and recovered (remove cause, Reset ->
           HOLD and nothing moves, Start refused while not home, clear the
           cell in Hand, Home, Auto + Start = fresh start), 5 clean cycles:
           F01 iAtTurnEntry forced FALSE in Feed (25.0 s)
           F02 iAtTurnEntry forced TRUE in Load (test 4)
           F03 iAtUnload forced FALSE in Turn (5.0 s)
           F04 iAtLoad forced FALSE in TurnBack: table at load, empty ->
               home at once -> Start = fresh start
           F05 both lane entries forced FALSE in Unload (7.0 s, test 3)
           F06 opposite lane entry pulsed in Unload. First try: the box was
               frozen half on the lane, no sensor saw it, Home was accepted,
               the table came back with it and the next cycle got F02 (scene
               reset needed). Repeated with the clearing routine running the
               roller >= 3 s at unload: PASS.
           F07 iHighBox TRUE / iLowBox FALSE in Feed (test 2)
           F08 iAtFront forced TRUE in Release, Reset with cause = acknowledged
           F09 iAtLeftExit TRUE: warning, cycle kept running, no recovery
               latch, cleared by Reset after the cause, 5 cycles without restart
           F10 iAtUnload TRUE at load: all outputs off, recovered
           F11 FIO.iFioRunning forced FALSE 1 s (signal forced, simulation not
               really stopped), recovered
           F12 curtain forced FALSE while the box passed: F12 when it reached
               the turntable entry, Reset with cause = acknowledged, cleared
               after Load in Hand
   2 PASS  F07 Reset with cause: wAck set, entry/feeder off, nothing moved 4 s;
           cause gone + Reset: cleared, still HOLD, nothing moved.
   3 PASS  F05 at unload, box gone into the lane: Reset -> HOLD, table stayed
           at unload 5 s (Turn kept); Start refused (not home); Hand, Home ->
           table returned; Auto + Start = fresh cycle.
   4 PASS  Tall box frozen in Load (F02, bTall/bTallF06/bLowSeen TRUE), cleared
           in Hand, fresh start: bTall, bTallF06, bLowSeen FALSE. Next boxes:
           tall -> left, tall -> left, short -> right, no F06.
   5 PASS  Entering Hand with the empty table at unload: bTurnReq = TRUE from
           oTurn, nothing moved 5 s, hint "Table at unload - tap Turn again".
   6 PASS  E-stop in Feed: Off, outputs off; after release nothing moved,
           Start refused (E-stop alarm); Reset, clear, Start: 2 clean cycles.
   7 PASS  Tipp: F02 in Load -> Reset: HOLD (Tipp actions off), Step refused
           while not home, nothing moved; Hand cleared it. F04 in Tipp ->
           home with recovery -> Step = fresh start (Idle -> Release in the
           same press). Hand: F10 blocks the right belt, Reset, belt runs.
           (A first Tipp run was invalid: the script forced iAtTurnEntry in
           FeedToTurntable instead of Load, the step jumped early and gave an
           F01 later. Not a program fault.)
   8 PASS  F07 then F08 1 s later: nFirstFault = 7, wAlarms = 16#C0.
   9 PASS  Tipp paused in Turn -> Auto: HOLD, no recovery; Start continued to
           UnloadLeft (tall box), 3 clean cycles.
  10 PASS  10 boxes in 248 s (24.8 s/box, = Part A), wAlarmsEver 0, lanes
           correct; Stop during TurnBack: box finished, Idle.
  HMI: Manual page Home button shows "Home: table is already at the load
  position" (yellow) when pressed at home. Overview recovery text checked as
  variable value only (fbHmi.sRecovery), not looked at on the page.
  All forces released ("Program loaded", get_forced_expressions empty).
- Build: clean all + build, 0 errors, 0 warnings. Downloaded, boot
  application created. After the download Factory I/O lost the Modbus
  connection; reconnecting only worked after a PLC Stop/Start.

Open issues (after Session 11)
- A box frozen half on a lane entry is seen by no sensor: Home accepts and
  the table returns with it (F06 test). The operator must look before Home.
- A box left on the entry conveyor after a fault is not part of the home
  check (no sensor along the conveyor). If the operator does not flush it,
  the fresh start can give it the height of the next box. Clear the entry
  conveyor (Load in Hand) before Start.
- Spec section 7 ("Cleared by") is not in the repo; recoveries followed the
  rule above.
- F11 tested by forcing iFioRunning, not by stopping the simulation.

## Summary of all sessions (as of 2026-11-20)

Session 1 – Tools. We installed TwinCAT 3 and Factory I/O and got the
two talking over Modbus TCP. The main lesson was that TwinCAT puts its
Modbus addresses at 32768, not 0; once that was found, a PLC signal
moved a conveyor in the simulation for the first time.

Session 2 – Getting to know the machine. We watched the Sorting by
Height scene, listed every sensor and actuator, and wrote the first
version of the functional specification: what the machine must do,
before writing any code.

Switch to CODESYS. No university licences were available, and the
laptop's network card can't run EtherCAT, so we moved from TwinCAT to
CODESYS. Its programming style is closer to Siemens TIA Portal, the
likely next platform. We set up the soft PLC, the network and the
Modbus connection again from scratch.

Sessions 3-4 – Structure and first sequence. We split the program into
four blocks (modes, faults, sequence, outputs), drew the sequence as an
SFC before coding it, and got boxes sorted by height. Boxes jammed and
went to random sides until we let in only one box at a time
(singulation), so the box that is measured is always the box that is
sorted.

Session 5 – Start and Stop. The machine is now operated from its own
buttons. Stop finishes the box in progress and ends with the table at
home; the E-stop stops everything at once.

Session 6 – Interlocks. We added the rules that stop the machine from
doing anything dangerous, for example turning the table while rollers
run or with a box half on it. They sit just before the outputs, so they
protect the machine whatever gives the command.

Session 7 – Fault detection. The machine now notices when something
goes wrong: a box that doesn't arrive, a table that doesn't turn,
impossible sensor readings. There are eleven faults, each with a
measured time limit, and the machine stops in a safe way and remembers
which fault came first.

Session 8 – Hand mode. We worked on the manual mode of the machine: the
operator can move each conveyor, roller and the table from an HMI page,
and every interlock still applies. A follow-up (8b) made it practical
with a mouse: neighbouring belts now run together at a hand-over, and
the feeder lets in one box per press.

Session 9 – Step mode (Tippbetrieb). The operator can now walk through
the automatic cycle one step at a time with Start. Each step does its
movement and then waits; nothing moves or trips while waiting, and the
cycle can be continued in Auto.

Session 10 – Lights and HMI. The stack light and panel lights now show
the machine's state, errors can be acknowledged, and the E-stop needs a
Reset before restarting. The bare test page became a proper four-page
HMI (overview, alarms, manual, diagnostics) in a grey high-performance
style, with box counters. A follow-up measured the cycle time: about
25 s per box at normal speed. That's not a bug but the sum of the
steps, which run one after another.

Session 11 – Reset and recovery. After any fault the machine can get
back to work without restarting the PLC or the scene. Reset never moves
anything; after a fault the cell is cleared in Hand and Start begins a
fresh cycle from home. All remembered data is now cleared in one place,
which fixed a hidden bug where an old box's height carried into the
next cycle.

Where we stand: the machine works in Auto, Hand and Tipp, detects and
recovers from every fault, and has a working HMI. Open before the
acceptance run (Session 12): deciding the throughput target (the spec
asks for 4 boxes per minute, the machine does about 2.4), and a flush
step so a box left on the entry conveyor after a fault can't be given
the wrong height.

## 2026-11-23  Session 12 – Factory acceptance test (stage1-fat-1)

The FAT of tag stage1-fat-1 was run from 2026-11-21 to 2026-11-23 against
`docs_VRVC/FAT-protocol.md` (written before the run), Factory I/O at 1x,
nothing fixed during the run. Result: 65 of 66 tests run, 64 passed, 1
failed (T13g), T13h not run, 3 deviations (D1, D3, D4) for the user to
decide. 41 rows used forced panel inputs and are to be repeated with the
real buttons (list in the protocol summary). Evidence:
`docs_VRVC/fat-evidence/`.

Failure T13g (R8.7): after an E-stop in an unload step the box can stay
on the table between the front and the lane entry, where no sensor sees
it. The table swings back, `bHomePosition` is TRUE, and Reset and Start
are accepted. The next Load then pushes against the hidden box, which
ends in F02. The reaction is safe, but the spec asks for 'not home, Start
refused'. The run-1 failures of T13b and T13f fit the same mechanism.

### Measurements (FAT, 1x)

| Quantity | Value | Source |
|---|---|---|
| Cycle time, box to box (unload completion to the next), min / avg / max | 24.542 / 24.841 / 25.916 s (last 24.612 s), `nCycles` = 99 | T01/T02, 100 boxes |
| Throughput | 2.4 boxes/min (100 boxes in 2497 s incl. the 15 s flush = 2.40/min) | T01/T02 |
| Cycle time on later runs (HMI, after T73) | min 24.5 / avg 24.8 / max 25.9 s, n = 71 | T67 Overview |
| Step max: FeedToTurntable (timer F01) | 13.166 s | `tMaxF01`, T01 |
| Step max: Load (F02) | 3.385 s | `tMaxF02`, T01 |
| Step max: Turn (F03) | 2.391 s | `tMaxF03`, T01 |
| Step max: TurnBack (F04) | 2.394 s | `tMaxF04`, T01 |
| Step max: UnloadLeft/Right (F05) | 3.637 s | `tMaxF05`, T01 |
| Exit sensor longest TRUE (F09 timer) | 2.067 s | `tMaxF09`, T01 |
| Flush | T_FLUSH 15 s; last sample in Flush 14.941 s (50 ms sampling) | T71 |
| T_ENGAGE (feeder over-run in Release) | 1 s (constant, `FB_Sequence`); not measured separately | source |
| iHighBox pulse length | min 0.769 s, last 0.772 s (F07 limit 200 ms skew) | `tMinHighPulse`, T01 |
| Timeout F01 box to turntable | 25 s; tripped 24.1 s after the force (+0.3-0.9 s step start) | T4.01 |
| Timeout F02 load | 7 s; tripped 6.6 s after the force (+0.4 s) | T4.02 |
| Timeout F03 turn | 5 s; 4.8 s after the force | T4.03 |
| Timeout F04 return | 5 s; 3.1 s after the force, 1.9 s into the step | T4.04 |
| Timeout F05 unload | 7 s; 7.1 s after the force | T4.05 |
| Timeout F07 height implausible | 200 ms | source, T4.07 |
| Timeout F09 exit blocked | 4 s | source, T4.09 |
| Hand hold limit `T_HAND_MAX` | 20 s | source |
| Exit belt run-on `T_EXIT_RUNON` | 13 s | source |
| Lamp blink period | about 1.05 s (0.52 s half period, one 500 ms generator) | T56 |

Margins: every measured step uses about half of its timeout or less
(13.2 of 25 s, 3.4 of 7 s, 2.4 of 5 s, 3.6 of 7 s, 2.1 of 4 s).

## 2026-11-25  Session 13 – FAT rerun on stage1-fat-2 (T13g fix)

Fix for T13g (R8.7): `FB_ModeManager` now has a latch, `bTableSuspect`. It is set when a cycle stops in a table step (Load, Turn, UnloadLeft, UnloadRight, TurnBack) through an E-stop, a stop fault, or a Tipp step left unfinished. While it is set, the cell is not home, and Start and Home are refused with hints (`FB_HandControl`). It clears in Hand after the table has been at unload with Turn on and a roller running for 3 s, so a hidden box is pushed off the table. Commit 73bf2a1, tag `stage1-fat-2`.

Rerun as the FAT rules require: T01 from 0, then every block touching the changed code (T1x, T2x, T3x, T4x, T5x, T7x). All passed, no new deviation. T13g now gives 'not home, Start refused' and is cleared in Hand. T13h, which was not run on fat-1, passed. One visible behaviour change: after F04 in TurnBack (T4.04) the cell is not home after Reset, which matches the row. Details and evidence: `docs_VRVC/FAT-protocol.md`, section "Rerun on stage1-fat-2", and `docs_VRVC/fat-evidence/fat2_*`.

### Measurements (stage1-fat-2, 1x)

| Quantity | Value | Source |
|---|---|---|
| T01 | 100 boxes in 2500 s, 44 tall / 56 short, 0 faults, 0 wrong lanes | fat2 T01 |
| Cycle time min / avg / max | 24.550 / 24.884 / 25.807 s, `nCycles` 99; 2.4 boxes/min | fat2 T01/T02 |
| Step max FeedToTurntable / Load / Turn / TurnBack / Unload | 13.001 / 3.390 / 2.385 / 2.391 / 3.684 s | fat2 T01 |
| Exit sensor longest TRUE (F09 timer) | 1.994 s | fat2 T01 |
| iHighBox pulse min | 0.769 s | fat2 T01 |
| F01 / F02 / F03 / F04 / F05 after the force | 24.4 / 6.5 / 4.8 / 3.4 / 6.6 s | fat2 T4x |
| F07 / F09 / F12 | 0.38 s / 4.2 s / 6.5 s after the cause | fat2 T4x |
| Flush, last sample in Flush | 14.823 s (T_FLUSH 15 s) | fat2 T71 |
| Exit belt run-on after Stop | 12.3 s after Idle (T_EXIT_RUNON 13 s from the stop) | fat2 T11 |

Still open for the user: D1, D3, D4, and repeating the forced-input rows with the real panel buttons.


## 2026-11-26  Session 14 – D3/D4 implemented, FAT stage1-fat-3 (run A)

User decisions on the FAT deviations: D1 Hand couplings accepted, spec to be amended (`spec-change-notes.md`). D3: show the time in the alarm rows. D4: count at the exits, plus an in-count at At entry and a check.

Implementation (commit 1e5d35c, tag `stage1-fat-3`):
- `FB_Faults`: new method `Clock()` (SysTimeRtc, local time `hh:mm:ss`), `aTime[0..13]` stamped on the rising edge of each alarm and on the E-stop latch.
- New warning F13 (bit 12, class C): `bCountMismatch` for 3 s; Reset clears it and re-syncs the in-count.
- `FB_Sequence`: `nTotal`/`nTall`/`nShort` count on the rising edge of the exit sensors, `nIn` on At entry, `nInCell` = in - out. `bAtRest` = Auto, stopped in Idle at load, all outputs off, no box on any sensor except At entry. `bCountMismatch` = at rest and in cell <> box at At entry.
- `FB_HmiData` and the pages: rows show the time; the warning banner names the warning; the Overview shows 'In cell N   (in X / out Y)'.
- Library SysTimeRtc 3.5.22.0 added. Compile pitfalls: `s` is a reserved identifier; the calls must be qualified (`SysTimeRtc.`); the parameters are VAR_IN_OUT (pass variables, not ADR).

Run A (01:38-03:31): T57b, T68 and T60b passed. T01 from 0 passed. T4x was cut short by an unprovoked F05 and a gap in the test script (`clear_cell` could not clear the left lane entry), then by the 2 h demo limit. Script fixed; run B prepared (`fat-tools/scen_fat3b.py`).

### Measurements (stage1-fat-3, 1x)

| Quantity | Value | Source |
|---|---|---|
| T01 | 100 boxes in 2517 s, 51 tall / 49 short, 0 alarms, 0 wrong lanes | fat3 T01 |
| Cycle time min / avg / max | 24.537 / 24.959 / 27.095 s, `nCycles` 99; 2.4 boxes/min | fat3 T01/T02 |
| Step max F01 / F02 / F03 / F04 / F05 timers | 14.348 / 3.524 / 2.403 / 2.754 / 4.393 s | fat3 T01 `tMaxF0x` |
| Exit sensor longest TRUE (F09 timer) | 2.063 s | fat3 T01 |
| iHighBox pulse min | 0.770 s | fat3 T01 |
| Exit count after the unload-step end | 6.4-6.5 s (5 boxes) | T57b |
| Boxes in cell while running | 0-2 | T01, T57b |
| F13 after the injected mismatch | 3.1 s (T_F13 3 s) | T68 |
| Alarm time vs PC clock | F07: same second; E-stop: within 1 s | T60b |
| F01 after the force | 24.1 s | fat3 T4.01 |

Note on F05: in T01 the F05 timer reached at most 4.393 s of 7 s, against 3.684 s on fat-2. One unload on fat-3 was slower than any earlier one, so the table/lane transfer has occasional slow passes in the simulation. Together with the unprovoked F05 in T4.01, this is worth watching in run B. The new diagnostics on a failed 5-cycle check will show which lane entry is involved.

### Run B (2026-11-26, 17:04-18:33)

- T4.01 is now provoked by holding the entry conveyor off. Masking `iAtTurnEntry` let the box run onto the table and straddle both table sensors, which cannot be cleared in Hand (by design).
- A Factory I/O scene reset does not remove items jammed on the table. Reloading the built-in scene (Home > Scenes) does, and the Modbus driver mapping stays.
- All T4x fault rows behaved as specified. Measured: F01 24.4 s, F02 6.9 s, F03 4.6 s, F04 4.6 s, F05 6.9 s, F09 4.2 s, F12 6.9 s after the cause.
- Flush 14.905 s; T73 10 of 10 in the correct lane; hold limit 19.9 s; exit belts off 12.6 s after Idle (T11).
- Findings:
  - A second unprovoked F05 (UnloadRight, box between the table front and the lane entry).
  - F13 comes up after every Hand clearing that leaves a box mid-lane. After a Reset re-sync, it can come back once that box reaches the exit, so a fix is proposed.
  - Yellow lamp on at 'E-stop released, not reset', probably F13.

### Run C on stage1-fat-4 (2026-11-26, about 19:06-21:11)

- F13 option b: only missing boxes (in cell > expected) raise F13; a negative balance at rest is re-synced silently. T68b confirms it (no F13, balance back to the staged box).
- T57b on fat-4: exit count 5.4-6.7 s after the unload-step end; boxes in cell 0-2.
- T52b: after an E-stop at rest with a balanced count, the yellow lamp stays off. Run B's yellow was a real F13, so that open point is closed.
- T1x passed up to T13e; T11 again 12.6 s.
- T13f: a box stuck on the right lane entry; the right exit belt and Unload could not move it. Same place as both unprovoked F05, so this looks like a simulation jam at the table/right-lane transfer. To check in Factory I/O at the next start.
- Tooling: `clear_cell` now also clears both lane entries and runs both exit belts 10 s; `fg.ps1` retries focus; `download_boot.py` and `build_compile.py` split build and download.

### Run C2 on stage1-fat-4 (2026-11-27, 10:21-13:07)

- All deferred tests passed: T13a-h (T13f recovery included), T01 100/100 (61 left, 39 right), T4.01-T4.13.
- T01: 24.8 s/box, F05 timer max 3.69 s (fat-3 had 4.39 s); no unprovoked F05 after the scene reload, so open point 1 is closed as a simulation jam.
- F13 once in T13c: a box counted in, then held on the feeder/entry joint by the E-stop. Correct per spec.
- Tooling: the PLC can be restarted without the user via UI Automation on the tray icon (overflow button, icon, Apps key, Start PLC, OK on the notice). After a restart the device now asks for a user login once.

