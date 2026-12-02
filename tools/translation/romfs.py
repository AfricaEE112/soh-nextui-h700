import struct,sys
def yaz0(d):
    assert d[:4]==b'Yaz0'; size=struct.unpack('>I',d[4:8])[0]; out=bytearray(); i=16
    while len(out)<size:
        hdr=d[i];i+=1
        for b in range(8):
            if len(out)>=size: break
            if hdr&(0x80>>b): out.append(d[i]);i+=1
            else:
                b1,b2=d[i],d[i+1];i+=2;dist=((b1&0xf)<<8|b2)+1
                n=b1>>4
                if n==0: n=d[i]+0x12;i+=1
                else: n+=2
                for _ in range(n): out.append(out[-dist])
    return bytes(out)
def files(path):
    r=open(path,'rb').read();o=r.find(bytes.fromhex('00000000000010600000000000000000'));fs=[]
    assert o>0, 'dmadata not found'
    while True:
        vs,ve,rs,re=struct.unpack('>IIII',r[o:o+16]);o+=16
        if vs==0 and ve==0 and fs: break
        fs.append((vs,ve,rs,re))
    return r,fs
def get(r,e):
    vs,ve,rs,re=e
    if re==0: return r[rs:rs+(ve-vs)]
    return yaz0(r[rs:re])
if __name__=='__main__':
  pat=struct.pack('>4f',8.0,8.0,6.0,9.0)
  for p in sys.argv[1:]:
      r,fs=files(p)
      for idx,e in enumerate(fs):
          if e[0] in (0xA87000,):  # code vrom NTSC 1.0
              c=get(r,e); k=c.find(pat); print(p[-20:],'code',idx,hex(len(c)),'widths at',hex(k))
              if k>=0:
                  w=struct.unpack('>144f',c[k:k+144*4]); print([int(x) for x in w])
