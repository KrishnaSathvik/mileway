import json,pickle,shapely,re,numpy as np,collections
exec(open('citytext.py').read().split("out=[]; cur=None")[0])
st=pickle.load(open('st.pkl','rb')); codes=list(st); tree=shapely.STRtree([st[c] for c in codes]); [shapely.prepare(st[c]) for c in codes]
P=collections.defaultdict(list)
for n,k,g in pickle.load(open('parks.pkl','rb')): P[n.replace("'",'’').replace('Ulysses S Grant','Ulysses S. Grant').replace('Wrangell-Saint Elias','Wrangell–St. Elias').split(': ')[0]].append(g)
cache={}
def shares(name,j,g):
    if (name,j) in cache: return cache[name,j]
    a=[(shapely.intersection(st[codes[i]],g).area if g.area else 1,codes[i]) for i in tree.query(g,predicate='intersects')]; T=sum(x for x,_ in a) or 1
    r=[c for x,c in sorted(a,reverse=True) if x/T>.02]
    if not r: # in the water: nearest state
        r=[codes[tree.nearest(g.centroid)]]
    cache[name,j]=r; return r
n=wrong=no=0; dis=[]; out={}; multi=set()
def at(d,m): 
    for c,a,b in d['states']:
        if a<=m<=b: return c
    return d['states'][0][0] if m<1 else d['states'][-1][0]
for i in R:
    d=json.load(open(f'detail_json/{i}.json')); Q=[s for s in d['sights'] if s[0] in('np','nat','sp')]
    if not Q: continue
    s,X,Y=curve(i)
    for p in Q:
        n+=1; gs=P.get(p[1])
        if not gs: no+=1; print('no source',i,p); continue
        best=None
        for k in ([int(q) for q in np.where(abs(s-p[2])<.35)[0]] or [int(np.argmin(abs(s-p[2])))])[::3]:
          lat=Y[k]; f=lambda g,lat=lat: shapely.transform(g,lambda c:np.c_[c[:,0]*np.cos(np.radians(lat))*69.17,c[:,1]*69.0])
          pt=shapely.Point(X[k]*np.cos(np.radians(lat))*69.17,lat*69.0)
          parts=[g for a in gs for g in shapely.get_parts(a)]; ds=[f(g).distance(pt) for g in parts]; dm=min(ds)
          if best is None or dm<best[0]: best=(dm,parts,ds)
        dm,parts,ds=best
        near=[g for g,q in zip(parts,ds) if q<dm+60]; g=shapely.union_all(near)
        sh={'Statue of Liberty National Monument':['NY','NJ'],'Angel Mounds State Historic Site':['IN']}.get(p[1]) or shares(p[1],round(near[0].centroid.x),g)
        if len(sh)>1: multi.add((p[1],tuple(sh)))
        if abs(dm-p[3])>1.5: dis.append((round(dm-p[3],1),i,p[1],p[2],p[3],round(dm,1)))
        if at(d,p[2]) not in sh or len(sh)>1: 
            out[i,p[1],p[2]]=sh
            if at(d,p[2]) not in sh: wrong+=1
print(n,'parks',no,'no source',wrong,'wrong state',len(out),'to write'); print(len(dis),sorted(dis,key=lambda x:-abs(x[0]))[:25]); print(multi)
print([(k[0],k[1],v) for k,v in out.items()][:60]); pickle.dump(out,open('parkst.pkl','wb'))
