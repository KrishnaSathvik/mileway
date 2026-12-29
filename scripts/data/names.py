"""Cleans up road names that hold several names at once, then packs the details again."""
import json,re,zlib
D='../mileway/Mileway/Resources/Data'
raw=lambda b:(lambda c:c.compress(b)+c.flush())(zlib.compressobj(9,zlib.DEFLATED,-15))
I=json.load(open(D+'/roads.json')); o=bytearray()
for r in I:
    f=f"detail_json/{r['id']}.json"; d=json.load(open(f)); m={}
    for n,mi in d['names']:
        for x in re.split(r'[;/]',n):
            x=re.sub(r'\s*#\d+','',x).replace('"','').strip()
            if len(x)>3 and not re.match(r'^(Lieutenant|Sergeant|Second Lieutenant|Special Agent|Staff Sergeant|Trooper|Officer|Deputy|Corporal|Private|United States Navy)\b',x): m[x]=max(m.get(x,0),mi)
    d['names']=sorted(([k,v] for k,v in m.items()),key=lambda z:-z[1])
    b=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode(); open(f,'wb').write(b); z=raw(b); r['at']=[len(o),len(z)]; o+=z
open(D+'/details.bin','wb').write(o); json.dump(I,open(D+'/roads.json','w'),separators=(',',':'),ensure_ascii=False); print(len(o)/1e6)
