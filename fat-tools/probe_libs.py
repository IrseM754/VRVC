# -*- coding: utf-8 -*-
import os
import io, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
out = io.open(D + r"\probe_libs_log.txt", "w", encoding="utf-8")
try:
    proj = projects.primary
    lm = proj.find("Library Manager", True)[0]
    out.write(u"libman: %s\n" % lm)
    for r in lm.get_libraries():
        out.write(u"lib: %s\n" % r)
    out.write(u"methods: %s\n" % [m for m in dir(lm) if not m.startswith("_")])
    for name in ["SysTimeRtc", "CAA DTU", "SysTime"]:
        try:
            res = librarymanager.find_library(name)
            out.write(u"repo %s: %s\n" % (name, res))
        except Exception as e:
            out.write(u"repo %s err %s\n" % (name, e))
except Exception:
    out.write(unicode(traceback.format_exc()))
out.write(u"END\n"); out.close()
