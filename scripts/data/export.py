"""Writes the road data that ships inside the app."""
import pickle,json,re,os,struct,numpy as np,collections,shapely,shutil
import roads3 as R3; from roads3 import slug,cum; from geo import NAME; import lists
from chain import G,MI
OUT='../mileway/Mileway/Resources/Data'; os.makedirs(OUT+'/roads',exist_ok=True)
A=pickle.load(open('roads2.pkl','rb')); Q={q['ix']:q for q in pickle.load(open('roads3.pkl','rb'))}; J,SH,TO=pickle.load(open('joins.pkl','rb')); TW=pickle.load(open('towns.pkl','rb'))
n=len(A); base=[slug(r) for r in A]; TWO={}; cnt=collections.Counter(base)
# a road that only repeats another one under a second name is left out
def share(i,j): return sum(b-a for k,a,b in SH.get(i,[]) if k==j)
drop={i for i in range(n) if A[i]['net']=='US:TX:Toll' and A[i]['ref'] in('375','288','249') or A[i].get('kind')=='state' and Q[i]['mi']<6}
DEDUP={'FL-528','NC-540','TX-99'}
ID={}
seen={}
for i in range(n):
    b=base[i]
    if i in drop: continue
    if cnt[b]>1:
        s=Q[i]['st'][0][0] if A[i]['net']!='US:US' or A[i]['ref']!='2' else ('W' if Q[i]['mi']>1000 else 'E')
        if A[i]['net']=='US:I' and A[i]['ref'] in('495',): s=Q[i]['st'][0][0]
        b=f'{b}-{s}'
        if b in seen: b+='2'
    if b in ('TX-99-TX2','FL-528-FL2','FL-826-FL2'): continue
    if b in('TX-99-TX','FL-528-FL','FL-826-FL','TX-249-TX','TX-288-TX'): b=b[:-3]
    if b in seen:
        if Q[seen[b]]['mi']>=Q[i]['mi']: continue
        del ID[seen[b]]
    seen[b]=i; ID[i]=b
print(len(ID),'roads',[b for b in seen if b.endswith('2') and cnt[b[:-1]]==0 and '-' in b[3:]][:20])
def kind(i):
    r=A[i]
    if r['net']=='US:I': return 'main' if r['ref'] in('H1','H2','H3') or (r['ref'][:2].isdigit() or len(r['ref'])==1) and len(re.sub(r'\D','',r['ref']))<3 and r['ref']!='H201' else 'city'
    if r['net']=='US:US': return 'us'
    return r['kind']
def title(i):
    r=A[i]; f=r['ref']
    if r['net']=='US:I': return 'Interstate '+(f'H-{f[1:]}' if f[0]=='H' else f)
    if r['net']=='US:US': return 'US Highway '+f
    if r['net']=='named': return r['title']
    p=r['net'].split(':'); s=p[1]
    if ID[i]=='CO-470': return 'C-470'
    w={'Loop':'Loop ','Spur':'Spur '}.get(p[2] if len(p)>2 else '',''); return f'{NAME[s]} {w}{f}'
def short(i):
    r=A[i]; f=r['ref']
    if r['net']=='US:I': return f'H-{f[1:]}' if f[0]=='H' else 'I-'+f
    if r['net']=='US:US': return 'US '+f
    if r['net']=='named': return {'pch':'CA 1','route-66':'Route 66'}.get(r['id'],r['title'])
    if ID[i]=='CO-470': return 'C-470'
    p=r['net'].split(':'); return f"{p[1]} {'Loop ' if 'Loop' in p else 'Spur ' if 'Spur' in p else ''}{f}"
def sign(i):
    r=A[i]; f=r['ref']
    if r['net']=='US:I': return ['i',f'H{f[1:]}' if f[0]=='H' else f]
    if r['net']=='US:US': return ['us',f]
    if r['net']=='named':
        return {'route-66':['hist','66'],'pch':['CA','1'],'hana':['HI','360'],'ak1':['AK','1'],'parks':['AK','3'],'dalton':['AK','11'],'nw-parkway':['name','NW']}.get(r['id'],['name',f])
    return [r['net'].split(':')[1],f]
