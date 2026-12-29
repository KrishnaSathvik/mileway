"""Tools to change the lines, miles and ends of roads that already ship: cut, scale, turn, draw again, remove, save."""
import json,zlib,base64,pickle,numpy as np,sys
from turnlib import dec,enc
D='/home/user/mileway/Mileway/Resources/Data/'
J=lambda n:json.load(open(D+n))
R=J('roads.json'); L=open(D+'lines.bin','rb').read(); N=J('network.json'); C=J('cities.json')
B={r['id']:r for r in R}; pos={k:n for n,(k,_) in enumerate(N)}; det={i:json.load(open(f'detail_json/{i}.json')) for i in B}
def parts(r):
    off,n,c=r['line']; b=L[off:off+n]; k=0; o=[]
    for x in c: p,u=dec(b[k:],x); k+=u; o.append(p)
    return o
P={r['id']:parts(r) for r in R}
from chain import G,MI
def cum(p): a=np.array(p)/1e5; return np.r_[0,np.cumsum(G.inv(a[:-1,0],a[:-1,1],a[1:,0],a[1:,1])[2])]/MI
def remile(i,f,keep=lambda m:True):
    """Changes every mile of a road by f, and drops what lies outside."""
    d=det[i]; r=B[i]; q=lambda x:round(max(f(x),0),2)
    def two(v,j):
        o=[]
        for s in v:
            a,b=sorted((f(s[j]),f(s[j+1])))
            a,b=max(a,0),min(b,r['mi'])
            if b-a>.05: o.append(s[:j]+[round(a,2),round(b,2)]+s[j+2:])
        return sorted(o,key=lambda s:s[j])
    for k,j in(('states',1),('shares',1),('toll',0)): d[k]=two(d[k],j)
    for k,j in(('towns',2),('exits',1),('meets',1),('sights',2)): d[k]=sorted([s[:j]+[round(min(max(f(s[j]),0),r['mi']),1)]+s[j+1:] for s in d[k] if keep(s[j])],key=lambda s:s[j])
    if i in pos:
        n=pos[i]; N[n][1]=sorted([[a,round(max(f(b),0),1),c] for a,b,c in N[n][1] if keep(b)],key=lambda s:s[1])
        for k,(z,row) in enumerate(N):
            if k!=n: row[:]=[[a,b,round(max(f(c),0),1)] if a==n else [a,b,c] for a,b,c in row if a!=n or keep(c)]
    for c in C:
        for s in c['steps']:
            if s['road']==i: s['from'],s['to']=sorted((round(min(max(f(s['from']),0),r['mi']),1),round(min(max(f(s['to']),0),r['mi']),1)))
def cut(i,m):
    """Keeps only the first m miles."""
    d=det[i]; r=B[i]; o=[];pm=[0.]; n=0
    for p,a,z in zip(P[i],d['parts'][:-1],d['parts'][1:]):
        if a>=m-.01: break
        c=cum(p); c=a+c/c[-1]*(z-a); e=min(z,m); q=[x for x,y in zip(p,c) if y<e]; v=np.array(p); q.append((int(np.interp(e,c,v[:,0])),int(np.interp(e,c,v[:,1])))); o.append(q); pm.append(e)
    k=max(2,int(len(d['prof'])*m/r['mi'])); d['prof']=d['prof'][:k]; r['mi']=round(m,1); P[i]=o; d['parts']=[round(x,2) for x in pm]; d['gaps']=[]; r['gaps']=0; remile(i,lambda x:x,lambda x:x<=m+.05)
def scale(i,m):
    r=B[i]; k=m/r['mi']; r['mi']=round(m,1) if m>=1 else round(m,2); det[i]['parts']=[round(x*k,2) for x in det[i]['parts']]; remile(i,lambda x:x*k)
