oa.unforce_all_values(); log("all forces released at start")
log("=== stage1-fat-4 run C2 (T1b, T01, T4x)")
snap("start", "mode state run alarms home atload FIO.iFioRunning FIO.iEmergencyStop FIO.iStop n")
for _blk in ["scen_T1b.py", "scen_T01c.py", "scen_T4.py"]:
    log("##### BLOCK %s" % _blk)
    try:
        exec(io.open(D + "\\" + _blk, encoding="utf-8").read())
        log("##### BLOCK %s DONE" % _blk)
    except Exception:
        log("##### BLOCK %s ERROR\n%s" % (_blk, unicode(traceback.format_exc())))
        try:
            oa.unforce_all_values(); log("all forces released")
        except Exception:
            pass
        if "not logged" in unicode(traceback.format_exc()).lower():
            break
