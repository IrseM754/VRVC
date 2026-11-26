exec(io.open(D + r"\lib.py", encoding="utf-8").read())
def holdchk(btn, out, secs=2.0):
    write(H + btn, "TRUE"); wait(secs); on = rd(out); write(H + btn, "FALSE"); wait(0.5); off = rd(out)
    log("hold %s: %s while held=%s, after release=%s" % (btn, out, on, off)); return on, off
def tap(btn): hmi(H + btn)
def tipp_pause_info(lab):
    log("%s: state=%s ready=%s outs F E L U T Lc Rc=%s step=%s" % (lab, st(), rd("tippready"), outs(), rd("PLC_PRG.fbSeq.sStep")))
def wait_ready(tmo=30): return waitfor("tippready", "TRUE", tmo)

log("=== T28 Hand/Tipp switch")
unforce("FIO.iAuto"); write("PLC_PRG.bHmiTipp", "FALSE"); wait(0.5); m1 = rd("mode")
write("PLC_PRG.bHmiTipp", "TRUE"); wait(0.5); m2 = rd("mode"); write("PLC_PRG.bHmiTipp", "FALSE"); wait(0.5)
log("T28 bHmiTipp FALSE -> %s, TRUE -> %s" % (m1, m2))

log("=== T20 Hand buttons")
to_hand(); wait(0.5)
if num("alarms"):
    force("FIO.iAuto", "TRUE"); reset(); to_hand()
clear_cell(); force("FIO.iAuto", "TRUE"); reset(); to_hand()
snap("precondition", "mode alarms home FIO.iAtEntry FIO.iAtTurnEntry front atload")
if not b("home") or b("FIO.iAtTurnEntry"):
    raise Exception("PRECONDITION: cell not clear")
wait(14)  # exit-belt run-on from earlier tests must be over
holdchk("bHmiFeeder", "FIO.oFeederConveyor")
holdchk("bHmiEntry", "FIO.oEntryConveyor")
holdchk("bHmiLoad", "FIO.oLoad")
holdchk("bHmiLeftConv", "FIO.oLeftConveyor")
holdchk("bHmiRightConv", "FIO.oRightConveyor")
tap("bHmiTurn"); okU = waitfor("atunl", "TRUE", 8); snap("T20 Turn tap 1", "turn atunl turnreq")
tap("bHmiTurn"); okL = waitfor("atload", "TRUE", 8); snap("T20 Turn tap 2", "turn atload turnreq")
clear_cell()

log("=== T22 leaving Hand / E-stop clears hand commands")
to_hand(); write(H + "bHmiLeftConv", "TRUE"); wait(1.0); a1 = rd("FIO.oLeftConveyor")
force("FIO.iAuto", "TRUE"); wait(0.6)
snap("T22 selector Auto", "mode FIO.oLeftConveyor PLC_PRG.fbHand.bHmiLeftConv")
to_hand(); wait(1.5); snap("T22 back to Hand", "mode FIO.oLeftConveyor PLC_PRG.fbHand.bHmiLeftConv")
log("T22 left belt before switch = %s" % a1)
write(H + "bHmiRightConv", "TRUE"); wait(1.0); a2 = rd("FIO.oRightConveyor")
estop_press(); wait(0.3); snap("T22 E-stop", "mode FIO.oRightConveyor PLC_PRG.fbHand.bHmiRightConv")
log("T22 right belt before E-stop = %s, outputs now %s" % (a2, outs()))
estop_release(); watch_still("T22 after release", 3, "FIO.oRightConveyor FIO.oLeftConveyor FIO.oTurn FIO.oEntryConveyor")
write(H + "bHmiRightConv", "FALSE"); force("FIO.iAuto", "TRUE"); wait(0.3); reset(); to_hand()

