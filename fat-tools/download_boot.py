# -*- coding: utf-8 -*-
# full download of the saved project + start + boot application (needs the PLC running)
import os
import io, traceback, time
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
L = io.open(D + r"\download_log.txt", "w", encoding="utf-8")
def log(m): L.write(unicode(m) + u"\n"); L.flush()
try:
    proj = projects.primary
    app = proj.active_application
    oa = online.create_online_application(app)
    if oa.is_logged_in:
        try:
            oa.unforce_all_values(); log("unforced all")
        except Exception as e:
            log("unforce: %s" % e)
        oa.logout(); log("logged out")
    oa.login(OnlineChangeOption.Never, True); log("logged in, full download")
    time.sleep(1)
    oa.start(); log("started, state %s" % oa.application_state)
    oa.create_boot_application(); log("boot application created")
    proj.save(); log("saved")
    log("END")
except Exception:
    log(traceback.format_exc())
L.close()
