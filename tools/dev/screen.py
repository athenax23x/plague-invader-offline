# Prints a component of the game's own screens: children, places, relations, text settings. For native controls
# (docs/pvp-expansion/NATIVE-UI.md): look here before placing anything.
# usage: python3 -I tools/dev/screen.py install_time_pack.apk COMPONENT ...    (needs UnityPy; component by name or id)
import os,sys,zipfile
import importlib.util as iu
sp=iu.spec_from_file_location('ui_table',os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','ui_table.py')); U=iu.module_from_spec(sp); sp.loader.exec_module(U)
from concurrent.futures import ProcessPoolExecutor
want=sys.argv[2:]
def dump(d):
    b=U.B(d); b.p=4; b.i32(); b.u8(); pid=b.str(); pn=b.str(); b.p+=20; base=b.p
    b.seek(base,4); b.st=[b.str() for _ in range(b.i32())]
    if b.seek(base,5):
        for _ in range(b.i32()):
            i=b.u16(); n=b.i32(); b.st[i]=b.d[b.p:b.p+n].decode(); b.p+=n
    out=[]; b.seek(base,1)
    for _ in range(b.i16()):
        nx=b.i32(); nx+=b.p; t=b.u8(); id=b.S(); name=b.S(); b.S(); b.S(); b.u8(); w=b.i32(); h=b.i32()
        if t==3 and (name in want or id in want):
            b.u8(); n=b.i32(); c=U.B(b.d[b.p:b.p+n],b.st); out.append(f'== {pn} {id} {name} {w}x{h}')
            c.seek(0,2)
            for ix in range(c.i16()):
                n=c.i16(); p=c.p; c.seek(p,0); ty=c.u8(); src=c.S(); c.S(); c.S(); nm=c.S(); x=c.i32(); y=c.i32(); s=''
                if c.u8(): s=f'{c.i32()}x{c.i32()}'
                line=f'{ix} {nm} ty{ty} {x},{y} {s}'
                if c.seek(p,3):
                    for _ in range(c.u8()):
                        ti=c.i16(); r=[(c.u8(),c.u8()) for _ in range(c.u8())]; line+=f' rel->{ti}:{r}'
                if ty in(6,7,8) and c.seek(p,5):
                    f=c.S(); z=c.i16(); c.p+=4; al,va=c.u8(),c.u8(); ls,le=c.i16(),c.i16(); ub=c.u8(); au=c.u8(); fl=[c.u8() for _ in range(4)]
                    line+=f' TEXT size{z} align{al},{va} ubb{ub} auto{au} u/i/b/single{fl}'
                if ty==10 and c.seek(p,5):
                    line+=f' LIST layout{c.u8()} sel{c.u8()} al{c.u8()},{c.u8()} gap{c.i16()},{c.i16()} n{c.i16()},{c.i16()} autosize{c.u8()} render{c.u8()} apex{c.i16()} margin{c.u8() and [c.i32() for _ in range(4)]} overflow{c.u8()}'
                if ty==10 and c.seek(p,8): line+=f' item {c.S()}'
                if ty==4 and c.seek(p,5): line+=f' LOADER {c.S()!r}'
                if ty==9 and not c.seek(p,6): line+=' no6'
                if ty==9 and c.seek(p,6):
                    k=c.u8()
                    if k==11: line+=f' LABEL title={c.S()!r} icon={c.S()!r} src={src}'
                    if k not in (11,12): line+=f' k{k}'
                    if k==12: line+=f' BUTTON title={c.S()!r} sel={c.S()!r} icon={c.S()!r} selicon={c.S()!r} src={src}'
                out.append(line); c.p=p+n
        b.p=nx
    return out
def one(data): return [x for d in U.load(data) for x in dump(d)]
if __name__=='__main__':
    with zipfile.ZipFile(sys.argv[1]) as z: bs=[z.read(n) for n in sorted(z.namelist()) if n.startswith('assets/Bundles/assets_ressource_fgui_')]
    with ProcessPoolExecutor() as ex:
        for r in ex.map(one,bs):
            for x in r: print(x)
