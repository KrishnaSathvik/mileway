"""Everything a road page shows, worked out from the line: states, towns, exits, heights, sights, meetings with other roads."""
import pickle,json,re,sys,time,numpy as np,collections,multiprocessing as mp,shapely
from shapely.strtree import STRtree
from scipy.spatial import cKDTree
from scipy.ndimage import median_filter,uniform_filter1d
from chain import Segs,G,MI,length
from geo import NAME
import elev
def cum(l): return np.r_[0,np.cumsum(G.inv(l[:-1,0],l[:-1,1],l[1:,0],l[1:,1])[2])]/MI
def slug(r):
    n=r['net']
    if n=='named': return r['id']
    if n=='US:I': return 'I-'+r['ref']
    if n=='US:US': return 'US-'+r['ref']
    s=n[3:].split(':'); s0=s[0]
    x={'Toll':'','Loop':'L','Spur':'S','Beltway':'B','primary':'','NTTA':'T','HCTRA':'H'}.get(s[1] if len(s)>1 else '',''); return f'{s0}-{x}{r["ref"]}'
def init():
    global A,ST,stk,stt,TW,tw,PK,pkt,PS,pst,RV,rvt,EX,TB,BR,D,S,flags,names,dest,ids
    A=pickle.load(open('roads2.pkl','rb')); s=pickle.load(open('st.pkl','rb')); stk=np.array(list(s)); stt=STRtree(list(s.values())); shapely.prepare(list(s.values()))
    TW=[t for t in pickle.load(open('towns.pkl','rb'))]; tw=cKDTree(np.array([[t[3]*.78,t[4]] for t in TW]))
    PK=pickle.load(open('parks.pkl','rb')); pkt=STRtree([p[2] for p in PK]); PS,_=pickle.load(open('peaks.pkl','rb')); pst=cKDTree(np.array([[p[2]*.78,p[3]] for p in PS]))
    RV=pickle.load(open('rivers.pkl','rb')); rvt=STRtree([r[1] for r in RV]); X,TB,BR=pickle.load(open('infra.pkl','rb')); EX=collections.defaultdict(list)
    for x,y,r,n in X: EX[(x,y)].append((r,n))
    D=pickle.load(open('routes.pkl','rb')); S=Segs(['names','road_flags','destinations'])
def find_state(x,y):
    p=shapely.points(x,y); a,b=stt.query(p,predicate='within'); i=np.full(len(x),-1); i[a]=b; m=i<0
    if m.any(): i[m]=stt.nearest(p[m])
    return stk[i]
def states_along(P,mi):
    q=np.arange(0,mi[-1]+.001,.1) if mi[-1]>5 else np.linspace(0,mi[-1],50); x=np.interp(q,mi,P[:,0]); y=np.interp(q,mi,P[:,1])
    s=find_state(x,y); o=[]; i=0
    for j in range(1,len(s)+1):
        if j==len(s) or s[j]!=s[i]: o.append([str(s[i]),float(q[i]),float(q[min(j,len(q)-1)])]); i=j
    m=.4 if mi[-1]>5 else .15
    while True: # small slips over a river border
        k=[i for i,a in enumerate(o) if a[2]-a[1]<m]
        if not k or len(o)==1: break
        i=min(k,key=lambda i:o[i][2]-o[i][1])
        if i>0: o[i-1][2]=o[i][2]
        else: o[1][1]=o[0][1]
        o.pop(i); j=0
        while j<len(o)-1:
            if o[j][0]==o[j+1][0]: o[j][2]=o[j+1][2]; o.pop(j+1)
            else: j+=1
    return o
def rows_of(r):
    if r['net']=='named':
        from roads2 import N
        k=[n for n in N if n[0]==r['id']][0][3]
        if k is None: k=[q for q in D if q[0]=='US:NPS:Natchez_Trace'] if r['id']=='natchez-trace' else [q for q in D if q[0]=='US:US:Historic' and q[1]=='66']
        return {i for q in k for i,_ in D.get(q,[])}
    k=[(r['net'],r['ref'])]
    if r['net']=='US:I' and r['ref']=='35': k.append(('US:I','35E'))
    if r['net']=='US:US' and r['ref'] in('11','19','25','31','45','49'): k.append(('US:US',r['ref']+'W'))
    return {i for q,v in D.items() if (q[0],q[1]) in k for i,_ in v} if r['net'] not in('US:I','US:US') else {i for a in k for i,_ in D.get((*a,None),[])}
