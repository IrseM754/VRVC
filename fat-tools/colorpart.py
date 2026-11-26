import re

# Explicit colour exactly as the CODESYS editor stores it after picking a colour:
#   <List Name="Value"><Single Type="uint">ARGB</Single></List>
COLOR_ITEM = (
    '                  <Single Type="{c694e3a2-5c0b-4177-ab35-cb06bd5a6a02}" Method="IArchivable">\n'
    '                    <Single Name="Id" Type="long">%d</Single>\n'
    '                    <List Name="Value" Type="System.Collections.ArrayList">\n'
    '                      <Single Type="uint">%d</Single>\n'
    '                    </List>\n'
    '                  </Single>\n')

ANCHOR = '                </List>\n              </Single>\n              <Single Name="VisualElementName"'


def setcolor(blk, pid, argb):
    pat = re.compile(
        r' *<Single Type="\{c694e3a2-5c0b-4177-ab35-cb06bd5a6a02\}" Method="IArchivable">\s*'
        r'<Single Name="Id" Type="long">' + str(pid) + r'</Single>\s*'
        r'(?:<Single Name="Value"[^>]*>[^<]*</Single>|<List Name="Value".*?</List>)\s*</Single>\n',
        re.S)
    blk = pat.sub('', blk)
    k = blk.index(ANCHOR)
    return blk[:k] + COLOR_ITEM % (pid, argb) + blk[k:]
