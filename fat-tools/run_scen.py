# -*- coding: utf-8 -*-
# Test runner: executes scen.py (scenario) with helper functions, logs to scen_log.txt
import os
import io, time, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
out = io.open(D + r"\scen_log.txt", "w", encoding="utf-8")
T0 = time.time()
def log(s):
    out.write(u"%7.2f %s\n" % (time.time() - T0, s)); out.flush()
app = projects.primary.active_application
oa = online.create_online_application(app)

ALIAS = {"mode": "PLC_PRG.eMode", "state": "PLC_PRG.eState", "run": "PLC_PRG.bRunning",
         "rec": "PLC_PRG.bRecoveryNeeded", "alarms": "PLC_PRG.wAlarms", "first": "PLC_PRG.nFirstFault",
         "ack": "PLC_PRG.fbFaults.wAck", "ever": "PLC_PRG.fbFaults.wAlarmsEver",
         "rm": "PLC_PRG.fbSeq.sRunMode", "home": "PLC_PRG.bHomePosition", "tall": "PLC_PRG.fbSeq.bTall",
         "n": "PLC_PRG.fbSeq.nTotal", "nt": "PLC_PRG.fbSeq.nTall", "ns": "PLC_PRG.fbSeq.nShort",
         "turn": "FIO.oTurn", "atload": "FIO.iAtLoad", "atunl": "FIO.iAtUnload", "front": "FIO.iAtFront",
         "turnreq": "PLC_PRG.fbHand.bTurnReq", "hint": "PLC_PRG.fbHand.sHint",
         "homemsg": "PLC_PRG.fbHand.sHomeMsg", "roll": "PLC_PRG.fbHand.sRollerInfo",
         "estop": "PLC_PRG.fbFaults.bEStopAlarm", "cell": "PLC_PRG.fbHmi.sCellState",
         "recov": "PLC_PRG.fbHmi.sRecovery", "tippready": "PLC_PRG.fbSeq.bTippReady",
         "stopreq": "PLC_PRG.bStopRequest", "tallf06": "PLC_PRG.fbFaults.bTallF06",
         "lowseen": "PLC_PRG.fbFaults.bLowSeen"}
def X(v): return ALIAS.get(v, v)
def rd(v): return oa.read_value(X(v))
def snap(label, vs="mode state rm run rec alarms ack first turn atload atunl front"):
    names = vs.split()
    vals = [unicode(x) for x in oa.read_values([X(v) for v in names])]
    log(label + " | " + "  ".join("%s=%s" % (n, x.replace("E_State.", "").replace("E_Mode.", "")) for n, x in zip(names, vals)))
def force(v, val):
    oa.set_prepared_value(X(v), val); oa.force_prepared_values(); log("force %s := %s" % (v, val))
def unforce(v):
    oa.set_unforce_value(X(v)); oa.force_prepared_values(); log("unforce %s" % v)
def write(v, val):
    oa.set_prepared_value(X(v), val); oa.write_prepared_values(); log("write %s := %s" % (v, val))
def pulse(v, t=0.6, on="TRUE"):
    force(v, on); time.sleep(t); unforce(v)
def press_nc(v, t=0.6):    # NC button (Stop): force FALSE briefly
    pulse(v, t, "FALSE")
def wait(s): time.sleep(s)
def waitfor(v, val, tmo=60.0, ne=False):
    t = time.time()
    while time.time() - t < tmo:
        x = unicode(oa.read_value(X(v)))
        hit = x == val or x.endswith("." + val) or x.endswith("#" + val)
        if (not hit) if ne else hit:
            log("ok %s %s %s after %.1fs" % (v, "!=" if ne else "==", val, time.time() - t)); return True
        time.sleep(0.15)
    log("TIMEOUT %s %s %s (is %s)" % (v, "!=" if ne else "==", val, oa.read_value(X(v)))); return False
def hmi(v):   # HMI tap: write TRUE, then FALSE
    write(v, "TRUE"); time.sleep(0.4); write(v, "FALSE")
def b(v): return unicode(oa.read_value(X(v))) == "TRUE"
def num(v):
    x = unicode(oa.read_value(X(v))); return int(x.split("#")[-1])
