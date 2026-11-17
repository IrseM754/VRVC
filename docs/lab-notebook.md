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
