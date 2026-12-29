import shapefile, shapely, numpy as np, functools
from shapely.geometry import shape
from shapely.strtree import STRtree
AB=dict(l.split(':') for l in "Alabama:AL,Alaska:AK,Arizona:AZ,Arkansas:AR,California:CA,Colorado:CO,Connecticut:CT,Delaware:DE,District of Columbia:DC,Florida:FL,Georgia:GA,Hawaii:HI,Idaho:ID,Illinois:IL,Indiana:IN,Iowa:IA,Kansas:KS,Kentucky:KY,Louisiana:LA,Maine:ME,Maryland:MD,Massachusetts:MA,Michigan:MI,Minnesota:MN,Mississippi:MS,Missouri:MO,Montana:MT,Nebraska:NE,Nevada:NV,New Hampshire:NH,New Jersey:NJ,New Mexico:NM,New York:NY,North Carolina:NC,North Dakota:ND,Ohio:OH,Oklahoma:OK,Oregon:OR,Pennsylvania:PA,Rhode Island:RI,South Carolina:SC,South Dakota:SD,Tennessee:TN,Texas:TX,Utah:UT,Vermont:VT,Virginia:VA,Washington:WA,West Virginia:WV,Wisconsin:WI,Wyoming:WY".split(','))
NAME={v:k for k,v in AB.items()}
@functools.lru_cache
def states(res='10m'):
    r=shapefile.Reader(f'ne/ne_{res}_admin_1_states_provinces_lakes/ne_{res}_admin_1_states_provinces_lakes.shp'); f=[x[0] for x in r.fields[1:]]; o={}
    for s in r.iterShapeRecords():
        d=dict(zip(f,s.record))
        if d.get('iso_a2',d.get('adm0_a3'))=='US' or d.get('adm0_a3')=='USA': o[AB[d['name']]]=shapely.make_valid(shape(s.shape.__geo_interface__))
    return o
@functools.lru_cache
def tree():
    # The land version cuts the coast a little short, so each point goes to the nearest state.
    s=states(); return list(s),STRtree(list(s.values()))
def state_of(lon,lat):
    k,t=tree(); p=shapely.points(lon,lat); return np.array(k)[t.nearest(p)]
