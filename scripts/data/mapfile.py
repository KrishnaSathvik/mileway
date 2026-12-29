"""Draws the vector map that ships in the app: coast, lakes, state lines, roads, tolls, exits and places, zoom 0 to 10."""
import pickle,json,math,os,sqlite3,gzip,struct,collections,re,sys,numpy as np,shapely,shapefile,time
import pyarrow.parquet as pq
from geo import NAME
D='/home/user/mileway/Mileway/Resources/Data'
ID,order,FAM=pickle.load(open('ids.pkl','rb')); A=pickle.load(open('roads2.pkl','rb')); IX={r['id']:r for r in json.load(open(D+'/roads.json'))}; TO=pickle.load(open('joins.pkl','rb'))[2]
MAXZ=10; EXT=4096; t0=time.time()
def merc(g): return shapely.transform(g,lambda p:np.c_[(p[:,0]+180)/360,.5-np.log(np.tan(np.pi/4+np.radians(np.clip(p[:,1],-84.9,84.9))/2))/(2*np.pi)])
# --- wire format
def vi(n):
    o=bytearray()
    while n>127: o.append(n&127|128); n>>=7
    o.append(n); return bytes(o)
def fld(n,b): return vi(n<<3|2)+vi(len(b))+b
def zz(n): return (n<<1)^(n>>31)
def geom(g,ox,oy,sc):
    """returns (type, commands) for one shapely geometry"""
    c=[]; cur=[0,0]
    def path(p,close):
        q=np.round((p-[ox,oy])*sc).astype(int); k=np.ones(len(q),bool); k[1:]=(np.diff(q,axis=0)!=0).any(1); q=q[k]
        if close and len(q)>1 and (q[0]==q[-1]).all(): q=q[:-1]
        if len(q)<(3 if close else 2): return
        if close:
            x,y=q[:,0],q[:,1]; 
            if (x*np.roll(y,-1)-np.roll(x,-1)*y).sum()==0: return
        c.extend([9,zz(int(q[0][0])-cur[0]),zz(int(q[0][1])-cur[1])]); d=np.diff(q,axis=0); c.append((len(d)<<3)|2)
        for a,b in d.tolist(): c.extend((zz(a),zz(b)))
        cur[:]=[int(q[-1][0]),int(q[-1][1])]
        if close: c.append(15)
    t=shapely.get_type_id(g); parts=shapely.get_parts(g) if t in(4,5,6,7) else [g]
    ty=0
    for p in parts:
        k=shapely.get_type_id(p)
        if k==0: 
            q=np.round((shapely.get_coordinates(p)[0]-[ox,oy])*sc).astype(int); return 1,[9,zz(int(q[0])),zz(int(q[1]))]
        if k==1: ty=2; path(shapely.get_coordinates(p),False)
        if k==3:
            ty=3; p=shapely.geometry.polygon.orient(p,1); n=len(c); path(shapely.get_coordinates(p.exterior),True)
            if len(c)>n:
                for h in p.interiors: path(shapely.get_coordinates(h),True)
    return ty,c
def layer(name,feats,ox,oy,sc):
    keys={}; vals={}; out=[]
    for g,pr in feats:
        ty,c=geom(g,ox,oy,sc)
        if not c: continue
        tg=[]
        for k,v in pr.items():
            if v is None: continue
            tg+=[keys.setdefault(k,len(keys)),vals.setdefault((type(v),v),len(vals))]
        out.append(fld(2,fld(2,b''.join(map(vi,tg)))+vi(3<<3)+vi(ty)+fld(4,b''.join(map(vi,c)))))
    if not out: return b''
    b=fld(1,name.encode())+b''.join(out)+b''.join(fld(3,k.encode()) for k in keys)
    for (t,v) in vals: b+=fld(4,fld(1,v.encode()) if t is str else vi(4<<3)+vi(int(v)))
    return fld(3,b+vi(5<<3)+vi(EXT)+vi(15<<3)+vi(2))
