"""Writes the roads and exit numbers of exits the way the rest of the app does: "I-495 North", "IN 14", "County Road D", "Exit 1A-B"."""
import json,re,zlib,collections,sys
D='/home/user/mileway/Mileway/Resources/Data/'
raw=lambda b:(lambda c:c.compress(b)+c.flush())(zlib.compressobj(9,zlib.DEFLATED,-15))
WORD={'BUS':'Business','Bus':'Business','ALT':'Alternate','Alt':'Alternate','SPUR':'Spur','LOOP':'Loop','TOLL':'Toll','TRUCK':'Truck','BYP':'Bypass','BYPASS':'Bypass','CONN':'Connector','N':'North','S':'South','E':'East','W':'West'}
FULL={'CTH':'County Road','CR':'County Road','CSAH':'County Road','CO':None,'FM':'Farm Road','RM':'Ranch Road','RR':'Ranch Road','BW':'Beltway','WIS':'WI','M':'MI','K':'KS'}
def road(t,st):
    t=re.sub(r'^(To: |\|\|)','',re.sub(r'\s+',' ',t.replace('‑','-')).strip()); t=re.sub(r'(?<=\d):(?=[nsew])',' ',t); t=re.sub(r'(?<=\d)(?=(West|East|North|South)\b)',' ',t).replace('Businees','Business').replace('vA ','VA ').replace(' Alt. ',' Alt '); t=re.sub(r'\b(NORTH|SOUTH|EAST|WEST)\b',lambda m:m[0].title(),t)
    t=re.sub(r'\b(north|south|east|west)\b',lambda m:m[0].title(),t)
    t=re.sub(r'^(?:BL|BS|BUS|Business) I[ -](\d+)',r'I \1 Business',t); t=re.sub(r'^(?:BUS|Bus) (US|[A-Z]{2}) (\d+\w*)',r'\1 \2 Business',t)
    t=re.sub(r'^(Primary|Secondary) SR (?=[A-Z]?\d)','SR ',t)
    t=re.sub(r'(?<=\d )(BUS|Bus|ALT|Alt|SPUR|LOOP|TOLL|TRUCK|BYP|BYPASS|CONN)\b',lambda m:WORD[m[0]],t)
    t=re.sub(r'(?<=\d )([NSEW])$',lambda m:WORD[m[0]],t)
    t=re.sub(r'\bI (?=\d)','I-',t); t=re.sub(r'^I[ -]?H-?(?=\d)','H-',t)
    t=re.sub(r'\b(US|[A-Z]{2})-(?=\d)',r'\1 ',t).replace('SPUR ','Spur ')
    def one(m):
        k=m[1]
        if k=='K' and st!='KS': return 'County Road K'
        if k in('SR','SH','STH','TH','WIS','K'): return st+' '
        if k=='M': return 'M-'
        return FULL[k]+' '
    t=re.sub(r'(?<![\w-])(SR|SH|STH|TH|CR|CSAH|FM|RM|RR|BW|WIS|M|K)[ -](?=[A-Z]{0,2}\d)',one,t)
    t=re.sub(r'^(CTH|CR)[ -](?=[A-Z]{1,3}\b)','County Road ',t)
    return t
ST={'Rd':'Road','Hwy':'Highway','Ave':'Avenue','Blvd':'Boulevard','Pkwy':'Parkway','Dr':'Drive','Univ':'University','Intl':'International'}
def place(t):
    """Where an exit leads, as (maybe several) plain names."""
    out=[]
    for q in t.split('|'):
        q=q.strip()
        if len(q)<2: continue
        q=re.sub(r'\b('+'|'.join(ST)+r')\b\.?',lambda m:'Dr.' if m[1]=='Dr' and (m.start()==0 or q[:m.start()].endswith('Rev. ')) else ST[m[1]],q); q=re.sub(r'^Drive (?=M\.|Martin|Humph|F E)|(?<=Rev\. )Drive ','Dr. ',q); q=re.sub(r'(?<=\w )St\.?(?= (North|South|East|West|NE|NW|SE|SW)$|$)','Street',q)
        q=re.sub(r'^E (?=[A-Z])','East ',q)
        if q.isupper() and len(q)>5 and not re.search(r'\d',q): q=q.title()
        q=re.sub(r'\bPIKEPASS\b','Pikepass',q)
        if q[0].islower() and not re.match(r'^(to |iPark|deKoven)',q): q=q[0].upper()+q[1:] if ' ' not in q else q.title()
        q=re.sub(r'^to ','To ',q).replace("'",'’'); q in out or out.append(q)
    return out
def number(x):
    x=re.sub(r'^Exit ','',x.replace('А','A')).rstrip('.')
    x=re.sub(r'\s*[;&,/]\s*','-',x.replace('–','-')); x=re.sub(r'(?<=\d) (?=[A-Z]\b)','',x)
    x=re.sub(r'^(\d+)([A-Z]{2,3})$',lambda m:m[1]+'-'.join(m[2]),x) if re.match(r'^\d+(AB|BC|CD|ABC)$',x) else x
    p=x.split('-'); n=re.match(r'^\d+',p[0])
    if len(p)>1 and n: # 12A-12B becomes 12A-B
        L=re.match(r'^(\d+)([A-Z])$',p[0]); p=[p[0]]+[q[len(n[0]):] if L and re.match('^'+n[0]+r'[A-Z]$',q) else q for q in p[1:]]
        L=re.match(r'^(\d+)([A-Z])$',p[0])
        if L and all(re.match(r'^[A-Z]$',q) for q in p[1:]): p=sorted({L[2],*p[1:]}); p[0]=L[1]+p[0]
        elif all(re.match(r'^\d+$',q) for q in p) and len(p)==2 and int(p[0])>int(p[1]): p=p[::-1]
    return '-'.join(p)
if __name__=='__main__':
    I=json.load(open(D+'roads.json')); o=bytearray(); c=collections.Counter(); show={}
    for r in I:
        f=f"detail_json/{r['id']}.json"; d=json.load(open(f))
        def at(m):
            for a,b,e in d['states']:
                if b<=m<=e: return a
            return d['states'][-1][0]
        E=[]
        for e in d['exits']:
            if not re.search(r'\d',e[0]) and len(e[0])>2 or re.match(r'^[A-Z]{2} \d',e[0]): c['no number']+=1; show[e[0]]=''; continue
            n=number(e[0]); st=at(e[1])
            if n!=e[0]: c['number']+=1; show[e[0]]=n
            ls=[]
            for k in(2,3):
                L=[]
                for t in [y for t in e[k] for y in place(t)]:
                    x=road(t,st)
                    if x!=t: c['road']+=1; show.setdefault(re.sub(r'\d+','#',t)+'>',t+' > '+x)
                    if x not in L: L.append(x)
                ls.append(L)
            E.append([n,e[1],*ls])
        d['exits']=E; r['exits']=len(E) if r['exits']==len(d['exits']) or True else r['exits']
        b=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode(); z=raw(b); r['at']=[len(o),len(z)]; o+=z
        if 'write' in sys.argv: open(f,'wb').write(b)
    print(c)
    if 'write' in sys.argv: open(D+'details.bin','wb').write(o); json.dump(I,open(D+'roads.json','w'),separators=(',',':'),ensure_ascii=False)
    else: print(' ; '.join(f'{k}={v}' for k,v in show.items() if not k.endswith('>'))[:5000]); print(' ; '.join(v for k,v in show.items() if k.endswith('>')))