H = "PLC_PRG.fbHand."
def to_hand():
    unforce("FIO.iAuto"); write("PLC_PRG.bHmiTipp", "FALSE"); return waitfor("mode", "Hand", 30)
def to_tipp():
    unforce("FIO.iAuto"); write("PLC_PRG.bHmiTipp", "TRUE"); return waitfor("mode", "Tipp", 30)
def to_auto():
    force("FIO.iAuto", "TRUE"); wait(0.3); write("PLC_PRG.bHmiTipp", "FALSE"); return waitfor("mode", "Auto", 10)
def step_to(target, tmo=90.0):
    """Tipp: press Step whenever the step is done, until eState = target."""
    t = time.time()
    while time.time() - t < tmo:
        if rd("state").endswith("." + target): log("reached %s in Tipp after %.1fs" % (target, time.time() - t)); return True
        if b("alarms") if False else num("alarms") & 0x0EFF: log("fault while stepping: alarms=%s" % rd("alarms")); return False
        if b("tippready"): hmi("PLC_PRG.bHmiStep"); wait(0.5)
        time.sleep(0.2)
    log("TIMEOUT stepping to %s (state %s)" % (target, rd("state"))); return False
def reset(): pulse("FIO.iReset"); wait(0.5)
def start(): pulse("FIO.iStart"); wait(0.8)
def hold(btn, until=None, tmo=15.0, extra=0.0, tmin=0.0):
    write(H + btn, "TRUE"); t = time.time(); okk = False
    while time.time() - t < tmo:
        if until is not None and time.time() - t >= tmin and until(): okk = True; break
        time.sleep(0.15)
    if extra: time.sleep(extra)
    write(H + btn, "FALSE"); log("hold %s %.1fs %s" % (btn, time.time() - t, "reached" if okk else "timeout")); return okk
def clear_cell():
    """Hand: unload whatever is on the table / entry conveyor to the right lane, then Home."""
    to_hand(); wait(0.5)
    for k in range(4):
        got = False
        if b("PLC_PRG.fbModes.bTableSuspect") and b("atload") and not b("turn") and not b("front"):
            log("table suspect latched: Turn to unload to clear it")
            hmi(H + "bHmiTurn"); waitfor("atunl", "TRUE", 8); wait(0.5)
        if b("atunl") and b("turn"):
            # at unload always run the right roller (+ right belt) for >= 3 s: a box frozen
            # mid-transfer is not seen by any sensor
            hold("bHmiUnload", lambda: not b("front") and not b("FIO.iAtRightEntry"), 12, 1.5, 3.0); got = True
        if b("atload") and not b("turn"):
            if not b("front"):
                got = hold("bHmiLoad", lambda: b("front") and not b("FIO.iAtTurnEntry"), 16) or got
            if b("front"):
                hmi(H + "bHmiTurn"); waitfor("atunl", "TRUE", 8); wait(0.5)
                hold("bHmiUnload", lambda: not b("front") and not b("FIO.iAtRightEntry"), 12, 1.5); got = True
        # fat-3: a box left on a lane entry blocks Home ('box on a lane entry'); run that lane's belt,
        # and at unload also the roller that feeds that lane (Load -> left, Unload -> right)
        if b("FIO.iAtLeftEntry"):
            log("box on the left lane entry: run the left belt")
            if not hold("bHmiLeftConv", lambda: not b("FIO.iAtLeftEntry"), 10, 1.0) and b("atunl") and b("turn"):
                hold("bHmiLoad", lambda: not b("FIO.iAtLeftEntry"), 10, 1.0)
            got = True
        if b("FIO.iAtRightEntry"):
            log("box on the right lane entry: run the right belt")
            if not hold("bHmiRightConv", lambda: not b("FIO.iAtRightEntry"), 10, 1.0) and b("atunl") and b("turn"):
                hold("bHmiUnload", lambda: not b("FIO.iAtRightEntry"), 10, 1.0)
            got = True
        if not (b("atload") and not b("turn")):
            hmi(H + "bHmiHome"); log("home msg: " + rd("homemsg")); waitfor("atload", "TRUE", 8); wait(0.5)
        if not got:
            break
    # fat-3 run C: clear the lanes too (as an operator would), so no box is left mid-lane
    # (that gives F09 when it stops on an exit sensor, or F13 at the next rest)
    write(H + "bHmiLeftConv", "TRUE"); write(H + "bHmiRightConv", "TRUE"); wait(10.0)
    write(H + "bHmiLeftConv", "FALSE"); write(H + "bHmiRightConv", "FALSE"); log("lanes cleared (both exit belts 10 s)")
    snap("cell cleared", "mode state turn atload atunl front FIO.iAtTurnEntry FIO.iAtLeftEntry FIO.iAtRightEntry home PLC_PRG.fbModes.bTableSuspect homemsg")
