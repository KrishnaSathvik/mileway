"""Facts that were wrong when every road was compared with its own article, put right. Runs after shape.py and again.py."""
import json,pickle,re,zlib
D='/home/user/mileway/Mileway/Resources/Data/'; X=json.load(open('/home/user/mileway/scripts/data/checked.json')); M=json.load(open('/home/user/mileway/scripts/data/checked-main.json')) if __import__('os').path.exists('/home/user/mileway/scripts/data/checked-main.json') else {}
AG=pickle.load(open('again.pkl','rb')); TURNED=json.load(open('turned.json')); R=json.load(open(D+'roads.json')); B={r['id']:r for r in R}
# Heights that a sign, a survey or the road's own article states
H={'I-70':11158,'US-50':11312,'US-34':12183,'trail-ridge':12183,'I-90':6329,'I-91':1856,'I-26':3760,'blue-ridge':6053,'sun-road':6646,'beartooth':10947,'dalton':4739,'US-395':8134,
   'penn-turnpike':2603,'I-76-OH':2603,'US-40':11307,'US-6':11990,'I-82':2672,'skyline':3680,'mass-pike':1724,'kancamagus':2855,'I-86-PA':2110,'I-77':3252,'US-285':10051,'US-212':10974,'US-550':11018,'US-67':5428}
END={'I-516':(['Garden City','GA'],['Savannah','GA']),'I-890':(['Rotterdam','NY'],['Guilderland','NY']),'MD-295':(['Odenton','MD'],None),'I-2':(['Palmview','TX'],None),'I-69C':(None,['Edinburg','TX']),'nj-turnpike':(None,['Fort Lee','NJ']),'hana':(None,['Kahului','HI']),'mass-pike':(['West Stockbridge','MA'],None),'maine-turnpike':(['Kittery','ME'],None),'US-41':(['Miami','FL'],None)}
STATE={'penn-turnpike':['PA'],'indiana-toll':['IN'],'I-11':['NV']}
TOLL={'I-293':0,'I-287':0,'I-35':126.9,'I-66':10,'US-3':0,'US-12':0,'US-20':0,'US-441':0,'US-59':0,'US-77':0,'US-92':0,'US-281':0,'US-85':0,'US-87':0,'US-90':0,'US-19':0,'US-9':0,'US-24':0,'US-40':0,'US-183':0,'I-490-IL':1.5,'I-169-TX':2.5,'I-185-SC':14}
GAPS={'US-11':0,'US-70':0,'US-281':0,'US-285':0,'US-460':0,'US-2-W':0,'US-85':0,'I-86-PA':1,'I-69C':0,'US-12':0,'US-191':1,'I-265':0}
OLD=re.compile(r'(Road|Street|Avenue|Drive|Lane|Boulevard|Way|Pike|Terrace|Court)$')
def names(r,L):
    o={}
    for n,m in L:
        n=re.sub(r'\bExpy\b','Expressway',n); n=re.sub(r'\bHwy\b','Highway',n); n=re.sub(r'\bFwy\b','Freeway',n); n=re.sub(r'\bPkwy\b','Parkway',n); n=re.sub(r'\bTpke\b','Turnpike',n); n=re.sub(r'(?<!War )\b([A-Z]) (?=[A-Z])',r'\1. ',n)
        if n in('Truman','William Flynn Highway') or 'Jefferson Davis' in n or n==r['title'] or n==r['short'] or re.search(r'^(Hwy|SR|Old|To )',n): continue
        if OLD.search(n) and m<(25 if r['mi']>120 else r['mi']*.3): continue
        k=re.sub(r'[^a-z0-9]','',n.lower()); k=k.replace('presidential',''); v=o.get(k); o[k]=(v[0] if v else n,(v[1] if v else 0)+m)
    return [[n,min(m,round(r['mi'])) if r['mi']>=1 else m] for n,m in sorted(o.values(),key=lambda x:-x[1])[:6]]
URLS=json.load(open('/home/user/mileway/scripts/data/urls.json'))
big=0
for r in R:
    i=r['id']; f=f'detail_json/{i}.json'; d=json.load(open(f)); n,prof,hi,lo=AG[i]
    if abs(hi[0]-r['hi'][0])>60 and not r.get('signed'): big+=1
    d['names']=names(r,n); d['prof']=prof; r['hi']=hi; r['lo']=lo; r.pop('signed',None)
    if i in H: r['hi'][0]=H[i]; r['signed']=1
    if i in STATE: r['states']=STATE[i]
    x=X.get(i)
    if x and r['dir']!='loop': a,b=x['a'],x['b']; r['a'],r['b']=(b,a) if i in TURNED else (a,b)
    if i in END: r['a'],r['b']=END[i][0] or r['a'],END[i][1] or r['b']
    if r['kind']!='state': r.pop('pay',None)
    r.pop('opened',None)
    if x:
        r['year']=x['year']; 
        if x['year'] and x['means']=='opened': r['opened']=1
        if x['toll']=='bridge or tunnel': r['pay']='bridge'
        elif x['toll']=='fast lanes only': r['pay']='lanes'
        elif x['toll']=='part' and not r['toll']: r['pay']='part'
    m=M.get(i)
    if m:
        if 'year' in m: r['year']=m['year']
        if m.get('opened'): r['opened']=1
        if m.get('pay'): r['pay']=m['pay']
        for k in('a','b'):
            if m.get(k): r[k]=m[k]
        if 'gaps' in m: r['gaps']=m['gaps']
    if i=='US-163': r['year']=1970
    if i=='US-301': d['toll']=[[a,b] for q,a,b in d['states'] if q=='DE']; r['toll']=round(sum(b-a for a,b in d['toll']),1)
    if i in TOLL:
        r['toll']=TOLL[i]
        if not TOLL[i]: d['toll']=[]
        elif i in('I-490-IL','I-169-TX'): d['toll']=[[0,r['mi']]]
    if i in URLS: r['url']=URLS[i][30:]
    if i in GAPS: r['gaps']=GAPS[i]
    if r['kind'] in('city',) and r['dir']=='loop' and i=='I-695-MD': r['place']=['Baltimore','MD']
    json.dump(d,open(f,'w'),separators=(',',':'),ensure_ascii=False)
o=bytearray()
for r in R:
    c=zlib.compressobj(9,zlib.DEFLATED,-15); z=c.compress(open(f"detail_json/{r['id']}.json",'rb').read())+c.flush(); r['at']=[len(o),len(z)]; o+=z
open(D+'details.bin','wb').write(o); json.dump(R,open(D+'roads.json','w'),separators=(',',':'),ensure_ascii=False); print('heights changed by more than 60 feet:',big)
