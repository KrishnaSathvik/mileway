"""Where roads meet, where they share the same pavement, and which stretches cost a toll."""
import pickle,numpy as np,collections,re,json,time
from scipy.spatial import cKDTree
from roads3 import *
import roads3 as R3
TOLLNAMES=re.compile(r'^(Pennsylvania Turnpike|Ohio Turnpike|.*Tollway|Indiana (East[ –-]West )?Toll Road|New Jersey Turnpike|Garden State Parkway|Massachusetts Turnpike|Maine Turnpike|West Virginia Turnpike|Kansas Turnpike|Chicago Skyway|John F\.? Kennedy Memorial Highway|Delaware Turnpike|Florida.s Turnpike|Will Rogers Turnpike|Turner Turnpike|H\.?E\.? Bailey Turnpike|.*Toll (Road|Lanes)|Dulles Greenway|Everett Turnpike|Atlantic City Expressway|E-470|Northwest Parkway|Everglades Parkway|Alligator Alley)$')
if __name__=='__main__':
    init(); A=R3.A; D=R3.D; S=R3.S; Q=pickle.load(open('roads3.pkl','rb')); by={q['ix']:q for q in Q}; t=time.time()
    pts=[];own=[];ml=[]
    for i,r in enumerate(A):
        q=by[i]; o=0
        for l in r['parts']:
            m=cum(l); k=q['mi']/q['meas']; s=np.arange(0,m[-1]+1e-9,.12); x=np.interp(s,m,l[:,0]); y=np.interp(s,m,l[:,1]); pts.append(np.c_[x*np.cos(np.radians(y)),y]); 
            # a true flat x for one latitude band is good enough at this distance
            own+= [i]*len(s); ml.append((s+o)*k); o+=m[-1]
    P=np.vstack(pts); own=np.array(own); ml=np.concatenate(ml); T=cKDTree(P); print(len(P)); lim=.16/69.05
    near=T.query_ball_point(P,lim,workers=4); print('near',round(time.time()-t))
    H=collections.defaultdict(list)
    for a,n in enumerate(near):
        i=own[a]
        for j in {own[b] for b in n}:
            if j!=i: H[(i,j)].append(ml[a])
    J=collections.defaultdict(list); SH=collections.defaultdict(list)
    for (i,j),v in H.items():
        v=np.sort(v); cut=np.flatnonzero(np.diff(v)>1.2); a=np.r_[0,cut+1]; b=np.r_[cut,len(v)-1]
        for x,y in zip(a,b):
            f,g=float(v[x]),float(v[y])
            if g-f>1.4: SH[int(i)].append([int(j),round(f,1),round(g,1)])
            else: J[int(i)].append([int(j),round((f+g)/2,1)])
    # tolls
    tollrows=set()
    for (n,f,m),v in D.items():
        if n and re.search(r':(Turnpike|Toll|GSP|NJTP|ACE|E470|NTTA)$|HCTRA',n) and not re.search('Express|:I:',n) and not (m and ('Spaulding' in m or 'Blue Star' in m or 'Atlantic City–Brig' in m or 'Homestead' in m and False)): tollrows|={i for i,_ in v}
    for (n,f,m),v in D.items():
        if n=='US:CO:NW' or n=='US:NY:Thruway': tollrows|={i for i,_ in v}
    nn=S.t['names'].combine_chunks().field('primary').to_pylist()
    tollrows|={i for i,n in enumerate(nn) if n and TOLLNAMES.match(n)}; print('toll rows',len(tollrows),collections.Counter(n for n in nn if n and TOLLNAMES.match(n)).most_common(60))
    tp=[]
    for i in tollrows:
        a=shapely.get_coordinates(shapely.from_wkb(S.g[i].as_py())); d=np.r_[0,np.cumsum(np.hypot(*np.diff(a,axis=0).T))]*60; s=np.arange(0,d[-1]+.05,.08); y=np.interp(s,d,a[:,1]); tp.append(np.c_[np.interp(s,d,a[:,0])*np.cos(np.radians(y)),y])
    TT=cKDTree(np.vstack(tp)); on=TT.query(P,distance_upper_bound=.03/69)[0]<1; TO={}
    for i in range(len(A)):
        m=own==i; v=ml[m]; w=on[m]; o=[]
        for a,b in zip(v,w):
            if b:
                if o and a-o[-1][1]<2.5: o[-1][1]=float(a)
                else: o.append([float(a),float(a)])
        o=[[round(a,1),round(b,1)] for a,b in o if b-a>1.5]
        if o: TO[i]=o
    pickle.dump((dict(J),dict(SH),TO),open('joins.pkl','wb')); print(round(time.time()-t))
    n=lambda i:slug(A[i]); I=[i for i in range(len(A)) if n(i)=='I-70'][0]; print([(n(j),m) for j,m in J[I]][:80]); print([(n(j),a,b) for j,a,b in SH[I]]); print(TO.get(I)); 
    for i in TO:
        if A[i]['net']=='US:I' and int(re.sub(r'\D','',A[i]['ref']))<100: print(n(i),TO[i],end='; ')
