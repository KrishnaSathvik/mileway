import json,glob,re
from strip import plain
from primary import P
def yr(s): m=re.search(r'(\d{4})$',s.strip()); return int(m[1]) if m else None
def st(s): return re.findall(r'\b([A-Z]{2})\b(?=$|[^A-Za-z]|\s*$)',s)
RING={'I-410San A':('TX','San Antonio'),'I-610Houst':('TX','Houston'),'I-435Kansa':('KS MO','Kansas City'),'I-465India':('IN','Indianapolis'),'I-270Colum':('OH','Columbus'),'I-275Cinci':('IN OH KY','Cincinnati'),'I-285Atlan':('GA','Atlanta'),'I-485Charl':('NC','Charlotte'),'I-495Washi':('DC MD VA','Washington, D.C.'),'I-295Jacks':('FL','Jacksonville')}
def aux():
    d=[json.load(open(f)) for f in glob.glob('wiki/*.txt')]; m=[x['markdown'] for x in d if 'auxiliary' in x['title']][0]
    L=[l for l in m.replace('\xa0',' ').split('\n') if re.match(r'(I|H)-\d{3} \|',l)][:-0 or None]+open('aux_tail.txt').read().strip().split('\n')
    o=[]
    for l in L:
        c=[x.strip() for x in l.split(' | ')]
        if len(c)>=6 and 'eltway around' in c[3] and 'current' in c[5]:
            o.append(dict(n=c[0].replace('I-',''),mi=float(c[1]),a=c[3],b=c[3],year=yr(c[4]),note='',ring=RING[c[0]+c[3][15:20]])); continue
        if len(c)<7: continue
        mi=re.sub(r'\[.*?\]','',c[1]).replace(',','')
        try: mi=float(re.match(r'[\d.]+',mi)[0])
        except: continue
        if 'current' not in c[6]: 
            if not(c[5]=='' ): pass
            continue
        o.append(dict(n=c[0].replace('I-','').replace('H-','H'),mi=mi,a=c[3],b=c[4],year=yr(re.sub(r'\[.*?\]','',c[5])),note=re.sub(r'\[.*?\]','',c[7]) if len(c)>7 else ''))
    return o
SUF=[dict(n='35W',mi=85.20,a='Hillsboro, TX',b='Denton, TX',year=1959),dict(n='35E',mi=96.76,a='Hillsboro, TX',b='Denton, TX',year=1959),dict(n='35W',mi=41.78,a='Burnsville, MN',b='Forest Lake, MN',year=1960),dict(n='35E',mi=39.34,a='Burnsville, MN',b='Forest Lake, MN',year=1970),dict(n='69W',mi=1.43,a='Laredo, TX',b='Laredo, TX',year=2014),dict(n='69C',mi=18.02,a='Pharr, TX',b='Edinburg, TX',year=2013),dict(n='69E',mi=81.0,a='Brownsville, TX',b='Corpus Christi, TX',year=2011)]
if __name__=='__main__':
    A=aux(); print(len(A)); 
    import collections; print(collections.Counter(a['n'] for a in A).most_common(12))
    for a in A: print(a)
