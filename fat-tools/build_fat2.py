# -*- coding: utf-8 -*-
# Import src, build, full download, start, boot application. Log to build_fat2_log.txt
import io, os, traceback, time
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
L = io.open(D + r"\build_fat2_log.txt", "w", encoding="utf-8")
def log(m): L.write(unicode(m) + u"\n"); L.flush()
try:
    execfile(D + r"\import_code.py")
    log(io.open(D + r"\import_code_log.txt", encoding="utf-8").read())
    proj = projects.primary
    app = proj.active_application
    app.build()
    msgs = []
    try:
        for m in system.get_message_objects():
            msgs.append(unicode(m))
    except Exception:
        msgs.append("messages n/a")
    log("build messages (errors/warnings):")
    for m in msgs:
        if "rror" in m or "arning" in m: log("  " + m)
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
