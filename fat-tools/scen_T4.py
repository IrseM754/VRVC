exec(io.open(D + r"\lib.py", encoding="utf-8").read())
RES = []
def ensure_run():
    if b("run") and rd("mode").endswith("Auto") and num("alarms") == 0:
        return True
    to_hand(); wait(0.3)
    if num("alarms"):
        force("FIO.iAuto", "TRUE"); reset(); to_hand()
    if not b("home"): clear_cell()
    fresh_start()
    return trace("flush", lambda: st() == "Release", 25, quiet=True)
def at_fault(lab, bit):
    snap(lab + " tripped", "mode state rm run rec alarms ack first turn atload atunl front")
    log("%s outputs F E L U T Lc Rc=%s lamps G Y R St Sp Rs=%s" % (lab, outs(), lamp_pattern()))
    log("%s alarm rows: %s" % (lab, alarm_rows()))
def after_reset(lab):
    snap(lab + " after Reset", "mode state rm run rec alarms ack home")
    watch_still(lab + " after Reset", 3)
def finish(lab):
    if not b("home"):
        start(); log("%s Start while not home: run=%s" % (lab, rd("run")))
    okr = recover(lab)
    okc = cycles(5)
    log("RESULT %s: recovered %s, 5 clean cycles %s" % (lab, okr, okc)); RES.append((lab, okr, okc))

force("FIO.iAuto", "TRUE"); wait(0.3); reset(); reset()
clear_cell(); force("FIO.iAuto", "TRUE"); reset(); to_hand()
snap("precondition", "mode alarms home FIO.iAtEntry FIO.iAtTurnEntry front atload")
if not b("home") or b("FIO.iAtTurnEntry"):
    raise Exception("PRECONDITION: cell not clear")
