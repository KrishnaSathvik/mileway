"""For each metro area: which highways it has, the part of each that lies there, and what each one is for, worked out from the map."""
import json,math,numpy as np,pickle,collections,re
from geo import NAME
D='../mileway/Mileway/Resources/Data/'; I=json.load(open(D+'roads.json')); R={r['id']:r for r in I}
A=pickle.load(open('roads2.pkl','rb')); Q={q['ix']:q for q in pickle.load(open('roads3.pkl','rb'))}; ID,order,_=pickle.load(open('ids.pkl','rb')); IX={v:k for k,v in ID.items()}
from roads3 import cum
def det(i): return json.load(open(f'detail_json/{i}.json'))
CV={}
def curve(i):
    if i not in CV:
        k=IX[i]; c=[];p=[]
        for l,a,b in zip(A[k]['parts'],Q[k]['pm'][:-1],Q[k]['pm'][1:]): z=cum(l); c.append(a+z/z[-1]*(b-a)); p.append(l)
        CV[i]=(np.concatenate(c),np.vstack(p))
    return CV[i]
# id, name, state, lon, lat, how far the area reaches in miles, extra roads, roads to leave out
C=[('denver','Denver','CO',-104.99,39.74,24,['US-36','US-6','nw-parkway'],[]),('kansas-city','Kansas City','MO',-94.58,39.09,20,['US-71'],['kansas-turnpike']),('chicago','Chicago','IL',-87.70,41.86,30,[],['indiana-toll']),('new-york','New York','NY',-73.98,40.74,21,[],['ny-thruway','merritt']),
('los-angeles','Los Angeles','CA',-118.20,34.02,27,['US-101'],['pch']),('atlanta','Atlanta','GA',-84.39,33.77,22,[],[]),('houston','Houston','TX',-95.37,29.77,27,['US-290'],[]),('washington','Washington','DC',-77.03,38.90,17,['US-50'],['skyline']),('st-louis','St. Louis','MO',-90.25,38.65,20,[],[]),
('dallas','Dallas','TX',-96.80,32.85,21,['US-75'],[]),('fort-worth','Fort Worth','TX',-97.33,32.76,17,[],[]),('boston','Boston','MA',-71.08,42.35,24,['US-1'],['mass-pike']),('philadelphia','Philadelphia','PA',-75.17,39.97,21,['US-1'],['penn-turnpike']),('baltimore','Baltimore','MD',-76.62,39.30,15,[],[]),
('detroit','Detroit','MI',-83.12,42.38,23,[],[]),('cleveland','Cleveland','OH',-81.69,41.46,19,[],['ohio-turnpike']),('columbus','Columbus','OH',-82.99,39.97,15,[],[]),('cincinnati','Cincinnati','OH',-84.51,39.14,18,[],[]),('pittsburgh','Pittsburgh','PA',-80.00,40.44,20,[],['penn-turnpike']),
('indianapolis','Indianapolis','IN',-86.16,39.78,16,[],[]),('milwaukee','Milwaukee','WI',-87.96,43.03,16,[],[]),('minneapolis','Minneapolis and St. Paul','MN',-93.20,44.96,20,[],[]),('louisville','Louisville','KY',-85.72,38.24,15,[],[]),('nashville','Nashville','TN',-86.78,36.15,17,[],[]),('memphis','Memphis','TN',-89.96,35.12,18,[],[]),
('charlotte','Charlotte','NC',-80.84,35.22,15,['US-74'],[]),('raleigh','Raleigh and Durham','NC',-78.74,35.86,20,['US-1'],[]),('richmond','Richmond','VA',-77.45,37.54,15,[],[]),('norfolk','Norfolk and Virginia Beach','VA',-76.28,36.88,17,[],[]),('jacksonville','Jacksonville','FL',-81.63,30.32,17,[],[]),('orlando','Orlando','FL',-81.38,28.52,19,[],['florida-turnpike']),('tampa','Tampa','FL',-82.50,27.95,20,[],[]),('miami','Miami','FL',-80.25,25.86,22,['US-1'],[]),
('new-orleans','New Orleans','LA',-90.10,29.98,17,['US-90'],[]),('birmingham','Birmingham','AL',-86.81,33.50,16,['US-280'],[]),('oklahoma-city','Oklahoma City','OK',-97.52,35.48,16,[],['turner']),('tulsa','Tulsa','OK',-95.96,36.13,14,['US-75','US-169'],['turner','will-rogers']),('san-antonio','San Antonio','TX',-98.50,29.44,17,['US-281'],[]),('austin','Austin','TX',-97.75,30.29,18,['US-183'],[]),('el-paso','El Paso','TX',-106.42,31.80,15,['US-54'],[]),
('albuquerque','Albuquerque','NM',-106.64,35.10,12,[],[]),('phoenix','Phoenix','AZ',-112.03,33.47,24,['US-60'],[]),('las-vegas','Las Vegas','NV',-115.15,36.15,14,['US-95'],[]),('salt-lake-city','Salt Lake City','UT',-111.93,40.70,18,[],[]),('boise','Boise','ID',-116.25,43.60,12,[],[]),('portland','Portland','OR',-122.67,45.52,15,['US-26'],[]),('seattle','Seattle','WA',-122.30,47.58,23,[],[]),
('san-francisco','San Francisco Bay','CA',-122.23,37.70,28,['US-101'],['pch']),('san-jose','San Jose','CA',-121.90,37.34,15,['US-101'],[]),('sacramento','Sacramento','CA',-121.47,38.58,15,['US-50'],[]),('san-diego','San Diego','CA',-117.13,32.79,17,[],[]),('omaha','Omaha','NE',-96.02,41.25,13,[],[]),('des-moines','Des Moines','IA',-93.66,41.61,12,[],[]),('buffalo','Buffalo','NY',-78.84,42.92,15,[],['ny-thruway']),('hartford','Hartford','CT',-72.69,41.76,14,[],[]),('providence','Providence','RI',-71.42,41.81,14,[],[])]
FIX=json.load(open('cityfix.json')) if __import__('os').path.exists('cityfix.json') else {}
DIR=['east','northeast','north','northwest','west','southwest','south','southeast']
def compass(dx,dy): return DIR[int(((math.degrees(math.atan2(dy,dx))+360+22.5)%360)//45)]
def near4(s): return {'northeast':'north','southeast':'south','northwest':'north','southwest':'south'}.get(s,s)
def lst(x): return x[0] if len(x)==1 else ', '.join(x[:-1])+' and '+x[-1]
out=[]
for cid,name,st,lon,lat,reach,extra,skip in C:
    k=math.cos(math.radians(lat)); one=name.split(' and ')[0] if cid not in('raleigh','minneapolis','norfolk') else name; steps=[]
    ry=reach/69*1.02; rx=reach/69/k*1.0
    box=[lon-rx,lat-ry,lon+rx,lat+ry]
    for r in I:
        i=r['id']
        if i in skip or r['box'][0]>box[2] or r['box'][2]<box[0] or r['box'][1]>box[3] or r['box'][3]<box[1]: continue
        kd=r['kind']
        if not(kd in('main','city','toll') or i in extra or kd=='state'): continue
        c,p=curve(i); xy=np.c_[(p[:,0]-lon)*k*69,(p[:,1]-lat)*69]; d=np.hypot(xy[:,0],xy[:,1]); ins=d<reach*1.02
        if not ins.any(): continue
        # the longest unbroken visit
        idx=np.where(ins)[0]; runs=np.split(idx,np.where(np.diff(idx)>25)[0]+1); m0,m1=c[runs[0][0]],c[runs[-1][-1]]; L=m1-m0
        if L<(2.2 if kd in('main','city') else 7): continue
        if kd=='state' and (L<9 or r['mi']>140 or r['exits']<5) : continue
        s=(c>=m0)&(c<=m1); X=xy[s]; dd=d[s]; a=np.unwrap(np.arctan2(X[:,1],X[:,0])); sweep=abs(math.degrees(a[-1]-a[0])) if dd.min()>1.2 else 0
        e0,e1=m0>1.2,m1<r['mi']-1.2   # goes on beyond the area at each end
        mid=X.mean(0); side=compass(*mid); nr=compass(*X[int(np.argmin(dd))]); n4=nr
        ch=X[-1]-X[0]; ew=abs(ch[0])>abs(ch[1]); dt=det(i); 
        beyond=[]
        big=[t for t in dt['towns'] if t[6]==1]
        hold=set((name+' and '+one).split(' and '))|{one}
        lo=[t for t in big if t[2]<m0-6 and t[0] not in hold]; hi=[t for t in big if t[2]>m1+6 and t[0] not in hold]
        if not lo: lo=[t for t in dt['towns'] if t[6]==2 and t[2]<m0-6]
        if not hi: hi=[t for t in dt['towns'] if t[6]==2 and t[2]>m1+6]
        steps.append(dict(r=r,i=i,m0=float(m0),m1=float(m1),L=float(L),d0=float(dd.min()),sweep=sweep,e0=e0,e1=e1,side=side,n4=n4,ew=ew,lo=lo[-1] if lo and e0 else None,hi=hi[0] if hi and e1 else None,A=X[0],B=X[-1],far=float(dd.max()),dt=dt))
    # keep it to what a person can take in
    def pr(s):
        r=s['r']; kd=r['kind']; return ({'main':0,'city':1,'toll':2,'us':2.4,'state':3}[kd], s['d0'] if kd=='main' else (1 if s['sweep']>150 or r['dir']=='loop' else 0)*9+s['d0'])
    steps.sort(key=pr); st8=[s for s in steps if s['r']['kind']=='state']; 
    room=max(2,13-len([s for s in steps if s['r']['kind']!='state'])); st8=sorted(st8,key=lambda s:-s['L'])[:min(room,4)]; steps=[s for s in steps if s['r']['kind']!='state' or s in st8]
    steps=[s for s in steps if s['i'] not in FIX.get(cid,{}).get('drop',[])]
    inter={s['i'] for s in steps}
    res=[]
    for s in steps:
        r=s['r']; sh=r['short']; kd=r['kind']; T=[]; paid=sum(max(0,min(b,s['m1'])-max(a,s['m0'])) for a,b in s['dt']['toll'])/s['L'] if kd!='toll' else 1
        meets=[]
        for j,m in sorted(s['dt']['meets'],key=lambda z:z[1]):
            if s['m0']-1<=m<=s['m1']+1 and j in inter and R[j]['kind'] in('main','city') and R[j]['short'] not in meets and j!=i: meets.append(R[j]['short'])
        A_,B_=compass(*s['A']),compass(*s['B']); wd=('west','east') if s['ew'] else ('south','north')
        pl=lambda t:f"{t[0]}, {NAME[t[1]]}" if t[1]!='DC' else 'Washington, D.C.'
        def whr(s,t):
            c,p=curve(s['i']); j=min(len(c)-1,int(np.searchsorted(c,t[2]))); dx,dy=(p[j,0]-lon)*k,p[j,1]-lat; return ('east' if dx>0 else 'west') if abs(dx)>abs(dy) else ('north' if dy>0 else 'south')
        def ends():
            o=[]
            if s['lo']: o.append(f"{whr(s,s['lo']).capitalize()} of the city it goes on to {pl(s['lo'])}")
            if s['hi']: o.append((f"{whr(s,s['hi'])} of it to " if o else f"{whr(s,s['hi']).capitalize()} of the city it goes on to ")+pl(s['hi']))
            if len(o)==2 and whr(s,s['lo'])==whr(s,s['hi']): return f"It links {pl(s['lo'])} with {pl(s['hi'])}."
            return ', '.join(o)+'.' if o else ''
        both=s['e0'] and s['e1']; way='east and west' if s['ew'] else 'north and south'
        if r['dir']=='loop': role=f'{sh} is the ring around {one}'; T.append(f"It goes all the way around, {round(r['mi'])} miles in all, so you can get past the city without driving through the middle.")
        elif kd=='main' or (kd=='us' and both):
            if both: role=f"{sh} runs {way} through the middle" if s['d0']<2.6 else f"{sh} passes on the {s['n4']} side"
            else:
                g=s['lo'] or s['hi']; to=compass(*(s['A'] if s['e0'] else s['B'])) if (s['e0'] or s['e1']) else s['side']
                role=f"{sh} starts here and heads {to}" if (s['e0'] or s['e1']) else f"{sh} runs {way} on the {s['side']} side"
            T.append(ends())
        elif kd=='toll' or kd=='us' or kd=='state' or kd=='city':
            both_in=not s['e0'] and not s['e1']
            if s['sweep']>115: role=f"{sh} bends around the {s['side']} side"
            elif s['d0']<2.4: role=f"{sh} runs {way} through the middle" if s['L']>9 else f"{sh} is a short link near downtown"
            elif s['L']<7: role=f"{sh} is a short link on the {s['side']} side"
            else: role=f"{sh} runs {way} on the {s['side']} side"
            if both_in: T.append(f"It is {round(r['mi']) if r['mi']>=2 else round(r['mi'],1)} miles long.")
            else: T.append(ends())
        first=r['n'][0]
        if meets and kd in('city','toll','state') :
            T.append(f"It {'joins' if len(meets)>1 else 'branches off'} {lst(meets[:4])}." if len(meets)>1 else f"It connects to {meets[0]}.")
        if kd=='city' and r.get('parent') and r['dir']!='loop':
            p=R[r['parent']]['short']; T.append(f"Its number comes from {p}.")
        if paid>.9: T.append('You pay a toll to use it.')
        elif paid>.3: T.append('Part of it is a toll road.')
        T=[t for t in T if t]
        res.append(dict(road=s['i'],**{'from':round(max(0,s['m0']),1),'to':round(min(r['mi'],s['m1']),1)},role=role,text=' '.join(T) or f"{round(s['L'])} miles of it are in the area."))
    m=[R[s['road']] for s in res]; mains=[r['short'] for r in m if r['kind']=='main']; three=[r['short'] for r in m if r['kind']=='city']
    word=['','One','Two','Three','Four','Five','Six','Seven','Eight','Nine','Ten','Eleven','Twelve']
    intro=(f"{lst(mains[:5])} are the main Interstates in {name}." if len(mains)>1 else f"{mains[0]} is the main Interstate in {name}." if mains else f"{word[len(res)]} highways carry the traffic in {name}.")
    if len(three)>1: intro+=f" {word[len(three)]} more, all with three numbers, lead around the city, into it or across it."
    elif three: intro+=f" {three[0]} belongs to the city alone."
    out.append(dict(id=cid,name=name,state=st,lon=lon,lat=lat,box=[round(v,3) for v in box],intro=intro,steps=res))
for c in out:
    f=FIX.get(c['id'],{})
    if 'intro' in f: c['intro']=f['intro']
    for s in c['steps']:
        if s['road'] in f: s['role'],s['text']=f[s['road']]
    if 'order' in f: c['steps'].sort(key=lambda s:f['order'].index(s['road']) if s['road'] in f['order'] else 99)
    c['steps']=[s for s in c['steps'] if s['road'] not in f.get('drop',[])]
json.dump(out,open(D+'cities.json','w'),separators=(',',':'),ensure_ascii=False)
if __name__=='__main__':
    for c in out: print(f"## {c['name']}: {c['intro']}"); [print(f"  {s['road']} [{s['from']}-{s['to']}] {s['role']} | {s['text']}") for s in c['steps']]
