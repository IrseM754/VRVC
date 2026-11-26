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

log("=== T14 NC inputs at rest")
snap("T14", "FIO.iEmergencyStop FIO.iStop")
log("=== T10 start conditions")
to_hand(); wait(0.5)
clear_cell(); force("FIO.iAuto", "TRUE"); reset(); to_hand()
write("PLC_PRG.fbFaults.bClearEver", "TRUE")
# a) selector Manual
unforce("FIO.iAuto"); write("PLC_PRG.bHmiTipp", "FALSE"); wait(0.5)
start(); snap("T10a Manual + Start", "mode run state")
to_auto(); reset()
# b) Stop held
force("FIO.iStop", "FALSE"); wait(0.3); start(); snap("T10b Stop held + Start", "mode run state FIO.oEntryConveyor"); unforce("FIO.iStop"); wait(0.5)
# c) E-stop pressed
estop_press(); wait(0.3); start(); snap("T10c E-stop + Start", "mode run state"); estop_release(); wait(0.5)
start(); snap("T10c released, not reset, Start", "mode run state estop"); reset(); snap("T10c after Reset", "estop alarms")
# d) active fault
force("FIO.iLowBox", "FALSE"); force("FIO.iHighBox", "TRUE"); wait(0.6); unforce("FIO.iHighBox"); unforce("FIO.iLowBox")
snap("T10d F07 latched", "alarms run"); start(); snap("T10d fault + Start", "mode run state alarms"); reset(); snap("T10d Reset", "alarms rec home")
# e) box on the table
to_hand(); wait(0.5)
hold("bHmiFeeder", lambda: b("FIO.iAtEntry") and not b("FIO.oFeederConveyor"), 15, 0.5)
hold("bHmiLoad", lambda: b("front") and not b("FIO.iAtTurnEntry"), 25)
snap("T10e box on table", "front atload home")
to_auto(); start(); snap("T10e not home + Start", "mode run state home")
clear_cell()
# f) all met -> Flush; then T74 Stop during the flush
to_auto(); reset(); snap("T10f ready", "home alarms rec")
log("lamps ready (G Y R St Sp Rs) = %s" % lamp_pattern())
start(); snap("T10f Start", "mode run state rm")
log("=== T74 Stop during Flush")
wait(4.0); snap("T74 in flush", "state PLC_PRG.fbSeq.tFlushET FIO.oEntryConveyor FIO.oFeederConveyor")
press_nc("FIO.iStop")
trace("T74", lambda: st() == "Idle" and not b("run"), 10)
snap("T74 after Stop", "mode state run FIO.oFeederConveyor FIO.oEntryConveyor FIO.iAtEntry")
watch_still("T74 idle", 3)

log("=== T11 Stop during Turn")
fresh_start(); run_to("Turn", 80); n0 = num("n")
press_nc("FIO.iStop"); tS = time.time()
pend = []; feeder_on = False
while time.time() - tS < 30:
    if b("stopreq"): pend.append(lamps()[4])
    if b("FIO.oFeederConveyor"): feeder_on = True
    if st() == "Idle" and not b("run"): break
    time.sleep(0.1)
log("T11 Stop lamp samples while pending: %s (feeder on while pending: %s)" % ("".join(pend), feeder_on))
tIdle = time.time(); snap("T11 idle", "mode state run n FIO.oLeftConveyor FIO.oRightConveyor")
waitfor("n", str(n0 + 1), 15)   # fat-3: counted at the exit
log("T11 box finished: n %d -> %d" % (n0, num("n")))
while time.time() - tIdle < 20 and b("FIO.oLeftConveyor"): time.sleep(0.1)
log("T11 exit belts off %.1f s after Idle" % (time.time() - tIdle))
log("T11 lamps stopped (G Y R St Sp Rs) = %s" % lamp_pattern())