def city_label(i):
    q=Q[i]; t=[x for x in q['towns']]; 
    if not t: return None
    # the best known place the road serves, wherever its middle is
    c=max(t,key=lambda x:x[3]/(1+x[7])); return [c[0],c[1]]
XY=np.array([[t[3]*.78,t[4]] for t in TW]); from scipy.spatial import cKDTree; TT=cKDTree(XY)
def endname(p):
    ii=TT.query_ball_point([p[0]*.78,p[1]],.16) or TT.query_ball_point([p[0]*.78,p[1]],.5); best=None
    for k in ii:
        d=np.hypot((TW[k][3]-p[0])*.78,TW[k][4]-p[1])*69; s=(TW[k][2]+200)**.5/(d+1.2)**1.3
        if best is None or s>best[0]: best=(s,TW[k])
    return [best[1][0],best[1][1]] if best else None
def parse(s):
    m=re.findall(r"([A-ZŌʻ][\w.'’ʻ\- ]*?(?: [A-Z][\w.'’\-]*)*), ([A-Z]{2})\b",s); 
    if not m or m[-1][1] not in NAME: return None
    t=re.split(r'\b(?:in|at|near|of) ',m[-1][0])[-1].strip(); return [t,m[-1][1]] if t and not re.search(r'\d|line|border|Avenue|Airport',t) else None
PLACE={'I-238':['San Leandro','CA'],'NJ-3':['Clifton','NJ'],'RI-24':['Portsmouth','RI'],'NY-440':['Staten Island','NY'],'NJ-55':['Vineland','NJ']}
FIX={'sun-road':(None,['St. Mary','MT']),'beartooth':(['Cooke City','MT'],None),'US-3':(None,['Pittsburg','NH']),'nj-turnpike':(['Pennsville','NJ'],None),'merritt':(['Greenwich','CT'],None),'I-26':(['Kingsport','TN'],None),'penn-turnpike':(['Ohio line','PA'],None),'penn-turnpike':None or (['New Beaver','PA'],['Bristol','PA']),'ny-thruway':(['Ripley','NY'],['New York','NY']),'I-20':(['Kent','TX'],None),'I-69':(None,None),'I-24':(['Marion','IL'],None),'US-20':(['Newport','OR'],None),'US-64':(None,['Nags Head','NC']),'US-158':(None,['Nags Head','NC']),'I-81':(None,['Fishers Landing','NY'])}
def ends(i):
    r=A[i]; e=r['ent']; p=r['parts']; a,b=p[0][0],p[-1][-1]
    x=parse(e['a']) if e.get('a') else None; y=parse(e['b']) if e.get('b') else None
    if r['net']=='US:I' and kind(i)=='city' and not r['loop']:
        # the list's first end is not always the end the line starts from
        na,nb=endname(a),endname(b); return na or x,nb or y
    f=FIX.get(ID[i],(None,None)); return f[0] or x or endname(a),f[1] or y or endname(b)
def enc(l,pr=1e5):
    o=bytearray(); v=np.round(l*pr).astype(np.int64); d=np.diff(np.vstack([[0,0],v]),axis=0)
    for a in d.reshape(-1):
        u=int((a<<1)^(a>>63))
        while u>127: o.append(u&127|128); u>>=7
        o.append(u)
    return bytes(o),len(l)
def thumb(l,tol):
    s=shapely.linestrings(l).simplify(tol); return shapely.get_coordinates(s)
shutil.rmtree(OUT+'/roads',ignore_errors=True); os.makedirs(OUT+'/roads'); blob=bytearray(); index=[]; nv=0
def fam(i):
    r=A[i]
    if r['net']!='US:I' or kind(i)!='city' or r['ref']=='H201': return None
    k=str(int(re.sub(r'\D','',r['ref']))%100); c=[j for j in ID if A[j]['net']=='US:I' and A[j]['ref']==k]
    if ID[i].startswith('I-238'): k='80'; c=[j for j in ID if ID[j]=='I-80']
    if not c: return None
    m=A[i]['parts'][0][0]; return min(c,key=lambda j:min(np.min(np.hypot((l[:,0]-m[0])*.78,l[:,1]-m[1])) for l in A[j]['parts']))
