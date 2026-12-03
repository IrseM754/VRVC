# -*- coding: utf-8 -*-
import os
import io, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
msg = []
try:
    proj = projects.primary
    for n in ["VIS_Overview", "VIS_Alarms", "VIS_Manual", "VIS_Diagnostics", "GlobalTextList"]:
        f = proj.find(n, True)
        msg.append("%s: %d %s" % (n, len(f), ""))
    v = proj.find("VIS_Diagnostics", True)[0]
    proj.export_native([v], D + r"\cur_diag.export", recursive=True)
    s = io.open(D + r"\cur_diag.export", encoding="utf-8").read()
    msg.append("bLampTest in current VIS_Diagnostics: %d" % s.count("bLampTest"))
except Exception:
    msg.append(traceback.format_exc())
with io.open(D + r"\probe_vis_log.txt", "w", encoding="utf-8") as f:
    f.write(u"\n".join(unicode(m) for m in msg))
