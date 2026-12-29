"""Reads and writes the packed lines."""
def dec(b,n):
    p=[];i=0;x=y=0
    def one():
        nonlocal i
        u=s=0
        while True:
            c=b[i]; i+=1; u|=(c&127)<<s; s+=7
            if c<128: return (u>>1)^-(u&1)
    for _ in range(n): x+=one(); y+=one(); p.append((x,y))
    return p,i
def enc(p):
    o=bytearray(); x=y=0
    for a,b in p:
        for d in(a-x,b-y):
            u=(d<<1)^(d>>63)
            while u>127: o.append(u&127|128); u>>=7
            o.append(u)
        x,y=a,b
    return bytes(o)