FAM={i:fam(i) for i in ID}
def tidy(t): return [re.sub(r';.*','',t[0]).replace('Saint ','St. ').replace('East St. Louis','East St. Louis'),t[1]] if t else t
def clean(w): return re.sub(r'[_]',' ',w).strip()
order=sorted(ID,key=lambda i:({'main':0,'city':1,'us':2,'state':3,'toll':4,'scenic':5,'historic':6}[kind(i)],int((re.findall(r'\d+',str(A[i]['ref'])) or [999])[0]),ID[i]))
for i in order:
    r=A[i]; q=Q[i]; off=len(blob); npart=[]
    for l in r['parts']:
        s=shapely.get_coordinates(shapely.linestrings(l).simplify(.00007)); b,c=enc(s); blob+=b; npart.append(c); nv+=c
    a,b=map(tidy,ends(i)); big=[t for t in q['towns'] if t[6]==1]; meets={j for j,_ in J.get(i,[])}|{j for j,_,_ in SH.get(i,[])}; meets&=set(ID)
    cross=len({j for j in meets if kind(j) in('main','city','us')})
    toll=[[round(x,1),round(y,1)] for x,y in TO.get(i,[]) if ID[i] not in('I-10','I-25')]; toll=[] if kind(i)=='city' and sum(y-x for x,y in toll)<2.5 else toll
    allp=np.vstack(r['parts']); tol=max(np.ptp(allp,axis=0).max()/260,.002)
    th=[enc(thumb(l,tol),1e4) for l in r['parts']]
    import base64
    sts=[]; [sts.append(s[0]) for s in q['st'] if s[0] not in sts]
    e=r['ent']; yr=int(str(e['year'])[:4]) if e.get('year') else None
    rec=dict(id=ID[i],kind=kind(i),n=str(r['ref']),title=title(i),short=short(i),sign=sign(i),a=a,b=b,mi=q['mi'],src=q['src'],states=sts,dir='loop' if r['loop'] else r['mode'],hi=q['hi'],lo=q['lo'],big=len(big),exits=len(q['exits']),meets=cross,year=yr,toll=round(sum(y-x for x,y in toll),1),gaps=len(r.get('gaps') or []),box=[round(float(v),3) for v in (*allp.min(0),*allp.max(0))],line=[off,len(blob)-off,npart],thumb=[[base64.b64encode(x).decode(),c] for x,c in th])
    if kind(i) in('city','state') : rec['place']=tidy(PLACE.get(ID[i]) or city_label(i))
    if r['loop'] and e.get('ring'): rec['place']=[e['ring'][1].split(',')[0],{'Kansas City':'MO','Cincinnati':'OH','Washington, D.C.':'DC'}.get(e['ring'][1],e['ring'][0].split()[0])]
    if FAM[i] is not None: rec['parent']=ID[FAM[i]]
    index.append(rec)
    prof=q['prof']; 
    ex=[[x[0],x[1],[clean(w) for w in x[2]],x[3]] for x in q['exits'] if len(x[0])<=8 and re.match(r'^[\dA-Z]',x[0])]
    shr=[[ID[j],a_,b_] for j,a_,b_ in SH.get(i,[]) if j in ID]; jo=[[ID[j],m] for j,m in sorted(J.get(i,[]),key=lambda z:z[1]) if j in ID]
    det=dict(states=q['st'],towns=[[tidy([t[0],1])[0],t[1],t[2],t[3],t[4],t[5],t[6]] for t in q['towns']],exits=ex,meets=jo,shares=shr,sights=q['sights'],prof=prof,parts=q['pm'],toll=toll,names=[x for x in q['names']][:6],gaps=r.get('gaps') or [],kids=[ID[j] for j in ID if FAM[j]==i])
    json.dump(det,open(f'{OUT}/roads/{ID[i]}.json','w'),separators=(',',':'),ensure_ascii=False,default=float)
open(OUT+'/lines.bin','wb').write(blob); json.dump(index,open(OUT+'/roads.json','w'),separators=(',',':'),ensure_ascii=False,default=float)
pickle.dump((ID,order,FAM),open('ids.pkl','wb'))
print('vertices',nv,'lines',len(blob)/1e6,'index',os.path.getsize(OUT+'/roads.json')/1e6)
os.system(f'du -sh {OUT}/roads'); 
