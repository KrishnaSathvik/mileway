"""Works out two things once more, road by road along the line that ships: the names people see along it, and its heights.
The first round took the middle of a two-point tunnel to be its end, so half the mountain above some tunnels was counted,
and it gave one road the names of another far away road with the same number."""
import pickle,json,re,sys,numpy as np,collections,multiprocessing as mp,shapely,time
from scipy.spatial import cKDTree
from scipy.ndimage import median_filter,uniform_filter1d
from chain import Segs,G,MI
import elev
from turnlib import dec
from roads3 import rows_of
import roads3 as R3
D='/home/user/mileway/Mileway/Resources/Data/'
def cum(l): return np.r_[0,np.cumsum(G.inv(l[:-1,0],l[:-1,1],l[1:,0],l[1:,1])[2])]/MI
def init():
    global A,IX,S,L,R
    A=R3.A=pickle.load(open('roads2.pkl','rb')); R3.D=pickle.load(open('routes.pkl','rb')); S=Segs(['names','road_flags']); ID,_,_=pickle.load(open('ids.pkl','rb')); IX={v:k for k,v in ID.items()}
    L=open(D+'lines.bin','rb').read(); R={r['id']:r for r in json.load(open(D+'roads.json'))}
STREET=re.compile(r"^(Main|Front|Broad|Water|High|Church|Market|Center|State|Union|Washington|Jefferson|Park|Lincoln|First|Second|Third|North|South|East|West)? ?(North|South|East|West)? ?(Street|Avenue|Road)$|^(N|S|E|W|North|South|East|West)?\.? ?\d+(st|nd|rd|th)? |^Broadway$|Frontage|Service Road|^(Old )?(Highway|Route)\b|Main Street|Access Road|Collector")
def work(i):
    r=R[i]; off,n,cnt=r['line']; b=L[off:off+n]; d=json.load(open(f'detail_json/{i}.json')); pm=d['parts']; q=[];xy=[];k=0;span=[]
    for j,c in enumerate(cnt):
        p,u=dec(b[k:],c); k+=u; l=np.array(p)/1e5; m=cum(l); a,z=pm[j],pm[j+1]; m=a+m/(m[-1] or 1)*(z-a); s=np.arange(a,z,.02) if z-a>.04 else np.array([a,z]); q.append(s); xy.append(np.c_[np.interp(s,m,l[:,0]),np.interp(s,m,l[:,1])]); span.append((a,z,m,l))
    q=np.concatenate(q); P=np.vstack(xy); T=cKDTree(np.c_[P[:,0]*np.cos(np.radians(P[:,1])),P[:,1]])
    def near(a): dd,ii=T.query(np.c_[a[:,0]*np.cos(np.radians(a[:,1])),a[:,1]]); return dd*69.05,q[ii]
    cover=collections.defaultdict(set); flag=[]
    for x in rows_of(A[IX[i]]):
        a=shapely.get_coordinates(shapely.from_wkb(S.g[x].as_py())); nm=(S.t['names'][x].as_py() or {}).get('primary'); fl=S.t['road_flags'][x].as_py() or []
        t=np.r_[0,np.cumsum(np.hypot(np.diff(a[:,0])*np.cos(np.radians(a[0,1])),np.diff(a[:,1])))]*69.05; e=np.unique(np.r_[np.arange(0,t[-1],.05),t[-1]]); z=np.c_[np.interp(e,t,a[:,0]),np.interp(e,t,a[:,1])]
        if nm:
            o,m=near(z); cover[nm]|=set(np.round(m[o<.12]*20).astype(int).tolist())
        for f in fl:
            v=set(f['values'] or []); g=f['between'] or [0,1]
            if v&{'is_bridge','is_tunnel'}:
                w=np.linspace(g[0]*t[-1],g[1]*t[-1],7); o,m=near(np.c_[np.interp(w,t,a[:,0]),np.interp(w,t,a[:,1])]); m=m[o<.2]
                if len(m): flag.append((m.min(),m.max(),'is_tunnel' in v))
    use=r['mi']; hs=min(.1,use/300); H=[];F=[]
    for a,z,m,l in span: s=np.arange(a,z,hs); F.append(s); H.append(np.c_[np.interp(s,m,l[:,0]),np.interp(s,m,l[:,1])])
    fq=np.concatenate(F); f=np.vstack(H); h=elev.sample(11,f[:,0],f[:,1])*3.28084; bad=np.zeros(len(fq),bool)
    for a,z,t in flag: e=.12 if t else .05; bad|=(fq>a-e)&(fq<z+e)
    if bad.any() and not bad.all(): h[bad]=np.interp(fq[bad],fq[~bad],h[~bad])
    w=max(3,int(round(.7/hs))|1); h=median_filter(h,w); h=uniform_filter1d(h,3); hi=int(np.argmax(h)); lo=int(np.argmin(h)); N=len(d['prof']); hq=np.concatenate([np.linspace(a,z,max(2,int(round(N*(z-a)/use)))) for a,z,_,_ in span])
    if len(hq)!=N: hq=np.interp(np.linspace(0,1,N),np.linspace(0,1,len(hq)),hq)
    names=collections.defaultdict(set)
    for nm,c in cover.items():
        for x in re.split(r'[;/]',nm):
            x=re.sub(r'\s*#\d+','',x).replace('"','').strip()
            if len(x)<4 or re.search(r'^(I|US|SR|State|Interstate|Route|Highway|U\.?S\.?|CR|County|Hwy|[A-Z]{2})[ -]?.{0,14}\d',x) or re.search(r'Bridge|Tunnel|Ramp|Exit|\d+$',x) or STREET.search(x): continue
            if re.match(r'^(Lieutenant|Sergeant|Second Lieutenant|Special Agent|Staff Sergeant|Trooper|Officer|Deputy|Corporal|Private|United States Navy)\b',x): continue
            names[x]|=c
    nm=sorted(([x,round(len(c)/20)] for x,c in names.items() if len(c)/20>max(2,use*.012)),key=lambda z:-z[1])[:8]
    return i,nm,[int(round(x)) for x in np.interp(hq,fq,h)],[int(round(h[hi])),round(float(fq[hi]),1)],[int(round(h[lo])),round(float(fq[lo]),1)]
if __name__=='__main__':
    init(); t=time.time(); ids=sys.argv[1:] or sorted(R,key=lambda i:-R[i]['mi'])
    with mp.get_context('fork').Pool(4) as p: O=p.map(work,ids,chunksize=1)
    if len(sys.argv)>1:
        for i,n,_,h,l in O: print(i,'was',R[i]['hi'],'now',h,n,'WAS',json.load(open(f'detail_json/{i}.json'))['names'])
    else: pickle.dump({o[0]:o[1:] for o in O},open('again.pkl','wb'))
    print(round(time.time()-t))
