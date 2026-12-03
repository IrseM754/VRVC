import os
import io, sys, json
P = os.path.join(os.path.expanduser("~"), "Documents", "VRVC", r"docs_VRVC\FAT-protocol.md")
def fill(rows):
    s = io.open(P, encoding="utf-8").read().split("\n")
    for rid, (actual, pf) in rows.items():
        for i, l in enumerate(s):
            if l.startswith("| %s |" % rid):
                c = l.split(" | "); c[4] = actual.replace("|", "/"); c[5] = pf; s[i] = " | ".join(c); break
        else:
            raise SystemExit("row not found: " + rid)
    io.open(P, "w", encoding="utf-8", newline="").write("\n".join(s))
if __name__ == "__main__":
    fill(json.load(io.open(sys.argv[1], encoding="utf-8")))
