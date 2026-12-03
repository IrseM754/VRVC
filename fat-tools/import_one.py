# -*- coding: utf-8 -*-
import os
import io, sys, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
NAMES = [l.strip() for l in io.open(D + r"\import_names.txt", encoding="utf-8") if l.strip()]
msg = []
try:
    proj = projects.primary
    app = proj.find("Application", True)[0]
    for o in list(proj.get_children()):
        nm = o.get_name()
        if nm == "GlobalTextList" or nm in NAMES:
            o.remove(); msg.append("removed root " + nm)
    for n in NAMES:
        for o in proj.find(n, True):
            o.remove()
            msg.append("removed " + n)
        app.import_native(D + "\\" + n + ".export")
        msg.append("imported %s: %d" % (n, len(proj.find(n, True))))
    proj.save()
    msg.append("saved")
except Exception:
    msg.append(traceback.format_exc())
with io.open(D + r"\import_one_log.txt", "w", encoding="utf-8") as f:
    f.write(u"\n".join(unicode(m) for m in msg))
