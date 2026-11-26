exec(io.open(D + r"\lib.py", encoding="utf-8").read())
log("=== stage1-fat-3 T01 precondition: empty cell")
snap("after PLC restart", "mode state home PLC_PRG.fbModes.bTableSuspect alarms estop ever n FIO.iFioRunning FIO.iAtEntry FIO.iAtTurnEntry front atload")
log("rows %s" % alarm_rows())
force("FIO.iAuto", "TRUE"); wait(0.3); reset(); reset()
clear_cell(); force("FIO.iAuto", "TRUE"); reset()
snap("precondition", "mode alarms home PLC_PRG.fbModes.bTableSuspect FIO.iAtEntry FIO.iAtTurnEntry front atload")
if not b("home") or b("FIO.iAtTurnEntry"):
    raise Exception("PRECONDITION: cell not clear")
log("=== T01 / T02 endurance")
snap("pre", "mode state alarms FIO.iAuto FIO.iEmergencyStop FIO.iStop FIO.iFioRunning home")
to_auto(); reset(); reset()
hmi("PLC_PRG.bHmiResetCounters"); write("PLC_PRG.fbFaults.bClearEver", "TRUE"); wait(0.5)
snap("ready", "mode state rm run rec alarms ever home n")
start()
t0 = time.time(); last = None; nprev = 0; boxes = []; tallAtTurn = None; okrun = True; cellmax = -99; cellmin = 99
while time.time() - t0 < 2700:
    try:
        s = st()
    except Exception as e:
        log("READ FAILED (PLC stopped?): %s" % e); okrun = False; break
    if s != last:
        if s == "Turn":
            tallAtTurn = (rd("tall"), rd("tallf06"))
        if s in ("UnloadLeft", "UnloadRight"):
            boxes.append((s, tallAtTurn))
            ok = (s == "UnloadLeft") == (tallAtTurn[0] == "TRUE") and tallAtTurn[0] == tallAtTurn[1]
            log("box %d: %s  bTall=%s bTallF06=%s  %s" % (len(boxes), s, tallAtTurn[0], tallAtTurn[1], "ok" if ok else "MISMATCH"))
        last = s
    a = num("ever")
    if a != 0:
        log("FAULT: wAlarmsEver=%s alarms=%s state=%s" % (rd("ever"), rd("alarms"), s)); okrun = False; break
    if not b("run"):
        log("UNPLANNED STOP: bRunning FALSE in %s" % s); okrun = False; break
    c = num("PLC_PRG.fbSeq.nInCell"); cellmax = max(cellmax, c); cellmin = min(cellmin, c)
    if num("n") >= 100:
        break
    time.sleep(0.15)
el = time.time() - t0
snap("T01 end after %.0f s" % el, "mode rm run rec n nt ns ever alarms FIO.oCounter")
snap("T02", CY + " PLC_PRG.fbSeq.tCycleMin PLC_PRG.fbSeq.tCycleAvg PLC_PRG.fbSeq.tCycleMax PLC_PRG.fbSeq.tCycleLast PLC_PRG.fbSeq.nCycles")
snap("tmax", "PLC_PRG.fbFaults.tMaxF01 PLC_PRG.fbFaults.tMaxF02 PLC_PRG.fbFaults.tMaxF03 PLC_PRG.fbFaults.tMaxF04 PLC_PRG.fbFaults.tMaxF05 PLC_PRG.fbFaults.tMaxF07 PLC_PRG.fbFaults.tMaxF09 PLC_PRG.fbFaults.tMinHighPulse PLC_PRG.fbFaults.tHighPulse")
mm = [x for x in boxes if not ((x[0] == "UnloadLeft") == (x[1][0] == "TRUE") and x[1][0] == x[1][1])]
log("T01 RESULT: okrun=%s boxes=%d left=%d right=%d mismatches=%d" % (okrun, len(boxes), sum(1 for x in boxes if x[0] == "UnloadLeft"), sum(1 for x in boxes if x[0] == "UnloadRight"), len(mm)))
log("lamps while running G Y R St Sp Rs = %s" % lamp_pattern())
press_nc("FIO.iStop")
trace("stop", lambda: st() == "Idle" and not b("run"), 40)
snap("stopped", "mode state rm run n ever alarms home")
log("T01 box balance while running: nInCell min %d max %d" % (cellmin, cellmax))
snap("T01 counts", "n nt ns FIO.oCounter PLC_PRG.fbSeq.nIn PLC_PRG.fbSeq.nInCell FIO.iAtEntry PLC_PRG.fbHmi.sBoxBalance")
log("T01 unload completions seen by the script: %d, exit count n: %s" % (len(boxes), rd("n")))
okr = trace("to rest", lambda: b("PLC_PRG.fbSeq.bAtRest"), 40, quiet=True); wait(5.0)
snap("T01 at rest +5 s", "PLC_PRG.fbSeq.bAtRest PLC_PRG.fbSeq.nInCell FIO.iAtEntry PLC_PRG.fbSeq.bCountMismatch alarms ever n FIO.oCounter")
log("T01 F13 at rest: %s" % ((num("alarms") & 0x1000) != 0))
