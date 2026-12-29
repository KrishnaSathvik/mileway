"""Puts the hand written city pages (citytext.txt) into the app, and works out which part of each road lies in the area."""
import json,math,numpy as np
from turnlib import dec
from chain import G,MI
D='/home/user/mileway/Mileway/Resources/Data/'; J=lambda n:json.load(open(D+n))
R={r['id']:r for r in J('roads.json')}; L=open(D+'lines.bin','rb').read(); C={c['id']:c for c in J('cities.json')}
AGAIN={'TX-249','MN-62','FL-528','TX-130','TX-45'} # drawn again since
def curve(i):
    r=R[i]; off,n,cnt=r['line']; b=L[off:off+n]; k=0; pm=json.load(open(f'detail_json/{i}.json'))['parts']; c=[];p=[]
    for j,x in enumerate(cnt):
        q,u=dec(b[k:],x); k+=u; l=np.array(q)/1e5; m=np.r_[0,np.cumsum(G.inv(l[:-1,0],l[:-1,1],l[1:,0],l[1:,1])[2])]/MI; c.append(pm[j]+m/(m[-1] or 1)*(pm[j+1]-pm[j])); p.append(l)
    c=np.concatenate(c); p=np.vstack(p); s=np.arange(c[0],c[-1]+.2,.2); return s,np.interp(s,c,p[:,0]),np.interp(s,c,p[:,1])
out=[]; cur=None; new=[]
for line in open('/home/user/mileway/scripts/data/citytext.txt'):
    line=line.strip()
    if not line or line[0]=='#': continue
    w=[x.strip() for x in line.split(' | ')]
    if w[0][0]=='@': cur=C[w[0][1:]]; cur['intro']=w[1]; old={s['road']:s for s in cur['steps']}; cur['steps']=[]; out.append(cur); continue
    i,role,text=w; r=R[i]; b=cur['box']; mi=r['mi']; text=text.replace('{}',f"{mi:.0f}" if mi>=10 or abs(mi-round(mi))<.15 else f"{mi:.1f}")
    if '{}' in w[2] and i=='I-579': text=w[2].replace('{}','2')
    if i in('I-265','I-695-MD') or r['dir']=='loop' : f,t=0,mi
    elif i in old and i not in AGAIN: f,t=old[i]['from'],old[i]['to']
    else:
        s,x,y=curve(i); g=.12*(b[2]-b[0]),.12*(b[3]-b[1]); k=np.flatnonzero((x>b[0]-g[0])&(x<b[2]+g[0])&(y>b[1]-g[1])&(y<b[3]+g[1]))
        if not len(k): print('NOT NEAR',cur['id'],i); continue
        runs=np.split(k,np.flatnonzero(np.diff(k)>40)+1); q=max(runs,key=len); f,t=s[q[0]],min(s[q[-1]],mi); new.append((cur['id'],i,round(float(f),1),round(float(t),1),mi))
    cur['steps'].append({'road':i,'from':round(float(f),1),'to':round(float(min(t,mi)),1),'role':role,'text':text})
assert len(out)==56,len(out)
json.dump(out,open(D+'cities.json','w'),separators=(',',':'),ensure_ascii=False); print(sum(len(c['steps']) for c in out),'steps',new)
