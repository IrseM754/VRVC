# -*- coding: utf-8 -*-
import os
import io, traceback, time
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
L = io.open(D + r"\build_check_log.txt", "w", encoding="utf-8")
def log(m): L.write(unicode(m) + u"\n"); L.flush()
try:
    proj = projects.primary
    app = proj.active_application
    oa0 = online.create_online_application(app)
    if oa0.is_logged_in:
        oa0.logout(); log("logged out before import")
    exec(io.open(D + r"\import_code.py", encoding="utf-8").read())
    log(io.open(D + r"\import_code_log.txt", encoding="utf-8").read())
    app.build()
    cats = system.get_message_categories()
    nerr = 0
    for c in cats:
        desc = system.get_message_category_description(c)
        if "uild" not in desc and "ompile" not in desc: continue
        for m in system.get_message_objects(c):
            sev = unicode(m.severity)
            log("[%s] %s: %s" % (desc, sev, unicode(m)))
            if "rror" in sev or "Fatal" in sev: nerr += 1
    log("BUILD ERRORS: %d" % nerr)
    if nerr == 0:
        oa = online.create_online_application(app)
        try:
            oa.unforce_all_values(); log("unforced all")
        except Exception as e:
            log("unforce: %s" % e)
        if oa.is_logged_in:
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
