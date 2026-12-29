"""Corrections to the line and the length of roads, after each three-digit Interstate was compared with its own article (checked.json).
Cuts roads that were drawn further than they are open or signed, replaces two rings, turns roads to the direction on their signs, and stretches the miles to the stated length."""
import json,zlib,base64,pickle,numpy as np,sys
from turnlib import dec,enc
D='/home/user/mileway/Mileway/Resources/Data/'
J=lambda n:json.load(open(D+n))
R=J('roads.json'); L=open(D+'lines.bin','rb').read(); N=J('network.json'); C=J('cities.json'); X=json.load(open('/home/user/mileway/scripts/data/checked.json'))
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
# Two rings, drawn from end to end again
import roads3 as R3
W=pickle.load(open('newlines.pkl','rb')); R3.init(); ID,_,_=pickle.load(open('ids.pkl','rb')); IX={v:k for k,v in ID.items()}
TREE=None
def redraw(i,l,mi):
    k=IX[i]; R3.A[k]['parts']=[l]; R3.A[k]['ent']=dict(R3.A[k]['ent'],mi=mi); q=R3.work(k); r=B[i]; d=det[i]; P[i]=[[(int(round(x*1e5)),int(round(y*1e5))) for x,y in __import__('shapely').get_coordinates(__import__('shapely').linestrings(l).simplify(.00007))]]
    import re
    r['mi']=q['mi']; r['gaps']=0; d['gaps']=[]; d['states']=q['st']; d['towns']=[[re.sub(r';.*','',t[0]).replace('Saint ','St. '),*t[1:7]] for t in q['towns']]; d['exits']=[[x[0],x[1],[w.replace('_',' ').strip() for w in x[2]],x[3]] for x in q['exits'] if len(x[0])<=8 and re.match(r'^[\dA-Z]',x[0])]; d['sights']=q['sights']; d['prof']=q['prof']; d['parts']=q['pm']; r['exits']=len(d['exits']); r['big']=sum(t[6]==1 for t in d['towns']); r['src']='official'
    # where it meets the others
    c=cum(P[i][0]); c=c/c[-1]*r['mi']; me=np.array(P[i][0])/1e5; s=np.arange(0,r['mi'],.05); mx=np.interp(s,c,me[:,0])*np.cos(np.radians(39)); my=np.interp(s,c,me[:,1]); from scipy.spatial import cKDTree
    t=cKDTree(np.c_[mx,my]); meets=[];shares=[]; row=[]
    for o in R:
        if o['id']==i or o['box'][0]>r['box'][2]+.3 or o['box'][2]<r['box'][0]-.3 or o['box'][1]>r['box'][3]+.3 or o['box'][3]<r['box'][1]-.3: continue
        for p,a,z in zip(P[o['id']],det[o['id']]['parts'][:-1],det[o['id']]['parts'][1:]):
            e=cum(p); e=a+e/(e[-1] or 1)*(z-a); u=np.arange(a,z,.05); v=np.array(p)/1e5; ox=np.interp(u,e,v[:,0])*np.cos(np.radians(39)); oy=np.interp(u,e,v[:,1])
            if not len(u): continue
            dd,ii=t.query(np.c_[ox,oy]); m=np.flatnonzero(dd*69<.12)
            if not len(m): continue
            for g in np.split(m,np.flatnonzero(np.diff(u[m])>1.2)+1):
                a_,b_=sorted((s[ii[g[0]]],s[ii[g[-1]]]))
                if u[g[-1]]-u[g[0]]>1.4 and b_-a_>1.4: shares.append([o['id'],round(float(a_),1),round(float(b_),1)]); row+=[[o['id'],a_,u[g[0]] if abs(s[ii[g[0]]]-a_)<.1 else u[g[-1]]],[o['id'],b_,u[g[-1]] if abs(s[ii[g[-1]]]-b_)<.1 else u[g[0]]]]
                else: h=g[np.argmin(dd[g])]; meets.append([o['id'],round(float(s[ii[h]]),1)]); row.append([o['id'],s[ii[h]],u[h]])
    d['meets']=sorted(meets,key=lambda x:x[1]); d['shares']=shares; r['meets']=len({x[0] for x in meets+shares if B[x[0]]['kind'] in('main','city','us')})
    n=pos[i]; N[n][1]=sorted([[pos[a],round(float(b),1),round(float(c_),1)] for a,b,c_ in row if a in pos],key=lambda x:x[1])
    for k_,(z,w) in enumerate(N):
        if k_!=n: w[:]=sorted([x for x in w if x[0]!=n]+[[n,round(float(c_),1),round(float(b),1)] for a,b,c_ in row if pos.get(a)==k_],key=lambda x:x[1])
    for c_ in C:
        for st in c_['steps']:
            if st['road']==i: st['from'],st['to']=0,r['mi']
    print(i,r['mi'],d['exits'][:1],d['exits'][-1:],[x for x in d['meets'] if B[x[0]]['kind']!='state'],d['shares'])
