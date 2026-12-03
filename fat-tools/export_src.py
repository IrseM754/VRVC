# -*- coding: utf-8 -*-
import os
import io, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
msg = []
try:
    proj = projects.primary
    v = proj.find("VIS_Hand", True)
    msg.append("VIS_Hand count %d parent %s" % (len(v), v[0].parent.get_name()))
    proj.export_native([v[0]], os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"src\VIS_Hand.export"), recursive=True)
    msg.append("exported")
    for o in proj.get_children():
        msg.append("root: " + o.get_name())
    app = proj.find("Application", True)[0]
    for o in app.get_children():
        msg.append("app: " + o.get_name())
except Exception:
    msg.append(traceback.format_exc())
with io.open(D + r"\export_src_log.txt", "w", encoding="utf-8") as f:
    f.write(u"\n".join(unicode(m) for m in msg))
