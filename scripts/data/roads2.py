"""Adds named roads and state freeways, bridges shared stretches, and settles one record per road."""
import pickle,json,re,numpy as np,collections,multiprocessing as mp,sys
from chain import *; from geo import *; from roads1 import geolen,orient,build,solve,loop_solve
from scipy.sparse import coo_matrix
N=[ # id, title, short text on the sign, keys, kind
('penn-turnpike','Pennsylvania Turnpike','PA TPK',[('US:PA:Turnpike',None,'Pennsylvania Turnpike (eastbound)'),('US:PA:Turnpike',None,'Pennsylvania Turnpike (westbound)')],'toll'),
('nj-turnpike','New Jersey Turnpike','NJTP',[('US:NJ:NJTP','NJTP','New Jersey Turnpike (mainline)')],'toll'),
('garden-state','Garden State Parkway','GSP',[('US:NJ:GSP','GSP','Garden State Parkway')],'toll'),
('ny-thruway','New York State Thruway','NYS',[('US:NY:Thruway',None,'New York State Thruway')],'toll'),
('mass-pike','Massachusetts Turnpike','PIKE',[('US:MA:Turnpike',None,'Massachusetts Turnpike')],'toll'),
('ohio-turnpike','Ohio Turnpike','OH TPK',[('US:OH:Turnpike',None,'Ohio Turnpike')],'toll'),
('indiana-toll','Indiana Toll Road','IN TOLL',[('US:IN:Toll',None,'Indiana Toll Road')],'toll'),
('kansas-turnpike','Kansas Turnpike','KTA',[('US:KS:Turnpike',None,'Kansas Turnpike')],'toll'),
('florida-turnpike','Florida’s Turnpike','FL TPK',[('US:FL:Turnpike',None,"Florida's Turnpike")],'toll'),
('maine-turnpike','Maine Turnpike','ME TPK',[('US:ME:Turnpike',None,'Maine Turnpike')],'toll'),
('ac-expressway','Atlantic City Expressway','ACE',[('US:NJ:ACE','ACE','Atlantic City Expressway')],'toll'),
('e470','E-470','E-470',[('US:CO:E470','E470','E-470')],'toll'),
('nw-parkway','Northwest Parkway','NW',[('US:CO:NW','NW','Northwest Parkway')],'toll'),
('turner','Turner Turnpike','TURNER',[('US:OK:Turnpike',None,'Turner Turnpike (west)'),('US:OK:Turnpike',None,'Turner Turnpike (east)')],'toll'),
('will-rogers','Will Rogers Turnpike','WILL R',[('US:OK:Turnpike',None,'Will Rogers Turnpike')],'toll'),
('bush-turnpike','President George Bush Turnpike','PGBT',[('US:TX:NTTA','PGBT','President George Bush Turnpike')],'toll'),
('dallas-tollway','Dallas North Tollway','DNT',[('US:TX:NTTA','DNT','Dallas North Tollway')],'toll'),
('rayburn','Sam Rayburn Tollway','SRT',[('US:TX:NTTA','SRT','Sam Rayburn Tollway')],'toll'),
('chisholm','Chisholm Trail Parkway','CTP',[('US:TX:NTTA','CTP','Chisholm Trail Parkway')],'toll'),
('sam-houston','Sam Houston Tollway','BELT 8',[('US:TX:Harris:HCTRA',None,'Sam Houston Tollway'),('US:TX:Beltway','8','Sam Houston Parkway')],'toll'),
('hardy','Hardy Toll Road','HARDY',[('US:TX:Harris:HCTRA',None,'Hardy Toll Road')],'toll'),
('blue-ridge','Blue Ridge Parkway','BRP',[('US:NPS:Blue_Ridge',None,'Blue Ridge Parkway')],'scenic'),
('natchez-trace','Natchez Trace Parkway','NTP',None,'scenic'),
('skyline','Skyline Drive','SKYLINE',[(None,None,'Skyline Drive')],'scenic'),
('merritt','Merritt Parkway','MERRITT',[('US:CT:Parkway',None,'Merritt Parkway')],'scenic'),
('taconic','Taconic State Parkway','TSP',[('US:NY:Parkway',None,'Taconic State Parkway')],'scenic'),
('gw-parkway','George Washington Memorial Parkway','GWMP',[(None,None,'George Washington Memorial Parkway')],'scenic'),
('sun-road','Going-to-the-Sun Road','SUN RD',[(None,None,'Going-to-the-Sun Road')],'scenic'),
('beartooth','Beartooth Highway','BEARTOOTH',[(None,None,'Beartooth Highway')],'scenic'),
('trail-ridge','Trail Ridge Road','TRAIL RDG',[('US:CO:Scenic',None,'Trail Ridge Road Scenic Byway')],'scenic'),
('san-juan','San Juan Skyway','SKYWAY',[('US:CO:Scenic',None,'San Juan Skyway Scenic Byway')],'scenic'),
('pch','Pacific Coast Highway','CA 1',[('US:CA','1',None)],'scenic'),
('hana','Hana Highway','HI 360',[('US:HI','360',None)],'scenic'),
('kancamagus','Kancamagus Highway','KANC',[(None,None,'Kancamagus Scenic Byway')],'scenic'),
('ak1','Alaska Route 1','AK 1',[('US:AK','1','Alaska Route 1')],'scenic'),
('parks','George Parks Highway','AK 3',[('US:AK','3','George Parks Highway (northbound)'),('US:AK','3','George Parks Highway (southbound)')],'scenic'),
('dalton','Dalton Highway','AK 11',[('US:AK','11','Dalton Highway')],'scenic'),
('route-66','Historic Route 66','US 66',None,'historic'),
]
G_=None
def init():
    global D,S,GP,GM,GT,GK
    D=pickle.load(open('routes.pkl','rb')); S=Segs(); P,U,V,W,K=pickle.load(open('graph.pkl','rb')); GP=P
    # crossing between the two sides of a road
    XY=np.c_[P[:,0]*np.cos(np.radians(P[:,1])),P[:,1]]*111320; T=cKDTree(XY); q=T.query_pairs(120,output_type='ndarray')
    U2=np.r_[U,q[:,0]]; V2=np.r_[V,q[:,1]]; d=np.hypot(*(XY[q[:,0]]-XY[q[:,1]]).T); W2=np.r_[W,d+80]; GK=(U,V,K)
    o=np.lexsort((W2,V2,U2)); key=np.c_[np.minimum(U2,V2),np.maximum(U2,V2)]
    n=len(P); GM=coo_matrix((W2,(key[:,0],key[:,1])),shape=(n,n)).tocsr(); GT=cKDTree(np.c_[P[:,0]*.78,P[:,1]])
    ek=collections.defaultdict(list)
    for i,(u,v) in enumerate(zip(U,V)): ek[(min(u,v),max(u,v))].append(i)
    global EK,GW; EK=ek; GW=W