dry,ocean,abroad,US,lakes,lines,land=pickle.load(open('base.pkl','rb'))
print({k:int(shapely.get_num_coordinates(v)) for k,v in dict(ocean=ocean,abroad=abroad,US=US).items()},flush=True)
def icon(i): s=IX[ID[i]]['sign']; return s[0]+'/'+s[1]
KZ=dict(main=0,us=3,city=5,state=6,toll=5,scenic=4,historic=4)
from turnlib import dec
from chain import G,MI
LB=open(D+'/lines.bin','rb').read(); DT={}
def drawn(r):
    """The lines of a road as they ship, each with the mile of every point."""
    o,n,cnt=r['line']; b=LB[o:o+n]; k=0; d=DT[r['id']]=json.load(open(f"detail_json/{r['id']}.json")); out=[]
    for j,c in enumerate(cnt):
        p,u=dec(b[k:],c); k+=u; l=np.array(p)/1e5; m=np.r_[0,np.cumsum(G.inv(l[:-1,0],l[:-1,1],l[1:,0],l[1:,1])[2])]/MI; a,z=d['parts'][j],d['parts'][j+1]; out.append((l,a+m/(m[-1] or 1)*(z-a)))
    return out
def piece(l,m,a,b):
    a,b=max(a,m[0]),min(b,m[-1])
    if b-a<.02: return None
    q=(m>a)&(m<b); f=lambda x:[np.interp(x,m,l[:,0]),np.interp(x,m,l[:,1])]; return shapely.linestrings(np.vstack([f(a),l[q],f(b)]))
# Where a US or state highway shares its way with a bigger road, only the bigger road's sign is shown. Those pieces have no "q".
RANK=dict(main=0,city=0,toll=1,us=2,state=3)
roads=[]; tolls=[]
for i in order:
    r=IX.get(ID[i])
    if not r: continue
    k=r['kind']; p=dict(id=r['id'],k=k,i=icon(i),d=r['dir'],n=(0 if r['n'].isdigit() and int(r['n'])%5==0 and r['mi']>400 else 1 if r['mi']>900 else 2 if r['mi']>300 else 3)); L_=drawn(r); d=DT[r['id']]
    sh=[(a-.6,b+.6) for o,a,b in d['shares'] if o in IX and RANK.get(IX[o]['kind'],9)<RANK.get(k,0)] if k in('us','state') else []
    sh.sort(); jo=[]
    for a,b in sh:
        if jo and a<jo[-1][1]+1.5: jo[-1][1]=max(jo[-1][1],b)
        else: jo.append([a,b])
    for l,m in L_:
        if not jo: roads.append((merc(shapely.linestrings(l)),dict(p,q=k),KZ[k])); continue
        e=[m[0]]+[x for v in jo for x in v if m[0]<x<m[-1]]+[m[-1]]
        for a,b in zip(e[:-1],e[1:]):
            g=piece(l,m,a,b); c=(a+b)/2
            if g is not None: roads.append((merc(g),p if any(x<=c<=y for x,y in jo) else dict(p,q=k),KZ[k]))
    if r['toll']:
        for l,m in L_:
            for x,y in d['toll']:
                g=piece(l,m,x,y)
                if g is not None and y-x>.2: tolls.append((merc(g),dict(id=r['id'],k=k),4))
T=pickle.load(open('towns.pkl','rb')); T=sorted([x for x in T if x[2]>0],key=lambda x:-x[2]); CL=dict(city=1,town=.8,village=.5)
from scipy.spatial import cKDTree
pt=np.array([shapely.get_coordinates(merc(shapely.points(x[3],x[4])))[0] for x in T]); pz=np.full(len(T),99); GAP={3:150,4:120,5:104,6:96,7:88,8:80,9:66,10:44}; LIM={3:600000,4:250000,5:90000,6:30000,7:10000,8:3000,9:800,10:0}
grid={}
for z in range(3,11):
    gp=GAP[z]/(512*2**z); H=collections.defaultdict(list)
    for j in np.where(pz<=z)[0]: H[(int(pt[j][0]/gp),int(pt[j][1]/gp))].append(j)
    for j in np.where(pz>z)[0]:
        if T[j][2]<LIM[z]: break
        a,b=int(pt[j][0]/gp),int(pt[j][1]/gp)
        if any(abs(pt[k][0]-pt[j][0])<gp and abs(pt[k][1]-pt[j][1])<gp*.45 for u in(-1,0,1) for v in(-1,0,1) for k in H[(a+u,b+v)]): continue
        pz[j]=z; H[(a,b)].append(j)
