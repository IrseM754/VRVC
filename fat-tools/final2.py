# -*- coding: utf-8 -*-
import os
import io, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
SRC = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"src")
msg = []
try:
    proj = projects.primary
    app = proj.active_application
    oa = online.create_online_application(app)
    oa.unforce_all_values(); msg.append("unforced all")
    oa.set_prepared_value("PLC_PRG.bHmiTipp", "FALSE"); oa.write_prepared_values(); msg.append("bHmiTipp FALSE")
    msg.append("forced now: %s" % list(oa.get_forced_expressions()))
    oa.create_boot_application(); msg.append("boot application created")
    proj.save(); msg.append("saved")
    for n in ["VIS_Overview", "VIS_Alarms", "VIS_Manual", "VIS_Diagnostics"]:
        v = proj.find(n, True)[0]
        proj.export_native([v], SRC + "\\" + n + ".export", recursive=True)
        msg.append("exported " + n)
    msg.append("done")
except Exception:
    msg.append(traceback.format_exc())
with io.open(D + r"\final2_log.txt", "w", encoding="utf-8") as f:
    f.write(u"\n".join(unicode(m) for m in msg))
