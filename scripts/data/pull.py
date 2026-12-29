"""Copies the US part of one Overture table, with only the columns and rows that Mileway needs."""
import pyarrow as pa, pyarrow.fs as fs, pyarrow.parquet as pq, pyarrow.compute as pc, sys, time, concurrent.futures as cf, os
R='overturemaps-us-west-2/release/2026-12-16.0/'
B=(-179.2,17.6,-64.5,71.6)
def groups(t):
    s3=fs.S3FileSystem(anonymous=True,region='us-west-2')
    fl=[f.path for f in s3.get_file_info(fs.FileSelector(R+t)) if f.path.endswith('parquet')]
    def one(p):
        m=pq.ParquetFile(s3.open_input_file(p)).metadata; ix={m.schema.column(i).path:i for i in range(m.num_columns)}; o=[]
        for g in range(m.num_row_groups):
            r=m.row_group(g); q=lambda c,k:getattr(r.column(ix[c]).statistics,k)
            if q('bbox.xmin','min')<B[2] and q('bbox.xmax','max')>B[0] and q('bbox.ymin','min')<B[3] and q('bbox.ymax','max')>B[1]: o.append((p,g,r.num_rows))
        return o
    with cf.ThreadPoolExecutor(32) as ex: return [x for o in ex.map(one,fl) for x in o]
if __name__=='__main__':
    for t in sys.argv[1:]:
        a=time.time(); g=groups(t); print(t,len(g),'groups',sum(x[2] for x in g),'rows',round(time.time()-a,1),flush=True)