log("=== T23 Turn request withdrawn after class A")
tap("bHmiTurn"); waitfor("atunl", "TRUE", 8); snap("T23 at unload", "turn turnreq atunl")
force("FIO.iAtLoad", "TRUE"); wait(0.5)
snap("T23 F10 injected", "alarms turn turnreq")
unforce("FIO.iAtLoad"); waitfor("atload", "TRUE", 8); wait(0.5)
force("FIO.iAuto", "TRUE"); wait(0.3); reset(); to_hand(); snap("T23 after Reset", "alarms turn turnreq atload")
watch_still("T23 after Reset", 3, "FIO.oTurn FIO.iAtLoad")

log("=== T24 Tipp full cycle")
to_tipp(); wait(0.5)
hmi("PLC_PRG.bHmiStep"); wait_ready(25); tipp_pause_info("T24 Flush")
start(); wait(0.5); wait_ready(15); tipp_pause_info("T24 Release (panel Start)")
hmi("PLC_PRG.bHmiStep"); wait(2.5); log("T24 Feed moving: state=%s ready=%s" % (st(), rd("tippready")))
hmi("PLC_PRG.bHmiStep"); log("T24 Step pressed while Feed moves")
wait_ready(25); wait(2.0); tipp_pause_info("T24 FeedToTurntable (2 s after done)")
force("FIO.iStop", "FALSE"); wait(0.3); hmi("PLC_PRG.bHmiStep"); wait(1.5); log("T24 Step with Stop held: state=%s" % st()); unforce("FIO.iStop"); wait(0.5)
for nm in ("Load", "Turn", "Unload", "TurnBack"):
    hmi("PLC_PRG.bHmiStep"); wait(0.8); wait_ready(25); tipp_pause_info("T24 " + nm)
hmi("PLC_PRG.bHmiStep"); wait(1.0); log("T24 after TurnBack step: state=%s" % st())

log("=== T26 Tipp -> Hand mid-cycle")
for k in range(5):
    hmi("PLC_PRG.bHmiStep"); wait(0.8); wait_ready(30)
    if st() == "Turn": break
tipp_pause_info("T26 paused")
to_hand(); wait(0.5); snap("T26 in Hand", "mode state rm turn turnreq")
clear_cell()

log("=== T21 Hand entry with the table at unload")
to_tipp(); wait(0.5)
for k in range(6):
    hmi("PLC_PRG.bHmiStep"); wait(0.8); wait_ready(30)
    if st() == "Turn": break
tipp_pause_info("T21 Tipp paused")
to_hand(); wait(0.3); snap("T21 Hand", "mode state turn turnreq atunl front")
watch_still("T21 Hand entry", 3, "FIO.oTurn FIO.iAtUnload FIO.iAtLoad FIO.oLoad FIO.oUnload")
clear_cell()

log("=== T25 Tipp -> Auto continue")
to_tipp(); wait(0.5)
for k in range(6):
    hmi("PLC_PRG.bHmiStep"); wait(0.8); wait_ready(30)
    if st() == "Load": break
tipp_pause_info("T25 Tipp paused")
to_auto(); wait(0.5); snap("T25 Auto", "mode state rm run rec")
n0 = num("n"); start(); snap("T25 Start", "mode state rm run")
okc = waitfor("n", str(n0 + 2), 70); snap("T25 continued", "mode rm run n ever alarms")
stop_cell()

log("=== T27 error -> Manual at once")
fresh_start(); run_to("Turn", 80)
force("FIO.iAtUnload", "FALSE"); wait_bit(3, 9)
unforce("FIO.iAuto"); wait(0.4); snap("T27 Manual after F03", "mode state rm run rec alarms")
unforce("FIO.iAtUnload"); wait(0.5)
force("FIO.iAuto", "TRUE"); wait(0.3); reset(); start(); snap("T27 Start while not home", "mode run home")
clear_cell(); fresh_start(); n0 = num("n"); okb = waitfor("n", str(n0 + 1), 70)   # fat-3: first box reaches the exit ~43 s after Start
log("T27 fresh cycle sorted a box: %s" % okb)
stop_cell()
snap("end", "mode state run n ever alarms")
