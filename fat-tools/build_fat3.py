# -*- coding: utf-8 -*-
# Import src + HMI pages, build; only if 0 errors: full download, start, boot application, save.
import io, os, traceback, time
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
L = io.open(D + r"\build_fat3_log.txt", "w", encoding="utf-8")
def log(m): L.write(unicode(m) + u"\n"); L.flush()
try:
    proj0 = projects.primary
    oa0 = online.create_online_application(proj0.active_application)
    if oa0.is_logged_in:
        oa0.logout(); log("logged out before import")
    execfile(D + r"\import_code.py")
    log(io.open(D + r"\import_code_log.txt", encoding="utf-8").read())
    execfile(D + r"\import_one.py")
    log(io.open(D + r"\import_one_log.txt", encoding="utf-8").read())
    proj = projects.primary
    app = proj.active_application
    app.build()
    errs = []
    for m in system.get_message_objects():
        t = unicode(m)
        sev = unicode(getattr(m, "severity", ""))
        if "Deprecation" in t: continue
        if "rror" in t or "arning" in t or "rror" in sev or "arning" in sev: log("  MSG [%s] %s" % (sev, t))
        if "rror" in sev or "Fatal" in sev:
            errs.append(t)
    log("error-like messages: %d" % len(errs))
    if errs:
        log("NOT DOWNLOADED (build errors)")
    else:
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
