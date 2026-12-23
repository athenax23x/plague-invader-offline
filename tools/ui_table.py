"""Writes every component of the game's UI packages as one Lua table, for test/phone_ui.lua.

usage: python3 -I tools/ui_table.py INSTALL_TIME_PACK.apk WORK_DIR/ui.lua

The table holds the names, sizes, controllers and transitions of the game's own screens, so it stays in the work folder.
"""
import struct
import sys
import zipfile
from concurrent.futures import ProcessPoolExecutor
def load(data):
    import UnityPy
    out=[]
    for o in UnityPy.load(data).objects:
        if o.type.name=='TextAsset':
            s=o.read().m_Script; s=s if isinstance(s,bytes) else s.encode('utf-8','surrogateescape')
            if s[:4]==b'FGUI': out.append(s)
    return out
class B:
    def __init__(s,d,st=None): s.d=d; s.p=0; s.st=st
    def u8(s): v=s.d[s.p]; s.p+=1; return v
    def f(s,c,n): v=struct.unpack_from('>'+c,s.d,s.p)[0]; s.p+=n; return v
    def i16(s): return s.f('h',2)
    def u16(s): return s.f('H',2)
    def i32(s): return s.f('i',4)
    def str(s): n=s.u16(); v=s.d[s.p:s.p+n].decode(); s.p+=n; return v
    def S(s):
        i=s.u16(); return None if i==65534 else '' if i==65533 else s.st[i]
    def seek(s,base,b):
        t=s.p; s.p=base; n=s.u8()
        if b<n:
            if s.u8()==1: s.p+=2*b; o=s.u16()
            else: s.p+=4*b; o=s.i32()
            if o>0: s.p=base+o; return True
        s.p=t; return False
def package(d):
    b=B(d); b.p=4; ver=b.i32(); b.u8(); pid=b.str(); pname=b.str(); b.p+=20; base=b.p
    b.seek(base,4); b.st=[b.str() for _ in range(b.i32())]
    if b.seek(base,5):
        for _ in range(b.i32()):
            i=b.u16(); n=b.i32(); b.st[i]=b.d[b.p:b.p+n].decode(); b.p+=n
    items={}
    b.seek(base,1)
    for _ in range(b.i16()):
        nx=b.i32(); nx+=b.p; t=b.u8(); id=b.S(); name=b.S(); b.S(); b.S(); b.u8(); w=b.i32(); h=b.i32()
        if t==3:
            ext=b.u8(); n=b.i32(); c=B(b.d[b.p:b.p+n],b.st)
            ctl=[]; ids=[]; tr=[]; kids=[]
            if c.seek(0,1):
                for _ in range(c.i16()):
                    e=c.u16(); e+=c.p; p=c.p; c.seek(p,0); nm=c.S(); c.seek(p,1); pages=[(c.S(),c.S()) for _ in range(c.i16())]; ids.append([a for a,_ in pages]); ctl.append((nm,[n or '' for _,n in pages])); c.p=e
            c.seek(0,2)
            for _ in range(c.i16()):
                n=c.i16(); p=c.p; c.seek(p,0); ty=c.u8(); src=c.S(); pk=c.S(); c.S(); nm=c.S(); x=c.i32(); y=c.i32(); kw=kh=0
                if c.u8(): kw,kh=c.i32(),c.i32()
                if c.u8(): c.p+=16
                if c.u8(): c.p+=8
                if c.u8(): c.p+=8
                if c.u8(): c.p+=9
                c.p+=8; vis=c.u8(); touch=c.u8(); gears=[]; item=None; rows=[]
                if c.seek(p,2):
                    for _ in range(c.i16()):
                        e=c.u16(); e+=c.p; g=c.u8(); k=c.i16(); m=c.i16()
                        if g in (0,8): gears.append((k,[ids[k].index(q) for q in [c.S() for _ in range(m)] if q in ids[k]]))
                        c.p=e
                if ty in (10,17) and c.seek(p,8):
                    item=c.S()
                    for _ in range(c.i16()):
                        e=c.u16(); e+=c.p
                        if ty==17: c.p+=2
                        rows.append(c.S() or item); c.p=e
                kids.append((nm,ty,src,pk,x,y,kw,kh,vis,touch,gears,item,rows)); c.p=p+n
            if c.seek(0,5):
                for _ in range(c.i16()):
                    e=c.u16(); e+=c.p; tr.append(c.S()); c.p=e
            items[id]=(name,ext,w,h,kids,ctl,tr)
        b.p=nx
    return pid,pname,items
def one(data): return [package(d) for d in load(data)]
def q(s): return 'nil' if s is None else '"'+s.replace('\\','\\\\').replace('"','\\"').replace('\n','\\n').replace('\r','')+'"'
if __name__=='__main__':
    with zipfile.ZipFile(sys.argv[1]) as z:
        bundles=[z.read(n) for n in sorted(z.namelist()) if n.startswith('assets/Bundles/assets_ressource_fgui_')]
    pk={}
    with ProcessPoolExecutor() as ex:
        for r in ex.map(one,bundles):
            for pid,pn,it in r: pk[pid]=(pn,it)
    with open(sys.argv[2],'w') as o:
        o.write('local P = {}\n')
        n=0
        for pid,(pn,it) in sorted(pk.items()):
            o.write('P[%s] = { name = %s, items = {\n'%(q(pid),q(pn)))
            for id,(nm,ext,w,h,k,c,t) in it.items():
                n+=1
                o.write('[%s]={n=%d,name=%s,ext=%d,w=%d,h=%d,kids={%s},ctl={%s},tr={%s}},\n'%(q(id),n,q(nm),ext,w,h,
                  ','.join('{%s,%d,%s,%s,%d,%d,%d,%d,%s,%s,{%s},%s,{%s}}'%(q(a),b_,q(s),q(p),x,y,kw,kh,'true' if v else 'false','true' if to else 'false',
                      ','.join('{c=%d,p={%s}}'%(gk+1,','.join('[%d]=true'%z for z in zs)) for gk,zs in g),q(li),','.join(map(q,ro))) for a,b_,s,p,x,y,kw,kh,v,to,g,li,ro in k),
                  ','.join('{%s,%s}'%(q(a),','.join(map(q,g))) for a,g in c), ','.join(q(a) for a in t)))
            o.write('} }\n')
        o.write('return P\n')
        print(len(pk),'packages',n,'components')