l=W['I-265']; k=int(np.argmin(np.hypot((l[:,0]+85.7018)*.78,l[:,1]-38.1148)+(np.arange(len(l))<len(l)*.6)*9)); redraw('I-265',l[:k+1],41.7); redraw('I-695-MD',W['I-695-MD'],49.6); B['I-695-MD']['dir']='loop'
def box(i): v=np.vstack([np.array(p) for p in P[i]])/1e5; B[i]['box']=[round(float(x),3) for x in (*v.min(0),*v.max(0))]
for i,m in {'I-490-IL':1.5,'I-169-TX':2.5,'I-69C':18.0,'I-69W':1.4}.items():
    m0=B[i]['mi']; cut(i,17.68 if i=='I-69C' else m); B[i]['src']='official'
    if i=='I-69C': scale(i,18.0)
MAIN={'I-97':17.6,'I-86-PA':254.0,'I-49':547.5,'I-42-NC':31.5,'I-87-NC':12.9,'kancamagus':34.5}
for i,m in MAIN.items(): scale(i,m); B[i]['src']='official'
log=[]
for i,x in X.items():
    r=B[i]; m=x['mi']
    if i in('I-240-OK','I-490-IL','I-169-TX','I-695-MD','I-265') or not m: continue
    if abs(m-r['mi'])>max(.04,.012*r['mi']): log.append((i,r['mi'],m)); scale(i,m); r['src']='official'
    if x['dir']!=r['dir'] and i not in('I-820','I-287'): turn(i,x['dir'])
print('lengths',len(log),log); print('turned',TURNED)
nl=bytearray()
import shapely
def thumb(p,tol): return shapely.get_coordinates(shapely.linestrings(np.array(p)/1e5).simplify(tol))
CH={'I-265','I-695-MD','I-490-IL','I-169-TX','I-69C','I-69W'}
for r in R:
    i=r['id']; b=b''.join(enc(p) for p in P[i]); r['line']=[len(nl),len(b),[len(p) for p in P[i]]]; nl+=b
    if i in TURNED|CH:
        box(i); tol=max(max(r['box'][2]-r['box'][0],r['box'][3]-r['box'][1])/260,.002)
        r['thumb']=[[base64.b64encode(enc([(int(round(x*1e4)),int(round(y*1e4))) for x,y in q])).decode(),len(q)] for q in (thumb(p,tol) for p in P[i])]
    r['exits']=len(det[i]['exits']); s=[]; [s.append(x[0]) for x in det[i]['states'] if x[0] not in s]; r['states']=s if set(s)<=set(r['states']) or i in CH else r['states']
    json.dump(det[i],open(f'detail_json/{i}.json','w'),separators=(',',':'),ensure_ascii=False)
S=lambda n,x:json.dump(x,open(D+n,'w'),separators=(',',':'),ensure_ascii=False)
S('roads.json',R); S('network.json',N); S('cities.json',C); open(D+'lines.bin','wb').write(nl)
json.dump(sorted(TURNED),open('turned.json','w'))