def work(ix):
    r=A[ix]; parts=r['parts']; M=[cum(l) for l in parts]; off=np.r_[0,np.cumsum([m[-1] for m in M])]; meas=off[-1]; of=r['ent']['mi']
    use=of if of>1 and abs(of-meas)/of<.02 else meas; k=use/meas; M=[(m+o)*k for m,o in zip(M,off)]; src='official' if use==of else 'measured'
    P=np.vstack(parts); mi=np.concatenate(M); xy=np.c_[P[:,0]*.78,P[:,1]]
    # a dense copy for nearest-mile questions
    step=max(.02,min(.05,use/200)); q=[np.arange(m[0],m[-1],step) for m in M]; qx=np.concatenate([np.interp(a,m,l[:,0]) for a,m,l in zip(q,M,parts)]); qy=np.concatenate([np.interp(a,m,l[:,1]) for a,m,l in zip(q,M,parts)]); q=np.concatenate(q); T=cKDTree(np.c_[qx*np.cos(np.radians(qy)),qy]) 
    def near(lon,lat): d,i=T.query([lon*np.cos(np.radians(lat)),lat]); return d*69.05,float(q[i])
    st=[]
    for m,l in zip(M,parts):
        for a in states_along(l,m-m[0]):
            a=[a[0],a[1]+m[0],a[2]+m[0]]
            if st and st[-1][0]==a[0] and abs(st[-1][2]-a[1])<.2: st[-1][2]=a[2]
            else: st.append(a)
    # towns
    bb=[qx.min()*.78-.25,qy.min()-.25,qx.max()*.78+.25,qy.max()+.25]; c=tw.data; cand=np.flatnonzero((c[:,0]>bb[0])&(c[:,0]<bb[2])&(c[:,1]>bb[1])&(c[:,1]<bb[3])); tn=[]
    dd,ii=T.query(np.c_[[TW[i][3]*np.cos(np.radians(TW[i][4])) for i in cand],[TW[i][4] for i in cand]]) if len(cand) else ([],[])
    for i,d,j in zip(cand,np.array(dd)*69.05,ii):
        t=TW[i]; p=t[2]; lim=11 if p>600000 else 8 if p>250000 else 5.5 if p>90000 else 3.6 if p>25000 else 2.6 if p>5000 else 1.7
        if d<lim and (p>=60 or t[5] in('city','town')): tn.append([t[0],t[1],round(float(q[j]),1),p,t[3],t[4],round(float(d),1)])
    tn.sort(key=lambda t:-t[3]); keep=[]
    for t in tn: # rank 1: the main city of its area; 2: a town; 3: small
        big=[b for b in keep if b[7]==1 and abs(b[2]-t[2])<28 and np.hypot((b[4]-t[4])*54,(b[5]-t[5])*69)<26]
        rk=1 if t[3]>=95000 and not big else 2 if t[3]>=2500 and not [b for b in keep if b[7]<3 and np.hypot((b[4]-t[4])*54,(b[5]-t[5])*69)<7] else 3
        keep.append(t+[rk])
    if sum(t[7]==1 for t in keep)<5:
        need=5-sum(t[7]==1 for t in keep); gap=max(use/9,8)
        for t in sorted([t for t in keep if t[7]==2 and t[3]>4000],key=lambda t:-t[3]):
            if need and all(abs(b[2]-t[2])>gap for b in keep if b[7]==1): t[7]=1; need-=1
    keep.sort(key=lambda t:t[2])
    # exits and the words on their signs
    rows=rows_of(r); ex=collections.defaultdict(list); F=[];NMs=collections.Counter(); tun=[];bri=[];flag=[]
    for i in rows:
        a=shapely.get_coordinates(shapely.from_wkb(S.g[i].as_py())); con={c['connector_id']:c['at'] for c in S.c[i].as_py()}; de=S.t['destinations'][i].as_py() or []; n=(S.t['names'][i].as_py() or {}).get('primary'); fl=S.t['road_flags'][i].as_py() or []
        L=length(a)/MI
        if n: NMs[n]+=L
        for f in fl:
            v=set(f['values'] or []); b=f['between'] or [0,1]
            if v&{'is_bridge','is_tunnel'}:
                m=a[len(a)//2] if b==[0,1] else np.array([np.interp((b[0]+b[1])/2,np.linspace(0,1,len(a)),a[:,z]) for z in(0,1)])
                d,mm=near(*m); h=L*(b[1]-b[0])/2*k
                if d<.25: flag.append((mm-h,mm+h,'is_tunnel' in v,n))
        cum_=np.r_[0,np.cumsum(np.hypot(*np.diff(a,axis=0).T))]; cum_/=cum_[-1] or 1; sg={}
        for x in de:
            if x['labels']: sg.setdefault(x['from_connector_id'],[]).append([l['value'] for l in x['labels']])
        for z,p in enumerate(a):
            e=EX.get((round(p[0],7),round(p[1],7)))
            if e:
                cid=min(con,key=lambda c:abs(con[c]-cum_[z])); lab=sg.get(cid,[])
                for ref,_ in e: ex[ref].append((*p,lab))
    out=[]
    me={'US:I':'I ','US:US':'US '}.get(r['net'],'')+str(r['ref'])
    for ref,v in ex.items():
        g=[(near(x,y)[1],l) for x,y,l in v if near(x,y)[0]<.3]; g.sort(key=lambda z:z[0])
        while g:
            c=[z for z in g if z[0]-g[0][0]<2.5]; g=g[len(c):]; w=collections.Counter()
            for _,ls in c:
                for l in ls:
                    if any(re.match(re.escape(me)+r'\b',s) for s in l): continue
                    for s in l:
                        s=s.strip(); 
                        if s and not re.fullmatch(r'Exit|EXIT|.*(Only|ONLY)',s): w[s]+=1
            refs=[s for s,_ in w.most_common() if re.match(r'(I|US|[A-Z]{1,2}|SR|Loop|Hwy) ?\d',s)][:2]; wd=[s for s,_ in w.most_common() if s not in refs and not re.match(r'(I|US|[A-Z]{2}|SR) ?\d',s)][:3]
            out.append([ref,round(float(np.mean([z[0] for z in c])),1),wd,refs])
    out.sort(key=lambda e:e[1])
    # heights: land height, with bridges and tunnels taken out
    n=int(min(900,max(60,use/.5))); hq=np.concatenate([np.linspace(m[0],m[-1],max(2,int(round(n*(m[-1]-m[0])/use)))) for m in M]); hs=min(.1,use/300); fq=np.concatenate([np.arange(m[0],m[-1],hs) for m in M]); fx=np.interp(fq,mi,P[:,0]) if len(parts)==1 else np.concatenate([np.interp(np.arange(m[0],m[-1],hs),m,l[:,0]) for m,l in zip(M,parts)]); fy=np.interp(fq,mi,P[:,1]) if len(parts)==1 else np.concatenate([np.interp(np.arange(m[0],m[-1],hs),m,l[:,1]) for m,l in zip(M,parts)])
    h=elev.sample(11,fx,fy)*3.28084; bad=np.zeros(len(fq),bool)
    for a,b,t,_ in flag: bad|=(fq>a-.05)&(fq<b+.05)
    if bad.any() and not bad.all(): h[bad]=np.interp(fq[bad],fq[~bad],h[~bad])
    w=max(3,int(round(.7/hs))|1); h=median_filter(h,w); h=uniform_filter1d(h,3); prof=np.interp(hq,fq,h); hi=int(np.argmax(h)); lo=int(np.argmin(h))
    # named tunnels and long bridges
    def runs(kind):
        z=sorted([(a,b,n) for a,b,t,n in flag if t==kind and n]); o=[]
        for a,b,n in z:
            for c in o:
                if c[2]==n and a<c[1]+.4: c[1]=max(c[1],b); break
            else: o.append([a,b,n])
        return o
    sg=[]
    for a,b,nme in runs(True):
        if 'unnel' in nme or 'ube' in nme: sg.append(['tunnel',re.sub(r' Memorial','',nme) if 'Eisenhower' in nme or 'Edwin' in nme else nme,(a+b)/2,0.,round(b-a,2)])
    for a,b,nme in runs(False):
        if b-a>.18 and re.search(r'Bridge|Causeway|Viaduct|Skyway|Crossing',nme): sg.append(['bridge',nme,(a+b)/2,0.,round(b-a,2)])
    line=shapely.MultiLineString([shapely.linestrings(np.c_[l[:,0],l[:,1]]).simplify(.0005) for l in parts if len(l)>1]); shapely.prepare(line)
    for i in pkt.query(line.buffer(.62 if use>60 else .3)):
        nme,kd,g=PK[i]; lim={'np':42 if use>60 else 20,'nat':12,'sp':1.6}[kd]
        a,b=shapely.shortest_line(line,g).coords; d=G.inv(*a,*b)[2]/MI
        if d<lim: sg.append([kd,nme,near(*a)[1],0. if d<.6 else round(d,1),round(float(g.area*54*69),1)])
    for i in {j for z in pst.query_ball_point(np.c_[qx[::20]*.78,qy[::20]],.02) for j in z}:
        nme,el,x,y,wk=PS[i]; d,m=near(x,y)
        if d<.45 and re.search('Pass|Summit|Gap|Divide|Notch|Hill',nme): sg.append(['pass',nme,m,0.,round(float(np.interp(m,fq,h))/10)*10])
    rv={}
    for i in rvt.query(line,predicate='intersects'):
        x=shapely.intersection(line,RV[i][1]); 
        for p in shapely.get_coordinates(x)[:40]: rv.setdefault(RV[i][0],[]).append(near(*p)[1])
    for nme,v in rv.items():
        v=sorted(v); g=[v[0]]
        for z in v:
            if z-g[-1]>25: g.append(z)
        for z in g[:3]: sg.append(['river',nme,z,0.,0])
    seen=set(); s2=[]
    for x in sorted(sg,key=lambda x:x[2]):
        ky=(x[0],x[1]) if x[0]!='river' else (x[1],round(x[2]/20))
        if ky in seen: continue
        seen.add(ky); s2.append([x[0],x[1],round(x[2],1),x[3],x[4]])
    # other names people use, by the miles that carry them
    al=[(n,round(v/2*k)) for n,v in NMs.most_common(40) if v/2>max(2,use*.012) and not re.search(r'^(I|US|SR|State|Interstate|Route|Highway|U\.?S\.?|CR|County|Hwy|[A-Z]{2})[ -]?.{0,14}\d',n) and not re.search('Bridge|Tunnel|Ramp|Exit',n)]
    i=[0,len(q)//2,len(q)-1]
    return dict(ix=ix,slug=slug(r),mi=round(float(use),1),meas=round(float(meas),1),src=src,st=[[a,round(b,1),round(c,1)] for a,b,c in st],towns=[t[:4]+t[4:6]+[t[7],t[6]] for t in keep],exits=out,prof=[int(round(x)) for x in prof],pm=[round(float(x),2) for x in ([m[0] for m in M]+[M[-1][-1]])],hi=[int(round(h[hi])),round(float(fq[hi]),1)],lo=[int(round(h[lo])),round(float(fq[lo]),1)],sights=s2,names=al,scale=float(k))
if __name__=='__main__':
    init(); ix=list(range(len(A)))
    if len(sys.argv)>1: ix=[i for i in ix if slug(A[i]) in sys.argv[1:]]
    ix.sort(key=lambda i:-A[i]['mi']); t=time.time()
    with mp.get_context('fork').Pool(4) as p: R=p.map(work,ix,chunksize=1)
    if len(sys.argv)>1:
        for r in R:
            for a,b in r.items(): print(a,str(b)[:2600])
    else: pickle.dump(R,open('roads3.pkl','wb'))
    print(len(R),round(time.time()-t))
