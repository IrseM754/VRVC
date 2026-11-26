log("=== login check (no download)")
log("logged in before: %s" % oa.is_logged_in)
if not oa.is_logged_in:
    oa.login(OnlineChangeOption.Never, False)
log("logged in: %s, state %s" % (oa.is_logged_in, oa.application_state))
if str(oa.application_state) != "run":
    oa.start(); wait(1.0)
log("state %s" % oa.application_state)
wait(2.0)
snap("plc", "mode state run alarms home atload FIO.iFioRunning FIO.iEmergencyStop FIO.iStop n")