def turn(i,way):
    r=B[i]; r['dir']=way
    if way=='loop': return
    a,z=P[i][0][0],P[i][-1][-1]
    if (z[1]<a[1] if way=='ns' else z[0]<a[0]):
        m=r['mi']; P[i]=[p[::-1] for p in P[i]][::-1]; det[i]['parts']=[round(m-x,2) for x in det[i]['parts']][::-1]; det[i]['prof'].reverse(); r['states'].reverse(); r['a'],r['b']=r['b'],r['a']; remile(i,lambda x:m-x); TURNED.add(i)
TURNED=set()
def rev(i):
    r=B[i]; m=r['mi']; P[i]=[p[::-1] for p in P[i]][::-1]; det[i]['parts']=[round(m-x,2) for x in det[i]['parts']][::-1]; det[i]['prof'].reverse(); r['states'].reverse(); r['a'],r['b']=r['b'],r['a']; remile(i,lambda x:m-x); TURNED.add(i)
def drop_start(i,m): rev(i); cut(i,B[i]['mi']-m); rev(i)
CHANGED=set()
import shapely,re
import roads3 as R3
R3.init(); ID,_,_=pickle.load(open('ids.pkl','rb')); IX={v:k for k,v in ID.items()}
def redraw(i,ls,mi=0):
    k=IX[i]; R3.A[k]['parts']=ls; R3.A[k]['ent']=dict(R3.A[k]['ent'],mi=mi); q=R3.work(k); r=B[i]; d=det[i]; P[i]=[[(int(round(x*1e5)),int(round(y*1e5))) for x,y in shapely.get_coordinates(shapely.linestrings(l).simplify(.00007))] for l in ls]; CHANGED.add(i)
    import re
    r['mi']=q['mi']; r['gaps']=len(ls)-1; d['gaps']=[]; d['states']=q['st']; d['towns']=[[re.sub(r';.*','',t[0]).replace('Saint ','St. '),*t[1:7]] for t in q['towns']]; d['exits']=[[x[0],x[1],[w.replace('_',' ').strip() for w in x[2]],x[3]] for x in q['exits'] if len(x[0])<=8 and re.match(r'^[\dA-Z]',x[0])]; d['sights']=q['sights']; d['prof']=q['prof']; d['parts']=q['pm']; r['exits']=len(d['exits']); r['big']=sum(t[6]==1 for t in d['towns']); r['src']=q['src']
    # where it meets the others
    c=np.concatenate([a+cum(p)/cum(p)[-1]*(z-a) for p,a,z in zip(P[i],d['parts'][:-1],d['parts'][1:])]); me=np.vstack([np.array(p) for p in P[i]])/1e5; s=np.arange(0,r['mi'],.05); mx=np.interp(s,c,me[:,0])*np.cos(np.radians(39)); my=np.interp(s,c,me[:,1]); from scipy.spatial import cKDTree
    t=cKDTree(np.c_[mx,my]); meets=[];shares=[]; row=[]; back=__import__('collections').defaultdict(lambda:([],[]))
    for o in R:
        if o['id']==i or o['box'][0]>r['box'][2]+.3 or o['box'][2]<r['box'][0]-.3 or o['box'][1]>r['box'][3]+.3 or o['box'][3]<r['box'][1]-.3: continue
        for p,a,z in zip(P[o['id']],det[o['id']]['parts'][:-1],det[o['id']]['parts'][1:]):
            e=cum(p); e=a+e/(e[-1] or 1)*(z-a); u=np.arange(a,z,.05); v=np.array(p)/1e5; ox=np.interp(u,e,v[:,0])*np.cos(np.radians(39)); oy=np.interp(u,e,v[:,1])
            if not len(u): continue
            dd,ii=t.query(np.c_[ox,oy]); m=np.flatnonzero(dd*69<.12)
            if not len(m): continue
            for g in np.split(m,np.flatnonzero(np.diff(u[m])>1.2)+1):
                a_,b_=sorted((s[ii[g[0]]],s[ii[g[-1]]]))
                if u[g[-1]]-u[g[0]]>1.4 and b_-a_>1.4: shares.append([o['id'],round(float(a_),1),round(float(b_),1)]); back[o['id']][1].append([i,round(float(u[g[0]]),2),round(float(u[g[-1]]),2)]); row+=[[o['id'],a_,u[g[0]] if abs(s[ii[g[0]]]-a_)<.1 else u[g[-1]]],[o['id'],b_,u[g[-1]] if abs(s[ii[g[-1]]]-b_)<.1 else u[g[0]]]]
                else: h=g[np.argmin(dd[g])]; meets.append([o['id'],round(float(s[ii[h]]),1)]); back[o['id']][0].append([i,round(float(u[h]),1)]); row.append([o['id'],s[ii[h]],u[h]])
    d['meets']=sorted(meets,key=lambda x:x[1]); d['shares']=shares; r['meets']=len({x[0] for x in meets+shares if B[x[0]]['kind'] in('main','city','us')})
    for o in B:
        if o==i: continue
        x=det[o]; m,h=back.get(o,([],[])); had=any(y[0]==i for y in x['meets']+x['shares'])
        if m or h or had: x['meets']=sorted([y for y in x['meets'] if y[0]!=i]+m,key=lambda y:y[1]); x['shares']=sorted([y for y in x['shares'] if y[0]!=i]+h,key=lambda y:y[1])
    if i not in pos: return
    n=pos[i]; N[n][1]=sorted([[pos[a],round(float(b),1),round(float(c_),1)] for a,b,c_ in row if a in pos],key=lambda x:x[1])
    for k_,(z,w) in enumerate(N):
        if k_!=n: w[:]=sorted([x for x in w if x[0]!=n]+[[n,round(float(c_),1),round(float(b),1)] for a,b,c_ in row if pos.get(a)==k_],key=lambda x:x[1])
    print(i,r['mi'],d['exits'][:1],d['exits'][-1:],[x for x in d['meets'] if B[x[0]]['kind']!='state'],d['shares'])
