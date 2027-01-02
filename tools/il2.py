import os
PI_WORK = os.environ.get('PI_WORK', os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'work'))
# Minimal IL2CPP (metadata v29, arm64) name/call/string-reference dumper
import struct, sys, re, pickle, os, bisect
from elftools.elf.elffile import ELFFile
ROOT=os.path.join(PI_WORK, 'ex')
SO=ROOT+'/arm/lib/arm64-v8a/libil2cpp.so'
MD=ROOT+'/base/assets/bin/Data/Managed/Metadata/global-metadata.dat'
so=open(SO,'rb').read(); md=open(MD,'rb').read()
e=ELFFile(open(SO,'rb'))
loads=[(s['p_vaddr'],s['p_offset'],s['p_filesz'],s['p_memsz']) for s in e.iter_segments() if s['p_type']=='PT_LOAD']
def v2o(v):
    for va,off,fsz,msz in loads:
        if va<=v<va+fsz: return off+(v-va)
    return None
def o2v(o):
    for va,off,fsz,msz in loads:
        if off<=o<off+fsz: return va+(o-off)
    return None
rel={}
for name in ('.rela.dyn','.rela.plt'):
    s=e.get_section_by_name(name); data=s.data()
    syms=e.get_section(s['sh_link'])
    for i in range(0,len(data),24):
        off,info,add=struct.unpack_from('<QQq',data,i)
        t=info&0xffffffff; si=info>>32
        if t==1027: rel[off]=add
        elif t in (257,1025,1026):
            rel[off]=syms.get_symbol(si)['st_value']+add
def rd64(v):
    if v in rel: return rel[v]
    o=v2o(v)
    if o is None: return None
    return struct.unpack_from('<Q',so,o)[0]
# metadata
hdr=struct.unpack_from('<64i',md,0)
assert hdr[0]&0xffffffff==0xFAB11BAF and hdr[1]==29
names=['stringLiteral','stringLiteralData','string','events','properties','methods','parameterDefaultValues','fieldDefaultValues','fieldAndParameterDefaultValueData','fieldMarshaledSizes','parameters','fields','genericParameters','genericParameterConstraints','genericContainers','nestedTypes','interfaces','vtableMethods','interfaceOffsets','typeDefinitions','images','assemblies']
sec={n:(hdr[2+2*i],hdr[3+2*i]) for i,n in enumerate(names)}
def mstr(i):
    o=sec['string'][0]+i
    return md[o:md.index(b'\0',o)].decode('utf-8','replace')
def lit(i):
    off,sz=sec['stringLiteral']
    if i*8>=sz: return None
    ln,di=struct.unpack_from('<Ii',md,off+i*8)
    o=sec['stringLiteralData'][0]+di
    return md[o:o+ln].decode('utf-8','replace')
