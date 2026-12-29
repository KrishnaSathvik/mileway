# Makes the start and end town of every road agree with where its line really starts and ends.
import json,math,collections
D='../mileway/Mileway/Resources/Data/'
exec(open('cities.py').read().split("# id, name, state")[0])
ALL=json.load(open(D+'towns.json')); TT=collections.defaultdict(list)
for t in ALL: TT[t[0],t[1]].append((t[3],t[4]))
def mi(a,b): return math.hypot((a[0]-b[0])*math.cos(math.radians(a[1])),a[1]-b[1])*69
def dist(n,e):
    q=TT.get(tuple(n)); return min(mi(e,x) for x in q) if q else None
def near(e,st):
    q=[(math.log10(max(t[2],100))-mi(e,(t[3],t[4]))/6,t) for t in ALL if abs(t[4]-e[1])<.3 and abs(t[3]-e[0])<.4]
    q=[x for x in q if mi(e,(x[1][3],x[1][4]))<14 and x[1][1] in st] 
    return max(q)[1][:2] if q else None
J=json.load(open(D+'roads.json')); n=0
for r in J:
    if r['dir']=='loop' or not r.get('a') or not r.get('b') : continue
    c,p=curve(r['id']); a,b=r['a'],r['b']; old=(a,b)
    f=[dist(a,p[0]),dist(b,p[-1])]; g=[dist(b,p[0]),dist(a,p[-1])]
    if any(x is not None and x>25 for x in f) and any(x is not None and x<16 for x in g) and not any(x is not None and x>25 for x in g): a,b=b,a
    for k in(0,1):
        e=p[0] if k==0 else p[-1]; v=(a,b)[k]; d=dist(v,e)
        if d is not None and d>16:
            w=near(e,r['states'])
            if w:
                if k==0:a=list(w)
                else:b=list(w)
    if r['id']=='I-505': b=['Dunnigan','CA']
    if r['id']=='CA-70': a=['Sacramento','CA']
    if r['id']=='I-H1': a,b=['Honolulu','HI'],['Kapolei','HI']
    if r['id']=='US-89': a=['Flagstaff','AZ']
    if r['id']=='US-191': a=['Douglas','AZ']
    if (a,b)!=old: n+=1; print(r['id'],old,'->',a,b); r['a'],r['b']=a,b
print(n)
json.dump(J,open(D+'roads.json','w'),ensure_ascii=False,separators=(',',':'))
