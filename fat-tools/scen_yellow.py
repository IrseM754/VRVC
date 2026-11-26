exec(io.open(D + r"\lib.py", encoding="utf-8").read())
log("=== T52b yellow lamp at 'E-stop released, not reset' (open point from run B)")
clear_cell(); force("FIO.iAuto", "TRUE"); reset(); wait(5.0)
snap("at rest before", "mode alarms PLC_PRG.fbSeq.bAtRest PLC_PRG.fbSeq.nInCell FIO.iAtEntry")
log("lamps at rest = %s" % lamp_pattern())
estop_press(); wait(0.5); log("E-stop pressed lamps = %s" % lamp_pattern())
estop_release(); t = time.time()
for k in range(8):
    log("+%.1f s after release: alarms %s mode %s bAtRest %s nInCell %s lamps %s" % (time.time() - t, rd("alarms"), rd("mode"),
        rd("PLC_PRG.fbSeq.bAtRest"), rd("PLC_PRG.fbSeq.nInCell"), lamps()))
    wait(0.5)
log("rows %s" % alarm_rows())
reset(); wait(0.5); snap("after Reset", "mode alarms estop")
