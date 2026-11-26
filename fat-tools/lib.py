def st(): return unicode(rd("state")).split(".")[-1]
def trace(label, until, tmo, quiet=False):
    t = time.time(); last = None
    while time.time() - t < tmo:
        s = st()
        if s != last:
            if not quiet: log("%s: state %s  (alarms=%s)" % (label, s, rd("alarms")))
            last = s
        if until(): return True
        time.sleep(0.1)
    log("TIMEOUT trace %s (state %s)" % (label, st())); return False
def outs():
    v = [unicode(x) for x in oa.read_values(["FIO.oFeederConveyor","FIO.oEntryConveyor","FIO.oLoad","FIO.oUnload","FIO.oTurn","FIO.oLeftConveyor","FIO.oRightConveyor"])]
    return "".join("1" if x == "TRUE" else "0" for x in v)
def lamps():
    v = [unicode(x) for x in oa.read_values(["FIO.oGreenLight","FIO.oYellowLight","FIO.oRedLight","FIO.oStartLight","FIO.oStopLight","FIO.oResetLight"])]
    return "".join("1" if x == "TRUE" else "0" for x in v)
def lamp_pattern(n=16, dt=0.12):
    """sample the lamps n times; per lamp: '1' steady on, '0' off, 'B' blinking"""
    S = []
    for k in range(n):
        S.append(lamps()); time.sleep(dt)
    res = ""
    for i in range(6):
        col = set(s[i] for s in S)
        res += "B" if len(col) > 1 else col.pop()
    return res   # order G Y R Start Stop Reset
CY = "PLC_PRG.fbHmi.sCycle1 PLC_PRG.fbHmi.sCycle2 PLC_PRG.fbHmi.sCycle3"
def estop_press(): force("FIO.iEmergencyStop", "FALSE")
def estop_release(): unforce("FIO.iEmergencyStop")
def alarm_rows():
    n = num("PLC_PRG.fbHmi.nRows")
    return [unicode(oa.read_value("PLC_PRG.fbHmi.aRow[%d]" % i)) for i in range(1, n + 1)]
def run_to(target, tmo=200):
    """Auto must be running: wait until eState = target."""
    return trace("to " + target, lambda: st() == target or (num("alarms") & 0x0EFF) != 0, tmo, quiet=True) and st() == target
def go_fresh():
    """clear the cell if needed, then a fresh start in Auto; returns True when running"""
    if not b("home"):
        clear_cell()
    return fresh_start()
def recover(label, allow_f12=True):
    """after a stop: start from home; a box left on the entry conveyor gives F12 in the flush -> clear in Hand, Reset, Start"""
    for k in range(3):
        if not b("home"):
            clear_cell()
        fresh_start()
        okf = trace(label + " flush", lambda: st() == "Release" or (num("alarms") & 0x0EFF) != 0, 25, quiet=True)
        if num("alarms") & 0x0800:
            snap(label + " F12 in flush", "state rm alarms first FIO.iAtTurnEntry FIO.oEntryConveyor FIO.oLoad front")
            log(label + " F12 rows: %s" % alarm_rows())
            reset(); snap(label + " Reset with box", "alarms ack rec")
            clear_cell(); continue
        if num("alarms") != 0:
            log(label + " recover: alarms=%s" % rd("alarms")); return False
        n0 = num("n")
        okb = waitfor("n", str(n0 + 1), 70)   # fat-3: counted at the exit
        log("%s recovered: fresh cycle, 1 box sorted: %s" % (label, okb)); return okb
    return False
def stop_cell(label="stop"):
    if b("run"):
        press_nc("FIO.iStop")
        trace(label, lambda: st() == "Idle" and not b("run"), 45, quiet=True)
