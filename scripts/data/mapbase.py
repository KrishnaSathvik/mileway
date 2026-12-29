"""Coast, lakes and state lines, once, thinned to what the closest zoom can show."""
import pickle,json,time,numpy as np,shapely,shapefile
import pyarrow.parquet as pq
t0=time.time()
# --- things to draw; each is (name, geometries in 0..1, properties, first zoom of each, mode)
R=pq.read_table('region.parquet').to_pylist(); land={}; mar=[]
for r in R:
    g=shapely.make_valid(shapely.from_wkb(r['geometry']))
    if r['is_land']: land[r['region'][3:]]=g
    else: mar.append(g)
land={k:shapely.make_valid(g) for k,g in land.items()}
US=shapely.union_all(list(land.values())); MAR=shapely.union_all(mar)
def ne(f,keep=lambda r:True):
    r=shapefile.Reader(f'ne/{f}/{f}.shp'); return [(shapely.make_valid(shapely.geometry.shape(s.shape.__geo_interface__)),s.record) for s in r.iterShapeRecords() if keep(s.record)]
W=shapely.box(-180,5,-30,84)
nl=shapely.union_all([g for g,_ in ne('ne_10m_land')]); world=shapely.box(-180,-85,180,85); near=shapely.box(-180,14,-50,75)
dry=shapely.union(shapely.difference(nl,MAR),US)
nel=[g for g,r in ne('ne_10m_lakes') if r['scalerank']<=3 and not g.intersects(US.buffer(-.02)) or r['name'] in('Lake Superior','Lake Huron','Lake Ontario','Lake Erie')]
ocean=shapely.union(shapely.difference(world,dry),shapely.difference(shapely.union_all(nel),US))
abroad=shapely.difference(shapely.difference(nl,US),MAR)
print('coast',round(time.time()-t0),flush=True)
t=pq.read_table('water.parquet',columns=['class','subtype','names','geometry']); g=shapely.from_wkb(t['geometry'].to_numpy(zero_copy_only=False)); del t; g=g[(shapely.area(g)>2e-6)]; g=shapely.make_valid(shapely.simplify(g,.0003))
ok=np.array([shapely.get_type_id(x) in(3,6) for x in g]); cen=shapely.centroid(g); US2=US.buffer(.02).simplify(.005); shapely.prepare(US2); ok&=shapely.intersects(US2,cen)
lakes=[x for x,k in zip(g,ok) if k]
print('lakes',len(lakes),round(time.time()-t0),flush=True)
S=list(land.items()); lines=[]
for i,(a,ga) in enumerate(S):
    for b,gb in S[i+1:]:
        if not ga.envelope.intersects(gb.envelope): continue
        x=shapely.intersection(ga.boundary,gb.boundary); x=shapely.line_merge(shapely.union_all([p for p in shapely.get_parts(x) if shapely.get_type_id(p) in(1,5)]))
        if not x.is_empty: lines.append((x,dict(a=a,b=b)))
print('state lines',len(lines),round(time.time()-t0),flush=True)

land={k:g.simplify(.002) for k,g in land.items()}
pickle.dump((None,ocean,abroad,US,lakes,lines,land),open('base.pkl','wb')); print('ok',round(time.time()-t0))
