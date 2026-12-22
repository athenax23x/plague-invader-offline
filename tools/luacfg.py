import os
PI_WORK = os.environ.get('PI_WORK', os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'work'))
# tiny parser for the game's LuaStaticUtil:Ex tables (rows -> python lists)
import re, glob, os
D=os.path.join(PI_WORK, 'cfg/assets/code/luaframework/lua/configs/luatxt')
def tok(s):
    for m in re.finditer(r'"(?:\\.|[^"\\])*"|-?\d+(?:\.\d+)?|[{}]|[A-Za-z_]\w*', s): yield m.group()
def rows(name):
    s=open(f'{D}/{name}.lua.txt',encoding='utf-8',errors='replace').read()
    i=s.find('LuaStaticUtil:Ex(')
    s=s[i:]; s=s[s.find('{'):]
    depth=0; cur=None; out=[]
    for t in tok(s):
        if t=='{':
            depth+=1
            if depth==2: cur=[]
        elif t=='}':
            depth-=1
            if depth==1: out.append(cur)
            if depth==0: break
        elif depth==2:
            cur.append(t[1:-1] if t[0]=='"' else (float(t) if '.' in t else int(t)) if t[0] in '-0123456789' else t)
    return out
def keys(name):
    s=open(f'{D}/{name}.lua.txt',encoding='utf-8',errors='replace').read()
    return s[-6000:]
def i18n():
    m={}
    if True:
        for r in allrows('basei18n'):
            if r and isinstance(r[0],str) and len(r)>2: m[r[0]]=r[2]
    return m

def allrows(name):
    out=rows(name)
    n=1
    while os.path.exists(f'{D}/{name}_{n}.lua.txt'):
        out+=rows(f'{name}_{n}'); n+=1
    return out
