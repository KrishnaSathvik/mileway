"""Where roads join each other, for finding the way between two cities; the towns people can search; and checks."""
import pickle,json,numpy as np,re
D='../mileway/Mileway/Resources/Data'
I=json.load(open(D+'/roads.json')); A=pickle.load(open('roads2.pkl','rb')); Q={q['ix']:q for q in pickle.load(open('roads3.pkl','rb'))}; J,SH,TO=pickle.load(open('joins.pkl','rb')); ID,order,FAM=pickle.load(open('ids.pkl','rb'))
from roads3 import cum
def curve(i):
    c=[];p=[]
    for l,a,b in zip(A[i]['parts'],Q[i]['pm'][:-1],Q[i]['pm'][1:]):
        k=cum(l); c.append(a+k/k[-1]*(b-a)); p.append(l)
    return np.concatenate(c),np.vstack(p)
C={i:curve(i) for i in ID}
def at(i,m): c,p=C[i]; return np.interp(m,c,p[:,0]),np.interp(m,c,p[:,1])
def near(i,x,y): c,p=C[i]; d=np.hypot((p[:,0]-x)*.78,p[:,1]-y); k=d.argmin(); return c[k],d[k]*69
K=[i for i in order if I and next(1 for _ in [0]) and True]; kind={r['id']:r['kind'] for r in I}; K=[i for i in order if ID.get(i) and kind[ID[i]] in('main','city','us','toll','state')]
pos={i:n for n,i in enumerate(K)}; net=[]; bad=0
for i in K:
    row=set()
    L=[(j,m) for j,m in J.get(i,[])]+[(j,m) for j,a,b in SH.get(i,[]) for m in(a,b)]
    for j,m in L:
        if j not in pos: continue
        x,y=at(i,m); o,d=near(j,x,y)
        if d>2: bad+=1; continue
        row.add((pos[j],round(float(m),1),round(float(o),1)))
    net.append([ID[i],[list(r) for r in sorted(row,key=lambda r:r[1])]])
json.dump(net,open(D+'/network.json','w'),separators=(',',':')); print('roads',len(net),'joins',sum(len(r[1]) for r in net),'too far',bad)
T=pickle.load(open('towns.pkl','rb')); seen={}
for t in sorted(T,key=lambda t:-t[2]):
    n=re.sub(r';.*','',t[0]).replace('Saint ','St. '); k=(re.sub(r"[‘’'ʻ]",'',n),t[1])
    if t[2]>=300 and k not in seen: seen[k]=[n,t[1],t[2],round(t[3],4),round(t[4],4)]
W=list(seen.values()); json.dump(W,open(D+'/towns.json','w'),separators=(',',':'),ensure_ascii=False); import os
print(len(W),os.path.getsize(D+'/towns.json')/1e6,os.path.getsize(D+'/network.json')/1e6, W[:12])
print([r['id'] for r in I if '495' in r['id'] or '695' in r['id'] or '635' in r['id']])
