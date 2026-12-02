import sys, zlib
def rd(d,i):
    v=0;s=1
    while True:
        x=d[i];i+=1;v+=(x&0x7f)*s
        if x&0x80: return v,i
        s<<=7;v+=s
def apply(patch,src):
    p=open(patch,'rb').read();s=open(src,'rb').read()
    assert p[:4]==b'BPS1'
    i=4;ss,i=rd(p,i);ts,i=rd(p,i);ms,i=rd(p,i);meta=p[i:i+ms];i+=ms
    sc,tc,pc=[int.from_bytes(p[-12+k*4:-8+k*4],'little') for k in range(3)]
    print('src size',ss,len(s),'tgt',ts,'src crc ok',zlib.crc32(s)==sc, 'meta',meta[:200])
    t=bytearray(ts);o=0;so=0;to=0;end=len(p)-12
    while i<end:
        d,i=rd(p,i);cmd=d&3;ln=(d>>2)+1
        if cmd==0: t[o:o+ln]=s[o:o+ln]
        elif cmd==1: t[o:o+ln]=p[i:i+ln];i+=ln
        else:
            v,i=rd(p,i);v=(-1 if v&1 else 1)*(v>>1)
            if cmd==2:
                so+=v
                t[o:o+ln]=s[so:so+ln];so+=ln
            else:
                to+=v
                for k in range(ln): t[o+k]=t[to+k]
                to+=ln
        o+=ln
    print('tgt crc ok',zlib.crc32(t)==tc)
    return bytes(t)
if __name__=='__main__':
    open(sys.argv[3],'wb').write(apply(sys.argv[1],sys.argv[2]))