def box(i): v=np.vstack([np.array(p) for p in P[i]])/1e5; B[i]['box']=[round(float(x),3) for x in (*v.min(0),*v.max(0))]
def remove(i):
    """Takes a road out of the app."""
    n=pos.pop(i,None); R.remove(B.pop(i)); P.pop(i); det.pop(i)
    if n is not None:
        N.pop(n)
        for k in pos:
            if pos[k]>n: pos[k]-=1
        for z,w in N: w[:]=[[a-(a>n),b,c] for a,b,c in w if a!=n]
    for d in det.values():
        for k in('meets','shares'): d[k]=[x for x in d[k] if x[0]!=i]
def save_all():
    nl=bytearray()
    def thumb(p,tol): return shapely.get_coordinates(shapely.linestrings(np.array(p)/1e5).simplify(tol))
    for r in R:
        i=r['id']; b=b''.join(enc(p) for p in P[i]); r['line']=[len(nl),len(b),[len(p) for p in P[i]]]; nl+=b
        if i in TURNED|CHANGED:
            box(i); tol=max(max(r['box'][2]-r['box'][0],r['box'][3]-r['box'][1])/260,.002)
            r['thumb']=[[base64.b64encode(enc([(int(round(x*1e4)),int(round(y*1e4))) for x,y in q])).decode(),len(q)] for q in (thumb(p,tol) for p in P[i])]
        r['exits']=len(det[i]['exits']); s=[]; [s.append(x[0]) for x in det[i]['states'] if x[0] not in s]; r['states']=s if set(s)<=set(r['states']) or i in CHANGED else r['states']
        json.dump(det[i],open(f'detail_json/{i}.json','w'),separators=(',',':'),ensure_ascii=False)
    S=lambda n,x:json.dump(x,open(D+n,'w'),separators=(',',':'),ensure_ascii=False)
    S('roads.json',R); S('network.json',N); S('cities.json',C); open(D+'lines.bin','wb').write(nl)
