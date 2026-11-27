log("=== login check (no download)")
log("logged in before: %s" % oa.is_logged_in)
if not oa.is_logged_in:
    oa.login(OnlineChangeOption.Never, False)
log("logged in: %s, state %s" % (oa.is_logged_in, oa.application_state))
if str(oa.application_state) != "run":
    oa.start(); wait(1.0)
log("state %s" % oa.application_state)
log("waiting up to 180 s for Factory I/O to connect")
for _i in range(180):
    if str(rd("FIO.iFioRunning")).upper()=="TRUE": break
    wait(1.0)
wait(5.0)
snap("plc", "mode state run alarms home atload FIO.iFioRunning FIO.iEmergencyStop FIO.iStop n")
oa.unforce_all_values(); log("all forces released at start")
log("=== stage1-fat-4 run C2 part 2 (T4.11-T4.13)")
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
