# -*- coding: utf-8 -*-
# Samples online values and logs every change with a timestamp.
import os
import io, time, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
DUR = 330.0
VARS = ["PLC_PRG.eState", "FIO.iAtEntry", "FIO.oFeederConveyor", "FIO.oEntryConveyor",
        "PLC_PRG.bRunning", "PLC_PRG.fbSeq.nTotal", "PLC_PRG.bStopRequest"]
END = ["PLC_PRG.fbFaults.tMaxF01", "PLC_PRG.fbFaults.tMaxF02", "PLC_PRG.fbFaults.tMaxF03",
       "PLC_PRG.fbFaults.tMaxF04", "PLC_PRG.fbFaults.tMaxF05", "PLC_PRG.fbFaults.wAlarmsEver",
       "PLC_PRG.fbSeq.nTall", "PLC_PRG.fbSeq.nShort"]
out = io.open(D + r"\measure_log.txt", "w", encoding="utf-8")
try:
    app = projects.primary.active_application
    oa = online.create_online_application(app)
    oa.set_prepared_value("PLC_PRG.fbFaults.bClearEver", "TRUE")
    oa.write_prepared_values()
    t0 = time.time()
    last = None
    n = 0
    while time.time() - t0 < DUR:
        vals = tuple(oa.read_value(v) for v in VARS)
        n += 1
        if vals != last:
            out.write(u"%8.3f %s\n" % (time.time() - t0, u" ".join(unicode(x) for x in vals)))
            last = vals
    out.write(u"samples %d\n" % n)
    for v in END:
        out.write(u"%s = %s\n" % (v, unicode(oa.read_value(v))))
except Exception:
    out.write(unicode(traceback.format_exc()))
out.close()
