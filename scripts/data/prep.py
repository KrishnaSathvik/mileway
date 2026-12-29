"""Small lookups used by the road builder: towns, parks, passes, rivers, bridges, exits."""
import pyarrow.parquet as pq,shapely,pickle,re,numpy as np,collections
from geo import NAME
def nm(x): return (x['names'] or {}).get('primary') if x['names'] else None
# states, exact borders
st={}
for x in pq.read_table('region.parquet').to_pylist():
    if x['class']=='land' and x['region'][3:] in NAME: st[x['region'][3:]]=shapely.make_valid(shapely.from_wkb(x['geometry']))
pickle.dump(st,open('st.pkl','wb')); print(len(st))
T=[]
for x in pq.read_table('division.parquet',columns=['subtype','class','names','population','geometry','region','wikidata','cartography']).to_pylist():
    if x['subtype']!='locality' or not nm(x) or not x['region'] or x['region'][3:] not in NAME: continue
    p=shapely.from_wkb(x['geometry']); 
    if x['population'] is None and x['class'] not in('town','city'): continue
    n=nm(x); n=re.sub(r'^(City|Town|Village|Township) of ','',n)
    if re.search(r'Township|Census|Precinct|\(',n): continue
    if n in('Brooklyn','Queens','Manhattan','The Bronx','Staten Island'): continue
    T.append((n,x['region'][3:],int(x['population'] or 0),round(p.x,5),round(p.y,5),x['class']))
print(len(T),sorted(T,key=lambda t:-t[2])[:15]); pickle.dump(T,open('towns.pkl','wb'))
OK=re.compile(r'National (Park|Monument|Recreation Area|Historical Park|Seashore|Lakeshore|Memorial|Battlefield|Military Park|Historic Site|Preserve|Volcanic Monument|Scenic Area)|State (Park|Historic Site|Beach|Recreation Area)|Arch|Navajo Tribal Park')
pk={}
ust=shapely.union_all([g.simplify(.01) for g in st.values()]).buffer(.05); shapely.prepare(ust)
for x in pq.read_table('land_use.parquet').to_pylist():
    n=nm(x)
    if not n or x['subtype']!='protected' and x['class']!='park' or not OK.search(n) or re.search('Provincial|Reserve of Canada|Forest Preserve|^Vuntut|^Ivvavik|^Waterton|^Grasslands|^Frog Bay|^National Park$|^Point Pelee|^Thousand Isl',n): continue
    g=shapely.make_valid(shapely.from_wkb(x['geometry']))
    if not ust.intersects(g.centroid) and not ust.intersects(g): continue
    n=re.sub(r' (and Preserve|- .*)$','',n); pk.setdefault(n,[]).append(g)
P=[]
for n,gs in pk.items():
    g=shapely.union_all([a.simplify(.002) for a in gs]); k='np' if n.endswith('National Park') else 'nat' if 'National' in n else 'sp'
    P.append((n,k,g))
print(len(P),collections.Counter(p[1] for p in P)); print([p[0] for p in P if p[1]=='np']); pickle.dump(P,open('parks.pkl','wb'))
S=[];K=[]
for x in pq.read_table('land.parquet').to_pylist():
    n=nm(x); 
    if not n: continue
    g=shapely.from_wkb(x['geometry']); c=g.centroid
    if not ust.intersects(c): continue
    if x['class'] in('saddle','mountain_pass'): S.append((n,x['elevation'],c.x,c.y,bool(x['wikidata'])))
    elif x['class'] in('peak','volcano') and x['wikidata'] and x['elevation'] and x['elevation']>300: K.append((n,x['elevation'],c.x,c.y))
print(len(S),len(K)); pickle.dump((S,K),open('peaks.pkl','wb'))
RV="Mississippi,Missouri,Ohio,Colorado,Columbia,Snake,Arkansas,Rio Grande,Platte,North Platte,South Platte,Tennessee,Cumberland,Wabash,Illinois,Red,Sabine,Brazos,Trinity,Colorado,Pecos,Canadian,Cimarron,Kansas,Osage,Des Moines,Iowa,Rock,Wisconsin,Minnesota,St. Croix,Saint Croix,Red River of the North,James,Big Sioux,Yellowstone,Bighorn,Tongue,Powder,Green,San Juan,Gila,Salt,Verde,Sacramento,San Joaquin,Willamette,Deschutes,Yakima,Spokane,Clark Fork,Bitterroot,Humboldt,Truckee,Hudson,Mohawk,Delaware,Susquehanna,Potomac,Shenandoah,Rappahannock,James,Roanoke,Neuse,Cape Fear,Pee Dee,Santee,Savannah,Ocmulgee,Oconee,Altamaha,Chattahoochee,Flint,Apalachicola,Suwannee,St. Johns,Saint Johns,Alabama,Tombigbee,Black Warrior,Coosa,Pearl,Atchafalaya,Ouachita,White,Black,St. Francis,Scioto,Muskingum,Great Miami,Allegheny,Monongahela,New,Kanawha,Kentucky,Green,Licking,Connecticut,Merrimack,Kennebec,Penobscot,Androscoggin,Housatonic,Niagara,Genesee,Detroit,Kalamazoo,Grand,Fox,Kankakee,White,Republican,Smoky Hill,Neosho,Verdigris,Guadalupe,San Antonio,Nueces,Kootenai,Flathead,Skagit,Klamath,Rogue,Umpqua,American,Feather,Kern,Virgin,Sevier,Jordan,Bear,Laramie,Sweetwater,Wind,Niobrara,Elkhorn,Loup,Little Missouri,Cheyenne,Saint Lawrence,St. Lawrence,Yukon,Tanana,Susitna,Matanuska,Kenai,Copper,French Broad,Holston,Clinch,Hiwassee,Chattahoochee".split(',')
RV={r+' River' if not 'River' in r and r!='Rio Grande' else r for r in RV}
W=[]
for x in pq.read_table('water.parquet').to_pylist():
    n=nm(x)
    if n in RV and x['subtype'] in('river','canal'): 
        g=shapely.from_wkb(x['geometry']); W.append((n,g))
print(len(W)); pickle.dump(W,open('rivers.pkl','wb'))
B=[];X=[];TB=[];MS=[]
for x in pq.read_table('infrastructure.parquet').to_pylist():
    g=shapely.from_wkb(x['geometry']); tg=dict(x['source_tags'] or [])
    if x['class']=='motorway_junction' and tg.get('ref'): X.append((round(g.centroid.x,7),round(g.centroid.y,7),tg['ref'],nm(x)))
    elif x['class']=='toll_booth': TB.append((g.centroid.x,g.centroid.y))
    elif x['subtype']=='bridge' and nm(x) and x['wikidata']: B.append((nm(x),g))
print(len(X),len(TB),len(B)); pickle.dump((X,TB,B),open('infra.pkl','wb'))