def nm(s): return re.sub(r';.*','',s).replace('Saint ','St. ')
places=[(shapely.points(*pt[j]),dict(name=nm(T[j][0]),st=T[j][1],z=int(pz[j]),p=int(min(T[j][2],9999999))),int(pz[j]) if pz[j]>3 else 0) for j in range(len(T)) if pz[j]<=10]
print('places',collections.Counter(p[2] for p in places))
stl=[(merc(shapely.points(*c)),dict(name=NAME[s],st=s),3) for s,g in land.items() if s in NAME for c in [shapely.get_coordinates(max(shapely.get_parts(g),key=lambda q:q.area).simplify(.05).representative_point() if s not in('FL','LA','MI','ID','MD','HI') else shapely.points(*dict(FL=(-81.6,28.2),LA=(-92.5,31.1),MI=(-84.7,43.4),ID=(-114.3,43.7),MD=(-76.8,39.45),HI=(-155.5,19.6))[s]))[0]]]
P=pickle.load(open('parks.pkl','rb')); parks=[(merc(shapely.centroid(g)),dict(name=n.replace(' and Preserve',''),k=k),5 if k=='np' else 8) for n,k,g in P if k in('np','nat')]
ex=[]; seen=collections.defaultdict(list)
for i in order:
    if ID[i] not in IX or IX[ID[i]]['kind'] not in('main','city','toll'): continue
    d=json.load(open(f"detail_json/{ID[i]}.json"))
    cs=[(m,l) for l,m in drawn(IX[ID[i]])]
    for e in d['exits']:
        for c,l in cs:
            if c[0]<=e[1]<=c[-1]:
                p=(np.interp(e[1],c,l[:,0]),np.interp(e[1],c,l[:,1])); key=e[0]
                if any(abs(p[0]-a)+abs(p[1]-b)<.02 for a,b in seen[key]): break
                seen[key].append(p); ex.append((merc(shapely.points(*p)),dict(n=e[0]),10)); break
print('exits',len(ex),round(time.time()-t0),flush=True)
# --- cut
ZS=eval(sys.argv[1]); FN=f'atlas_{ZS[0]}.db'; os.path.exists(FN) and os.remove(FN); db=sqlite3.connect(FN); db.executescript('create table metadata(name text,value text);create table tiles(zoom_level int,tile_column int,tile_row int,tile_data blob);create unique index i on tiles(zoom_level,tile_column,tile_row);')
layers=dict(water='Polygon',abroad='Polygon',lines='LineString',roads='LineString',toll='LineString',exits='Point',places='Point',states='Point',parks='Point')
for k,v in dict(name='atlas',format='pbf',minzoom='0',maxzoom=str(MAXZ),bounds='-180,-80,180,80',type='overlay',json=json.dumps(dict(vector_layers=[dict(id=l,fields={}) for l in layers]))).items(): db.execute('insert into metadata values(?,?)',(k,v))
LN=[(merc(x),p) for x,p in lines]; mo,ma=merc(ocean),merc(abroad); ml=np.array([merc(x) for x in lakes],object); la=np.sqrt(shapely.area(ml))
region=merc(shapely.box(-180,14,-50,75)); mus=shapely.make_valid(merc(US.simplify(.03,preserve_topology=False))); shapely.prepare(mus)
def cutpoly(gs,z,x0,y0,s,b):
    return [q for q in shapely.intersection(gs,b) if not q.is_empty]
