# Generate VIS_Overview / VIS_Alarms / VIS_Manual / VIS_Diagnostics (ISA-101 style)
from vislib import *

# ARGB colours (uint)
def argb(r, g, b, a=255): return (a << 24) | (r << 16) | (g << 8) | b
BG      = argb(200, 200, 200)   # page background
PANEL   = argb(214, 214, 214)
BOX     = argb(228, 228, 228)
FRAME   = argb(128, 128, 128)
OFF     = argb(176, 176, 176)   # inactive sensor / stopped actuator
ON      = argb(64, 64, 64)      # active sensor / running actuator
NAVBG   = argb(150, 150, 150)
NAVSEL  = argb(90, 90, 90)
RED     = argb(220, 0, 0)
YELLOW  = argb(240, 205, 0)
NONE    = argb(0, 0, 0, 0)      # transparent

ID_X, ID_Y, ID_W, ID_H, ID_CX, ID_CY = 1649127785, 357335551, 2422045748, 2134141914, 550940142, 1473355128
ID_FILL, ID_FRAME, ID_AFILL, ID_AFRAME = 2812299069, 494569607, 493260384, 135947015
ID_TOGGLE, ID_TEXTVAR, ID_INPUTVAR, ID_HALIGN = 1999528970, 2477733581, 1186196937, 2340015797

NAV_TMPL = '''<Dictionary Type="System.Collections.Hashtable" Name="VisualElementInputActions">
                <Entry>
                  <Key>
                    <Single Type="string">OnMouseClick</Single>
                  </Key>
                  <Value>
                    <Array Type="{69265815-ba9d-4bec-bfcb-427fb9172844}">
                      <Single Type="{b4c3a27b-74e5-4a67-bfa9-12f8c8cda31f}" Method="IArchivable">
                        <Single Name="AssignExpr" Type="string"></Single>
                        <Null Name="Assign" />
                        <Single Name="Assign33" Type="string">%s</Single>
                        <Single Name="Type" Type="{a418300c-fdec-47d4-86a4-53b5a5f941fa}">Assignment</Single>
                      </Single>
                    </Array>
                  </Value>
                </Entry>
              </Dictionary>'''

