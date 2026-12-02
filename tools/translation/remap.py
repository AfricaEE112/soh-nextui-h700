import re,os,sys
import romfs as fontw
r1,f1=fontw.files(sys.argv[1]); r2,f2=fontw.files(sys.argv[2]); src=sys.argv[3]
moved=[(a,b) for a,b in zip(f1,f2) if a[2:]!=b[2:]]
def span(e):
    vs,ve,rs,re=e
    return rs, (re if re else rs+(ve-vs))
def remap(A):
    for a,b in moved:
        s,e=span(a)
        if s<=A<e:
            d=A-s
            if a[3]!=0 and d!=0: return None  # mid-file in compressed: unsupported
            return b[2]+d
    return A
stats={}
num=re.compile(r'(\[\s*\d+\s*,\s*)(0x[0-9A-Fa-f]+)(\s*\])|((?:code_phys_start|phys|rom_offset|address):\s*)(0x[0-9A-Fa-f]+)')
for root,_,files in os.walk(src):
    for fn in files:
        if not fn.endswith('.yml'): continue
        p=os.path.join(root,fn); s=open(p).read()
        def rep(m):
            if m.group(2):
                A=int(m.group(2),16); B=remap(A)
                if B is None: stats['bad']=stats.get('bad',0)+1; return m.group(0)
                if B!=A: stats['seg']=stats.get('seg',0)+1
                return m.group(1)+'0x%08X'%B+m.group(3)
            A=int(m.group(5),16); B=remap(A)
            if B and B!=A: stats[m.group(4)]=stats.get(m.group(4),0)+1; return m.group(4)+'0x%08X'%B
            return m.group(0)
        n=num.sub(rep,s)
        if n!=s: open(p,'w').write(n)
print(stats)
