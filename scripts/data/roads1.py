"""Joins the pieces of every numbered road into lines from end to end."""
import pickle,json,re,numpy as np,collections,multiprocessing as mp,sys
from chain import *; from geo import *; import lists
from primary import P as PRIM
def geolen(l): return length(l)/MI
def loop_solve(P,E,first):
    """Closes a ring: a second way back that keeps away from the first."""
    T=cKDTree(np.c_[first[:,0]*np.cos(np.radians(first[0,1])),first[:,1]]*111320)
    a,b=first[0],first[-1]; k=np.cos(np.radians(first[0,1]))
    keep=[]
    for u,v,L,c in E:
        m=c[len(c)//2]; xy=np.array([m[0]*k,m[1]])*111320
        d=T.query(xy)[0]; near=min(np.hypot(*(xy-np.array([q[0]*k,q[1]])*111320)) for q in(a,b))
        if d>260 or near<1500: keep.append((u,v,L,c))
    R=solve(P,keep,between=(a,b))
    if not R: print('  no second half'); return first
    l=R[0]['line']
    if np.hypot(*(l[0]-a))<np.hypot(*(l[0]-b)): l=l[::-1]
    return np.vstack([first,l])
def comps(net,ref,D,S,extra=()):
    rows=list(D.get((net,ref,None),[]))
    for x in extra: rows+=D.get((net,x,None),[])
    P,E=build(S,rows)
    if not E: return P,E,[]
    return P,E,[c for c in solve(P,E) if c['mi']>.8]
def orient(l,mode):
    dx=l[-1]-l[0]
    if mode=='ew': return l if dx[0]>0 else l[::-1]
    return l if dx[1]>0 else l[::-1]
def sts(e): return set(e['ring'][0].split()) if e.get('ring') else set(re.findall(r', ([A-Z]{2})\b',e['a']+' | '+e['b']))&set(NAME)
def make(job):
    net,ref,ents=job; extra=['35E'] if ref=='35' and net=='US:I' else []
    if net=='US:US' and ref+'W' in ('11W','19W','25W','31W','45W','49W'): extra=[ref+'W']
    if net=='US:US' and ref=='70': extra=['70N']
    P,E,C=comps(net,ref,D,S,extra); out=[]
    if ref=='35' and net=='US:I': pass
    num=int(re.search(r'\d+',ref)[0]); main=num<100 or net=='US:US'
    for c in C: c['st']=set(state_of(c['line'][[0,len(c['line'])//2,-1],0],c['line'][[0,len(c['line'])//2,-1],1])); c['used']=None
    if len(ents)==1 and not ents[0].get('ring'):
        for c in C:
            if c['st']&sts(ents[0]) or main: c['used']=0
    else:
        for c in C:
            best=[(-(len(c['st']&sts(e))),abs(c['mi']-e['mi'])/e['mi'],i) for i,e in enumerate(ents)]
            best=[b for b in best if b[0]<0]; 
            if best: c['used']=min(best,key=lambda b:b[1] if b[1]<.3 else b[1]+b[0])[2]
    for i,e in enumerate(ents):
        Q=[c for c in C if c['used']==i]
        if not Q: out.append(dict(net=net,ref=ref,ent=e,parts=[],fail='no line')); continue
        loop=False
        if e.get('ring'):
            l=loop_solve(P,E,Q[0]['line']); 
            if geolen(l)>Q[0]['mi']*1.3: Q=[dict(line=l,mi=geolen(l))]; loop=True
        if not main:
            Q=[q for q in Q if q['mi']>=Q[0]['mi']*.12 or q['mi']>3]
            # a second line beside the first is the other side of the road
            f=cKDTree(Q[0]['line']); Q=[Q[0]]+[q for q in Q[1:] if np.median(f.query(q['line'])[0])>.012]
        ext=np.ptp(np.vstack([q['line'] for q in Q]),axis=0); mode=('ew' if num%2==0 else 'ns') if main else ('ew' if ext[0]*.78>ext[1] else 'ns')
        ls=[orient(q['line'],mode) for q in Q]; ls.sort(key=lambda l:l[:,0 if mode=='ew' else 1].mean())
        out.append(dict(net=net,ref=ref,ent=e,parts=ls,mode=mode,loop=loop,mi=sum(map(geolen,ls))))
    left=[(round(c['mi'],1),sorted(c['st'])) for c in C if c['used'] is None]
    return out,left
def jobs():
    J=collections.defaultdict(list)
    for n,p in PRIM.items(): J[('US:I',re.sub('[a-z]','',n))].append(dict(p,main=True))
    for a in lists.aux()+lists.SUF: J[('US:I',a['n'])].append(a)
    for u in json.load(open('uslist.json')): J[('US:US',u['n'])].append(u)
    for r in '11E 11W 19E 19W 25E 25W 31E 31W 45E 45W 49E 49W 70N 70S 9W'.split(): J[('US:US',r)].append(dict(n=r,mi=0.01,a='',b='',year=None,note=''))
    return [(k[0],k[1],v) for k,v in J.items()]
if __name__=='__main__':
    D=pickle.load(open('routes.pkl','rb')); S=Segs(); J=jobs(); J.sort(key=lambda j:-len(D.get((j[0],j[1],None),[])))
    with mp.get_context('fork').Pool(4) as p: R=p.map(make,J,chunksize=1)
    A=[r for o,l in R for r in o]; pickle.dump(A,open('roads1.pkl','wb')); print(len(A))
    for (o,l),j in zip(R,J):
        if l and j[0]=='US:I': print('unclaimed',j[1],l)
    for r in A:
        if not r['parts']: print('MISSING',r['net'],r['ref'],r['ent']); continue
        e=r['ent']['mi']; d=r['mi']-e
        if abs(d)/e>.02 and abs(d)>.6 and e>1: print(r['ref'],r['net'],'official',e,'measured',round(r['mi'],1),[round(geolen(l),1) for l in r['parts']],'loop' if r['loop'] else '',r['ent']['a'][:40],'|',r['ent']['b'][:40])
