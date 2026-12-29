"""Gives a few roads the direction that is on their signs, and turns their line around where it ran the other way.
The number alone is not enough: US 550 is even, but it is signed north and south. Checked road by road on Wikipedia."""
import json,zlib,base64,collections
D='/home/user/mileway/Mileway/Resources/Data/'
TURN={'US-96':'ns','US-206':'ns','US-218':'ns','US-310':'ns','US-550':'ns','I-H2':'ns','I-H1':'ew','US-33':'ew','US-175':'ew'}
SAME={'US-220':'ns','US-222':'ns','US-258':'ns','US-522':'ns','US-211':'ew','I-H3':'ew'}
def load(n): return json.load(open(D+n))
def save(n,x): json.dump(x,open(D+n,'w'),separators=(',',':'),ensure_ascii=False)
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
R=load('roads.json'); L=open(D+'lines.bin','rb').read(); T=open(D+'details.bin','rb').read()
todo={r['id'] for r in R if r['id'] in TURN and r['dir']!=TURN[r['id']]}; M={r['id']:r['mi'] for r in R}
nl=bytearray(); nt=bytearray()
for r in R:
    i=r['id']; off,n,cnt=r['line']; b=L[off:off+n]; o,z=r['at']; t=T[o:o+z]
    if i in SAME: r['dir']=SAME[i]
    if i in todo:
        m=r['mi']; f=lambda x:round(max(m-x,0),2); r['dir']=TURN[i]; r['states'].reverse(); r['hi'][1]=f(r['hi'][1]); r['lo'][1]=f(r['lo'][1])
        # the towns at the ends were already put in the order of the line (ends.py)
        if i!='I-H2': r['a'],r['b']=r['b'],r['a']
        parts=[];k=0
        for c in cnt: p,u=dec(b[k:],c); assert enc(p)==b[k:k+u]; parts.append(p[::-1]); k+=u
        parts.reverse(); b=b''.join(map(enc,parts)); cnt=[len(p) for p in parts]
        r['thumb']=[[base64.b64encode(enc(dec(base64.b64decode(x),c)[0][::-1])).decode(),c] for x,c in r['thumb']][::-1]
        d=json.loads(zlib.decompress(t,-15)); two=lambda q,j:q[:j]+[f(q[j+1]),f(q[j])]+q[j+2:]
        d['states']=[two(q,1) for q in d['states']][::-1]
        for k_,j in(('towns',2),('exits',1),('meets',1),('sights',2)): d[k_]=[q[:j]+[f(q[j])]+q[j+1:] for q in d[k_]][::-1]
        d['shares']=[two(q,1) for q in d['shares']]; d['toll']=[two(q,0) for q in d['toll']][::-1]; d['prof'].reverse(); d['parts']=[f(x) for x in d['parts']][::-1]
        if d['gaps']: print(i,'gaps',d['gaps'][:3])
        c=zlib.compressobj(9,zlib.DEFLATED,-15); t=c.compress(json.dumps(d,separators=(',',':'),ensure_ascii=False).encode())+c.flush()
        print(i,r['dir'],r['a'],r['b'],r['states'],r['hi'],d['towns'][0][:3],d['towns'][-1][:3])
    r['line']=[len(nl),len(b),cnt]; nl+=b; r['at']=[len(nt),len(t)]; nt+=t
N=load('network.json')
for i,row in N:
    for j in row:
        if i in todo: j[1]=round(M[i]-j[1],1)
        if N[j[0]][0] in todo: j[2]=round(M[N[j[0]][0]]-j[2],1)
    row.sort(key=lambda j:j[1])
C=load('cities.json')
for c in C:
    for s in c['steps']:
        if s['road'] in todo: s['from'],s['to']=round(M[s['road']]-s['to'],1),round(M[s['road']]-s['from'],1); print(c['id'],s['road'],s['from'],s['to'])
save('roads.json',R); save('network.json',N); save('cities.json',C); open(D+'lines.bin','wb').write(nl); open(D+'details.bin','wb').write(nt)