write("PLC_PRG.fbFaults.bClearEver", "TRUE")
# ---- F01 ----
ensure_run(); run_to("FeedToTurntable", 120); wait(0.3)
# fat-3: the box is held on the entry conveyor (output forced off), so it really does not arrive.
# Masking iAtTurnEntry alone let a box run onto the table and straddle both table sensors (run B, 16:30).
force("FIO.oEntryConveyor", "FALSE"); t = time.time(); wait_bit(1, 40)
log("T4.01 F01 after %.1f s of holding the entry conveyor (step started ~0.3 s earlier)" % (time.time() - t))
at_fault("T4.01", 1); unforce("FIO.oEntryConveyor"); wait(0.5)
reset(); after_reset("T4.01"); finish("T4.01")
# ---- F02 ----
ensure_run(); run_to("Load", 120)
force("FIO.iAtTurnEntry", "TRUE"); t = time.time(); wait_bit(2, 15)
log("T4.02 F02 after %.1f s" % (time.time() - t))
at_fault("T4.02", 2); unforce("FIO.iAtTurnEntry"); wait(0.5)
reset(); after_reset("T4.02"); finish("T4.02")
# ---- F03 ----
ensure_run(); run_to("Turn", 120)
force("FIO.iAtUnload", "FALSE"); t = time.time(); wait_bit(3, 12)
log("T4.03 F03 after %.1f s" % (time.time() - t))
at_fault("T4.03", 3); wait(2.0); snap("T4.03 Turn held 2 s later", "turn atunl atload")
unforce("FIO.iAtUnload"); wait(0.5)
reset(); after_reset("T4.03"); finish("T4.03")
# ---- F04 ----
ensure_run(); run_to("TurnBack", 150)
force("FIO.iAtLoad", "FALSE"); t = time.time(); wait_bit(4, 12)
log("T4.04 F04 after %.1f s" % (time.time() - t))
at_fault("T4.04", 4); unforce("FIO.iAtLoad"); wait(0.5)
reset(); after_reset("T4.04"); finish("T4.04")
# ---- F05 ----
ensure_run()
trace("to unload", lambda: st() in ("UnloadLeft", "UnloadRight"), 150, quiet=True)
force("FIO.iAtLeftEntry", "FALSE"); force("FIO.iAtRightEntry", "FALSE"); t = time.time(); wait_bit(5, 15)
log("T4.05 F05 after %.1f s" % (time.time() - t))
at_fault("T4.05", 5); unforce("FIO.iAtLeftEntry"); unforce("FIO.iAtRightEntry"); wait(0.5)
reset(); after_reset("T4.05"); finish("T4.05")
# ---- F06 ----
ensure_run(); trace("to unload", lambda: st() in ("UnloadLeft", "UnloadRight"), 150, quiet=True)
other = "FIO.iAtRightEntry" if st() == "UnloadLeft" else "FIO.iAtLeftEntry"
log("T4.06 in %s, pulsing %s" % (st(), other))
force(other, "TRUE"); wait(0.3); unforce(other); wait_bit(6, 3)
at_fault("T4.06", 6)
reset(); after_reset("T4.06"); finish("T4.06")
# ---- F07 ----
ensure_run(); run_to("FeedToTurntable", 120); wait(0.3)
force("FIO.iLowBox", "FALSE"); force("FIO.iHighBox", "TRUE"); t = time.time(); wait_bit(7, 3)
log("T4.07 F07 after %.2f s" % (time.time() - t))
at_fault("T4.07", 7)
reset(); snap("T4.07 Reset with cause", "alarms ack rec"); log("T4.07 lamps after ack G Y R St Sp Rs=%s rows %s" % (lamp_pattern(), alarm_rows()))
watch_still("T4.07 after ack", 3)
unforce("FIO.iHighBox"); unforce("FIO.iLowBox"); wait(2.0)
snap("T4.07 cause gone, before 2nd Reset", "alarms ack"); log("T4.07 lamps G Y R St Sp Rs=%s" % lamp_pattern())
reset(); after_reset("T4.07"); finish("T4.07")
# ---- F08 ----
ensure_run(); run_to("Release", 150)
force("FIO.iAtFront", "TRUE"); wait_bit(8, 3)
at_fault("T4.08", 8)
reset(); snap("T4.08 Reset with cause", "alarms ack rec"); log("T4.08 lamps G Y R St Sp Rs=%s" % lamp_pattern())
unforce("FIO.iAtFront"); wait(0.5)
reset(); after_reset("T4.08"); finish("T4.08")
# ---- F09 ----
ensure_run(); n0 = num("n")
force("FIO.iAtLeftExit", "TRUE"); t = time.time(); wait_bit(9, 10)
log("T4.09 F09 after %.1f s" % (time.time() - t))
snap("T4.09 tripped", "mode state rm run rec alarms"); log("T4.09 lamps G Y R St Sp Rs=%s rows %s" % (lamp_pattern(), alarm_rows()))
wait(20); unforce("FIO.iAtLeftExit")
snap("T4.09 20 s later", "mode rm run rec n alarms"); log("T4.09 boxes during warning: %d" % (num("n") - n0))
wait(1.0); reset(); snap("T4.09 after Reset", "alarms run rec")
okc = cycles(5); log("RESULT T4.09: 5 clean cycles without restart %s" % okc); RES.append(("T4.09", True, okc))
# ---- F10 ----
ensure_run(); run_to("FeedToTurntable", 120)
force("FIO.iAtUnload", "TRUE"); wait_bit(10, 3)
at_fault("T4.10", 10); unforce("FIO.iAtUnload"); wait(0.5)
reset(); after_reset("T4.10"); finish("T4.10")
# ---- F11 ----
ensure_run(); run_to("FeedToTurntable", 120)
force("FIO.iFioRunning", "FALSE"); wait(1.0); unforce("FIO.iFioRunning"); wait_bit(11, 2)
at_fault("T4.11", 11)
reset(); after_reset("T4.11"); finish("T4.11")
# ---- F12 ----
ensure_run(); run_to("Release", 150)
force("FIO.iLowBox", "FALSE"); force("FIO.iHighBox", "FALSE")
run_to("FeedToTurntable", 20); wait(5.0); unforce("FIO.iHighBox"); unforce("FIO.iLowBox")
t = time.time(); wait_bit(12, 25); log("T4.12 F12 %.1f s after the curtain force ended" % (time.time() - t))
at_fault("T4.12", 12); wait(1.0); snap("T4.12 box not loaded", "FIO.oLoad front FIO.iAtTurnEntry FIO.oEntryConveyor")
reset(); snap("T4.12 Reset with box", "alarms ack rec")
clear_cell(); force("FIO.iAuto", "TRUE"); reset(); snap("T4.12 Reset after removal", "alarms ack")
finish("T4.12")
# ---- T4.13 two faults ----
ensure_run(); run_to("FeedToTurntable", 120); wait(0.3)
force("FIO.iLowBox", "FALSE"); force("FIO.iHighBox", "TRUE"); wait_bit(7, 3); wait(1.0)
force("FIO.iAtFront", "TRUE"); wait_bit(8, 3)
snap("T4.13", "alarms first ack"); log("T4.13 rows: %s" % alarm_rows())
hmi("PLC_PRG.bHmiReset"); wait(0.5); snap("T4.13/T61 HMI Reset with causes", "alarms ack")
unforce("FIO.iAtFront"); unforce("FIO.iHighBox"); unforce("FIO.iLowBox"); wait(0.5)
hmi("PLC_PRG.bHmiReset"); wait(0.5); snap("T61 HMI Reset after causes", "alarms ack rec")
finish("T4.13")
log("T4x results: %s" % RES)
stop_cell()
snap("end", "mode state run n ever alarms")
