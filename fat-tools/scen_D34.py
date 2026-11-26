exec(io.open(D + r"\lib.py", encoding="utf-8").read())
SQ = "PLC_PRG.fbSeq."
CNT = "n nt ns FIO.oCounter " + SQ + "nIn " + SQ + "nInCell FIO.iAtEntry " + SQ + "bAtRest " + SQ + "bCountMismatch alarms"
def rows_now(): return alarm_rows()
log("=== stage1-fat-3 D3/D4 checks")
force("FIO.iAuto", "TRUE"); wait(0.3); reset(); reset()
clear_cell(); force("FIO.iAuto", "TRUE"); reset()
snap("precondition", "mode alarms home FIO.iAtEntry FIO.iAtTurnEntry front atload")
# ---- T57b: counting at the exits, in/out balance -----------------------------
log("=== T57b counter at the exits (D4)")
hmi("PLC_PRG.bHmiResetCounters"); write("PLC_PRG.fbFaults.bClearEver", "TRUE"); wait(0.5)
snap("counters reset", CNT)
fresh_start()
t0 = time.time(); last = None; tun = None; delays = []; nprev = num("n"); cmax = -99; cmin = 99; f13 = False
while time.time() - t0 < 200 and num("n") < 5:
    s = st()
    if s != last:
        if last in ("UnloadLeft", "UnloadRight"): tun = time.time()
        last = s
    n = num("n")
    if n != nprev:
        if tun: delays.append(round(time.time() - tun, 1))
        log("exit count %d -> %d (%.1f s after the last unload completion) %s" % (nprev, n, time.time() - tun if tun else -1, rd(SQ + "nInCell")))
        nprev = n
    c = num(SQ + "nInCell"); cmax = max(cmax, c); cmin = min(cmin, c)
    if num("alarms") & 0x1000: f13 = True
    time.sleep(0.1)
log("T57b exit counts after unload completion: %s; nInCell running min %d max %d; F13 while running: %s" % (delays, cmin, cmax, f13))
snap("T57b running", CNT + " PLC_PRG.fbHmi.sBoxBalance")
stop_cell()
okr = trace("to rest", lambda: b(SQ + "bAtRest"), 40, quiet=True)
wait(5.0)
snap("T57b at rest +5 s", CNT + " PLC_PRG.fbHmi.sBoxBalance")
log("RESULT T57b: at rest %s, nInCell == staged box %s, F13 %s, counter == total %s, tall+short == total %s" % (
    okr, num(SQ + "nInCell") == (1 if b("FIO.iAtEntry") else 0), (num("alarms") & 0x1000) != 0,
    num("FIO.oCounter") == num("n"), num("nt") + num("ns") == num("n")))
# ---- T68: F13 injection (box lost) --------------------------------------------
log("=== T68 F13 box count mismatch (D4), injection: in-count +1 at rest")
nin = num(SQ + "nIn"); write(SQ + "nIn", str(nin + 1)); t = time.time()
okf = wait_bit(13, 10)
log("T68 F13 %.1f s after the injection (PC clock %s)" % (time.time() - t, time.strftime("%H:%M:%S")))
log("T68 rows: %s" % rows_now())
log("T68 lamps G Y R St Sp Rs = %s" % lamp_pattern())
snap("T68 F13", "alarms ack first PLC_PRG.fbHmi.sWarning PLC_PRG.fbHmi.sBoxBalance PLC_PRG.bWarning PLC_PRG.fbModes.bStartAllowed PLC_PRG.fbFaults.bResetUseful PLC_PRG.fbFaults.aTime[13]")
reset(); wait(0.5)
snap("T68 after Reset", "alarms ack " + SQ + "nIn " + SQ + "nInCell n FIO.iAtEntry PLC_PRG.fbHmi.sBoxBalance")
t = time.time(); rel = False
while time.time() - t < 6:
    if num("alarms") & 0x1000: rel = True
    time.sleep(0.2)
log("RESULT T68: F13 latched %s, re-latched within 6 s after Reset %s, alarms now %s" % (okf, rel, rd("alarms")))
# ---- T68b: negative balance re-synced silently (stage1-fat-4, option b) -----------
log("=== T68b negative balance (a written-off box reaches the exit later): no F13, silent re-sync")
nin = num(SQ + "nIn"); write(SQ + "nIn", str(nin - 1)); t = time.time(); rel = False
while time.time() - t < 6:
    if num("alarms") & 0x1000: rel = True
    time.sleep(0.2)
snap("T68b after 6 s", "alarms " + SQ + "nIn " + SQ + "nInCell n FIO.iAtEntry " + SQ + "bAtRest PLC_PRG.fbHmi.sBoxBalance")
log("RESULT T68b: F13 raised %s (expected False), in cell == staged box %s" % (rel, num(SQ + "nInCell") == (1 if b("FIO.iAtEntry") else 0)))
# ---- T60b: alarm time in the rows (D3) -------------------------------------------
log("=== T60b alarm rows with time (D3)")
force("FIO.iLowBox", "FALSE"); force("FIO.iHighBox", "TRUE"); okf = wait_bit(7, 3); pc = time.strftime("%H:%M:%S")
log("T60b F07 latched %s, PC clock %s, aTime[7] %s" % (okf, pc, rd("PLC_PRG.fbFaults.aTime[7]")))
log("T60b rows: %s" % rows_now())
unforce("FIO.iHighBox"); unforce("FIO.iLowBox"); wait(0.5); reset(); wait(0.5)
estop_press(); wait(1.0); pc = time.strftime("%H:%M:%S")
log("T60b E-stop, PC clock about %s, aTime[0] %s" % (pc, rd("PLC_PRG.fbFaults.aTime[0]")))
log("T60b rows: %s" % rows_now())
estop_release(); wait(0.5); reset(); wait(0.5)
snap("T60b after Reset", "mode alarms estop")
# ---- back to a normal run ---------------------------------------------------------
force("FIO.iAuto", "TRUE"); reset()
if not b("home"): clear_cell(); force("FIO.iAuto", "TRUE"); reset()
fresh_start(); okc = cycles(3)
log("RESULT D3/D4 block: 3 clean cycles afterwards %s" % okc)
stop_cell()
snap("end", "mode state run n alarms " + SQ + "nInCell")