total=0
for z in ZS:
    s=1/2**z; px=s/512; tol=px*.45; F=[]; 
    def add(name,g,p):
        if not g.is_empty: F.append((name,g,p))
    lo=ocean and [('water',x,{}) for x in shapely.get_parts(shapely.make_valid(mo.simplify(tol*1.2,preserve_topology=False))) if shapely.get_type_id(x) in(3,6) and x.area>(px*2)**2]
    lo+=[('abroad',x,{}) for x in shapely.get_parts(shapely.make_valid(ma.simplify(tol*1.5,preserve_topology=False))) if shapely.get_type_id(x) in(3,6) and x.area>(px*2)**2]
    if z>=3:
        k=5; bits=[]; big=[q for q in lo if shapely.get_num_coordinates(q[1])>400]; lo=[q for q in lo if shapely.get_num_coordinates(q[1])<=400]
        for n,gx,p in big:
            shapely.prepare(gx); bb=gx.bounds; h=1/2**min(z,8); e=h/2000
            cx=[(a,b) for a in range(int(bb[0]/h),int(bb[2]/h)+1) for b in range(int(bb[1]/h),int(bb[3]/h)+1) if (a+1)*h>region.bounds[0] and a*h<region.bounds[2] and (b+1)*h>region.bounds[1] and b*h<region.bounds[3]]
            if not cx: continue
            cx=np.array(cx); bx=shapely.box(cx[:,0]*h-e,cx[:,1]*h-e,(cx[:,0]+1)*h+e,(cx[:,1]+1)*h+e); bx=bx[shapely.intersects(gx,bx)]
            inside=shapely.contains_properly(gx,bx); lo+=[(n,b,p) for b in bx[inside]]
            for q in shapely.intersection(gx,bx[~inside]):
                lo+=[(n,u,p) for u in shapely.get_parts(q) if shapely.get_type_id(u)==3]
    m=la>px*(3.2 if z<9 else 2.6 if z<10 else 2.2)
    lo+=[('water',shapely.make_valid(x),{}) for x in shapely.simplify(ml[m],tol)]
    lo+=[('lines',x.simplify(tol),p) for x,p in LN if z>=2]
    lo+=[('roads',x.simplify(tol*.4),p) for x,p,k in roads if z>=k]
    lo+=[('toll',x.simplify(tol*.4),p) for x,p,k in tolls if z>=k]
    for n,L in(('places',places),('states',stl),('parks',parks),('exits',ex)): lo+=[(n,x,p) for x,p,k in L if z>=k and not(n=='states' and z>7)]
    G=np.array([x[1] for x in lo],object); tree=shapely.STRtree(G)
    b=shapely.bounds(region); todo=set()
    if z<5: todo={(x,y) for x in range(2**z) for y in range(2**z)}
    else:
        for x in range(2**z):
            for y in range(int(b[1]/s),int(b[3]/s)+1):
                if x*s<b[2]: todo.add((x,y))
        T_=[(x,y) for x,y in todo]; bx=shapely.box([x*s for x,y in T_],[y*s for x,y in T_],[(x+1)*s for x,y in T_],[(y+1)*s for x,y in T_]); P_=.0011; k=shapely.intersects(mus,shapely.box([x*s-P_ for x,y in T_],[y*s-P_ for x,y in T_],[(x+1)*s+P_ for x,y in T_],[(y+1)*s+P_ for x,y in T_])) if z>=6 else shapely.intersects(region,bx); todo={t for t,q in zip(T_,k) if q}
    sz=0; big=0
    for x,y in sorted(todo):
        pad=s*64/4096; pp=s*(256/4096); B=shapely.box(x*s-pad,y*s-pad,(x+1)*s+pad,(y+1)*s+pad); ii=np.sort(tree.query(B)); by=collections.defaultdict(list)
        if not len(ii): continue
        gg=shapely.intersection(G[ii],B)
        for j,q in zip(ii,gg):
            if q.is_empty: continue
            n,_,p=lo[j]
            if shapely.get_type_id(q)==7:
                w=(3,6) if layers[n]=='Polygon' else (1,5); q=shapely.union_all([u for u in shapely.get_parts(q) if shapely.get_type_id(u) in w])
                if q.is_empty: continue
            by[n].append((q,p))
        data=b''.join(layer(n,by[n],x*s,y*s,EXT/s) for n in layers if by[n])
        if data:
            zb=gzip.compress(data,9,mtime=0); sz+=len(zb); big=max(big,len(zb)); db.execute('insert into tiles values(?,?,?,?)',(z,x,2**z-1-y,zb))
    total+=sz; print(z,len(todo),round(sz/1e6,2),'MB, biggest',big//1000,'KB',round(time.time()-t0),'s',flush=True); db.commit()
db.close(); print(total/1e6)
