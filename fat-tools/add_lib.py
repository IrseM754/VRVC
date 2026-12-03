# -*- coding: utf-8 -*-
import os
import io, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
L = io.open(D + r"\add_lib_log.txt", "w", encoding="utf-8")
def log(m): L.write(unicode(m) + u"\n"); L.flush()
try:
    proj = projects.primary
    lm = proj.find("Library Manager", True)[0]
    hits = []
    for lib in librarymanager.get_all_libraries():
        t = unicode(lib)
        if "SysTimeRtc" in t or "SysTimeCore" in t:
            hits.append(lib); log("repo: %s" % t)
    done = False
    for lib in hits:
        if "SysTimeRtc" in unicode(lib) and not done:
            try:
                lm.add_library(lib); log("added %s" % lib); done = True
            except Exception as e:
                log("add_library(obj) failed: %s" % e)
    if not done:
        for args in [("SysTimeRtc",), ("SysTimeRtc", "*", "System")]:
            try:
                lm.add_library(*args); log("added via %s" % (args,)); done = True; break
            except Exception as e:
                log("add_library%s failed: %s" % (args, e))
    for r in lm.get_libraries():
        log("lib: %s" % r)
    proj.save(); log("saved")
except Exception:
    log(traceback.format_exc())
log("END"); L.close()
