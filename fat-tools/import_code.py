# -*- coding: utf-8 -*-
import io, os, traceback
D = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"fat-tools")
SRC = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"src")
DECL = "// ===== DECLARATION ====="
IMPL = "// ===== IMPLEMENTATION ====="
POUS = ["FB_Faults", "FB_ModeManager", "FB_Sequence", "FB_Outputs", "FB_HandControl", "FB_HmiData", "PLC_PRG", "FIO"]
msg = []
CR = chr(13); LF = chr(10)
MSEP = "// ===== METHOD "
MIMPL = "// ===== METHOD IMPLEMENTATION ====="
def methods(text):
    # Sections:  // ===== METHOD <name> =====  decl  // ===== METHOD IMPLEMENTATION =====  impl
    text = text.replace("\r\n", "\n")
    res = []
    chunks = text.split("\n" + MSEP)[1:]
    k = 0
    while k < len(chunks):
        head = chunks[k]
        name = head[:head.index(" =====")]
        decl = head.split("\n", 1)[1]
        impl = chunks[k + 1].split("\n", 1)[1]   # the METHOD IMPLEMENTATION chunk
        res.append((name, (decl.strip("\n") + "\n").replace("\n", "\r\n"),
                    (impl.strip("\n") + "\n").replace("\n", "\r\n")))
        k += 2
    return res
def split(text):
    text = text.replace("\r\n", "\n")
    if MSEP in text:
        text = text[:text.index("\n" + MSEP)]
    i = text.index(DECL) + len(DECL)
    if IMPL in text:
        j = text.index(IMPL)
        return (text[i:j].strip("\n") + "\n").replace("\n", "\r\n"), text[j+len(IMPL):].lstrip("\n").replace("\n", "\r\n")
    return (text[i:].strip("\n") + "\n").replace("\n", "\r\n"), None
try:
    proj = projects.primary
    app = proj.find("Application", True)[0]
    for name in POUS:
        with io.open(os.path.join(SRC, name + ".st"), "r", encoding="utf-8") as f:
            d, im = split(f.read())
        found = proj.find(name, True)
        if found:
            o = found[0]; msg.append("update " + name)
        else:
            o = app.create_pou(name=name, type=PouType.FunctionBlock); msg.append("create " + name)
        o.textual_declaration.replace(d)
        if im is not None:
            o.textual_implementation.replace(im)
        with io.open(os.path.join(SRC, name + ".st"), "r", encoding="utf-8") as f:
            ms = methods(f.read())
        for mname, md, mim in ms:
            mf = [c for c in o.get_children() if c.get_name() == mname]
            if mf:
                m = mf[0]; msg.append("  update method " + mname)
            else:
                m = o.create_method(mname); msg.append("  create method " + mname)
            m.textual_declaration.replace(md)
            m.textual_implementation.replace(mim)
    # DUT E_State: whole text is the declaration
    et = io.open(os.path.join(SRC, "E_State.st"), "r", encoding="utf-8").read().replace(CR + LF, LF)
    proj.find("E_State", True)[0].textual_declaration.replace(et.strip(LF).replace(LF, CR + LF) + CR + LF)
    msg.append("update E_State")
    em = io.open(os.path.join(SRC, "E_Mode.st"), "r", encoding="utf-8").read().replace(CR + LF, LF)
    proj.find("E_Mode", True)[0].textual_declaration.replace(em.strip(LF).replace(LF, CR + LF) + CR + LF)
    msg.append("update E_Mode")
    app.build()
    proj.save()
    msg.append("built+saved")
except Exception:
    msg.append(traceback.format_exc())
with io.open(D + r"\import_code_log.txt", "w", encoding="utf-8") as f:
    f.write(u"\n".join(unicode(m) for m in msg))
