import json,glob,re
seen={}
for f in glob.glob('wiki/*.txt'):
    d=json.load(open(f))
    if 'Numbered' not in d['title']: continue
    from strip import plain; m=plain(d["markdown"].replace("\xa0"," "))
    for l in m.split('\n'):
        if not re.match(r'\| US \d',l): continue
        c=[x.strip() for x in l.strip('| \n').split(' | ')]
        if len(c)<7: continue
        c=[re.sub(r'\[.*?\]|\\\[.*?\\\]','',x).strip() for x in c]
        seen[(c[0],c[1],c[5])]=c
R=[c for c in seen.values() if c[6]=='current']
def town(s):
    p=re.findall(r'([A-Z][^,/|<>]*?), ([A-Z]{2})\b',s); 
    if not p: return s
    t,st=p[-1]; t=re.split(r'\b(?:in|at|near|of|east of|south of) ',t)[-1]; return f'{t.strip()}, {st}'
U=[dict(n=c[0][3:],mi=float(re.sub(r'[^\d.]','',c[1]) or 0),a=town(c[3]),b=town(c[4]),year=re.sub(r'\D','',c[5])[:4],note=c[7] if len(c)>7 else '') for c in R]
U.sort(key=lambda u:(int(re.match(r'\d+',u['n'])[0]),u['n']))
if __name__=='__main__':
    json.dump(U,open('uslist.json','w'),indent=0); print(len(U)); 
    for u in U: print(u['n'],u['mi'],u['a'],'|',u['b'],u['year'],u['note'][:40])
