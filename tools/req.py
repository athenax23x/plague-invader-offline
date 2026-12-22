import os
PI_WORK = os.environ.get('PI_WORK', os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'work'))
#!/usr/bin/env python3
# usage: req.py NAME...   print listener + handler + data parse code for requests
import sys, re, os, glob
ROOT = os.path.join(PI_WORK, 'lua/lua')
files = {}
for p in glob.glob(ROOT + "/**/*.lua.txt", recursive=True):
    files[p] = open(p, encoding="utf-8", errors="replace").read().replace("\r", "")

def body(text, start):
    lines = text[start:].split("\n")
    out = [lines[0]]
    head = lines[0]
    indent = len(head) - len(head.lstrip())
    for l in lines[1:]:
        out.append(l)
        s = l.strip()
        ind = len(l) - len(l.lstrip())
        if ind <= indent and re.match(r"end\b", s):
            break
        if len(out) > 45: break
    return "\n".join(x for x in out if x.strip() and not x.strip().startswith("--"))

def funcs(name):
    pat = re.compile(r"^[ \t]*(?:local )?function\s+(?:[\w_]+[.:])?" + re.escape(name) + r"\s*\(", re.M)
    for p, t in files.items():
        for m in pat.finditer(t):
            yield p, body(t, m.start())

for req in sys.argv[1:]:
    print("######", req)
    seen = set()
    for p, t in files.items():
        for m in re.finditer(r'AddListener\(\s*(?:netEventIDs\.)?"?ProtoID_' + re.escape(req) + r'"?\s*,', t):
            chunk = t[m.start():m.start()+600]
            end = chunk.find("end)")
            chunk = chunk[:end+4] if end >= 0 else chunk
            print("-- listener", os.path.relpath(p, ROOT))
            called = re.findall(r"(?<![\w.:])(on\w+)\s*\(", chunk)
            if not called:
                print(chunk)
            for c in called:
                for p2, b in funcs(c):
                    if p2 != p or c in seen: continue
                    seen.add(c)
                    print(b)
                    for dm, meth in re.findall(r"DataMgr\.Get\((\w+)\):(\w+)", b):
                        if (dm, meth) in seen: continue
                        seen.add((dm, meth))
                        for p3, b3 in funcs(meth):
                            if dm.lower() in p3.lower():
                                print("  --", os.path.relpath(p3, ROOT)); print(b3)