def path(a,b,limit):
    ia=int(GT.query([a[0]*.78,a[1]])[1]); ib=int(GT.query([b[0]*.78,b[1]])[1])
    d,pr=dijkstra(GM,directed=False,indices=ia,return_predecessors=True,limit=limit*1.35*MI*1.5)
    if not np.isfinite(d[ib]): return None
    out=[];u=ib
    while u!=ia:
        p=pr[u]; e=EK.get((min(u,p),max(u,p)))
        if e:
            e=min(e,key=lambda i:GW[i]); r,t0,t1=GK[2][e]; a_=shapely.get_coordinates(shapely.from_wkb(S.g[r].as_py())); 
            c=np.r_[0,np.cumsum(np.hypot(np.diff(a_[:,0])*np.cos(np.radians(a_[0,1])),np.diff(a_[:,1])))]; c/=c[-1]
            f=lambda t:[np.interp(t,c,a_[:,0]),np.interp(t,c,a_[:,1])]
            g=np.vstack([f(t0),a_[(c>t0)&(c<t1)],f(t1)]); 
            if GK[0][e]!=u: g=g[::-1]
            out.append(g)
        else: out.append(np.array([GP[u],GP[p]]))
        u=p
    if not out: return None
    l=np.vstack(out)[::-1]; return l[np.r_[True,np.any(np.abs(np.diff(l,axis=0))>1e-7,axis=1)]]
