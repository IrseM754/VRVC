# Helpers to build CODESYS visualization exports from tpl2.export (CPython 3).
import re, uuid, os
D = os.path.dirname(os.path.abspath(__file__))
TPL = open(os.path.join(D, "tpl2.export"), encoding="utf-8").read()
START = '          <List Name="VisualElementList" Type="{ef9d0b20-c96e-48db-b361-2ded4063150e}">\n'
END = '          </List>\n          <Single Name="BackgroundBitmapId"'
EL_OPEN = '            <Single Type="{f86c2928-8614-4cca-824b-e819ac4d58c4}" Method="IArchivable">\n'
EL_CLOSE = '            </Single>\n'
ITEM = '                  <Single Type="{c694e3a2-5c0b-4177-ab35-cb06bd5a6a02}" Method="IArchivable">\n                    <Single Name="Id" Type="long">%d</Single>\n                    <Single Name="Value" Type="%s">%s</Single>\n                  </Single>\n'

def blocks(src):
    i = src.index(START) + len(START); j = src.index(END)
    body = src[i:j]; out = []; pos = 0
    while True:
        a = body.find(EL_OPEN, pos)
        if a < 0: break
        b = body.find("\n" + EL_CLOSE, a) + 1 + len(EL_CLOSE)
        out.append(body[a:b]); pos = b
    return out

T = {}
for blk in blocks(TPL):
    tn = re.search(r'VisualElementTypeName" Type="string">([^<]+)<', blk).group(1)
    if tn == "VisuFbElemButton":
        T["toggle" if "Visu_ToggleInput" in blk else "tap"] = blk
    elif tn == "VisuFbElemSimple" and "1999528970" in blk:
        T["rect"] = blk
    elif tn == "VisuFbElemSimple":
        T["textbox"] = blk
    else:
        T.setdefault(tn, blk)

def esc(v): return str(v).replace("&","&amp;").replace("<","&lt;").replace(">","&gt;")

def setp(blk, pid, val, typ="string"):
    pat = re.compile(r'(<Single Name="Id" Type="long">%d</Single>\s*<Single Name="Value" Type="[^"]+">)[^<]*(</Single>)' % pid)
    if pat.search(blk):
        return pat.sub(lambda m: m.group(1) + esc(val) + m.group(2), blk, count=1)
    # insert new member at end of member list
    k = blk.index('                </List>\n              </Single>\n              <Single Name="VisualElementName"')
    return blk[:k] + ITEM % (pid, typ, esc(val)) + blk[k:]

from colorpart import setcolor

def settext(blk, text):
    blk = setp(blk, 390574330, text)
    if "823443203" not in blk:
        blk = setp(blk, 823443203, "0")
    return blk

def finish(blks, name, guid=None):
    out = []
    for n, blk in enumerate(blks):
        if "823443203" in blk:
            blk = setp(blk, 823443203, str(2000 + n))
        blk = re.sub(r'(VisualElementIdentifier" Type="string">)GenElemInst_\d+', r'\g<1>GenElemInst_%d' % (100 + n), blk)
        blk = re.sub(r'(VisualElementIdentification" Type="System.Guid">)[0-9a-f-]+', lambda m: m.group(1) + str(uuid.uuid4()), blk)
        blk = re.sub(r'(VisualElementId" Type="int">)\d+', r'\g<1>%d' % n, blk)
        out.append(blk)
    i = TPL.index(START) + len(START); j = TPL.index(END)
    res = TPL[:i] + "".join(out) + TPL[j:]
    res = re.sub(r'(UniqueIdGenerator" Type="string">)\d+', r'\g<1>%d' % (100 + len(blks) + 10), res)
    res = res.replace('<Single Name="Name" Type="string">VIS_Hand</Single>', '<Single Name="Name" Type="string">%s</Single>' % name, 1)
    g = guid or str(uuid.uuid4())
    old = re.search(r'<Single Name="Guid" Type="System.Guid">([0-9a-f-]+)</Single>', res).group(1)
    res = res.replace(old, g)
    open(os.path.join(D, name + ".export"), "w", encoding="utf-8", newline="\r\n").write(res)
    return len(blks)
