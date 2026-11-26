exec(io.open(D + r"\lib.py", encoding="utf-8").read())
SIG = [("st", "PLC_PRG.eState"), ("al", "PLC_PRG.wAlarms"), ("n", "PLC_PRG.fbSeq.nTotal"), ("run", "PLC_PRG.bRunning"),
       ("Ent", "FIO.iAtEntry"), ("Lo", "FIO.iLowBox"), ("Hi", "FIO.iHighBox"), ("TE", "FIO.iAtTurnEntry"),
       ("Ld", "FIO.iAtLoad"), ("Ul", "FIO.iAtUnload"), ("Fr", "FIO.iAtFront"),
       ("LE", "FIO.iAtLeftEntry"), ("RE", "FIO.iAtRightEntry"), ("LX", "FIO.iAtLeftExit"), ("RX", "FIO.iAtRightExit"),
       ("oF", "FIO.oFeederConveyor"), ("oE", "FIO.oEntryConveyor"), ("oL", "FIO.oLoad"), ("oU", "FIO.oUnload"),
       ("oT", "FIO.oTurn"), ("oLc", "FIO.oLeftConveyor"), ("oRc", "FIO.oRightConveyor")]
def sig():
    v = [unicode(x) for x in oa.read_values([s[1] for s in SIG])]
    r = []
    for (k, _), x in zip(SIG, v):
        x = x.replace("E_State.", "").replace("TRUE", "1").replace("FALSE", "0").split("#")[-1]
        r.append((k, x))
    return r
def watch(label, until, tmo):
    t = time.time(); prev = None
    while time.time() - t < tmo:
        cur = sig()
        if cur != prev:
            if prev is None:
                log("%s START %s" % (label, " ".join("%s=%s" % kv for kv in cur)))
            else:
                log("%s +%.1f %s" % (label, time.time() - t, " ".join("%s=%s" % (k, x) for (k, x), (k2, y) in zip(cur, prev) if x != y)))
            prev = cur
        if until(): return True
        time.sleep(0.05)
    log("%s TIMEOUT after %.0f s" % (label, tmo)); return False

write("PLC_PRG.fbFaults.bClearEver", "TRUE")
for tag, stp in (("b", "Release"), ("f", "UnloadLeft"), ("g", "UnloadRight"), ("h", "TurnBack")):
    lab = "T13%s" % tag
    log("=== %s rerun: E-stop in %s" % (lab, stp))
    force("FIO.iAuto", "TRUE"); wait(0.3); reset(); reset()
    clear_cell(); force("FIO.iAuto", "TRUE"); reset()
    snap(lab + " precondition", "mode alarms home FIO.iAtEntry FIO.iAtTurnEntry front atload")
    fresh_start(); n0 = num("n")
    ok = watch(lab + " to " + stp, lambda: st() == stp or (num("alarms") & 0x0EFF) != 0, 260)
    if st() != stp:
        log("%s could not reach %s (state %s alarms %s)" % (lab, stp, st(), rd("alarms")))
        stop_cell(); continue
    wait(0.4 if stp != "Release" else 0.1)
    estop_press(); wait(0.15)
    snap(lab + " E-stop", "mode state run turn atload atunl front")
    log("%s outputs F E L U T Lc Rc = %s, lamps G Y R St Sp Rs = %s" % (lab, outs(), lamp_pattern(10, 0.12)))
    log("%s alarm rows: %s" % (lab, alarm_rows()))
    watch(lab + " E-stop held", lambda: False, 2.5)
    estop_release(); watch_still(lab + " after release", 3, "FIO.oFeederConveyor FIO.oEntryConveyor FIO.oLoad FIO.oUnload FIO.oTurn FIO.oLeftConveyor FIO.oRightConveyor")
    to_auto(); start(); snap(lab + " Start before Reset", "mode run estop")
    to_hand(); write(H + "bHmiLeftConv", "TRUE"); wait(0.8); hw = rd("FIO.oLeftConveyor"); write(H + "bHmiLeftConv", "FALSE")
    log("%s Hand before Reset: left belt output = %s (estop alarm %s)" % (lab, hw, rd("estop")))
    to_auto(); reset(); snap(lab + " after Reset", "mode estop alarms rec home front FIO.iAtTurnEntry FIO.iAtEntry")
    if not b("home"):
        clear_cell(); force("FIO.iAuto", "TRUE"); reset()
    snap(lab + " before recovery start", "mode alarms home FIO.iAtEntry FIO.iAtTurnEntry front atload")
    fresh_start(); n1 = num("n")
    okb = watch(lab + " recovery", lambda: num("n") > n1 or (num("alarms") & 0x0EFF) != 0, 90)
    log("RESULT %s recovery: box sorted %s (n %d -> %d), alarms %s, ever %s" % (lab, num("n") > n1, n1, num("n"), rd("alarms"), rd("ever")))
    if num("alarms") & 0x0EFF:
        log("%s rows %s" % (lab, alarm_rows()))
        watch(lab + " after fault", lambda: False, 3)
    stop_cell()
log("rerun done")
snap("end", "mode state run n ever alarms")
