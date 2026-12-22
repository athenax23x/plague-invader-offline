import os
PI_WORK = os.environ.get('PI_WORK', os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'work'))
import sys, re, struct
sys.argv=[sys.argv[0]]+sys.argv[1:]
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'il2.py')).read().split("if __name__=='__main__':")[0])
def show_dis(name):
    for k in find_methods(name):
        if k not in addr: continue
        a=addr[k]; print('=== ',mname(k),hex(a))
        reg={}
        for ins in disasm(a):
            m=ins.mnemonic; op=ins.op_str; note=''
            if m=='adrp':
                r,imm=op.split(', '); reg[r]=int(imm[1:],16)
            mm=re.match(r'([xw]\d+), \[(x\d+)(?:, #(0x[0-9a-f]+|\d+))?\]$',op)
            if m=='ldr' and mm and mm.group(2) in reg:
                x=reg[mm.group(2)]+int(mm.group(3) or '0',0); p=rd64(x); u=usage(p) or (usage(rd64(p)) if p and p<2**40 else None)
                if u: note=u[:80]
                if mm.group(1)[0]=='x' and p and v2o(p) is not None: reg[mm.group(1)]=p
            if m in ('bl','b') and op.startswith('#'):
                t=int(op[1:],16)
                if t in a2m: note=mname(a2m[t][0])
            print(f'{ins.address:x}: {m} {op}  {note}')
show_dis(sys.argv[1])