NLIT=sec['stringLiteral'][1]//8
types=[]
off,sz=sec['typeDefinitions']
assert sz%88==0
for k in range(sz//88):
    v=struct.unpack_from('<16i8HII',md,off+k*88)
    types.append(dict(name=mstr(v[0]),ns=mstr(v[1]),decl=v[3],fieldStart=v[8],methodStart=v[9],method_count=v[16],field_count=v[18],idx=k))
methods=[]
off,sz=sec['methods']
for k in range(sz//32):
    n,dt,rt,ps,gc,tok,fl,ifl,slot,pc=struct.unpack_from('<6i4H',md,off+k*32)
    methods.append((mstr(n),dt,tok))
fields=[]
off,sz=sec['fields']
for k in range(sz//12):
    n,t,tok=struct.unpack_from('<iiI',md,off+k*12)
    fields.append(mstr(n))
images=[]
off,sz=sec['images']
for k in range(sz//40):
    v=struct.unpack_from('<10i',md,off+k*40)
    images.append((mstr(v[0]),v[2],v[3]))
def tname(ti):
    t=types[ti]
    n=t['name']
    if t['decl']>=0:
        # declaring type index is an Il2CppType index, not a type def index; resolved via nestedTypes
        p=parent.get(ti)
        if p is not None: return tname(p)+'.'+n
    return (t['ns']+'.' if t['ns'] else '')+n
# nested type parents
parent={}
off,sz=sec['nestedTypes']
nested=struct.unpack_from('<%di'%(sz//4),md,off)
for k,t in enumerate(types):
    v=struct.unpack_from('<16i8HII',md,sec['typeDefinitions'][0]+k*88)
    start,cnt=v[12],v[20]
    for j in range(cnt): parent[nested[start+j]]=k
CACHE=os.path.join(PI_WORK, 'map.pkl')
def build():
    img_of_type={}
    for iname,ts,tc in images:
        for t in range(ts,ts+tc): img_of_type[t]=iname
    # inverse pointer index
    inv={}
    for k,v in rel.items(): inv.setdefault(v,[]).append(k)
    mods={}
    for iname,_,_ in images:
        b=b'\0'+iname.encode()+b'\0'; i=so.find(b)
        while i!=-1:
            sva=o2v(i+1)
            for x in inv.get(sva,[]):
                cnt=rd64(x+8); mp=rd64(x+16)
                if cnt is not None and cnt<200000 and (cnt==0 or (mp and v2o(mp) is not None)):
                    mods[iname]=(cnt,mp)
            i=so.find(b,i+1)
    addr={}
    for k,(n,dt,tok) in enumerate(methods):
        m=mods.get(img_of_type.get(dt))
        if not m: continue
        rid=tok&0xffffff
        if 0<rid<=m[0]:
            a=rd64(m[1]+8*(rid-1))
            if a: addr[k]=a
    pickle.dump((mods,addr),open(CACHE,'wb'))
    return mods,addr
mods,addr=pickle.load(open(CACHE,'rb')) if os.path.exists(CACHE) else build()
def mname(k): 
    n,dt,tok=methods[k]; return tname(dt)+'::'+n
a2m={}
for k,a in addr.items(): a2m.setdefault(a,[]).append(k)
starts=sorted(a2m)
# Il2CppMetadataUsage kinds; a token is (kind << 29) | (index << 1) | 1
USAGE_TYPE_INFO=1; USAGE_IL2CPP_TYPE=2; USAGE_METHOD_DEF=3
USAGE_FIELD_INFO=4; USAGE_STRING_LITERAL=5; USAGE_METHOD_REF=6
def _lit_usage(i):
    return 'STR '+repr(lit(i)) if i<NLIT else None
def _method_usage(i):
    return 'METHODREF '+mname(i) if i<len(methods) else None
USAGE_HANDLERS={USAGE_STRING_LITERAL:_lit_usage,USAGE_METHOD_DEF:_method_usage}
def usage(v):
    if v is None or v>=2**32 or not v&1: return None
    kind=v>>29; i=(v&0x1fffffff)>>1
    h=USAGE_HANDLERS.get(kind)
    return h(i) if h else None
import capstone
md_=capstone.Cs(capstone.CS_ARCH_ARM64,capstone.CS_MODE_ARM); md_.detail=False
def disasm(a, maxlen=20000):
    i=bisect.bisect_right(starts,a)
    end=starts[i] if i<len(starts) else a+maxlen
    end=min(end,a+maxlen)
    o=v2o(a)
    return md_.disasm(so[o:o+(end-a)],a)
def refs(a, show_all=False):
    reg={}; out=[]
    def note(x):
        if x is None: return
        u=usage(rd64(x))
        if not u:
            p=rd64(x)
            if p and p<2**40: u=usage(rd64(p))
        if u and (not out or out[-1]!=u): out.append(u)
    for ins in disasm(a):
        m=ins.mnemonic; op=ins.op_str
        if m=='adrp':
            r,imm=op.split(', '); reg[r]=int(imm[1:],16); continue
        mm=re.match(r'(x\d+), (x\d+), #(0x[0-9a-f]+|\d+)$',op)
        if m=='add' and mm and mm.group(2) in reg:
            reg[mm.group(1)]=reg[mm.group(2)]+int(mm.group(3),0); note(reg[mm.group(1)]); continue
        mm=re.match(r'([xw]\d+), \[(x\d+)(?:, #(0x[0-9a-f]+|\d+))?\]$',op)
        if m=='ldr' and mm:
            d,b,imm=mm.groups()
            if b in reg:
                x=reg[b]+int(imm or '0',0)
                p=rd64(x); note(x)
                if d[0]=='x' and p and v2o(p) is not None: reg[d]=p
                elif d[0]=='x': reg.pop(d,None)
            else: reg.pop(d,None)
            continue
        if m in ('bl','b'):
            t=int(op[1:],16) if op.startswith('#') else None
            if t in a2m:
                n=mname(a2m[t][0]); 
                if len(a2m[t])>1: n+=' (+%d alias)'%(len(a2m[t])-1)
                out.append('CALL '+n)
            continue
        if m=='mov' and re.match(r'x\d+, x\d+$',op):
            d,s=op.split(', ')
            if s in reg: reg[d]=reg[s]
            else: reg.pop(d,None)
    return out
def find_types(rx):
    r=re.compile(rx,re.I)
    return [t for t in types if r.search(tname(t['idx']))]
def show(t):
    print('TYPE',tname(t['idx']))
    if t['field_count']: print('  fields:',', '.join(fields[t['fieldStart']:t['fieldStart']+t['field_count']]))
    for k in range(t['methodStart'],t['methodStart']+t['method_count']) if t['method_count'] else []:
        print('  ',methods[k][0], hex(addr.get(k,0)))
def find_methods(rx):
    r=re.compile(rx)
    return [k for k in range(len(methods)) if r.search(mname(k))]
if __name__=='__main__':
    cmd=sys.argv[1]
    if cmd=='info':
        print('modules',len(mods),'methods mapped',len(addr),'of',len(methods),'types',len(types),'literals',NLIT)
    elif cmd=='types':
        for t in find_types(sys.argv[2]): print(tname(t['idx']))
    elif cmd=='show':
        for t in find_types(sys.argv[2]): show(t)
    elif cmd=='refs':
        for k in find_methods(sys.argv[2]):
            if k not in addr: continue
            print('=== ',mname(k),hex(addr[k]))
            for x in refs(addr[k]): print('    ',x[:200])
    elif cmd=='who':
        # which methods reference a literal matching regex
        r=re.compile(sys.argv[2])
        for k,a in addr.items():
            pass
