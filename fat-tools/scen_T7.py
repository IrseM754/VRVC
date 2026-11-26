exec(io.open(D + r"\lib.py", encoding="utf-8").read())
to_hand(); wait(0.5)
if num("alarms"):
    force("FIO.iAuto", "TRUE"); reset(); to_hand()
clear_cell(); force("FIO.iAuto", "TRUE"); reset(); to_hand()
snap("precondition", "mode alarms home FIO.iAtEntry FIO.iAtTurnEntry front atload")
if not b("home") or b("FIO.iAtTurnEntry"):
    raise Exception("PRECONDITION: cell not clear")
wait(14)

log("=== T71 flush length (sampled tFlushET)")
to_auto(); reset(); start()
mx = "0"; t = time.time()
while time.time() - t < 25:
    s = st()
    if s == "Flush":
        mx = unicode(rd("PLC_PRG.fbSeq.tFlushET"))
    elif s == "Release" and time.time() - t > 1:
        break
    time.sleep(0.05)
log("T71 last tFlushET seen in Flush = %s; script time Start->Release %.1f s; alarms %s" % (mx, time.time() - t, rd("alarms")))
seen = set(); n0 = num("n"); t = time.time()
while num("n") < n0 + 3 and time.time() - t < 120:
    seen.add(st()); time.sleep(0.1)
log("T71 states over 3 cycles: %s; Flush seen: %s; n %d -> %d; ever %s" % (sorted(seen), "Flush" in seen, n0, num("n"), rd("ever")))
stop_cell()

log("=== T72 Tipp: one Step from Idle")
to_tipp(); wait(0.5); hmi("PLC_PRG.bHmiStep"); t0 = time.time()
waitfor("tippready", "TRUE", 25); log("T72 Flush step done after %.1f s (script); state %s tFlushET %s" % (time.time() - t0, st(), rd("PLC_PRG.fbSeq.tFlushET")))
watch_still("T72 paused", 5, "FIO.oEntryConveyor FIO.oFeederConveyor FIO.oLoad FIO.oTurn state")
hmi("PLC_PRG.bHmiStep"); wait(0.8); log("T72 next Step -> %s" % st())

log("=== T70 box left on the entry conveyor (Tipp -> Hand)")
waitfor("tippready", "TRUE", 25); hmi("PLC_PRG.bHmiStep"); wait(4.0)
log("T70 state %s before Hand" % st())
to_hand(); wait(0.5); snap("T70 Hand", "state FIO.iAtEntry FIO.iAtTurnEntry front")
to_auto(); reset(); start(); t = time.time()
wait_bit(12, 25); log("T70 F12 %.1f s after Start" % (time.time() - t))
snap("T70 F12", "state rm run alarms first FIO.oEntryConveyor FIO.oLoad FIO.iAtTurnEntry front")
log("T70 rows %s" % alarm_rows())
reset(); snap("T70 Reset with box", "alarms ack rec")
clear_cell(); force("FIO.iAuto", "TRUE"); reset(); snap("T70 Reset after removal", "alarms ack rec home")
fresh_start(); okf = trace("T70 flush", lambda: st() == "Release" or num("alarms") != 0, 25, quiet=True)
log("T70 fresh start reached Release: %s (alarms %s)" % (okf, rd("alarms")))

log("=== T73 regression 10 boxes")
ok = True; n0 = num("n"); write("PLC_PRG.fbFaults.bClearEver", "TRUE"); wait(0.3)
lanes = []
t = time.time(); prev = st(); tall = None
while num("n") < n0 + 10 and time.time() - t < 400:
    s = st()
    if s in ("UnloadLeft", "UnloadRight") and prev not in ("UnloadLeft", "UnloadRight"):
        lanes.append("%s/%s" % ("T" if b("tall") else "S", "L" if s == "UnloadLeft" else "R"))
    if num("alarms") & 0x0EFF:
        log("T73 fault %s" % rd("alarms")); ok = False; break
    prev = s; time.sleep(0.1)
log("T73 boxes (height/lane): %s" % " ".join(lanes))
snap("T73 end", "n nt ns ever alarms")
stop_cell()
log("=== T66 counters and cycle-time display (after T73)")
snap("T66 strings", "n nt ns FIO.oCounter PLC_PRG.fbSeq.nCycles " + CY)
hmi("PLC_PRG.bHmiResetCounters"); wait(0.5)
snap("T66 after Reset counters", "n nt ns FIO.oCounter PLC_PRG.fbSeq.nCycles " + CY)
snap("end", "mode state run n ever alarms")
