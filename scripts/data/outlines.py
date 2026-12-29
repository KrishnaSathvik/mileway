"""State shapes for small drawings, and the metro areas with what each road does there."""
import pickle,json,shapely,numpy as np
_,_,_,_,_,_,land=pickle.load(open('base.pkl','rb'))
# simplify all together so that neighbors keep the same border
codes=list(land); G=shapely.coverage_simplify(np.array([land[c] for c in codes],object),.035) if hasattr(shapely,'coverage_simplify') else [land[c].simplify(.03) for c in codes]
o={}
for c,g in zip(codes,G):
    r=[]
    for p in sorted(shapely.get_parts(g),key=lambda q:-q.area)[:14]:
        if p.geom_type!='Polygon' or p.area<(.004 if c in('HI','DC','RI') else .02): continue
        q=shapely.get_coordinates(p.exterior)
        if c=='AK': q=q[q[:,0]<0]
        if len(q)>3: r.append([round(float(v),3) for v in q[:-1].reshape(-1)])
    o[c]=r
o.pop('PR',0)
json.dump(o,open('../mileway/Mileway/Resources/Data/outlines.json','w'),separators=(',',':')); import os; print(len(o),os.path.getsize('../mileway/Mileway/Resources/Data/outlines.json')/1e3,{k:len(v) for k,v in o.items()})