def pos(b, x, y, w, h):
    for p, v in ((ID_X, x), (ID_Y, y), (ID_W, w), (ID_H, h), (ID_CX, x + w // 2), (ID_CY, y + h // 2)):
        b = setp(b, p, v, "int")
    return b

def rect(x, y, w, h, fill=BOX, frame=FRAME, afill=None, aframe=None, toggle=None,
         text=None, textvar=None, left=False, nav=None):
    b = pos(T["rect"], x, y, w, h)
    b = setcolor(b, ID_FILL, fill); b = setcolor(b, ID_FRAME, frame)
    b = setcolor(b, ID_AFILL, afill if afill is not None else fill)
    b = setcolor(b, ID_AFRAME, aframe if aframe is not None else frame)
    b = setp(b, ID_TOGGLE, toggle or "")
    if text is not None:
        b = settext(b, text)
    if textvar:
        b = setp(b, ID_TEXTVAR, textvar)
    if left:
        b = setp(b, ID_HALIGN, "LEFT")
    if nav:
        b = b.replace('<Dictionary Type="System.Collections.Hashtable" Name="VisualElementInputActions" />', NAV_TMPL % nav, 1)
    return b

def label(x, y, w, h, text, left=True):
    return rect(x, y, w, h, fill=NONE, frame=NONE, text=text, left=left)

def tap(x, y, w, h, text, var):
    b = pos(T["tap"], x, y, w, h); b = settext(b, text); return setp(b, ID_INPUTVAR, var)

def toggle(x, y, w, h, text, var):
    b = pos(T["toggle"], x, y, w, h); b = settext(b, text); return setp(b, ID_INPUTVAR, var)

def ind(x, y, var, kind="on", size=18):
    """Indicator square: on = dark grey, yellow = attention, red = fault."""
    af = {"on": ON, "yellow": YELLOW, "red": RED}[kind]
    return rect(x, y, size, size, fill=OFF, frame=FRAME, afill=af, aframe=FRAME, toggle=var)

PAGES = [("VIS_Overview", "Overview"), ("VIS_Alarms", "Alarms"),
         ("VIS_Manual", "Manual"), ("VIS_Diagnostics", "Diagnostics")]
H = "PLC_PRG.fbHand."; O = "PLC_PRG.fbOut."; S = "PLC_PRG.fbSeq."; F = "PLC_PRG.fbFaults."; M = "PLC_PRG.fbHmi."

def header(cur):
    e = [rect(0, 0, 1024, 768, fill=BG, frame=BG),          # page background
         rect(0, 0, 1024, 52, fill=NAVBG, frame=NAVBG)]
    for k, (vis, name) in enumerate(PAGES):
        sel = vis == cur
        e.append(rect(8 + k * 128, 8, 120, 36, fill=NAVSEL if sel else PANEL, frame=FRAME,
                      text=("[ %s ]" % name) if sel else name, nav=None if sel else vis))
    # status strip
    e.append(rect(530, 8, 110, 36, text="Mode: %s", textvar=M + "sMode"))
    e.append(rect(646, 8, 220, 36, text="%s", textvar=M + "sCellState"))
    e.append(rect(872, 8, 144, 36, fill=PANEL, afill=RED, toggle=M + "bBannerRed",
                  text="%s", textvar=M + "sAlarmSummary", nav="VIS_Alarms"))
    e.append(rect(872, 46, 144, 4, fill=NAVBG, frame=NAVBG, afill=YELLOW, aframe=YELLOW, toggle=M + "bBannerYellow"))
    return e

# ---------------------------------------------------------------- Overview
def overview():
    e = header("VIS_Overview")
    e.append(label(20, 62, 400, 24, "Cell overview  (dark = active / running)"))
    # feeder + entry conveyor
    e.append(rect(30, 330, 200, 36, fill=OFF, afill=ON, toggle="FIO.oFeederConveyor"))
    e.append(label(30, 368, 200, 22, "Feeder conveyor", left=False))
    e.append(rect(240, 330, 290, 36, fill=OFF, afill=ON, toggle="FIO.oEntryConveyor"))
    e.append(label(240, 368, 290, 22, "Entry conveyor", left=False))
    e.append(ind(226, 306, "FIO.iAtEntry")); e.append(label(160, 284, 120, 20, "At entry"))
    # height curtain
    e.append(rect(318, 250, 6, 80, fill=FRAME, frame=FRAME))
    e.append(ind(296, 254, "FIO.iHighBox")); e.append(label(242, 254, 52, 18, "High"))
    e.append(ind(296, 280, "FIO.iLowBox"));  e.append(label(242, 280, 52, 18, "Low"))
    e.append(label(250, 228, 160, 20, "Height curtain"))
    e.append(ind(506, 306, "FIO.iAtTurnEntry")); e.append(label(450, 284, 160, 20, "At turntable entry"))
    # turntable
    e.append(rect(540, 290, 120, 116, fill=PANEL, afill=OFF, toggle="FIO.oTurn"))
    e.append(rect(556, 336, 88, 24, fill=BOX, afill=ON, toggle="FIO.iAtFront", text="box"))
    e.append(rect(546, 296, 50, 20, fill=OFF, afill=ON, toggle="FIO.oLoad", text="Load"))
    e.append(rect(604, 296, 50, 20, fill=OFF, afill=ON, toggle="FIO.oUnload", text="Unl."))
    e.append(rect(546, 380, 50, 20, fill=OFF, afill=ON, toggle="FIO.iAtLoad", text="@load"))
    e.append(rect(604, 380, 50, 20, fill=OFF, afill=ON, toggle="FIO.iAtUnload", text="@unl."))
    e.append(rect(500, 412, 200, 26, text="%s", textvar=M + "sTable"))
    # left lane (up) and right lane (down)
    e.append(rect(582, 110, 36, 176, fill=OFF, afill=ON, toggle="FIO.oLeftConveyor"))
    e.append(ind(624, 262, "FIO.iAtLeftEntry")); e.append(label(646, 262, 140, 20, "At left entry"))
    e.append(ind(624, 114, "FIO.iAtLeftExit"));  e.append(label(646, 114, 140, 20, "At left exit"))
    e.append(label(470, 90, 260, 20, "Left lane (tall boxes)", left=False))
    e.append(rect(582, 444, 36, 176, fill=OFF, afill=ON, toggle="FIO.oRightConveyor"))
    e.append(ind(624, 448, "FIO.iAtRightEntry")); e.append(label(646, 448, 140, 20, "At right entry"))
    e.append(ind(624, 596, "FIO.iAtRightExit"));  e.append(label(646, 596, 140, 20, "At right exit"))
    e.append(label(470, 622, 260, 20, "Right lane (short boxes)", left=False))
    # status panel
    x = 800
    e.append(rect(x - 8, 80, 224, 676, fill=PANEL))
    e.append(rect(x, 90, 208, 30, text="Mode: %s", textvar=M + "sMode"))
    e.append(rect(x, 126, 208, 30, text="Run mode: %s", textvar=S + "sRunMode"))
    e.append(rect(x, 162, 208, 30, text="Step: %s", textvar=S + "sStep"))
    e.append(rect(x, 198, 208, 44, text="%s", textvar=M + "sCellState"))
    e.append(rect(x, 248, 208, 30, fill=PANEL, frame=PANEL, text="%s", textvar=M + "sReady"))
    e.append(label(x, 300, 208, 22, "Boxes sorted", left=False))
    e.append(rect(x, 324, 208, 30, text="Total: %d", textvar=S + "nTotal"))
    e.append(rect(x, 360, 208, 30, text="Tall (left): %d", textvar=S + "nTall"))
    e.append(rect(x, 396, 208, 30, text="Short (right): %d", textvar=S + "nShort"))
    e.append(tap(x, 436, 208, 36, "Reset counters", "PLC_PRG.bHmiResetCounters"))
    e.append(rect(x, 490, 208, 30, fill=BOX, afill=RED, toggle=M + "bBannerRed",
                  text="%s", textvar=M + "sAlarmSummary", nav="VIS_Alarms"))
    e.append(rect(x, 526, 208, 30, fill=BOX, afill=YELLOW, toggle="PLC_PRG.bWarning",
                  text="%s", textvar=M + "sWarning"))
    e.append(label(x, 566, 208, 20, "Cycle time, box to box", left=False))
    e.append(rect(x, 588, 208, 28, text="%s", textvar=M + "sCycle1"))
    e.append(rect(x, 620, 208, 28, text="%s", textvar=M + "sCycle2"))
    e.append(rect(x, 652, 208, 28, text="%s", textvar=M + "sCycle3"))
    e.append(rect(x, 684, 208, 28, text="%s", textvar=M + "sBoxBalance"))
    e.append(label(x, 716, 208, 36, "(reset with the counters)", left=False))
    # recovery after a stopping fault (text empty otherwise)
    e.append(rect(30, 470, 440, 40, fill=BG, frame=BG, afill=YELLOW, aframe=FRAME,
                  toggle="PLC_PRG.bRecoveryNeeded", text="%s", textvar=M + "sRecovery"))
    return e

# ---------------------------------------------------------------- Alarms
def alarms():
    e = header("VIS_Alarms")
    e.append(label(20, 62, 600, 24, "Active alarms  (blinking = not acknowledged, steady = acknowledged)"))
    e.append(rect(640, 60, 180, 28, text="%s", textvar=M + "sAlarmSummary"))
    for i in range(1, 14):
        y = 96 + (i - 1) * 40
        e.append(rect(16, y, 992, 34, fill=BOX, afill=YELLOW, toggle=M + "aRowYellow[%d]" % i))
        e.append(rect(16, y, 992, 34, fill=NONE, frame=FRAME, afill=RED, toggle=M + "aRowRed[%d]" % i,
                      text="%s", textvar=M + "aRow[%d]" % i, left=True))
    e.append(tap(16, 622, 200, 44, "Reset", "PLC_PRG.bHmiReset"))
    e.append(label(230, 622, 780, 44,
                   "Reset: F01-F06 retry. F07-F12: cause present -> acknowledged, cause gone -> cleared. F13: re-syncs the box count. E-stop: release first."))
    e.append(rect(16, 676, 300, 30, text="First fault: F%d", textvar="PLC_PRG.nFirstFault"))
    return e

# ---------------------------------------------------------------- Manual
def manual():
    e = header("VIS_Manual")
    e.append(label(20, 62, 600, 22, "Manual (Hand: hold-to-run, Turn: tap to toggle)   dark = on"))
    for k, t in enumerate(["Output", "Blocked", "Held", "Request", "Rejected"]):
        e.append(label(212 + k * 62, 88, 62, 20, t, left=False))
    rows = [("Feeder", H + "bHmiFeeder", "FIO.oFeederConveyor", O + "bBlkFeeder"),
            ("Entry", H + "bHmiEntry", "FIO.oEntryConveyor", O + "bBlkEntry"),
            ("Load (unload: LEFT)", H + "bHmiLoad", "FIO.oLoad", O + "bBlkLoad"),
            ("Unload (unload: RIGHT)", H + "bHmiUnload", "FIO.oUnload", O + "bBlkUnload"),
            ("Left exit belt", H + "bHmiLeftConv", "FIO.oLeftConveyor", None),
            ("Right exit belt", H + "bHmiRightConv", "FIO.oRightConveyor", None)]
    y = 112
    for text, var, out, blk in rows:
        e.append(tap(16, y, 184, 36, text, var))
        e.append(ind(234, y + 8, out))
        if blk: e.append(ind(296, y + 8, blk, "yellow"))
        y += 46
    e.append(tap(16, y, 184, 36, "Turn (toggle)", H + "bHmiTurn"))
    e.append(ind(234, y + 8, "FIO.oTurn"))
    e.append(ind(296, y + 8, O + "bBlkTurn", "yellow"))
    e.append(ind(358, y + 8, O + "bTurnHeld", "yellow"))
    e.append(ind(420, y + 8, H + "bTurnReq"))
    e.append(ind(482, y + 8, H + "bTurnRejected", "yellow"))
    y += 56
    e.append(rect(16, y, 500, 30, fill=BOX, afill=YELLOW, toggle=H + "bHoldExpired",
                  text="%s", textvar=H + "sHint", left=True))
    y += 40
    e.append(label(16, y, 500, 22, "Hand: selector Manual + Hand/Tipp off.  Tipp: Hand/Tipp on, step with Start or Step."))
    # Home (Grundstellungsfahrt) and table-position reason
    y += 36
    e.append(tap(16, y, 184, 36, "Home (Grundstellung)", H + "bHmiHome"))
    e.append(rect(210, y, 520, 36, fill=BOX, afill=YELLOW, toggle=H + "bHomeRejected",
                  text="%s", textvar=H + "sHomeMsg", left=True))
    y += 46
    e.append(rect(16, y, 714, 30, fill=BG, frame=BG, afill=YELLOW, aframe=FRAME,
                  toggle=H + "bRollerPosUnknown", text="%s", textvar=H + "sRollerInfo", left=True))
    # right column: mode switch, Tipp
    x = 560
    e.append(rect(x - 8, 84, 452, 420, fill=PANEL))
    e.append(toggle(x, 96, 200, 40, "Hand / Tipp", "PLC_PRG.bHmiTipp"))
    e.append(ind(x + 212, 107, "PLC_PRG.bHmiTipp")); e.append(label(x + 236, 106, 200, 20, "Tipp selected"))
    e.append(rect(x, 150, 200, 30, text="Mode: %s", textvar=M + "sMode"))
    e.append(rect(x + 210, 150, 226, 30, text="Run mode: %s", textvar=S + "sRunMode"))
    e.append(rect(x, 190, 436, 30, text="Step: %s", textvar=S + "sStep"))
    e.append(tap(x, 236, 200, 44, "Step (= Start in Tipp)", "PLC_PRG.bHmiStep"))
    e.append(ind(x + 212, 239, S + "bTippReady", "yellow", 36))
    e.append(label(x + 256, 246, 180, 22, "ready, press Start"))
    e.append(ind(x + 212, 287, S + "bStepActive", "on", 36))
    e.append(label(x + 256, 294, 180, 22, "step running"))
    e.append(rect(x, 340, 436, 30, text="%s", textvar=M + "sCellState"))
    return e

# ---------------------------------------------------------------- Diagnostics
def diagnostics():
    e = header("VIS_Diagnostics")
    e.append(label(20, 62, 600, 22, "Watchdogs (elapsed / limit)"))
    for i in range(1, 6):
        e.append(rect(16, 86 + (i - 1) * 34, 480, 30, text="%s", textvar=M + "aWd[%d]" % i, left=True))
    e.append(label(20, 262, 400, 22, "Interlock permits  (dark = permitted)"))
    perms = [("Global", "bPermitGlobal"), ("Load roller", "bPermitLoad"), ("Unload roller", "bPermitUnload"),
             ("Turn", "bPermitTurn"), ("Turn start (Hand)", "bPermitTurnStart"), ("Entry conveyor", "bPermitEntry"),
             ("Feeder", "bPermitFeeder")]
    for k, (t, v) in enumerate(perms):
        e.append(ind(20, 290 + k * 28, O + v)); e.append(label(46, 289 + k * 28, 200, 20, t))
    e.append(label(540, 62, 460, 22, "Blocked flags  (now / seen since clear)"))
    blks = [("Load", "bBlkLoad"), ("Unload", "bBlkUnload"), ("Turn", "bBlkTurn"),
            ("Entry", "bBlkEntry"), ("Feeder", "bBlkFeeder"), ("Turn held", "bTurnHeld")]
    for k, (t, v) in enumerate(blks):
        y = 90 + k * 28
        e.append(ind(540, y, O + v, "yellow"))
        e.append(ind(566, y, O + v + "Seen", "yellow"))
        e.append(label(592, y - 1, 200, 20, t))
    e.append(tap(540, 266, 220, 36, "Clear blocked latches", O + "bClearDiag"))
    e.append(label(540, 320, 460, 22, "Faults ever latched since clear"))
    e.append(rect(540, 344, 460, 30, text="wAlarmsEver = %d", textvar=F + "wAlarmsEver", left=True))
    e.append(rect(540, 380, 460, 30, text="%s", textvar=M + "sEverList", left=True))
    e.append(tap(540, 420, 220, 36, "Clear wAlarmsEver", F + "bClearEver"))
    e.append(rect(540, 480, 220, 30, text="Hold limit hit (Hand)", fill=BOX, afill=YELLOW, toggle=H + "bHoldExpired"))
    return e

for name, fn in (("VIS_Overview", overview), ("VIS_Alarms", alarms), ("VIS_Manual", manual), ("VIS_Diagnostics", diagnostics)):
    print(name, finish(fn(), name))