NOFILL={('US:US','2'),('US:US','10'),('US:US','9')}
def fill(r):
    ps=r['parts']; 
    if len(ps)<2: r['gaps']=[]; return r
    out=[ps[0]]; gaps=[]; shared=0
    for q in ps[1:]:
        a,b=out[-1][-1],q[0]; d=G.inv(*a,*b)[2]/MI
        yell=44<min(a[1],b[1])<45.2 and -111.3<a[0]<-109.8 and -111.3<b[0]<-109.8
        ok=d<560 and not yell and r['ref']!='422' if r['net']=='US:US' else d<6.2
        if r['net']=='US:I' and r['ref'] in('69','42'): ok=False
        l=path(a,b,max(d,3)) if ok and not (r['ref'] in('10','9') and r['net']=='US:US') else None
        if l is not None and geolen(l)<(d*1.7+3 if d>15 else d*3+6):
            out[-1]=np.vstack([out[-1],l,q]); shared+=geolen(l)
        else: gaps.append(round(float(d),1)); out.append(q)
    r['parts']=out; r['gaps']=gaps; r['shared']=shared; r['mi']=sum(map(geolen,out)); return r
def named(j):
    id,title,sh,keys,kind=j
    if keys is None:
        if id=='natchez-trace': keys=[k for k in D if k[0]=='US:NPS:Natchez_Trace']
        else: keys=[k for k in D if k[0]=='US:US:Historic' and k[1]=='66']
    rows=[x for k in keys for x in D.get(k,[])]
    if id=='skyline': rows=[x for x in rows if (lambda c:-79.2<c[0]<-78.1 and 37.9<c[1]<39.0)(shapely.get_coordinates(shapely.from_wkb(S.g[x[0]].as_py()))[0])]
    if not rows: print('no rows',id); return None
    P,E=build(S,rows); C=[c for c in solve(P,E,bridge=3000) if c['mi']>(3 if id!='route-66' else 4)]
    if not C: C=solve(P,E)[:1]
    ext=np.ptp(np.vstack([c['line'] for c in C]),axis=0); mode='ew' if ext[0]*.78>ext[1] else 'ns'
    if id=='san-juan':
        l=loop_solve(P,E,C[0]['line']); C=[dict(line=l,mi=geolen(l))]
    ls=[orient(c['line'],mode) for c in C]
    if id!='route-66':
        f=cKDTree(ls[0]); ls=[ls[0]]+[l for l in ls[1:] if np.median(f.query(l)[0])>.01]
    ax=0 if mode=='ew' else 1; ls.sort(key=lambda l:l[:,ax].mean())
    return dict(net='named',ref=sh,id=id,title=title,kind=kind,ent=dict(mi=0,a='',b='',year=None),parts=ls,mode=mode,loop=id=='san-juan',mi=sum(map(geolen,ls)))
def state(j):
    L,n,f,_=j
    rows=[x for k in D if k[0]==n and k[1]==f for x in D[k]]
    P,E=build(S,rows); C=[c for c in solve(P,E) if c['mi']>2]
    if not C: return None
    ext=np.ptp(np.vstack([c['line'] for c in C]),axis=0); mode='ew' if ext[0]*.78>ext[1] else 'ns'
    ls=[orient(c['line'],mode) for c in C]; f0=cKDTree(ls[0]); ls=[ls[0]]+[l for l in ls[1:] if np.median(f0.query(l)[0])>.01]
    ls.sort(key=lambda l:l[:,0 if mode=='ew' else 1].mean())
    return dict(net=n,ref=f,kind='state',ent=dict(mi=0,a='',b='',year=None),parts=ls,mode=mode,loop=False,mi=sum(map(geolen,ls)),fwy=L)
if __name__=='__main__':
    init(); A=[r for r in pickle.load(open('roads1.pkl','rb')) if r['parts']]
    F=pickle.load(open('statefw.pkl','rb')); F=[f for f in F if f[1].split(':')[1] not in('PR',) and (f[1],f[2]) not in(('US:TX:NTTA','PGBT'),('US:TX:NTTA','DNT'),('US:TX:NTTA','SRT'),('US:TX:NTTA','CTP'),('US:TX:Beltway','8'),('US:CA','1'),('US:TX:Loop','1'))]
    with mp.get_context('fork').Pool(4) as p:
        a=p.map_async(fill,A,chunksize=4); b=p.map_async(named,N,chunksize=1); c=p.map_async(state,F,chunksize=4); A,B,C=a.get(),[x for x in b.get() if x],[x for x in c.get() if x]
    pickle.dump(A+B+C,open('roads2.pkl','wb')); print(len(A),len(B),len(C))
    for r in A:
        if (len(r['parts'])>1 or r.get('shared')): print(r['net'],r['ref'],r['ent']['mi'],round(r['mi'],1),'shared',round(r.get('shared',0),1),'gaps',r['gaps'])
    for r in B: print(r['title'],round(r['mi'],1),[round(geolen(l),1) for l in r['parts']])
