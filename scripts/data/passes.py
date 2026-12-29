import json,numpy as np,pyarrow.parquet as pq,shapely.wkb as W,collections
exec(open('citytext.py').read().split("out=[]; cur=None")[0])
S=collections.defaultdict(list)
for x in pq.read_table('land.parquet').to_pylist():
    if x['class'] in('saddle','mountain_pass') and x['names'] and x['names']['primary']:
        c=W.loads(x['geometry']).centroid; S[x['names']['primary'].replace("'",'’')].append((x['elevation'],c.x,c.y,bool(x['wikidata'])))
bad=[];no=0;n=0
for i in R:
    d=json.load(open(f'detail_json/{i}.json')); P=[s for s in d['sights'] if s[0]=='pass']
    if not P: continue
    s,X,Y=curve(i)
    for p in P:
        n+=1
        o=S.get(p[1]) or S.get(p[1].replace('CHester','Chester')) or S.get(p[1].split(' ')[0])
        if not o: print('no source',i,p); continue
        k=np.argmin(abs(s-p[2])); e,x,y,w=min(o,key=lambda q:np.hypot((q[1]-X[k])*.78,q[2]-Y[k])); D=np.hypot((X-x)*np.cos(np.radians(y))*69.17,(Y-y)*69).min()
        ft=e*3.28084 if e else None
        if ft is None: no+=1
        if D>.25 or (ft and abs(ft-p[4])>150): bad.append((round(D,2),i,p[1],p[2],p[4],ft and round(ft)))
for b in sorted(bad,key=lambda b:-abs((b[5] or b[4])-b[4])): print(b)
print(n,no,len(bad))
print('Union',S['Union Pass'])
KEEP={('I-15','Cajon Summit'),('route-66','Cajon Summit'),('I-8','Telegraph Pass'),('blue-ridge','White Rock Gap')}
out={(b[1],b[2]) for b in bad if b[0]>.25}-KEEP|{('I-70','Union Pass'),('US-6','Union Pass')}
import zlib
raw=lambda b:(lambda c:c.compress(b)+c.flush())(zlib.compressobj(9,zlib.DEFLATED,-15))
I=json.load(open(D+'roads.json')) if isinstance(D,str) else None
D_='/home/user/mileway/Mileway/Resources/Data/'; I=json.load(open(D_+'roads.json')); o=bytearray(); g=0
for r in I:
    f=f"detail_json/{r['id']}.json"; d=json.load(open(f)); a=len(d['sights'])
    d['sights']=[[s[0],s[1].replace('CHester','Chester')]+s[2:] for s in d['sights'] if not(s[0]=='pass' and (r['id'],s[1]) in out)]; g+=a-len(d['sights'])
    if r['id']=='CA-120':
        d['prof'][190]=4870; d['prof'][191]=9943; r['hi']=[9943,95.9]
        for s in d['sights']:
            if s[1]=='Tioga Pass': s[2]=96.1; s[4]=9940
    b=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode(); open(f,'wb').write(b); z=raw(b); r['at']=[len(o),len(z)]; o+=z
open(D_+'details.bin','wb').write(o); json.dump(I,open(D_+'roads.json','w'),separators=(',',':'),ensure_ascii=False); print('taken out',g,len(o))
