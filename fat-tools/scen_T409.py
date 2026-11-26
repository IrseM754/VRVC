exec(io.open(D + r"\lib.py", encoding="utf-8").read())
log("=== T4.09 rerun")
force("FIO.iAuto", "TRUE"); wait(0.3); reset(); reset()
clear_cell(); force("FIO.iAuto", "TRUE"); reset()
snap("precondition", "mode alarms home FIO.iAtEntry FIO.iAtTurnEntry front atload")
fresh_start(); run_to("Release", 40)
write("PLC_PRG.fbFaults.bClearEver", "TRUE"); wait(0.3)
force("FIO.iAtLeftExit", "TRUE"); t0 = time.time(); wait_bit(9, 10)
log("T4.09 F09 %.1f s after the force" % (time.time() - t0))
log("T4.09 lamps G Y R St Sp Rs=%s rows %s" % (lamp_pattern(), alarm_rows()))
snap("T4.09 warning", "mode rm run rec alarms ack")
# keep the left exit blocked until a tall box has to go left (max 150 s)
prev = st(); seen = []; waited = None; t = time.time()
while time.time() - t < 150:
    s = st()
    if s != prev:
        seen.append("%s(%.0f)" % (s, time.time() - t)); prev = s
    if s == "UnloadLeft" or (s == "Turn" and b("tall") and b("atunl")):
        t1 = time.time(); u = []
        while time.time() - t1 < 6:
            u.append("%s/oU=%s" % (st(), unicode(rd("FIO.oUnload"))[0])); time.sleep(0.5)
        waited = " ".join(u); break
    if num("alarms") & 0x0EFF: break
    time.sleep(0.1)
log("T4.09 states while blocked: %s" % " ".join(seen))
log("T4.09 tall box with the left lane blocked, 6 s: %s" % waited)
snap("T4.09 blocked", "mode rm run rec alarms n FIO.oUnload atunl front tall")
unforce("FIO.iAtLeftExit"); t2 = time.time()
okc = trace("T4.09 after release", lambda: num("alarms") & 0x0EFF, 0.1, quiet=True)
t = time.time()
while time.time() - t < 15 and (b("FIO.iAtLeftExit") or b("FIO.iAtRightExit")): time.sleep(0.1)
log("T4.09 exits clear %.1f s after the release" % (time.time() - t2))
pulse("FIO.iReset"); wait(0.5)
snap("T4.09 Reset with exits clear", "alarms ack rec run")
okc = cycles(5)
log("RESULT T4.09 rerun: 5 clean cycles without restart %s" % okc)
stop_cell()
snap("end", "mode state run n ever alarms")
