"""Takes out roads that only sound like bridges, and things listed twice."""
import json,zlib
D='/home/user/mileway/Mileway/Resources/Data/'
raw=lambda b:(lambda c:c.compress(b)+c.flush())(zlib.compressobj(9,zlib.DEFLATED,-15))
I=json.load(open(D+'roads.json')); o=bytearray(); g=0
NOT={'Santa Clara Bridge Road','Thompson Bridge Road','Styles Bridges Highway'}
for r in I:
    f=f"detail_json/{r['id']}.json"; d=json.load(open(f)); out=[]; names=[s[1] for s in d['sights']]
    for s in d['sights']:
        s[1]=s[1].replace('Archaelogical','Archaeological')
        if s[1] in NOT or (s[0]=='tunnel' and s[1].endswith('Bridge-Tunnel') and any(x[0]=='bridge' and x[1]==s[1] for x in d['sights'])) or (s[1]=='Commodore John Barry Bridge' and 'Commodore Barry Bridge' in names): g+=1; print(r['id'],s); continue
        out.append(s)
    d['sights']=out; b=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode(); open(f,'wb').write(b); z=raw(b); r['at']=[len(o),len(z)]; o+=z
open(D+'details.bin','wb').write(o); json.dump(I,open(D+'roads.json','w'),separators=(',',':'),ensure_ascii=False); print(g)
