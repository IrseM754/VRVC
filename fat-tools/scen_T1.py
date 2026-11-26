exec(io.open(D + r"\lib.py", encoding="utf-8").read())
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
log("T11 box finished: n %d -> %d" % (n0, num("n")))
while time.time() - tIdle < 20 and b("FIO.oLeftConveyor"): time.sleep(0.1)
log("T11 exit belts off %.1f s after Idle" % (time.time() - tIdle))
log("T11 lamps stopped (G Y R St Sp Rs) = %s" % lamp_pattern())

log("=== T12 selector Manual during Load")
fresh_start(); run_to("Load", 80); n0 = num("n")
unforce("FIO.iAuto")
trace("T12", lambda: rd("mode").endswith("Hand"), 40)
snap("T12 end", "mode state run n atload front")
log("T12 box finished: n %d -> %d" % (n0, num("n")))

for tag, stp in (("a", "Flush"), ("b", "Release"), ("c", "FeedToTurntable"), ("d", "Load"), ("e", "Turn"), ("f", "UnloadLeft"), ("g", "UnloadRight"), ("h", "TurnBack")):
    lab = "T13" + tag
    log("=== %s E-stop in %s" % (lab, stp))
    go_fresh()
    if stp == "Flush":
        wait(4.0); okr = st() == "Flush"
    else:
        okr = run_to(stp, 250)
    if not okr:
        log("%s could not reach %s (state %s alarms %s)" % (lab, stp, st(), rd("alarms"))); continue
    wait(0.4 if stp != "Release" else 0.1)
    estop_press(); wait(0.15)
    snap(lab + " E-stop", "mode state run turn atload atunl front")
    log("%s outputs F E L U T Lc Rc = %s, lamps G Y R St Sp Rs = %s" % (lab, outs(), lamp_pattern(10, 0.12)))
    log("%s alarm rows: %s" % (lab, alarm_rows()))
    wait(2.5); snap(lab + " table after 2.5 s", "turn atload atunl front")
    estop_release(); watch_still(lab + " after release", 3, "FIO.oFeederConveyor FIO.oEntryConveyor FIO.oLoad FIO.oUnload FIO.oTurn FIO.oLeftConveyor FIO.oRightConveyor")
    to_auto(); start(); snap(lab + " Start before Reset", "mode run estop")
    to_hand(); write(H + "bHmiLeftConv", "TRUE"); wait(0.8); hw = rd("FIO.oLeftConveyor"); write(H + "bHmiLeftConv", "FALSE")
    log("%s Hand before Reset: left belt output = %s (estop alarm %s)" % (lab, hw, rd("estop")))
    to_auto(); reset(); snap(lab + " after Reset", "mode estop alarms rec home front FIO.iAtTurnEntry")
    recover(lab)
    stop_cell()
log("T1x block done")
snap("end", "mode state run n ever alarms")
