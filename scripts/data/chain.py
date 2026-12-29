import pyarrow.parquet as pq, pyarrow.compute as pc, pickle, numpy as np, shapely, collections, sys, json
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra, connected_components
from scipy.spatial import cKDTree
from pyproj import Geod
G=Geod(ellps='WGS84'); MI=1609.344
class Segs:
    def __init__(s,cols=()):
        s.t=pq.read_table('seg_all.parquet',columns=['geometry','connectors','class',*cols])
        s.g=s.t['geometry'].combine_chunks(); s.c=s.t['connectors'].combine_chunks()
def length(a): return G.line_length(a[:,0],a[:,1]) if len(a)>1 else 0.
def build(S,rows,bridge=3000,penal=(3,300)):
    """rows: [(row, between)]. Returns node xy, edges (u,v,len,coords)."""
    node={};P=[];E=[]
    def nid(k,xy):
        if k not in node: node[k]=len(P); P.append(xy)
        return node[k]
    for i,b in rows:
        a=np.array(shapely.from_wkb(S.g[i].as_py()).coords)[:,:2]; cs=sorted(S.c[i].as_py(),key=lambda x:x['at'])
        if len(cs)<2: continue
        cl=np.r_[0,np.cumsum(np.hypot(np.diff(a[:,0])*np.cos(np.radians(a[0,1])),np.diff(a[:,1])))]; tot=cl[-1] or 1; cl=cl/tot
        lo,hi=b if b else (0,1)
        for x,y in zip(cs[:-1],cs[1:]):
            t0,t1=x['at'],y['at']
            if t1-t0<1e-9 or (t0+t1)/2<lo or (t0+t1)/2>hi: continue
            f=lambda t:np.array([np.interp(t,cl,a[:,0]),np.interp(t,cl,a[:,1])])
            m=(cl>t0+1e-9)&(cl<t1-1e-9); c=np.vstack([f(t0),a[m],f(t1)])
            u,v=nid(x['connector_id'],c[0]),nid(y['connector_id'],c[-1]); L=length(c)
            if L>0: E.append((u,v,L,c))
    return np.array(P),E
def solve(P,E,bridge=3000,between=None):
    """Joins near loose ends, returns the list of chains (coords, joins) one per connected piece, longest first."""
    n=len(P); best={}
    for k,(u,v,L,c) in enumerate(E):
        key=(min(u,v),max(u,v))
        if u!=v and (key not in best or L<best[key][0]): best[key]=(L,k)
    deg=np.zeros(n,int)
    for u,v in best: deg[u]+=1; deg[v]+=1
    ends=np.flatnonzero(deg==1); XY=np.c_[P[:,0]*np.cos(np.radians(P[:,1].mean())),P[:,1]]*111320
    if len(ends)>1 and bridge:
        T=cKDTree(XY); 
        for e in ends:
            for w in T.query_ball_point(XY[e],bridge):
                key=(min(e,w),max(e,w))
                if w==e or key in best: continue
                d=float(np.hypot(*(XY[e]-XY[w]))); best[key]=(d*3+300,-1)
    if n>1: # the two directions of a divided road
        T=cKDTree(XY)
        for a,b in T.query_pairs(140):
            if (a,b) not in best: best[(a,b)]=(float(np.hypot(*(XY[a]-XY[b])))+60,-1)
    K=np.array(list(best)); W=np.array([x[0] for x in best.values()]); I=[x[1] for x in best.values()]; idx={tuple(k):i for k,i in zip(K,I)}
    M=coo_matrix((W,(K[:,0],K[:,1])),shape=(n,n)).tocsr(); nc,lab=connected_components(M,directed=False)
    out=[]
    for c in range(nc):
        q=np.flatnonzero(lab==c)
        if len(q)<2: continue
        s=q[0]
        if between:
            f=lambda p:int(np.argmin(np.hypot((P[:,0]-p[0])*.78,P[:,1]-p[1])))
            s0,e=f(between[0]),f(between[1]); d,pr=dijkstra(M,directed=False,indices=s0,return_predecessors=True)
            if not np.isfinite(d[e]) : return []
        else:
          for _ in range(3):
            d,pr=dijkstra(M,directed=False,indices=s,return_predecessors=True); d2=np.where(lab==c,d,-1); e=int(np.argmax(d2)); 
            s0,s=s,e
        path=[];j=0.;u=e
        while u!=s0 and pr[u]>=0:
            p=pr[u]; k=idx[(min(u,p),max(u,p))]
            if k<0: j+=float(np.hypot(*(XY[u]-XY[p]))); path.append(np.array([P[u],P[p]]))
            else:
                a,b,L,g=E[k]; path.append(g if a==u else g[::-1])
            u=p
        if not path: continue
        L=np.vstack(path); L=L[np.r_[True,np.any(np.abs(np.diff(L,axis=0))>1e-7,axis=1)]]
        if between: return [dict(line=L,mi=length(L)/MI)]
        out.append(dict(line=L,mi=length(L)/MI,join=j/MI,total=sum(x[2] for x in E if lab[x[0]]==c)/MI))
    return sorted(out,key=lambda x:-x['mi'])
if __name__=='__main__':
    import multiprocessing as mp
    D=pickle.load(open('routes.pkl','rb')); S=Segs()
    def do(k):
        P,E=build(S,D[k]); 
        return k,(solve(P,E) if len(E) else [])
    net=sys.argv[1]; ks=[k for k in D if k[0]==net and k[1]]
    ks.sort(key=lambda k:-len(D[k]))
    with mp.get_context('fork').Pool(4) as p: R=dict(p.imap_unordered(do,ks,chunksize=1))
    pickle.dump(R,open(f'chains_{net.replace(":","_")}.pkl','wb'))
    for k in sorted(R,key=lambda k:(len(k[1]),k[1])):
        print(k[1],' ; '.join(f"{c['mi']:.1f}({c['join']:.1f}) {c['line'][0].round(1).tolist()}-{c['line'][-1].round(1).tolist()} t{c['total']:.0f}" for c in R[k] if c['mi']>.8))
