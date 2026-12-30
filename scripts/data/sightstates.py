"""Says which state a park, bridge or pass is really in (a road can pass a park across the state line), and tidies the other names of roads. Needs parkst.pkl from parkst.py."""
import json,re,zlib,pickle,collections
D='/home/user/mileway/Mileway/Resources/Data/'
raw=lambda b:(lambda c:c.compress(b)+c.flush())(zlib.compressobj(9,zlib.DEFLATED,-15))
PS=pickle.load(open('parkst.pkl','rb'))
DROP={'Hudson Valley Railway','Road Q','Raceland-M. C. Express','Spencer-Glenville-Weston','Reversible Express Lanes','New Jersey Turnpike Eastern Spur','New Jersey Turnpike Local Roadway','New Jersey Turnpike Newark Bay Extension','K-7 Highway','Rt 15 South','East State Highway 71 Bypass','Bypass Highway','Phoenix Bypass Route','North Main','North El Camino','Kayenta-Utah State Line Highway','Main Highway','Memorial Highway','County Seat Highway'}
def own(n): return bool(re.search(r'\b(US|United States|U\.S\.|Interstate|State)\b.*\b(Highway|Route)\b.*\d|\b(US|I|Rt|Route)[ -]\d',n))
FIX={'O. Street':'O Street','Veteran’s Memorial Freeway':'Veterans Memorial Freeway','Vietnam Veteran’s Memorial Highway':'Vietnam Veterans Memorial Highway','Col Rodman Highway':'Colonel Rodman Highway','Charles I. Doc Hudson Highway':'Charles I. “Doc” Hudson Highway','Seddon Rusty Goode Freeway':'Seddon “Rusty” Goode Freeway','Kenneth Babyface Edmonds Highway':'Kenneth “Babyface” Edmonds Highway','Clayton ’Peg Leg’ Bates Highway':'Clayton “Peg Leg” Bates Highway','ML King Memorial Highway':'Martin Luther King Memorial Highway'}
def name(n):
    n=re.sub(r'\s*\((Local|Thru|Express)\)','',n.replace("'",'’')); return FIX.get(n,n)
CANADA={'Fort George National Historic Site','Fort Malden National Historic Site','Fort Wellington National Historic Site','St. Andrews Blockhouse National Historic Site'}
NOPARK={'Glover-Archbold Park','Archer Park','Archie Spigner Park','Twin Arch Reserve'}
def sight(n):
    n=n.replace('Brithplace','Birthplace').replace('Chatauqua','Chautauqua').replace(' (NC)','').replace('Palouse To','Palouse to').replace('James A Garfield','James A. Garfield').replace('H."','H. "')
    return re.sub(r'"([^"]+)"',r'“\1”',n)
I=json.load(open(D+'roads.json')); o=bytearray(); c=collections.Counter()
for r in I:
    f=f"detail_json/{r['id']}.json"; d=json.load(open(f)); L=[(a[2],a[0],b[0]) for a,b in zip(d['states'],d['states'][1:])]
    n=len(d['sights']); d['sights']=[s for s in d['sights'] if s[1] not in CANADA|NOPARK]; c['no US park']+=n-len(d['sights'])
    for s in d['sights']:
        del s[5:]; st=None
        if s[0] in('np','nat','sp'): st=PS.get((r['id'],s[1],s[2]))
        elif L:
            b=min(L,key=lambda x:abs(x[0]-s[2])); reach=s[4]/2+.1 if s[0] in('bridge','tunnel') else .4
            if abs(b[0]-s[2])<=reach: st=[b[1],b[2]]
        if st: s.append(st); c[s[0]]+=1
        if sight(s[1])!=s[1]: c['sight fixed']+=1; s[1]=sight(s[1])
    m={}
    for n,mi in d['names']:
        x=name(n)
        if n in DROP or own(n) or x==r['title']: c['name out']+=1; continue
        if x!=n: c['name fixed']+=1
        m[x]=max(m.get(x,0),mi)
    d['names']=sorted(([k,v] for k,v in m.items()),key=lambda z:-z[1])
    b=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode(); open(f,'wb').write(b); z=raw(b); r['at']=[len(o),len(z)]; o+=z
open(D+'details.bin','wb').write(o); json.dump(I,open(D+'roads.json','w'),separators=(',',':'),ensure_ascii=False); print(c,len(o))
