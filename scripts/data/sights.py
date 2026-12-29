"""Tidies the names of sights: one entry for a tunnel with several tubes, no building notes, no half names."""
import json,re,zlib,sys
D='../mileway/Mileway/Resources/Data'
raw=lambda b:(lambda c:c.compress(b)+c.flush())(zlib.compressobj(9,zlib.DEFLATED,-15))
I=json.load(open(D+'/roads.json')); o=bytearray(); ch={}
def clean(k,n):
    m=n
    if k in('tunnel','bridge'):
        m=re.sub(r'\s*[\(\[].*?[\)\]]','',m)
        m=re.sub(r'\s*[-–,]?\s*\b(Upper Level|Lower Level|Upper Deck|Lower Deck|(North|South|East|West)bound( Lanes?| Tunnel| Bridge)?|Replacement|Express Lanes?|Local Lanes?|(North|South|East|West)(ern)? (Tube|Tunnel|Span)|(Bore|Tube|Span|Tunnel) ?(No\.? ?)?\d|Approach)\b\s*$','',m,flags=re.I)
        m=m.strip(' -–,:')
        if len(m)<4 or re.match(r'^(Bridge|Tunnel|Viaduct|Overpass)\b',m) : return None
    m=m.split(': ')[0]
    if k=='sp' and not re.search(r'Park|Area|Site|Forest|Beach|Reserve|Preserve|Historic|Monument|Trail|Wilderness|Refuge|Memorial|Reservation|Seashore|Garden|Recreation|Museum',m): return None
    return m.replace("'", '’').replace('Ulysses S Grant','Ulysses S. Grant').replace('Wrangell-Saint Elias','Wrangell–St. Elias')
for r in I:
    f=f"detail_json/{r['id']}.json"; d=json.load(open(f)); out=[]
    for s in d['sights']:
        n=clean(s[0],s[1])
        if n!=s[1]: ch[s[1]]=n
        if n is None or any(x[0]==s[0] and x[1]==n and (abs(x[2]-s[2])<6 or s[0] in('np','nat','sp')) for x in out): continue
        out.append([s[0],n]+s[2:])
    d['sights']=out; b=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode(); open(f,'wb').write(b); z=raw(b); r['at']=[len(o),len(z)]; o+=z
open(D+'/details.bin','wb').write(o); json.dump(I,open(D+'/roads.json','w'),separators=(',',':'),ensure_ascii=False); print(len(o)/1e6,len(ch))
