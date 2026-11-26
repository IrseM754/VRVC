def st(): return unicode(rd("state")).split(".")[-1]
def trace(label, until, tmo):
    t = time.time(); last = None
    while time.time() - t < tmo:
        s = st()
        if s != last:
            log("%s: state %s  (alarms=%s)" % (label, s, rd("alarms"))); last = s
        if until(): return True
        time.sleep(0.1)
    log("TIMEOUT trace %s (state %s)" % (label, st())); return False
CY = "PLC_PRG.fbHmi.sCycle1 PLC_PRG.fbHmi.sCycle2 PLC_PRG.fbHmi.sCycle3"

# ---------------- b + d: normal start, flush, 10 boxes -----------------------
log("=== A-b / A-d")
to_auto(); reset(); snap("before start", "mode state rm run rec alarms home first")
hmi("PLC_PRG.bHmiResetCounters"); write("PLC_PRG.fbFaults.bClearEver", "TRUE")
start()
t0 = time.time()
trace("b", lambda: st() == "Release", 30)
log("A-b flush took %.1f s (start press -> Release), alarms=%s" % (time.time() - t0, rd("alarms")))
okd = trace("d", lambda: num("n") >= 10 or (num("alarms") & 0x0EFF) != 0, 340)
snap("after 10", "mode rm run rec n nt ns ever alarms")
snap("cycle", CY + " PLC_PRG.fbSeq.tCycleMin PLC_PRG.fbSeq.tCycleMax PLC_PRG.fbSeq.tCycleAvg PLC_PRG.fbSeq.nCycles")
press_nc("FIO.iStop")
trace("stop", lambda: st() == "Idle" and not b("run"), 40)
snap("stopped", "mode state rm run rec n ever alarms home")

# ---------------- c: Tipp from Idle -------------------------------------------
log("=== A-c")
to_tipp(); wait(0.5)
hmi("PLC_PRG.bHmiStep")
t0 = time.time()
trace("c", lambda: b("tippready"), 25)
log("A-c Flush step done after %.1f s, state %s" % (time.time() - t0, st()))
watch_still("A-c paused in Flush", 5)
hmi("PLC_PRG.bHmiStep"); wait(0.8)
trace("c2", lambda: b("tippready"), 15)
snap("c after Release step", "mode state rm tippready FIO.iAtEntry")
hmi("PLC_PRG.bHmiStep"); wait(4.0)
snap("c feeding", "mode state rm FIO.oEntryConveyor FIO.iLowBox PLC_PRG.fbFaults.bLowSeen")

# ---------------- a: box left on the entry conveyor ---------------------------
log("=== A-a")
to_hand(); wait(1.0)
snap("a box left on entry conveyor", "mode state FIO.oEntryConveyor FIO.iAtEntry FIO.iAtTurnEntry front home PLC_PRG.fbHand.bLastMeasured")
to_auto(); reset(); start()
t0 = time.time()
trace("a", lambda: (num("alarms") & 0x0800) != 0 or st() == "Release", 30)
log("A-a after %.1f s" % (time.time() - t0))
snap("a F12", "mode state rm run rec alarms first FIO.oEntryConveyor FIO.oLoad FIO.iAtTurnEntry front")
watch_still("A-a after F12", 4)
reset(); snap("a Reset with box present", "alarms ack rec")
clear_cell()
okf = fresh_start()
t0 = time.time()
trace("a2", lambda: st() == "Release", 30)
log("A-a fresh start flush %.1f s" % (time.time() - t0))
trace("a3", lambda: num("n") >= 2 or (num("alarms") & 0x0EFF) != 0, 80)
snap("a end", "mode rm run rec n ever alarms")
press_nc("FIO.iStop")
trace("stop2", lambda: st() == "Idle" and not b("run"), 40)
snap("final", "mode state rm run rec n ever alarms home " + CY)
