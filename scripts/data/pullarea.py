import pyarrow as pa, pyarrow.fs as fs, pyarrow.parquet as pq, pyarrow.compute as pc, concurrent.futures as cf, time
from pull import groups
s3=fs.S3FileSystem(anonymous=True,region='us-west-2'); a=time.time()
g=groups('theme=divisions/type=division_area'); print(len(g))
def one(x):
    f=pq.ParquetFile(s3.open_input_file(x[0]),pre_buffer=True); t=f.read_row_group(x[1],columns=['country','subtype'])
    m=pc.fill_null(pc.and_(pc.is_in(t['country'],value_set=pa.array(['US'])),pc.is_in(t['subtype'],value_set=pa.array(['region']))),False)
    if not pc.any(m).as_py(): return None
    return f.read_row_group(x[1],columns=['region','names','class','is_land','geometry']).filter(m)
with cf.ThreadPoolExecutor(12) as ex: r=[t for t in ex.map(one,g) if t is not None]
t=pa.concat_tables(r); pq.write_table(t,'region.parquet'); print(len(t),round(time.time()-a))
import shapely
for x in t.to_pylist()[:60]: print(x['region'],x['class'],x['is_land'],len(shapely.get_coordinates(shapely.from_wkb(x['geometry']))),end=' | ')
