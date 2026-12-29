"""Bridges stretches where a road shares its way with another and the map does not carry its own number."""
import pickle,json,numpy as np,time
from chain import *; from geo import state_of
from scipy.spatial import cKDTree
def graph(S,D):
    rows=set()
    for (n,f,m),v in D.items():
        if n in('US:I','US:US'): rows|={i for i,_ in v}
    cl=S.t['class'].to_numpy(zero_copy_only=False); num=np.zeros(len(cl),bool); num[list(rows)]=True
    ids={};P=[];U=[];V=[];W=[];K=[]
    g=S.t['geometry'].combine_chunks()
    use=np.flatnonzero(num|(cl=='motorway'))
    for i in use:
        a=shapely.get_coordinates(shapely.from_wkb(g[int(i)].as_py())); cs=sorted(S.c[int(i)].as_py(),key=lambda x:x['at'])
        cl_=np.r_[0,np.cumsum(np.hypot(np.diff(a[:,0])*np.cos(np.radians(a[0,1])),np.diff(a[:,1])))]; T=cl_[-1]
        n=[]
        for c in cs:
            k=c['connector_id']
            if k not in ids: ids[k]=len(P); P.append((np.interp(c['at'],cl_/T if T else cl_,a[:,0]),np.interp(c['at'],cl_/T if T else cl_,a[:,1])))
            n.append(ids[k])
        for x,y,u,v in zip(cs[:-1],cs[1:],n[:-1],n[1:]):
            L=(y['at']-x['at'])*T*111320
            if u!=v and L>0: U.append(u);V.append(v);W.append(L*(1 if num[i] else 1.3)); K.append((int(i),x['at'],y['at']))
    return np.array(P),np.array(U),np.array(V),np.array(W),K
if __name__=='__main__':
    t=time.time(); D=pickle.load(open('routes.pkl','rb')); S=Segs(); G_=graph(S,D); pickle.dump(G_,open('graph.pkl','wb')); print(len(G_[0]),len(G_[1]),round(time.time()-t))