def cycles(k, tmo_each=32.0):
    n0 = num("n"); write("PLC_PRG.fbFaults.bClearEver", "TRUE"); wait(0.3)
    okk = waitfor("n", str(n0 + k), tmo_each * k + 60)   # fat-3: n counts at the exit (a few s later)
    snap("after %d cycles" % k, "mode rm run rec n nt ns ever alarms")
    if not (okk and num("ever") == 0):
        try:
            log("cycles: not clean, rows %s" % alarm_rows())
        except Exception:
            pass
        snap("cycles: not clean", "state first FIO.iAtTurnEntry front atload atunl FIO.iAtLeftEntry FIO.iAtRightEntry FIO.iAtLeftExit FIO.iAtRightExit FIO.oLoad FIO.oUnload FIO.oLeftConveyor FIO.oRightConveyor PLC_PRG.fbSeq.nInCell")
    return okk and num("ever") == 0
def wait_state(st, tmo=60.0): return waitfor("state", st, tmo)
def fresh_start():
    to_auto(); reset(); start()
    okk = waitfor("run", "TRUE", 5)
    snap("fresh start", "mode state rm run rec home alarms tall tallf06 lowseen")
    return okk
def wait_any(sts, tmo=60.0):
    t = time.time()
    while time.time() - t < tmo:
        x = unicode(rd("state")).split(".")[-1]
        if x in sts: log("ok state %s after %.1fs" % (x, time.time() - t)); return x
        time.sleep(0.1)
    log("TIMEOUT state in %s (is %s)" % (sts, rd("state"))); return None
def wait_bit(bit, tmo=30.0, clear=False):
    t = time.time(); m = 1 << (bit - 1)
    while time.time() - t < tmo:
        on = (num("alarms") & m) != 0
        if on != clear: log("ok F%02d %s after %.1fs" % (bit, "cleared" if clear else "set", time.time() - t)); return True
        time.sleep(0.1)
    log("TIMEOUT F%02d %s" % (bit, "clear" if clear else "set")); return False
def ensure_running():
    if b("run") and rd("mode").endswith("Auto"): return True
    clear_cell(); return fresh_start()
def watch_still(label, secs=4.0, vs="turn atload atunl FIO.oLoad FIO.oUnload FIO.oEntryConveyor FIO.oFeederConveyor state"):
    names = vs.split(); first = [unicode(x) for x in oa.read_values([X(v) for v in names])]
    t = time.time(); moved = False
    while time.time() - t < secs:
        now = [unicode(x) for x in oa.read_values([X(v) for v in names])]
        if now != first:
            moved = True; log("%s CHANGED: %s -> %s" % (label, first, now)); break
        time.sleep(0.2)
    log("%s: %s for %.0fs (%s)" % (label, "MOVED" if moved else "nothing moved", secs, "  ".join("%s=%s" % (n, x) for n, x in zip(names, first))))
    return not moved
def recover_after(bit, label):
    """Common tail: Reset (nothing moves), Start refused unless home, clear cell, fresh start, 5 cycles."""
    snap(label + " tripped"); 
    reset(); snap(label + " after Reset", "mode state rm run rec alarms ack first turn atload atunl front home cell recov")
    watch_still(label + " after Reset")
    if not b("home"):
        start(); log(label + " Start while not home: run=%s rec=%s" % (rd("run"), rd("rec")))
    clear_cell()
    okf = fresh_start()
    okc = cycles(5)
    log("RESULT %s: fresh start %s, 5 clean cycles %s" % (label, "ok" if okf else "FAIL", "ok" if okc else "FAIL"))
try:
    src = io.open(D + r"\scen.py", encoding="utf-8").read()
    exec(src)
    log("END")
except Exception:
    log(unicode(traceback.format_exc()))
out.close()