log("=== T12 selector Manual during Load")
fresh_start(); run_to("Load", 80); n0 = num("n")
unforce("FIO.iAuto")
trace("T12", lambda: rd("mode").endswith("Hand"), 40)
snap("T12 end", "mode state run n atload front")
waitfor("n", str(n0 + 1), 15)   # fat-3: counted at the exit (exit belt may be off in Hand)
log("T12 box finished: n %d -> %d (exit-count; lane %s)" % (n0, num("n"), rd("FIO.iAtLeftEntry") + "/" + rd("FIO.iAtRightEntry")))

write("PLC_PRG.fbFaults.bClearEver", "TRUE")
SUS = "PLC_PRG.fbModes.bTableSuspect"
for tag, stp in (("a", "Flush"), ("b", "Release"), ("c", "FeedToTurntable"), ("d", "Load"), ("e", "Turn"), ("f", "UnloadLeft"), ("g", "UnloadRight"), ("h", "TurnBack")):
    lab = "T13%s" % tag
    log("=== %s (stage1-fat-2): E-stop in %s" % (lab, stp))
    force("FIO.iAuto", "TRUE"); wait(0.3); reset(); reset()
    clear_cell(); force("FIO.iAuto", "TRUE"); reset()
    snap(lab + " precondition", "mode alarms home " + SUS + " FIO.iAtEntry FIO.iAtTurnEntry front atload")
    fresh_start()
    if stp == "Flush":
        wait(4.0)
    else:
        watch(lab + " to " + stp, lambda: st() == stp or (num("alarms") & 0x0EFF) != 0, 260)
    if st() != stp:
        log("%s could not reach %s (state %s alarms %s)" % (lab, stp, st(), rd("alarms")))
        stop_cell(); continue
    wait(0.4 if stp != "Release" else 0.1)
    estop_press(); wait(0.15)
    snap(lab + " E-stop", "mode state run turn atload atunl front " + SUS)
    log("%s outputs F E L U T Lc Rc = %s, lamps G Y R St Sp Rs = %s" % (lab, outs(), lamp_pattern(10, 0.12)))
    log("%s alarm rows: %s" % (lab, alarm_rows()))
    watch(lab + " E-stop held", lambda: False, 2.5)
    estop_release(); watch_still(lab + " after release", 3, "FIO.oFeederConveyor FIO.oEntryConveyor FIO.oLoad FIO.oUnload FIO.oTurn FIO.oLeftConveyor FIO.oRightConveyor")
    to_auto(); start(); snap(lab + " Start before Reset", "mode run estop")
    to_hand(); write(H + "bHmiLeftConv", "TRUE"); wait(0.8); hw = rd("FIO.oLeftConveyor"); write(H + "bHmiLeftConv", "FALSE")
    log("%s Hand before Reset: left belt output = %s (estop alarm %s)" % (lab, hw, rd("estop")))
    to_auto(); reset(); snap(lab + " after Reset", "mode estop alarms rec home " + SUS + " front FIO.iAtTurnEntry FIO.iAtEntry hint")
    if not b("home"):
        start(); log("%s Start while not home: run=%s (suspect %s)" % (lab, rd("run"), rd(SUS)))
        to_hand(); hmi(H + "bHmiHome"); wait(0.3); log("%s Home press with latch: %s" % (lab, rd("homemsg")))
        clear_cell(); force("FIO.iAuto", "TRUE"); reset()
    snap(lab + " before recovery start", "mode alarms home " + SUS + " FIO.iAtEntry FIO.iAtTurnEntry front atload")
    fresh_start(); n1 = num("n")
    watch(lab + " recovery", lambda: num("n") > n1 or (num("alarms") & 0x0EFF) != 0, 90)
    log("RESULT %s recovery: box sorted %s (n %d -> %d), alarms %s, ever %s" % (lab, num("n") > n1, n1, num("n"), rd("alarms"), rd("ever")))
    if num("alarms") & 0x0EFF:
        log("%s rows %s" % (lab, alarm_rows()))
        watch(lab + " after fault", lambda: False, 3)
    stop_cell()
log("T1x block done")
snap("end", "mode state run n ever alarms")
