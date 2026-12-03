# -*- coding: utf-8 -*-
import os
import io, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
out = io.open(D + r"\probe_log.txt", "w", encoding="utf-8")
try:
    app = projects.primary.active_application
    oa = online.create_online_application(app)
    out.write(u"logged_in=%s state=%s\n" % (oa.is_logged_in, oa.application_state))
    out.write(u"\n".join(d for d in dir(oa) if not d.startswith("_")))
except Exception:
    out.write(unicode(traceback.format_exc()))
out.close()
